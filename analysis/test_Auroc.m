classdef test_Auroc < matlab.unittest.TestCase
    %test_Auroc  aurocCurves, aurocCall, aucOf and spikePSTH's BaselineMode "auroc".
    %   aucOf against counting every pair (ties half, NaN left out). The
    %   "psth" method against a port of the Caras lab's
    %   auROC_response_curve (Caraslab_EPhys_preprocessing_pipeline,
    %   auROC_analysis/calculate_auROC.py: the trial-averaged PSTH's bins,
    %   a criterion swept in 0.1 Hz steps, trapz), which the paper used.
    %   The "epochs" method against counting the pairs of epoch counts by
    %   hand. Tiled and sliding windows; the whole-bin rules and the errors;
    %   the stop mask; each cutoff (the 95% CI formula, fixed, none) and
    %   each test (bootstrap, ranksum, shuffle) on driven, suppressed and
    %   flat units, reproducible by seed; the call pooled over units
    %   measured apart (Call=false, then one aurocCall over them stacked
    %   gives the cutoff, the test's correction and the calls of one
    %   aurocCurves over them all); spikePSTH's auROC result and its
    %   modulatedOnly; renderHeatmap tags what it adds (a figure's auROC
    %   PSTH panel is checked with the figures). Needs the Statistics and Machine Learning Toolbox
    %   (skipped without it, but for the NoToolbox error).
    %
    %   Usage:  runtests("test_Auroc")

    methods (TestClassSetup)
        function paths(tc) %#ok<MANU>
            here = fileparts(mfilename('fullpath'));
            addpath(here);
            addpath(fullfile(fileparts(here), 'pipeline'));
        end
    end

    methods (Test)
        function noToolbox(tc)
            tc.assumeFalse(hasStats(), "the toolbox is installed");
            [st, E] = fixture();
            tc.verifyError(@() aurocCurves(st, E), 'aurocCurves:NoToolbox');
        end

        function aucCountsPairs(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            rs = RandStream('mt19937ar', 'Seed', 3);
            A = randi(rs, 5, 7, 4) - 1;
            B = randi(rs, 5, 11, 4) - 1;
            want = zeros(1, 4);
            for j = 1:4
                d = A(:, j) - B(:, j).';
                want(j) = mean(d > 0, 'all') + mean(d == 0, 'all') / 2;
            end
            tc.verifyEqual(aucOfShim(A, B), want, 'AbsTol', 1e-12, 'P(a > b) + P(a = b) / 2, column by column');
            tc.verifyEqual(aucOfShim(A, B(:, 1)), arrayfun(@(j) aucOfShim(A(:, j), B(:, 1)), 1:4), 'AbsTol', 1e-12, ...
                'one B column serves every A column');
            An = A; An(2, 3) = NaN;
            x = A([1 3:end], 3);
            d = x - B(:, 3).';
            tc.verifyEqual(aucOfShim(An(:, 3), B(:, 3)), mean(d > 0, 'all') + mean(d == 0, 'all') / 2, 'AbsTol', 1e-12, ...
                'NaN values are left out');
            tc.verifyEqual(aucOfShim([1; 2], [3; 4]), 0);
            tc.verifyEqual(aucOfShim([5; 6], [3; 4]), 1);
            tc.verifyEqual(aucOfShim([0; 0], [0; 0]), 0.5, 'all ties: chance');
            tc.verifyTrue(isnan(aucOfShim(NaN(2, 1), [1; 2])), 'no A value: NaN');
        end

        function psthMethodIsTheLabs(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Pre=2);
            A = aurocCurves(st, E(E.groupIndex == 1, :), Window=[-2 5], Baseline=[-2 -1], BinSec=0.01, WindowSec=0.1, ...
                Cutoff="none");
            tc.verifySize(A.auroc, [70 3]);
            tc.verifyEqual(A.starts, (-2:0.1:4.9).', 'AbsTol', 1e-9, 'tiled 100 ms windows from the event');
            for u = 1:3
                ref = labCurve(st{u}, E.t0Continuous(E.groupIndex == 1), 2, 5, 2, 1);
                n = numel(ref) - 1;   % the lab's last window has 9 bins (np.arange leaves the last bin out)
                tc.verifyEqual(A.auroc(1:n, u), ref(1:n), 'AbsTol', 1e-9, sprintf('unit %d: the lab''s auROC curve', u));
            end
            tc.verifyEqual(A.direction, strings(3, 1), 'cutoff none: no call');
        end

        function epochsMethodCountsPairs(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture();
            A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], Method="epochs", ModulationWindow=[0 0.3], Cutoff="none");
            ta = E.t0Continuous;
            for u = 1:3
                for g = 1:2
                    e = find(E.groupIndex == g);
                    base = zeros(5, numel(e));
                    for k = 1:5
                        base(k, :) = countIn(st{u}, ta(e), -0.5 + 0.1 * (k - 1), -0.4 + 0.1 * (k - 1));
                    end
                    w = 7;   % [0.1 0.2)
                    x = countIn(st{u}, ta(e), A.starts(w), A.stops(w));
                    d = x(:) - base(:).';
                    tc.verifyEqual(A.auroc(w, u, g), mean(d > 0, 'all') + mean(d == 0, 'all') / 2, 'AbsTol', 1e-12, ...
                        sprintf('unit %d group %d: each epoch''s count against every baseline piece', u, g));
                end
            end
            tc.verifyEqual(A.inModulation.', [false(1, 5) true(1, 3) false(1, 7)], 'the windows wholly inside [0 0.3]');
            tc.verifyEqual(A.mean, squeeze(mean(A.auroc(6:8, :, :), 1)), 'AbsTol', 1e-12);
            tc.verifyEqual(A.phasic, squeeze(mean(abs(A.auroc(6:8, :, :) - 0.5), 1)), 'AbsTol', 1e-12);
        end

        function windowsAndErrors(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture();
            S = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], Windows="sliding", StepSec=0.02, Cutoff="none");
            tc.verifyEqual(S.starts, (-0.5:0.02:0.9).', 'AbsTol', 1e-9, 'sliding: a window every step, wholly inside');
            tc.verifyEqual(S.t, S.starts + 0.05, 'AbsTol', 1e-12, 'its time is its center');
            tc.verifyEqual(S.edges([1 2 end]), [-0.46 -0.44 0.96], 'AbsTol', 1e-9, 'bar edges half a step either side');
            T = aurocCurves(st, E, Window=[-0.55 1], Baseline=[-0.55 0], Cutoff="none");
            tc.verifyEqual(T.starts(1), -0.5, 'AbsTol', 1e-9, 'tiled windows are edged at whole multiples from the event');
            tc.verifyEqual(T.baseline, [-0.55 0], 'AbsTol', 1e-9);
            tc.verifyError(@() aurocCurves(st, E, WindowSec=0.015), 'aurocCurves:BadOption', 'a window of 1.5 bins');
            tc.verifyError(@() aurocCurves(st, E, Windows="sliding", StepSec=0.005), 'aurocCurves:BadOption', 'a step of half a bin');
            tc.verifyError(@() aurocCurves(st, E, Window=[0 0.05]), 'aurocCurves:BadWindow', 'no whole window fits');
            tc.verifyError(@() aurocCurves(st, E, Method="epochs", Baseline=[-0.05 0]), 'aurocCurves:BadBaseline', ...
                'epochs: a baseline shorter than a window');
            tc.verifyError(@() aurocCurves(st, E, ModulationWindow=[0.02 0.08]), 'aurocCurves:BadModulation', ...
                'a modulation window holding no whole window');
            tc.verifyError(@() aurocCurves(st, E, Cutoff="maybe"), 'aurocCurves:BadOption');
            tc.verifyError(@() aurocCurves(st, E, Cutoff="fixed", Threshold=0.5), 'aurocCurves:BadOption');
        end

        function maskAfterStop(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture();
            E.t1 = E.t0 + 0.295;   % inside a bin: bins from 0.3 on start after it (a stop on a bin edge is at the mercy of rounding)
            A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], MaskAfterStop=true, Cutoff="none");
            tc.verifyTrue(all(isnan(A.auroc(A.starts >= 0.3, :, :)), 'all'), 'every bin after the stop is left out: NaN');
            tc.verifyTrue(all(isfinite(A.auroc(A.starts < 0.3, :, :)), 'all'));
            tc.verifyTrue(all(A.count(A.starts >= 0.3, :, :) == 0, 'all'), 'no spike counted after the stop');
            B = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], MaskAfterStop=true, Method="epochs", Cutoff="none");
            tc.verifyTrue(all(isnan(B.auroc(B.starts >= 0.3, :, :)), 'all'), 'epochs: windows after the stop are NaN');
        end

        function cutoffs(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=12);
            A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3]);
            v = A.phasic(:);
            c = mean(v) + tinv(0.975, numel(v) - 1) * std(v) / sqrt(numel(v));
            tc.verifyEqual(A.cutoffValue, c, 'AbsTol', 1e-12, 'ci: the upper 95% bound of the mean phasic modulation');
            tc.verifyEqual(A.direction == "increase", A.mean > 0.5 + c);
            tc.verifyEqual(A.direction == "decrease", A.mean < 0.5 - c);
            tc.verifyEqual(A.nIncrease, sum(A.direction == "increase", 1).');
            F = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3], Cutoff="fixed", Threshold=0.2);
            tc.verifyEqual(F.modulated, abs(F.mean - 0.5) > 0.2);
            tc.verifyEqual(F.cutoffValue, 0.2);
            truth = repmat(["increase"; "decrease"; "none"], 4, 2);
            tc.verifyEqual(F.direction, truth, 'driven units up, suppressed down, flat ones not');
            tc.verifyWarning(@() aurocCurves(st(1:2), E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3]), ...
                'aurocCall:WideCutoff', 'two units: the interval is too wide to call any');
        end

        function shuffleCutoff(tc)
            % the "ci" cutoff sits barely above the mean phasic modulation, so many flat units exceed it; the shuffle
            % cutoff is the (1 - Alpha) quantile of the pooled shuffled phasic modulation, so few do
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            args = {'Window', [-0.5 1], 'Baseline', [-0.5 0], 'ModulationWindow', [0 0.3], 'NResamples', 200};
            [st, E] = fixture(Units=6);
            A = aurocCurves(st, E, args{:}, Cutoff="shuffle", Call=false);
            v = A.null(isfinite(A.null));
            tc.verifyEqual(size(A.null), [200 6 2]);
            tc.verifyClass(A.null, 'single');
            tc.verifyTrue(all(isfinite(A.null), 'all') && all(isfinite(A.p), 'all'), 'a null and a p for every unit and group');
            C = aurocCall(A, Cutoff="shuffle");
            tc.verifyEqual(C.cutoffValue, quantile(double(v), 0.95), 'AbsTol', 1e-12, 'c: the 95th percentile of the pooled null');
            tc.verifyEqual(C.direction, repmat(["increase"; "decrease"; "none"], 2, 2), 'driven up, suppressed down, flat not');
            C2 = aurocCall(A, Cutoff="shuffle", Alpha=0.2);
            tc.verifyEqual(C2.cutoffValue, quantile(double(v), 0.8), 'AbsTol', 1e-12, 'Alpha sets the quantile');
            tc.verifyLessThan(C2.cutoffValue, C.cutoffValue);
            B = aurocCurves(st, E, args{:}, Cutoff="shuffle");
            tc.verifyEqual(B.cutoffValue, C.cutoffValue, 'aurocCurves calls with the same cutoff');
            tc.verifyEqual(B.direction, C.direction);
            tc.verifyFalse(isfield(B, 'null'), 'the draws are kept only for a call over a larger pool (Call=false)');
            tc.verifyEqual(B.p, A.p, 'the same seed, the same p: the share of shuffles reaching the unit''s phasic modulation');
            % stacked from two measurements: one cutoff over all
            A1 = aurocCurves(st(1:3), E, args{:}, Cutoff="shuffle", Call=false);
            A2 = aurocCurves(st(4:6), E, args{:}, Cutoff="shuffle", Call=false);
            K = aurocCall(struct('mean', [A1.mean; A2.mean], 'phasic', [A1.phasic; A2.phasic], 'p', [A1.p; A2.p], ...
                'null', cat(2, A1.null, A2.null)), Cutoff="shuffle");
            tc.verifyEqual(K.cutoffValue, quantile(double([A1.null(:); A2.null(:)]), 0.95), 'AbsTol', 1e-12, 'the stacked units'' pooled null');
            tc.verifyEqual(K.direction, C.direction);
            tc.verifyError(@() aurocCall(struct('mean', A.mean, 'phasic', A.phasic, 'p', A.p), Cutoff="shuffle"), 'aurocCall:NoNull');
            % flat units: the 95% CI cutoff calls many, the shuffle cutoff about Alpha of them
            rs = RandStream('mt19937ar', 'Seed', 5);
            T = E.t0Continuous(end) + 10;
            flat = cell(30, 1);
            for u = 1:30
                flat{u} = sort(rand(rs, round(8 * T), 1) * T);
            end
            Fc = aurocCurves(flat, E, args{:});
            Fs = aurocCurves(flat, E, args{:}, Cutoff="shuffle");
            nCi = sum(Fc.nModulated);
            nSh = sum(Fs.nModulated);
            tc.verifyGreaterThan(nCi / 60, 0.2, sprintf('ci calls %d of 60 flat unit x group rows', nCi));
            tc.verifyLessThanOrEqual(nSh / 60, 0.1, sprintf('shuffle calls %d of 60', nSh));
            tc.verifyLessThan(nSh, nCi);
            tc.verifyError(@() aurocCurves(st, E, Cutoff="shuffle", NResamples=0), 'aurocCurves:BadOption');
        end

        function silentUnits(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=6);
            args = {'Window', [-0.5 1], 'Baseline', [-0.5 0], 'ModulationWindow', [0 0.3]};
            t1 = E.t0Continuous(E.groupIndex == 1);
            quiet = {zeros(0, 1); E.t0Continuous(1) + 2; sort(t1 + 0.1)};   % none; one outside every span; group 1's epochs only
            A = aurocCurves([st; quiet], E, args{:});
            tc.verifyTrue(all(isnan(A.auroc(:, 7:8, :)), 'all') && all(isnan([A.mean(7:8, :) A.phasic(7:8, :)]), 'all') ...
                && all(isnan(A.auroc(:, 9, 2))) && all(isfinite(A.auroc(:, 9, 1))), ...
                'a unit with no spike in the span counted over a group''s epochs has no auROC there (NaN)');
            tc.verifyEqual(A.direction(7:8, :), strings(2, 2), 'and no call');
            tc.verifyEqual(A.direction(9, 2), "");
            v = A.phasic(isfinite(A.phasic));
            tc.verifyEqual(A.cutoffValue, mean(v) + tinv(0.975, numel(v) - 1) * std(v) / sqrt(numel(v)), 'AbsTol', 1e-12, ...
                'the cutoff pools only the unit x group rows with an auROC');
            tc.verifyEqual(numel(v), 2 * 6 + 1);
        end

        function pooledCall(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=12);
            args = {'Window', [-0.5 1], 'Baseline', [-0.5 0], 'ModulationWindow', [0 0.3]};
            A = aurocCurves(st, E, args{:});
            A1 = tc.verifyWarningFree(@() aurocCurves(st(1:2), E, args{:}, Call=false), ...
                'Call=false: no cutoff over two units, so no warning');
            A2 = aurocCurves(st(3:12), E, args{:}, Call=false);
            tc.verifyEqual(A1.direction, strings(2, 2), 'Call=false: no call');
            tc.verifyEqual([A1.mean; A2.mean], A.mean, 'the same measures');
            tc.verifyWarning(@() aurocCall(A1), 'aurocCall:WideCutoff', 'the two units alone: too few for the interval');
            C = aurocCall(struct('mean', [A1.mean; A2.mean], 'phasic', [A1.phasic; A2.phasic], 'p', [A1.p; A2.p]));
            tc.verifyEqual(C.cutoffValue, A.cutoffValue, 'AbsTol', 1e-12, ...
                'the cutoff over the stacked units is aurocCurves'' over them all');
            tc.verifyEqual(C.direction, A.direction, 'and so are the calls');
            tc.verifyEqual([C.nModulated C.nIncrease C.nDecrease], [A.nModulated A.nIncrease A.nDecrease]);
            targs = [args, {'Cutoff', "test", 'Test', "ranksum"}];
            T = aurocCurves(st, E, targs{:});
            T1 = aurocCurves(st(1:5), E, targs{:}, Call=false);
            T2 = aurocCurves(st(6:12), E, targs{:}, Call=false);
            tc.verifyTrue(all(isfinite(T1.p), 'all') && all(isnan(T1.q), 'all'), 'Call=false with a test: each unit''s p, no q');
            Ct = aurocCall(struct('mean', [T1.mean; T2.mean], 'phasic', [T1.phasic; T2.phasic], 'p', [T1.p; T2.p]), Cutoff="test");
            tc.verifyEqual(Ct.q, T.q, 'AbsTol', 1e-12, 'the test''s correction over the stacked units');
            tc.verifyEqual(Ct.direction, T.direction);
            tc.verifyError(@() aurocCall(C, Cutoff="maybe"), 'aurocCall:BadOption');
            tc.verifyError(@() aurocCall(C, Cutoff="fixed", Threshold=0.5), 'aurocCall:BadOption');
        end

        function tests(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=6);
            truth = repmat(["increase"; "decrease"; "none"], 2, 2);
            for method = ["psth" "epochs"]
                for test = ["bootstrap" "ranksum" "shuffle"]
                    args = {'Window', [-0.5 1], 'Baseline', [-0.5 0], 'ModulationWindow', [0 0.3], 'Method', method, ...
                        'Cutoff', "test", 'Test', test, 'NResamples', 200};
                    A = aurocCurves(st, E, args{:});
                    what = method + " " + test;
                    tc.verifyEqual(A.direction, truth, what + ": driven up, suppressed down, flat not");
                    tc.verifyEqual(A.q, reshape(pAdjust(A.p(:), "bh"), size(A.p)), what + ": BH over every unit and group");
                    if test ~= "ranksum"
                        B = aurocCurves(st, E, args{:});
                        tc.verifyEqual(B.p, A.p, what + ": the same seed, the same p");
                        tc.verifyGreaterThanOrEqual(min(A.p, [], 'all'), 1 / 201, what + ": p >= 1 / (n + 1)");
                    end
                end
            end
            A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3], Cutoff="test", Test="ranksum");
            Ag = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3], Cutoff="none");
            e = E.groupIndex == 1;
            edges = -0.5:0.01:1;
            v = mean(binCountsRef(st{1}, E.t0Continuous(e), edges), 2);
            win = edges(1:end-1) >= -1e-9 & edges(1:end-1) < 0.3 - 1e-9;
            base = edges(1:end-1) < -1e-9;
            tc.verifyEqual(A.p(1, 1), ranksum(v(win), v(base)), 'AbsTol', 1e-12, 'ranksum: the call window''s bins against the baseline''s');
            tc.verifyEqual(A.mean, Ag.mean, 'the test does not change the curve');
        end

        function bootstrapNeedsTwoEpochs(tc)
            % one epoch resampled is that epoch every time: no p, no call, and no part in the other rows' correction
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture();
            E = E([find(E.groupIndex == 1); find(E.groupIndex == 2, 1)], :);
            for method = ["psth" "epochs"]
                A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3], Method=method, ...
                    Cutoff="test", NResamples=200);
                tc.verifyTrue(isfinite(A.mean(1, 2)), method + ": the group of one epoch has its auROC");
                tc.verifyTrue(all(isnan([A.p(:, 2) A.q(:, 2)]), 'all'), method + ": but no p");
                tc.verifyEqual(A.direction(:, 2), strings(3, 1), method + ": and no call");
                tc.verifyFalse(any(A.modulated(:, 2)));
                tc.verifyTrue(all(isfinite(A.p(:, 1))), method + ": the other group is tested");
                tc.verifyEqual(A.q(:, 1), pAdjust(A.p(:, 1), "bh"), 'AbsTol', 1e-12, method + ": its p adjusted over the rows tested");
            end
            C = aurocCall(struct('mean', [0.9; 0.9; 0.6], 'phasic', [0.4; 0.4; 0.1], 'p', [0.001; NaN; 0.5]), Cutoff="test");
            tc.verifyEqual(C.direction, ["increase"; ""; "none"], 'aurocCall: a row without a p gets no call');
        end

        function oneBaselinePiece(tc)
            % epochs: a baseline of one window-long piece, and a group of one epoch, make one-row count matrices
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture();
            args = {'Window', [-0.5 1], 'ModulationWindow', [0 0.3], 'Method', "epochs", 'Cutoff', "test", 'NResamples', 200};
            A = aurocCurves(st, E, args{:}, Baseline=[-0.1 0]);
            tc.verifyEqual(A.direction(1:2, :), repmat(["increase"; "decrease"], 1, 2), ...
                'bootstrap over a baseline of one window: driven up, suppressed down');
            E1 = E([find(E.groupIndex == 1); find(E.groupIndex == 2, 1)], :);
            for b0 = [-0.1 -0.5]
                S = aurocCurves(st, E1, args{:}, Baseline=[b0 0], Test="shuffle");
                tc.verifyTrue(all(S.p(1, :) >= 1 / 201 & S.p(1, :) <= 1), ...
                    sprintf('shuffle, baseline from %g s: a p for the group of one epoch too', b0));
            end
        end

        function spikePSTHResult(tc)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=6);
            a = struct('modulationWindow', [0 0.3], 'cutoff', "fixed", 'threshold', 0.2);
            R = spikePSTH(st, E, Window=[-0.5 1], BinSec=0.01, SmoothSec=0.02, Baseline=[-0.5 0], BaselineMode="auroc", Auroc=a);
            A = aurocCurves(st, E, Window=[-0.5 1], Baseline=[-0.5 0], ModulationWindow=[0 0.3], Cutoff="fixed", Threshold=0.2);
            tc.verifyEqual(R.rate, A.auroc, 'R.rate is the auROC (smoothing not used)');
            tc.verifyEqual(R.t, A.t);
            tc.verifyEqual(R.edges, A.edges);
            tc.verifyTrue(all(isnan(R.sem), 'all'));
            tc.verifyEqual(R.units, "auROC");
            tc.verifyEqual(R.auroc.direction, A.direction);
            tc.verifyEqual(R.auroc.settings.cutoff, "fixed");
            tc.verifyEqual(numel(R.raster), 6);
            a.modulatedOnly = true;
            M = spikePSTH(st, E, Window=[-0.5 1], BinSec=0.01, Baseline=[-0.5 0], BaselineMode="auroc", Auroc=a, ...
                Labels="u" + (1:6));
            keep = any(A.modulated, 2);
            tc.verifyEqual(M.labels, "u" + find(keep), 'modulatedOnly keeps the units modulated in some group');
            tc.verifyEqual(M.rate, A.auroc(:, keep, :));
            tc.verifyEqual(numel(M.raster), nnz(keep));
            tc.verifyEqual(M.auroc.mean, A.mean(keep, :));
            tc.verifyEqual(M.auroc.nUnits, 6, 'the counts stay those of every unit tested');
            tc.verifyError(@() spikePSTH(st([3 6]), E, Window=[-0.5 1], Baseline=[-0.5 0], BaselineMode="auroc", Auroc=a), ...
                'spikePSTH:NoneModulated', 'two flat units: none modulated');
        end

        function heatmapTagsWhatItAdds(tc)
            % (a figure's auROC PSTH panel: test_EphysAnalysisFigures and test_PlotAesthetics)
            tc.assumeTrue(hasStats(), "needs the Statistics and Machine Learning Toolbox");
            [st, E] = fixture(Units=6);
            a = struct('modulationWindow', [0 0.3], 'cutoff', "fixed", 'threshold', 0.2);
            R = spikePSTH(st, E, Window=[-0.5 1], BinSec=0.01, Baseline=[-0.5 0], BaselineMode="auroc", Auroc=a);
            f = figure('Visible', 'off');
            closer = onCleanup(@() close(f));
            h = renderHeatmap(R, f, Order="modulation");
            tc.verifyEqual(clim(h.axes(1)), [0 1], 'auROC colors on [0 1]');
            tc.verifyEqual(numel(findall(f, 'Tag', 'modMarks')), 8, 'a triangle by each modulated row of both tiles');
            img = findobj(h.axes(1), 'Type', 'image');
            rowMean = mean(img.CData(:, R.auroc.inModulation), 2);
            tc.verifyTrue(issorted(rowMean, 'descend'), 'rows by the first group''s mean auROC, highest first');
            C = PlotAesthetics.components(f);
            tc.verifyFalse(any(C.Role == ""), 'every component has a role');
        end
    end
end


function tf = hasStats()
tf = license('test', 'Statistics_Toolbox') && exist('tiedrank', 'file') == 2;
end


function a = aucOfShim(A, B)
%aucOfShim  aucOf (private to analysis/, so reachable from this file only).
a = aucOf(A, B);
end


function [st, E] = fixture(opts)
%fixture  Units by thirds: driven (+5 spikes in [0.05 0.35)), suppressed (none in [0 0.4)), flat (8 Hz Poisson); two groups of 30 epochs.
arguments
    opts.Units (1,1) double = 3
    opts.Pre (1,1) double = 0.6
end
rs = RandStream('mt19937ar', 'Seed', 7);
nE = 60;
t0 = (5:8:5 + 8 * (nE - 1)).';
g = 1 + (mod((1:nE).', 2) == 0);
E = table((1:nE).', NaN(nE, 1), t0, t0, NaN(nE, 1), t0 - opts.Pre, t0 + 5, repmat(opts.Pre + 5, nE, 1), true(nE, 1), ...
    false(nE, 1), g, "group " + g, 'VariableNames', {'epoch', 'trial', 't0', 't0Continuous', 't1', 'tStart', 'tStop', ...
    'duration', 'complete', 'artifact', 'groupIndex', 'group'});
T = t0(end) + 10;
st = cell(opts.Units, 1);
for u = 1:opts.Units
    s = sort(rand(rs, round(8 * T), 1) * T);
    for e = 1:nE
        switch mod(u - 1, 3)
            case 0, s = [s; t0(e) + 0.05 + rand(rs, 5, 1) * 0.3]; %#ok<AGROW>
            case 1, s = s(~(s >= t0(e) & s < t0(e) + 0.4));
        end
    end
    st{u} = sort(s);
end
end


function c = countIn(s, t0, a, b)
%countIn  Spikes in [t0 + a, t0 + b) for each event.
c = arrayfun(@(t) nnz(s >= t + a - 1e-12 & s < t + b - 1e-12), t0(:)).';
end


function C = binCountsRef(s, t0, edges)
%binCountsRef  Spike counts per bin [edges(k), edges(k+1)) and event, by brute force: [nBins x nEvents].
C = zeros(numel(edges) - 1, numel(t0));
for e = 1:numel(t0)
    r = s - t0(e);
    for k = 1:numel(edges) - 1
        C(k, e) = nnz(r >= edges(k) - 1e-12 & r < edges(k + 1) - 1e-12);
    end
end
end


function auc = labCurve(s, t0, pre, post, b0, b1)
%labCurve  calculate_auROC.py's auROC_response_curve on its PSTH (10 ms bins, 100 ms windows), ported.
%   bin_cuts = np.arange(-pre, post, 0.01); hist = round(counts / nTrials / 0.01, 4);
%   baseline: bins starting in [-b0, -b1); each window: bins starting in
%   [start, start + 0.1) for start in np.arange(edges[0], edges[-1], 0.1);
%   thresholds = linspace(0, max + 0.1, floor((max + 0.1) / 0.1)), counted >=;
%   auROC = trapz(sorted(TP), sorted(FP)).
edges = round((-pre:0.01:post - 0.01 + 1e-9) * 100) / 100;
rel = [];
for e = 1:numel(t0)
    rel = [rel; s - t0(e)]; %#ok<AGROW>
end
counts = histcounts(rel, edges);
hist = round(counts / numel(t0) / 0.01, 4);
starts = edges(1:end-1);
base = hist(starts >= -b0 - 1e-9 & starts < -b1 - 1e-9);
mx = max(hist) + 0.1;
th = linspace(0, mx, floor(mx / 0.1));
w0 = edges(1):0.1:edges(end) - 1e-9;
auc = zeros(numel(w0), 1);
for k = 1:numel(w0)
    cur = hist(starts >= w0(k) - 1e-9 & starts < w0(k) + 0.1 - 1e-9);
    fp = arrayfun(@(t) mean(base >= t), th);
    tp = arrayfun(@(t) mean(cur >= t), th);
    auc(k) = trapz(sort(fp), sort(tp));
end
end
