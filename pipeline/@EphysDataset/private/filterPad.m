function n = filterPad(type, cutoff, Fs, tol)
%filterPad  Samples after which a zero-phase Butterworth filter has forgotten an edge.
%   N = filterPad(TYPE, CUTOFF, FS, TOL): the 4th-order Butterworth filter
%   filterContinuous designs for TYPE ("highpass", "lowpass" or "bandpass")
%   and CUTOFF (Hz: a scalar, or [lo hi] for "bandpass") at the rate FS has
%   its slowest mode fall by its largest pole radius per sample, to TOL of
%   an edge after N samples. 0 without a filter (TYPE ""). A read padded by
%   N samples on both sides and trimmed after the filter agrees with the
%   filter over the whole recording to about TOL of the signal's size.
%   prepareICA pads its fit sample with TOL 1e-6. A high-pass alone gives
%   the padding it always had.
%
%   See also EphysDataset.prepareICA, EphysDataset.filterContinuous.

n = 0;
if type == ""
    return
end
switch type
    case "highpass", kind = 'high';
    case "lowpass",  kind = 'low';
    case "bandpass", kind = 'bandpass';
end
[~, p, ~] = butter(4, cutoff / (Fs / 2), kind);   % three outputs: zeros, poles, gain
n = max(0, ceil(log(tol) / log(max(abs(p)))));
end
