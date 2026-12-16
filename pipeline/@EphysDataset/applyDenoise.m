function X = applyDenoise(obj, X, opts)
%applyDenoise  Take [nSamples x nChan] data through the denoising steps, in the order in force.
%   Y = ds.applyDenoise(X): X holds all of the recording's amplifier
%   channels, in recording order, as stored (microvolts, double or
%   single). The steps that act on this dataset (denoiseSteps) are taken
%   in the order of ArtifactConfig.DenoiseOrder, by default:
%     "LineNoise"  the mains interference removed, while
%                  ArtifactConfig.LineNoise.Enabled is on (removeLineNoise,
%                  its options from ArtifactConfig.LineNoise; the manual
%                  artifact periods, ManualArtifacts, are left out of its
%                  fits)
%     "ICA"        the chosen ICA components taken out, while
%                  ArtifactConfig.ICA.Enabled is on (applyICA)
%     "Reference"  the local, then the common reference subtracted
%                  (applyReference)
%   readChunkUV and readWindowUV take every read through it, so artifact
%   detection, the noise levels of the fill, the sorting .bin, spike
%   detection and the app's views see the same signal; deriveSignals
%   takes the derived signals through the same steps in the same order.
%   The ICA model is fitted on the recording as the steps placed before
%   ICA leave it (prepareICA), so its components are removed from data of
%   the kind they were found in.
%
%   The ICA projection and the references are taken sample by sample, so
%   they do not depend on how the recording is cut. The line noise is
%   fitted over windows of seconds laid on the recording's own grid: X
%   should hold lineNoiseMargin() rows of the recording on either side of
%   the rows wanted, which the steps before it take too, so that between
%   the margins the result is that of a read of the whole recording
%   (readChunkUV and readWindowUV read them and drop them after).
%
%   Options
%     FirstRow  the recording row (1-based) of X's first row (default 1):
%               where the line noise's windows fall, and which rows of X
%               the manual artifact periods cover.
%     Steps     the steps to take, in their order (default
%               denoiseSteps(): every one that acts). A step named here
%               that does not act (ICA off, no reference) leaves X as it is,
%               and so does "Detection" (where the automatic artifact
%               detection reads: denoiseSteps(Until="Detection")).
%     ICAFcn    a function Y = ICAFcn(X) taken for the "ICA" step in place
%               of applyICA (default []): the Artifacts plot takes out the
%               components ticked in the ICA components window this way.
%
%   An order that is not a permutation of DenoiseSteps (or of
%   DefaultDenoiseOrder, with "Detection") is the error
%   EphysDataset:DenoiseOrder, and line-noise options out of their range
%   the error EphysDataset:LineNoise:Bad (lineNoiseProblem).
%
%   See also EphysDataset.denoiseSteps, EphysDataset.readChunkUV,
%   EphysDataset.applyICA, EphysDataset.applyReference, removeLineNoise,
%   EphysDataset.lineNoiseMargin.

arguments
    obj (1,1) EphysDataset
    X
    opts.FirstRow (1,1) double {mustBeInteger, mustBePositive} = 1
    opts.Steps = []
    opts.ICAFcn = []
end
steps = opts.Steps;
if isnumeric(steps) && isempty(steps)
    steps = obj.denoiseSteps();
end
steps = reshape(string(steps), 1, []);
if isempty(X) || isempty(steps)
    return
end
for s = steps
    switch s
        case "LineNoise"
            X = lineNoise(obj, X, opts.FirstRow);
        case "ICA"
            if isempty(opts.ICAFcn)
                X = obj.applyICA(X);
            else
                X = opts.ICAFcn(X);
            end
        case "Reference"
            X = obj.applyReference(X);
        case "Detection"
            % the automatic detection's place in the order: it changes no read
        otherwise
            error('EphysDataset:DenoiseOrder', 'Unknown denoising step "%s": use %s.', s, ...
                strjoin("""" + EphysDataset.DefaultDenoiseOrder + """", ", "));
    end
end
end


function X = lineNoise(obj, X, firstRow)
%lineNoise  removeLineNoise over X (recording rows FIRSTROW onwards) with
%   the dataset's options, the manual artifact periods within X left out of
%   its fits. Nothing while ArtifactConfig.LineNoise.Enabled is off.
c = EphysDataset.normalizeArtifactConfig(obj.ArtifactConfig).LineNoise;
if ~isequal(c.Enabled, true)
    return
end
[msg, field] = EphysDataset.lineNoiseProblem(c);
if msg ~= ""
    error('EphysDataset:LineNoise:Bad', 'ArtifactConfig.LineNoise.%s: %s', field, msg);
end
if isnan(obj.Fs) || isempty(obj.PerFile)
    obj.refreshMetadata();
end
n = size(X, 1);
ex = zeros(0, 2);
if ~isempty(obj.ManualArtifacts)
    N = obj.NumSamples;
    if ~isfinite(N); N = firstRow - 1 + n; end
    rows = EphysDataset.artifactSamples(obj.ManualArtifacts, obj.Fs, N) - (firstRow - 1);
    rows = [max(1, rows(:, 1)), min(n, rows(:, 2))];
    ex = rows(rows(:, 2) >= rows(:, 1), :);
end
args = EphysDataset.lineNoiseArgs(c);
X = removeLineNoise(X, 'Fs', obj.Fs, 'FirstRow', firstRow, 'Exclude', ex, args{:});
end
