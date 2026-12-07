function c = icaCopies(obj)
%icaCopies  The extra copies of one chunk a denoised read holds.
%   C = icaCopies(DS) is 0 unless the reads may take an ICA projection
%   (icaMayApply). Then applyICA holds the fitted channels of the chunk in
%   double while it subtracts the removed components: C is 1 chunk, for
%   parallelChunkPool's memory cap. Nothing is fitted.
%
%   See also parallelChunkPool, EphysDataset.applyICA, wcarCopies.

c = double(icaMayApply(obj));
end
