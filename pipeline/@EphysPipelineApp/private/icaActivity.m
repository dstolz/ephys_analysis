function A = icaActivity(E, px, A)
%icaActivity  Where each ICA component is active over the recording, from the envelope of its activity.
%   A = icaActivity(E, PX) reads the envelope E (an EphysTraceEnvelope of
%   EphysTraceSource.components, built) and bins it to PX columns, as the
%   overview strip bins its signal (EphysTraceOverview.setSignal): the
%   coarsest level with at least PX blocks, M = floor(blocks / PX) blocks a
%   column. A.amp ([nCol x nComp] single, microvolts) is each component's
%   largest excursion in the column from its middle: max(mx - mid, mid -
%   mn), MID the component's median over the level of its blocks' (mn +
%   mx) / 2 (as the strip centers a channel). A peak, not an RMS, so an
%   artifact of a few milliseconds shows on a strip of an hour. A.t
%   ([nCol x 1] s) is each column's first sample, A.block the samples a
%   column spans, and A.key the envelope's file, fingerprint and PX: the
%   app keeps A (ArtICAActivity) until that changes.
%   icaActivity(E, PX, A0) returns A0 as it is, reading nothing, while its
%   key is that of E and PX.
%
%   PX = Inf gives the blocks of level 1 themselves, one a column (Go to
%   peak looks for the largest there).
%
%   See also drawArtifactOverview, onICAComponents, EphysTraceSource.components.

key = E.File + "|" + E.Fingerprint + "|" + px;
if nargin > 2 && isstruct(A) && isscalar(A) && isfield(A, 'key') && A.key == key
    return
end
L = find(E.NumBlocks >= px, 1, 'last');
if isempty(L); L = 1; end
nC = E.Source.NumChannels;
[mn, mx] = E.read(L, 0, E.NumBlocks(L), 1:nC);
mid = median((mn + mx) / 2, 1, 'omitnan');
mid(~isfinite(mid)) = 0;
amp = max(mx - mid, mid - mn);
m = 1;
if isfinite(px)
    m = max(1, floor(size(amp, 1) / px));
end
if m > 1
    [~, amp] = EphysTraceSource.binMinMax(amp, m);   % a column's largest excursion: the largest of its blocks'
end
block = m * E.Blocks(L);
A = struct('key', key, 't', (0:size(amp, 1) - 1).' * block / E.Source.Fs, 'amp', single(amp), 'block', block);
end
