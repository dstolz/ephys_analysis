classdef test_RunAttention < matlab.unittest.TestCase
    %test_RunAttention  The "needs attention" list of a run, and clipped .bin values in the sorting result.
    %   EphysPipeline.needsAttention takes from a Results table the rows that
    %   need the user (and not the ones skipped as up to date or done), with
    %   the app tab for each; run() logs them after its finishing line, one
    %   line per dataset, capped. A sorting row says how many values of the
    %   .bin were clipped, its Status unchanged, and keeps saying it when the
    %   row is restated.
    %
    %   Usage:  runtests("test_RunAttention")

    methods (Test)
        function onlyRowsThatNeedTheUser(tc)
            R = results([
                "probe"            "A" "ok"        ""
                "behavior"         "B" "unmatched" "none found"
                "behavior:pairing" "B" "approved"  ""
                "behavior"         "C" "unmatched" "none found"
                "behavior:pairing" "A" "needs review" ""
                "signals"          "A" "skipped"   "output exists and is up to date (Overwrite is off)"
                "spikes"           "A" "skipped"   "output exists, made with other options (stale); Overwrite or OverwriteStale writes it again"
                "sorting"          "C" "error"     "boom" + newline + "more"
                "export:nwb"       "A" "skipped"   "a sort of this dataset is still running; export it when the sort is done"
                "sorting"          "D" "canceled"  "not run"
                "sorting"          "D" "skipped"   "sorted output exists (SkipExisting)"
                "sorting"          "D" "launched"  "background run" + EphysPipeline.ClippingMark + "3 of 10 .bin values"]);
            T = EphysPipeline.attentionRows(R);
            tc.verifyEqual(T.Dataset, ["C"; "C"; "A"; "A"; "A"; "D"], "grouped by dataset");
            tc.verifyEqual(T.Step, ["behavior"; "sorting"; "behavior:pairing"; "spikes"; "export:nwb"; "sorting"]);
            tc.verifyEqual(T.Tab, ["Project"; "Sorting"; "Trials"; "Spikes"; "Run"; "Sorting"]);
            tc.verifyEqual(T.Needs(2), "fix the error: boom", "the error's first line");
            tc.verifyEqual(T.Needs(6), "large spikes may be distorted: 3 of 10 .bin values");
        end

        function listedOnlyWhenTheResultsAskForIt(tc)
            noExtract = "no extract file (x.mat)";
            R = results([
                "probe"      "A" "no probe" ""
                "signals"    "A" "done"     "LFP"
                "probe"      "B" "no probe" ""
                "sorting"    "B" "skipped"  "no probe"
                "probe"      "C" "no probe" ""
                "signals"    "C" "skipped"  "no CSD: no probe file (its own, a probe rule or the default) places its channels; the CSD is estimated along the probe's columns"
                "probe"      "D" "no probe" ""
                "spikes"     "D" "done"     "5 detected event(s), 0 rejected, no probe: coincident copies kept"
                "export:nwb" "E" "skipped"  noExtract
                "signals"    "E" "dry run"  "would write LFP"
                "export:nwb" "F" "skipped"  noExtract
                "signals"    "F" "skipped"  "no recording files"
                "signals"    "G" "skipped"  "no CSD: its probe p.json places none of its channels; the CSD file there was made with other settings: kept, not up to date (the step does not delete it)"]);
            T = EphysPipeline.attentionRows(R);
            tc.verifyEqual(T.Dataset, ["B"; "B"; "C"; "D"; "F"; "G"]);
            tc.verifyEqual(T.Step, ["probe"; "sorting"; "probe"; "probe"; "export:nwb"; "signals"]);
            tc.verifyEqual(T.Tab, ["Probe"; "Probe"; "Probe"; "Probe"; "Signals"; "Probe"]);
            tc.verifyEqual(T.Needs(6), ...
                "the CSD file there is out of date and cannot be made again: check the probe and the channels kept");
        end

        function nothingToDoLogsNothing(tc)
            T = EphysPipeline.attentionRows(results(["signals" "A" "done" ""]));
            tc.verifyEqual(height(T), 0);
            tc.verifyEmpty(EphysPipeline.attentionLines(T));
            tc.verifyEqual(height(EphysPipeline.attentionRows(EphysPipeline.emptyResults())), 0);
        end

        function linesAreGroupedAndCapped(tc)
            names = compose("d%02d", (1:12).');
            R = results([repmat("probe", 12, 1), names, repmat("probe file missing", 12, 1), repmat("", 12, 1)]);
            lines = EphysPipeline.attentionLines(EphysPipeline.attentionRows(R));
            tc.verifyEqual(numel(lines), 12, "a heading, 10 datasets and the rest counted");
            tc.verifyEqual(lines(1), "Needs attention: 12 dataset(s); the results table has the details.");
            tc.verifyEqual(lines(2), "  d01 - probe: the probe file is not there: assign it again (Probe tab)");
            tc.verifyEqual(lines(end), "  and 2 more dataset(s)");

            R = results([
                "probe"            "A" "no probe" ""
                "sorting"          "A" "skipped"  "no probe"
                "behavior:pairing" "A" "needs review" ""
                "behavior:pairing" "A" "no trial line" ""
                "behavior"         "A" "ambiguous" ""
                "behavior"         "A" "behavior file missing" ""]);
            lines = EphysPipeline.attentionLines(EphysPipeline.attentionRows(R));
            tc.verifyTrue(startsWith(lines(2), "  A - probe, sorting: assign a probe (Probe tab); "), ...
                "one thing to do is said once, with its steps: " + lines(2));
            tc.verifyTrue(endsWith(lines(2), "; and 2 more"), lines(2));
        end

        function aRestatedRowKeepsTheClippingNote(tc)
            note = EphysPipeline.ClippingMark + "3 of 10 .bin values";
            T = results(["sorting" "A" "queued" "waiting" + note]);
            T = EphysPipeline.restateResult(T, "sorting", "A", "", "done", "Kilosort4 finished", 1);
            tc.verifyEqual(T.Message, "Kilosort4 finished" + note);
            T = EphysPipeline.restateResult(T, "sorting", "A", "", "done", T.Message, 0);
            tc.verifyEqual(T.Message, "Kilosort4 finished" + note, "not twice");
        end

        function runLogsTheListAfterTheFinishingLine(tc)
            [cfg, root] = project(tc, zeros(2, 4000, 'single'));
            pipe = EphysPipeline(cfg);
            lines = containers.Map();
            lines('all') = strings(0, 1);
            pipe.LogFcn = @(m) appendLine(lines, m);
            pipe.run(Steps="probe");   % no probe, and no step that needs one
            L = lines('all');
            k = find(startsWith(L, "=== finished in "));
            tc.assertNumElements(k, 1);
            tc.verifyEmpty(L(k+1:end));

            d = pipe.selected();
            d.ProbeFile = fullfile(root, "gone.json");
            lines('all') = strings(0, 1);
            pipe.run(Steps="probe");
            L = lines('all');
            k = find(startsWith(L, "=== finished in "));
            tc.assertNumElements(k, 1);
            tc.verifyEqual(L(k+1:end), ["Needs attention: 1 dataset(s); the results table has the details."
                "  rec1 - probe: the probe file is not there: assign it again (Probe tab)"]);
            T = pipe.needsAttention();
            tc.verifyEqual([T.Dataset T.Step T.Status T.Tab], ["rec1" "probe" "probe file missing" "Probe"]);
        end

        function clippedValuesAreSaidInTheSortingRow(tc)
            tc.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture('EphysDataset:toBin:Clipping'));
            A = zeros(2, 4000, 'single');
            A(1, [10 20 30]) = 1e4;   % uV: beyond int16 at 1/0.195 units per uV
            A(2, [40 50]) = -1e4;
            [cfg, folder] = project(tc, A);
            probe = fullfile(folder, "probe.json");
            writeJsonFile(probe, struct('chanMap', 0:1, 'xc', [0 0], 'yc', [0 20], 'kcoords', [0 0], 'n_chan', 2));
            cfg.Probe.DefaultProbeFile = probe;
            cfg.Sorting.PythonExe = "python";   % never started: the run goes to QueueFcn
            cfg.Sorting.BinFilter = false;
            cfg.Artifacts.ApplyToSorting = false;
            pipe = EphysPipeline(cfg);
            pipe.LogFcn = [];
            pipe.QueueFcn = @(d, res) [];
            d = pipe.selected();
            tc.addTeardown(@() RunLock.release(d, "sort"));
            want = "waiting for a free Kilosort4 slot" + EphysPipeline.ClippingMark + ...
                "5 of 8000 .bin values (0.0625%, all channels) were clipped at the int16 limits";
            pipe.runSorting();
            tc.verifyEqual(pipe.Results.Status, "queued", "clipping does not change the status");
            tc.verifyEqual(pipe.Results.Message, want);
            T = pipe.needsAttention();
            tc.verifyEqual(T.Tab, "Sorting");

            RunLock.release(d, "sort");
            pipe.reset();
            pipe.runSorting();   % the .bin is kept, not written again
            tc.verifyEqual(pipe.Results.Message, want, "a reused .bin says it too");
        end
    end
end


function R = results(rows)
%results  A Results table from [Step Dataset Status Message] rows.
R = EphysPipeline.emptyResults();
for k = 1:size(rows, 1)
    R(k, :) = {rows(k, 1), rows(k, 2), rows(k, 3), rows(k, 4), "", 0};
end
end


function [cfg, root] = project(tc, A)
%project  A config for a project of one float32 recording, "rec1", holding A [nChan x nSamples] uV.
root = string(tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
folder = fullfile(root, "proj", "rec1");
mkdir(folder);
writeDat(fullfile(folder, 'rec.bin'), A, char(BinaryReader.precisionFor("float32")));
BinaryReader.writeDescriptor(folder, struct('data_file', "rec.bin", 'dtype', "float32", ...
    'n_chan', size(A, 1), 'fs', 20000, 'gain_to_uV', 1, 'offset', 0));
cfg = EphysPipelineConfig();
cfg.Project.Root = fullfile(root, "proj");
cfg.Project.OutputRoot = fullfile(root, "out");
cfg.Project.SaveScript = false;
cfg.Reference.Mode = "none";
end


function appendLine(map, m)
%appendLine  Keep a log line in MAP (a handle).
map('all') = [map('all'); string(m)];
end
