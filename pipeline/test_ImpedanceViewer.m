classdef test_ImpedanceViewer < matlab.unittest.TestCase
    %test_ImpedanceViewer  Intan impedance files: readImpedance, impedanceFiles, and the ImpedanceViewer window.
    %   The window is built hidden (Visible=false) and driven through its
    %   methods, the paths its controls take, on a file of ten channels
    %   (A-000 to A-009, 100 kOhm to 5 MOhm, A-003 switched off) and a probe
    %   of two shanks of four sites (chanMap 0-7, kcoords 1 and 2): eight
    %   of the channels on the probe, two off it.
    %
    %   Usage:  runtests("test_ImpedanceViewer")

    properties
        Dir string
        Probe = struct('chanMap', 0:7, 'xc', [0 0 20 20 200 200 220 220], 'yc', [0 40 20 60 0 40 20 60], ...
            'kcoords', [1 1 1 1 2 2 2 2])
        Magnitude = [100e3 150e3 200e3 300e3 400e3 600e3 800e3 1e6 2e6 5e6]
    end

    methods (TestMethodSetup)
        function makeDir(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.Dir = string(f.Folder);
        end
    end

    methods (Test)
        % ------------------------------------------------------------- readImpedance
        function readsTheFile(tc)
            f = tc.write(fullfile(tc.Dir, "SUBJ-1_261211_152800_impedance.csv"));
            [T, info] = readImpedance(f);
            tc.verifyEqual(T.Properties.VariableNames, {'Channel', 'Name', 'Port', 'Enabled', 'Magnitude', 'Phase', ...
                'SeriesR', 'SeriesC', 'HardwareNumber'});
            tc.verifyEqual(T.Channel, compose("A-%03d", (0:9).'));
            tc.verifyEqual(T.Name(1), "probe 1", 'a custom name');
            tc.verifyEqual(T.Name(2), "A-001");
            tc.verifyEqual(T.Port, repmat("Port A", 10, 1));
            tc.verifyEqual(T.Enabled, (0:9).' ~= 3);
            tc.verifyEqual(T.Magnitude, tc.Magnitude.', 'RelTol', 1e-12);
            tc.verifyEqual(T.Phase, -(60:69).');
            tc.verifyEqual(T.SeriesR(1), 1.1e5);
            tc.verifyEqual(T.SeriesC(1), 4.77e-10, 'RelTol', 1e-12);
            tc.verifyEqual(T.HardwareNumber, (0:9).', 'the number in the native name');
            tc.verifyEqual(info.File, f);
            tc.verifyEqual(info.Frequency, 1000);
            tc.verifyEqual(info.Time, datetime(2026, 12, 11, 15, 28, 0), 'the time in the name');
            tc.verifyEqual(info.NumberedBy, "name");
        end

        function twoPortsAreNumberedByPosition(tc)
            % A and B both have channel 000: numbered by position, as IntanReader numbers a recording of them all.
            f = fullfile(tc.Dir, "two_ports_impedance.csv");
            writelines(["Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1 kHz (ohms)"
                "A-000,A-000,Port A,1,1e5"; "A-001,A-001,Port A,1,2e5"; "B-000,B-000,Port B,1,3e5"; "B-001,B-001,Port B,1,4e5"], f);
            [T, info] = readImpedance(f);
            tc.verifyEqual(T.HardwareNumber, (0:3).');
            tc.verifyEqual(info.NumberedBy, "position");
            tc.verifyEqual(info.Frequency, 1000, '"1 kHz" in the header');
            tc.verifyEqual(T.Phase, NaN(4, 1), 'a column the file lacks is NaN');
        end

        function notAnImpedanceFileErrors(tc)
            f = fullfile(tc.Dir, "other.csv");
            writelines(["a,b"; "1,2"], f);
            tc.verifyError(@() readImpedance(f), 'readImpedance:NotImpedance');
            tc.verifyError(@() readImpedance(fullfile(tc.Dir, "none.csv")), 'readImpedance:NotFound');
        end

        % ------------------------------------------------------------- impedanceFiles
        function filesAndTheirTimes(tc)
            late = tc.write(fullfile(tc.Dir, "S_261211_152800_impedance.csv"));
            early = tc.write(fullfile(tc.Dir, "S_261211_090000_Impedance.CSV"));   % any letter case
            other = tc.write(fullfile(tc.Dir, "S_261210_120000_impedance.csv"));
            odd = tc.write(fullfile(tc.Dir, "S_261311_120000_impedance.csv"));     % month 13: the file's own time
            tc.write(fullfile(tc.Dir, "notes.csv"));
            mkdir(fullfile(tc.Dir, "X_261211_100000_impedance.csv"));             % a folder, not a file
            [f, t] = impedanceFiles(tc.Dir);
            tc.verifyEqual(sort(f), sort([late; early; other; odd]));
            tc.verifyEqual(t(f == late), datetime(2026, 12, 11, 15, 28, 0));
            tc.verifyEqual(t(f == early), datetime(2026, 12, 11, 9, 0, 0));
            tc.verifyLessThan(abs(t(f == odd) - datetime('now')), minutes(10), 'a name without a valid time: the file''s');
            tc.verifyTrue(issorted(t), 'oldest first');

            near = [datetime(2026, 12, 11, 14, 0, 0); datetime(2026, 12, 11, 10, 0, 0); datetime(2026, 12, 12, 15, 0, 0); NaT];
            [f, t] = impedanceFiles(tc.Dir, Near=near);
            tc.verifyEqual(f, [late; early; ""; ""], 'the nearest of the same day, before or after; none on another day');
            tc.verifyEqual(t(1), datetime(2026, 12, 11, 15, 28, 0));
            tc.verifyTrue(isnat(t(3)));

            [f, t] = impedanceFiles(fullfile(tc.Dir, "missing"));
            tc.verifyEmpty(f);
            tc.verifyEmpty(t);
        end

        % ------------------------------------------------------------- the window
        function showsTheTableTheProbeAndTheHistogram(tc)
            v = tc.open(Probe=tc.Probe);
            tc.verifyEqual(height(v.Data), 10);
            tc.verifyEqual(v.Data.Shank, [1 1 1 1 2 2 2 2 NaN NaN].', 'each channel''s shank from its site');
            D = v.Ctl.Table.Data;
            tc.verifyEqual(D.Ch, (1:10).', 'Ch: the hardware number + 1, as the probe map writes it');
            tc.verifyEqual(D.Channel, v.Data.Channel);
            tc.verifyEqual(D{:, 7}, round(tc.Magnitude.' / 1e3, 1), 'the magnitude in kOhm');
            tc.verifyEqual(D.Shank, ["1"; "1"; "1"; "1"; "2"; "2"; "2"; "2"; ""; ""]);
            tc.verifyTrue(v.Ctl.Table.ColumnSortable, 'a header click sorts the table');

            P = v.Picker;
            tc.verifyEqual(P.BodyChannels, {1:4, 5:8});
            C = v.siteColors();
            S = P.Sites;
            cmap = ImpedanceViewer.Colormap;
            tc.verifyEqual(C(S.channel == 1, :), cmap(1, :), 'the lowest magnitude: the bottom of the scale');
            tc.verifyEqual(v.RowColors(10, :), cmap(end, :), 'the highest: the top');
            tc.verifyFalse(any(all(C == 1, 2)), 'every site has its channel''s color');
            tc.verifyEqual(P.Crossed, 4, 'the channel switched off is crossed out');
            tc.verifyEqual(string(v.Ctl.ColorBar.Visible), "on");
            tc.verifyEqual(string(v.Ctl.ColorBar.Label.String), "Impedance at 1 kHz");
            tc.verifyTrue(any(contains(string(v.Ctl.ColorBar.TickLabels), "M" + char(937))));

            tc.verifyNumElements(v.Histograms, 1);
            tc.verifyEqual(sum(v.Histograms.Values), 10, 'All channels: every channel in the file');
            tc.verifyEqual(v.Ctl.HistAxes.XScale, 'log');
            v.setHistogram("shank");
            tc.verifyNumElements(v.Histograms, 2, 'Each shank: one histogram per shank');
            tc.verifyEqual(arrayfun(@(h) sum(h.Values), v.Histograms), [4 4]);
            probe = tc.Probe;
            probe.kcoords = [1 1 1 3 2 2 2 4];   % a Kilosort map that sorts one site of each shank on its own
            v.setProbe(probe, "groups.json");
            tc.verifyEqual(v.Data.Shank, [1 1 1 1 2 2 2 2 NaN NaN].', 'the shank is the one the site is on, not its kcoords group');
            tc.verifyNumElements(v.Histograms, 2, 'still one histogram per physical shank');
            v.setProbe(tc.Probe, "probe.json");
            tc.verifyEqual(v.Histograms(1).BinEdges, v.Histograms(2).BinEdges, 'on the same bins, over each other');
            tc.verifyEqual(v.Ctl.HistMode.Value, 'shank');

            s = string(v.Ctl.Summary.Text);
            tc.verifySubstring(s, "10 channel(s), 9 switched on in RHX.");
            tc.verifySubstring(s, "2 channel(s) are not on the probe.");
            tc.verifySubstring(string(v.Ctl.ProbeLabel.Text), "8 of 8 sites have an impedance");
            tc.verifySubstring(string(v.Fig.Name), "Impedance: S_261211_152800_impedance.csv");
            tc.verifySubstring(string(v.Ctl.File.Text), "measured 2026-12-11 15:28:00");
        end

        function colorsTheRowsAndChangesScale(tc)
            v = tc.open(Probe=tc.Probe);
            tbl = v.Ctl.Table;
            tc.verifyEqual(height(tbl.StyleConfigurations), 2, 'rows not colored: the switched-off channel gray and italic');
            v.setColorRows(true);
            tc.verifyTrue(v.Ctl.ColorRows.Value);
            S = tbl.StyleConfigurations;
            tc.verifyEqual(height(S), 11, 'a style per row, and the switched-off channel italic');
            first = S.Style(1);
            tc.verifyEqual(first.BackgroundColor, v.RowColors(1, :));
            tc.verifyEqual(first.FontColor, [1 1 1], 'white text on a dark row');
            tc.verifyEqual(S.TargetIndex{10}, 10);
            tc.verifyEqual(S.Style(10).FontColor, [0 0 0], 'black text on a light row');

            logColors = v.RowColors;
            v.setLogScale(false);
            tc.verifyNotEqual(v.RowColors(5, :), logColors(5, :), 'a linear scale colors the middle differently');
            tc.verifyEqual(v.RowColors([1 10], :), logColors([1 10], :), 'the ends stay the ends');
            tc.verifyEqual(v.Ctl.HistAxes.XScale, 'linear');
            tc.verifyEqual(height(tbl.StyleConfigurations), 11, 'the rows repainted in the new colors');
            v.setColorRows(false);
            tc.verifyEqual(height(tbl.StyleConfigurations), 2);
        end

        function anOpenChannelDoesNotSetTheScale(tc)
            m = [linspace(300e3, 600e3, 39), 20e6];   % one open channel
            lines = "Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms)," + ...
                "Impedance Phase at 1000 Hz (degrees),Series RC equivalent R (Ohms),Series RC equivalent C (Farads)";
            lines = [lines, compose("A-%03d,A-%03d,Port A,1,%.6g,-70,1.10e+05,4.77e-10", (0:39).', (0:39).', m.')'];
            f = tc.write(fullfile(tc.Dir, "S_261211_152800_impedance.csv"), lines);
            v = ImpedanceViewer(f, Probe=tc.Probe, Visible=false);
            tc.addTeardown(@() delete(v));
            top = prctile(v.Data.Magnitude, ImpedanceViewer.TopPercentile);   % of the values as the file writes them
            tc.assertLessThan(top, 1e6, 'the 95th percentile is among the ordinary channels');
            cmap = ImpedanceViewer.Colormap;
            tc.verifyEqual(v.RowColors(40, :), cmap(end, :), 'the open channel: the top color');
            tc.verifyEqual(v.RowColors(1, :), cmap(1, :), 'the lowest: the bottom');
            tc.verifyGreaterThan(v.RowColors(20, :) * [0.299; 0.587; 0.114], cmap(64, :) * [0.299; 0.587; 0.114], ...
                'the ordinary channels spread over the scale, not all at its bottom');
            labels = string(v.Ctl.ColorBar.TickLabels);
            tc.verifyEqual(labels(end), char(8805) + " " + ImpedanceViewer.ohmText(top), 'the color bar''s top: the cap, marked >=');
            tc.verifyEqual(v.Ctl.ColorBar.Ticks(end), log10(top), 'AbsTol', 1e-9);
            tc.verifySubstring(v.Ctl.Summary.Text, "Colors stop at the 95th percentile");
            v.setLogScale(false);
            tc.verifyEqual(v.RowColors(40, :), cmap(end, :), 'capped on the linear scale too');
            tc.verifyEqual(v.Ctl.ColorBar.Ticks(end), top, 'AbsTol', 1e-6);
        end

        function rowsAndSitesSelectEachOther(tc)
            probe = tc.Probe;
            probe.chanMap = [0:6 11];   % the last site's channel (12) is not in the file
            v = tc.open(Probe=probe);
            P = v.Picker;
            C = v.siteColors();
            tc.verifyEqual(C(P.Sites.channel == 12, :), [1 1 1], 'a site whose channel the file lacks is white');
            v.selectRows(3);
            tc.verifyEqual(v.Ctl.Table.Selection, 3);
            d = findobj(P.Axes, 'Type', 'scatter', 'Marker', 'd');
            tc.verifyEqual(d.XData, P.Sites.x(P.Sites.channel == 3).', 'the selected row''s site marked with a diamond');
            tc.verifySubstring(string(v.Ctl.Detail.Text), "A-002 (ch 3, shank 1): 200 k" + char(937) + " at -62" + char(176));
            v.clickSite(6);
            tc.verifyEqual(v.Selected, 6, 'a site click selects its row');
            tc.verifyEqual(v.Ctl.Table.Selection, 6);
            v.clickShank(2);
            tc.verifyEqual(v.Selected, 5:7, 'a shank click selects the rows of its sites');
            tc.verifySubstring(string(v.Ctl.Detail.Text), "3 channels selected");
            v.clickSite(12);
            tc.verifyEmpty(v.Selected);
            tc.verifySubstring(string(v.Ctl.Detail.Text), "not in the impedance file");
            v.selectRows(4);
            tc.verifySubstring(string(v.Ctl.Detail.Text), ", switched off.");
        end

        function withoutAProbe(tc)
            v = tc.open();
            tc.verifyEqual(height(v.Picker.Sites), 0);
            tc.verifyEqual(string(v.Ctl.ColorBar.Visible), "off");
            tc.verifyEqual(string(v.Ctl.HistMode.Enable), "off", 'Each shank needs a probe');
            tc.verifyEqual(string(v.Ctl.ProbeLabel.Text), "No probe");
            tc.verifyEqual(v.Data.Shank, NaN(10, 1));
            tc.verifyNumElements(v.Histograms, 1);
            pf = fullfile(tc.Dir, "probe2.json");
            writeJsonFile(pf, tc.Probe);
            v.setProbe(pf);
            tc.verifyEqual(v.ProbeName, "probe2.json");
            tc.verifyEqual(height(v.Picker.Sites), 8);
            tc.verifyEqual(string(v.Ctl.HistMode.Enable), "on");
            v.setProbe(fullfile(tc.Dir, "missing.json"));
            tc.verifyEqual(height(v.Picker.Sites), 0, 'a probe that cannot be read: none');
        end

        function foldersFindTheirFile(tc)
            % A copied session folder holds its own file; in the source's
            % layout the file is beside the recording folder, of its day.
            subj = fullfile(tc.Dir, "SUBJ-1");
            rec = fullfile(subj, "SUBJ-1_261211_151724");
            mkdir(rec);
            beside = tc.write(fullfile(subj, "SUBJ-1_261211_152800_impedance.csv"));
            t = datetime(2026, 12, 11, 15, 17, 24);
            tc.verifyEqual(ImpedanceViewer.fileFor(rec, t), beside);
            tc.verifyEqual(ImpedanceViewer.fileFor(rec, t + days(1)), "", 'another day''s file is not the recording''s');
            own = tc.write(fullfile(rec, "SUBJ-1_261211_152800_impedance.csv"));
            tc.verifyEqual(ImpedanceViewer.fileFor(rec, NaT), own, 'a file in the folder itself first');

            empty = fullfile(tc.Dir, "empty", "rec");
            mkdir(empty);
            v = ImpedanceViewer(empty, Visible=false);
            tc.addTeardown(@() delete(v));
            tc.verifyEqual(v.File, "");
            tc.verifySubstring(string(v.Ctl.File.Text), "No impedance file");
            tc.verifyEmpty(v.Ctl.Table.Data);
            v.load(rec, t);
            tc.verifyEqual(v.File, own, 'load shows another file in the same window');
            tc.verifyEqual(height(v.Ctl.Table.Data), 10);
            tc.verifyError(@() ImpedanceViewer(fullfile(tc.Dir, "nowhere"), Visible=false), 'ImpedanceViewer:NotFound');
            tc.verifyError(@() ImpedanceViewer(tc.write(fullfile(tc.Dir, "x.csv"), "a,b"), Visible=false), ...
                'readImpedance:NotImpedance');
        end

        function ohmsInWords(tc)
            o = char(937);
            tc.verifyEqual(ImpedanceViewer.ohmText([850 312e3 2.1e6 NaN]), ["850 " + o, "312 k" + o, "2.1 M" + o, ""]);
        end
    end

    methods
        function v = open(tc, varargin)
            %open  The viewer, hidden, on the ten-channel file.
            f = tc.write(fullfile(tc.Dir, "S_261211_152800_impedance.csv"));
            v = ImpedanceViewer(f, varargin{:}, Visible=false);
            tc.addTeardown(@() delete(v));
        end

        function f = write(tc, f, lines)
            %write  The ten-channel impedance file (or LINES) at F.
            f = string(f);
            if nargin < 3
                lines = "Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms)," + ...
                    "Impedance Phase at 1000 Hz (degrees),Series RC equivalent R (Ohms),Series RC equivalent C (Farads)";
                for k = 0:9
                    name = sprintf("A-%03d", k);
                    if k == 0; name = "probe 1"; end
                    lines(end + 1) = sprintf("A-%03d,%s,Port A,%d,%.6g,%d,1.10e+05,4.77e-10", ...
                        k, name, k ~= 3, tc.Magnitude(k + 1), -(60 + k)); %#ok<AGROW>
                end
            end
            writelines(lines, f);
        end
    end
end
