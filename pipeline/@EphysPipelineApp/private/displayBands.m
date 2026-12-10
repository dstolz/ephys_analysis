function B = displayBands(hp, lp)
%displayBands  The frequency bands the plots' band menus offer: SignalFilter's band-pass presets, then spikes.
%   B = displayBands() is a struct array, one per band in SignalFilter.presets'
%   order (delta, theta, alpha, beta, low gamma, high gamma, ripple), then
%   the spike band (300-6000 Hz, the plots' own), with
%   fields key ("theta", the menus' ItemsData), label ("Theta"), item
%   ("Theta (4-8 Hz)") and cutoff ([low high] Hz). The plots only draw with
%   them (the Visualize tab's Band, the Artifacts plot's Filter); every run
%   keeps its own filters.
%   B = displayBands(HP, LP) is the band whose edges are high-pass HP and
%   low-pass LP (Hz), empty when none is.
%
%   See also SignalFilter.presets, artViewFilter, buildVisualizeTab.

T = SignalFilter.presets();
T = T(T.Type == "bandpass", :);
% then the spike band, the plots' own: not a preset, since the analysis app's
% filters mostly take an LFP, sampled too slowly for it
key = [T.Name; "spike"];
label = [T.Label; "Spike"];
cutoff = [T.Cutoff; 300 6000];
B = struct('key', cellstr(key).', 'label', cellstr(label).', ...
    'item', cellstr(compose("%s (%g-%g Hz)", label, cutoff(:, 1), cutoff(:, 2))).', ...
    'cutoff', num2cell(cutoff, 2).');
if nargin == 2
    B = B(arrayfun(@(b) isequal(b.cutoff, [hp lp]), B));
end
end
