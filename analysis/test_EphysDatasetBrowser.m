classdef test_EphysDatasetBrowser < matlab.unittest.TestCase
    %test_EphysDatasetBrowser  EphysDatasetBrowser, mostly with its window hidden (Visible=false).
    %   Over the analysis fixture (two synthetic datasets run through the
    %   pipeline, tagged here): a scan loads no source; the filter and the
    %   ticks through the methods and through the controls' callbacks (a
    %   tick on a sorted row goes to its dataset); the settings form (a
    %   round trip, hidden fields kept, the Data boxes' blocks, an
    %   invalid edit undone); a drop-down opening loads one source; compute
    %   equals epochMatrix, a dataset ticked later is the only one computed,
    %   a binSec change computes all; the exported script (exportScript:
    %   the ticked keys, only the settings that differ, no browser) gives
    %   the compute's result; loadSessions gives each ticked dataset whole
    %   (the units Compute uses, every trial with the selection marked, the
    %   events on the spikes' clock as epochTable puts them; a signal's
    %   channels kept) and caches nothing; several kinds of Data (a result
    %   per kind equal to that kind's epochMatrix in B.Results, B.Result the
    %   first; the Cached column and summary per kind; normalized again
    %   together; the result file and the exported script keep every kind;
    %   none ticked refused; one probe pick for units and the signal; Load
    %   whole sessions an entry per dataset and kind, a kind no dataset has
    %   left out, and Compute of it named); a Normalize change normalizes the
    %   result again in place (still current, nothing assembled, the same as
    %   a compute), and its controls are on only where they apply; the
    %   result file restores without a
    %   compute, and Scan=false; Keep single trials (its own cached parts,
    %   R.epochs left out of the result file and assembled again from the
    %   parts on a restore, a warning without them); the trial rasters
    %   (raster: every row's spikes on their epochs, in group or time order,
    %   counts that average to R.data; a signal's epochs that average to
    %   R.data; the window follows the result and closes with the browser;
    %   no result or no epochs raise); forEach's cache and cancel; the progress
    %   strip (bar widths, the "i/Total" prefix, Cancel and checkCancel, a
    %   full bar at the finish, the command window throttled when hidden);
    %   a compute canceled from the strip keeps its finished part, the
    %   controls off while busy; wait and done (a visible window, a timer);
    %   EphysDatasetBrowser.open returns the window open on the root (never a
    %   hidden or closed one; a new browser for another root); closing
    %   keeps the result and saves the preferences. A dataset whose
    %   outputs changed (its manifest's time, restored afterwards) reads
    %   "old" after a scan and is the only one computed again;
    %   forgetTicked with nothing ticked keeps the cache. Caching (the Cache
    %   menu): Compute keeps each dataset's loaded data, so another window
    %   and trial order are computed with the spikes files away; the first
    %   settings' results come back cached (Earlier); Reuse off computes
    %   again, Earlier off keeps one settings' results; a new scan keeps the
    %   loaded data and the sources (held by the new outputs); Spikes off
    %   drops them, Compute off and a 1-byte limit keep nothing, Raw Data
    %   keeps only when asked, SaveResults off writes no part; the menu's
    %   checks and clicks, bad values refused, the preference, and closing
    %   frees the data. checkCancel ends a
    %   script's canceled run; a second Cancel ends a script's run left
    %   open, but not the browser's own compute. Workers: the option, the
    %   field and the preference; on process workers (Slow) compute equals
    %   epochMatrix here and is cached, and forEach runs there too.
    %   Post-processing scripts: every script of analysis\browser_scripts
    %   listed first and not removable, a script added and picked, Compute runs it in the base workspace (B there)
    %   only with the box ticked, Run now, a failing script's name and line,
    %   removing keeps the file, the bundled script runs on a result, the
    %   preferences (only the scripts added). Downsample...: the button
    %   right of the Data boxes opens the dialog (rates on file, the kinds
    %   ticked, a bad rate refused, Cancel, Rates on file); OK's rates
    %   reach Compute and Raw Data, and a new MUA rate keeps the LFP parts.
    %
    %   Usage:  runtests("test_EphysDatasetBrowser")

    properties (SetAccess = private)
        Fixture = []
        Root (1,1) string = ""
        Keys (:,1) string = strings(0, 1)
        Names (:,1) string = strings(0, 1)
        Spike = []       % the spike settings of test_EpochMatrix (Stim, [-0.2 0.5] s, Depth descending)
    end

    methods (TestClassSetup)
        function makeFixture(tc)
            here = fileparts(mfilename('fullpath'));
            repo = fileparts(here);
            addpath(fullfile(repo, 'pipeline'));
            addpath(repo);
            addpath(genpath(fullfile(repo, 'vendor')));
            tc.applyFixture(AppPrefsFixture);
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            F = makeAnalysisFixture(string(tmp.Folder), Scenarios=["clean" "late-start"], NumTrials=12);
            tc.Fixture = F;
            tc.Root = F.proj;
            P = EphysProject(F.proj);
            P.refresh();
            tags = {{'ofc', 'pilot'}, {'ofc'}};
            for k = 1:numel(F.names)
                d = P.dataset(F.names(k));
                d.Tags = tags{min(k, 2)};
                d.writeManifest();
            end
            tc.Keys = reshape(F.keys, [], 1);
            tc.Names = reshape(F.names, [], 1);
            tc.Spike = epochMatrixSettings([], ref=eventRef(line="Stim"), window=epochWindow(pre=-0.2, post=0.5), ...
                selection=trialSelection(groupBy="Depth", groupOrder="descending"));
        end
    end

    methods
        function B = open(tc, varargin)
            %open  A hidden browser on the fixture with its own result file (unless one is given), closed afterwards.
            args = varargin;
            if ~any(cellfun(@(a) (ischar(a) || isstring(a)) && string(a) == "ResultFile", args(1:2:end)))
                tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
                args = [args, {'ResultFile', fullfile(tmp.Folder, "results.mat")}];
            end
            if ~any(cellfun(@(a) (ischar(a) || isstring(a)) && string(a) == "Visible", args(1:2:end)))
                args = [args, {'Visible', false}];
            end
            B = EphysDatasetBrowser(tc.Root, args{:});
            tc.addTeardown(@() delete(B));
        end

        function other = copyOfRoot(tc)
            %copyOfRoot  The fixture's project copied to a folder of its own: another root.
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            other = string(fullfile(tmp.Folder, "other"));
            copyfile(tc.Root, other);
        end
    end

    methods (Test)
        function helpMenuAndAbout(tc)
            B = tc.open(Scan=false);
            help = findobj(B.Fig.Children, "flat", "Type", "uimenu", "Text", "Help");
            tc.verifyNotEmpty(help, 'A Help menu.');
            tc.verifyEqual(flip(string({help.Children.Text})), ...
                ["Help for EphysDatasetBrowser" "Keyboard shortcuts and right-click menus" "Documentation home" ...
                "Lab Database Help" "Help: the lamp" "Help: the Database window" "About EphysDatasetBrowser"]);
            tc.verifyNumElements(findobj(B.Fig, "Tag", "LabClientLamp"), 1, 'The lab database''s lamp in the status row.');
            w = B.showShortcuts();
            tc.addTeardown(@() delete(w));
            tc.verifyEqual(string(w.Name), "Dataset browser: keyboard shortcuts and right-click menus");
            txt = strjoin(string(findall(w, 'Type', 'uitextarea').Value), newline);
            tc.verifyTrue(contains(txt, "RIGHT-CLICK THE TABLE") && contains(txt, "+Shift+D    File > Lab Database...") && contains(txt, "Details of the last run..."), txt);
            tc.verifyEqual(EphysDatasetBrowser.WikiURL, "https://github.com/dstolz/ephys_analysis/wiki");
            L = B.aboutText();
            txt = join(L, newline);
            tc.verifyTrue(contains(txt, "Describe: ") && contains(txt, "Last commit of analysis/EphysDatasetBrowser.m: ") ...
                && contains(txt, "Result file: dataset-browser-results v" + EphysDatasetBrowser.Version) ...
                && contains(txt, "Cache (DatasetRuns): v" + DatasetRuns.Version) && contains(txt, "Root: " + B.Root), txt);
        end

        function buttonIcons(tc)
            % every button shows an icon of analysis/icons/buttons (tools/makeButtonIcons.py), white on the colored ones
            B = tc.open(Scan=false);
            c = B.Ctl;
            A = c.Align;
            btn = [c.Browse c.Scan c.TickShown c.UntickAll c.Downsample c.GroupCounts c.ProbeAll c.DefAdd c.DefRemove ...
                c.Compute c.LoadSessions c.LoadTrials c.Details c.ScriptAdd c.ScriptRemove c.ScriptEdit c.ScriptRun c.Cancel ...
                A.Diagram A.SeqEdit A.FilterHelp];
            inRoot = fullfile("icons", "buttons");
            icons = arrayfun(@(b) string(b.Icon), btn);
            tc.verifyTrue(all(contains(icons, inRoot)) && all(isfile(icons)), ...
                "Every button shows an icon file of analysis/icons/buttons: " + strjoin(icons, ", "));
            colored = arrayfun(@(b) isequal(b.FontColor, [1 1 1]), btn);
            tc.verifyEqual(contains(icons, fullfile(inRoot, "light")), colored, ...
                'A colored button (Scan, Compute, Raw Data, Trials Only, Cancel) shows the white twin of its icon, the others the dark one.');
            tc.verifyTrue(all(arrayfun(@(b) string(b.Text) == "", [c.DefAdd c.DefRemove c.ScriptAdd c.ScriptRemove A.FilterHelp])) ...
                && all(startsWith(string({c.DefAdd.Tooltip c.DefRemove.Tooltip c.ScriptAdd.Tooltip c.ScriptRemove.Tooltip ...
                A.FilterHelp.Tooltip}), ["Add" "Remove" "Add..." "Remove" "Help"])), ...
                'The list buttons and the filter help show their icon alone, named first in their tooltips.');
        end

        function scanLoadsNoSource(tc)
            B = tc.open();
            tc.verifyNotEmpty(B.Runner);
            tc.verifyEqual(B.Runner.Sources.Count, uint64(0), 'A scan loads no source.');
            D = B.Datasets;
            tc.verifyEqual(sort(D.key), sort(tc.Keys));
            tc.verifyTrue(all(D.subject ~= "") && all(~isnat(D.date)));
            tc.verifyTrue(all(D.detected) && all(D.behavior));
            tc.verifyTrue(all(contains(D.signals, "LFP")) && all(contains(D.signals, "AUX")));
            k1 = D.key == tc.Keys(1);
            tc.verifyEqual(D.tags(k1), "ofc;pilot");
            tc.verifyEqual(sort(B.Selected), sort(tc.Keys), 'With no saved state, a scan ticks what shows.');
            T = B.Table;
            tc.verifyEqual(string(T.Properties.VariableNames), ["Use" "Name" "Subject" "Date" "Tags" "Vars" ...
                "Units" "Detected" "Behavior" "Signals" "Cached" "Key" "Idx"]);
            tc.verifyEqual(B.Ctl.Table.Data, T);
            tc.verifyEqual(B.Ctl.Table.ColumnEditable, [true false(1, 12)]);
            tc.verifyTrue(all(T.Cached == ""));
            tc.verifyEmpty(B.Result);
            tc.verifyFalse(B.Busy);
        end

        function filterAndTicks(tc)
            B = tc.open();
            k1 = tc.Keys(1); k2 = tc.Keys(2);
            seen = containers.Map();
            B.OnChange = @(~, what) count(seen, what);
            B.setFilter(Tags="pilot");
            tc.verifyEqual(B.Shown, k1);
            tc.verifyEqual(sort(B.Selected), sort(tc.Keys), 'A filter leaves the ticks.');
            tc.verifyTrue(startsWith(B.Ctl.Count.Text, "showing 1 of 2 (1 ticked hidden)"), B.Ctl.Count.Text);
            tc.verifyTrue(endsWith(B.Ctl.Count.Text, "2 ticked"), B.Ctl.Count.Text);
            B.setFilter(Tags=["ofc" "pilot"], TagMode="all");
            tc.verifyEqual(B.Shown, k1);
            B.setFilter(Tags="", ExcludeTags="pilot");
            tc.verifyEqual(B.Shown, k2);
            B.clearFilter();
            tc.verifyEqual(sort(B.Shown), sort(tc.Keys));
            B.setFilter(Search=tc.Names(2));
            tc.verifyEqual(B.Shown, k2);
            B.setFilter(Search="");
            sub = B.Datasets.subject(B.Datasets.key == k1);
            B.setFilter(Subjects=sub);
            tc.verifyTrue(ismember(k1, B.Shown));
            B.setFilter(Subjects="", ExcludeSubjects=sub);
            tc.verifyFalse(ismember(k1, B.Shown));
            B.clearFilter();
            tc.verifyTrue(seen.isKey('filter'));

            % the filter controls
            c = B.Ctl;
            tc.verifyTrue(all(ismember({'(any)', 'ofc', 'pilot'}, c.Tags.Items)), 'The tag lists offer the tags in use.');
            c.Tags.Value = 'pilot';
            c.Tags.ValueChangedFcn(c.Tags, []);
            tc.verifyEqual(B.Filter.Tags, "pilot");
            tc.verifyEqual(B.Shown, k1);
            c.Tags.Value = 'xyz';   % typed: no such tag
            c.Tags.ValueChangedFcn(c.Tags, []);
            tc.verifyEqual(string(c.Tags.Value), "xyz", 'A typed value stays.');
            tc.verifyEmpty(B.Shown);
            c.Tags.Value = '(any)';
            c.Tags.ValueChangedFcn(c.Tags, []);
            tc.verifyEqual(B.Filter.Tags, "");
            c.NotTags.Value = 'pilot';
            c.NotTags.ValueChangedFcn(c.NotTags, []);
            tc.verifyEqual(B.Shown, k2);
            c.TickShown.ButtonPushedFcn(c.TickShown, []);
            tc.verifyEqual(B.Selected, k2, 'Tick shown only.');
            tc.verifyTrue(seen.isKey('ticks'));
            c.UntickAll.ButtonPushedFcn(c.UntickAll, []);
            tc.verifyEmpty(B.Selected);
            c.NotTags.Value = '(any)';
            c.NotTags.ValueChangedFcn(c.NotTags, []);
            c.Search.Value = char(tc.Names(1));
            c.Search.ValueChangedFcn(c.Search, []);
            tc.verifyEqual(B.Shown, k1);
            c.Search.ValueChangingFcn(c.Search, struct('Value', ''));
            tc.verifyEqual(sort(B.Shown), sort(tc.Keys));

            % the methods
            B.tick(k2);
            tc.verifyEqual(B.Selected, k2);
            B.tick(tc.Names(1), true);   % a name works too
            tc.verifyEqual(sort(B.Selected), sort(tc.Keys));
            B.tick(k2, false);
            tc.verifyEqual(B.Selected, k1);
            tc.verifyError(@() B.tick("nope"), 'EphysDatasetBrowser:UnknownDataset');
            B.Selected = tc.Keys;
            B.untickAll();

            % a tick on a sorted row goes to that row's dataset
            B.sortBy("Name", "descend");
            T = B.Ctl.Table.Data;
            tc.verifyEqual(T.Name, sort(B.Datasets.name, 'descend'));
            c.Table.CellEditCallback(c.Table, struct('Indices', [1 1], 'NewData', true));
            tc.verifyEqual(B.Selected, B.Datasets.key(B.Datasets.name == T.Name(1)));
            tc.verifyTrue(B.Ctl.Table.Data.Use(1));
            B.clearSort();
            tc.verifyEqual(B.Ctl.Table.Data.Idx, (1:height(B.Datasets)).');
            % a header click is kept as the sort
            c.Table.DisplayDataChangedFcn(c.Table, struct('Interaction', 'sort', 'InteractionColumn', 3, ...
                'InteractionVariable', 'Subject'));
            tc.verifyEqual(B.Sort.column, "Subject");
            tc.verifyEqual(B.Filter, struct('Subjects', "", 'ExcludeSubjects', "", 'Tags', "", 'TagMode', "any", ...
                'ExcludeTags', "", 'Search', ""));
            tc.verifyError(@() B.setFilter(TagMode="some"), 'EphysDatasetBrowser:BadFilter');
        end

        function formRoundTrip(tc)
            B = tc.open();
            ref = eventRef(line="Stim", scope="trial", sequence=[struct('line', "Platform", 'edge', "offset"), ...
                struct('line', "Trough", 'edge', "onset")]);
            S = epochMatrixSettings([], ref=ref, window=epochWindow(pre=-1, post=1), ...
                selection=trialSelection(response="Hit", groupBy="Depth", groupOrder="descending", filter="Depth > 0"), ...
                data="detected", units=struct('classes', "su", 'shanks', 1:4, 'merge', struct('enabled', true)), ...
                measure="rate", binSec=0.01, baseline=[-1 -0.5], signal=struct('detrend', true), ...
                normalize=struct('method', "zscore", 'baseline', [-0.4 0], 'scope', "group"), keepEpochs=true);
            B.Settings = S;
            c = B.Ctl;
            A = c.Align;
            tc.verifyEqual([c.Data.Value], [false true false false false false false], 'The detected box alone.');
            tc.verifyEqual(string(A.Line.Value), "Stim");
            tc.verifyEqual(string(A.Scope.Value), "trial");
            tc.verifyEqual(A.SeqText.UserData.sequence, S.ref.sequence, 'The sequence is kept in its summary label.');
            tc.verifyEqual(string(A.SeqText.Text), "then Platform offset then Trough onset");
            tc.verifyEqual(A.Pre.Value, -1);
            tc.verifyEqual(string(A.Mode.ItemsData), "fixed", 'epochMatrix takes a fixed window only.');
            tc.verifyEqual(A.Mode.Visible, matlab.lang.OnOffSwitchState(false));
            tc.verifyEqual(A.StopOn.Visible, matlab.lang.OnOffSwitchState(false));
            tc.verifyEqual(string(A.Filter.Value), "Depth > 0");
            tc.verifyEqual(string(A.Response.Value), "Hit");
            tc.verifyEqual(string(A.Flags.Value), "ok");
            tc.verifyEqual(string(A.Group1.Value), "Depth");
            tc.verifyEqual(string(A.Group2.Value), "(none)");
            tc.verifyEqual(string(A.Order.Value), "descending");
            tc.verifyTrue(c.Merge.Value);
            tc.verifyEqual(string(c.Shanks.Value), "1:4", 'The Channels tab shows the units'' shanks for detected.');
            tc.verifyEqual(string(c.Baseline.Value), "-1 -0.5");
            tc.verifyTrue(c.Detrend.Value);
            tc.verifyEqual(string({c.Normalize.Value c.NormBaseline.Value c.NormScope.Value}), ["zscore" "-0.4 0" "group"]);
            tc.verifyTrue(c.KeepEpochs.Value);
            % every control applied as it shows gives the settings back
            for name = ["Data" "Line" "Edge" "Which" "N" "Scope" "Offset" "MinDur" "MaxDur" "TimeFrom" "TimeTo" ...
                    "ShiftParam" "ShiftUnit" "Pre" "Post" "Filter" "Response" "Flags" "Group1" "Group2" "Order" "MaxGroups" ...
                    "ExcludeArtifacts" "MinArtifact" "Normalize" "NormBaseline" "NormScope" "Merge" "Classes" "Shanks" "Measure" "Bin" "Baseline" "Channels" "SigBaseline" "Statistic" ...
                    "Detrend" "Rectify" "Magnitude" "KeepEpochs"]
                B.formEdit(name);
                tc.verifyEqual(B.Settings, S, name + " applied as shown changes nothing");
            end
            % an edit keeps the fields the form does not show
            B.formEdit("Pre", -0.5);
            S2 = B.Settings;
            tc.verifyEqual(S2.window.pre, -0.5);
            tc.verifyEqual(S2.ref.scope, "trial");
            tc.verifyEqual(numel(S2.ref.sequence), 2);
            tc.verifyEqual(S2.selection.filter, "Depth > 0");
            tc.verifyEqual(S2.units.classes, "su");
            tc.verifyTrue(S2.signal.detrend);
            B.formEdit("Shanks", "1 3");
            tc.verifyEqual(B.Settings.units.shanks, [1 3]);
            B.formEdit("Shanks", "");
            tc.verifyEmpty(B.Settings.units.shanks);
            B.formEdit("Response", ["Hit" "Miss"]);
            tc.verifyEqual(B.Settings.selection.response, ["Hit" "Miss"]);
            % the trial selection: every field of trialSelection
            B.formEdit("Filter", "Depth > 0.5 & ~FA");
            B.formEdit("Flags", ["ok" "partial"]);
            B.formEdit("Group2", "Level");
            B.formEdit("MaxGroups", 20);
            B.formEdit("ExcludeArtifacts", false);
            sel = B.Settings.selection;
            tc.verifyEqual({sel.filter, sel.pairingFlags, sel.groupBy, sel.maxGroups, sel.excludeArtifacts}, ...
                {"Depth > 0.5 & ~FA", ["ok" "partial"], ["Depth" "Level"], 20, false});
            tc.verifyEqual(A.MinArtifact.Enable, matlab.lang.OnOffSwitchState(false));
            B.formEdit("Filter", "Depth >");   % does not parse: undone
            tc.verifyEqual(B.Settings.selection.filter, "Depth > 0.5 & ~FA");
            tc.verifyEqual(string(A.Filter.Value), "Depth > 0.5 & ~FA");
            tc.verifyTrue(startsWith(string(c.Status.Text), "Not applied"), c.Status.Text);
            B.formEdit("Which", "nth");
            tc.verifyEqual(A.N.Enable, matlab.lang.OnOffSwitchState(true));
            B.formEdit("N", 2);
            tc.verifyEqual([B.Settings.ref.which B.Settings.ref.n], ["nth" "2"]);
            B.formEdit("Which", "first");
            % the sequence: the analysis app's Event sequence window
            A.SeqEdit.ButtonPushedFcn(A.SeqEdit, []);
            tc.addTeardown(@() delete(B.SequenceDialog));
            D = B.SequenceDialog.UserData;
            tc.verifyEqual(height(D.Table.Data), 2);
            tc.verifyEqual(string(D.Line.Value), "Stim");
            D.Table.CellSelectionCallback(D.Table, struct('Indices', [1 1]));
            D.RemoveStep.ButtonPushedFcn(D.RemoveStep, []);
            D.AddStep.ButtonPushedFcn(D.AddStep, []);   % a Trough onset after the Trough onset
            T = D.Table.Data;
            T.Then(2) = "not followed by";
            T.Within(2) = 0.5;
            D.Table.Data = T;
            D.Align.Value = 1;   % align to step 1; step 2 is a condition
            D.Apply.ButtonPushedFcn(D.Apply, []);
            tc.verifyFalse(isvalid(D.Apply), 'Apply closes the window.');
            seq = B.Settings.ref.sequence;
            tc.verifyEqual({seq.line}, {"Trough", "Trough"});
            tc.verifyEqual({seq.relation}, {"followedBy", "notFollowedBy"});
            tc.verifyEqual(seq(2).maxGapSec, 0.5);
            tc.verifyEqual(B.Settings.ref.alignStep, 1);
            kept = B.Settings;
            A.SeqEdit.ButtonPushedFcn(A.SeqEdit, []);
            B.Settings = kept;   % settings from elsewhere close the window
            tc.verifyTrue(isempty(B.SequenceDialog));
            % the Data boxes: only the blocks of the kinds ticked are on
            set(c.Data, "Value", false);
            c.Data(3).Value = true;   % LFP
            c.Data(3).ValueChangedFcn(c.Data(3), []);
            tc.verifyEqual(B.Settings.data, "LFP");
            tc.verifyEqual([c.Channels.Enable c.Shanks.Enable c.Detrend.Enable c.Measure.Enable c.Merge.Enable c.Magnitude.Enable], ...
                matlab.lang.OnOffSwitchState([1 1 1 0 0 0]));
            B.formEdit("Data", "AUX");
            tc.verifyEqual([c.Magnitude.Enable c.Shanks.Enable c.Channels.Enable], matlab.lang.OnOffSwitchState([1 0 1]));
            B.formEdit("Data", "units");
            tc.verifyEqual([c.Measure.Enable c.Merge.Enable c.Detrend.Enable c.Baseline.Enable c.Shanks.Enable], ...
                matlab.lang.OnOffSwitchState([1 0 0 0 1]));
            B.formEdit("Measure", "auroc");
            tc.verifyEqual([c.Baseline.Enable c.Normalize.Enable c.NormBaseline.Enable c.NormScope.Enable], ...
                matlab.lang.OnOffSwitchState([1 0 0 0]), 'auROC is not normalized.');
            B.formEdit("Measure", "rate");
            B.formEdit("Normalize", "minmax");
            tc.verifyEqual([c.Normalize.Enable c.NormBaseline.Enable c.NormScope.Enable], matlab.lang.OnOffSwitchState([1 0 1]));
            B.formEdit("Normalize", "none");
            tc.verifyEqual([c.NormBaseline.Enable c.NormScope.Enable], matlab.lang.OnOffSwitchState([0 0]));
            B.formEdit("Normalize", "zscore");
            B.formEdit("Measure", "auroc");
            B.formEdit("Data", "detected");
            tc.verifyEqual(c.Merge.Enable, matlab.lang.OnOffSwitchState(true));
            % an invalid edit is undone and said
            before = B.Settings;
            B.formEdit("Shanks", "1:x");
            tc.verifyEqual(B.Settings, before);
            tc.verifyEqual(string(c.Shanks.Value), "");
            tc.verifyTrue(startsWith(string(c.Status.Text), "Not applied"), c.Status.Text);
            B.formEdit("Bin", 5000);   % 5 s: no whole bin fits [-1 1] s
            tc.verifyEqual(B.Settings, before);
            tc.verifyEqual(c.Bin.Value, 10, 'The Bin box is in ms.');
            tc.verifyTrue(contains(string(c.Status.Text), "bin"), c.Status.Text);
            tc.verifyError(@() setSettings(B, struct('nope', 1)), 'epochMatrixSettings:UnknownField');
            tc.verifyEqual(B.Settings, before);
            % settings files
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f = fullfile(tmp.Folder, "s.json");
            B.saveSettings(f);
            B.Settings = [];
            tc.verifyEqual(B.Settings.data, "units");
            B.loadSettings(f);
            tc.verifyEqual(B.Settings, before);
            tc.verifyError(@() B.loadSettings(), 'EphysDatasetBrowser:NoFile', 'Hidden: no file dialog.');
        end

        function unitClassesControl(tc)
            % the Spikes block's Unit classes: a box per class, writing units.classes
            B = tc.open();
            c = B.Ctl;
            offered = EphysAnalysisConfig.UnitClasses;
            on = @(tf) repmat(matlab.lang.OnOffSwitchState(tf), 1, numel(offered));
            tc.verifyEqual(string({c.Classes.Text}), offered, 'A box per class offered.');
            tc.verifyEmpty(B.Settings.units.classes, 'Every class by default.');
            tc.verifyFalse(any([c.Classes.Value]), 'Every class: no box ticked.');
            % a click writes the classes ticked
            k = find(offered == "su");
            c.Classes(k).Value = true;
            c.Classes(k).ValueChangedFcn(c.Classes(k), []);
            tc.verifyEqual(B.Settings.units.classes, "su", 'su alone: single units only.');
            B.formEdit("Classes", ["mua" "su"]);
            tc.verifyEqual(B.Settings.units.classes, ["su" "mua"], 'In the boxes'' order.');
            B.formEdit("Classes", string.empty(1, 0));
            tc.verifyEmpty(B.Settings.units.classes, 'None ticked: every class.');
            B.formEdit("Classes", offered);
            tc.verifyEmpty(B.Settings.units.classes, 'All ticked: every class.');
            tc.verifyEqual([c.Classes.Value], true(1, numel(offered)), 'All ticked stay ticked.');
            % settings fill the boxes
            S = B.Settings;
            S.units.classes = "mua";
            B.Settings = S;
            tc.verifyEqual([c.Classes.Value], offered == "mua");
            tc.verifyEqual(string(c.ClassNote.Text), "");
            % a class without a box is named and survives edits
            S.units.classes = ["su" "other"];
            B.Settings = S;
            tc.verifyEqual([c.Classes.Value], offered == "su");
            tc.verifyEqual(string(c.ClassNote.Text), "also other");
            B.formEdit("Classes");   % applied as shown changes nothing
            tc.verifyEqual(B.Settings.units.classes, ["su" "other"]);
            B.formEdit("Classes", ["su" "mua"]);
            tc.verifyEqual(B.Settings.units.classes, ["su" "mua" "other"]);
            B.formEdit("Pre", -0.5);
            tc.verifyEqual(B.Settings.units.classes, ["su" "mua" "other"], 'Another control''s edit keeps them.');
            % a settings file fills the boxes
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f = fullfile(tmp.Folder, "classes.json");
            B.saveSettings(f);
            B.Settings = [];
            tc.verifyFalse(any([c.Classes.Value]));
            B.loadSettings(f);
            tc.verifyEqual(B.Settings.units.classes, ["su" "mua" "other"]);
            tc.verifyEqual([c.Classes.Value], ismember(offered, ["su" "mua"]));
            tc.verifyEqual(string(c.ClassNote.Text), "also other");
            % Enable follows Data: sorted units only (detections have no classes)
            tc.verifyEqual([c.Classes.Enable], on(true));
            B.formEdit("Data", "detected");
            tc.verifyEqual([c.Classes.Enable], on(false));
            B.formEdit("Data", "LFP");
            tc.verifyEqual([c.Classes.Enable], on(false));
            B.formEdit("Data", ["units" "LFP"]);
            tc.verifyEqual([c.Classes.Enable], on(true));
            tc.verifyEqual(B.Settings.units.classes, ["su" "mua" "other"], 'Data edits keep the classes.');
        end

        function fileMenuAndRecent(tc)
            B = tc.open(Scan=false);
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f1 = string(fullfile(tmp.Folder, "a.json"));
            f2 = string(fullfile(tmp.Folder, "b.json"));
            tc.verifyEqual(B.SettingsFile, "");
            tc.verifyError(@() B.saveSettings(), 'EphysDatasetBrowser:NoFile', 'No settings file and hidden: no Save as dialog.');
            B.saveSettings(f1);
            tc.verifyEqual(B.SettingsFile, f1);
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.02);
            B.saveSettings();   % to SettingsFile
            tc.verifyEqual(epochMatrixSettings(f1).binSec, 0.02, 'Save writes the settings file.');
            B.saveSettings(f2);
            B.loadSettings(f1);
            tc.verifyEqual(B.RecentSettings, [f1; f2], 'Newest first, no duplicates.');
            tc.verifyTrue(contains(string(B.Ctl.SettingsFile.Text), "a.json"), B.Ctl.SettingsFile.Text);
            items = string({B.Ctl.RecentMenu.Children.Text});   % Children are newest-created first
            tc.verifyTrue(all(ismember([f1 f2 "Remove from list" "Clear list"], items)), strjoin(items, ", "));
            % a recent item loads its file; Remove from list drops it
            B.Settings = [];
            item = findobj(B.Ctl.RecentMenu.Children, "flat", "Text", char(f2));
            item.MenuSelectedFcn(item, []);
            tc.verifyEqual(B.Settings.binSec, 0.02);
            tc.verifyEqual(B.RecentSettings(1), f2);
            rm = findobj(B.Ctl.RecentMenu.Children, "flat", "Text", "Remove from list");
            item = findobj(rm.Children, "flat", "Text", char(f1));
            item.MenuSelectedFcn(item, []);
            tc.verifyEqual(B.RecentSettings, f2);
            tc.verifyTrue(isfile(f1), 'Removing keeps the file.');
            % a missing file stays listed, grayed, until removed
            delete(f2);
            B.removeRecent("nothing.json");
            item = findobj(B.Ctl.RecentMenu.Children, "flat", "-regexp", "Text", "not found");
            tc.verifyEqual(string(item.Enable), "off");
            B.close();
            tc.verifyEqual(string(AppPrefs.getpref("EphysDatasetBrowser", "RecentSettings")), f2, 'The list is a preference.');
            B2 = tc.open(Scan=false);
            tc.verifyEqual(B2.RecentSettings, f2);
            B2.clearRecent();
            tc.verifyEmpty(B2.RecentSettings);
            tc.verifyEqual(string(B2.Ctl.RecentMenu.Children.Text), "(none)");
            B2.close();
        end

        function eventTrialDefinitions(tc)
            B = tc.open(Settings=tc.Spike, Scan=false);
            c = B.Ctl;
            on = @(tf) matlab.lang.OnOffSwitchState(tf);
            pick = @(name, edited) c.DefList.ValueChangedFcn(c.DefList, struct('Value', char(name), 'Edited', edited));
            tc.verifyEmpty(B.Definitions);
            tc.verifyEqual(c.DefRemove.Enable, on(false));
            % + with the box blank: the event and trials part of ResultName, numbered when taken
            B.addDefinition();
            tc.verifyEqual([B.Definitions.name], "StimOnset_AllTrials");
            tc.verifyEqual(string(c.DefList.Value), "StimOnset_AllTrials");
            tc.verifyEqual(c.DefRemove.Enable, on(true));
            hit = epochMatrixSettings(tc.Spike, ref=eventRef(line="Stim", edge="offset"), window=epochWindow(pre=-0.5, post=1), ...
                selection=trialSelection(response="Hit"));
            B.Settings = hit;
            tc.verifyEqual(string(c.DefNote.Text), "changed", 'The settings differ from the definition shown.');
            % + after a change adds beside the one shown, not over it; every + adds one, numbered when taken
            c.DefAdd.ButtonPushedFcn(c.DefAdd, []);
            tc.verifyEqual([B.Definitions.name], ["StimOnset_AllTrials" "StimOffset_Hit"]);
            tc.verifyEqual(B.Definitions(1).ref, tc.Spike.ref, 'The first definition is not overwritten.');
            c.DefAdd.ButtonPushedFcn(c.DefAdd, []);
            tc.verifyEqual([B.Definitions.name], ["StimOnset_AllTrials" "StimOffset_Hit" "StimOffset_Hit_1"], 'Numbered when taken.');
            tc.verifyEqual(string(c.DefList.Value), "StimOffset_Hit_1", 'The new one is shown.');
            B.removeDefinition("StimOffset_Hit_1");
            tc.verifyEqual([B.Definitions.name], ["StimOnset_AllTrials" "StimOffset_Hit"]);
            B.Settings = hit;
            % a pick puts its event, window and trials in the settings; the rest stays
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.02);
            pick("StimOnset_AllTrials", false);
            tc.verifyEqual(B.Settings.ref, tc.Spike.ref);
            tc.verifyEqual(B.Settings.window, tc.Spike.window);
            tc.verifyEqual(B.Settings.selection, tc.Spike.selection);
            tc.verifyEqual(B.Settings.binSec, 0.02);
            tc.verifyEqual(string(c.DefNote.Text), "");
            % a typed name applies nothing and names the next +; + replaces a definition of that name
            pick("mine", true);
            tc.verifyEqual(B.Settings.ref, tc.Spike.ref, 'Typing applies nothing.');
            c.DefAdd.ButtonPushedFcn(c.DefAdd, []);
            tc.verifyEqual([B.Definitions.name], ["StimOnset_AllTrials" "StimOffset_Hit" "mine"]);
            B.Settings = epochMatrixSettings(B.Settings, window=epochWindow(pre=-0.3, post=0.3));
            tc.verifyEqual([string(c.DefList.Value) string(c.DefNote.Text)], ["mine" "changed"]);
            pick("mine", true);   % the shown name typed: + replaces it
            c.DefAdd.ButtonPushedFcn(c.DefAdd, []);
            tc.verifyEqual(numel(B.Definitions), 3, 'Replaced, not added.');
            tc.verifyEqual(B.Definitions(3).window.pre, -0.3);
            tc.verifyEqual(string(c.DefNote.Text), "");
            % the drop-down follows the settings to the definition they match
            B.Settings = epochMatrixSettings(hit, binSec=0.02);
            tc.verifyEqual(string(c.DefList.Value), "StimOffset_Hit");
            % a definition the other settings reject is not applied
            B.Settings = epochMatrixSettings(B.Settings, window=epochWindow(pre=0.1, post=0.5));
            B.addDefinition("late");
            B.Settings = epochMatrixSettings(hit, normalize=struct('method', "zscore", 'baseline', [-0.5 0]));
            before = B.Settings;
            pick("late", false);
            tc.verifyEqual(B.Settings, before);
            tc.verifyTrue(startsWith(string(c.Status.Text), "Not applied"), c.Status.Text);
            tc.verifyError(@() B.useDefinition("nope"), 'EphysDatasetBrowser:NoDefinition');
            tc.verifyError(@() B.removeDefinition("nope"), 'EphysDatasetBrowser:NoDefinition');
            % saved in the settings file beside the settings; Load settings brings them back
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f = string(fullfile(tmp.Folder, "defs.json"));
            defs = B.Definitions;
            B.saveSettings(f);
            tc.verifyTrue(isfield(readJsonFile(f), 'definitions'));
            tc.verifyEqual(epochMatrixSettings(f), B.Settings, 'epochMatrixSettings reads the settings, the definitions left alone.');
            B.removeDefinition("mine");
            B.loadSettings(f);
            tc.verifyEqual(B.Definitions, defs);
            tc.verifyEqual(string(c.DefList.Items), [defs.name]);
            B3 = tc.open(Settings=f, Scan=false);
            tc.verifyEqual(B3.Definitions, defs, 'The Settings= file''s definitions.');
            % a file without definitions: none
            f2 = string(fullfile(tmp.Folder, "plain.json"));
            epochMatrixSettings(B.Settings, SaveAs=f2);
            B.loadSettings(f2);
            tc.verifyEmpty(B.Definitions);
            tc.verifyEmpty(c.DefList.Items);
            % one that does not check is left out with a warning
            f3 = string(fullfile(tmp.Folder, "bad.json"));
            good = struct('name', "ok", 'ref', tc.Spike.ref, 'window', tc.Spike.window, 'selection', tc.Spike.selection);
            bad = struct('name', "bad", 'ref', tc.Spike.ref, 'window', setfield(tc.Spike.window, 'mode', "between"),'selection', tc.Spike.selection);
            writeJsonFile(f3, struct('schema', "epoch-matrix-settings", 'version', 1, 'settings', tc.Spike, ...
                'definitions', {{good, bad, good}}), NonFinite="string");
            tc.verifyWarning(@() B.loadSettings(f3), 'EphysDatasetBrowser:BadDefinition');
            tc.verifyEqual([B.Definitions.name], "ok", 'A window that is not fixed, and a name taken, are left out.');
            % the result file keeps them
            B.loadSettings(f);
            B.save();
            B2 = tc.open(ResultFile=B.ResultFile, Scan=false);
            tc.verifyEqual(B2.Definitions, defs);
        end

        function dropDownLoadsOneSource(tc)
            B = tc.open();
            c = B.Ctl;
            tc.verifyEqual(B.Runner.Sources.Count, uint64(0));
            c.Align.Line.DropDownOpeningFcn(c.Align.Line, []);
            tc.verifyEqual(B.Runner.Sources.Count, uint64(1), 'Opening a list loads one source.');
            tc.verifyTrue(isKey(B.Runner.Sources, char(B.Selected(1))), 'The first ticked dataset''s.');
            A = c.Align;
            tc.verifyTrue(all(ismember({'Trial', 'Stim'}, cellstr(A.Line.Items))));
            tc.verifyTrue(all(ismember({'(none)', 'Depth'}, cellstr(A.Group1.Items))));
            tc.verifyTrue(ismember('Depth', cellstr(A.ShiftParam.Items)));
            % a clicked row's dataset is the one listed
            T = c.Table.Data;
            r = find(T.Key == tc.Keys(2));
            c.Table.CellSelectionCallback(c.Table, struct('Indices', [r 2]));
            A.Group1.DropDownOpeningFcn(A.Group1, []);
            tc.verifyTrue(isKey(B.Runner.Sources, char(tc.Keys(2))));
            tc.verifyEqual(B.Runner.Sources.Count, uint64(2));
            % the Epoch Diagram shows that dataset, follows the settings and closes with the browser
            A.Diagram.ButtonPushedFcn(A.Diagram, []);
            d = B.EpochWindow;
            tc.verifyTrue(~isempty(d) && d.isOpen(), 'Epoch Diagram opens the window.');
            tc.verifyEqual(string(d.Fig.Name), "How the epochs are cut");
            B.formEdit("Pre", -0.5);
            tc.verifyTrue(d.isOpen());
            delete(B);
            tc.verifyFalse(isvalid(d) && d.isOpen(), 'It closes with the browser.');
        end

        function groupCountsWindow(tc)
            B = tc.open();
            c = B.Ctl;
            B.Settings = tc.Spike;   % Stim, [-0.2 0.5] s, grouped by Depth
            tc.verifyEmpty(B.CountsWindow);
            c.GroupCounts.ButtonPushedFcn(c.GroupCounts, []);
            w = B.CountsWindow;
            tc.verifyTrue(~isempty(w) && w.isOpen(), 'Epochs per group opens the window.');
            tc.verifyEqual(string(w.Fig.Name), "Epochs per group");
            % the first ticked dataset's epochs per depth, as epochTable (and so Compute) cuts them
            src = B.source(B.Selected(1));
            G = verifyGroupCounts(tc, w, src, B.Settings);
            tc.verifyGreaterThan(height(G), 1, 'The fixture has several depths.');
            % a settings edit redraws it: without Group by, one group
            B.formEdit("Group1", "(none)");
            tc.verifyEqual(height(w.Counts), 1);
            verifyGroupCounts(tc, w, src, B.Settings);
            B.formEdit("Group1", "Depth");
            % few epochs: a minimum above every count marks every group and changes no count
            counted = w.Counts;
            G = verifyGroupCounts(tc, w, src, B.Settings);
            nG = height(G);
            m = max(G.n) + 1;
            w.setMinEpochs(m);
            tc.verifyEqual(w.Counts, counted);
            tc.verifySubstring(w.Summary, sprintf("%d of %d groups are below the minimum of %d epochs", nG, nG, m));
            tc.verifyNumElements(findall(w.Fig, 'Tag', 'minEpochs'), 1);
            % Copy table: the rows shown, tab-separated under a header, here to a stand-in for the clipboard
            txt = w.copyTable(Clipboard=@(s) setappdata(w.Fig, 'copied', string(s)));
            tab = char(9);
            want = ["Group" + tab + "Trials" + tab + "Epochs"; G.label + tab + G.nTrials + tab + G.n];
            tc.verifyEqual(txt, strjoin(want, newline) + newline);
            tc.verifyEqual(getappdata(w.Fig, 'copied'), txt);
            w.setMinEpochs(0);
            tc.verifyEmpty(findall(w.Fig, 'Tag', 'minEpochs'));
            tc.verifyFalse(contains(w.Summary, "below the minimum"), w.Summary);
            w.setMinEpochs(EpochGroupCounts.DefaultMinEpochs);
            % no epoch: said in red, nothing counted
            B.formEdit("Filter", "Depth > 1000");
            tc.verifyTrue(startsWith(w.Summary, "No epochs: ") && w.Message ~= "", w.Summary);
            tc.verifyEqual(height(w.Counts), 0);
            B.formEdit("Filter", "");
            % the excluded epochs stacked on the kept: the kept are the selection's
            w.setExcluded(true);
            [E, G] = epochTable(src, B.Settings.ref, Window=B.Settings.window, Selection=B.Settings.selection);
            K = w.Counts;
            tc.verifyEqual(K.Properties.VariableNames, {'Group', 'Trials', 'Epochs', 'PairingExcludes', 'ArtifactsExclude'});
            [in, at] = ismember(G.label, K.Group);
            tc.verifyTrue(all(in), 'Every group of the selection has its bar.');
            tc.verifyEqual(K.Epochs(at), G.n);
            tc.verifyEqual(K.Trials(at), G.nTrials);
            tc.verifyEqual(sum(K.Epochs), height(E));
            tc.verifyEqual(numel(findall(w.Fig, 'Type', 'bar')), 3, 'Kept, Pairing and artifacts stacked.');
            txt = w.copyTable(Clipboard=@(s) []);
            tc.verifyTrue(startsWith(txt, strjoin(["Group" "Trials" "Epochs" "Pairing excludes" "Artifacts exclude"], ...
                char(9)) + newline), txt);
            w.setExcluded(false);
            % a row click: that dataset
            other = B.Datasets.key(B.Datasets.key ~= B.Selected(1));
            T = c.Table.Data;
            c.Table.CellSelectionCallback(c.Table, struct('Indices', [find(T.Key == other(1)) 2]));
            verifyGroupCounts(tc, w, B.source(other(1)), B.Settings);
            delete(B);
            tc.verifyFalse(isvalid(w) && w.isOpen(), 'It closes with the browser.');
        end

        function channelsTabYoked(tc)
            B = tc.open();
            c = B.Ctl;
            B.Settings = tc.Spike;
            tc.verifyEqual(B.Runner.Sources.Count, uint64(0));
            B.showProbe();
            tc.verifyEqual(c.SettingsTabs.SelectedTab, c.ProbeTab);
            tc.verifyEqual(B.Runner.Sources.Count, uint64(1), 'Showing the tab reads one source, for its probe.');
            tc.verifyNotEmpty(c.ProbeNote.Text);
            % two shanks of 4 sites (recording channels 1-8, chanMap 0-based), drawn in the picker
            probe = struct('chanMap', 0:7, 'xc', [0 0 20 20 200 200 220 220], 'yc', [0 40 20 60 0 40 20 60], ...
                'kcoords', [1 1 1 1 2 2 2 2]);
            c.Probe.setProbe(probe);
            P = c.Probe;
            keptCh = @() reshape(P.Sites.channel(P.kept()), 1, []);
            tc.verifyEqual(height(P.Sites), 8);
            tc.verifyEqual(keptCh(), 1:8, 'Both fields blank: every site.');
            % a site click starts the channel list, a second adds to it; the field and the settings follow
            B.pickProbe("site", 3);
            tc.verifyEqual(B.Settings.units.channels, 3);
            tc.verifyEqual(string(c.Channels.Value), "3");
            B.pickProbe("site", 6);
            tc.verifyEqual(B.Settings.units.channels, [3 6]);
            tc.verifyEqual(keptCh(), [3 6]);
            % a shank click: only the sites on both lists are kept
            B.pickProbe("shank", 2);
            tc.verifyEqual(B.Settings.units.shanks, 2);
            tc.verifyEqual(string(c.Shanks.Value), "2");
            tc.verifyEqual(keptCh(), 6);
            % a field typed: the probe follows
            B.formEdit("Channels", "1:4 7");
            tc.verifyEqual(P.Channels, [1 2 3 4 7]);
            tc.verifyEqual(keptCh(), 7);
            B.formEdit("Shanks", "");
            tc.verifyEmpty(P.Shanks);
            tc.verifyEqual(keptCh(), [1 2 3 4 7]);
            % dropping the last channel leaves the field blank: all again
            B.formEdit("Channels", "5");
            B.pickProbe("site", 5);
            tc.verifyEmpty(B.Settings.units.channels);
            tc.verifyEqual(string(c.Channels.Value), "");
            tc.verifyEqual(keptCh(), 1:8);
            % each kind of data keeps its own picks: a signal's go into signal
            B.pickProbe("site", 2);
            B.formEdit("Data", "LFP");
            tc.verifyEqual(string(c.Channels.Value), "", 'LFP shows its own channels (none picked).');
            tc.verifyEqual(keptCh(), 1:8);
            B.pickProbe("site", 8);
            tc.verifyEqual(B.Settings.signal.channels, 8);
            tc.verifyEqual(B.Settings.units.channels, 2, 'The units'' pick stays.');
            % both ticked, each with a pick of its own: the note beside the fields says so, until an edit makes it one
            B.formEdit("Data", ["units" "LFP"]);
            tc.verifyEqual(string(c.Channels.Value), "2", 'The fields show the units''.');
            note = string(c.ProbeNote.Text);
            tc.verifySubstring(note, "The picks differ. units: shanks all, channels 2. LFP: shanks all, channels 8.");
            B.formEdit("Channels", "2 3");
            tc.verifyEqual([B.Settings.units.channels; B.Settings.signal.channels], [2 3; 2 3]);
            tc.verifyFalse(contains(string(c.ProbeNote.Text), "picks differ"), 'One pick: nothing to say.');
            tc.verifyNotEmpty(char(c.ProbeNote.Text), 'The note about the probe is still there.');
            B.formEdit("Data", "LFP");
            % All: both fields blank
            B.formEdit("Shanks", "1");
            c.ProbeAll.ButtonPushedFcn(c.ProbeAll, []);
            tc.verifyEmpty(B.Settings.signal.channels);
            tc.verifyEmpty(B.Settings.signal.shanks);
            tc.verifyEqual([string(c.Channels.Value) string(c.Shanks.Value)], ["" ""]);
            % AUX has no probe: the picker is off and cleared, Channels are its columns
            B.formEdit("Data", "AUX");
            tc.verifyEqual([c.Shanks.Enable P.Enable c.Channels.Enable], matlab.lang.OnOffSwitchState([0 0 1]));
            tc.verifyEqual(height(P.Sites), 0);
            tc.verifyTrue(startsWith(string(c.ProbeNote.Text), "AUX"));
            B.pickProbe("site", 1);
            tc.verifyEmpty(B.Settings.signal.channels, 'A click does nothing with the probe off.');
            % the picker on its own: the toggle rule
            tc.verifyEqual(ProbePicker.toggle([], 4), 4);
            tc.verifyEqual(ProbePicker.toggle([2 4], 3), [2 3 4]);
            tc.verifyEmpty(ProbePicker.toggle(4, 4));
        end

        function computeEqualsEpochMatrix(tc)
            B = tc.open(Settings=tc.Spike);
            tc.verifyTrue(isnat(B.Computed), 'No compute yet.');
            before = datetime('now');
            R = B.compute();
            tc.verifyClass(B.Computed, 'datetime');
            tc.verifyEqual(B.Computed, R.created);
            tc.verifyTrue(B.Computed >= before && B.Computed <= datetime('now'), 'Stamped by the compute.');
            R0 = epochMatrix(B.Runner, tc.Spike, Datasets=B.Selected, LogFcn=[]);
            tc.verifyEqual(R.data, R0.data);
            tc.verifyEqual(R.rows, R0.rows);
            tc.verifyEqual(R.t, R0.t);
            tc.verifyEqual(R.groupLabels, R0.groupLabels);
            tc.verifyEqual(R.keys, R0.keys);
            tc.verifyEqual(B.Result, R);
            tc.verifyTrue(B.ResultCurrent);
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")), 'The Cached column.');
            tc.verifyTrue(contains(B.Ctl.Summary.Text, sprintf("%d units × %d bins × %d groups from 2 of 2 datasets; 2 computed, 0 reused", ...
                height(R.rows), numel(R.t), numel(R.groupLabels))), B.Ctl.Summary.Text);
            % a dataset ticked later is the only one computed
            D = B.Datasets.key;   % the order the datasets are computed in
            B.Selected = D(1);
            tc.verifyFalse(B.ResultCurrent);
            tc.verifyTrue(startsWith(B.Ctl.Summary.Text, "Out of date: ticks changed"), B.Ctl.Summary.Text);
            B.forget();
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, "done");
            B.tick(D(2));
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "done"]);
            tc.verifyTrue(contains(B.Ctl.Summary.Text, "1 computed, 1 reused"), B.Ctl.Summary.Text);
            % a settings change computes all again; a signal option does not
            B.Settings = epochMatrixSettings(B.Settings, signal=struct('detrend', true));
            tc.verifyTrue(B.ResultCurrent, 'A signal option leaves a spike result current.');
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.02);
            tc.verifyTrue(startsWith(B.Ctl.Summary.Text, "Out of date: settings changed"), B.Ctl.Summary.Text);
            tc.verifyTrue(all(B.Table.Cached == "old"));
            tc.verifyEqual(rowTints(B.Ctl.Table), {[0.98 0.96 0.86], [1 2]}, 'Old rows are tinted yellow.');
            B.compute();
            tc.verifyEqual(rowTints(B.Ctl.Table), {[0.90 0.96 0.90], [1 2]}, 'Cached rows are tinted green.');
            tc.verifyEqual(B.Runs.Last.status, ["done"; "done"]);
            tc.verifyTrue(isfile(B.ResultFile), 'The result file is written after a compute.');
            B.untickAll();
            tc.verifyError(@() B.compute(), 'EphysDatasetBrowser:NoneTicked');
        end

        function loadSessionsOnTheirOwnClock(tc)
            B = tc.open(Settings=tc.Spike);
            tc.verifyEmpty(B.Sessions);
            [D, T] = B.loadSessions();
            tc.verifyEqual(T.status, ["done"; "done"]);
            tc.verifyEqual(B.Sessions, D);
            tc.verifyEqual([D.key].', B.Selected);
            tc.verifyEmpty(B.Runs.Entries, 'Nothing is cached.');
            tc.verifyEmpty(B.Result, 'Nothing is computed.');
            S = B.Settings;
            for k = 1:numel(D)
                src = B.source(D(k).key);
                [st, u] = selectUnits(src, S.units, Ref=S.ref, Selection=S.selection);
                tc.verifyEqual(D(k).spikes, st, 'The units Compute uses, whole.');
                tc.verifyEqual(D(k).units, u);
                tc.verifyEmpty(D(k).signal);
                tc.verifyEqual(D(k).events, src.events);
                tc.verifyEqual(D(k).trials, src.trials, 'Every trial.');
                [mask, G] = selectTrials(src, S.selection);
                tc.verifyEqual(D(k).kept, mask);
                tc.verifyEqual(D(k).groups, G);
                % the events on the spikes' clock, bit for bit as epochTable puts them
                E = epochTable(src, S.ref, Window=S.window, Selection=S.selection);
                tc.verifyTrue(all(ismember(E.t0Continuous, D(k).eventsContinuous.Stim(:, 1))));
                tc.verifyEqual(D(k).eventsContinuous.Stim, D(k).toContinuous(src.events.Stim));
            end
            % a signal: whole, the channels kept
            B.Settings = epochMatrixSettings(B.Settings, data="AUX", signal=struct('channels', 1));
            B.Ctl.LoadSessions.ButtonPushedFcn(B.Ctl.LoadSessions, []);
            D = B.Sessions;
            tc.verifyNumElements(D, 2);
            src = B.source(D(1).key);
            [Y, fs] = selectChannels(src, "AUX", Channels=1);
            tc.verifyEqual(D(1).signal, Y);
            tc.verifyEqual(D(1).signalFs, fs);
            tc.verifyEqual(height(D(1).channels), 1);
            tc.verifyEmpty(D(1).spikes);
            tc.verifyTrue(contains(B.Ctl.ProgMsg.Text, "2 session(s) loaded"), B.Ctl.ProgMsg.Text);
            % trials only: no spikes, no signal, the trials and lines as above
            B.Ctl.LoadTrials.ButtonPushedFcn(B.Ctl.LoadTrials, []);
            D = B.Sessions;
            tc.verifyNumElements(D, 2);
            tc.verifyEqual([D.data], ["trials" "trials"]);
            tc.verifyEmpty(D(1).spikes);
            tc.verifyEmpty(D(1).signal);
            tc.verifyEmpty(D(1).channels);
            src = B.source(D(1).key);
            tc.verifyEqual(D(1).trials, src.trials);
            tc.verifyEqual(D(1).events, src.events);
            tc.verifyEqual(D(1).kept, selectTrials(src, B.Settings.selection));
            for k = 1:numel(D)   % the behavior file's subject, else the table's
                want = B.source(D(k).key).subject;
                if want == ""; want = B.Datasets.subject(B.Datasets.key == D(k).key); end
                tc.verifyEqual(D(k).subject, want);
                tc.verifyNotEqual(D(k).subject, "");
            end
            tc.verifyTrue(contains(B.Ctl.ProgMsg.Text, "2 session(s) loaded in B.Sessions (trials)"), B.Ctl.ProgMsg.Text);
            B.untickAll();
            tc.verifyError(@() B.loadSessions(), 'EphysDatasetBrowser:NoneTicked');
        end

        function severalKindsOfData(tc)
            kinds = ["units" "LFP" "AUX"];
            S = epochMatrixSettings(tc.Spike, data=kinds, signal=struct('channels', 1:4));
            B = tc.open(Settings=S);
            c = B.Ctl;
            tc.verifyEqual([c.Data.Value], [true false true false false true false], 'A box per kind.');
            tc.verifyEqual([c.Measure.Enable c.Detrend.Enable c.Magnitude.Enable c.Shanks.Enable], ...
                matlab.lang.OnOffSwitchState([1 1 1 1]), 'Every block that applies is on.');
            % Compute: a result per kind, each that kind's epochMatrix; Result the first
            [R, Rs] = B.compute();
            tc.verifyEqual(string(fieldnames(Rs)).', kinds);
            tc.verifyEqual(B.Results, Rs);
            tc.verifyEqual(B.Result, R);
            tc.verifyEqual(R, Rs.units);
            for kind = kinds
                R0 = epochMatrix(B.Runner, epochMatrixSettings(S, Kind=kind), Datasets=B.Selected, LogFcn=[]);
                tc.verifyEqual(Rs.(kind).data, R0.data, kind);
                tc.verifyEqual(Rs.(kind).rows, R0.rows, kind);
                tc.verifyEqual(Rs.(kind).settings.data, kind);
            end
            tc.verifyEqual(height(Rs.LFP.rows), 4 * numel(B.Selected), 'The probe pick: recording channels 1:4.');
            nAux = 0;
            for key = B.Selected.'
                [~, ~, meta] = selectChannels(B.source(key), "AUX");
                nAux = nAux + height(meta);
            end
            tc.verifyEqual(height(Rs.AUX.rows), nAux, 'Among other kinds AUX keeps all its columns.');
            tc.verifyTrue(B.ResultCurrent);
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓") & contains(B.Table.Cached, "units") ...
                & contains(B.Table.Cached, "LFP") & contains(B.Table.Cached, "AUX")), strjoin(B.Table.Cached, " | "));
            lines = splitlines(string(c.Summary.Text));
            tc.verifyEqual(extractBefore(lines, ":"), kinds.', c.Summary.Text);
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "cached"], 'Every kind reused.');
            % a spike option: the units are old, the signals cached
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.02);
            tc.verifyFalse(B.ResultCurrent);
            tc.verifyTrue(all(B.Table.Cached == "old"));
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.01);
            tc.verifyTrue(B.ResultCurrent);
            % Normalize: every kind normalized again in place
            B.formEdit("Normalize", "zscore");
            tc.verifyTrue(B.ResultCurrent);
            tc.verifyEqual(B.Results.LFP.data, epochMatrixNormalize(Rs.LFP, struct('method', "zscore")).data);
            tc.verifyEqual(B.Results.units.normalization.method, "zscore");
            B.formEdit("Normalize", "none");
            % the result file keeps every kind
            B.save();
            B2 = tc.open(ResultFile=B.ResultFile, Scan=false);
            tc.verifyEqual(string(fieldnames(B2.Results)).', kinds);
            tc.verifyEqual(B2.Results.LFP.data, Rs.LFP.data);
            tc.verifyEqual(B2.Result.data, R.data);
            % the exported script computes each kind
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            file = fullfile(tmp.Folder, "compute_several.m");
            txt = B.exportScript(file);
            tc.verifyTrue(contains(txt, "data=[""units"" ""LFP"" ""AUX""]") && contains(txt, "Kind=kind"), txt);
            [R1, Rs1] = runScriptResults(file);
            tc.verifyEqual(R1.data, R.data);
            tc.verifyEqual(Rs1.AUX.data, Rs.AUX.data);
            % the boxes: none ticked is refused
            B.formEdit("Data", ["units" "AUX"]);
            tc.verifyEqual(B.Settings.data, ["units" "AUX"]);
            tc.verifyFalse(B.ResultCurrent);
            set(c.Data, "Value", false);
            c.Data(6).ValueChangedFcn(c.Data(6), []);
            tc.verifyEqual(B.Settings.data, ["units" "AUX"], 'None ticked is refused.');
            tc.verifyEqual([c.Data([1 6]).Value], [true true], 'The boxes come back.');
            tc.verifyTrue(startsWith(string(c.Status.Text), "Not applied"), c.Status.Text);
            % the Channels tab: one pick for units and the probe signal
            B.formEdit("Data", ["units" "LFP"]);
            B.formEdit("Channels", "2 3");
            tc.verifyEqual([B.Settings.units.channels; B.Settings.signal.channels], [2 3; 2 3]);
            B.formEdit("Channels", "");
            tc.verifyEmpty([B.Settings.units.channels B.Settings.signal.channels]);
            % Raw Data: an entry per dataset and kind; a kind no dataset has, none
            B.formEdit("Data", ["units" "LFP" "SPIKE"]);
            tc.verifyTrue(contains(string(c.DataNote.Text), "lack SPIKE"), c.DataNote.Text);
            [D, T] = B.loadSessions();
            tc.verifyEqual(T.status, ["done"; "done"]);
            tc.verifyEqual([D.data], repmat(["units" "LFP"], 1, 2));
            tc.verifyEqual([D.key], repelem(B.Selected.', 2));
            src = B.source(D(2).key);
            tc.verifyEqual(D(2).signal, selectChannels(src, "LFP"), 'The LFP whole.');
            U = epochMatrixSettings(B.Settings, Kind="units");
            tc.verifyEqual(D(1).spikes, selectUnits(src, U.units, Ref=U.ref, Selection=U.selection));
            tc.verifyEqual(D(1).trials, D(2).trials);
            tc.verifyTrue(contains(c.ProgMsg.Text, "(units 2, LFP 2, SPIKE 0)"), c.ProgMsg.Text);
            % Compute of a kind no dataset has: named, Results kept
            try
                B.compute();
                tc.verifyFail('SPIKE gives no rows.');
            catch ME
                tc.verifyEqual(string(ME.identifier), "epochMatrix:NoData");
                tc.verifyTrue(startsWith(string(ME.message), "SPIKE: "), ME.message);
            end
            tc.verifyEqual(string(fieldnames(B.Results)).', kinds);
        end

        function csdKind(tc)
            % the CSD the Signals step saves: a Data box right of AUX, a probe kind (Shanks and the probe on, the pick
            % its too), never a magnitude (ticked alone it clears AUX's); a dataset without it is said to lack it
            S = epochMatrixSettings(tc.Spike, data="AUX", signal=struct('magnitude', true));
            B = tc.open(Settings=S);
            c = B.Ctl;
            boxes = string({c.Data.Text});
            k = find(boxes == "CSD");
            tc.verifyEqual(k, find(boxes == "AUX") + 1, 'A CSD box right of AUX.');
            tc.verifySubstring(string(c.Data(k).Tooltip), "current source density");
            tc.verifyEqual(string(c.Downsample.Parent.ColumnWidth{numel(boxes) + 2}), "fit", 'Downsample... still right of the boxes.');
            B.formEdit("Data", "CSD");
            tc.verifyEqual(B.Settings.data, "CSD");
            tc.verifyFalse(B.Settings.signal.magnitude, 'The CSD alone: AUX''s magnitude cleared (never the CSD''s).');
            tc.verifyEqual([c.Shanks.Enable c.Probe.Enable c.Magnitude.Enable], matlab.lang.OnOffSwitchState([1 1 0]), ...
                'A probe kind: Shanks and the probe on; Magnitude off.');
            tc.verifySubstring(string(c.Channels.Tooltip), "The CSD keeps its points");
            B.formEdit("Channels", "2 3");
            tc.verifyEqual(B.Settings.signal.channels, [2 3], 'The probe''s pick is the CSD''s.');
            tc.verifyTrue(contains(string(c.DataNote.Text), "lack CSD"), c.DataNote.Text);
            % a project whose Signals step derived the CSD (two shanks, the iCSD spline at the sites): Compute gives a
            % row per point, column by column from the top down, the file's Y.CSD averaged over the epochs; Raw Data
            % the file's columns; the summary counts points
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            FC = makeAnalysisFixture(string(tmp.Folder), Scenarios="clean", NumTrials=12, CSD=true, NumChannels=16);
            BC = EphysDatasetBrowser(FC.proj, Visible=false, ResultFile=fullfile(tmp.Folder, "results.mat"));
            tc.addTeardown(@() delete(BC));
            SC = epochMatrixSettings(tc.Spike, data=["LFP" "CSD"], keepEpochs=true);
            BC.Settings = SC;
            [~, Rs] = BC.compute();
            src = BC.source(BC.Selected(1));
            I = load(src.outputs.signalFile("CSD"), 'Y', 'info');
            P = I.info.CSD.points;
            [~, want] = sortrows([double(P.column(:)) -double(P.y_um(:)) (1:numel(I.info.CSD.labels)).']);
            R = Rs.CSD;
            tc.verifyEqual(R.rows.channel, want, 'The rows: the points column by column, each from the top down.');
            tc.verifyEqual(R.rows.label, string(I.info.CSD.labels(want)));
            tc.verifyEqual(numel(unique(R.rows.shank)), 2);
            tc.verifyEqual(R.valueUnits, "uA/mm^3");
            Sk = epochMatrixSettings(SC, Kind="CSD");
            [E, G] = epochTable(src, Sk.ref, Window=Sk.window, Selection=Sk.selection);
            Pv = evokedPotential(I.Y.CSD, I.info.CSD.Fs, E, Window=[Sk.window.pre Sk.window.post], Channels=R.rows.channel.', Groups=G);
            Rd = permute(R.data, [2 1 3]);
            dv = 0;
            for g = 1:height(G)   % (the result's groups in its own order: matched by their Depth)
                dv = max(dv, max(abs(Rd(:, :, R.groupLabels == G.Depth(g)) - Pv.mean(:, :, g)), [], 'all'));
            end
            tc.verifyLessThan(dv, 1e-9 * max(abs(Pv.mean), [], 'all'), 'Each row is its column of the file''s Y.CSD averaged over the epochs.');
            tc.verifySubstring(string(BC.Ctl.Summary.Text), "CSD: " + height(R.rows) + " points");
            D = BC.loadSessions();
            Dc = D([D.data] == "CSD");
            tc.verifyEqual(Dc(1).signal, I.Y.CSD(:, Dc(1).channels.channel), 'Raw Data: the file''s columns, in the rows'' order.');
        end

        function notComputedIsShown(tc)
            % datasets that give nothing are said so: in the Cached cell (red), the status line and the Details window
            B = tc.open(Settings=epochMatrixSettings(tc.Spike, data="SPIKE"));
            c = B.Ctl;
            tc.verifyEmpty(B.runDetails(), 'Nothing has run yet.');
            tc.verifyEmpty(B.showDetails(), 'No Details window before a run.');
            tc.verifyTrue(contains(string(c.Status.Text), "Nothing has been computed"), c.Status.Text);
            tc.verifyError(@() B.compute(), 'epochMatrix:NoData');
            T = B.Table;
            tc.verifyTrue(all(startsWith(T.Cached, "skipped: ")) && all(contains(T.Cached, "no SPIKE extract")), strjoin(T.Cached, " | "));
            S = c.Table.StyleConfigurations;
            red = S.Style(arrayfun(@(st) ~isempty(st.FontColor), S.Style));
            tc.verifyEqual(red(1).FontColor, [0.75 0.1 0.1], 'The Cached cells of skipped datasets are in red text.');
            tc.verifyEqual(B.Runs.message(B.Runs.Entries(1).name, B.Runs.Entries(1).key), string(B.Runs.Entries(1).message));
            D = B.runDetails();
            tc.verifyEqual(string(D.Properties.VariableNames), ["Dataset" "Data" "Status" "Reason" "Seconds"]);
            tc.verifyTrue(height(D) == 2 && all(D.Status == "skipped") && all(contains(D.Reason, "has no SPIKE extract")) && all(D.Data == "SPIKE"), 'Details: whole reasons.');
            s = B.notComputedText();
            tc.verifyTrue(startsWith(s, "2 not computed: ") && contains(s, tc.Names(1) + " (no SPIKE extract)") && endsWith(s, "Details... lists them."), s);
            w = B.showDetails();
            tc.addTeardown(@() delete(w));
            tbl = findall(w, 'Type', 'uitable');
            tc.verifyEqual(tbl.Data, D, 'The Details window lists runDetails.');
            tc.verifyEqual(w.Visible, matlab.lang.OnOffSwitchState.off, 'Hidden with the browser.');
            cm = c.Table.ContextMenu.Children;
            tc.verifyTrue(any(string({cm.Text}) == "Details of the last run..."), 'The table''s right-click menu has Details.');
            tc.verifyEqual(string(c.Details.Text), "Details...");
            tc.verifyTrue(contains(string(c.TableHint.Text), "Right-click the table"), 'A one-line hint under the table.');
        end

        function failuresAreNamed(tc)
            % a failed dataset reads "error" in the Cached cell; forEach names a skip and a failure in the status line
            B = tc.open();
            c = B.Ctl;
            B.formEdit("Filter", "NoSuchColumn > 1");
            ws = warning('off', 'DatasetRuns:DatasetFailed');
            tc.addTeardown(@() warning(ws));
            tc.verifyError(@() B.compute(), 'epochMatrix:NoData');
            tc.verifyTrue(all(B.Table.Cached == "error"), strjoin(B.Table.Cached, " | "));
            tc.verifyTrue(startsWith(B.notComputedText(), "2 not computed: ") && contains(B.notComputedText(), "(error: "), B.notComputedText());
            D = B.runDetails();
            tc.verifyTrue(all(D.Status == "error") && all(D.Reason ~= ""));
            B.formEdit("Filter", "");
            B.compute();
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")), 'Computed again, the cells are cached.');
            tc.verifyEqual(B.notComputedText(), "", 'Every dataset gave rows.');
            names = tc.Names;
            [~, T] = B.forEach(@(src) pickyFn(src, names(1), names(2)), SkipIds="picky:Skip", Name="picky");
            tc.verifyEqual(T.status, ["skipped"; "error"]);
            s = string(c.Status.Text);
            tc.verifyTrue(startsWith(s, "2 not computed: ") && contains(s, names(1) + " (no gold)") && contains(s, names(2) + " (error: it broke on "), s);
            tc.verifyEqual(c.Status.FontColor, [0.75 0.1 0.1], 'A failure shows the status line in red.');
            D = B.runDetails();
            tc.verifyEqual(D.Status, ["error"; "skipped"], 'Errors first.');
            tc.verifyEqual(D.Reason(1), "it broke on " + names(2));
            tc.verifyEqual(EphysDatasetBrowser.reasonText("skipped", "recA has no sorted units (no sorting folder).", "recA"), "no sorted units");
            tc.verifyEqual(EphysDatasetBrowser.reasonText("error", "Something odd.", "recA"), "error: Something odd");
        end

        function fieldTripOfEpochsAndSessions(tc)
            B = tc.open(Settings=epochMatrixSettings(tc.Spike, data="LFP", keepEpochs=true));
            R = B.compute();
            F = epochMatrixFieldTrip(R);
            tc.verifySize(F, [numel(R.epochs) 1]);
            e = R.epochs(1);
            f = F{1};
            tc.verifyEqual(f.trial{end}, double(e.data(:, :, end)), 'A trial per epoch, as R.epochs holds it.');
            tc.verifyEqual(f.time{1}, R.t.');
            tc.verifyEqual(f.label, cellstr(R.rows.label(e.rows)));
            tc.verifyEqual(f.trialinfo, [e.E.resultGroup e.E.trial]);
            tc.verifyEqual(f.cfg.epochs, e.E);
            % the whole sessions: each epoch is the session's signal at its sampleinfo
            D = B.loadSessions();
            win = B.Settings.window;
            G = sessionDataFieldTrip(D, Window=[win.pre win.post]);
            k = find([D.key] == e.key);
            g = G{k};
            tc.verifyEqual(g.trial{1}, double(D(k).signal).');
            for j = 1:numel(f.trial)
                tc.verifyEqual(g.trial{1}(:, f.sampleinfo(j, 1):f.sampleinfo(j, 2)), f.trial{j}, ...
                    sprintf('Epoch %d lies on the session at its sampleinfo.', j));
            end
            nPulses = sum(structfun(@(iv) size(iv, 1), D(k).events));
            tc.verifyNumElements(g.cfg.event, nPulses, 'Every pulse of every line.');
            trl = g.cfg.trl;
            tc.verifyEqual(trl(:, 3), repmat(round(win.pre * g.fsample), height(trl), 1));
            tc.verifyEqual(trl(:, 2) - trl(:, 1), repmat(round((win.post - win.pre) * g.fsample), height(trl), 1));
            tc.verifyEqual(trl(:, 4), D(k).group(trl(:, 5)), 'Each trial''s group.');
            tc.verifyTrue(all(D(k).kept(trl(:, 5))), 'Only the trials kept.');
            % a result without epochs is refused
            B.Settings = epochMatrixSettings(B.Settings, keepEpochs=false);
            tc.verifyError(@() epochMatrixFieldTrip(B.compute()), 'epochMatrixFieldTrip:NoEpochs');
            % spikes: spike structures, each spike on the session at its timestamp
            B.Settings = epochMatrixSettings(B.Settings, data="units", keepEpochs=true);
            R = B.compute();
            fs = arrayfun(@(e) B.source(e.key).fs, R.epochs);
            F = epochMatrixFieldTrip(R, Fs=fs);
            e = R.epochs(1);
            f = F{1};
            tc.verifyEqual(f.label, cellstr(R.rows.label(e.rows)).');
            tc.verifyEqual(f.time{1}, e.spikes(1).times(:).');
            tc.verifyEqual(f.trial{1}, double(e.spikes(1).epoch(:)).');
            tc.verifyEqual(height(f.trialtime), height(e.E));
            tc.verifyEqual(f.trialinfo, [e.E.resultGroup e.E.trial]);
            D = B.loadSessions();
            G = sessionDataFieldTrip(D, Window=[win.pre win.post]);
            k = find([D.key] == e.key);
            g = G{k};
            tc.verifyEqual(g.hdr.Fs, D(k).fs);
            tc.verifyEqual(g.label, cellstr(string(D(k).units.label)).');
            u = find(strcmp(g.label, f.label{1}));
            tc.verifyTrue(all(ismember(f.timestamp{1}, g.timestamp{u})), ...
                'Every epoch spike is a spike of the session, at the same timestamp.');
            trl = g.cfg.trl;
            tc.verifyEqual(trl(:, 1) - trl(:, 3), round(D(k).toContinuous(D(k).trials.TrialOnset(trl(:, 5))) * D(k).fs), ...
                'cfg.trl places each trial''s event at its timestamp.');
            tc.verifyEqual(trl(:, 4), D(k).group(trl(:, 5)));
        end

        function csdOfEpochsAndSessions(tc)
            B = tc.open(Settings=epochMatrixSettings(tc.Spike, data="LFP", keepEpochs=true));
            R = B.compute();
            P = epochMatrixCSD(R);
            tc.verifyEqual(numel(unique([P.key])), numel(R.epochs), 'A laminar profile for every dataset.');
            e = R.epochs(1);
            p = P([P.key] == e.key);
            p = p(1);
            C = laminarColumns(R.rows(e.rows, :));
            tc.verifyEqual(p.rows, e.rows(C(1).rows), 'The first column''s channels, as rows of R.rows.');
            tc.verifyEqual(p.depth_mm(1), 0);
            tc.verifyTrue(issorted(p.depth_mm, 'strictascend'), 'Depths ascend from the top channel.');
            tc.verifyEqual(p.t, R.t(:));
            g = find(p.nEpochs > 0, 1);
            in = e.E.resultGroup == g;
            tc.verifyEqual(p.pots(:, :, g), mean(double(e.data(C(1).rows, :, in)), 3) * 1e-6, 'AbsTol', 1e-15, ...
                'The group''s epochs averaged, uV -> V.');
            tc.verifyEqual(double(p.epochs), double(e.data(C(1).rows, :, :)) * 1e-6, 'RelTol', 1e-6, 'Every epoch, scaled in single.');
            tc.verifyEqual(p.group, e.E.resultGroup);
            % the whole sessions, cut in the browser's window, give the same evoked potentials
            D = B.loadSessions();
            win = B.Settings.window;
            Q = sessionDataCSD(D, Window=[win.pre win.post]);
            k = find([D.key] == e.key);
            q = Q([Q.key] == e.key);
            q = q(1);
            tc.verifyEqual(q.rows, C(1).rows, 'The session''s channels come in the result''s order.');
            tc.verifySize(q.signal, [numel(q.rows), size(D(k).signal, 1)]);
            tc.verifyEqual(double(q.signal), double(D(k).signal(:, q.rows)).' * 1e-6, 'RelTol', 1e-6, 'The whole signal, scaled in single.');
            tc.verifyEqual(q.t, p.t, 'AbsTol', 1e-9);
            tc.verifyEqual(numel(q.trial), height(e.E), 'Every kept trial, as the result''s epochs.');
            tc.verifyEqual(q.groupLabels, string(D(k).groups.label));
            tc.verifyEqual(height(D(k).groups), numel(q.nEpochs), 'A group per session group (the result unions the datasets'' groups).');
            % the session's trials are cut around TrialOnset (the result's epochs around the browser's event)
            on = D(k).toContinuous(D(k).trials.TrialOnset(q.trial));
            [Cc, keep] = mTRFExport.trials(D(k).signal(:, q.rows), D(k).signalFs, on, [win.pre win.post], Artifacts=D(k).artifacts);
            tc.verifyTrue(all(keep));
            tc.verifyEqual(double(q.epochs(:, :, end)), Cc{end}.' * 1e-6, 'RelTol', 1e-6, 'Each trial as mTRFExport.trials cuts it, in V.');
            for j = find(q.nEpochs > 0).'
                tc.verifyEqual(q.pots(:, :, j), mean(double(q.epochs(:, :, q.group == j)), 3), 'RelTol', 1e-6, 'AbsTol', 1e-10, ...
                    sprintf('Session group %d is the mean of its trials.', j));
            end
            % spikes are refused
            B.Settings = epochMatrixSettings(B.Settings, data="units", keepEpochs=true);
            tc.verifyError(@() epochMatrixCSD(B.compute()), 'epochMatrixCSD:NotSignal');
            tc.verifyError(@() sessionDataCSD(B.loadSessions()), 'sessionDataCSD:NoSignal');
        end

        function mtrfOfEpochsAndSessions(tc)
            B = tc.open(Settings=epochMatrixSettings(tc.Spike, data="LFP", keepEpochs=true));
            R = B.compute();
            M = epochMatrixMTRF(R);
            tc.verifySize(M, [numel(R.epochs) 1]);
            e = R.epochs(1);
            m = M{1};
            fsR = 1 / mean(diff(R.t));
            tc.verifyEqual(m.fs, fsR, 'AbsTol', 1e-9, 'Fs [] keeps the result''s rate.');
            tc.verifyEqual(m.nTrials, height(e.E));
            tc.verifyEqual(m.resp{end}, double(e.data(:, :, end)).', 'A trial per epoch, [nTime x nChannels], as R.epochs holds it.');
            tc.verifyEqual(m.t, R.t(:), 'Not resampled: the result''s own times.');
            tc.verifyEqual(m.respLabels, reshape(string(R.rows.label(e.rows)), 1, []));
            tc.verifyEqual(m.stimLabels, "onset");
            j0 = round(-R.t(1) * m.fs) + 1;
            x = m.stim{1};
            tc.verifyEqual(nnz(x), 1);
            tc.verifyEqual(x(j0), m.fs, 'An impulse of unit area (height fs) on the event''s sample.');
            tc.verifyEqual(m.trialinfo.resultGroup, e.E.resultGroup);
            tc.verifyEqual(m.trialinfo.trial, e.E.trial);
            tc.verifyEqual(m.start, e.E.t0Continuous + R.t(1), 'AbsTol', 1e-9);
            tc.verifyEqual(m.cfg.data, "LFP");
            tc.verifyEqual(m.cfg.epochs, e.E);
            % resampled, scaled by a value per epoch, and a stimulus function
            M2 = epochMatrixMTRF(R, Fs=100, Values=@(E) E.trial, ImpulseHeight=1);
            tc.verifyEqual(M2{1}.fs, 100);
            tc.verifyEqual(size(M2{1}.resp{1}, 1), numel(M2{1}.t));
            tc.verifyEqual(nnz(M2{1}.stim{2}), 1);
            tc.verifyEqual(max(M2{1}.stim{2}), e.E.trial(2), 'Values scale the impulse; ImpulseHeight=1 is a plain feature.');
            M3 = epochMatrixMTRF(R, Stimulus=@(E, t) [t, E.trial + 0 * t]);
            tc.verifyEqual(M3{1}.nFeatures, 2);
            tc.verifyEqual(M3{1}.stim{3}(:, 2), repmat(e.E.trial(3), numel(R.t), 1));
            tc.verifyError(@() epochMatrixMTRF(R, Stimulus="nope"), 'epochMatrixMTRF:BadStimulus');
            tc.verifyError(@() epochMatrixMTRF(R, Values=[1 2]), 'epochMatrixMTRF:BadStimulus');

            % the whole sessions: pieces of the signal at its own rate, an impulse on each Stim onset
            D = B.loadSessions();
            k = find([D.key] == e.key);
            d = D(k);
            fs = d.signalFs;
            S = sessionDataMTRF(D, Stimulus="Stim", Fs=fs, MaxSeconds=1, MinSeconds=0.5);
            s = S{k};
            tc.verifyEqual(s.fs, fs);
            tc.verifyGreaterThan(s.nTrials, 1, 'A session longer than MaxSeconds gives several pieces.');
            tc.verifyTrue(all(cellfun(@(c) size(c, 1), s.resp) <= fs + 1), 'No piece longer than MaxSeconds.');
            tc.verifyEqual(s.respLabels, reshape(string(d.channels.label), 1, []));
            tc.verifyEqual(s.pos, [d.channels.x d.channels.y]);
            tc.verifyEqual(s.stimLabels, "Stim");
            tc.verifyEqual(s.cfg.mode, "segments");
            full = mTRFExport.pulses(d.eventsContinuous.Stim, fs, size(d.signal, 1), Height=fs);
            for j = 1:s.nTrials
                rows = s.trialinfo.first(j):s.trialinfo.last(j);
                tc.verifyEqual(s.resp{j}, double(d.signal(rows, :)), sprintf('Piece %d is the signal''s rows.', j));
                tc.verifyEqual(s.stim{j}, full(rows), sprintf('Piece %d holds the Stim impulses of its rows.', j));
                tc.verifyEqual(s.start(j), (rows(1) - 1) / fs, 'AbsTol', 1e-9);
            end
            % the kept trials in the browser's window, with a trial column as a second feature
            win = B.Settings.window;
            T = sessionDataMTRF(D, Stimulus=["Stim" "Depth"], Fs=fs, Mode="trials", Window=[win.pre win.post]);
            t1 = T{k};
            tc.verifyEqual(t1.cfg.mode, "trials");
            tc.verifyEqual(t1.nFeatures, 2);
            tc.verifyTrue(all(d.kept(t1.trialinfo.trial)), 'Only the trials kept.');
            tc.verifyEqual(t1.trialinfo.group, d.group(t1.trialinfo.trial));
            on = d.toContinuous(d.trials.TrialOnset(t1.trialinfo.trial));
            [C, keep] = mTRFExport.trials(d.signal, fs, on, [win.pre win.post], Artifacts=d.artifacts);
            tc.verifyTrue(all(keep));
            tc.verifyEqual(t1.resp, C, 'The kept trials in the window, cut as mTRFExport.trials cuts them.');
            j = 1;
            depth = double(d.trials.Depth(t1.trialinfo.trial(j)));
            tc.verifyEqual(max(t1.stim{j}(:, 2)), depth * fs, 'AbsTol', 1e-9, 'A trial column: an impulse of its value on the trial''s onset.');
            tc.verifyEqual(t1.start(j), (round(on(j) * fs) + round(win.pre * fs)) / fs, 'AbsTol', 1e-9, ...
                'start is the first sample''s time.');
            % a line as the alignment: every pulse of it
            T2 = sessionDataMTRF(D(k), Stimulus="Stim", Fs=fs, Mode="trials", Window=[win.pre win.post], Align="Stim");
            tc.verifyEqual(T2{1}.trialinfo.Properties.VariableNames, {'pulse'});
            tc.verifyLessThanOrEqual(T2{1}.nTrials, size(d.events.Stim, 1));
            % an AUX signal of the same datasets as the stimulus, resampled with the response
            A = arrayfun(@(dd) sessionData(B.source(dd.key), epochMatrixSettings(B.Settings, data="AUX")), D);
            S2 = sessionDataMTRF(D(k), Stimulus=A, StimulusChannels=1, Envelope=false, Fs=128, MaxSeconds=2);
            s2 = S2{1};
            tc.verifyEqual(s2.fs, 128);
            tc.verifyEqual(s2.stimLabels, string(A(k).channels.label(1)));
            tc.verifyEqual(s2.stimUnits, "V");
            tc.verifyEqual(size(s2.resp{1}, 1), size(s2.stim{1}, 1));
            x = mTRFExport.resample(A(k).signal(:, 1), A(k).signalFs, 128);
            tc.verifyEqual(s2.stim{1}, x(s2.trialinfo.first(1):s2.trialinfo.last(1)), 'AbsTol', 1e-9);
            S3 = sessionDataMTRF(D(k), Stimulus=A, StimulusChannels=[1 3], Fs=128, MaxSeconds=2);
            tc.verifyEqual(S3{1}.nFeatures, 2);
            tc.verifyTrue(all(S3{1}.stim{1}(:) >= 0), 'An envelope is never negative.');
            % a function as the stimulus, at its own rate
            S4 = sessionDataMTRF(D(k), Fs=128, MaxSeconds=2, ...
                Stimulus=@(dd) struct('x', ones(round(dd.durationSec * 64), 1), 'fs', 64, 'labels', "one"));
            tc.verifyEqual(S4{1}.stimLabels, "one");
            tc.verifyEqual(S4{1}.stim{1}(25:end-25), ones(numel(S4{1}.stim{1}) - 49, 1), 'AbsTol', 1e-3, ...
                'A constant at 64 Hz stays one at 128 Hz, past the filter''s ends.');
            % the refusals
            tc.verifyError(@() sessionDataMTRF(D), 'sessionDataMTRF:NoStimulus');
            tc.verifyError(@() sessionDataMTRF(D, Stimulus="Nope"), 'sessionDataMTRF:BadStimulus');
            tc.verifyError(@() sessionDataMTRF(D, Stimulus="Stim", Mode="trials"), 'sessionDataMTRF:NoTrials');
            tc.verifyError(@() sessionDataMTRF(D, Stimulus="Stim", Mode="trials", Window=[-0.1 0.2], Align="Nope"), ...
                'sessionDataMTRF:NoTrials');
            B.Settings = epochMatrixSettings(B.Settings, keepEpochs=false);
            tc.verifyError(@() epochMatrixMTRF(B.compute()), 'epochMatrixMTRF:NoEpochs');

            % spike trains: binned rates, every spike counted once
            B.Settings = epochMatrixSettings(B.Settings, data="units", keepEpochs=true);
            Ru = B.compute();
            Mu = epochMatrixMTRF(Ru, Fs=200, SpikeUnits="count");
            eu = Ru.epochs(1);
            mu = Mu{1};
            tc.verifyEqual(mu.fs, 200);
            tc.verifyEqual(mu.respUnits, "spikes");
            tc.verifyEqual(mu.respLabels, reshape(string(Ru.rows.label(eu.rows)), 1, []));
            edges = [mu.t - 0.5 / mu.fs; mu.t(end) + 0.5 / mu.fs];
            for u = 1:min(2, numel(eu.spikes))
                sp = eu.spikes(u);
                inWin = sp.times >= edges(1) & sp.times < edges(end);
                tc.verifyEqual(sum(cellfun(@(c) sum(c(:, u)), mu.resp)), nnz(inWin), ...
                    sprintf('Unit %d: every spike in the window counted once.', u));
            end
            Du = B.loadSessions();
            Su = sessionDataMTRF(Du(k), Stimulus="Stim", Fs=100, MaxSeconds=Inf);
            su = Su{1};
            tc.verifyEqual(su.respUnits, "spikes/s");
            tc.verifyEqual(su.nChannels, numel(Du(k).spikes));
            nIn = nnz(Du(k).spikes{1} >= -0.5 / su.fs & Du(k).spikes{1} < size(su.resp{1}, 1) / su.fs - 0.5 / su.fs);
            tc.verifyEqual(sum(su.resp{1}(:, 1)) / su.fs, nIn, 'AbsTol', 1e-9, 'Rates integrate to the spike count.');
        end

        function exportedScriptEqualsCompute(tc)
            % trials kept and grouped, units' shanks, a normalization: all written out
            S = epochMatrixSettings(tc.Spike, measure="count", ...
                selection=trialSelection(response=["Hit" "Miss"], groupBy="Depth", groupOrder="descending"), ...
                units=struct('shanks', 0), normalize=struct('method', "zscore"));
            B = tc.open(Settings=S);
            B.setFilter(Tags="ofc");
            B.Selected = B.Datasets.key(2);
            R = B.compute();
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            file = fullfile(tmp.Folder, "compute_export.m");
            txt = B.exportScript(file);
            tc.verifyTrue(isfile(file));
            tc.verifyEqual(string(fileread(file)), txt);
            tc.verifyFalse(contains(txt, "EphysDatasetBrowser("), 'No browser in the script.');
            tc.verifyTrue(contains(txt, "% (The browser's filter: Tags=""ofc"", TagMode=""any"".)"), txt);
            tc.verifyTrue(contains(txt, """" + B.Datasets.key(2) + """") && ~contains(txt, """" + B.Datasets.key(1) + """"), ...
                'Only the ticked dataset.');
            tc.verifyFalse(contains(txt, "signal="), 'Fields that do not apply to the data are left out.');
            tc.verifyFalse(contains(txt, "binSec="), 'Defaults are left out.');
            R1 = runScript(file);
            tc.verifyEqual(R1.data, R.data);
            tc.verifyEqual(R1.rows, R.rows);
            tc.verifyEqual(R1.t, R.t);
            tc.verifyEqual(R1.groupLabels, R.groupLabels);
            tc.verifyEqual(DatasetRuns.idText(R1.settings), DatasetRuns.idText(R.settings));
            % the defaults: one line of settings
            B.Settings = epochMatrixSettings();
            tc.verifyTrue(contains(B.exportScript(""), "S = epochMatrixSettings();"));
            B.untickAll();
            tc.verifyError(@() B.exportScript(""), 'EphysDatasetBrowser:NoneTicked');
        end

        function normalizeAppliesWithoutCompute(tc)
            B = tc.open(Settings=tc.Spike);
            R = B.compute();
            tc.verifyEqual(R.normalization.method, "none");
            B.formEdit("Normalize", "zscore");
            tc.verifyTrue(B.ResultCurrent, 'Normalized again in place: still current.');
            Rz = B.Result;
            tc.verifyEqual(Rz.created, R.created, 'Nothing was assembled again.');
            tc.verifyEqual(Rz.data, epochMatrixNormalize(R, struct('method', "zscore")).data);
            tc.verifyEqual(Rz.raw, R.data);
            tc.verifyEqual(Rz.valueUnits, "z");
            % the window starts at -0.2 s: the summary gives the part of the baseline it holds, and what was asked
            tc.verifyTrue(contains(B.Ctl.Summary.Text, "z-scored against the baseline -0.2 to 0 s (of -0.5 to 0 s asked)"), B.Ctl.Summary.Text);
            B.formEdit("NormScope", "group");
            B.formEdit("NormBaseline", "-0.2 0");
            tc.verifyEqual(B.Result.normalization.scope, "group");
            tc.verifyEqual(B.Result.normalization.baseline, [-0.2 0]);
            tc.verifyEqual(B.Settings.normalize.baseline, [-0.2 0]);
            % a compute gives the same, from the kept parts
            Rg = B.Result;
            R2 = B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "cached"]);
            tc.verifyEqual(R2.data, Rg.data);
            % "none": the values as computed
            B.formEdit("Normalize", "none");
            tc.verifyEqual(B.Result.data, R.data);
            tc.verifyEmpty(B.Result.raw);
            % another setting changed too: out of date, not normalized in place
            B.Settings = epochMatrixSettings(B.Settings, binSec=0.02, normalize=struct('method', "subtract"));
            tc.verifyFalse(B.ResultCurrent);
            tc.verifyEqual(B.Result.normalization.method, "none");
        end

        function resultNameFromTagsEventTrialsMeasure(tc)
            B = tc.open(Settings=tc.Spike);
            tc.verifyEqual(B.ResultName, "", 'No name before a compute.');
            mc = ?EphysDatasetBrowser;
            mp = findobj(mc.PropertyList, 'Name', 'ResultName');
            tc.verifyEqual(mp.SetAccess, 'private', 'ResultName is read-only.');
            R = B.compute();
            tc.verifyEqual(R.labels.aligned, "Stim onset");
            tc.verifyEqual(B.ResultName, "ofc_StimOnset_AllTrials_FiringRate", ...
                'No filter tags: the tags every dataset holds.');
            tc.verifyEqual(R.name, B.ResultName);
            B.setFilter(Tags="pilot, ofc", TagMode="all");
            B.Settings = epochMatrixSettings(B.Settings, measure="count", ...
                selection=trialSelection(response=["Hit" "Miss"], groupBy="Depth", groupOrder="descending"));
            B.tickShown();
            B.compute();
            tc.verifyEqual(B.ResultName, "ofc_pilot_StimOnset_HitOrMiss_SpikeCount");
            B.setFilter(TagMode="any");
            tc.verifyEqual(B.ResultName, "ofc_pilot_StimOnset_HitOrMiss_SpikeCount", 'A filter edit keeps the computed name.');
            B.compute();
            tc.verifyEqual(B.ResultName, "ofc_or_pilot_StimOnset_HitOrMiss_SpikeCount");
        end

        function resultFileRestores(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f = string(fullfile(tmp.Folder, "keep.mat"));
            B = tc.open(Settings=tc.Spike, ResultFile=f);
            B.setFilter(Tags="ofc");
            B.Selected = tc.Keys(2);
            R = B.compute();
            B.close();
            raw = load(f);
            tc.verifyEqual(sort(string(fieldnames(raw))).', ["browser" "results" "runs" "schema" "version"]);
            tc.verifyEqual(raw.schema, "dataset-browser-results");
            % Scan=false: the result, without touching the root
            B2 = tc.open(ResultFile=f, Scan=false);
            tc.verifyEmpty(B2.Runner);
            tc.verifyEqual(B2.Result.data, R.data);
            tc.verifyEqual(B2.Result.rows, R.rows);
            tc.verifyEqual(B2.Result.labels, R.labels);
            tc.verifyEqual(B2.ResultName, R.name, 'The name is kept in the result file.');
            tc.verifyEqual(B2.Selected, tc.Keys(2));
            tc.verifyEqual(B2.Settings, B.Settings);
            tc.verifyEqual(B2.Filter.Tags, "ofc");
            tc.verifyError(@() B2.compute(), 'EphysDatasetBrowser:NotScanned');
            % a scan restores the ticks and the cache, and computes nothing
            B3 = tc.open(ResultFile=f);
            tc.verifyEqual(B3.Runner.Sources.Count, uint64(0));
            tc.verifyEqual(B3.Selected, tc.Keys(2));
            tc.verifyTrue(B3.ResultCurrent);
            T = B3.Table;
            tc.verifyTrue(startsWith(T.Cached(T.Key == tc.Keys(2)), "✓"));
            B3.compute();
            tc.verifyEqual(B3.Runs.Last.status, "cached");
            % options override the file
            B4 = tc.open(ResultFile=f, Scan=false, Settings=epochMatrixSettings(tc.Spike, binSec=0.02));
            tc.verifyEqual(B4.Settings.binSec, 0.02);
            tc.verifyFalse(B4.ResultCurrent);
            % a file that is not one: a warning, the defaults
            bad = string(fullfile(tmp.Folder, "bad.mat"));
            schema = "something-else";
            save(bad, 'schema');
            B5 = tc.verifyWarning(@() EphysDatasetBrowser(tc.Root, ResultFile=bad, Visible=false, Scan=false), ...
                'EphysDatasetBrowser:BadResultFile');
            tc.addTeardown(@() delete(B5));
            tc.verifyEmpty(B5.Result);
            % the default file is beside the root
            B6 = EphysDatasetBrowser(tc.Root, Visible=false, Scan=false);
            tc.addTeardown(@() delete(B6));
            tc.verifyEqual(B6.ResultFile, string(fullfile(tc.Root, "EphysDatasetBrowser_results.mat")));
        end

        function keepEpochsRoundTrip(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            f = string(fullfile(tmp.Folder, "epochs.mat"));
            B = tc.open(Settings=tc.Spike, ResultFile=f);
            R0 = B.compute();
            tc.verifyEmpty(R0.epochs);
            B.formEdit("KeepEpochs", true);
            tc.verifyFalse(B.ResultCurrent, 'A result without epochs is out of date.');
            tc.verifyTrue(all(B.Table.Cached == ""), 'The parts with epochs are kept apart: none yet.');
            R = B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["done"; "done"]);
            tc.verifyEqual(R.data, R0.data);
            tc.verifyEqual(numel(R.epochs), numel(R.keys));
            tc.verifyTrue(contains(B.Ctl.Summary.Text, "epochs kept"), B.Ctl.Summary.Text);
            % off again: the parts without epochs are still kept
            B.formEdit("KeepEpochs", false);
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")));
            B.formEdit("KeepEpochs", true);
            B.close();
            % the result file leaves the epochs to the kept parts; a restore assembles them again
            raw = load(f);
            tc.verifyTrue(all(structfun(@(r) isempty(r.epochs), raw.results)), 'Every kind''s epochs left out.');
            B2 = tc.open(ResultFile=f, Scan=false);
            tc.verifyEqual(B2.Result.epochs, R.epochs);
            tc.verifyTrue(B2.ResultCurrent);
            % without its parts the result comes back without epochs, and says so
            B3 = tc.open(ResultFile=f, Scan=false);
            B3.forget();
            B3.save();
            B4 = tc.verifyWarning(@() tc.open(ResultFile=f, Scan=false), 'EphysDatasetBrowser:BadResultFile');
            tc.verifyEmpty(B4.Result.epochs);
            tc.verifyEqual(B4.Result.data, R.data);
        end

        function trialRasters(tc)
            S = epochMatrixSettings(tc.Spike, measure="count", keepEpochs=true);
            B = tc.open(Settings=S);
            tc.verifyError(@() B.showRasters(), 'EphysDatasetBrowser:NoResult');
            tc.verifyError(@() B.raster(1), 'EphysDatasetBrowser:NoResult');
            R = B.compute();
            % every row's raster: the spikes of its epochs, in group order; the counts average to R.data (measure count)
            for row = 1:height(R.rows)
                X = B.raster(row);
                k = find(R.keys == R.rows.Dataset(row));
                e = R.epochs(k);
                i = find(e.rows == row);
                tc.verifyEqual([X.row X.key X.label], [row R.keys(k) string(R.rows.label(row))]);
                tc.verifyEqual(sort(X.E.epochRow), (1:height(e.E)).');
                tc.verifyTrue(issorted(X.E.resultGroup), 'By group: the groups in order.');
                tc.verifyEqual(X.nPerGroup, arrayfun(@(g) nnz(e.E.resultGroup == g), (1:numel(R.groupLabels)).'));
                tc.verifyEqual(X.times, double(e.spikes(i).times(:)));
                tc.verifyEqual(X.E.epochRow(X.trial), double(e.spikes(i).epoch(:)), 'Each spike on its own epoch''s line.');
                tc.verifySize(X.counts, [height(X.E) numel(R.t)]);
                for g = 1:numel(R.groupLabels)
                    in = X.E.resultGroup == g;
                    if ~any(in); continue; end
                    tc.verifyEqual(mean(X.counts(in, :), 1), R.data(row, :, g), 'AbsTol', 1e-9);
                end
                tc.verifyEmpty(X.data);
            end
            Xt = B.raster(1, Order="time");
            tc.verifyTrue(issorted(Xt.E.t0), 'By time: the epochs in time order.');
            tc.verifyEqual(sort(Xt.times), sort(B.raster(1).times));

            % the window: a row, the next one, the order; it follows the result
            B.showRasters(2);
            w = B.RasterWindow;
            tc.verifyTrue(~isempty(w) && w.isOpen(), 'Trial rasters opens the window.');
            tc.verifyEqual(string(w.Fig.Name), "Trial rasters");
            tc.verifyEqual(w.Row, 2);
            tc.verifyEqual(w.Raster, B.raster(2));
            tc.verifyEqual(w.Message, "");
            w.step(1);
            tc.verifyEqual(w.Row, min(3, height(R.rows)));
            w.setOrder("time");
            tc.verifyEqual(w.Raster, B.raster(w.Row, Order="time"));
            w.setOrder("group");
            r0 = w.Row;
            B.formEdit("Normalize", "zscore");   % the result normalized again: redrawn, its row kept
            tc.verifyEqual(w.Row, r0);
            tc.verifyEqual(w.Result.normalization.method, "zscore");
            B.formEdit("Normalize", "none");

            % a signal: each epoch's trace, whose group mean is R.data
            setSettings(B, epochMatrixSettings(B.Settings, data="LFP"));
            R2 = B.compute();
            X = B.raster(1);
            tc.verifyEqual(X.rowKind, "channel");
            tc.verifySize(X.data, [height(X.E) numel(R2.t)]);
            tc.verifyEmpty(X.times);
            tc.verifyEmpty(X.counts);
            for g = 1:numel(R2.groupLabels)
                in = X.E.resultGroup == g;
                if ~any(in); continue; end
                m = R2.data(1, :, g);
                tc.verifyEqual(double(mean(X.data(in, :), 1)), m, 'AbsTol', 1e-4 * max(1, max(abs(m))));
            end
            tc.verifyEqual(w.Raster, B.raster(w.Row), 'The window follows the new result.');

            % a result without epochs: said in the window and by the methods
            B.formEdit("KeepEpochs", false);
            B.compute();
            tc.verifyEmpty(w.Raster);
            tc.verifyTrue(contains(w.Message, "keeps no epochs"), w.Message);
            tc.verifyError(@() B.showRasters(), 'epochMatrixRaster:NoEpochs');
            tc.verifyError(@() B.raster(1), 'epochMatrixRaster:NoEpochs');
            tc.verifyError(@() epochMatrixRaster(R, height(R.rows) + 1), 'epochMatrixRaster:BadRow');
            delete(B);
            tc.verifyFalse(isvalid(w) && w.isOpen(), 'It closes with the browser.');
        end

        function forEachCachesAndCancels(tc)
            B = tc.open(Workers=0);   % here: a pool left open by another suite would run FN on copies of B, which cannot cancel
            fn = @(src, info) string(info.name) + ":" + numel(fieldnames(src.events));
            [v, T] = B.forEach(fn, Name="probe");
            tc.verifyEqual(T.status, ["done"; "done"]);
            tc.verifyTrue(startsWith(v{1}, B.Datasets.name(B.Datasets.key == T.key(1)) + ":"), 'FN(src, info) gets the info row.');
            [v2, T2] = B.forEach(fn, Name="probe");
            tc.verifyEqual(T2.status, ["cached"; "cached"]);
            tc.verifyEqual(v2, v);
            [~, T3] = B.forEach(fn, Name="probe", Datasets=tc.Keys(2), Recompute=true);
            tc.verifyEqual(T3.status, "done");
            % a cancel keeps what finished
            stop = @(src) cancelFrom(B);
            tc.verifyError(@() B.forEach(stop, Name="stop"), 'DatasetRuns:NeedId', 'B is a handle: Id is needed.');
            tc.verifyError(@() B.forEach(stop, Name="stop", Id="stop-1"), 'DatasetRuns:Canceled');
            tc.verifyEqual(B.Runs.status("stop", B.Selected, "stop-1"), ["current"; ""]);
            tc.verifyFalse(B.Busy);
            tc.verifyTrue(isfile(B.ResultFile), 'A canceled forEach that added parts writes the file.');
        end

        function progressStrip(tc)
            B = tc.open();
            c = B.Ctl;
            B.progressStart("Histograms", Total=4);
            tc.verifyTrue(B.Busy);
            tc.verifyEqual(c.Cancel.Enable, matlab.lang.OnOffSwitchState(true));
            tc.verifyEqual(c.Compute.Enable, matlab.lang.OnOffSwitchState(false));
            tc.verifyEqual(c.Bar.ColumnWidth, {0, '1x'});
            B.progressStep(2, "Session 2");
            tc.verifyEqual(c.Bar.ColumnWidth, {'500x', '500x'});
            tc.verifyEqual(string(c.ProgMsg.Text), "2/4 Session 2");
            B.progress(0.25, "a quarter");
            tc.verifyEqual(c.Bar.ColumnWidth, {'250x', '750x'});
            tc.verifyTrue(contains(string(c.ProgTime.Text), "elapsed"), c.ProgTime.Text);
            c.Cancel.ButtonPushedFcn(c.Cancel, []);
            tc.verifyTrue(B.CancelRequested);
            tc.verifyError(@() B.checkCancel(), 'EphysDatasetBrowser:Canceled');
            B.progressFinish("Histograms done");
            tc.verifyEqual(c.Bar.ColumnWidth, {'1x', 0});
            tc.verifyTrue(startsWith(string(c.ProgTime.Text), "done in"));
            tc.verifyFalse(B.Busy);
            tc.verifyEqual(c.Cancel.Enable, matlab.lang.OnOffSwitchState(false));
            tc.verifyEqual(c.Compute.Enable, matlab.lang.OnOffSwitchState(true));
            B.progressStart("Again");
            tc.verifyFalse(B.CancelRequested, 'progressStart clears a cancel.');
            B.progressStep(3, "no total");
            tc.verifyEqual(string(c.ProgMsg.Text), "3 no total");
            B.progressFinish("x");
            % hidden: at most a line every 2 s, and one at the finish
            B.progressStart("Loop", Total=50);
            txt = evalc('for i = 1:50, B.progressStep(i, "item"); end, B.progressFinish("Loop done");');
            lines = splitlines(strtrim(string(txt)));
            tc.verifyLessThanOrEqual(numel(lines), 3, txt);
            tc.verifyTrue(contains(lines(1), "Loop: 1/50 item"), txt);
            tc.verifyTrue(contains(lines(end), "Loop done") && contains(lines(end), "done in"), txt);
        end

        function viewManifestOpensViewer(tc)
            B = tc.open();
            cm = B.Ctl.Table.ContextMenu.Children;
            tc.verifyTrue(any(string({cm.Text}) == "Open manifest viewer"), 'The table''s right-click menu opens the viewer.');
            v = B.viewManifest(tc.Keys(2));
            tc.addTeardown(@() delete(v));
            tc.verifyClass(v, 'ManifestViewerApp');
            out = B.Runner.Outputs(B.Runner.index(tc.Keys(2)));
            tc.verifyEqual(string(v.File), string(out.ManifestFile), 'It shows the dataset''s own manifest.');
            tc.verifyEqual(v.Fig.Visible, matlab.lang.OnOffSwitchState.off, 'Hidden with the browser.');
            tc.verifyError(@() B.viewManifest("nope"), 'EphysDatasetBrowser:NoDataset');
        end

        function noteInManifestRecords(tc)
            B = tc.open();
            B.noteInManifest(tc.Keys(1), "NeuroGLM", struct('binMs', 5, 'window', [-0.5 Inf], 'file', ""));
            B.noteInManifest(tc.Keys(1), "kcsd");
            out = B.Runner.Outputs(B.Runner.index(tc.Keys(1)));
            m = EphysDataset.readManifest(out.ManifestFile);
            tc.verifyTrue(isfield(m.custom, 'browser_neuroglm') && isfield(m.custom, 'browser_kcsd'));
            g = m.custom.browser_neuroglm;
            tc.verifyEqual(g.binMs, 5);
            tc.verifyTrue(isfield(g, 'processed') && strlength(string(g.processed)) == 19);
            tc.verifyEqual(string(m.tags(:)).', ["ofc" "pilot"], 'The manifest''s other fields stay.');
            % a second run replaces its field; the other dataset is untouched
            B.noteInManifest(tc.Keys(1), "neuroglm", struct('binMs', 10));
            m = EphysDataset.readManifest(out.ManifestFile);
            tc.verifyEqual(m.custom.browser_neuroglm.binMs, 10);
            tc.verifyFalse(isfield(m.custom.browser_neuroglm, 'window'));
            % the struct, then pairs: a pair wins over the struct's field
            opts = struct('binMs', 20, 'window', [-1 1]);
            B.noteInManifest(tc.Keys(1), "neuroglm", opts, binMs=30, file="x.mat");
            m = EphysDataset.readManifest(out.ManifestFile);
            g = m.custom.browser_neuroglm;
            tc.verifyEqual([g.binMs g.window(:).'], [30 -1 1]);
            tc.verifyEqual(string(g.file), "x.mat");
            tc.verifyError(@() B.noteInManifest(tc.Keys(1), "neuroglm", opts, "binMs"), 'EphysDatasetBrowser:BadValue');
            other = B.Runner.Outputs(B.Runner.index(tc.Keys(2))).ManifestFile;
            m2 = EphysDataset.readManifest(other);
            tc.verifyFalse(isfield(m2, 'custom'));
            % an unknown dataset warns and the rest go on
            tc.verifyWarning(@() B.noteInManifest(["nope" tc.Keys(2)], "kcsd"), 'EphysDatasetBrowser:noteInManifest');
            m2 = EphysDataset.readManifest(other);
            tc.verifyTrue(isfield(m2.custom, 'browser_kcsd'));
        end

        function tagsEditedAndWritten(tc)
            B = tc.open(Settings=tc.Spike);
            k1 = tc.Keys(1); k2 = tc.Keys(2);
            name1 = B.Datasets.name(B.Datasets.key == k1);
            outOf = @(k) B.Runner.Outputs(B.Runner.index(k));
            files = [string(outOf(k1).ManifestFile); string(outOf(k2).ManifestFile)];
            texts = [string(fileread(files(1))); string(fileread(files(2)))];
            tc.addTeardown(@() putTexts(files, texts));   % the shared fixture's tags as they were
            fileTags = @(k) string(TagSet.parse(EphysDataset.readManifest(string(outOf(k).ManifestFile)).tags));
            rowTags = @(k) B.Datasets.tags(B.Datasets.key == k);
            seen = containers.Map();
            B.OnChange = @(~, what) count(seen, what);
            menu = B.Ctl.Table.ContextMenu.Children;
            tc.verifyTrue(all(ismember(["Edit tags..." "Edit tags (ticked)..."], string({menu.Text}))), 'The right-click menu edits tags.');

            % from a script: Add, Remove, Set; only tags and updated change
            m0 = EphysDataset.readManifest(files(2));
            B.setTags(k2, Add="Cohort-3, pilot");
            tc.verifyEqual(fileTags(k2), ["cohort-3" "ofc" "pilot"]);
            tc.verifyEqual(rowTags(k2), "cohort-3;ofc;pilot");
            m = EphysDataset.readManifest(files(2));
            tc.verifyEqual(rmfield(m, {'tags', 'updated'}), rmfield(m0, {'tags', 'updated'}), 'The manifest''s other fields stay.');
            tc.verifyTrue(isKey(seen, 'tags'), 'OnChange gets "tags".');
            B.setTags([k1 k2], Remove="pilot");
            tc.verifyEqual(fileTags(k1), "ofc");
            tc.verifyEqual(fileTags(k2), ["cohort-3" "ofc"]);
            txt = string(fileread(files(2)));
            B.setTags(k2, Add="OFC");
            tc.verifyEqual(string(fileread(files(2))), txt, 'An unchanged set is not written (its stamp stays).');
            B.setTags(k1, Set="");
            tc.verifyEmpty(fileTags(k1));
            tc.verifyEqual(rowTags(k1), "");
            B.setFilter(Tags="cohort-3");
            tc.verifyEqual(B.Shown, k2, 'The filter follows at once.');
            tc.verifyTrue(ismember("cohort-3", string(B.Ctl.Tags.Items)), 'The tag filter lists the new tag.');
            B.clearFilter();
            tc.verifyError(@() B.setTags(k2, Add="bad tag!"), 'TagSet:Invalid');
            tc.verifyError(@() B.setTags([k1 k2], Add="t" + compose("%02d", 1:11)), 'TagSet:TooMany');
            tc.verifyEmpty(fileTags(k1), 'Nothing is written unless every set fits.');
            tc.verifyError(@() B.setTags(k2), 'EphysDatasetBrowser:BadValue');
            tc.verifyError(@() B.setTags("nope", Add="x"), 'EphysDatasetBrowser:UnknownDataset');

            % a source loaded already, and the result's rows, carry the new tags
            B.source(k2);
            B.setTags(k2, Add="loaded");
            tc.verifyEqual(string(B.source(k2).tags), ["cohort-3" "loaded" "ofc"], 'A loaded source''s tags follow.');
            R = B.compute();
            tc.verifyTrue(all(R.rows.Tags(R.rows.Dataset == k2) == "cohort-3;loaded;ofc"), 'Compute takes the new tags.');

            % the dialog: a Tags cell is that dataset alone
            T = B.Ctl.Table.Data;
            col = find(string(T.Properties.VariableNames) == "Tags");
            click = @(row, c) B.Ctl.Table.ClickedFcn(B.Ctl.Table, struct('InteractionInformation', struct('Row', row, 'Column', c)));
            click(find(T.Key == k1), col - 1);
            tc.verifyEmpty(B.TagWindow, 'A click on another column opens no dialog.');
            click(find(T.Key == k1), col);
            dlg = B.TagWindow;
            tc.verifyClass(dlg, 'TagDialog');
            tc.verifyEqual(dlg.Mode, "set");
            tc.verifyEqual(dlg.Fig.Visible, matlab.lang.OnOffSwitchState.off, 'Hidden with the browser.');
            tc.verifyEqual(B.editTags(k2), dlg, 'With the dialog open, that one is returned.');
            dlg.addTyped("Pilot, draft");
            dlg.ok();
            tc.verifyEqual(fileTags(k1), ["draft" "pilot"]);
            tc.verifyEqual(B.Ctl.Table.Data.Tags(B.Ctl.Table.Data.Key == k1), "draft, pilot");
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Tagged " + name1 + ": draft, pilot."), B.Ctl.Status.Text);
            tc.verifyEmpty(B.TagWindow);
            % the rows selected: tags added to both
            B.Ctl.Table.Selection = [1 2; 2 2];
            dlg = B.editTags();
            tc.verifyEqual(dlg.Mode, "add", 'Two rows selected: bulk mode.');
            dlg.addTyped("shared");
            dlg.ok();
            tc.verifyEqual(fileTags(k1), ["draft" "pilot" "shared"]);
            tc.verifyEqual(fileTags(k2), ["cohort-3" "loaded" "ofc" "shared"]);
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Tagged 2 datasets: added shared."), B.Ctl.Status.Text);
            % the ticked datasets, from the menu
            item = menu(string({menu.Text}) == "Edit tags (ticked)...");
            B.untickAll();
            item.MenuSelectedFcn(item, []);
            tc.verifyEmpty(B.TagWindow);
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Tick at least one dataset to tag."), B.Ctl.Status.Text);
            B.tick(k2, true);
            item.MenuSelectedFcn(item, []);
            dlg = B.TagWindow;
            tc.verifyEqual(dlg.Mode, "set", 'One dataset ticked: its set.');
            tc.verifyEqual(dlg.Pending, {'cohort-3', 'loaded', 'ofc', 'shared'});
            dlg.cancel();
            tc.verifyEmpty(B.TagWindow);
            tc.verifyEqual(fileTags(k2), ["cohort-3" "loaded" "ofc" "shared"], 'Cancel writes nothing.');
            % closing the browser cancels an open dialog
            dlg = B.editTags(k1);
            B.close();
            tc.verifyFalse(isvalid(dlg.Fig));
            tc.verifyEqual(fileTags(k1), ["draft" "pilot" "shared"]);
        end

        function variablesEditedAndWritten(tc)
            B = tc.open(Settings=tc.Spike);
            k1 = tc.Keys(1); k2 = tc.Keys(2);
            name1 = B.Datasets.name(B.Datasets.key == k1);
            outOf = @(k) B.Runner.Outputs(B.Runner.index(k));
            files = [string(outOf(k1).ManifestFile); string(outOf(k2).ManifestFile)];
            texts = [string(fileread(files(1))); string(fileread(files(2)))];
            tc.addTeardown(@() putTexts(files, texts));   % the shared fixture's manifests as they were
            fileVars = @(k) DatasetVariables.values(DatasetVariables.parse(EphysDataset.readManifest(string(outOf(k).ManifestFile)).variables));
            seen = containers.Map();
            B.OnChange = @(~, what) count(seen, what);
            menu = B.Ctl.Table.ContextMenu.Children;
            tc.verifyTrue(all(ismember(["Edit variables..." "Edit variables (ticked)..."], string({menu.Text}))), ...
                'The right-click menu edits variables.');

            % from a script; only variables, variable_history and updated change
            m0 = EphysDataset.readManifest(files(2));
            B.setVariables([k1 k2], Name="probeDepth", Value=1200, Label="Probe Depth", Units="µm");
            tc.verifyEqual(fileVars(k2), struct('probeDepth', 1200));
            m = EphysDataset.readManifest(files(2));
            keep = setdiff(fieldnames(m0), {'variables', 'variable_history', 'updated'});
            tc.verifyEqual(rmfield(m, setdiff(fieldnames(m), keep)), rmfield(m0, setdiff(fieldnames(m0), keep)), ...
                'The manifest''s other fields stay.');
            tc.verifyEqual(B.Datasets.variables(B.Datasets.key == k2), "probeDepth = 1200 µm");
            tc.verifyTrue(isKey(seen, 'variables'), 'OnChange gets "variables".');
            txt = string(fileread(files(2)));
            B.setVariables(k2, Name="probeDepth", Value=1200);
            tc.verifyEqual(string(fileread(files(2))), txt, 'An unchanged value is not written (its stamp stays).');
            B.setVariables(k2, Name="probeDepth", Value=1350);
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "probeDepth updated"), B.Ctl.Status.Text);
            tc.verifyError(@() B.setVariables(k2, Name="bad name", Value=1), 'DatasetVariables:BadName');
            tc.verifyError(@() B.setVariables(k2), 'EphysDatasetBrowser:BadValue');

            % a source loaded already, and the result's rows, carry the latest value
            B.source(k2);
            B.setVariables(k2, Name="probeDepth", Value=1400);
            tc.verifyEqual(B.source(k2).variables, struct('probeDepth', 1400), 'A loaded source''s variables follow.');
            R = B.compute();
            tc.verifyEqual(unique(R.rows.var_probeDepth(R.rows.Dataset == k2)), 1400, 'Compute takes the latest value.');

            % the dialog: a Variables cell is that dataset alone
            T = B.Ctl.Table.Data;
            col = find(string(T.Properties.VariableNames) == "Vars");
            click = @(row, c) B.Ctl.Table.ClickedFcn(B.Ctl.Table, struct('InteractionInformation', struct('Row', row, 'Column', c)));
            click(find(T.Key == k1), col);
            dlg = B.VariableWindow;
            tc.verifyClass(dlg, 'VariableDialog');
            tc.verifyEqual(size(dlg.Cells), [1 1]);
            tc.verifyEqual(dlg.Fig.Visible, matlab.lang.OnOffSwitchState.off, 'Hidden with the browser.');
            tc.verifyEqual(B.editVariables(k2), dlg, 'With the dialog open, that one is returned.');
            dlg.newVariable("Drug Dose");
            dlg.setValue(1, "drugDose", "0.5");
            dlg.ok();
            tc.verifyEqual(fileVars(k1), struct('probeDepth', 1200, 'drugDose', 0.5));
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Variables of " + name1 + ": drugDose created."), B.Ctl.Status.Text);
            tc.verifyEmpty(B.VariableWindow);
            % the rows selected: a grid of both
            B.Ctl.Table.Selection = [1 2; 2 2];
            dlg = B.editVariables();
            tc.verifyEqual(size(dlg.Cells, 1), 2, 'Two rows selected: a row each.');
            dlg.select(1);
            dlg.fillColumn("1500");
            dlg.ok();
            tc.verifyEqual(fileVars(k1).probeDepth, 1500);
            tc.verifyEqual(fileVars(k2).probeDepth, 1500);
            % closing the browser cancels an open dialog
            dlg = B.editVariables(k1);
            B.close();
            tc.verifyFalse(isvalid(dlg.Fig));
        end

        function variablesChangedElsewhereStay(tc)
            % the manifest edited elsewhere (the pipeline app, a script) after the scan: only what is changed here is written
            B = tc.open();
            k = tc.Keys(1);
            f = string(B.Runner.Outputs(B.Runner.index(k)).ManifestFile);
            txt = string(fileread(f));
            tc.addTeardown(@() putTexts(f, txt));   % the shared fixture's manifest as it was
            now0 = @() DatasetVariables.values(DatasetVariables.parse(EphysDataset.readManifest(f).variables));
            B.setVariables(k, Name="probeDepth", Value=1200, Units="µm");
            % the dialog: a variable added elsewhere stays, and shows in the table afterwards
            writeManifestVariables(f, Name="cohort", Value=3);
            dlg = B.editVariables(k);
            dlg.setValue(1, "probeDepth", "1300");
            dlg.ok();
            v = now0();
            tc.verifyEqual(sort(string(fieldnames(v))), ["cohort"; "probeDepth"]);
            tc.verifyEqual([v.probeDepth v.cohort], [1300 3]);
            tc.verifySubstring(B.Datasets.variables(B.Datasets.key == k), "cohort = 3");
            % one taken off elsewhere does not come back
            writeManifestVariables(f, Remove="cohort");
            B.setVariables(k, Name="probeDepth", Value=1400);
            tc.verifyEqual(now0(), struct('probeDepth', 1400));
            % a value given in a script is written, also when it is the one last seen here
            writeManifestVariables(f, Name="probeDepth", Value=1500);
            B.setVariables(k, Name="probeDepth", Value=1400);
            tc.verifyEqual(now0(), struct('probeDepth', 1400));
            % a rename keeps the value changed elsewhere
            writeManifestVariables(f, Name="probeDepth", Value=1600);
            dlg = B.editVariables(k);
            dlg.select(1);
            dlg.setName("tipDepth");
            dlg.ok();
            tc.verifyEqual(now0(), struct('tipDepth', 1600));
            % one changed here and elsewhere: this window's, its value and units together
            writeManifestVariables(f, Name="tipDepth", Value=1.6, Units="mm");
            dlg = B.editVariables(k);
            dlg.setValue(1, "tipDepth", "1700");
            dlg.ok();
            m = EphysDataset.readManifest(f);
            tc.verifyEqual(m.variables.tipDepth.value, 1700);
            tc.verifyEqual(string(m.variables.tipDepth.units), "µm");
        end

        function downsampleDialog(tc)
            S = epochMatrixSettings(tc.Spike, data=["LFP" "MUA"], signal=struct('channels', 1:4));
            B = tc.open(Settings=S);
            c = B.Ctl;
            none = struct('LFP', [], 'MUA', [], 'SPIKE', [], 'AUX', [], 'CSD', []);
            % the button: in the Data row, right of the boxes
            tc.verifyEqual(c.Downsample.Parent, c.Data(end).Parent);
            tc.verifyGreaterThan(c.Downsample.Layout.Column, c.Data(end).Layout.Column);
            tc.verifyEqual(string(c.Downsample.Text), "Downsample...");
            tc.verifySubstring(string(c.Downsample.Tooltip), "every signal keeps its rate on file");
            % it opens the dialog on the settings' rates, with the rates on file of the list's dataset
            c.Downsample.ButtonPushedFcn(c.Downsample, []);
            dlg = B.DownsampleWindow;
            tc.verifyClass(dlg, 'DownsampleDialog');
            tc.verifyEqual(dlg.Fig.Visible, matlab.lang.OnOffSwitchState.off, 'Hidden with the browser.');
            tc.verifyEqual(B.editDownsample(), dlg, 'With the dialog open, that one is returned.');
            src = B.source(B.Selected(1));
            k = find(dlg.Signals == "LFP");
            tc.verifyEqual(string(dlg.Ctl.FileRate(k).Text), src.signalFs.LFP + " Hz");
            tc.verifyEqual(string(dlg.Ctl.Name(k).FontWeight), "bold", 'LFP is ticked.');
            tc.verifySubstring(string(dlg.Ctl.Name(dlg.Signals == "AUX").Text), "not ticked");
            % a bad rate keeps the window open, saying why; the settings stay
            dlg.setRate("LFP", "fast");
            dlg.ok();
            tc.verifyTrue(dlg.isOpen());
            tc.verifySubstring(dlg.ErrorText, "LFP");
            tc.verifyEqual(B.Settings.signal.downsample, none);
            % OK: the rates into the settings, the button amber with them in its tooltip
            dlg.setRate("LFP", 250);
            dlg.setRate("MUA", "500 Hz");
            tc.verifyEqual(string(dlg.Ctl.Note(k).Text), "0–95 Hz", 'The band that passes unchanged: 0.38 x 250 Hz.');
            dlg.ok();
            tc.verifyFalse(isvalid(dlg.Fig));
            tc.verifyEmpty(B.DownsampleWindow);
            tc.verifyEqual(B.Settings.signal.downsample, struct('LFP', 250, 'MUA', 500, 'SPIKE', [], 'AUX', [], 'CSD', []));
            tc.verifyEqual(c.Downsample.BackgroundColor, [1 0.8 0.3]);
            tc.verifySubstring(string(c.Downsample.Tooltip), "LFP 250 Hz, MUA 500 Hz");
            tc.verifySubstring(string(c.Status.Text), "LFP 250 Hz, MUA 500 Hz");
            % Compute and Raw Data at the new rates
            [~, Rs] = B.compute();
            tc.verifyEqual(1 / mean(diff(Rs.LFP.t)), 250, 'RelTol', 1e-9);
            tc.verifyEqual(1 / mean(diff(Rs.MUA.t)), 500, 'RelTol', 1e-9);
            tc.verifySubstring(string(c.Summary.Text), "samples (250 Hz)");
            R0 = epochMatrix(B.Runner, epochMatrixSettings(B.Settings, Kind="LFP"), Datasets=B.Selected, LogFcn=[]);
            tc.verifyEqual(Rs.LFP.data, R0.data);
            D = B.loadSessions();
            tc.verifyEqual(unique([D.signalFs]), [250 500]);
            tc.verifyEqual(unique([D([D.data] == "LFP").signalFsFile]), src.signalFs.LFP);
            % Cancel changes nothing; a new MUA rate keeps the LFP parts
            dlg = B.editDownsample();
            dlg.setRate("MUA", "");
            dlg.cancel();
            tc.verifyEqual(B.Settings.signal.downsample.MUA, 500, 'Cancel changes nothing.');
            dlg = B.editDownsample();
            dlg.setRate("MUA", 1000);
            dlg.ok();
            B.compute();
            L = B.LastRun;
            tc.verifyEqual(L.status(L.kind == "LFP"), repmat("cached", numel(B.Selected), 1), 'The LFP parts reused.');
            tc.verifyEqual(L.status(L.kind == "MUA"), repmat("done", numel(B.Selected), 1));
            % Rates on file: every signal back to its rate on file
            dlg = B.editDownsample();
            dlg.clearRates();
            dlg.ok();
            tc.verifyEqual(B.Settings.signal.downsample, none);
            tc.verifySubstring(string(c.Downsample.Tooltip), "every signal keeps its rate on file");
            % closing the browser cancels an open dialog
            dlg = B.editDownsample();
            B.close();
            tc.verifyFalse(isvalid(dlg.Fig));
        end

        function computeOnTheStrip(tc)
            B = tc.open(Settings=tc.Spike, Workers=0);   % here, one dataset after the other, whatever pool another suite left open
            seen = containers.Map();
            B.ProgressHook = @(b, f, m) cancelAtSecond(b, f, seen);
            tc.verifyError(@() B.compute(), 'epochMatrix:Canceled');
            tc.verifyEqual(seen('busy'), [true true true true], 'Busy, Compute and the table off, Cancel on, while computing.');
            [~, ID] = epochMatrixSettings(tc.Spike);
            tc.verifyEqual(B.Runs.status("epochMatrix/units", B.Selected, ID), ["current"; ""], 'The finished part is kept.');
            tc.verifyFalse(B.Busy);
            c = B.Ctl;
            tc.verifyEqual([string(c.Compute.Enable) string(c.Table.Enable) string(c.Data(1).Enable) string(c.Cancel.Enable)], ["on" "on" "on" "off"]);
            tc.verifyEqual(c.Merge.Enable, matlab.lang.OnOffSwitchState(false), 'The blocks come back as Data says.');
            tc.verifyTrue(isfile(B.ResultFile));
            B.ProgressHook = [];
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "done"]);
            % the Compute button's error goes to the status line
            B.untickAll();
            c.Compute.ButtonPushedFcn(c.Compute, []);
            tc.verifyTrue(contains(string(c.Status.Text), "Tick at least one"), c.Status.Text);
        end

        function rootTypedWrongChangesNothing(tc)
            other = tc.copyOfRoot();
            f = string(fullfile(tc.Root, "EphysDatasetBrowser_results.mat"));   % the default result file: it follows the root
            tc.addTeardown(@() delete(f));
            B = EphysDatasetBrowser(tc.Root, Visible=false, Settings=tc.Spike);
            tc.addTeardown(@() delete(B));
            B.Selected = tc.Keys(2);
            B.loadSessions(TrialsOnly=true);
            R = B.compute();
            % a root that is not there: refused, and what is listed stays
            typed = tc.Root + "_typo";
            B.Ctl.Root.Value = char(typed);
            B.Ctl.Scan.ButtonPushedFcn(B.Ctl.Scan, []);
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Cannot scan"), B.Ctl.Status.Text);
            tc.verifyError(@() B.scan(Root=typed), 'EphysDatasetBrowser:NoRoot');
            tc.verifyEqual(B.Root, tc.Root);
            tc.verifyEqual(B.ResultFile, f);
            tc.verifyEqual(sort(B.Datasets.key), sort(tc.Keys), 'The datasets stay listed.');
            tc.verifyNotEmpty(B.Result, 'The result stays.');
            tc.verifyNumElements(B.Sessions, 1, 'The sessions stay.');
            tc.verifyEqual(B.Selected, tc.Keys(2), 'The ticks stay.');
            % the same root with a separator after it is not another root
            B.scan(Root=tc.Root + filesep);
            tc.verifyEqual(B.Root, tc.Root);
            tc.verifyNumElements(B.Sessions, 1);
            tc.verifyNotEmpty(B.Result);
            tc.verifyEqual(B.Result.data, R.data);
            % another root: ticks made since the last save go to the old root's file first
            B.Selected = tc.Keys(1);
            B.scan(Root=other);
            tc.verifyEqual(B.Root, other);
            tc.verifyEmpty(B.Result);
            L = load(f, 'browser');
            tc.verifyEqual(L.browser.root, tc.Root);
            tc.verifyEqual(L.browser.ticked, tc.Keys(1), 'The ticks were saved.');
        end

        function scanTakesTheNewRootsPattern(tc)
            other = tc.copyOfRoot();
            pattern = "{SubjectID}_*_{Time:HHmmss}";
            B0 = EphysDatasetBrowser(other, Visible=false, Scan=false, NamePattern=pattern);
            tc.addTeardown(@() delete(B0));
            tc.verifyTrue(B0.save(), 'The other root''s result file, with its pattern.');
            f = string(fullfile(tc.Root, "EphysDatasetBrowser_results.mat"));
            tc.addTeardown(@() delete(f));
            B = EphysDatasetBrowser(tc.Root, Visible=false, NamePattern=EphysDataset.DefaultNamePattern);
            tc.addTeardown(@() delete(B));
            c = B.Ctl;
            % the Pattern field left as it was: the new root's saved pattern is used
            c.Root.Value = char(other);
            c.Scan.ButtonPushedFcn(c.Scan, []);
            tc.verifyEqual(B.Root, other);
            tc.verifyEqual(B.NamePattern, pattern);
            tc.verifyEqual(string(c.Pattern.Value), pattern);
            tc.verifyEqual(string(B.Runner.Config.Source.NamePattern), pattern, 'Subject and date are read with it.');
            % a pattern typed with the root wins over the saved one
            typed = "{SubjectID}_{Date:yyMMdd}_*";
            c.Root.Value = char(tc.Root);
            c.Pattern.Value = char(typed);
            c.Scan.ButtonPushedFcn(c.Scan, []);
            tc.verifyEqual(B.Root, tc.Root);
            tc.verifyEqual(B.NamePattern, typed);
            % so does one given in a script
            B.scan(Root=other, NamePattern=typed);
            tc.verifyEqual(B.NamePattern, typed);
        end

        function changedOutputsReadOld(tc)
            B = tc.open(Settings=tc.Spike);
            B.compute();
            k = tc.Keys(1);
            tc.verifyTrue(all(B.Datasets.stamp ~= ""), 'The scan keeps each dataset''s stamp.');
            f = string(B.Runner.Outputs(B.Runner.index(k)).ManifestFile);
            tc.assumeTrue(isfile(f), 'The fixture''s dataset has no manifest.');
            tc.verifyTrue(contains(B.Datasets.stamp(B.Datasets.key == k), "manifest "), 'The manifest is stamped.');
            jf = java.io.File(char(f));
            t0 = jf.lastModified();
            tc.addTeardown(@() java.io.File(char(f)).setLastModified(t0));   % the shared fixture as it was
            jf.setLastModified(t0 - 120 * 1000);
            T = B.Table;
            tc.verifyTrue(all(startsWith(T.Cached, "✓")), 'The stamps are the last scan''s.');
            tc.verifyTrue(B.ResultCurrent);
            B.scan();
            T = B.Table;
            tc.verifyEqual(T.Cached(T.Key == k), "old");
            tc.verifyTrue(all(startsWith(T.Cached(T.Key ~= k), "✓")), 'The other dataset is still cached.');
            tc.verifyFalse(B.ResultCurrent, 'The result is of the outputs before.');
            tc.verifyTrue(startsWith(B.Ctl.Summary.Text, "Out of date: outputs changed"), B.Ctl.Summary.Text);
            % the same for the result restored from its file (saved by the compute, before the change)
            B2 = tc.open(ResultFile=B.ResultFile, Scan=false);
            tc.verifyTrue(B2.ResultCurrent, 'Not scanned: nothing known to have changed.');
            B2.scan();
            tc.verifyFalse(B2.ResultCurrent);
            tc.verifyTrue(startsWith(B2.Ctl.Summary.Text, "Out of date: outputs changed"), B2.Ctl.Summary.Text);
            B.compute();
            tc.verifyTrue(B.ResultCurrent, 'Computed again from the new outputs.');
            L = B.Runs.Last;
            tc.verifyEqual(L.status(L.key == k), "done");
            tc.verifyTrue(all(L.status(L.key ~= k) == "cached"));
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")));
        end

        function forgetTickedNoneKeepsCache(tc)
            B = tc.open(Settings=tc.Spike);
            B.compute();
            n = numel(B.Runs.Entries);
            tc.verifyEqual(n, numel(tc.Keys));
            B.untickAll();
            B.forgetTicked();
            tc.verifyEqual(numel(B.Runs.Entries), n, 'Nothing ticked: nothing forgotten.');
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Nothing is ticked"), B.Ctl.Status.Text);
            B.Selected = tc.Keys(1);
            B.forgetTicked();
            tc.verifyEqual(numel(B.Runs.Entries), n - 1);
            T = B.Table;
            tc.verifyEqual(T.Cached(T.Key == tc.Keys(1)), "");
        end

        function cachingKeepsLoadedData(tc)
            S1 = epochMatrixSettings(tc.Spike, data="detected");
            B = tc.open(Settings=S1);
            want = struct('Results', true, 'Earlier', true, 'SaveResults', true, 'Spikes', true, 'Signals', true, ...
                'LimitGB', B.Caching.LimitGB, 'Compute', true, 'RawData', false, 'Scripts', true, 'Here', true);
            tc.verifyEqual(B.Caching, want, 'Everything is kept by default, but what Raw Data loads.');
            tc.verifyEqual(B.Runs.MaxIds, EphysDatasetBrowser.EarlierSettings);
            R1 = B.compute();
            tc.verifyEqual(sort(B.LoadedData.Keys), sort(tc.Keys), 'Compute keeps each dataset''s data.');
            tc.verifyGreaterThan(B.LoadedData.TotalMB, 0);
            % the spikes files away: another window and trial selection are computed from memory
            for k = reshape(tc.Keys, 1, [])
                f = string(B.Runner.Outputs(B.Runner.index(k)).SpikesFile);
                movefile(f, f + ".away");
                tc.addTeardown(@() moveBack(f));   % the shared fixture as it was
            end
            S2 = epochMatrixSettings(S1, window=epochWindow(pre=-0.1, post=0.3), ...
                selection=trialSelection(groupBy="Depth", groupOrder="ascending"));
            B.Settings = S2;
            R2 = B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["done"; "done"], 'Computed again, from memory (the files are away).');
            tc.verifyTrue(R2.t(1) > -0.1 && R2.t(end) < 0.3, 'The new window.');
            % back to the first settings: their results were kept (Earlier)
            B.Settings = S1;
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")), 'The first settings'' results are still kept.');
            R1b = B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "cached"]);
            tc.verifyEqual(R1b.data, R1.data);
            % Reuse computed results off: computed again (from memory)
            B.Caching = struct('Results', false);
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["done"; "done"]);
            B.Caching = struct('Results', true);
            % Earlier off: one settings' results per dataset
            B.Caching = struct('Earlier', false);
            tc.verifyEqual(B.Runs.MaxIds, 1);
            tc.verifyEqual(numel(B.Runs.Entries), numel(tc.Keys));
            B.Settings = S2;
            tc.verifyTrue(all(B.Table.Cached == "old"));
            % a new scan keeps the loaded data and the sources of the unchanged datasets
            for k = reshape(tc.Keys, 1, [])   % (the scan lists the files: put them back first)
                moveBack(string(B.Runner.Outputs(B.Runner.index(k)).SpikesFile));
            end
            n = B.LoadedData.Count;
            B.scan();
            tc.verifyEqual(B.LoadedData.Count, n, 'The scan keeps the loaded data.');
            tc.verifyEqual(B.Runner.Sources.Count, uint64(numel(tc.Keys)), 'And the sources.');
            for i = 1:B.LoadedData.Count
                h = B.LoadedData.Held(i);
                tc.verifyTrue(h.outputs == B.Runner.Outputs(B.Runner.index(h.key)), 'Held by the new scan''s outputs.');
            end
            % Spikes off drops them from what is held; Compute off keeps nothing new
            B.Caching = struct('Spikes', false);
            for k = reshape(tc.Keys, 1, [])
                tc.verifyEqual(B.Runner.Outputs(B.Runner.index(k)).cacheBytes(DatasetCache.SpikeKinds), 0);
            end
            B.Caching = struct('Spikes', true, 'Compute', false);
            B.clearLoadedData();
            tc.verifyEqual(B.LoadedData.Count, 0);
            tc.verifyTrue(contains(string(B.Ctl.Status.Text), "Freed the loaded data"), B.Ctl.Status.Text);
            B.compute();
            tc.verifyEqual(B.LoadedData.Count, 0, 'Compute off: nothing kept.');
            % the memory limit: a dataset larger than it is not kept
            B.Caching = struct('Compute', true, 'LimitGB', 1e-9);
            B.Settings = S1;
            B.forget();
            B.compute();
            tc.verifyEqual(B.LoadedData.Count, 0, 'Nothing fits 1 byte.');
            % Raw Data keeps what it loads only when asked
            B.Caching = struct('LimitGB', 4, 'RawData', false);
            B.loadSessions();
            tc.verifyEqual(B.LoadedData.Count, 0);
            B.Caching = struct('RawData', true);
            B.loadSessions();
            tc.verifyEqual(B.LoadedData.Count, numel(tc.Keys));
            % the result file without the results
            B.Caching = struct('SaveResults', false);
            tc.verifyTrue(B.save());
            L = load(B.ResultFile, 'runs');
            tc.verifyEmpty(L.runs.entries, 'SaveResults off: no part in the file.');
            % the menu: its checks follow Caching, a click toggles one
            m = findobj(B.Fig, 'Type', 'uimenu', 'Tag', 'CacheEarlier');
            tc.verifyEqual(string(m.Checked), "off");
            m.MenuSelectedFcn(m, []);
            tc.verifyTrue(B.Caching.Earlier);
            tc.verifyEqual(string(m.Checked), "on");
            g = findobj(B.Fig, 'Type', 'uimenu', 'Tag', 'CacheLimit8');
            g.MenuSelectedFcn(g, []);
            tc.verifyEqual(B.Caching.LimitGB, 8);
            tc.verifyEqual(string(g.Checked), "on");
            used = findobj(B.Fig, 'Type', 'uimenu', '-regexp', 'Text', '^Loaded: ');
            tc.verifyTrue(contains(string(used.Text), B.LoadedData.summary()), used.Text);
            tc.verifyError(@() setCaching(B, struct('Nope', true)), 'EphysDatasetBrowser:BadValue');
            tc.verifyError(@() setCaching(B, struct('LimitGB', -1)), 'EphysDatasetBrowser:BadValue');
            % the preference; closing frees the data
            B.close();
            tc.verifyEqual(B.LoadedData.Count, 0, 'Closing the window frees the loaded data.');
            B2 = tc.open(Scan=false);
            c = B2.Caching;
            tc.verifyTrue(c.RawData && ~c.SaveResults && c.LimitGB == 8, 'Caching comes back from the preferences.');
            B2.Caching = want;   % the shared preferences as they were
            B2.close();
        end

        function checkCancelEndsScriptRun(tc)
            B = tc.open();
            c = B.Ctl;
            B.progressStart("Loop", Total=4);
            B.progressStep(1, "one");
            c.Cancel.ButtonPushedFcn(c.Cancel, []);
            tc.verifyTrue(B.Busy, 'Cancel only asks; the loop stops at its check.');
            tc.verifyError(@() B.checkCancel(), 'EphysDatasetBrowser:Canceled');
            tc.verifyFalse(B.Busy);
            tc.verifyEqual(string(c.ProgMsg.Text), "Canceled");
            tc.verifyEqual(c.Bar.ColumnWidth, {'250x', '750x'}, 'The bar is left as it was.');
            tc.verifyEqual([string(c.Compute.Enable) string(c.Table.Enable) string(c.Data(1).Enable) string(c.Cancel.Enable)], ...
                ["on" "on" "on" "off"]);
            tc.verifyError(@() B.checkCancel(), 'EphysDatasetBrowser:Canceled', 'Later checks still stop the loop.');
            tc.verifyFalse(B.Busy);
        end

        function secondCancelEndsOpenScriptRun(tc)
            B = tc.open();
            c = B.Ctl;
            B.progressStart("Script", Total=2);
            B.progressStep(1, "first");
            % the script stops on an error here: nothing ends its run
            c.Cancel.ButtonPushedFcn(c.Cancel, []);
            tc.verifyTrue(B.Busy);
            tc.verifyTrue(B.CancelRequested);
            c.Cancel.ButtonPushedFcn(c.Cancel, []);
            tc.verifyFalse(B.Busy, 'A second Cancel ends a script''s open run.');
            tc.verifyEqual(string(c.ProgMsg.Text), "Canceled");
            tc.verifyEqual(c.Bar.ColumnWidth, {'500x', '500x'});
            tc.verifyEqual([string(c.Compute.Enable) string(c.Cancel.Enable)], ["on" "off"]);
            % the browser's own compute is not ended early by a second Cancel
            B.Settings = tc.Spike;
            seen = containers.Map();
            B.ProgressHook = @(b, f, m) cancelTwice(b, f, seen);
            tc.verifyError(@() B.compute(), 'epochMatrix:Canceled');
            tc.verifyTrue(seen('busy'), 'Compute stays Busy until it stops itself.');
            tc.verifyFalse(B.Busy);
            tc.verifyTrue(startsWith(string(c.ProgMsg.Text), "Canceled: "), c.ProgMsg.Text);
            B.ProgressHook = [];
        end

        function waitAndDone(tc)
            B = tc.open();
            t0 = tic;
            B.wait();
            tc.verifyLessThan(toc(t0), 2, 'Hidden: wait returns at once.');
            V = tc.open(Visible=true);
            seen = containers.Map();
            V.OnChange = @(~, what) count(seen, what);
            t = timer('StartDelay', 1, 'TimerFcn', @(~, ~) V.done());
            tc.addTeardown(@() delete(t));
            start(t);
            t0 = tic;
            V.wait(Timeout=60);
            tc.verifyLessThan(toc(t0), 30, 'Done ends the wait.');
            tc.verifyTrue(seen.isKey('done'));
            tc.verifyTrue(isvalid(V.Fig), 'Done keeps the window.');
            % the Compute button ends the wait once the result is there
            W = tc.open(Visible=true, Settings=tc.Spike, Workers=0);
            t2 = timer('StartDelay', 1, 'TimerFcn', @(~, ~) W.Ctl.Compute.ButtonPushedFcn(W.Ctl.Compute, []));
            tc.addTeardown(@() delete(t2));
            start(t2);
            t0 = tic;
            W.wait(Timeout=120);
            tc.verifyLessThan(toc(t0), 110, 'Compute ends the wait.');
            tc.verifyNotEmpty(W.Result, 'The result is there when wait returns.');
            tc.verifyTrue(isvalid(W.Fig), 'Compute keeps the window.');
        end

        function openFindsTheOpenWindow(tc)
            H = tc.open();
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            file = fullfile(tmp.Folder, "results.mat");
            B = EphysDatasetBrowser.open(tc.Root, ResultFile=file, Visible=true);
            tc.addTeardown(@() delete(B));
            tc.verifyNotSameHandle(B, H, 'A hidden browser is never returned.');
            tc.verifyEqual(string(B.Fig.Visible), "on");
            tc.verifySameHandle(EphysDatasetBrowser.open(tc.Root + filesep), B, 'The window open on the root (a trailing separator ignored).');
            if ispc
                tc.verifySameHandle(EphysDatasetBrowser.open(upper(tc.Root)), B, 'Case is ignored on Windows.');
            end
            tc.verifySameHandle(EphysDatasetBrowser.open(""), B, 'No root: any open window.');
            other = EphysDatasetBrowser.open(string(tmp.Folder), Visible=false, Scan=false);
            tc.addTeardown(@() delete(other));
            tc.verifyNotSameHandle(other, B, 'Another root: a new browser.');
            B.Fig.CloseRequestFcn(B.Fig, []);
            C = EphysDatasetBrowser.open(tc.Root, ResultFile=file, Visible=false, Scan=false);
            tc.addTeardown(@() delete(C));
            tc.verifyNotSameHandle(C, B, 'A closed window is not returned.');
        end

        function closingKeepsTheObject(tc)
            B = tc.open(Settings=tc.Spike);
            seen = containers.Map();
            B.OnChange = @(~, what) count(seen, what);
            R = B.compute();
            B.Fig.CloseRequestFcn(B.Fig, []);
            tc.verifyTrue(isvalid(B));
            tc.verifyFalse(isvalid(B.Fig));
            tc.verifyTrue(seen.isKey('closed'));
            tc.verifyEqual(B.Result, R);
            R2 = B.compute();
            tc.verifyEqual(R2.data, R.data);
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "cached"]);
            B.setFilter(Tags="pilot");   % refreshes skip the closed window
            tc.verifyEqual(B.Shown, tc.Keys(1));
            txt = evalc('B.progressStart("After"); B.progress(0.5, "half"); B.progressFinish("over");');
            tc.verifyTrue(contains(txt, "After: half") && contains(txt, "over"), txt);
            tc.verifyTrue(AppPrefs.ispref("EphysDatasetBrowser", "Root"));
            tc.verifyEqual(string(AppPrefs.getpref("EphysDatasetBrowser", "Root")), tc.Root);
            tc.verifyTrue(AppPrefs.ispref("EphysDatasetBrowser", "Position"));
        end

        function workersPreference(tc)
            B = tc.open(Scan=false, Workers=3);
            tc.verifyEqual(B.Workers, 3);
            tc.verifyEqual(B.Ctl.Workers.Value, 3, 'The Workers field shows the option.');
            B.Ctl.Workers.Value = 2;
            B.Ctl.Workers.ValueChangedFcn(B.Ctl.Workers, []);
            tc.verifyEqual(B.Workers, 2, 'The Workers field sets Workers.');
            B.close();
            tc.verifyEqual(AppPrefs.getpref("EphysDatasetBrowser", "Workers"), 2);
            B2 = tc.open(Scan=false);
            want = 2;
            pool = gcp('nocreate');
            if isa(pool, 'parallel.ProcessPool'); want = pool.NumWorkers; end
            tc.verifyEqual(B2.Workers, want, 'Workers comes back from the preferences, or is the open process pool''s size.');
            B2.Workers = 0;
            B2.close();
        end
    end

    methods (Test)
        function namesBeforeTheRename(tc)
            % the preferences of the group DatasetBrowser carry over until the new group is saved;
            % the class's other tests share the preferences: the new group is set aside, then restored
            saved = AppPrefs.getpref("EphysDatasetBrowser");
            AppPrefs.rmpref("EphysDatasetBrowser");
            tc.addTeardown(@() restorePrefGroup("EphysDatasetBrowser", saved));
            tc.addTeardown(@() AppPrefs.rmpref("DatasetBrowser"));
            old =string(fullfile(fileparts(which('EphysDatasetBrowser')), "browser_scripts", "S_DatasetBrowserToChronux.m"));
            AppPrefs.setpref("DatasetBrowser", "OnTop", true);
            AppPrefs.setpref("DatasetBrowser", "Script", char(old));
            B = tc.open(Scan=false);
            tc.verifyTrue(B.OnTop, 'OnTop comes from the group of the old name.');
            tc.verifyEqual(lower(B.Script), lower(strrep(old, "S_DatasetBrowser", "S_EphysDatasetBrowser")), ...
                'A bundled script saved under its old name is picked under its new one.');
            B.OnTop = false;
            B.close();
            tc.verifyFalse(logical(AppPrefs.getpref("EphysDatasetBrowser", "OnTop")));
            B2 = tc.open(Scan=false);
            tc.verifyFalse(B2.OnTop, 'Once saved, the new group is read, not the old one.');
            % a root with only the result file of the old name keeps using it
            legacy = string(fullfile(tc.Root, "DatasetBrowser_results.mat"));
            tc.addTeardown(@() delete(legacy));
            B3 = tc.open(Settings=tc.Spike, ResultFile=legacy);
            R = B3.compute();
            B3.close();   % saves the result file
            B4 = EphysDatasetBrowser(tc.Root, Visible=false, Scan=false);
            tc.addTeardown(@() delete(B4));
            tc.verifyEqual(B4.ResultFile, legacy);
            tc.verifyEqual(B4.Result.data, R.data, 'The result comes back from the file of the old name.');
        end

        function keepOnTop(tc)
            B = tc.open(Scan=false);
            tc.verifyFalse(B.OnTop);
            tc.verifyEqual(string(B.Fig.WindowStyle), "normal");
            B.Ctl.OnTop.Value = true;
            B.Ctl.OnTop.ValueChangedFcn(B.Ctl.OnTop, []);
            tc.verifyTrue(B.OnTop, 'The checkbox sets OnTop.');
            tc.verifyEqual(string(B.Fig.WindowStyle), "alwaysontop");
            B.close();
            tc.verifyTrue(logical(AppPrefs.getpref("EphysDatasetBrowser", "OnTop")));
            B2 = tc.open(Scan=false);
            tc.verifyTrue(B2.OnTop, 'OnTop comes back from the preferences.');
            tc.verifyTrue(B2.Ctl.OnTop.Value);
            tc.verifyEqual(string(B2.Fig.WindowStyle), "alwaysontop");
            B2.OnTop = false;
            tc.verifyEqual(string(B2.Fig.WindowStyle), "normal");
            tc.verifyFalse(B2.Ctl.OnTop.Value);
            B2.close();
        end

        function postProcessingScript(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            good = fullfile(string(tmp.Folder), "S_postTest.m");
            bad = fullfile(string(tmp.Folder), "S_postBad.m");
            writelines(["if ~exist('postRuns', 'var'), postRuns = 0; end" "postRuns = postRuns + 1;" ...
                "postSize = size(B.Result.data);"], good);
            writelines(["postX = 1;" "error('Post:Bad', 'broken');"], bad);
            before = evalin('base', 'who');
            tc.addTeardown(@() clearBaseExcept(before));
            B = tc.open(Settings=tc.Spike);
            folder = fullfile(fileparts(which('EphysDatasetBrowser')), 'browser_scripts');
            d = dir(fullfile(folder, '*.m'));
            shipped = reshape(string({d.folder}) + filesep + string({d.name}), [], 1);
            tc.verifyEqual(B.Scripts(1:numel(shipped)), shipped, 'Every script of analysis\browser_scripts is listed, first.');
            bundled = endsWith(B.Scripts, "S_EphysDatasetBrowserBasicOutput.m");
            tc.verifyEqual(B.Script, B.Scripts(1));
            tc.verifyEqual(string(B.Ctl.ScriptRemove.Enable), "off", 'A shipped script cannot be taken off.');
            tc.verifyError(@() B.removeScript(), 'EphysDatasetBrowser:BundledScript');
            tc.verifyFalse(B.ScriptAfterCompute);
            tc.verifyEqual(string(B.Ctl.ScriptRun.Enable), "off", 'Run now is off before a result.');

            B.addScript(good);
            tc.verifyTrue(endsWith(B.Script, "S_postTest.m"));
            tc.verifyEqual(B.Script, B.Scripts(end));
            tc.verifyEqual(string(B.Ctl.ScriptList.Value), B.Script, 'The drop-down shows the script added.');
            tc.verifyEqual(string(B.Ctl.ScriptRemove.Enable), "on", 'A script added can be taken off.');
            R = B.compute();
            tc.verifyFalse(evalin('base', 'exist(''postSize'', ''var'') == 1'), 'compute alone runs no script.');
            tc.verifyEqual(string(B.Ctl.ScriptRun.Enable), "on");

            B.Ctl.ScriptAfter.Value = true;
            B.Ctl.ScriptAfter.ValueChangedFcn(B.Ctl.ScriptAfter, []);
            tc.verifyTrue(B.ScriptAfterCompute, 'The box sets ScriptAfterCompute.');
            B.Ctl.Compute.ButtonPushedFcn(B.Ctl.Compute, []);
            tc.verifyEqual(evalin('base', 'postSize'), size(R.data), 'Compute ran the script in the base workspace.');
            tc.verifyEqual(evalin('base', 'postRuns'), 1);
            tc.verifyTrue(evalin('base', 'B') == B, 'The script sees this browser as B.');
            tc.verifyTrue(contains(B.Ctl.Status.Text, "S_postTest ran"), B.Ctl.Status.Text);
            B.Ctl.ScriptRun.ButtonPushedFcn(B.Ctl.ScriptRun, []);
            tc.verifyEqual(evalin('base', 'postRuns'), 2, 'Run now runs it again.');

            B.Script = bad;
            tc.verifyError(@() B.runScript(), 'EphysDatasetBrowser:ScriptFailed');
            try
                B.runScript();
            catch ME
                tc.verifySubstring(ME.message, "S_postBad failed at line 2: broken");
            end
            B.Ctl.ScriptRun.ButtonPushedFcn(B.Ctl.ScriptRun, []);
            tc.verifySubstring(string(B.Ctl.Status.Text), "S_postBad failed");
            n = numel(B.Scripts);
            B.removeScript();
            tc.verifyEqual(numel(B.Scripts), n - 1);
            tc.verifyFalse(any(endsWith(B.Scripts, "S_postBad.m")));
            tc.verifyTrue(isfile(bad), 'Removing a script keeps its file.');
            tc.verifyTrue(endsWith(B.Script, "S_postTest.m"), 'The next one listed is picked.');

            B.Script = B.Scripts(find(bundled, 1));
            evalc('B.runScript()');
            tc.verifyEqual(evalin('base', 'size(R.data)'), size(R.data), 'The bundled script runs on the result.');
            tc.verifyTrue(evalin('base', 'exist(''data_'', ''var'') == 1'));

            B.close();
            tc.verifyEqual(string(AppPrefs.getpref("EphysDatasetBrowser", "Scripts")), B.Scripts(numel(shipped)+1:end), ...
                'The preference keeps only the scripts added.');
            B2 = tc.open(Scan=false);
            tc.verifyEqual(B2.Scripts, B.Scripts, 'The shipped scripts, then the added ones from the preferences.');
            tc.verifyEqual(B2.Script, B.Script);
            tc.verifyTrue(B2.ScriptAfterCompute);
            B2.ScriptAfterCompute = false;
            B2.close();
        end
    end

    methods (Test, TestTags = {'Slow'})
        function computeOnWorkersEqualsHere(tc)
            tc.assumeTrue(~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox'), ...
                'No Parallel Computing Toolbox.');
            B = tc.open(Settings=tc.Spike, Workers=2);
            R = B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["done"; "done"]);
            R0 = epochMatrix(B.Runner, tc.Spike, Datasets=B.Selected, LogFcn=[]);
            tc.verifyEqual(R.data, R0.data);
            tc.verifyEqual(R.rows, R0.rows);
            tc.verifyEqual(R.groupLabels, R0.groupLabels);
            tc.verifyTrue(all(startsWith(B.Table.Cached, "✓")), 'The Cached column.');
            B.compute();
            tc.verifyEqual(B.Runs.Last.status, ["cached"; "cached"]);
            [v, T] = B.forEach(@(src) src.name, Name="names", Workers=2);
            tc.verifyEqual(T.status, ["done"; "done"]);
            v0 = B.forEach(@(src) src.name, Name="names here", Workers=0);
            tc.verifyEqual(v, v0);
        end
    end
end


function G = verifyGroupCounts(tc, w, src, S)
%verifyGroupCounts  The Epochs per group window shows SRC cut by the settings S: epochTable's groups, epochs and trials.
[E, G] = epochTable(src, S.ref, Window=S.window, Selection=S.selection);
tc.verifyEqual(w.Heading, string(src.name));
tc.verifyEqual(w.Message, "");
tc.verifyEqual(w.Summary, EpochGroupCounts.summary(src, E, G));
K = w.Counts;
tc.verifyEqual(K.Group, G.label);
tc.verifyEqual(K.Epochs, G.n);
tc.verifyEqual(K.Trials, G.nTrials);
tc.verifyEqual(sum(K.Epochs), height(E));
counts = findall(w.Fig, 'Tag', 'epochCount');
tc.verifyEqual(sort(reshape(str2double(strtrim(string({counts.String}))), [], 1)), sort(G.n), ...
    'A count on top of each bar.');
end


function R = runScript(file)
%runScript  Run an exported script in this function's workspace (no browser, no base variables); its R.
run(file);
end


function [R, Results] = runScriptResults(file)
%runScriptResults  Run an exported script of several kinds of data here (as runScript); its R and Results.
run(file);
end


function setSettings(B, S)
B.Settings = S;
end


function setCaching(B, c)
B.Caching = c;
end


function moveBack(f)
%moveBack  F's file back from F.away (when it is away).
if isfile(f + ".away"); movefile(f + ".away", f); end
end


function v = pickyFn(src, skipName, failName)
%pickyFn  A forEach function that skips one dataset (picky:Skip) and fails on another.
if src.name == skipName
    error('picky:Skip', '%s has no gold (none was found).', src.name);
end
if src.name == failName
    error('picky:Boom', 'it broke on %s', src.name);
end
v = 1;
end


function c = rowTints(tbl)
%rowTints  {color, rows} of the table's one row style (it must be the only background tint).
S = tbl.StyleConfigurations;
c = {S.Style(1).BackgroundColor, S.TargetIndex{1}(:).'};
end


function clearBaseExcept(keep)
%clearBaseExcept  Clear the base workspace's variables but KEEP (what a post-processing script left).
names = setdiff(evalin('base', 'who'), keep);
if ~isempty(names); evalin('base', char("clear " + strjoin(string(names), " "))); end
end


function putTexts(files, texts)
%putTexts  Write each file's text back as it was.
for k = 1:numel(files)
    fid = fopen(files(k), 'w', 'n', 'UTF-8');
    fwrite(fid, char(texts(k)), 'char');
    fclose(fid);
end
end


function count(map, what)
what = char(what);
if isKey(map, what); n = map(what); else; n = 0; end
map(what) = n + 1; %#ok<NASGU> a containers.Map is a handle
end


function v = cancelFrom(B)
%cancelFrom  A forEach function that presses Cancel: the next dataset stops.
B.cancel();
v = 1;
end


function cancelTwice(B, f, seen)
%cancelTwice  ProgressHook: at the second dataset, press Cancel twice and note whether the compute is still Busy.
if f > 0 && ~isKey(seen, 'busy')
    B.cancel();
    B.cancel();
    seen('busy') = B.Busy; %#ok<NASGU> a containers.Map is a handle
end
end


function cancelAtSecond(B, f, seen)
%cancelAtSecond  ProgressHook: at the second dataset, note the controls and press Cancel.
if f > 0 && ~isKey(seen, 'busy')
    c = B.Ctl;
    seen('busy') = [B.Busy, c.Compute.Enable == "off" && c.Table.Enable == "off", c.Cancel.Enable == "on", ...
        all([c.Data.Enable] == "off")]; %#ok<NASGU> a containers.Map is a handle
    B.cancel();
end
end


function restorePrefGroup(group, S)
%restorePrefGroup  Put back preference GROUP as the struct S (AppPrefs.getpref of the whole group) holds it.
AppPrefs.rmpref(group);
names = fieldnames(S);
for k = 1:numel(names)
    AppPrefs.setpref(group, names{k}, S.(names{k}));
end
end
