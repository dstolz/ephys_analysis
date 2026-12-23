classdef test_FigureDataTips < matlab.unittest.TestCase
    %test_FigureDataTips  What a data tip says of a map's row: the row's own value or label, never its number.
    %   Hand-made images and results given tips by FigureDataTips.attach (no
    %   dataset, no Chronux), read back with FigureDataTips.tipText. An ITPC
    %   map on a linear frequency axis: the row's frequency in Hz (also
    %   without a y label); a stack of them (drawImageStack): the same in
    %   every block, its offset taken off, on a linear and on a log
    %   frequency axis; an STRF's and a ripple transfer function's stack:
    %   octaves and ripple density, also in the block whose offset is 0. A
    %   heat map of 60 channels (renderHeatmap): the channel in the row
    %   drawn there, not the row; a PSTH's heat map of 50 groups: the
    %   group's value. A correlation map: the units of the cell's row and
    %   column (also of more than 40 units, renderCorrMap), and neither where
    %   nothing names them. A map's row nothing names is left out. A stacked
    %   map's block: its trial group's label, not its row's name. The panels
    %   of real figures are drawn in
    %   test_EphysAnalysisFigures (8 to 10).
    %
    %   Usage:  runtests("test_FigureDataTips")

    properties
        ax   % the axes drawn into, in an invisible figure
    end

    methods (TestClassSetup)
        function paths(tc)
            here = fileparts(mfilename('fullpath'));
            addpath(here);
            addpath(fullfile(fileparts(here), 'pipeline'));
            tc.applyFixture(AppPrefsFixture);   % the default fields, whatever the user chose
        end
    end

    methods (TestMethodSetup)
        function axesToDrawInto(tc)
            fig = figure('Visible', 'off');
            tc.addTeardown(@() delete(fig));
            tc.ax = axes(fig);
        end
    end

    methods
        function attach(tc, type, options, R)
            % tips on what tc.ax holds, as a panel of TYPE drawn from the result R
            lay = struct('name', "layer", 'skip', "", 'R', R);
            F = struct('dataset', "hand", 'groups', table("all", 'VariableNames', {'label'}), 'epochs', [], ...
                'panels', struct('layers', lay));
            spec = struct('panels', struct('id', "p1", 'type', type, 'options', options));
            h = struct('panels', struct('axes', tc.ax, 'extraAxes', gobjects(1, 0)));
            FigureDataTips.attach(F, spec, h);
        end

        function im = blockOf(tc, name)
            % the image of the stack's block NAME
            im = findobj(tc.ax, 'Tag', 'image');
            im = im(arrayfun(@(o) string(getappdata(o, 'PlotGroup')) == name, im));
        end
    end

    methods (Test)
        function linearFrequencyRow(tc)
            f = (4:4:40).';
            t = -0.2:0.1:0.8;
            Z = reshape(1:110, 10, 11);
            im = tagPart(imagesc(tc.ax, t, f, Z), "image", "LFP ch 1");
            set(tc.ax, 'YDir', 'normal', 'YTick', [10 20 30]);
            ylabel(tc.ax, 'Frequency (Hz)');
            o = struct('overTime', true, 'freqScale', "linear");
            tc.attach("itpc", o, struct('f', f));
            L = FigureDataTips.tipText(im, [t(6) 28]);   % row 7, column 6
            tc.verifyTrue(any(L == "Frequency: 28 Hz"), strjoin(L, " | "));
            tc.verifyTrue(any(L == "Value: 57"), strjoin(L, " | "));
            ylabel(tc.ax, '');
            tc.attach("itpc", o, struct('f', f));
            L = FigureDataTips.tipText(im, [t(6) 28]);
            tc.verifyTrue(any(L == "Frequency: 28 Hz"), "without a y label: " + strjoin(L, " | "));
        end

        function stackedFrequencyRow(tc)
            f = (4:4:40).';
            t = -0.2:0.1:0.8;
            Z = repmat(reshape(1:110, 10, 11), 1, 1, 2);
            for scale = ["linear" "log"]
                cla(tc.ax, 'reset');
                y = f;
                Zs = Z;
                r = 7;   % the 28 Hz bin's row
                if scale == "log"
                    [y, Zs, fRow] = logFrequencyRows(f, Z);
                    r = find(fRow == 28, 1);
                end
                S = drawImageStack(tc.ax, t, y, Zs, ["a" "b"], [1 0 0; 0 0 1], 1);
                ylabel(tc.ax, 'Level (4-40 Hz per row)');
                tc.attach("itpc", struct('overTime', true, 'freqScale', scale), struct('f', f));
                names = ["a" "b"];
                for g = 1:2
                    L = FigureDataTips.tipText(tc.blockOf(names(g)), [t(6) S.offset(g) + y(r)]);
                    tc.verifyTrue(any(L == "Frequency: 28 Hz") && any(L == "Value: 57"), ...
                        scale + ", block " + names(g) + ": " + strjoin(L, " | "));
                end
            end
        end

        function stackedMapTrialGroup(tc)
            % a stack's blocks are tagged with their row names ("30"); the tip gives the group's label ("Depth 30")
            f = (4:4:40).';
            t = -0.2:0.1:0.8;
            S = drawImageStack(tc.ax, t, f, zeros(10, 11, 2), ["30" "50"], [1 0 0; 0 0 1], 1);
            R = struct('f', f, 'groups', table(["Depth 30"; "Depth 50"], [30; 50], 'VariableNames', {'label', 'Depth'}));
            tc.attach("itpc", struct('overTime', true, 'freqScale', "linear"), R);
            names = ["30" "50"];
            for g = 1:2
                L = FigureDataTips.tipText(tc.blockOf(names(g)), [t(6) S.offset(g) + 28]);
                tc.verifyTrue(any(L == "Trial group: Depth " + names(g)), strjoin(L, " | "));
                tc.verifyFalse(any(L == "Layer: " + names(g)), "the row's name is no layer: " + strjoin(L, " | "));
            end
        end

        function correlationMapOfManyUnits(tc)
            % more than 40 units have no tick labels: the image's RowLabels name the cell's row and column
            n = 41;
            R = struct('kind', "corrmap", 'r', reshape(1:n^2, n, n) / 2000, 'labels', "u" + (1:n).', ...
                'meta', table((1:n).', 'VariableNames', {'y'}), 'groups', table("all", 'VariableNames', {'label'}), ...
                'nEpochs', 10, 'meanR', 0.5, 'type', "pearson", 'metric', "mean");
            style = struct('SortShank', false, 'SortDepth', true, 'LabelShank', false, 'LabelDepth', false);
            renderCorrMap(R, tc.ax, Style=style);   % the top of the probe (unit 41) first
            im = findobj(tc.ax, 'Type', 'image');
            tc.attach("corrmap", struct(), R);
            L = FigureDataTips.tipText(im, [1 2]);   % column 1 (u41), row 2 (u40): r(40, 41) = 1680 / 2000
            tc.verifyEqual(L(startsWith(L, "Units")), ["Units: u41"; "Units: u40"]);
            tc.verifyTrue(any(endsWith(L, ": 0.84")), strjoin(L, " | "));
        end

        function stackedStrfRow(tc)
            y = 0.5:1:4.5;   % the bottom block's offset is 0
            x = 1:3;
            S = drawImageStack(tc.ax, x, y, zeros(5, 3, 2), ["a" "b"], [1 0 0; 0 0 1], 1);
            tc.assertEqual(S.offset(2), 0);
            ylabel(tc.ax, 'Set (rows)');
            R = struct('kind', "rippleStrf", 'sets', struct('freq', [4000 8000]));
            names = ["a" "b"];
            for g = 1:2
                tc.attach("strf", struct('view', "rtf"), R);
                L = FigureDataTips.tipText(tc.blockOf(names(g)), [2 S.offset(g) + 3.5]);
                tc.verifyTrue(any(L == "Ripple density: 3.5 cyc/oct"), strjoin(L, " | "));
                tc.attach("strf", struct('view', "strf"), R);
                L = FigureDataTips.tipText(tc.blockOf(names(g)), [2 S.offset(g) + 3.5]);
                tc.verifyTrue(any(L == "Octaves above 4 kHz: 3.5"), strjoin(L, " | "));
            end
        end

        function heatmapOfManyChannels(tc)
            n = 60;
            R = struct('kind', "evoked", 'mean', repmat(1:n, 3, 1), 't', [0; 0.1; 0.2], 'units', "uV", 'n', 5, ...
                'labels', "ch" + (1:n).', 'meta', table((1:n).', 'VariableNames', {'y'}), ...
                'groups', table("all", 'VariableNames', {'label'}));
            style = struct('SortShank', false, 'SortDepth', true, 'LabelShank', false, 'LabelDepth', false);
            renderHeatmap(R, tc.ax, Style=style);   % the top of the probe (channel 60) in row 1
            im = findobj(tc.ax, 'Type', 'image');
            tc.attach("heatmap", struct(), R);
            L = FigureDataTips.tipText(im, [0.1 57]);
            tc.verifyTrue(any(L == "Channels: ch4"), "row 57 is channel 4: " + strjoin(L, " | "));
            tc.verifyTrue(any(L == "Value: 4 uV"), strjoin(L, " | "));
        end

        function psthHeatmapOfManyGroups(tc)
            depth = (2:2:100).';
            im = tagPart(imagesc(tc.ax, [0 0.1 0.2], 1:50, zeros(50, 3)), "image", "layer");
            set(tc.ax, 'YDir', 'reverse', 'YTick', 1:2:49, 'YTickLabel', string(depth(1:2:49)));
            ylabel(tc.ax, 'Depth');
            R = struct('groups', table("Depth " + depth, depth, 'VariableNames', {'label', 'Depth'}));
            tc.attach("psth", struct(), R);
            L = FigureDataTips.tipText(im, [0.1 38]);   % a row between two ticks
            tc.verifyTrue(any(L == "Depth: 76"), strjoin(L, " | "));
        end

        function correlationMapUnits(tc)
            im = tagPart(imagesc(tc.ax, 1:3, 1:3, [1 2 3; 4 5 6; 7 8 9]), "image", "all");
            set(tc.ax, 'YDir', 'reverse', 'XTick', 1:3, 'YTick', 1:3, 'XTickLabel', ["u11" "u12" "u13"], ...
                'YTickLabel', ["u11" "u12" "u13"]);
            xlabel(tc.ax, 'Units');
            ylabel(tc.ax, 'Units');
            tc.attach("corrmap", struct(), struct('kind', "corrmap"));
            L = FigureDataTips.tipText(im, [3 2]);
            tc.verifyEqual(L(startsWith(L, "Units")), ["Units: u13"; "Units: u12"]);   % its column, its row
            tc.verifyTrue(any(L == "Value: 6"), strjoin(L, " | "));
            set(tc.ax, 'XTick', [1 3], 'YTick', [1 3], 'XTickLabel', ["1" "3"], 'YTickLabel', ["1" "3"]);
            tc.attach("corrmap", struct(), struct('kind', "corrmap"));
            L = FigureDataTips.tipText(im, [3 2]);
            tc.verifyFalse(any(startsWith(L, "Units")), "nothing names the rows: " + strjoin(L, " | "));
            tc.verifyTrue(any(L == "Value: 6"), strjoin(L, " | "));
        end
    end
end
