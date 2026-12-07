function [inputs, ch, fp, key] = icaFingerprint(obj, c, tag)
%icaFingerprint  What decides dataset DS's ICA model, and the model's key.
%   [INPUTS, CH] = icaFingerprint(DS, C), C the ICA options
%   (ArtifactConfig.ICA, normalized): CH the recording channels fitted
%   (1-based, ascending: all NumChannels but excludedChannels, as they
%   stand) and INPUTS, as JSON text, what the model depends on but the
%   files' modified times: the reader, the recording files, the sample
%   count, rate and channel count, CH, and the options Method,
%   NumComponents, FitHighpassHz, FitSegmentSec and FitSamples. Not the
%   manual artifact periods (left out of the fit), Selection, LineHz or
%   the Suggest_* rules: changing those keeps the model. A held state
%   (ICAState.inputs) is used while INPUTS match, as WCARState is; the
%   files are not looked at on every read.
%
%   [INPUTS, CH, FP, KEY] = icaFingerprint(DS, C, TAG) also looks at the
%   files: FP is INPUTS with their modified times (a file written again is
%   fitted again), the fingerprint <Name>_ica.mat is reused under, and KEY
%   optionsHash of FP and TAG ("fit" for a model icaFit fitted; another
%   text for a model given to prepareICA), the model's key (ICAModelKey).
%   icaFit is deterministic, so a model fitted again from the same FP has
%   the same KEY and keeps the choice made on it; any other has another.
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
inputs = string(jsonencode(s));
fp = "";
key = "";
if nargout < 3
    return
end
modified = zeros(1, numel(obj.Files));   % a file written again (a replaced recording) is fitted again
for k = 1:numel(obj.Files)
    f = dir(fullfile(obj.Folder, obj.Files(k)));
    if isscalar(f); modified(k) = round(f.datenum * 86400); end
end
fp = string(jsonencode(struct('inputs', inputs, 'modified', modified)));
key = EphysDataset.optionsHash(struct('fingerprint', fp, 'model', string(tag)));
end
