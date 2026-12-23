classdef test_EpochGroupCounts < matlab.unittest.TestCase
    %test_EpochGroupCounts  EpochGroupCounts' marking of groups with few epochs, on made-up counts.
    %   The window on a real dataset (its counts, table and copied text) is
    %   test_EphysDatasetBrowser's groupCountsWindow.

    methods (Test)
        function barsMarkFewEpochs(tc)
            f = figure('Visible', 'off');
            tc.addTeardown(@() delete(f));
            ax = axes(f);
            colors = repmat([0 0.4 0.7], 3, 1);
            EpochGroupCounts.drawBars(ax, [12; 3; 0], ["a"; "b"; "c"], colors);
            tc.verifyEqual(countColor(ax, "12"), [0.1 0.1 0.1], 'Enough epochs: not marked.');
            tc.verifyEqual(countColor(ax, "3"), [0.75 0.1 0.1], 'Fewer than 5.');
            tc.verifyEqual(countColor(ax, "0"), [0.75 0.1 0.1], 'None at all.');
            L = findall(ax, 'Tag', 'minEpochs');
            tc.verifyNumElements(L, 1);
            tc.verifyEqual(L.YData, [5 5]);
            tc.verifySubstring(string(ax.Title.String), "minimum 5");
        end

        function lineStaysInView(tc)
            f = figure('Visible', 'off');
            tc.addTeardown(@() delete(f));
            ax = axes(f);
            EpochGroupCounts.drawBars(ax, [2; 1], ["a"; "b"], [0 0 1; 1 0 0], 5);
            tc.verifyEqual(ax.YLim, [0 6], 'AbsTol', 1e-12);
        end

        function noMarkWithoutFewEpochs(tc)
            f = figure('Visible', 'off');
            tc.addTeardown(@() delete(f));
            ax = axes(f);
            EpochGroupCounts.drawBars(ax, [5; 7], ["a"; "b"], [0 0 1; 1 0 0]);   % 5 is not below 5
            tc.verifyEmpty(findall(ax, 'Tag', 'minEpochs'));
            tc.verifyEqual(string(ax.Title.String), "Epochs per group");
            cla(ax);
            EpochGroupCounts.drawBars(ax, [1; 0], ["a"; "b"], [0 0 1; 1 0 0], 0);   % 0: mark none
            tc.verifyEmpty(findall(ax, 'Tag', 'minEpochs'));
        end

        function summaryCountsFewGroups(tc)
            src = struct('hasTrials', false, 'nTrials', 0);
            E = table([NaN; NaN; NaN], 'VariableNames', {'trial'});
            E.Properties.UserData = struct('scope', "recording", 'nDroppedNoSequence', 0, ...
                'nDroppedNoStop', 0, 'nDroppedEdge', 0, 'nDroppedArtifact', 0);
            G = table([3; 0], 'VariableNames', {'n'});
            line1 = "3 epochs in 2 groups (recording scope).";
            tc.verifyEqual(EpochGroupCounts.summary(src, E, G), ...
                line1 + " 2 of 2 groups are below the minimum of 5 epochs (1 with none).");
            tc.verifyEqual(EpochGroupCounts.summary(src, E, G, MinEpochs=3), ...
                line1 + " 1 of 2 groups is below the minimum of 3 epochs (1 with none).");
            tc.verifyEqual(EpochGroupCounts.summary(src, E, G, MinEpochs=0), line1);
            tc.verifyEqual(EpochGroupCounts.summary(src, E, G, Kept=[7; 8]), line1);
        end

        function settingAndEmptyTable(tc)
            w = EpochGroupCounts(Visible=false, WindowStyle="normal");
            tc.addTeardown(@() delete(w));
            tc.verifyEqual(w.MinEpochs, 5);
            w.setMinEpochs(8);
            tc.verifyEqual(w.MinEpochs, 8);
            tc.verifyError(@() w.setMinEpochs(-1), 'MATLAB:validators:mustBeNonnegative');
            tc.verifyNumElements(findall(w.Fig, 'Tag', 'copyCounts'), 1);
            % nothing counted: nothing is written to the clipboard
            txt = w.copyTable(Clipboard=@(s) error('test:Written', 'The clipboard was written.'));
            tc.verifyEqual(txt, "");
        end
    end
end


function c = countColor(ax, what)
%countColor  The color of the count label that reads WHAT.
t = findall(ax, 'Tag', 'epochCount');
c = t(strtrim(string({t.String})) == what).Color;
end
