classdef test_SpectrumViewer < matlab.unittest.TestCase
    %test_SpectrumViewer  channelSpectra's numbers, and the SpectrumViewer window.
    %   channelSpectra is checked against what is known of the signal: the
    %   power under a density is the variance, a sine of amplitude A carries
    %   A^2 / 2 at its frequency, a tone that starts halfway is in the map
    %   only then. The window is built hidden (Visible=false; shown
    %   for the pointer's test, so that it is laid out) and driven
    %   through its methods, the paths its controls take, or by placing the
    %   figure's pointer. The preferences are a temporary file
    %   (AppPrefs.useTemporary). The wavelet test runs with the Wavelet
    %   Toolbox only; without it the choice must be absent.
    %
    %   Usage:  runtests("test_SpectrumViewer")

    properties (Constant)
        Fs = 1000
        A = 40                                     % the sine's amplitude (uV)
        F0 = 60                                    % and frequency (Hz)
    end

    properties
        X                                          % [20 s x 3]: noise with the sine, noise, the sine from 10 s on
        Restore
    end

    methods (TestMethodSetup)
        function makeSignal(tc)
            tc.Restore = AppPrefs.useTemporary();
            rng(3);
            t = (0:20 * tc.Fs - 1).' / tc.Fs;
            s = tc.A * sin(2 * pi * tc.F0 * t);
            tc.X = 5 * randn(numel(t), 3) + [100 -20 0];
            tc.X(:, 1) = tc.X(:, 1) + s;
            tc.X(:, 3) = tc.X(:, 3) + s .* (t >= 10);
        end
    end

    methods (TestMethodTeardown)
        function putPreferencesBack(tc)
            delete(findall(groot, 'Type', 'figure', 'Tag', 'SpectrumViewer'));
            tc.Restore = [];
        end
    end

    methods (Test)
        % ------------------------------------------------------------- channelSpectra
        function powerIsTheVariance(tc)
            x = tc.X(:, 1);
            for m = ["welch" "multitaper" "fft"]
                R = channelSpectra(x, tc.Fs, struct('Spectrum', m, 'Map', "none"));
                df = R.f(2) - R.f(1);
                tc.verifyEqual(sum(R.pxx) * df, var(x), 'RelTol', 0.02, m);
                near = abs(R.f - tc.F0) <= 8;
                tc.verifyEqual(sum(R.pxx(near)) * df, tc.A ^ 2 / 2, 'RelTol', 0.02, m + ": the sine's power");
                [~, i] = max(R.pxx);
                tc.verifyLessThanOrEqual(abs(R.f(i) - tc.F0), 2, m);
                tc.verifyEmpty(R.map);
            end
        end

        function mapIsTheSameDensityOverTime(tc)
            x = tc.X(:, 3);
            for m = ["stft" "multitaper"]
                R = channelSpectra(x, tc.Fs, struct('Spectrum', "none", 'Map', m));
                M = R.map;
                tc.verifyEmpty(R.pxx);
                tc.verifyTrue(M.density);
                near = abs(M.f - tc.F0) <= 8;
                p = sum(M.S(near, :), 1) * (M.f(2) - M.f(1));
                tc.verifyLessThan(max(p(M.t < 9)), 20, m + ": only noise before the tone");
                tc.verifyEqual(mean(p(M.t > 11)), tc.A ^ 2 / 2, 'RelTol', 0.02, m + ": the tone after it");
            end
        end

        function manyColumnsAreAveragedNotSkipped(tc)
            R = channelSpectra(tc.X(:, 1), tc.Fs, struct('WindowSec', 0.05, 'MaxColumns', 50));
            M = R.map;
            tc.verifyLessThanOrEqual(numel(M.t), 50);
            tc.verifyGreaterThan(M.averaged, 1);
            tc.verifyEqual(mean(sum(M.S, 1)) * (M.f(2) - M.f(1)), var(tc.X(:, 1)), 'RelTol', 0.03);
        end

        function theWindowIsCutToTheStretch(tc)
            R = channelSpectra(tc.X(1:100, 1), tc.Fs, struct('WindowSec', 0.5));
            tc.verifyTrue(R.cut);
            tc.verifyEqual(R.windowSec, 0.1);
            tc.verifyEqual(R.nAveraged, 1);
        end

        function badInputIsRefused(tc)
            x = tc.X(:, 1);
            tc.verifyError(@() channelSpectra(x(1:5), tc.Fs), 'channelSpectra:Short');
            tc.verifyError(@() channelSpectra([x; NaN], tc.Fs), 'channelSpectra:NotFinite');
            tc.verifyError(@() channelSpectra(x, 0), 'channelSpectra:Bad');
            tc.verifyError(@() channelSpectra(x, tc.Fs, struct('Overlap', 100)), 'channelSpectra:Bad');
            tc.verifyError(@() channelSpectra(x, tc.Fs, struct('Nonsense', 1)), 'channelSpectra:Bad');
        end

        function waveletOnlyWithItsToolbox(tc)
            v = tc.open();
            tc.verifyEqual(ismember("wavelet", string(v.Ctl.Map.ItemsData)), SpectrumViewer.hasWavelet());
            tc.assumeTrue(SpectrumViewer.hasWavelet(), 'no Wavelet Toolbox here');
            R = channelSpectra(tc.X(:, 1), tc.Fs, struct('Map', "wavelet", 'FreqRange', [10 200]));
            M = R.map;
            tc.verifyFalse(M.density);
            tc.verifyTrue(issorted(M.f));
            [p, i] = max(mean(M.S, 2));
            tc.verifyEqual(M.f(i), tc.F0, 'RelTol', 0.06);
            tc.verifyEqual(p, tc.A ^ 2, 'RelTol', 0.1, 'a sine of amplitude A gives about A^2');
            v.set("Map", "wavelet");
            tc.verifyEqual(v.Results(1).error, "");
        end

        % ------------------------------------------------------------- the window
        function showsTheChannelAndStretch(tc)
            v = tc.open(Channel=1, Start=2, Width=4);
            r = v.Results;
            tc.verifyNumElements(r, 1);
            tc.verifyEqual(r.error, "");
            want = channelSpectra(tc.X(2001:6000, 1), tc.Fs);
            tc.verifyEqual(r.R.pxx, want.pxx, 'the samples of the stretch, nothing else done to them');
            tc.verifyEqual(r.t0, 2);
            tc.verifyNumElements(v.MapAxes, 1);
            tc.verifyEqual(v.SpectrumAxes.XScale, 'log');
            im = findobj(v.MapAxes, 'Type', 'image');
            tc.verifyEqual(im.XData([1 end]), 2 + want.map.t([1 end]), 'AbsTol', 1e-9, 'the map is on the recording''s clock');
            v.setChannel(2);
            want = channelSpectra(tc.X(2001:6000, 2), tc.Fs);
            tc.verifyEqual(v.Results.R.pxx, want.pxx);
            v.setChannel(9);
            tc.verifyEqual(v.Channel, 2, 'a channel it lacks changes nothing');
        end

        function needsARate(tc)
            tc.verifyError(@() SpectrumViewer(tc.X, Visible=false), 'SpectrumViewer:NoRate');
            tc.verifyError(@() SpectrumViewer("x", Visible=false), 'SpectrumViewer:BadSource');
        end

        function viewsAndScales(tc)
            v = tc.open();
            v.set("View", "spectrum");
            tc.verifyEqual(v.Ctl.Right.RowHeight{2}, 0);
            tc.verifyEmpty(v.Results.R.map);
            v.set("View", "map");
            tc.verifyEqual(v.Ctl.Right.RowHeight{1}, 0);
            tc.verifyEmpty(v.Results.R.pxx);
            v.set("View", "both");
            p = v.Results.R.pxx;
            f = v.Results.R.f;
            in = f >= 1;
            line = @() findobj(v.SpectrumAxes, 'Type', 'line');
            h = line();
            tc.verifyEqual(h.YData(:), 10 * log10(p(in)), 'AbsTol', 1e-9);
            v.set("Scale", "log");
            h = line();
            tc.verifyEqual(h.YData(:), p(in));
            tc.verifyEqual(v.SpectrumAxes.YScale, 'log');
            v.set("Scale", "linear");
            tc.verifyEqual(v.SpectrumAxes.YScale, 'linear');
            v.set("LogFrequency", false);
            tc.verifyEqual(v.SpectrumAxes.XScale, 'linear');
            v.set("FreqRange", [20 200]);
            tc.verifyEqual(v.SpectrumAxes.XLim, [20 200]);
            tc.verifyEqual(v.MapAxes.YLim, [20 200]);
            v.set("FreqRange", [200 20]);
            tc.verifyEqual(v.Settings.FreqRange, [20 200], 'a range upside down is refused');
            v.set("Colormap", "hot");
            tc.verifyEqual(v.MapAxes.Colormap, hot(256), 'AbsTol', 1e-12);
            v.set("AutoColor", false);
            v.set("ColorLimits", [1 7]);
            tc.verifyEqual(v.MapAxes.CLim, [1 7]);
            tc.verifyError(@() v.set("Nonsense", 1), 'SpectrumViewer:BadSetting');
        end

        function severalSignalsOnOneScale(tc)
            slow = tc.X(1:4:end, :);
            S = [SpectrumViewer.matrixSignals(tc.X, tc.Fs, Name="Fast"), SpectrumViewer.matrixSignals(slow, tc.Fs / 4, Name="Slow")];
            v = tc.open(Source=S, Show=["Fast" "Slow"]);
            tc.verifyNumElements(v.Results, 2);
            tc.verifyNumElements(v.MapAxes, 2);
            tc.verifyEqual(v.MapAxes(1).CLim, v.MapAxes(2).CLim, 'one color scale');
            tc.verifyEqual(v.Results(1).R.f(2), v.Results(2).R.f(2), 'bins of one width whatever the rate');
            v.showSignals("Slow");
            tc.verifyNumElements(v.MapAxes, 1);
            v.showSignals("none of them");
            tc.verifyEqual(v.Shown, [false true], 'at least one stays');
        end

        function aSignalThatCannotBeReadIsSaid(tc)
            S = [SpectrumViewer.matrixSignals(tc.X, tc.Fs, Name="Good"), ...
                SpectrumViewer.signal("Broken", tc.Fs, 20000, 1:3, @brokenRead)];
            v = tc.open(Source=S, Show=["Good" "Broken"]);
            tc.verifyEqual(v.Results(1).error, "");
            tc.verifyEqual(v.Results(2).error, "no such file");
            tc.verifySubstring(string(v.Ctl.Status.Text), "no such file");
        end

        % ------------------------------------------------------------- following
        function followsAndLocks(tc)
            v = tc.open(Start=0, Width=2);
            v.Delay = 0;
            v.follow(5, 3);
            tc.verifyEqual([v.Start v.Width], [5 3]);
            tc.verifyEqual(v.Results.t0, 5);
            v.follow(6, 3, Channel=2);
            tc.verifyEqual(v.Channel, 2);
            v.lock(true);
            v.follow(8, 1, Channel=3);
            tc.verifyEqual([v.Start v.Width v.Channel], [6 3 2], 'locked: nothing moves');
            v.lock(false);
            tc.verifyEqual([v.Start v.Width v.Channel], [8 1 3], 'unlocked: the last stretch asked for');
        end

        function waitsUntilCallsStop(tc)
            n = 0;
            function x = counted(off, k, ch)
                n = n + 1;
                x = tc.X(off + (1:k), ch);
            end
            v = tc.open(Source=SpectrumViewer.signal("Counted", tc.Fs, 20000, 1:3, @counted), Width=1);
            v.Delay = 0.3;
            first = n;
            for k = 1:10
                v.follow(k, 1);
            end
            tc.verifyEqual(n, first, 'nothing is read while the calls come');
            tc.verifyNotEqual(v.Stale, "", 'and the window says so');
            t = tic;
            while v.Stale ~= "" && toc(t) < 10; pause(0.05); end
            tc.verifyEqual(n, first + 1, 'then once');
            tc.verifyEqual(v.Results.t0, 10);
            v.Delay = 0;
            v.follow(10, 1);
            tc.verifyEqual(n, first + 1, 'the same stretch is not read again');
            v.follow(10, 1, Key="another filter");
            tc.verifyEqual(n, first + 2, 'another key is');
            v.set("Scale", "linear");
            v.set("WindowSec", 0.25);
            tc.verifyEqual(n, first + 2, 'a setting works on the samples held');
        end

        function aLongReadWaitsForUpdate(tc)
            S = SpectrumViewer.matrixSignals(tc.X, tc.Fs);
            S.Cost = 64;
            v = tc.open(Source=S, Width=1);
            v.Delay = 0;
            v.MaxFollowValues = 64 * 2000;
            v.follow(3, 10);
            tc.verifySubstring(string(v.Ctl.Status.Text), "NOT updated");
            tc.verifyEqual(v.Results.t0, 0, 'what is drawn is still the last stretch');
            v.update();
            tc.verifyEqual(v.Results.t0, 3);
            tc.verifyEqual(v.Stale, "");
        end

        % ------------------------------------------------------------- measuring
        function measuresABandAndAPoint(tc)
            v = tc.open(Width=20);
            M = v.measureSpectrum(70, 50);
            tc.verifyEqual(M.value, tc.A ^ 2 / 2, 'RelTol', 0.02, 'the sine''s power, in uV^2');
            tc.verifySubstring(strjoin(M.text), "RMS");
            R = v.Results.R;
            M = v.measureSpectrum(60);
            tc.verifyEqual(M.value, R.pxx(R.f == 60));
            tc.verifyNotEmpty(findall(v.Fig, 'Tag', 'measure'));
            v.clearMeasure();
            tc.verifyEmpty(findall(v.Fig, 'Tag', 'measure'));
            tc.verifyEmpty(v.Measured);

            v.setChannel(3);
            tc.verifyLessThan(v.measureMap(1, [2 8], [50 70]).value, 30, 'before the tone');
            tc.verifyEqual(v.measureMap(1, [12 18], [50 70]).value, tc.A ^ 2 / 2, 'RelTol', 0.02, 'during it');
            P = v.Results.R.map;
            M = v.measureMap(1, P.t(5), P.f(31));
            tc.verifyEqual(M.value, P.S(31, 5));
        end

        function aMeasurementFollows(tc)
            v = tc.open(Channel=3, Start=2, Width=4);
            v.Delay = 0;
            low = v.measureSpectrum(50, 70).value;
            v.follow(12, 4);
            tc.verifyGreaterThan(v.Measured.value, 20 * low, 'the same band on what is shown now');
            v.measureMap(1, [13 14], [50 70]);
            v.follow(2, 4);
            tc.verifyEmpty(v.Measured, 'a box no longer in view goes');
        end

        function thePointerMeasures(tc)
            % shown: a hidden window's plots are not laid out, and lie over each other
            v = tc.open(Width=20, Visible=true);
            v.set("LogFrequency", false);
            v.set("FreqRange", [0 200]);
            ax = v.SpectrumAxes;
            t = tic;
            while toc(t) < 20   % until the window is laid out
                drawnow;
                pause(0.1);
                p = tc.place(v.MapAxes(1), 0.5, 1);
                q = tc.place(ax, 0.5, 0);
                if p(2) < q(2); break; end
            end
            tc.assertLessThan(p(2), q(2), 'the spectrogram lies under the spectrum, not over it');
            at = @(f) tc.place(ax, (f - ax.XLim(1)) / diff(ax.XLim), 0.5);
            v.Fig.CurrentPoint = at(50);
            v.Fig.WindowButtonDownFcn(v.Fig, []);
            v.Fig.CurrentPoint = at(70);
            v.Fig.WindowButtonMotionFcn(v.Fig, []);
            v.Fig.WindowButtonUpFcn(v.Fig, []);
            tc.verifyEqual(v.Measured.f, [50 70], 'AbsTol', 1, 'a drag over the spectrum: a band');
            tc.verifyEqual(v.Measured.value, tc.A ^ 2 / 2, 'RelTol', 0.03);
            v.Fig.WindowButtonDownFcn(v.Fig, []);
            v.Fig.WindowButtonUpFcn(v.Fig, []);
            tc.verifyNumElements(v.Measured.f, 1, 'a click: a point');
            m = v.MapAxes(1);
            v.Fig.CurrentPoint = tc.place(m, 0.25, 0.25);
            v.Fig.WindowButtonDownFcn(v.Fig, []);
            v.Fig.CurrentPoint = tc.place(m, 0.75, 0.5);
            v.Fig.WindowButtonUpFcn(v.Fig, []);
            tc.verifyEqual(v.Measured.kind, "map");
            tc.verifyEqual(v.Measured.f, [50 100], 'AbsTol', 2);
            v.Fig.WindowKeyPressFcn(v.Fig, struct('Key', 'escape', 'Modifier', {{}}));
            tc.verifyEmpty(v.Measured);
        end

        % ------------------------------------------------------------- kept between sessions
        function settingsAreKept(tc)
            S = [SpectrumViewer.matrixSignals(tc.X, tc.Fs, Name="One"), SpectrumViewer.matrixSignals(tc.X, tc.Fs, Name="Two")];
            v = tc.open(Source=S);
            v.set("Colormap", "turbo");
            v.set("WindowSec", 0.2);
            v.set("LogFrequency", false);
            v.set("Spectrum", "fft");
            v.showSignals("Two");
            v.Fig.Position(1:2) = [140 130];
            pos = v.Fig.Position;
            delete(v);
            v = tc.open(Source=S);
            tc.verifyEqual(v.Settings.Colormap, "turbo");
            tc.verifyEqual(v.Settings.WindowSec, 0.2);
            tc.verifyFalse(v.Settings.LogFrequency);
            tc.verifyEqual(v.Settings.Spectrum, "fft");
            tc.verifyEqual(v.Shown, [false true]);
            tc.verifyEqual(v.Fig.Position, fitToScreen(pos));
            tc.verifyEqual(string(v.Ctl.Colormap.Value), "turbo");

            AppPrefs.setpref("SpectrumViewer", "Settings", struct('Colormap', "no such map", 'Overlap', 50));
            w = tc.open(Source=S);
            tc.verifyEqual(w.Settings.Colormap, "parula", 'a setting that is no longer usable is left out');
            tc.verifyEqual(w.Settings.Overlap, 50, 'the others are taken');
            u = tc.open(Source=S, Remember=false);
            tc.verifyEqual(u.Settings.Overlap, 75, 'Remember=false: the defaults');
        end

        % ------------------------------------------------------------- a dataset
        function aDatasetsStages(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            rec = fullfile(f.Folder, 'rec');
            mkdir(rec);
            fid = fopen(fullfile(rec, 'rec.bin'), 'w', 'ieee-le');
            fwrite(fid, single(tc.X.'), 'single');
            fclose(fid);
            BinaryReader.writeDescriptor(rec, struct('data_file', "rec.bin", 'dtype', "float32", 'n_chan', 3, ...
                'fs', tc.Fs, 'gain_to_uV', 1, 'offset', 0));
            ds = EphysDataset(rec);
            ds.OutputDir = fullfile(f.Folder, 'out');
            ds.refreshMetadata();
            S = SpectrumViewer.datasetSignals(ds);
            tc.verifyEqual(S(1).Name, "As recorded");
            tc.verifyEqual(S(1).Read(100, 50, 2), double(single(tc.X(101:150, 2))));
            ds.ArtifactConfig = EphysDataset.normalizeArtifactConfig(struct('Reference', "car"));
            S = SpectrumViewer.datasetSignals(ds);
            names = string({S.Name});
            tc.verifyTrue(all(ismember(["As recorded" "Referenced"], names)), strjoin(names, ", "));
            x = S(names == "Referenced").Read(100, 50, 2);
            y = ds.readWindowUV(100, 50);
            tc.verifyEqual(x, double(y(:, 2)), 'as every step reads it');
            v = tc.open(Source=ds, Channel=2, Show=["As recorded" "Referenced"], Width=2);
            tc.verifyEqual([v.Results.error], ["" ""]);
        end
    end

    methods (Access = private)
        function v = open(tc, opts)
            arguments
                tc
                opts.Source = []
                opts.Channel (1,1) double = 1
                opts.Start (1,1) double = 0
                opts.Width (1,1) double = 5
                opts.Show (1,:) string = string.empty(1, 0)
                opts.Remember (1,1) logical = true
                opts.Visible (1,1) logical = false
            end
            args = {'Channel', opts.Channel, 'Start', opts.Start, 'Width', opts.Width, 'Show', opts.Show, ...
                'Remember', opts.Remember, 'Visible', opts.Visible};
            if isempty(opts.Source)
                v = SpectrumViewer(tc.X, 'Fs', tc.Fs, args{:});
            else
                v = SpectrumViewer(opts.Source, args{:});
            end
            tc.addTeardown(@() delete(v));
        end

        function p = place(~, ax, x, y)
            %place  The figure pixel at fractions X and Y of AX's plot box.
            pp = getpixelposition(ax, true);
            b = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
            p = b(1:2) + [x y] .* b(3:4);
        end
    end
end


function x = brokenRead(varargin) %#ok<STOUT>
%brokenRead  A signal's read that fails.
error('test:Broken', 'no such file');
end
