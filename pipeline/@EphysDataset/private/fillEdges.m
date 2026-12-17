function [w, skip] = fillEdges(Fs, padMs)
%fillEdges  The rows the line fill of an artifact period takes its levels from.
%   [W, SKIP] = fillEdges(FS, PADMS): the line across a period runs between
%   the means of W rows (1 ms at FS) on either side, taken SKIP rows away
%   from it (bridgeRuns): a guard that keeps them off the artifact's skirt,
%   1 ms less the padding the detection added (ArtifactConfig.PadMs). The
%   fill deriveSignals erases the periods with, and the one a read takes at
%   Detection's place (applyDenoise).
%
%   See also bridgeRuns, EphysDataset.applyDenoise, EphysDataset.deriveSignals.

w = max(1, round(1e-3 * Fs));
skip = max(0, w - round(1e-3 * Fs * padMs));
end
