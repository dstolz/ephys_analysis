classdef test_SessionPrecompute < matlab.unittest.TestCase
    %test_SessionPrecompute  Tests for SessionPrecompute (the copy's precompute for curation).
    %   Writes short synthetic recordings (Intan layout, 4 channels, 4
    %   trials, the Epsych2 session in the folder) as copySessions leaves
    %   them, <root>/<subject>/<session>, and precomputes them with a config
    %   that fits ICA with rica (the Statistics and Machine Learning Toolbox):
    %   every step computed, then ready on a second call; the envelope of the
    %   ICA components' activity built once the model is there, waiting
    %   without one and not made with ICA off; artifact detection
    %   waiting for ICA components chosen by hand, and not waiting with
    %   the detection placed before ICA; with the detection on and placed
    %   before ICA, the detection run before the fit and taken by it (one
    %   detection), or, asked alone, the fit detecting and keeping it, and
    %   with it off the fit leaving nothing detected out; the time limit and a stop
    %   leaving the rest "not reached"; a folder without a recording and bad
    %   input; the table's text. hiddenJobRunsAndStops (Slow) starts a hidden
    %   MATLAB twice (about a minute each).
    %
    %   Usage
    %     runtests("test_SessionPrecompute")
    %     run_all_tests("test_SessionPrecompute")

    properties
        Root    string   % temporary folder
        Out     string   % the config's output root
    end

    properties (Constant)
        Subj = "SYNTH-01"
    end

    methods (TestMethodSetup)
        function makeRoot(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.Root = string(f.Folder);
            tc.Out = fullfile(tc.Root, "out");
        end
    end

    methods (Test)
        function everyStepDoneThenReady(tc)
            % Each step computes and keeps its file; a second call finds
            % them current and only checks them.
            [folder, T] = tc.addSession("260916_110907");
            cfg = tc.config();
            calls = containers.Map();
            R = SessionPrecompute.run(folder, Config=cfg, LogFcn=@(m) note(calls, 'log', string(m)), ...
                ProgressFcn=@(f, ~, ~) note(calls, 'progress', f), DoneFcn=@(row) note(calls, 'done', row));
            tc.assertEqual(height(R), 1);
            tc.verifyEqual([R.Session R.Dataset], [folder T.name]);
            tc.verifyEqual([R.Pairing R.ICA R.Artifacts R.Envelope], repmat("computed", 1, 4), R.Message);
            tc.verifySubstring(R.Message, "trial pairing: approved automatically");
            for pattern = ["_events.mat" "_ica.mat" "_artifacts.json" "_envelope_recording.dat" "_envelope_components.dat"]
                tc.verifyNotEmpty(dir(fullfile(tc.Root, "**", T.name + pattern)), "not kept: " + pattern);
            end
            a = dir(fullfile(tc.Root, "**", T.name + "_artifacts.json"));
            c = readJsonFile(fullfile(a(1).folder, a(1).name));
            tc.verifyTrue(isfield(c, 'summary') && numel(c.summary.channelCounts) == numel(T.channelNames), ...
                "the cache keeps the per-channel counts");
            f = calls('progress');
            tc.verifyTrue(all(diff(f) >= 0) && f(end) == 1, "progress goes forward to 1");
            tc.verifyEqual(calls('done'), R, "DoneFcn hears each dataset's row");
            tc.verifyTrue(any(contains(calls('log'), "ICA fit computed")));

            R2 = SessionPrecompute.run(folder, Config=cfg, LogFcn=@(~) []);
            tc.verifyEqual([R2.Pairing R2.ICA R2.Artifacts R2.Envelope], repmat("ready", 1, 4), R2.Message);
            tc.verifyEqual(R2.Message, "");
            tc.verifyEqual(SessionPrecompute.resultLines(R2), strings(0, 1), "nothing to say of what is ready");
        end

        function componentsEnvelopeFollowsTheICAModel(tc)
            % The envelope step builds the ICA components' envelope (the
            % lines of the Artifacts strip) once the dataset's model is
            % there, as the app would build it (the same file and blocks);
            % without a model it waits, and with ICA off it is not made.
            [folder, T] = tc.addSession("260916_110907");
            comp = @() dir(fullfile(tc.Root, "**", T.name + "_envelope_components.dat"));
            cfg = tc.config();
            cfg.ICA.Enabled = false;
            R = SessionPrecompute.run(folder, Config=cfg, Steps=["ica" "envelope"], LogFcn=@(~) []);
            tc.verifyEqual([R.ICA R.Envelope], ["skipped" "computed"], R.Message);
            tc.verifyEmpty(comp(), "ICA off: no components' envelope");
            tc.verifyFalse(contains(R.Message, "components'"), "ICA off: nothing to say of it");

            cfg = tc.config();
            R = SessionPrecompute.run(folder, Config=cfg, Steps="envelope", LogFcn=@(~) []);
            tc.verifyEqual(R.Envelope, "ready", R.Message);
            tc.verifyEmpty(comp(), "no model yet: nothing to build it from (the envelope step never fits)");
            tc.verifySubstring(R.Message, "waits for the ICA model");
            tc.verifyEmpty(dir(fullfile(tc.Root, "**", T.name + "_ica.mat")), "no model was fitted");

            R = SessionPrecompute.run(folder, Config=cfg, Steps=["ica" "envelope"], LogFcn=@(~) []);
            tc.verifyEqual([R.ICA R.Envelope], ["computed" "computed"], R.Message);
            f = comp();
            tc.verifyNumElements(f, 1, "the model fitted: its components' envelope built, beside the recording's");
            if ~isempty(f)
                tc.verifyTrue(isfile(fullfile(f(1).folder, T.name + "_envelope_recording.dat")));
            end

            % a later precompute (a new MATLAB): the model kept is read back, not fitted, and the envelope found current
            R = SessionPrecompute.run(folder, Config=cfg, Steps="envelope", LogFcn=@(~) []);
            tc.verifyEqual(R.Envelope, "ready", R.Message);
            tc.verifyEqual(R.Message, "", "nothing waits: the model is there and its envelope is current");
        end

        function manualICAMakesDetectionWait(tc)
            % With ICA.Selection "manual" the model is fitted but no
            % component chosen: the detection waits, as a run would.
            folder = tc.addSession("260916_110907");
            cfg = tc.config();
            cfg.ICA.Selection = "manual";
            R = SessionPrecompute.run(folder, Config=cfg, Steps=["artifacts" "ica"], LogFcn=@(~) []);
            tc.verifyEqual([R.Pairing R.ICA R.Artifacts R.Envelope], ["" "computed" "waiting" ""]);
            tc.verifySubstring(R.Message, "components to choose in the ICA components window");
            tc.verifySubstring(R.Message, "waits for the ICA components to be chosen");
            tc.verifyEmpty(dir(fullfile(tc.Root, "**", "*_artifacts.json")));
            tc.verifyEqual(SessionPrecompute.countText(R), "1 dataset(s): 1 computed, 1 waiting");
        end

        function detectionBeforeICADoesNotWait(tc)
            % With "Detection" placed before ICA in Denoise.Order the
            % detection reads without ICA: it does not wait for the
            % components chosen by hand, and is kept. The automatic
            % detection off (the config's default), the fit leaves no
            % detected period out, as the app's and a run's: the datasets
            % take the config as it is.
            [folder, T] = tc.addSession("260916_110907");
            cfg = tc.config();
            cfg.ICA.Selection = "manual";
            cfg.Denoise.Order = ["Detection" "LineNoise" "ICA" "Reference"];
            R = SessionPrecompute.run(folder, Config=cfg, Steps=["artifacts" "ica"], LogFcn=@(~) []);
            tc.verifyEqual([R.ICA R.Artifacts], ["computed" "computed"], R.Message);
            tc.verifyFalse(contains(R.Message, "waits for the ICA components"), R.Message);
            tc.verifySubstring(R.Message, "components to choose in the ICA components window");
            tc.verifyNotEmpty(dir(fullfile(tc.Root, "**", "*_artifacts.json")));
            tc.verifyFalse(tc.icaState(T).fit.detected, "detection off: the fit leaves nothing detected out");
        end

        function detectionBeforeICAComesFirst(tc)
            % With the automatic detection on and placed before ICA, the
            % artifacts step runs before the ICA fit, which leaves out the
            % periods it found without detecting again. Asked alone, the
            % fit detects them and keeps them as the artifacts step would.
            [folder, T] = tc.addSession("260916_110907");
            cfg = tc.config();
            cfg.Artifacts.Enabled = true;
            cfg.Denoise.Order = ["Detection" "LineNoise" "ICA" "Reference"];
            calls = containers.Map();
            R = SessionPrecompute.run(folder, Config=cfg, Steps=["ica" "artifacts"], ...
                LogFcn=@(m) note(calls, 'log', string(m)));
            tc.verifyEqual([R.ICA R.Artifacts], ["computed" "computed"], R.Message);
            L = calls('log');
            iDet = find(contains(L, "artifact detection computed"), 1);
            iICA = find(contains(L, "ICA fit computed"), 1);
            tc.verifyTrue(~isempty(iDet) && ~isempty(iICA) && iDet < iICA, "the detection runs before the fit");
            tc.verifyEqual(nnz(contains(L, "interval(s) computed")), 1, "detected once");
            tc.verifyEqual(nnz(contains(L, "interval(s) detected earlier in this run")), 1, ...
                "the fit takes the detection of the artifacts step");
            tc.verifyTrue(tc.icaState(T).fit.detected, "the fit left the detected periods out");

            [f2, T2] = tc.addSession("260916_140000");
            R = SessionPrecompute.run(f2, Config=cfg, Steps="ica", LogFcn=@(~) []);
            tc.verifyEqual(R.ICA, "computed", R.Message);
            tc.verifyTrue(tc.icaState(T2).fit.detected, "the fit detected the periods itself and left them out");
            R = SessionPrecompute.run(f2, Config=cfg, Steps="artifacts", LogFcn=@(~) []);
            tc.verifyEqual(R.Artifacts, "ready", "the fit kept its detection as the artifacts step keeps it");
        end

        function timeLimitAndStopLeaveTheRest(tc)
            % No step is started after the Deadline; a stop leaves what was
            % not reached for a later precompute.
            f1 = tc.addSession("260916_110907");
            f2 = tc.addSession("260916_140000");
            cfg = tc.config();
            R = SessionPrecompute.run([f1 f2], Config=cfg, Steps="envelope", ...
                Deadline=datetime('now') - minutes(1), LogFcn=@(~) []);
            tc.verifyEqual(R.Session, [f1; f2]);
            tc.verifyEqual(R.Envelope, ["not reached"; "not reached"]);
            tc.verifyTrue(all(contains(R.Message, "the time limit was reached")));
            tc.verifyEmpty(dir(fullfile(tc.Root, "**", "*_envelope_recording.dat")));

            stop = containers.Map();
            R = SessionPrecompute.run([f1 f2], Config=cfg, Steps="envelope", LogFcn=@(~) [], ...
                DoneFcn=@(~) note(stop, 'stop', true), CancelFcn=@() isKey(stop, 'stop'));
            tc.verifyEqual(R.Envelope, ["computed"; "not reached"]);
            tc.verifySubstring(R.Message(2), "stopped");
            tc.verifyEqual(numel(dir(fullfile(tc.Root, "**", "*_envelope_recording.dat"))), 1);
        end

        function folderWithoutRecordingAndBadInput(tc)
            empty = fullfile(tc.Root, tc.Subj, tc.Subj + "_260916_090000");
            mkdir(empty);
            R = SessionPrecompute.run(empty, Config=tc.config(), Steps=["pairing" "envelope"], LogFcn=@(~) []);
            tc.verifyEqual([R.Dataset R.Pairing R.ICA R.Envelope], ["" "skipped" "" "skipped"]);
            tc.verifySubstring(R.Message, "no recording found");
            tc.verifyEqual(height(SessionPrecompute.run(strings(1, 0))), 0, "no folders: nothing, no config needed");

            tc.verifyError(@() SessionPrecompute.run(empty, LogFcn=@(~) []), 'SessionPrecompute:NoConfig');
            tc.verifyError(@() SessionPrecompute.run(empty, Config=fullfile(tc.Root, "none.json")), ...
                'SessionPrecompute:NoConfig');
            tc.verifyError(@() SessionPrecompute.start(empty, Config=""), 'SessionPrecompute:NoConfig');

            tc.verifyEqual(SessionPrecompute.normalizeSteps("ICA, artifacts;pairing"), ["pairing" "ica" "artifacts"]);
            tc.verifyEqual(SessionPrecompute.normalizeSteps({'envelope'}), "envelope");
            tc.verifyEqual(SessionPrecompute.normalizeSteps(""), strings(1, 0));
            tc.verifyEqual(SessionPrecompute.normalizeSteps([]), strings(1, 0));
            tc.verifyError(@() SessionPrecompute.normalizeSteps("ica bogus"), 'SessionPrecompute:BadStep');
            tc.verifyEqual(SessionPrecompute.labelsOf(["artifacts" "ica"]), ["ICA fit" "artifact detection"]);
        end

        function tableInWordsAndThroughJson(tc)
            R = SessionPrecompute.run(strings(1, 0));
            R(1, :) = {"C:\a", "a1", "ready", "computed", "failed", "", "artifact detection: out of memory"};
            R(2, :) = {"C:\b", "b1", "ready", "ready", "ready", "", ""};
            R(3, :) = {"C:\c", "", "skipped", "skipped", "skipped", "", "no recording found in C:\c"};
            tc.verifyEqual(SessionPrecompute.countText(R), "3 dataset(s): 1 computed, 4 ready, 3 skipped, 1 failed");
            tc.verifyEqual(SessionPrecompute.countText(R([], :)), "no datasets");
            tc.verifyTrue(SessionPrecompute.anyFailed(R));
            tc.verifyFalse(SessionPrecompute.anyFailed(R(2:3, :)));
            tc.verifyEqual(SessionPrecompute.resultLines(R), [
                "a1: ICA fit computed, artifact detection failed (artifact detection: out of memory)"
                "C:\c: trial pairing skipped, ICA fit skipped, artifact detection skipped (no recording found in C:\c)"]);
            back = SessionPrecompute.resultsTable(jsondecode(jsonencode(table2struct(R))));
            tc.verifyEqual(back, R, "the rows a status file keeps give the table back");
            tc.verifyEqual(SessionPrecompute.resultsTable(jsondecode(jsonencode(table2struct(R(1, :))))), R(1, :));
            tc.verifyEqual(height(SessionPrecompute.resultsTable([])), 0);
            tc.verifyEqual(height(SessionPrecompute.resultsTable(struct('x', 1))), 0, "not run's rows");
        end
    end

    methods (Test, TestTags = {'Slow'})
        function hiddenJobRunsAndStops(tc)
            % start launches a hidden MATLAB on a job folder; poll follows
            % it to the end. A job asked to stop before it begins says
            % "canceled" and leaves every step "not reached". Tagged Slow (a
            % second MATLAB, twice): run_all_tests' ExcludeTag="Slow" leaves it
            % out.
            tc.assumeNotEqual(string(getenv("RUNNER_ENVIRONMENT")), "github-hosted", ...
                "on a GitHub-hosted runner a second MATLAB exits before running any code " + ...
                "(most likely unlicensed: only the MATLAB the MathWorks action starts is licensed there)");
            folder = tc.addSession("260916_110907");
            cfgFile = fullfile(tc.Root, "pipeline.json");
            cfg = tc.config();
            cfg.save(cfgFile);

            job = SessionPrecompute.start(folder, Config=cfgFile, Steps="envelope");
            tc.addTeardown(@() removeJob(job));
            tc.verifyTrue(isfile(fullfile(job.Dir, "job.json")));
            job = tc.waitFor(job);
            tc.verifyEqual(job.State, "done", job.Message);
            tc.verifyEqual(job.Results.Envelope, "computed");
            tc.verifyEqual(job.Fraction, 1);
            tc.verifySubstring(fileread(job.LogFile), "Precompute done: 1 dataset(s): 1 computed");

            job = SessionPrecompute.start(folder, Config=cfgFile, Steps=["pairing" "envelope"]);
            tc.addTeardown(@() removeJob(job));
            SessionPrecompute.cancel(job);
            job = tc.waitFor(job);
            tc.verifyEqual(job.State, "canceled", job.Message);
            tc.verifyEqual([job.Results.Pairing job.Results.Envelope], ["not reached" "not reached"]);
        end
    end

    methods
        function [folder, T] = addSession(tc, stamp)
            %addSession  A synthetic recording <Root>/<Subj>/<Subj>_<stamp> with its Epsych2 session.
            folder = fullfile(tc.Root, tc.Subj, tc.Subj + "_" + stamp);
            T = makeSyntheticRecording(folder, Subject=tc.Subj, Format="one-file-per-signal", ...
                NumChannels=4, NumTrials=4, Fs=5000, SortedOutput=false, WriteManifest=false);
        end

        function cfg = config(tc)
            %config  A pipeline config: outputs under Out, ICA by rica with "auto" choice, AutoApprove.
            cfg = EphysPipelineConfig();
            cfg.Project.OutputRoot = tc.Out;
            cfg.ICA.Enabled = true;
            cfg.ICA.Method = "rica";
            cfg.ICA.Selection = "auto";
            cfg.ICA.FitSamples = 4000;
            cfg.ICA.FitSegmentSec = 0.5;
            cfg.Behavior.AutoApprove = true;
        end

        function st = icaState(tc, T)
            %icaState  The ICA state kept in <Name>_ica.mat of recording T.
            f = dir(fullfile(tc.Root, "**", T.name + "_ica.mat"));
            tc.assertNotEmpty(f, "no ICA model kept for " + T.name);
            s = load(fullfile(f(1).folder, f(1).name), 'icaState');
            st = s.icaState;
        end

        function job = waitFor(tc, job)
            %waitFor  Poll JOB until it is done (at most five minutes).
            t0 = tic;
            while ~job.Done && toc(t0) < 300
                pause(1);
                job = SessionPrecompute.poll(job);
            end
            tc.assertTrue(job.Done, "the precompute job did not end in time; its log: " + job.LogFile);
        end
    end
end


function note(map, key, v)
%note  Append V to MAP(KEY) (a containers.Map is a handle: the callbacks share it).
if isKey(map, key)
    map(key) = [map(key); v];
else
    map(key) = v;
end
end


function removeJob(job)
try
    rmdir(job.Dir, 's');
catch
end
end
