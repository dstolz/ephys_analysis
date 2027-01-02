function R = channelSpectra(x, Fs, o)
%channelSpectra  One channel's power spectrum and time-frequency map over a stretch of signal.
%   R = channelSpectra(X, FS) takes X, one channel's samples at FS Hz. The
%   mean of X over the stretch is taken off first and nothing else is: no
%   detrending, no filter, no normalization. R = channelSpectra(X, FS, O)
%   takes options as the fields of a struct O (each optional):
%       Spectrum   the power spectrum's method (default "welch"):
%                    "welch"       segments of WindowSec, overlapping by
%                                  Overlap percent, each under a periodic
%                                  Hann window, their spectra averaged
%                                  (pwelch)
%                    "multitaper"  the whole stretch under 2 NW - 1 Slepian
%                                  tapers (dpss, pmtm), at most 2^20 samples
%                    "fft"         one FFT of the whole stretch under a
%                                  periodic Hann window (periodogram)
%                    "none"        not worked out
%       Map        the time-frequency map's method (default "stft"):
%                    "stft"        the same segments, not averaged
%                                  (spectrogram)
%                    "multitaper"  each segment under 2 NW - 1 Slepian
%                                  tapers, averaged weighted by how well
%                                  each taper concentrates
%                    "wavelet"     the continuous wavelet transform (cwt,
%                                  Morse wavelet, 12 voices per octave),
%                                  which needs the Wavelet Toolbox
%                    "none"        not worked out
%       WindowSec  a segment's length (s; default 0.5), so that signals of
%                  different rates get bins of the same width, 1 / WindowSec
%                  Hz. Longer than the stretch, it is cut to it
%       Overlap    the overlap of neighboring segments (%; default 75, 0 to
%                  below 100)
%       NW         the multitaper time-halfbandwidth product (default 3, at
%                  least 1.5): each estimate is smoothed over +- NW / T Hz, T
%                  the segment's length (map) or the stretch's (spectrum)
%       FreqRange  [low high] Hz the wavelet transform covers (default
%                  [0 Inf]: all it can). The other methods ignore it
%       MaxColumns the most columns the map has (default 1000)
%
%   R has
%       f, pxx     the spectrum: [nF x 1] Hz, and the one-sided power
%                  spectral density, X's unit squared per Hz. Its sum times
%                  the bin width is about the variance of X
%       nAveraged  the segments (welch) or tapers (multitaper) averaged
%       map        the map, [] when none: t [1 x nT] s from X's first
%                  sample, each column's middle; f [nF x 1] Hz, ascending; S
%                  [nF x nT], never in dB; density, true when S is X's unit
%                  squared per Hz (stft, multitaper) and false when it is
%                  the squared magnitude of the wavelet coefficients, X's
%                  unit squared (a sine of amplitude A gives about A^2);
%                  columnSec, the time a column is taken over (wavelet: the
%                  time it is averaged over); averaged, the neighbors each
%                  column is the mean of (1 = none); coi [1 x nT], the
%                  wavelet's cone of influence (Hz: below it, the stretch's
%                  ends bias the value), [] otherwise
%       windowSec  the segment length used (s)
%       cut        true when WindowSec was cut to the stretch
%   Where the overlap gives more than MaxColumns columns the map's segments
%   overlap less, down to not at all; still too many are averaged in
%   groups. No sample is skipped (but for less than a column's at the end).
%
%   Errors: channelSpectra:Bad (an option or the rate), channelSpectra:Short
%   (a segment of fewer than 8 samples), channelSpectra:NotFinite (X has a
%   NaN or Inf, which would make every value NaN), channelSpectra:TooLong
%   (a multitaper spectrum or wavelet map of too many samples) and
%   channelSpectra:NoWavelet (no Wavelet Toolbox).
%
%   Needs the Signal Processing Toolbox (pwelch, pmtm, dpss, periodogram,
%   spectrogram, hann); the wavelet map, the Wavelet Toolbox (cwt).
%
%   See also SpectrumViewer, pwelch, pmtm, spectrogram, cwt.

if nargin < 3; o = struct(); end
o = withDefaults(o);
if ~(isnumeric(Fs) && isscalar(Fs) && isfinite(Fs) && Fs > 0)
    error('channelSpectra:Bad', 'The sample rate must be a positive number (Hz).');
end
x = double(x(:));
n = numel(x);
nWin = round(o.WindowSec * Fs);
cut = nWin > n;
nWin = min(nWin, n);
if nWin < 8
    error('channelSpectra:Short', ['A window of %d samples is too short for a spectrum (at least 8, ' ...
        '%.3g s at %g Hz).'], nWin, 8 / Fs, Fs);
end
if ~all(isfinite(x))
    error('channelSpectra:NotFinite', '%d of the %d samples are NaN or Inf.', nnz(~isfinite(x)), n);
end
x = x - mean(x);

R = struct('f', zeros(0, 1), 'pxx', zeros(0, 1), 'nAveraged', 0, 'map', [], 'windowSec', nWin / Fs, 'cut', cut);
nOver = min(nWin - 1, round(nWin * o.Overlap / 100));
switch o.Spectrum
    case 'welch'
        [p, f] = pwelch(x, hann(nWin, 'periodic'), nOver, nWin, Fs);
        R.nAveraged = floor((n - nOver) / (nWin - nOver));
    case 'multitaper'
        if n > 2 ^ 20
            error('channelSpectra:TooLong', ['A multitaper spectrum takes at most %.3g s at %g Hz: ' ...
                'show less time, or use Welch.'], 2 ^ 20 / Fs, Fs);
        end
        [E, V] = tapers(n, o.NW);
        [p, f] = pmtm(x, E, V, n, Fs);
        R.nAveraged = size(E, 2);
    case 'fft'
        [p, f] = periodogram(x, hann(n, 'periodic'), n, Fs);
        R.nAveraged = 1;
end
if ~strcmp(o.Spectrum, 'none')
    R.f = f(:);
    R.pxx = p(:);
end

switch o.Map
    case {'stft', 'multitaper'}
        R.map = segmentMap(x, Fs, nWin, nOver, o);
    case 'wavelet'
        R.map = waveletMap(x, Fs, o);
end
end


function M = segmentMap(x, Fs, nWin, nOver, o)
%segmentMap  The power density of each segment: under a Hann window, or averaged over Slepian tapers.
n = numel(x);
step = nWin - nOver;
if n > nWin   % longer steps, at most a whole segment, to keep to MaxColumns
    step = min(nWin, max(step, ceil((n - nWin) / max(1, o.MaxColumns - 1))));
end
if strcmp(o.Map, 'multitaper')
    [E, V] = tapers(nWin, o.NW);
else
    E = hann(nWin, 'periodic');
    V = 1;
end
S = 0;
for k = 1:size(E, 2)
    [~, f, t, P] = spectrogram(x, E(:, k), nWin - step, nWin, Fs, 'psd');
    S = S + V(k) / sum(V) * P;
end
[t, S, k] = groupColumns(reshape(t, 1, []), S, o.MaxColumns);
M = struct('t', t, 'f', f(:), 'S', S, 'density', true, 'columnSec', (nWin + (k - 1) * step) / Fs, ...
    'averaged', k, 'coi', []);
end


function M = waveletMap(x, Fs, o)
%waveletMap  The squared magnitude of the continuous wavelet transform over FreqRange.
if isempty(which('cwt')) || isempty(which('cwtfreqbounds'))
    error('channelSpectra:NoWavelet', 'The wavelet map needs the Wavelet Toolbox.');
end
n = numel(x);
voices = 12;
[lo, hi] = cwtfreqbounds(n, Fs);
lo = max(lo, o.FreqRange(1));
hi = min(hi, o.FreqRange(2));
if ~(hi > lo * 2 ^ (1 / voices))
    error('channelSpectra:Short', ['The wavelet map has no frequency between %g and %g Hz for a stretch of ' ...
        '%.3g s: show more time, or other frequencies.'], o.FreqRange(1), o.FreqRange(2), n / Fs);
end
rows = ceil(voices * log2(hi / lo)) + 1;
if n * rows > 2 ^ 25   % complex doubles: about half a GB
    error('channelSpectra:TooLong', ['The wavelet map takes at most %.3g s at %g Hz over these frequencies: ' ...
        'show less time, or a signal of a lower rate (the LFP).'], 2 ^ 25 / rows / Fs, Fs);
end
[W, f, coi] = cwt(x, Fs, 'FrequencyLimits', [lo hi], 'VoicesPerOctave', voices);
S = abs(W) .^ 2;
clear W
[f, i] = sort(f(:));
t = (0:n - 1) / Fs;
[t, S, k] = groupColumns(t, S(i, :), o.MaxColumns);
[~, coi] = groupColumns((0:n - 1) / Fs, reshape(coi, 1, []), o.MaxColumns);
M = struct('t', t, 'f', f, 'S', S, 'density', false, 'columnSec', k / Fs, 'averaged', k, 'coi', coi);
end


function [t, S, k] = groupColumns(t, S, most)
%groupColumns  At most MOST columns: each the mean of K neighbors (fewer than K at the end are left out).
k = ceil(numel(t) / most);
if k <= 1
    k = 1;
    return
end
m = floor(numel(t) / k);
t = mean(reshape(t(1:m * k), k, m), 1);
S = reshape(mean(reshape(S(:, 1:m * k), size(S, 1), k, m), 2), size(S, 1), m);
end


function [E, V] = tapers(n, nw)
%tapers  The 2 NW - 1 Slepian tapers of length N and their concentrations, the last few lengths kept.
persistent held
if isempty(held); held = {}; end
for i = 1:numel(held)
    if isequal(held{i}{1}, [n nw])
        E = held{i}{2};
        V = held{i}{3};
        return
    end
end
nw = min(nw, (n - 1) / 2);
k = max(1, floor(2 * nw) - 1);
[E, V] = dpss(n, nw, k);
V = V(:);
held = [{{[n nw], E, V}}, held(1:min(end, 3))];
end


function o = withDefaults(given)
%withDefaults  The options with those not given filled in, checked.
o = struct('Spectrum', 'welch', 'Map', 'stft', 'WindowSec', 0.5, 'Overlap', 75, 'NW', 3, ...
    'FreqRange', [0 Inf], 'MaxColumns', 1000);
names = fieldnames(given);
for i = 1:numel(names)
    if ~isfield(o, names{i})
        error('channelSpectra:Bad', 'There is no option %s.', names{i});
    end
    o.(names{i}) = given.(names{i});
end
o.Spectrum = char(o.Spectrum);
o.Map = char(o.Map);
number = @(v, lo, hi) isnumeric(v) && isscalar(v) && v >= lo && v < hi;
if ~any(strcmp(o.Spectrum, {'welch', 'multitaper', 'fft', 'none'}))
    error('channelSpectra:Bad', 'The spectrum''s method is welch, multitaper, fft or none, not "%s".', o.Spectrum);
elseif ~any(strcmp(o.Map, {'stft', 'multitaper', 'wavelet', 'none'}))
    error('channelSpectra:Bad', 'The map''s method is stft, multitaper, wavelet or none, not "%s".', o.Map);
elseif ~(number(o.WindowSec, 0, Inf) && o.WindowSec > 0)
    error('channelSpectra:Bad', 'The window must be a positive number of seconds.');
elseif ~number(o.Overlap, 0, 100)
    error('channelSpectra:Bad', 'The overlap must be from 0 to below 100 percent.');
elseif ~number(o.NW, 1.5, Inf)
    error('channelSpectra:Bad', 'The time-halfbandwidth product must be at least 1.5.');
elseif ~(isnumeric(o.FreqRange) && numel(o.FreqRange) == 2 && o.FreqRange(1) >= 0 && o.FreqRange(2) > o.FreqRange(1))
    error('channelSpectra:Bad', 'The frequency range must be [low high] Hz, high above low.');
elseif ~(number(o.MaxColumns, 1, Inf) && o.MaxColumns == round(o.MaxColumns))
    error('channelSpectra:Bad', 'MaxColumns must be a whole number, at least 1.');
end
end
