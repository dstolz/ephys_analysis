function c = icaCopies(obj)
%icaCopies  The extra copies of one chunk a denoised read holds.
%   C = icaCopies(DS) is 0 unless the reads may take an ICA projection
%   (icaMayApply). Then applyICA holds the fitted channels of the chunk in
%   double and, while it subtracts each removed component, a temporary of
%   the same size: C is 2 chunks, for parallelChunkPool's memory cap.
%   Nothing is fitted.
%
%   See also parallelChunkPool, EphysDataset.applyICA, wcarCopies.

c = 2 * double(icaMayApply(obj));
end
