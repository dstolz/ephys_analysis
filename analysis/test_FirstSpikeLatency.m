classdef test_FirstSpikeLatency < matlab.unittest.TestCase
    %test_FirstSpikeLatency  firstSpikeLatency and responseOnset on hand-made and synthetic spike trains, figureLatencies, and the box plot statistics (latencyBoxStats).
    %   Spike trains and epochs built here on a 30 kHz sample grid (spikes
    %   at (k-1)/Fs, each epoch's event at its t0Continuous on the same
    %   clock), cut by spikePSTH with Raster=true as a figure's raster and
    %   PSTH panels cut them: known latencies (a spike in the event's own
    %   sample at 0, a spike before the event not counted with MinSec 0),
    %   an epoch with no spike in the window NaN, both bounds included to
    %   the sample, MaxSec Inf and past the window's end clipped to the
    %   raster's span, a negative MinSec, several units and Units=, the
    %   trial groups' counts (n, nEpochs), the stop mask (MaskAfterStop),
    %   the spike's time on the continuous clock, and the errors (no raster
    %   rows, a window that ends before it starts, a unit the raster lacks).
    %   latencyBoxStats against prctile and Tukey's fences by hand (the
    %   whiskers, the outliers, NaN left out, none and one value).
    %   The rules: "surprise" (Legendy & Salcman 1985) and "poisson"
    %   (Chase & Young 2007) by hand on planted trains (a burst trimmed of
    %   the spontaneous spike before it; the count's p reached at the
    %   second spike; the unit's and each trial's baseline rate; no
    %   baseline before the event is an error); then on synthetic Poisson
    %   trains with a known onset (a 20 Hz baseline, 250 Hz for 30 ms
    %   from 50 ms with 2 ms of jitter, 200 epochs, a fixed seed): each
    %   rule finds the onset within its tolerance, and in that noisy case
    %   the first-spike rule takes a spontaneous spike for the latency in
    %   most epochs where the Poisson rules rarely do. responseOnset: the
    %   CUSUM by hand on a planted histogram (its baseline mean and SD, the
    %   curve, the onset at the rise's first bin, a crossing that does not
    %   last passed over), the synthetic onset found within 5 ms (every
    %   epoch and each group) and no onset on a baseline alone.
    %   figureLatencies: one latency and one onset per unit for a raster
    %   and a PSTH on the same rows, handed to both, kept in the cache
    %   (an edit of the method takes the latencies again, not the onset).
    %   No fixture; the Poisson rules need the Statistics and Machine
    %   Learning Toolbox (poisscdf).
    %
    %   Usage:  runtests("test_FirstSpikeLatency")

    properties (Constant)
        Fs = 30000
    end

    methods (TestClassSetup)
        function paths(tc) %#ok<MANU>
            here = fileparts(mfilename('fullpath'));
            addpath(here);
            addpath(fullfile(fileparts(here), 'pipeline'));
        end
    end

    methods (Test)
        function knownLatencies(tc)
            [st, E] = tc.fixture();
            R = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=true);
            tc.verifyTrue(all(isnan(firstSpikeLatency(R).spikeTime), 'all'), 'without R.epochs no spike time');
            R.epochs = E;   % as a figure's layer has it (figurePointLayer)
            L = firstSpikeLatency(R);
            want = [10; 0; NaN; 250; 1; NaN] / 1000;   % ms, as planted (fixture)
            tc.verifySize(L.lat, [6 2]);
            tc.verifyEqual(L.lat(:, 1), want, 'AbsTol', 1e-12, ...
                'the first spike at or after 0: 10 ms; one in the event''s own sample at 0; none (NaN); 250 ms; 1 ms; none in the window');
            tc.verifyEqual(L.window, [0 0.3], 'AbsTol', 1e-12, 'MaxSec Inf: up to the raster''s end');
            tc.verifyEqual(L.units, [1 2]);
            tc.verifyEqual(L.spikeTime(:, 1), E.t0Continuous + want, 'AbsTol', 1e-12, 'the spike''s time on the continuous clock');
            tc.verifyEqual(L.lat(:, 2), [NaN; 0.05; 0.05; NaN; NaN; NaN], 'AbsTol', 1e-12, 'the second unit''s own first spikes');
            L2 = firstSpikeLatency(R, Units=2);
            tc.verifyEqual(L2.lat, L.lat(:, 2), 'Units= picks the raster''s units');
        end

        function boundsAreIncluded(tc)
            [st, E] = tc.fixture();
            R = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=true);
            Lmin = firstSpikeLatency(R, MinSec=0.010, MaxSec=0.2);
            tc.verifyEqual(Lmin.lat(1, 1), 0.010, 'AbsTol', 1e-12, 'a spike exactly at MinSec counts');
            Lmin2 = firstSpikeLatency(R, MinSec=0.010 + 1 / tc.Fs);
            tc.verifyEqual(Lmin2.lat(1, 1), 0.020, 'AbsTol', 1e-12, 'one sample after it, the next spike');
            Lmax = firstSpikeLatency(R, MaxSec=0.250);
            tc.verifyEqual(Lmax.lat(4, 1), 0.250, 'AbsTol', 1e-12, 'a spike exactly at MaxSec counts');
            Lmax2 = firstSpikeLatency(R, MaxSec=0.250 - 1 / tc.Fs);
            tc.verifyTrue(isnan(Lmax2.lat(4, 1)), 'one sample before it, none');
            Lneg = firstSpikeLatency(R, MinSec=-0.06);
            tc.verifyEqual(Lneg.lat(1, 1), -0.05, 'AbsTol', 1e-12, 'a negative MinSec finds a spike before the event');
            Lpt = firstSpikeLatency(R, MinSec=0, MaxSec=0);
            tc.verifyEqual(Lpt.lat(:, 1), [NaN; 0; NaN; NaN; NaN; NaN], 'AbsTol', 1e-12, 'a window of one instant: the spike on it');
            Lfar = firstSpikeLatency(R, MaxSec=5);
            tc.verifyEqual(Lfar.window, [0 0.3], 'AbsTol', 1e-12, 'MaxSec past the window: clipped to the raster''s span');
            tc.verifyEqual(Lfar.lat, firstSpikeLatency(R).lat, 'and the same latencies as Inf');
        end

        function groupsCounted(tc)
            [st, E] = tc.fixture();
            R = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=true);
            L = firstSpikeLatency(R);
            tc.verifyEqual(L.epochGroup, E.groupIndex);
            tc.verifyEqual(L.nEpochs, [3; 3], 'three epochs per group');
            tc.verifyEqual(L.n, [2 2; 2 0], 'per group and unit, the epochs with a first spike');
            tc.verifyEqual(L.groups.label, ["A"; "B"]);
        end

        function stopMask(tc)
            [st, E] = tc.fixture();
            E.t1 = E.t0 + 0.1;   % every epoch stops 100 ms after its event
            R = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=true, MaskAfterStop=true);
            L = firstSpikeLatency(R);
            tc.verifyEqual(L.lat(:, 1), [10; 0; NaN; NaN; 1; NaN] / 1000, 'AbsTol', 1e-12, ...
                'masked after the stop event: the 250 ms spike is gone, as from the raster');
        end

        function errors(tc)
            [st, E] = tc.fixture();
            R0 = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=false);
            tc.verifyError(@() firstSpikeLatency(R0), 'firstSpikeLatency:NoRaster');
            tc.verifyError(@() firstSpikeLatency(rmfield(R0, 'raster')), 'firstSpikeLatency:NoRaster');
            R = spikePSTH(st, E, Window=[-0.1 0.3], BinSec=0.01, Raster=true);
            tc.verifyError(@() firstSpikeLatency(R, MinSec=0.1, MaxSec=0.05), 'firstSpikeLatency:BadWindow');
            tc.verifyError(@() firstSpikeLatency(R, MinSec=NaN), 'firstSpikeLatency:BadWindow');
            tc.verifyError(@() firstSpikeLatency(R, Units=3), 'firstSpikeLatency:BadUnit');
        end

        function surpriseByHand(tc)
            % a baseline of 10 Hz (2 spikes in each epoch's 200 ms before the event), then in epoch 1 a lone spike at
            % 10 ms and a burst at 40-43 ms: the seed starts at the lone spike (its interval, 30 ms, is under 50 ms), the
            % burst grows to 43 ms, and shedding the lone spike raises the surprise, so the latency is 40 ms; epoch 2 has
            % only spaced spikes (none under 50 ms apart): no burst
            Fs = tc.Fs;
            [st, E] = tc.planted({[-150 -50 10 40 41 42 43], [-150 -50 20 120 220]}, Fs);
            R = spikePSTH(st, E, Window=[-0.2 0.3], BinSec=0.01, Raster=true);
            L = firstSpikeLatency(R, Method="surprise", Surprise=3, MinSpikes=3);
            tc.verifyEqual(L.rate, [10; 10], 'AbsTol', 1e-9, 'the unit''s baseline rate: 4 spikes in 2 x 200 ms');
            tc.verifyEqual(L.lat, [0.040; NaN], 'AbsTol', 1e-12, 'the burst''s first spike once the lone one is shed; no burst');
            S = @(n, T) -log10(poisscdf(n - 1, 10 * T, 'upper'));
            tc.verifyGreaterThan(S(4, 0.003), S(5, 0.033), 'by hand: the burst alone is the more surprising');
            Lhi = firstSpikeLatency(R, Method="surprise", Surprise=S(4, 0.003) + 0.1);
            tc.verifyTrue(all(isnan(Lhi.lat)), 'a threshold above the burst''s surprise: none');
            L1 = firstSpikeLatency(R);
            tc.verifyEqual(L1.lat, [0.010; 0.020], 'AbsTol', 1e-12, 'the first-spike rule takes the lone spike');
            tc.verifyEqual(L.method, "surprise");
            tc.verifyEqual(L.baseline, [-0.2 0], 'AbsTol', 1e-12, 'the baseline: the window before the event');
        end

        function poissonByHand(tc)
            % a baseline of 10 Hz; spikes at 5, 6, 7 ms: P(N >= 1) at 5 ms = 1 - exp(-0.05) = 0.049 > 0.01, P(N >= 2) at
            % 6 ms = 0.0018 < 0.01: the latency is the second spike, 6 ms
            Fs = tc.Fs;
            [st, E] = tc.planted({[-150 -50 5 6 7], [-150 -50 100 200]}, Fs);
            R = spikePSTH(st, E, Window=[-0.2 0.3], BinSec=0.01, Raster=true);
            L = firstSpikeLatency(R, Method="poisson", Alpha=0.01);
            tc.verifyEqual(L.lat, [0.006; NaN], 'AbsTol', 1e-12, 'the spike at which the count turns improbable; none');
            tc.verifyEqual(L.latFirst, [0.005; NaN], 'AbsTol', 1e-12, 'latFirst: the first spike of the run (5 and 6 ms, 1 ms apart); none');
            L05 = firstSpikeLatency(R, Method="poisson", Alpha=0.05);
            tc.verifyEqual(L05.lat(1), 0.005, 'AbsTol', 1e-12, 'alpha 0.05: the first spike already (p 0.049)');
            Lt = firstSpikeLatency(R, Method="poisson", BaselineRate="trial", Baseline=[-0.1 0]);
            tc.verifyEqual(Lt.rate, [10; 10], 'AbsTol', 1e-9, 'each trial''s own rate: one spike in its 100 ms');
            Lw = firstSpikeLatency(R, Method="poisson", Baseline=[-0.04 0]);
            tc.verifyEqual(Lw.rate, [0; 0], 'a baseline window with no spike: rate 0');
            tc.verifyEqual(Lw.lat, [0.005; 0.1], 'AbsTol', 1e-12, 'at rate 0 any spike is improbable: the first one');
            R0 = spikePSTH(st, E, Window=[0 0.3], BinSec=0.01, Raster=true);
            tc.verifyError(@() firstSpikeLatency(R0, Method="poisson"), 'firstSpikeLatency:NoBaseline');
            tc.verifyError(@() firstSpikeLatency(R0, Method="surprise"), 'firstSpikeLatency:NoBaseline');
            tc.verifyEqual(firstSpikeLatency(R0).lat, [0.005; 0.1], 'AbsTol', 1e-12, 'the first-spike rule needs no baseline');
        end

        function poissonRun(tc)
            % a baseline of 10 Hz (mean interval 100 ms: the run's intervals are under 50 ms); in epoch 1 a lone spike at
            % 20 ms, then a dense run from 200 ms. The count since 0 first has P(N >= k) < 0.01 at the 7th spike, 205 ms
            % (P(N >= 7 | 2.05) = 0.0056; at 204 ms P(N >= 6 | 2.04) = 0.018): that is lat; the run it makes starts at
            % 200 ms (the interval after the lone spike, 180 ms, is too long): latFirst. Epoch 2 has one spike: none
            Fs = tc.Fs;
            [st, E] = tc.planted({[-150 -50 20 200 201 202 203 204 205 206], [-150 -50 100]}, Fs);
            R = spikePSTH(st, E, Window=[-0.2 0.3], BinSec=0.01, Raster=true);
            L = firstSpikeLatency(R, Method="poisson", Alpha=0.01);
            tc.verifyEqual(L.rate, [10; 10], 'AbsTol', 1e-9);
            tc.verifyEqual(L.lat, [0.205; NaN], 'AbsTol', 1e-12, 'lat: the significance spike');
            tc.verifyEqual(L.latFirst, [0.200; NaN], 'AbsTol', 1e-12, 'latFirst: the first spike of the run, after the lone one');
            P = @(n, mu) poisscdf(n - 1, mu, 'upper');   % P(N >= n), N Poisson with mean mu
            tc.verifyLessThan(P(7, 2.05), 0.01);
            tc.verifyGreaterThan(P(6, 2.04), 0.01);
            Lw = firstSpikeLatency(R, Method="poisson", Baseline=[-0.04 0]);   % rate 0: every interval is short, any spike improbable
            tc.verifyEqual(Lw.lat(1), 0.020, 'AbsTol', 1e-12, 'at rate 0 the first spike is the significance spike');
            tc.verifyEqual(Lw.latFirst(1), 0.020, 'AbsTol', 1e-12, 'and the run''s first');
            for m = ["first" "surprise"]
                Lm = firstSpikeLatency(R, Method=m);
                tc.verifyEqual(Lm.latFirst, Lm.lat, ['latFirst is lat for ' char(m)]);
            end
        end

        function matchesPerSpikeReference(tc)
            % the vectorized gammainc against the per-spike poisscdf calls it replaced: the same probabilities, the same
            % latencies and runs on synthetic trains (a 250 Hz response, and a weak one with MinSpikes 2)
            [n, mu] = ndgrid(1:25, [0 1e-4 0.01 0.3 1 4.5 20]);
            pOld = poisscdf(n - 1, mu, 'upper');
            pNew = gammainc(mu, n, 'lower');
            tc.verifyLessThan(max(abs(pNew(:) - pOld(:)) ./ max(pOld(:), realmin)), 1e-9, 'gammainc(mu, n, ''lower'') is P(N >= n)');
            R = tc.synthetic(250);
            R2 = tc.synthetic(60, 3);
            cases = {R, "poisson", {}; R, "surprise", {}; R2, "surprise", {'MinSpikes', 2, 'Surprise', 2}; ...
                R2, "poisson", {'BaselineRate', "trial", 'Alpha', 0.05}};
            for c = 1:size(cases, 1)
                Rc = cases{c, 1};
                args = [{'Method', cases{c, 2}}, cases{c, 3}];
                L = firstSpikeLatency(Rc, args{:});
                o = struct(args{:});
                if isfield(o, 'Alpha'); alpha = o.Alpha; else; alpha = 0.01; end
                if isfield(o, 'MinSpikes'); minSpikes = o.MinSpikes; else; minSpikes = 3; end
                if isfield(o, 'Surprise'); thresh = o.Surprise; else; thresh = 3; end
                t = Rc.raster(1).times;
                ep = Rc.raster(1).epoch;
                nE = numel(Rc.epochGroup);
                ref = NaN(nE, 1);
                refFirst = NaN(nE, 1);
                for e = 1:nE
                    te = sort(t(ep == e & t >= L.window(1) - 1e-9 & t <= L.window(2) + 1e-9));
                    if isempty(te); continue; end
                    if cases{c, 2} == "poisson"
                        [ref(e), refFirst(e)] = test_FirstSpikeLatency.countOnsetPerSpike(te, L.rate(e), L.window(1), alpha);
                    else
                        ref(e) = test_FirstSpikeLatency.burstOnsetPerSpike(te, L.rate(e), minSpikes, thresh);
                        refFirst(e) = ref(e);
                    end
                end
                tc.verifyEqual(L.lat, ref, 'AbsTol', 1e-12, sprintf('case %d: lat equals the per-spike poisscdf version', c));
                tc.verifyEqual(L.latFirst, refFirst, 'AbsTol', 1e-12, sprintf('case %d: latFirst too', c));
                tc.verifyGreaterThan(nnz(isfinite(ref)), 20, sprintf('case %d: latencies were found to compare', c));
            end
        end

        function noisyOnset(tc)
            % synthetic trains, a known onset: each rule within its tolerance, and the Poisson rules' benefit
            [R, truth, onset] = tc.synthetic(250);
            L1 = firstSpikeLatency(R).lat;
            L2 = firstSpikeLatency(R, Method="surprise").lat;
            L3 = firstSpikeLatency(R, Method="poisson").lat;
            exact = @(x) mean(abs(x - truth) < 5e-4);
            early = @(x) mean(x < truth - 5e-4);
            tc.verifyGreaterThan(early(L1), 0.4, 'noisy: the first-spike rule takes a spontaneous spike in most epochs');
            tc.verifyLessThan(early(L2), 0.3, 'Poisson surprise: few spontaneous spikes taken');
            tc.verifyLessThan(early(L3), 0.1, 'Poisson count: fewer still');
            tc.verifyGreaterThan(exact(L2), exact(L1) + 0.2, 'Poisson surprise finds the first response spike far more often');
            tc.verifyLessThan(abs(median(L2 - truth, 'omitnan')), 1e-3, 'Poisson surprise: its median error under 1 ms');
            tc.verifyLessThan(abs(median(L2, 'omitnan') - onset), 0.006, 'Poisson surprise: the median latency within 6 ms of the onset');
            lag = median(L3 - truth, 'omitnan');
            tc.verifyTrue(lag >= 0 && lag < 0.02, sprintf(['Poisson count: at or after the first response spike, the ' ...
                'count''s detection lag under 20 ms (%.1f ms)'], 1000 * lag));
            tc.verifyLessThan(abs(median(L1, 'omitnan') - onset), 0.04, 'sanity: the first-spike rule''s median is far from it too');
            tc.verifyGreaterThan(abs(median(L1, 'omitnan') - onset), 0.006, 'the first-spike rule''s median misses the onset');
            tc.verifyLessThan(mean(isnan(L2)) + mean(isnan(L3)), 0.3, 'few epochs without a latency');
        end

        function cusumByHand(tc)
            % a planted histogram of 10 ms bins over 10 epochs: before the event 1, 3, 1, 3, ... spikes a bin (10 and 30
            % spikes/s: mean 20, SD 10.54), then 2 a bin for 20 ms and 12 a bin after: the CUSUM (allowance 1 SD) stays
            % 0, rises in the 20-30 ms bin past 5 SD and stays: the onset is 20 ms
            nE = 10;
            counts = [repmat([1 3], 1, 10) 2 2 12 12 12 12 12 12 12 12];   % bins of [-0.2 0.2]
            [R, edges] = tc.histogramRaster(counts, nE, -0.2, 0.01);
            O = responseOnset(R, BinSec=0.01, Threshold=5, Drift=1, SustainSec=0.01, MaxSec=0.2);
            x = counts / (nE * 0.01);
            m = mean(x(1:20));
            s = std(x(1:20));
            z = (x(21:end) - m) / s - 1;
            C = zeros(numel(z), 1);
            c = 0;
            for i = 1:numel(z); c = max(0, c + z(i)); C(i) = c; end
            tc.verifyEqual(O.baselineMean, m, 'AbsTol', 1e-9, 'the baseline mean: 20 spikes/s');
            tc.verifyEqual(O.baselineSD, s, 'AbsTol', 1e-9, 'the baseline SD');
            tc.verifyEqual(O.t, edges(21:end-1).', 'AbsTol', 1e-12, 'the bins searched: from the event');
            tc.verifyEqual(O.cusum, C, 'AbsTol', 1e-9, 'Page''s CUSUM in baseline SDs, less the allowance');
            tc.verifyEqual(O.onset, 0.02, 'AbsTol', 1e-12, 'the onset: the rise''s first bin');
            tc.verifyEqual(O.groupOnset, 0.02, 'AbsTol', 1e-12, 'one group: the same');
            % a crossing that does not last: one bin of 12 at 0-10 ms, then the baseline again, then the response at 100 ms
            counts2 = [repmat([1 3], 1, 10) 12 2 2 2 2 2 2 2 2 2 12 12 12 12 12 12 12 12 12 12];
            R2 = tc.histogramRaster(counts2, nE, -0.2, 0.01);
            O2 = responseOnset(R2, BinSec=0.01, Threshold=5, Drift=1, SustainSec=0.02);
            tc.verifyEqual(O2.onset, 0.1, 'AbsTol', 1e-12, 'a crossing that falls back is passed over');
            O3 = responseOnset(R2, BinSec=0.01, Threshold=5, Drift=1, SustainSec=0);
            tc.verifyEqual(O3.onset, 0, 'AbsTol', 1e-12, 'without a sustain the first crossing counts');
            tc.verifyError(@() responseOnset(R2, Baseline=[0.5 0.6]), 'responseOnset:NoBaseline');
            tc.verifyError(@() responseOnset(R2, MinSec=0.1, MaxSec=0.05), 'responseOnset:BadWindow');
        end

        function syntheticOnset(tc)
            [R, ~, onset] = tc.synthetic(250);
            O = responseOnset(R);
            tc.verifyLessThan(abs(O.onset - onset), 0.005, sprintf('the CUSUM onset within 5 ms of the onset (%.1f ms)', 1000 * O.onset));
            tc.verifyLessThan(max(abs(O.groupOnset - onset)), 0.006, 'each group''s onset within 6 ms of it');
            Ow = responseOnset(tc.synthetic(80));
            tc.verifyLessThan(abs(Ow.onset - onset), 0.006, 'a weaker response (80 Hz) too');
            n = 0;
            for k = 1:10
                O0 = responseOnset(tc.synthetic(0, k));
                n = n + any(isfinite([O0.onset; O0.groupOnset(:)]));
            end
            tc.verifyEqual(n, 0, 'no onset on a baseline alone (10 synthetic runs, every epoch and each group)');
        end

        function sparseUnitNoOnset(tc)
            % a sparse unit (0.6 Hz over 40 epochs: 0.05 spikes per 2 ms bin of the pooled histogram) with a clustered pair
            % of spontaneous spikes, 1 ms apart in one epoch after the event: the baseline's SD is tiny, so the CUSUM alone
            % finds an onset in some runs; the gate (a signed rank test across the epochs) in far fewer, and none when the
            % epochs show no change
            tc.assumeTrue(license('test', 'Statistics_Toolbox') && exist('signrank', 'file') > 0, 'needs signrank');
            nE = 40;
            row0 = 30001 + (0:nE - 1).' * 60000;
            t0 = (row0 - 1) / tc.Fs;
            E = test_FirstSpikeLatency.epochs(t0, ones(nE, 1));
            nNone = 0;
            nGate = 0;
            for seed = 1:30
                rs = RandStream('mt19937ar', 'Seed', seed);
                s = [];
                for e = 1:nE
                    s = [s; t0(e) + test_FirstSpikeLatency.poissonTrain(rs, 0.6, -0.5, 0.5)]; %#ok<AGROW>
                end
                s = sort(round([s; t0(7) + 0.2 + [0; 0.001]] * tc.Fs) / tc.Fs);
                R = spikePSTH({s}, E, Window=[-0.5 0.5], BinSec=0.002, Raster=true);
                O0 = responseOnset(R, Gate="none");
                O1 = responseOnset(R);
                tc.verifyEqual(O1.settings.Gate, "evoked");
                if isfinite(O1.onset); tc.verifyEqual(O1.onset, O0.onset, 'the gate only removes an onset'); end
                tc.verifyEqual(O0.cusum, O1.cusum, 'the curve is the same either way');
                nNone = nNone + isfinite(O0.onset);
                nGate = nGate + isfinite(O1.onset);
            end
            tc.verifyGreaterThanOrEqual(nNone, 3, 'the CUSUM alone finds an onset in some of the sparse runs');
            tc.verifyLessThanOrEqual(nGate, nNone / 2, sprintf('the gate leaves %d of the %d', nGate, nNone));
        end

        function onsetDirection(tc)
            % 10 epochs at about 220 spikes/s (20 and 24 spikes in turn per 10 ms bin of the pooled histogram), then silence
            nE = 10;
            counts = [repmat([20 24], 1, 10) zeros(1, 10)];   % bins of [-0.2 0.2]
            R = tc.histogramRaster(counts, nE, -0.2, 0.01);
            args = {'BinSec', 0.01, 'SustainSec', 0.01, 'MaxSec', 0.2};
            Ou = responseOnset(R, args{:});
            Od = responseOnset(R, args{:}, Direction="down");
            Ob = responseOnset(R, args{:}, Direction="both");
            tc.verifyTrue(isnan(Ou.onset), 'up: a fall is not a rise');
            tc.verifyEqual(Od.onset, 0, 'AbsTol', 1e-12, 'down: the fall at the event');
            tc.verifyEqual(Ob.onset, 0, 'AbsTol', 1e-12, 'both: the first departure either way');
            tc.verifyTrue(all(Od.cusum >= 0) && Od.cusum(1) > 5 && all(Ou.cusum == 0), 'the CUSUM of the fall, and none of the rise');
            tc.verifyEqual(Od.settings.Direction, "down");
            tc.verifyLessThan(Od.gateP, 0.05, 'every epoch fell: the gate''s p');
            Odn = responseOnset(R, args{:}, Direction="down", Gate="none");
            tc.verifyEqual(Odn.onset, 0, 'AbsTol', 1e-12);
            tc.verifyTrue(isnan(Odn.gateP), 'no gate, no p');
            % the CUSUM by Z = cumsum(z), C = Z - min(0, cummin(Z)) equals Page's loop
            x = [repmat([1 3], 1, 10) 2 2 12 12 12 12 12 12 12 12] / (nE * 0.01);
            m = mean(x(1:20));
            sd = std(x(1:20));
            z = (x(21:end) - m) / sd - 1;
            Z = cumsum(z);
            C = Z.' - min(0, cummin(Z.'));
            c = 0;
            L = zeros(size(z));
            for i = 1:numel(z); c = max(0, c + z(i)); L(i) = c; end
            tc.verifyEqual(C(:), L(:), 'AbsTol', 1e-9);
        end

        function onsetStopMask(tc)
            % masked after a stop at 100 ms: the bins from there on are averaged over no epoch, not counted as silence.
            % spikePSTH's masked result is made by hand: no spike after the stop, R.epochStop and MaskAfterStop
            tc.assumeTrue(license('test', 'Statistics_Toolbox') && exist('signrank', 'file') > 0, 'needs signrank');
            nE = 10;
            args = {'BinSec', 0.01, 'SustainSec', 0.01};
            % a response of 12 spikes a bin up to the stop, in a window to 500 ms: every epoch's rate rises (by hand: by 50
            % to 150 spikes/s), so the gate's p is 2 / 2^10
            R = tc.histogramRaster([repmat([1 3], 1, 10) repmat(12, 1, 10) zeros(1, 40)], nE, -0.2, 0.01);
            R.params.MaskAfterStop = true;
            R.epochStop = repmat(0.1, nE, 1);
            O = responseOnset(R, args{:});
            tc.verifyEqual(O.onset, 0, 'AbsTol', 1e-12, 'the response''s onset passes the gate');
            tc.verifyEqual(O.gateP, 2 / 2 ^ nE, 'AbsTol', 1e-9);
            tc.verifyEqual(O.groupOnset, 0, 'AbsTol', 1e-12);
            tc.verifyEqual(isnan(O.cusum), O.t > 0.1 - 1e-6, 'the CUSUM is NaN from where no epoch is left');
            % a steady unit: its stop is not a fall
            R = tc.histogramRaster([repmat([20 24], 1, 15) zeros(1, 40)], nE, -0.2, 0.01);
            R.epochStop = repmat(0.1, nE, 1);
            Od = responseOnset(R, args{:}, Direction="down");
            tc.verifyEqual(Od.onset, 0.1, 'AbsTol', 1e-12, 'not masked: silence from 100 ms on is a fall');
            Rm = R;
            Rm.params.MaskAfterStop = true;
            Om = responseOnset(Rm, args{:}, Direction="down");
            tc.verifyTrue(isnan(Om.onset), 'masked after the stop: no fall there');
            % the two in one figure: the mask is part of what the onset is taken from
            lay = @(x) struct('name', "", 'skip', "", 'R', x);
            P = struct('id', {"psth_1" "psth_2"}, 'skip', "", 'layers', {lay(R) lay(Rm)});
            o = struct('latencyBox', struct('enabled', false), 'display', "trace", 'onsetLine', "unit");
            L0 = EphysAnalysisConfig.defaults("Latency");
            L0.cusumBinSec = 0.01;
            L0.cusumSustainSec = 0.01;
            L0.cusumDirection = "down";
            spec = struct('panels', struct('id', {"psth_1" "psth_2"}, 'type', {"psth" "psth"}, 'options', {o o}), 'latency', L0);
            P1 = figureLatencies(spec, P);
            tc.verifyEqual(P1(1).layers(1).R.onset.onset, 0.1, 'AbsTol', 1e-12, 'the panel that is not masked');
            tc.verifyTrue(isnan(P1(2).layers(1).R.onset.onset), 'and the masked one, though their spikes are the same');
            % nine epochs stop at 100 ms and one goes on: its two spikes, a bin each, are measured against the SD of a bin
            % over one epoch, sqrt(10) times the baseline's: no onset
            R = tc.histogramRaster([repmat([1 3], 1, 10) repmat(2, 1, 10) zeros(1, 40)], nE, -0.2, 0.01);
            R.raster(1).times = [R.raster(1).times(:); 0.105; 0.115];
            R.raster(1).epoch = [R.raster(1).epoch(:); 10; 10];
            R.params.MaskAfterStop = true;
            R.epochStop = [repmat(0.1, nE - 1, 1); NaN];
            O = responseOnset(R, args{:}, Gate="none");
            z = (100 - 20) / std(repmat([10 30], 1, 10)) / sqrt(10) - 1;
            tc.verifyEqual(O.cusum(1:12), [zeros(10, 1); z; 2 * z], 'AbsTol', 1e-9, 'one spike in a bin over one epoch: 100 spikes/s');
            tc.verifyTrue(isnan(O.onset));
        end

        function mergedSessionsBaseline(tc)
            % two sessions of two epochs, a unit each (10 and 5 spikes/s before the event), pooled: each unit's baseline is
            % its own session's, not spread over the other session's epochs
            trains = {{[-150 -50 5 6 7], [-150 -50 100 200]}, {[-100 50], -100}};
            Rs = cell(1, 2);
            for k = 1:2
                [st, E] = tc.planted(trains{k}, tc.Fs);
                Rs{k} = spikePSTH(st, E, Window=[-0.2 0.3], BinSec=0.01, Raster=true);
                Rs{k}.epochs = E;
            end
            R = combineSessions(Rs, table(["k1"; "k2"], 'VariableNames', {'key'}));
            tc.verifyEqual(numel(R.raster), 2);
            % alpha 0.03: at 10 spikes/s the first spike (5 ms, p 0.049) is not improbable; at half that (p 0.025) it would be
            L = firstSpikeLatency(R, Method="poisson", Alpha=0.03);
            tc.verifyEqual(L.rate(1:2, 1), [10; 10], 'AbsTol', 1e-9, 'unit 1: 4 spikes in its own 2 x 200 ms');
            tc.verifyEqual(L.rate(3:4, 2), [5; 5], 'AbsTol', 1e-9, 'unit 2: 2 spikes in its own 2 x 200 ms');
            tc.verifyEqual(L.lat(:, 1), [0.006; NaN; NaN; NaN], 'AbsTol', 1e-12, 'the latency is the session''s own');
            L1 = firstSpikeLatency(Rs{1}, Method="poisson", Alpha=0.03);
            tc.verifyEqual(L.lat(1:2, 1), L1.lat, 'AbsTol', 1e-12);
            O = responseOnset(R, BinSec=0.01, Gate="none");
            tc.verifyEqual(O.baselineMean, [10 5], 'AbsTol', 1e-9, 'responseOnset''s baseline too');
        end

        function figureOncePerUnit(tc)
            % a raster with its marks and a PSTH with its box plot and group onsets on the same rows: one latency and one
            % onset taken, both panels handed them; an edit of the method takes the latencies again, the onset kept
            R = tc.synthetic(250);
            lay = struct('name', "", 'skip', "", 'R', R);
            P = struct('id', {"raster_1" "psth_1"}, 'skip', "", 'layers', {lay lay});
            o1 = struct('firstSpike', struct('enabled', true), 'rasterSort', "", 'onsetLine', "off");
            o2 = struct('latencyBox', struct('enabled', true), 'display', "trace", 'onsetLine', "groups");
            spec = struct('panels', struct('id', {"raster_1" "psth_1"}, 'type', {"raster" "psth"}, 'options', {o1 o2}), ...
                'latency', EphysAnalysisConfig.defaults("Latency"));
            C = struct('on', true, 'pool', [], 'dataset', "d", ...
                'K', struct('kind', {}, 'dataset', {}, 'key', {}, 'value', {}, 'bytes', {}, 'from', {}));
            [P1, S1, C1] = figureLatencies(spec, P, C);
            made = @(K, kind) nnz([K.kind] == kind & [K.from] == 0);
            tc.verifyEqual([made(C1.K, "latency") made(C1.K, "onset")], [1 1], 'one latency and one onset for the unit');
            tc.verifyEqual(P1(1).layers(1).R.latency, P1(2).layers(1).R.latency, 'both panels hold the one latency');
            tc.verifyFalse(isfield(P1(1).layers(1).R, 'onset'), 'the raster draws no onset: none handed to it');
            tc.verifyTrue(isfield(P1(2).layers(1).R, 'onset') && P1(2).layers(1).R.onset.why == "", 'the PSTH''s onset');
            tc.verifyEqual(numel(S1.entries), 1, 'F.latency: one entry, the unit');
            tc.verifyEqual(S1.entries.panels, ["raster_1" "psth_1"], 'read by both panels');
            L = firstSpikeLatency(R);
            tc.verifyEqual(P1(1).layers(1).R.latency.lat, L.lat, 'the block''s rule: the first spike, 0 to the end');
            spec2 = spec;
            spec2.latency.method = "surprise";
            C2 = C;
            C2.pool = C1.K;
            [P2, ~, C2] = figureLatencies(spec2, P, C2);
            tc.verifyEqual([made(C2.K, "latency") made(C2.K, "onset")], [1 0], 'a method edit: the latencies again, the onset kept');
            tc.verifyEqual(P2(2).layers(1).R.latency.lat, firstSpikeLatency(R, Method="surprise").lat);
            spec3 = spec;
            spec3.latency.baseline = "window";
            spec3.latency.baselineWindow = [5 6];   % past the window: no baseline, said in why
            P3 = figureLatencies(spec3, P);
            tc.verifyTrue(P3(1).layers(1).R.latency.why == "" && contains(P3(2).layers(1).R.onset.why, "baseline"), ...
                'the first-spike rule needs no baseline; the onset says why it has none');
        end

        function boxStatistics(tc)
            v = [0.012 0.015 0.011 NaN 0.020 0.013 0.090 0.014 0.016 -0.040 0.018].';
            B = latencyBoxStats(v);
            x = v(isfinite(v));
            q = prctile(x, [25 50 75]);
            iq = q(3) - q(1);
            f = [q(1) - 1.5 * iq, q(3) + 1.5 * iq];
            in = x >= f(1) & x <= f(2);
            tc.verifyEqual(B.n, 10, 'NaN (no first spike) left out');
            tc.verifyEqual(B.q, q(:).', 'AbsTol', 1e-15, 'the quartiles and the median are prctile''s');
            tc.verifyEqual(B.iqr, iq, 'AbsTol', 1e-15);
            tc.verifyEqual(B.fences, f, 'AbsTol', 1e-15, 'Tukey''s fences: 1.5 IQR beyond the box');
            tc.verifyEqual(B.whiskers, [min(x(in)) max(x(in))], 'the whiskers: the most extreme values inside the fences');
            tc.verifyEqual(B.outliers, sort(x(~in)), 'the outliers: the values beyond them, ascending');
            tc.verifyEqual(B.outliers, [-0.040; 0.090]);
            B0 = latencyBoxStats(NaN(3, 1));
            tc.verifyEqual(B0.n, 0);
            tc.verifyTrue(all(isnan([B0.q B0.whiskers])) && isempty(B0.outliers), 'no value: NaN, no outlier');
            B1 = latencyBoxStats(0.02);
            tc.verifyEqual([B1.q B1.whiskers], repmat(0.02, 1, 5), 'one value: box, median and whiskers on it');
            tc.verifyEmpty(B1.outliers);
        end
    end

    methods (Static)
        function [st, E] = planted(perEpoch, Fs)
            %planted  One unit's spikes planted in ms from each epoch's event (cell PERPEOCH), epochs 2 s apart, one group.
            nE = numel(perEpoch);
            row0 = 30001 + (0:nE - 1).' * 60000;
            t0 = (row0 - 1) / Fs;
            s = [];
            for e = 1:nE
                s = [s; (row0(e) - 1 + round(perEpoch{e}(:) * Fs / 1000)) / Fs]; %#ok<AGROW>
            end
            st = {sort(s)};
            E = test_FirstSpikeLatency.epochs(t0, ones(nE, 1));
        end

        function [t, tFirst] = countOnsetPerSpike(te, r, lo, alpha)
            %countOnsetPerSpike  firstSpikeLatency's "poisson" rule as it was written first: poisscdf over the epoch's spikes, the run by a walk back.
            t = NaN; tFirst = NaN;
            te = te(:);
            p = poisscdf((1:numel(te)).' - 1, r * max(0, te - lo), 'upper');
            at = find(p < alpha, 1);
            if isempty(at); return; end
            t = te(at);
            j = at;
            while j > 1 && te(j) - te(j - 1) < 1 / (2 * r); j = j - 1; end
            tFirst = te(j);
        end

        function t = burstOnsetPerSpike(te, r, minSpikes, thresh)
            %burstOnsetPerSpike  firstSpikeLatency's "surprise" rule as it was written first: one poisscdf call per candidate spike.
            S = @(a, b) -log10(poisscdf(b - a, r * (te(b) - te(a)), 'upper'));
            t = NaN;
            n = numel(te);
            if n < minSpikes; return; end
            te = te(:);
            short = 1 / (2 * r);
            isi = diff(te);
            for i = 1:n - minSpikes + 1
                if any(isi(i:i + minSpikes - 2) >= short); continue; end
                a = i;
                b = i + minSpikes - 1;
                best = S(a, b);
                j = b + 1;
                miss = 0;
                while j <= n && miss < 10
                    s = S(a, j);
                    if s > best; best = s; b = j; miss = 0; else; miss = miss + 1; end
                    j = j + 1;
                end
                while b - a + 1 > minSpikes
                    s = S(a + 1, b);
                    if s > best; best = s; a = a + 1; else; break; end
                end
                if best >= thresh; t = te(a); return; end
            end
        end

        function E = epochs(t0, g)
            %epochs  epochTable's columns for events at T0 (s on the spikes' clock), groups G (labels A, B).
            nE = numel(t0);
            labels = ["A"; "B"];
            E = table((1:nE).', (1:nE).', t0, t0, NaN(nE, 1), t0 - 0.5, t0 + 1, repmat(1.5, nE, 1), true(nE, 1), ...
                false(nE, 1), g, labels(g), 'VariableNames', {'epoch', 'trial', 't0', 't0Continuous', 't1', 'tStart', ...
                'tStop', 'duration', 'complete', 'artifact', 'groupIndex', 'group'});
        end

        function [R, truth, onset] = synthetic(respHz, seed)
            %synthetic  200 epochs (groups A, B) of a 20 Hz Poisson unit and, from 50 ms (2 ms jitter), RESPHZ for 30 ms.
            %   TRUTH: each epoch's first response spike (NaN: none); R: spikePSTH over [-0.2 0.3] s with its rows.
            if nargin < 2; seed = 0; end
            rs = RandStream('mt19937ar', 'Seed', 17 + seed);
            Fs = test_FirstSpikeLatency.Fs;
            nE = 200;
            onset = 0.05;
            row0 = 30001 + (0:nE - 1).' * 60000;
            t0 = (row0 - 1) / Fs;
            g = 1 + mod((0:nE - 1).', 2);
            st = [];
            truth = NaN(nE, 1);
            for e = 1:nE
                s = test_FirstSpikeLatency.poissonTrain(rs, 20, -1, 1);
                if respHz > 0
                    on = onset + 0.002 * randn(rs);
                    b = test_FirstSpikeLatency.poissonTrain(rs, respHz, on, on + 0.03);
                    b = round(b * Fs) / Fs;
                    if ~isempty(b); truth(e) = min(b); end
                    s = [s; b]; %#ok<AGROW>
                end
                st = [st; t0(e) + round(s * Fs) / Fs]; %#ok<AGROW>
            end
            R = spikePSTH({sort(st)}, test_FirstSpikeLatency.epochs(t0, g), Window=[-0.2 0.3], BinSec=0.01, Raster=true);
        end

        function t = poissonTrain(rs, hz, a, b)
            %poissonTrain  A Poisson train of rate HZ in [A, B) s (exponential intervals from the stream RS).
            t = zeros(0, 1);
            x = a - log(rand(rs)) / hz;
            while x < b
                t(end+1, 1) = x; %#ok<AGROW>
                x = x - log(rand(rs)) / hz;
            end
        end

        function [R, edges] = histogramRaster(counts, nE, lo, b)
            %histogramRaster  Raster rows over NE epochs whose bins of B s from LO hold COUNTS spikes (spread inside the bin, epoch by epoch).
            Fs = test_FirstSpikeLatency.Fs;
            edges = lo + (0:numel(counts)) * b;
            t = [];
            ep = [];
            for k = 1:numel(counts)
                i = (1:counts(k)).';
                t = [t; edges(k) + b * (i - 0.5) / counts(k)]; %#ok<AGROW>   % spread inside the bin
                ep = [ep; mod(i - 1, nE) + 1]; %#ok<AGROW>
            end
            row0 = 30001 + (0:nE - 1).' * 60000;
            t0 = (row0 - 1) / Fs;
            st = sort(t0(ep) + t);
            R = spikePSTH({st}, test_FirstSpikeLatency.epochs(t0, ones(nE, 1)), Window=[edges(1) edges(end)], BinSec=b, Raster=true);
        end

        function [st, E] = fixture()
            %fixture  Six epochs (groups A, A, A, B, B, B) 2 s apart on a 30 kHz grid, two units with planted spikes.
            %   Unit 1, per epoch, in samples from the event: 1: -1500 (-50 ms),
            %   300 (10 ms), 600 (20 ms); 2: 0 (the event's own sample), 90;
            %   3: none in [0 0.3] s (one at -60 ms, one at 400 ms, outside);
            %   4: 7500 (250 ms); 5: 30 (1 ms), 3000; 6: none. Unit 2: 1500
            %   (50 ms) in epochs 2 and 3 only.
            Fs = test_FirstSpikeLatency.Fs;
            nE = 6;
            row0 = 30001 + (0:nE - 1).' * 60000;   % each event's sample
            t0 = (row0 - 1) / Fs;                  % on the spikes' clock: sample k at (k-1)/Fs
            g = [1; 1; 1; 2; 2; 2];
            planted = {[-1500 300 600], [0 90], [-1800 12000], 7500, [30 3000], []};
            s1 = [];
            for e = 1:nE
                s1 = [s1; (row0(e) - 1 + planted{e}(:)) / Fs]; %#ok<AGROW>
            end
            s2 = (row0([2 3]) - 1 + 1500) / Fs;
            st = {sort(s1); sort(s2)};
            labels = ["A"; "B"];
            E = table((1:nE).', (1:nE).', t0, t0, NaN(nE, 1), t0 - 0.5, t0 + 1, repmat(1.5, nE, 1), true(nE, 1), ...
                false(nE, 1), g, labels(g), 'VariableNames', {'epoch', 'trial', 't0', 't0Continuous', 't1', 'tStart', ...
                'tStop', 'duration', 'complete', 'artifact', 'groupIndex', 'group'});
        end
    end
end
