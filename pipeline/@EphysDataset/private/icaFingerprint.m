function [inputs, ch, fp] = icaFingerprint(obj, c, ~)
%icaFingerprint  What decides dataset DS's ICA model.
%   [INPUTS, CH] = icaFingerprint(DS, C), C the ICA options
%   (ArtifactConfig.ICA, normalized): CH the recording channels fitted
%   (1-based, ascending: all NumChannels but excludedChannels, as they
%   stand) and INPUTS, as JSON text, what the model depends on but the
%   files' modified times: the reader, the recording files, the sample
%   count, rate and channel count, CH, and the options Method,
%   NumComponents, FitHighpassHz, FitSegmentSec, FitSamples and Tolerance.
%   Tolerance only when it is not NaN (the method's own): a fingerprint
%   without it is the one made before the option existed, so the models
%   fitted then are reused and keep their keys. Not the
%   manual artifact periods (left out of the fit), Device (the CPU and the
%   GPU fit the same model up to rounding: a model fitted on either is
%   kept when it changes), Selection, LineHz or the Suggest_* rules:
%   changing those keeps the model. A held state
%   (ICAState.inputs) is used while INPUTS match, as WCARState is; the
%   files are not looked at on every read.
%
%   [INPUTS, CH, FP] = icaFingerprint(DS, C, true) also looks at the
%   files: FP is INPUTS with their modified times (a file written again is
%   fitted again), the fingerprint <Name>_ica.mat is reused under. The
%   model's key (ICAModelKey) is not made here: prepareICA makes it from FP
%   and the fitted model itself (its U, to jsonencode's digits), so a
%   refit that does not reproduce the model has another key and voids the
%   choice.
%
%   See also EphysDataset.prepareICA, EphysDataset.icaProblems.

N = obj.NumSamples;
nCh = obj.NumChannels;
ch = setdiff(1:nCh, obj.excludedChannels());
ch = reshape(ch, 1, []);
s = struct('schema', "ica-state/1", 'reader', string(obj.Reader.Kind), ...
    'files', {cellstr(obj.Files(:).')}, 'nSamples', N, 'fs', obj.Fs, 'nChannels', nCh, ...
    'channels', ch, 'Method', string(c.Method), 'NumComponents', c.NumComponents, ...
    'FitHighpassHz', c.FitHighpassHz, 'FitSegmentSec', c.FitSegmentSec, 'FitSamples', c.FitSamples);
if ~isnan(c.Tolerance)   % only when set, so the fingerprints made before the option stay as they were
    s.Tolerance = c.Tolerance;
end
inputs = string(jsonencode(s));
fp = "";
if nargout < 3
    return
end
modified = zeros(1, numel(obj.Files));   % a file written again (a replaced recording) is fitted again
for k = 1:numel(obj.Files)
    f = dir(fullfile(obj.Folder, obj.Files(k)));
    if isscalar(f); modified(k) = round(f.datenum * 86400); end
end
fp = string(jsonencode(struct('inputs', inputs, 'modified', modified)));
end
