classdef EpochGroupCounts < handle
    %EpochGroupCounts  A window that counts one dataset's epochs per group: a bar per group and a table.
    %   W = EpochGroupCounts() opens the window; W.update(SRC, REF, WIN, SEL)
    %   cuts the dataset SRC (loadAnalysisSource) into epochs with the event
    %   reference REF (eventRef), the epoch window WIN (epochWindow) and the
    %   trial selection SEL (trialSelection), through epochTable as
    %   epochMatrix does, and counts them by group: grouped by Depth, a bar
    %   per depth with the number of its epochs. EphysDatasetBrowser opens it
    %   (the Trials tab's "Epochs per group" button, showGroupCounts); the
    %   analysis app's Alignment tab draws the same bars (drawBars).
    %
    %   The window, top to bottom:
    %     the heading (update's Title)
    %     the count: "N epochs from M of T trials in G groups (scope
    %       scope)" and the events dropped, why (summary); or, in red, why
    %       there are none
    %     "Show the epochs Pairing and Artifacts exclude": off (default),
    %       each bar counts the epochs the selection keeps; on, each bar
    %       counts the epochs of every pairing flag, with or without an
    %       artifact, and stacks the ones Pairing (gray) and the artifacts
    %       (red) exclude on the kept ones (withExcluded)
    %     the bars: one per group in its color, in the selection's group
    %       order, its count on top
    %     the table: a row per bar, the group's trials (those the
    %       selection keeps), its epochs and, with the excluded shown, the
    %       epochs Pairing and the artifacts exclude
    %     "Copy table": the table on the clipboard (copyTable), and what
    %       happened beside it
    %
    %   Few epochs: a group with fewer kept epochs than MinEpochs (default 5,
    %   DefaultMinEpochs; 0 marks none), a group with no epoch included, is
    %   marked: its count in red, a dashed line at the minimum across the
    %   bars, its table row shaded, and the count line says how many groups
    %   are below the minimum (and how many of them have none). It is a
    %   screening aid, not a statistical test: it changes no count and leaves
    %   out no group.
    %
    %   W = EpochGroupCounts(Name=Value)
    %     Position     the window's [left bottom width height]
    %     Visible      true (default) | false
    %     WindowStyle  "alwaysontop" (default: it stays above the browser,
    %                  whose controls keep working) | "normal"
    %     Owner        a figure: the window closes with it
    %     MinEpochs    groups with fewer kept epochs are marked (5; 0 = none)
    %
    %   W.update(SRC, REF, WIN, SEL, Title=) counts and draws;
    %   W.setExcluded(TF) shows the excluded epochs or not; W.setMinEpochs(N)
    %   sets the minimum; TXT = W.copyTable() copies the table as
    %   tab-separated text; W.clear(MSG) empties it with a message;
    %   W.close() closes it (so does its close box); W.isOpen().
    %
    %   What it drew:
    %     Heading   update's Title
    %     Summary   the count line
    %     Message   what went wrong ("" if nothing)
    %     Groups    epochTable's groups (index, label, color, n: the
    %               epochs, nTrials: the trials the selection keeps)
    %     Counts    table, a row per bar: Group, Trials (NaN without paired
    %               trials, or when the selection fails), Epochs and, with
    %               Excluded, PairingExcludes and ArtifactsExclude
    %     Excluded  the excluded epochs are shown
    %     MinEpochs the minimum number of epochs a group is marked below
    %
    %   For any axes (the analysis app's Alignment tab uses them):
    %     [N, LABEL, COLOR] = EpochGroupCounts.withExcluded(SRC, REF, WIN, SEL, E, G)
    %         per group [kept, excluded by Pairing, excluded by an
    %         artifact]: E and G epochTable's with SEL (table() when it
    %         gave none)
    %     EpochGroupCounts.drawBars(AX, N, LABEL, COLOR, MINEPOCHS)
    %         a bar per row of N in its color, its count on top (Tag
    %         "epochCount"); N's columns 2-3 stacked on (Pairing, artifacts);
    %         the groups whose N(:,1) is below MINEPOCHS (default 5) marked
    %         (red count, a dashed line, Tag "minEpochs")
    %     S = EpochGroupCounts.summary(SRC, E, G, MinEpochs=M, Kept=N1)
    %         the count line; N1, the kept epochs of each group drawn
    %         (default G.n), those below M (default 5) counted in it
    %
    %   See also epochTable, selectTrials, EpochDiagram, EphysDatasetBrowser,
    %   EphysFigGenApp.

    properties (SetAccess = private)
        Fig                                     % the window (uifigure)
        Heading (1,1) string = ""               % what it shows (update's Title)
        Summary (1,1) string = ""               % the count line
        Message (1,1) string = ""               % what went wrong ("" if nothing)
        Groups table = table()                  % epochTable's groups
        Counts table = table()                  % a row per bar: Group, Trials, Epochs (, PairingExcludes, ArtifactsExclude)
        Excluded (1,1) logical = false          % the epochs Pairing and Artifacts exclude are shown
        MinEpochs (1,1) double = EpochGroupCounts.DefaultMinEpochs   % groups with fewer kept epochs are marked (0 = none)
    end

    properties (Constant)
        DefaultMinEpochs = 5   % a screening aid: below this, SEMs, auROC calls and tuning points are easily over-read
    end

    properties (Access = private)
        Ui struct = struct()
        Src = []                                % the dataset counted ([] when none)
        Ref = []                                % eventRef
        Win = []                                % epochWindow
        Sel = []                                % trialSelection
        OwnerListener = []
    end

    properties (Constant, Access = private)
        ErrorColor = [0.75 0.1 0.1]
        TextColor = [0.1 0.1 0.1]
        NoteColor = [0.35 0.35 0.35]
        NoData = "Scan and pick a dataset to see its epochs per group."
    end

    methods
        function obj = EpochGroupCounts(opts)
            arguments
                opts.Position (1,4) double = [260 140 640 620]
                opts.Visible (1,1) logical = true
                opts.WindowStyle (1,1) string {mustBeMember(opts.WindowStyle, ["alwaysontop" "normal"])} = "alwaysontop"
                opts.Owner = []
                opts.MinEpochs (1,1) double {mustBeInteger, mustBeNonnegative} = EpochGroupCounts.DefaultMinEpochs
            end
            obj.MinEpochs = opts.MinEpochs;
            obj.Fig = uifigure("Name", "Epochs per group", "Position", opts.Position, "Visible", opts.Visible, ...
                "WindowStyle", opts.WindowStyle, "CloseRequestFcn", @(~, ~) obj.close());
            obj.build();
            if ~isempty(opts.Owner) && isvalid(opts.Owner)
                obj.OwnerListener = listener(opts.Owner, 'ObjectBeingDestroyed', @(~, ~) obj.close());
            end
            obj.clear(obj.NoData);
        end

        function delete(obj)
            obj.close();
        end

        function tf = isOpen(obj)
            %isOpen  The window is still there.
            tf = ~isempty(obj.Fig) && isvalid(obj.Fig);
        end

        function close(obj)
            %close  Close the window.
            if ~isempty(obj.OwnerListener) && isvalid(obj.OwnerListener)
                delete(obj.OwnerListener);
            end
            if obj.isOpen(); delete(obj.Fig); end
        end

        function update(obj, src, ref, win, sel, opts)
            %update  Count the epochs REF, WIN and SEL cut from the dataset SRC, by group, and draw them.
            arguments
                obj (1,1) EpochGroupCounts
                src (1,1) struct
                ref = []
                win = []
                sel = []
                opts.Title (1,1) string = ""
            end
            if ~obj.isOpen(); return; end
            obj.Src = src;
            obj.Ref = ref;
            obj.Win = win;
            obj.Sel = sel;
            obj.Heading = opts.Title;
            obj.draw();
        end

        function setExcluded(obj, tf)
            %setExcluded  Stack the epochs Pairing and Artifacts exclude on the kept ones (TF true), or count the kept only.
            obj.Excluded = logical(tf);
            if ~obj.isOpen(); return; end
            obj.Ui.Excluded.Value = obj.Excluded;
            if ~isempty(obj.Src); obj.draw(); end
        end

        function setMinEpochs(obj, m)
            %setMinEpochs  Mark the groups with fewer than M kept epochs (0: mark none).
            arguments
                obj (1,1) EpochGroupCounts
                m (1,1) double {mustBeInteger, mustBeNonnegative}
            end
            obj.MinEpochs = m;
            if ~obj.isOpen(); return; end
            obj.Ui.Note.Text = obj.noteText();
            if ~isempty(obj.Src); obj.draw(); end
        end

        function txt = copyTable(obj, opts)
            %copyTable  The table on the clipboard, as tab-separated text with a header row; returns the text.
            %   TXT = W.copyTable() copies the rows of W.Counts under the
            %   table's column names (Group, Trials, Epochs and, with the
            %   excluded shown, Pairing excludes and Artifacts exclude), in
            %   the selection's group order however the table is sorted, to
            %   paste into a spreadsheet. A trial count there is none of
            %   (NaN) is an empty cell. TXT is "" with an empty table, and the
            %   clipboard is left alone. A clipboard that cannot be written
            %   is said in the window (or warned), and TXT is still returned.
            %   Clipboard=F writes through F(TEXT) instead of clipboard().
            arguments
                obj (1,1) EpochGroupCounts
                opts.Clipboard (1,1) function_handle = @(s) clipboard('copy', s)
            end
            txt = "";
            T = obj.Counts;
            if height(T) == 0
                obj.copyStatus("Nothing to copy: the table is empty.", true);
                return
            end
            T.Properties.VariableNames = shownNames(T);
            txt = TrialDataExport.tableText(T);
            try
                opts.Clipboard(char(txt));
            catch ME
                msg = "The clipboard is not available here: " + string(ME.message);
                if obj.isOpen()
                    obj.copyStatus(msg, true);
                else
                    warning('EpochGroupCounts:Clipboard', '%s', msg);
                end
                return
            end
            rows = "rows";
            if height(T) == 1; rows = "row"; end
            obj.copyStatus(sprintf("Copied %d %s and a header row (tab-separated).", height(T), rows), false);
        end

        function clear(obj, msg)
            %clear  Nothing to count: say why.
            arguments
                obj (1,1) EpochGroupCounts
                msg (1,1) string = ""
            end
            if ~obj.isOpen(); return; end
            obj.Src = [];
            obj.Heading = "";
            obj.Summary = "";
            obj.Message = msg;
            obj.Groups = table();
            obj.Counts = table();
            U = obj.Ui;
            U.Title.Text = "";
            U.Summary.Text = msg;
            U.Summary.FontColor = obj.NoteColor;
            resetAxes(U.Axes);
            U.Axes.XTick = [];
            U.Axes.YTick = [];
            removeStyle(U.Table);
            U.Table.Data = table();
            U.CopyStatus.Text = "";
        end
    end

    methods (Static)
        function [n, label, color] = withExcluded(src, ref, win, sel, E, G)
            %withExcluded  Per group: [kept, excluded by Pairing, excluded by an artifact] epochs.
            %   The epochs of every pairing flag with the artifact epochs kept, in
            %   their groups; an epoch the selection keeps (E, by its event) is
            %   kept, one it drops that touches an artifact on a trial of a
            %   ticked flag is the artifacts', the rest Pairing's. Groups keep
            %   their colors (G).
            sel = trialSelection(sel);
            every = sel;
            every.pairingFlags = string.empty(1, 0);
            every.maxGroups = Inf;
            [Ea, Ga] = epochTable(src, ref, Window=win, Selection=every, Artifacts="keep");
            kept = false(height(Ea), 1);
            if height(E) > 0; kept = ismember(Ea.t0, E.t0); end
            flagOk = true(height(Ea), 1);
            if src.hasTrials && ~isempty(sel.pairingFlags) && ismember("PairingFlag", string(src.trials.Properties.VariableNames))
                has = isfinite(Ea.trial);
                flagOk(has) = ismember(string(src.trials.PairingFlag(Ea.trial(has))), sel.pairingFlags);
            end
            art = ~kept & flagOk & Ea.artifact & sel.excludeArtifacts;
            pair = ~kept & ~art;
            nG = height(Ga);
            n = [accumarray(Ea.groupIndex, kept, [nG 1]) accumarray(Ea.groupIndex, pair, [nG 1]) accumarray(Ea.groupIndex, art, [nG 1])];
            label = Ga.label;
            color = Ga.color;
            if height(G) > 0
                [in, at] = ismember(label, G.label);
                color(in, :) = G.color(at(in), :);
            end
        end

        function drawBars(ax, n, label, color, minEpochs)
            %drawBars  A bar per group in its color, its count on top; columns 2-3 of N stacked on (Pairing, artifacts).
            %   The groups whose kept epochs N(:,1) are below MINEPOCHS
            %   (default DefaultMinEpochs; 0 marks none) have their count in
            %   red, and a dashed line crosses the bars at MINEPOCHS.
            if nargin < 5; minEpochs = EpochGroupCounts.DefaultMinEpochs; end
            nG = size(n, 1);
            x = 1:nG;
            if size(n, 2) == 1
                b = bar(ax, x, n, 'FaceColor', 'flat');
                b.CData = color;
            else
                b = bar(ax, x, n, 'stacked', 'FaceColor', 'flat');
                b(1).CData = color;
                b(2).CData = repmat([0.74 0.74 0.74], nG, 1);
                b(3).CData = repmat([0.93 0.45 0.40], nG, 1);
                names = ["kept" "Pairing excludes" "artifacts exclude"];
                on = [true any(n(:, 2:3) > 0, 1)];
                legend(ax, b(on), names(on), 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off', ...
                    'AutoUpdate', 'off');
            end
            tot = sum(n, 2);
            low = n(:, 1) < minEpochs;
            top = max([tot; 1]);
            if any(low); top = max(top, minEpochs); end   % the line stays in view
            ax.YLim = [0 top * 1.2];   % room for the counts
            fs = 11 - 2 * (nG > 6);
            t = text(ax, x, tot, " " + string(tot) + " ", 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
                'FontSize', fs, 'FontWeight', 'bold', 'Color', [0.1 0.1 0.1], 'Clipping', 'off', 'Tag', 'epochCount');
            what = "Epochs per group";
            if any(low)
                set(t(low), 'Color', EpochGroupCounts.ErrorColor);
                line(ax, [0.4 nG + 0.6], [minEpochs minEpochs], 'LineStyle', '--', 'LineWidth', 1, ...
                    'Color', EpochGroupCounts.ErrorColor, 'Tag', 'minEpochs');
                what = what + " (dashed: minimum " + minEpochs + ")";
            end
            set(ax, 'XTick', x, 'XTickLabel', label, 'TickLabelInterpreter', 'none', 'XLim', [0.4 nG + 0.6], ...
                'XTickLabelRotation', 30 * (nG > 2));   % the labels clear each other beside the epoch diagram
            ylabel(ax, 'Epochs');
            title(ax, what);
        end

        function s = summary(src, E, G, opts)
            %summary  The count line: "N epochs from M of T trials in G groups (scope scope)", then what was dropped, why.
            %   When groups have fewer than MinEpochs kept epochs (Kept, a
            %   count per group drawn; default G.n), a second sentence says
            %   how many, of how many, and the minimum.
            arguments
                src (1,1) struct
                E table
                G table
                opts.MinEpochs (1,1) double = EpochGroupCounts.DefaultMinEpochs
                opts.Kept double = []
            end
            U = E.Properties.UserData;
            nT = numel(unique(E.trial(isfinite(E.trial))));
            s = sprintf("%d epochs", height(E));
            if src.hasTrials
                s = s + sprintf(" from %d of %d trials", nT, src.nTrials);
            end
            if height(G) > 1; s = s + sprintf(" in %d groups", height(G)); end
            s = s + " (" + U.scope + " scope)";
            if U.nDroppedNoSequence > 0; s = s + sprintf("; %d the sequence did not follow", U.nDroppedNoSequence); end
            if U.nDroppedNoStop > 0; s = s + sprintf("; %d without a stop event", U.nDroppedNoStop); end
            if U.nDroppedEdge > 0; s = s + sprintf("; %d leave the recording", U.nDroppedEdge); end
            if U.nDroppedArtifact > 0; s = s + sprintf("; %d touch an artifact period", U.nDroppedArtifact); end
            s = s + ".";
            kept = opts.Kept;
            if isempty(kept); kept = G.n; end
            low = kept < opts.MinEpochs;
            if ~any(low); return; end
            verb = "are";
            if nnz(low) == 1; verb = "is"; end
            groups = "groups";
            if numel(kept) == 1; groups = "group"; end
            s = s + sprintf(" %d of %d %s %s below the minimum of %d epochs", nnz(low), numel(kept), groups, verb, ...
                opts.MinEpochs);
            none = nnz(low & kept == 0);
            if none > 0; s = s + sprintf(" (%d with none)", none); end
            s = s + ".";
        end
    end

    methods (Access = private)
        function build(obj)
            g = uigridlayout(obj.Fig, [7 1], "RowHeight", {22, 'fit', 22, '2x', 'fit', '1x', 26}, ...
                "Padding", [12 10 12 10], "RowSpacing", 6);
            U = struct();
            U.Title = uilabel(g, "Text", "", "FontWeight", "bold", "FontSize", 14, "Interpreter", "none");
            U.Summary = uilabel(g, "Text", "", "WordWrap", "on", "FontWeight", "bold");
            U.Excluded = uicheckbox(g, "Text", "Show the epochs Pairing and Artifacts exclude", "Value", obj.Excluded, ...
                "ValueChangedFcn", @(src, ~) obj.setExcluded(src.Value), ...
                "Tooltip", "Off: each bar counts the epochs the selection keeps. On: each bar counts the epochs of every " + ...
                "pairing flag, with or without an artifact, and stacks the ones the Pairing ticks (gray) and the artifacts " + ...
                "(red) exclude on the kept ones (the group's color).");
            U.Axes = uiaxes(g);
            U.Axes.FontSize = 10;
            U.Axes.TickLabelInterpreter = 'none';
            U.Note = uilabel(g, "Text", obj.noteText(), "WordWrap", "on", "FontColor", obj.NoteColor);
            U.Table = uitable(g, "RowName", {}, "ColumnWidth", 'auto', "ColumnSortable", true);
            bottom = uigridlayout(g, [1 2], "ColumnWidth", {120, '1x'}, "Padding", [0 0 0 0]);
            uibutton(bottom, "Text", "Copy table", "Icon", buttonIcon("clipboard"), ...
                "ButtonPushedFcn", @(~, ~) obj.copyTable(), "Tag", "copyCounts", ...
                "Tooltip", "Copy the table below the bars, with a header row, as tab-separated text to paste into a spreadsheet.");
            U.CopyStatus = uilabel(bottom, "Text", "", "Interpreter", "none");
            obj.Ui = U;
        end

        function draw(obj)
            %draw  epochTable on the dataset update kept: the count line, the bars and the table.
            U = obj.Ui;
            ax = U.Axes;
            resetAxes(ax);
            U.Title.Text = obj.Heading;
            removeStyle(U.Table);
            U.Table.Data = table();
            U.CopyStatus.Text = "";
            obj.Groups = table();
            obj.Counts = table();
            obj.Message = "";
            src = obj.Src;
            try
                [E, G] = epochTable(src, obj.Ref, Window=obj.Win, Selection=obj.Sel);
            catch ME
                obj.Message = string(ME.message);
                obj.say("No epochs: " + obj.Message, true);
                if obj.Excluded
                    try   % what Pairing and the artifacts took, when they took every epoch
                        [n, label, color] = EpochGroupCounts.withExcluded(src, obj.Ref, obj.Win, obj.Sel, table(), table());
                        EpochGroupCounts.drawBars(ax, n, label, color, obj.MinEpochs);
                        obj.fillCounts(src, selectedGroups(src, obj.Sel), n, label);
                    catch
                    end
                end
                return
            end
            obj.Groups = G;
            n = G.n; label = G.label; color = G.color;
            why = "";
            if obj.Excluded
                try
                    [n, label, color] = EpochGroupCounts.withExcluded(src, obj.Ref, obj.Win, obj.Sel, E, G);
                catch ME
                    obj.Message = string(ME.message);
                    why = " (Excluded epochs not counted: " + obj.Message + ")";
                end
            end
            obj.say(EpochGroupCounts.summary(src, E, G, MinEpochs=obj.MinEpochs, Kept=n(:, 1)) + why, false);
            EpochGroupCounts.drawBars(ax, n, label, color, obj.MinEpochs);
            obj.fillCounts(src, G, n, label);
        end

        function fillCounts(obj, src, G, n, label)
            %fillCounts  The table: a row per bar, the group's trials (G.nTrials; 0 for a group G lacks), its epochs.
            label = reshape(string(label), [], 1);
            trials = NaN(numel(label), 1);
            if src.hasTrials && height(G) > 0
                [in, at] = ismember(label, string(G.label));
                trials(:) = 0;   % a group of no trial the selection keeps
                trials(in) = G.nTrials(at(in));
            end
            T = table(label, trials, n(:, 1), 'VariableNames', {'Group', 'Trials', 'Epochs'});
            if size(n, 2) == 3
                T.PairingExcludes = n(:, 2);
                T.ArtifactsExclude = n(:, 3);
            end
            names = shownNames(T);
            obj.Counts = T;
            obj.Ui.Table.Data = T;
            obj.Ui.Table.ColumnName = names;
            low = find(T.Epochs < obj.MinEpochs);
            if ~isempty(low)
                addStyle(obj.Ui.Table, uistyle("BackgroundColor", [1 0.87 0.82]), "row", low);
            end
        end

        function s = noteText(obj)
            %noteText  What the table's columns count, and how a group with few epochs is marked.
            s = "Trials: the trials the selection keeps in the group. Epochs: the epochs they give, " + ...
                "the ones Compute averages.";
            if obj.MinEpochs > 0
                s = s + sprintf(" Red count and shaded row: fewer than %d epochs (a screening aid, not a test).", ...
                    obj.MinEpochs);
            end
        end

        function copyStatus(obj, msg, isError)
            %copyStatus  What Copy table did, beside the button (ISERROR: in red).
            if ~obj.isOpen(); return; end
            obj.Ui.CopyStatus.Text = string(msg);
            obj.Ui.CopyStatus.Tooltip = string(msg);
            obj.Ui.CopyStatus.FontColor = obj.TextColor;
            if isError; obj.Ui.CopyStatus.FontColor = obj.ErrorColor; end
        end

        function say(obj, msg, isError)
            %say  The count line (ISERROR: in red).
            obj.Summary = string(msg);
            obj.Ui.Summary.Text = obj.Summary;
            obj.Ui.Summary.FontColor = obj.TextColor;
            if isError; obj.Ui.Summary.FontColor = obj.ErrorColor; end
        end
    end
end


function names = shownNames(T)
%shownNames  The column headings of the counts table T, as the window shows them and Copy table writes them.
names = {'Group', 'Trials', 'Epochs'};
if width(T) == 5
    names = [names {'Pairing excludes', 'Artifacts exclude'}];
end
end


function G = selectedGroups(src, sel)
%selectedGroups  selectTrials' groups with nTrials (the trials the selection keeps); table() when it fails.
G = table();
try
    [~, G] = selectTrials(src, sel);
    G.nTrials = G.n;
catch
end
end


function resetAxes(ax)
%resetAxes  Empty AX for a redraw: its children, legend, labels, limits and ticks.
legend(ax, 'off');
cla(ax);
hold(ax, 'off');
set(ax, 'XTickMode', 'auto', 'XTickLabelMode', 'auto', 'YTickMode', 'auto', 'YTickLabelMode', 'auto', ...
    'XLimMode', 'auto', 'YLimMode', 'auto', 'XTickLabelRotation', 0);
xlabel(ax, "");
ylabel(ax, "");
title(ax, "");
end
