classdef test_UnitQuality < matlab.unittest.TestCase
    %test_UnitQuality  Unit quality metrics: SpikeInterface's values, criteria, the dataset wrapper.
    %   unitQualityMetrics against the values SpikeInterface's own functions
    %   give (pipeline/testdata/unit_quality_golden.json, from
    %   tools/golden/unit_quality_golden.py): the same spike trains,
    %   amplitudes and positions are rebuilt here from the same integer
    %   generator, and their counts and sums are checked first, so a
    %   mismatch in the data is not mistaken for one in the metrics.
    %   unitQualityPass applies the criteria (strict thresholds, NaN rules,
    %   reasons). EphysDataset.unitQuality on a synthetic recording's sort:
    %   the fields added, the cache written, read back and made stale by
    %   phy rewriting spike_clusters.npy, SNR only with templates in uV;
    %   unitTable's columns.
    %
    %   Usage:  runtests("test_UnitQuality")

    properties (SetAccess = private)
        Golden = []
    end

    methods (TestClassSetup)
        function loadGolden(tc)
            here = fileparts(mfilename('fullpath'));
            tc.Golden = readJsonFile(fullfile(here, 'testdata', 'unit_quality_golden.json'));
        end
    end

    methods (Test)
        function matchesSpikeInterface(tc)
            G = tc.Golden;
            p = G.parameters;
            cases = G.cases;
            if iscell(cases); cases = [cases{:}]; end
            for c = 1:numel(cases)
                C = cases(c);
                [spikes, amps, ys, n] = goldenCase(C.seed, C.durationS, G.fs);
                tc.assertEqual(n, C.nSamples, C.name);
                U = C.units;
                if iscell(U); U = [U{:}]; end
                for u = 1:numel(U)
                    s = spikes{u};
                    tc.assertEqual([numel(s) double(s(1)) double(s(end))], [U(u).nSpikes U(u).firstSample U(u).lastSample], ...
                        sprintf("%s u%d: the same spike train as the generator", C.name, u - 1));
                    tc.assertEqual(sum(amps{u}), U(u).sumAmplitude, 'RelTol', 1e-12, sprintf("%s u%d amplitudes", C.name, u - 1));
                    tc.assertEqual(sum(ys{u}), U(u).sumY, 'RelTol', 1e-12, sprintf("%s u%d positions", C.name, u - 1));
                end
                Q = unitQualityMetrics(spikes, Fs=G.fs, NumSamples=n, Amplitudes=amps, PositionsY=ys, ...
                    IsiThresholdMs=p.isiThresholdMs, MinIsiMs=p.minIsiMs, PresenceBinS=p.presenceBinS, ...
                    AmplitudeBins=p.amplitudeBins, AmplitudeSmoothing=p.amplitudeSmoothing, ...
                    AmplitudeMinRatio=p.amplitudeMinRatio, DriftIntervalS=p.driftIntervalS, ...
                    DriftMinSpikes=p.driftMinSpikes, DriftMinBins=p.driftMinBins, ...
                    DriftMinValidFraction=p.driftMinValidFraction);
                for m = ["isiViolationsRatio" "isiViolationsCount" "presenceRatio" "amplitudeCutoff" ...
                         "driftPtp" "driftStd" "driftMad"]
                    want = arrayfun(@(x) orNaN(x.(m)), U(:));
                    tc.verifyEqual(Q.(m), want, 'AbsTol', 1e-9, sprintf("%s: %s as SpikeInterface", C.name, m));
                end
                tc.verifyEqual(Q.firingRate, cellfun(@numel, spikes) / (n / G.fs), 'RelTol', 1e-12);
            end
        end

        function snrIsPeakOverNoise(tc)
            Q = unitQualityMetrics({int64([10 20 30]), int64(5)}, Fs=1000, NumSamples=100, ...
                PeakAmplitudeUV=[-60 40], NoiseUV=[10 0]);
            tc.verifyEqual(Q.snr(1), 6, "|extremum| / noise");
            tc.verifyTrue(isnan(Q.snr(2)), "no noise level: NaN");
            Q = unitQualityMetrics({int64([10 20 30])}, Fs=1000, NumSamples=100);
            tc.verifyTrue(isnan(Q.snr) && isnan(Q.amplitudeCutoff) && isnan(Q.driftPtp), ...
                "without amplitudes, positions or a noise level those metrics are NaN");
        end

        function criteria(tc)
            Q = table([0.2; 0.6; 0.1; 0.5], [0.95; 0.95; 0.5; 0.95], [0.05; NaN; 0.01; 0.1], ...
                'VariableNames', {'isiViolationsRatio', 'presenceRatio', 'amplitudeCutoff'});
            [pass, why, unknown] = unitQualityPass(Q);
            tc.verifyEqual(pass, [true; false; false; false]);
            tc.verifyEqual(why(2), "isiViolationsRatio 0.6 >= 0.5");
            tc.verifyEqual(why(3), "presenceRatio 0.5 <= 0.9");
            tc.verifyEqual(why(4), "isiViolationsRatio 0.5 >= 0.5; amplitudeCutoff 0.1 >= 0.1", ...
                "the thresholds are strict, as the Allen Institute applies them");
            tc.verifyEqual(unknown(2), "amplitudeCutoff", "a NaN metric is unknown");
            c = unitQualityCriteria(); c.unknown = "fail"; c.isiViolationsRatioMax = NaN;
            tc.verifyEqual(unitQualityPass(Q, c), [true; false; false; false], ...
                "unknown fails when asked to; a NaN threshold is not applied");
            c = unitQualityCriteria(); c.snrMin = 5;
            [pass, ~, unknown] = unitQualityPass(Q, c);
            tc.verifyEqual(pass(1), true, "a metric missing from Q is unknown, which passes by default");
            tc.verifyEqual(unknown(1), "snr");
            tc.verifyError(@() unitQualityPass(Q, struct('nope', 1)), 'unitQualityPass:BadCriterion');
        end

        function datasetWrapperAndCache(tc)
            root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            T = makeSyntheticRecording(fullfile(root, "Q1_260101_120000"), NumChannels=4, NumTrials=4, ...
                Format="one-file-per-signal", Seed=3);
            ds = EphysDataset(string(T.folder));
            [units, Q] = ds.unitQuality();
            nU = numel(units.unitId);
            for m = ["firingRate" "isiViolationsRatio" "presenceRatio" "amplitudeCutoff" "snr" "driftPtp"]
                tc.verifyEqual(size(units.(m)), [nU 1], m + " is a column field of the units");
            end
            tc.verifyEqual(Q.unitId, double(units.unitId(:)));
            tc.verifyEqual(units.quality.numSamples, T.nSamples, "the recording's length (no .bin)");
            real = units.class ~= "noise";
            tc.verifyEqual(units.isiViolationsRatio(real), zeros(nnz(real), 1), ...
                "the generator keeps 2 ms between a unit's spikes: no ISI violations");
            tc.verifyTrue(all(isnan(units.driftPtp)), "no spike_positions.npy: no drift");
            tc.verifyTrue(all(isnan(units.snr)) && contains(units.quality.snrNoise, "not in uV"), ...
                "whitened templates: no SNR, and the reason is recorded");
            cacheFile = fullfile(units.resultsDir, "quality_metrics.json");
            tc.verifyTrue(isfile(cacheFile) && units.quality.cache == "computed");
            again = ds.unitQuality();
            tc.verifyEqual(again.quality.cache, "read", "a second call reads the cache");
            tc.verifyEqual(again.isiViolationsRatio, units.isiViolationsRatio);
            % phy rewrites spike_clusters.npy on a merge or split: the cache is stale
            clu = readNPY(fullfile(units.resultsDir, "spike_clusters.npy"));
            pause(1.1);
            writeNPY(fullfile(units.resultsDir, "spike_clusters.npy"), clu);
            tc.verifyEqual(ds.readSortedUnits(Quality=true).quality.cache, "computed", ...
                "files newer than the cache: computed again");
            % templates in uV (identity whitening, bin_scale 1): SNR = |template peak| / noise
            writeNPY(fullfile(units.resultsDir, "whitening_mat_inv.npy"), single(eye(4)));
            writeJsonFile(fullfile(units.resultsDir, "settings.json"), struct('bin_scale', 1));
            uv = ds.readSortedUnits(Quality=true);
            tc.verifyEqual(uv.templateUnits, "uV");
            peak = cellfun(@(w) max(abs(w)), uv.templateWaveform(:));
            nl = ds.noiseLevels(Filter=true, FilterType="highpass", FilterCutoff=300, FilterOrder=3, ...
                ChannelOrder=uv.channel(real).', MaxChunks=16);
            tc.verifyEqual(uv.snr(real), peak(real) ./ nl.sigma(:), 'RelTol', 1e-12, ...
                "the template's peak over the noise of the 300 Hz high-passed recording on its channel");
            tc.verifyTrue(all(uv.snr(real) > 2), "large synthetic units: a clear SNR");
            U = unitTable(uv);
            tc.verifyEqual(U.snr, uv.snr, "unitTable carries the metrics");
            tc.verifyTrue(all(isnan(unitTable(ds.readSortedUnits()).snr)), "and NaN for units without them");
        end

        function qcReportAndExports(tc)
            root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            T = makeSyntheticRecording(fullfile(root, "Q2_260101_120000"), NumChannels=4, NumTrials=4, ...
                Format="one-file-per-signal", Seed=5);
            ds = EphysDataset(string(T.folder));
            units = ds.readSortedUnits(Quality=true);
            file = writeUnitQualityReport(units);
            tc.verifyEqual(file, fullfile(units.resultsDir, "quality_report.html"));
            html = string(fileread(file));
            tc.verifyTrue(contains(html, "Meet the criteria") && contains(html, "<svg") ...
                && contains(html, units.label(1)), "summary, histograms and a row per unit");
            good = string(units.group(:)) == "good";
            rows = regexp(html, '<tr data-i="\d+"[^>]*><td class="t">(?:<a [^>]*>)?([^<]*)', 'tokens');
            rows = cellfun(@(c) string(c{1}), rows(:));
            tc.verifyEqual(sort(rows), sort(string(units.label(:))), "one row per unit");
            tc.verifyTrue(all(ismember(rows(1:nnz(good)), units.label(good))), "the good units first");
            tc.verifyTrue(contains(html, "<table class=""sortable""><thead>") && contains(html, "<script>") ...
                && contains(html, "data-v="""), "the units table sorts by a header click");
            tc.verifyEqual(count(html, "<figure class=""wf"""), nnz(good), "a waveform per good unit");
            tc.verifyEqual(count(html, "<svg class=""rate"""), nnz(good), "and its firing rate over time under it");
            tc.verifyTrue(contains(html, "templates are drawn") && count(html, "&middot; template") == nnz(good), ...
                "no sorted .bin: the templates, and the page says why");
            P = fileread(fullfile(units.resultsDir, 'params.py'));       % plant the sorted data (temp_wh.dat)
            nCh = str2double(regexp(P, 'n_channels_dat = (\d+)', 'tokens', 'once'));
            fsS = str2double(regexp(P, 'sample_rate = ([\d.eE+]+)', 'tokens', 'once'));
            nS = double(max(cellfun(@max, units.samples))) + round(0.01 * fsS);   % past every spike's window
            dat = fullfile(units.resultsDir, 'temp_wh.dat');
            fid = fopen(dat, 'w');
            fwrite(fid, repmat(int16(10 * (1:nCh).'), 1, nS), 'int16');
            fclose(fid);
            html = string(fileread(writeUnitQualityReport(units, "", WaveformSpikes=3)));
            tc.verifyTrue(~contains(html, "templates are drawn") && count(html, " 3 spikes &middot;") == nnz(good), ...
                "with the sorted data: the mean of WaveformSpikes of each good unit's spikes");
            heard = zeros(0, 2);
            writeUnitQualityReport(units, "", WaveformSpikes=3, ProgressFcn=@(done, total, msg) hear(done, total, msg));
            tc.verifyEqual(heard, [(0:nnz(good) - 1).', repmat(nnz(good), nnz(good), 1)], ...
                "ProgressFcn hears each good unit before its waveform is read");
            function hear(done, total, msg)
                heard(end+1, :) = [done total];
                tc.verifyTrue(startsWith(msg, "Mean waveform of unit "), msg);
            end
            html = string(fileread(writeUnitQualityReport(units, "", WaveformSpikes=0)));
            tc.verifyEqual(count(html, "&middot; template"), nnz(good), "WaveformSpikes 0: the templates");
            delete(dat);
            tc.verifyError(@() writeUnitQualityReport(ds.readSortedUnits(), fullfile(root, "x.html")), ...
                'writeUnitQualityReport:NoMetrics');
            ds.toMat(Overwrite=true);                        % the extract the export reads (LFP)
            nw = ds.exportNWB(StageOnly=true, Metadata=struct('SessionStartTime', "2026-01-01 12:00:00"));
            A = readNPZ(fullfile(nw.stage, "stage.npz"));
            rmdir(nw.stage, 's');
            tc.verifyTrue(isfield(A, 'units_presence_ratio') && isfield(A, 'units_firing_rate') ...
                && numel(A.units_presence_ratio) == numel(A.units_id), ...
                "the NWB export carries the quality metrics");
        end

        function qcReportRateStrips(tc)
            % The firing rate over time under each good unit's waveform. A
            % 10 s recording at 1000 Hz in 5 bins of 2 s (2000 samples):
            % unit 1 has 3, 1, 0, 0 and 2 spikes in them, unit 2 none, and
            % unit 3 is not good. The plot is x 44 to 232 (37.6 a bin), y 48
            % (0) to 6 (the highest bin).
            root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            file = fullfile(root, "r.html");
            U = struct();
            U.unitId = [1; 2; 3];
            U.label = ["a"; "b"; "c"];
            U.group = ["good"; "good"; "mua"];
            U.class = ["su"; "su"; "mua"];
            U.channel = [1; 2; 3];
            U.fs = 1000;
            U.samples = {int64([0; 100; 1999; 2000; 8000; 9999]); zeros(0, 1, 'int64'); int64([5; 6])};
            for m = ["firingRate" "isiViolationsRatio" "presenceRatio" "amplitudeCutoff" "snr" "driftPtp"]
                U.(m) = nan(3, 1);
            end
            U.quality = struct('settings', struct('PresenceBinS', 60), 'numSamples', 10000, 'firstSample', 0, ...
                'numSamplesSource', "given", 'snrNoise', "");
            page = @(u, varargin) string(fileread(writeUnitQualityReport(u, file, 'WaveformSpikes', 0, varargin{:})));
            strip = "<svg class=""rate""";
            bar = "M44.00 48V6.00H81.60V48ZM81.60 48V34.00H119.20V48ZM194.40 48V20.00H232.00V48Z";

            html = page(U, 'RateBins', 5);
            tc.verifyEqual(count(html, strip), 2, "a strip per good unit, none for the others");
            tc.verifyTrue(contains(html, "<path d=""" + bar + """ fill=""#5b8def""/>"), "bars to scale: 3, 1 and 2 spikes");
            tc.verifyTrue(contains(html, "<path d=""M119.20 48V6.00H156.80V48ZM156.80 48V6.00H194.40V48Z"" fill=""#e3e6ec""/>"), ...
                "the two empty bins are shaded");
            tc.verifyTrue(contains(html, "rate: up to 1.5 spikes/s in bins of 2 s; 2 of 5 bins empty</span>"), ...
                "3 spikes in 2 s");
            tc.verifyTrue(contains(html, "text-anchor=""start"">0</text>") && contains(html, "text-anchor=""end"">10 s</text>") ...
                && contains(html, "text-anchor=""end"">1.5</text>"), "the ends of the time axis and the top of the rate");
            tc.verifyTrue(contains(html, "(0 to 10 s): its spikes in each of 5 equal bins of 2 s") ...
                && contains(html, "whole bins of 60 s instead"), "the page says what the strips are");
            tc.verifyEqual(count(html, "rate: no spikes to draw</span>"), 1, "a unit without spikes says so");

            % 0 bins: the page without the strips, everything else the same
            none = page(U, 'RateBins', 0);
            bare = @(h) regexprep(h, 'Written \d{4}-\d\d-\d\d \d\d:\d\d', 'Written');
            tc.verifyFalse(contains(none, "firing rate over") || contains(none, "class=""rate") || contains(none, "meta rate"));
            cut = regexprep(html, '<svg class="rate".*?</svg>|<span class="rate">.*?</span>|<p class="meta rate">.*?</p>', '');
            tc.verifyEqual(bare(cut), bare(none), "the strips are all that RateBins adds");

            tc.verifyTrue(contains(page(U), "of 60 equal bins of 0.1667 s"), "60 bins by default");
            html = page(U, 'RateBins', 1);
            tc.verifyTrue(contains(html, "<path d=""M44.00 48V6.00H232.00V48Z"" fill=""#5b8def""/>") ...
                && contains(html, "rate: up to 0.6 spikes/s in bins of 10 s; 0 of 1 bins empty"), "a single bin: the mean rate");

            % a sort of part of the recording: its own time, spikes before it counted apart
            V = U;
            V.quality.firstSample = 5000;
            V.samples{1} = [int64(4000); U.samples{1} + 5000];
            html = page(V, 'RateBins', 5);
            tc.verifyTrue(contains(html, bar), "the bins start where the sort does");
            tc.verifyTrue(contains(html, "the sorted part of the recording (5 to 15 s)") ...
                && contains(html, "text-anchor=""start"">5</text>") && contains(html, "text-anchor=""end"">15 s</text>"), ...
                "the axis is the recording's time");
            tc.verifyTrue(contains(html, "spikes outside this time, not drawn: 1</span>"));

            % 10 min: the axis in minutes, the bins in seconds
            V = U;
            V.quality.numSamples = 600000;
            html = page(V, 'RateBins', 5);
            tc.verifyTrue(contains(html, "(0 to 10 min)") && contains(html, "text-anchor=""end"">10 min</text>") ...
                && contains(html, "in bins of 120 s; 4 of 5 bins empty"));

            % nothing to draw from: no strips, and the page says what is missing
            for n = [NaN 0]
                V = U;
                V.quality.numSamples = n;
                html = page(V);
                tc.verifyTrue(~contains(html, strip) && contains(html, "length of the recording is unknown or zero"));
            end
            html = page(rmfield(U, 'samples'));
            tc.verifyTrue(~contains(html, strip) && contains(html, "the units carry no spike times"));
        end

        function sweepComparesSorts(tc)
            root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            T = makeSyntheticRecording(fullfile(root, "Q3_260101_120000"), NumChannels=4, NumTrials=4, ...
                Format="one-file-per-signal", Seed=6, WriteProbe=true);
            ds = EphysDataset(string(T.folder));
            a = string(T.sortedDir);
            b = fullfile(root, "other_sort");
            copyfile(a, b);
            fid = fopen(fullfile(b, "cluster_group.tsv"), 'w');          % every cluster called mua in B
            fprintf(fid, 'cluster_id\tgroup\n');
            fprintf(fid, '%d\tmua\n', unique(readNPY(fullfile(b, "spike_clusters.npy"))));
            fclose(fid);
            R = sortSweep(ds, [a; b], ReportFile=fullfile(root, "sweep.html"));
            tc.verifyEqual(height(R.summary), 2);
            tc.verifyEqual(R.summary.units(1), R.summary.units(2), "the same clusters in both");
            tc.verifyEqual(R.summary.su(2), 0, "B calls none of them su");
            tc.verifyEqual(R.summary.su(1), nnz(string({T.units.label}) == "good"), ...
                "A's su are the units the generator labeled good");
            tc.verifyEqual(sort(unique(R.units.variant)), sort(R.summary.name));
            tc.verifyTrue(isfile(fullfile(a, "quality_report.html")) && isfile(fullfile(b, "quality_report.html")) ...
                && isfile(fullfile(root, "sweep.html")), "a QC page per sort and the comparison page");
            % variants: a dry run writes each one's settings, in a folder of its own
            v = struct('name', {"loose", "strict"}, 'settings', {struct('Th_universal', 8), struct('Th_universal', 11)});
            D = sortSweep(ds, v, DryRun=true, PythonExe="python", ProbeFile=T.probeFile);
            tc.verifyEqual(D.summary.name, ["loose"; "strict"]);
            for k = 1:2
                s = readJsonFile(fullfile(D.summary.folder(k), "dryrun", "settings.json"));
                tc.verifyEqual(s.Th_universal, v(k).settings.Th_universal, "each variant's own setting");
            end
            tc.verifyFalse(isfolder(fullfile(ds.outputFolder(), "kilosort4", "dryrun")), ...
                "the dataset's own sort folder is not touched");
            tc.verifyError(@() sortSweep(ds, struct('name', {"a b"}, 'settings', {struct()}), DryRun=true), ...
                'sortSweep:BadName');
        end
    end
end


function [spikes, amps, ys, n] = goldenCase(seed, T, FS)
%goldenCase  tools/golden/unit_quality_golden.py's make_case, step for step.
g = seed;
n = round(T * FS);
trains = cell(5, 1);
t = zeros(4000, 1);
for i = 1:4000; [x, g] = lehmer(g); t(i) = T * x; end
if T >= 180
    t = t(t < 60 | t > 120);
end
d = zeros(40, 1);
for k = 1:40
    [x, g] = lehmer(g);
    i = floor(x * numel(t));
    [x, g] = lehmer(g);
    d(k) = t(i + 1) + 0.0002 + 0.0012 * x;
end
trains{1} = [t; d];
trains{2} = zeros(600, 1);
for i = 1:600; [x, g] = lehmer(g); trains{2}(i) = T * x; end
trains{3} = zeros(2700, 1);
for i = 1:2700; [x, g] = lehmer(g); trains{3}(i) = min(30, T) * x; end
trains{4} = zeros(250, 1);
for i = 1:250; [x, g] = lehmer(g); trains{4}(i) = T * x; end
lo = max(T - 15, 0);
trains{5} = zeros(300, 1);
for i = 1:300; [x, g] = lehmer(g); trains{5}(i) = lo + (T - lo) * x; end
spikes = cell(5, 1); amps = cell(5, 1); ys = cell(5, 1);
for k = 1:5
    s = unique(min(floor(trains{k} * FS), n - 1));
    a = zeros(numel(s), 1);
    y = zeros(numel(s), 1);
    for j = 1:numel(s)
        if k == 1
            [z, g] = irwin(g); a(j) = 10 + 2 * z;
            while ~(a(j) > 8.5)
                [z, g] = irwin(g); a(j) = 10 + 2 * z;
            end
        elseif k == 3
            [z, g] = irwin(g); a(j) = -(12 + 1.5 * z);
        else
            [z, g] = irwin(g); a(j) = 9 + 1.5 * z;
        end
    end
    for j = 1:numel(s)
        dr = 0;
        if k == 1; dr = 20 * (s(j) / n); end
        [z, g] = irwin(g);
        y(j) = 100 + dr + 2 * z;
    end
    spikes{k} = int64(s); amps{k} = a; ys{k} = y;
end
end


function [u, x] = lehmer(x)
%lehmer  x <- 16807 x mod (2^31 - 1), exact in doubles; u = x / (2^31 - 1).
x = mod(16807 * x, 2147483647);
u = x / 2147483647;
end


function [z, x] = irwin(x)
%irwin  Twelve uniforms summed left to right, less 6.
s = 0;
for k = 1:12
    [u, x] = lehmer(x);
    s = s + u;
end
z = s - 6;
end


function v = orNaN(v)
%orNaN  A golden value: null (no value) is NaN.
if isempty(v); v = NaN; end
v = double(v);
end
