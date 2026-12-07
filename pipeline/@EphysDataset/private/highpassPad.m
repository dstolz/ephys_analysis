function n = highpassPad(hpHz, Fs, tol)
%highpassPad  Samples after which the zero-phase high-pass has forgotten an edge.
%   N = highpassPad(HPHZ, FS, TOL): the 4th-order Butterworth high-pass at
%   HPHZ (filterContinuous' design) has its slowest mode fall by its
%   largest pole radius per sample, to TOL of an edge after N samples. 0
%   without a high-pass (HPHZ 0). A read padded by N samples on both sides
%   and trimmed after the filter agrees with the filter over the whole
%   recording to about TOL of the signal's size. prepareWCAR pads with TOL
%   1e-12 (23 s at 0.5 Hz, whatever FS); prepareICA's fit sample with 1e-6.
%
%   See also EphysDataset.prepareWCAR, EphysDataset.prepareICA,
%   EphysDataset.filterContinuous.

n = 0;
if hpHz > 0
    [~, p, ~] = butter(4, hpHz / (Fs / 2), 'high');   % three outputs: zeros, poles, gain
    n = max(0, ceil(log(tol) / log(max(abs(p)))));
end
end
