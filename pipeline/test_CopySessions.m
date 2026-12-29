classdef test_CopySessions < matlab.unittest.TestCase
    %test_CopySessions  Tests for findCopySessions, copySessions and CopySchedule.
    %   Builds fake source trees (ePsych files, Intan folders with small dummy
    %   files and synthetic Open Ephys sessions under a second recording root)
    %   in a temporary folder. Tests that copy need robocopy and are
    %   skipped off Windows. Some stand in for files larger than the disk with
    %   NTFS sparse files (fsutil; they take no space), lock a source file so
    %   that robocopy waits to try it again, and end their own robocopy from
    %   outside (found by the destination in its command line).
    %   scheduleRunsAsAWindowsTask and appSchedulesACopy create a Windows task
    %   under \ephys_analysis_test and remove it again; the first has Windows
    %   start MATLAB for a scheduled run (about a minute).
    %
    %   Usage
    %     runtests("test_CopySessions")
    %     run_all_tests("test_CopySessions")

    properties
        Root      string   % temporary folder
        Epsych    string   % fake ePsych root
        Intan     string   % fake Intan root (the first recording root)
        OpenEphys string   % fake Open Ephys root (created by addSyntheticOpenEphys)
        TDT       string   % fake TDT root: a tank per subject (created by addSyntheticTDT)
        Dest      string   % local destination root (not created)
    end

    properties (Constant)
        Subj = "SUBJ-ID-1255"
    end

    methods (TestMethodSetup)
        function makeTree(tc)
            f = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.Root = string(f.Folder);
            tc.Epsych = fullfile(tc.Root, "nas", "epsych_files", "Data");
            tc.Intan = fullfile(tc.Root, "nas", "intan_files", "Data");
            tc.OpenEphys = fullfile(tc.Root, "nas", "openephys_files", "Data");
            tc.TDT = fullfile(tc.Root, "nas", "tdt_files", "Data");
            tc.Dest = fullfile(tc.Root, "EPHYS");
            mkdir(tc.Epsych);
            mkdir(tc.Intan);
        end
    end

    methods (Test)
        % ---------------------------------------------------------------- pairing
        function singleSessionPaired(tc)
            e = tc.addEpsych(tc.Subj, "260916T110742");
            i = tc.addIntan(tc.Subj, "260916_110907");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 1);
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual(T.EpsychFile, e);
            tc.verifyEqual(T.RecordingDir, i);
            tc.verifyEqual(T.DeltaT, -seconds(85));
            tc.verifyEqual(T.RecordingTime, datetime(2026, 9, 16, 11, 9, 7));
            tc.verifyEqual(T.DestDir, string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916_110907")));
        end

        function threeSessionsPairOneToOneGlobally(tc)
            % I2's nearest ePsych file (E1, 100 s) is even nearer to I1 (10 s):
            % first-come per Intan folder would give it to I2.
            tc.addIntan(tc.Subj, "260916_100000");   % I1
            tc.addIntan(tc.Subj, "260916_100130");   % I2
            tc.addIntan(tc.Subj, "260916_103000");   % I3
            e1 = tc.addEpsych(tc.Subj, "260916T095950");
            e2 = tc.addEpsych(tc.Subj, "260916T095800");
            e3 = tc.addEpsych(tc.Subj, "260916T102820");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 3);
            tc.verifyEqual(T.Status, repmat("paired", 3, 1));
            tc.verifyEqual(T.EpsychFile, [e1; e2; e3]);
            tc.verifyEqual(seconds(T.DeltaT), [-10; -210; -100]);
        end

        function unpairedOnEitherSide(tc)
            e = tc.addEpsych(tc.Subj, "260916T090000");   % aborted, no recording
            i = tc.addIntan(tc.Subj, "260916_140000");    % recording without behavior
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 2);
            tc.verifyEqual(T.Status, ["epsych_only"; "recording_only"]);
            tc.verifyEqual(T.EpsychFile(1), e);
            tc.verifyEqual(T.RecordingDir(2), i);
            tc.verifyEqual(T.EpsychFile(2), "");
            tc.verifyEqual(T.DestDir(1), string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916T090000")));
        end

        function equidistantIsAmbiguousAndCopiedOnlyWhenAsked(tc)
            tc.addIntan(tc.Subj, "260916_120000");
            tc.addEpsych(tc.Subj, "260916T115900");
            tc.addEpsych(tc.Subj, "260916T120100");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 3);
            tc.verifyEqual(T.Status, repmat("ambiguous", 3, 1));
            tc.verifyTrue(all(T.Note ~= ""));
            tc.verifySubstring(char(T.Note(T.RecordingDir ~= "")), 'T115900.mat');

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IncludeUnpaired=true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, repmat("skipped", 3, 1));
            tc.verifyFalse(isfolder(tc.Dest));

            both = T(T.RecordingDir ~= "", :);
            both.EpsychFile = T.EpsychFile(find(T.EpsychFile ~= "", 1));
            R = copySessions(both, DestRoot=tc.Dest, IncludeAmbiguous=true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed", "an ambiguous row holds one side only");

            tc.assumeTrue(ispc, "robocopy needs Windows");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IncludeAmbiguous=true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, repmat("copied", 3, 1), strjoin(R.Message, "; "));
            tc.verifyEqual(R.Status, T.Status, "still marked ambiguous");
            tc.verifyEqual(R.DestDir, T.DestDir, "each row to the folder the table shows");
            for r = 1:3
                m = jsondecode(fileread(R.ManifestFile(r)));
                tc.verifyEqual(m.pairingStatus, 'ambiguous');
                hasEpsych = ~isempty(dir(fullfile(R.DestDir(r), "*.mat")));
                tc.verifyEqual(hasEpsych, T.EpsychFile(r) ~= "", "no ePsych file is paired for you");
            end
        end

        function nearTieWithinMarginIsAmbiguous(tc)
            tc.addIntan(tc.Subj, "260916_120000");
            tc.addEpsych(tc.Subj, "260916T115840");   % -80 s
            tc.addEpsych(tc.Subj, "260916T115900");   % -60 s, 20 s nearer: within 30 s
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, repmat("ambiguous", 3, 1));
            T = tc.find(tc.Subj, "260916", AmbiguityMargin=seconds(10));
            tc.verifyEqual(sort(T.Status), ["epsych_only"; "paired"]);
        end

        function clockSkewWithinMaxLag(tc)
            e = tc.addEpsych(tc.Subj, "260916T120040");   % 40 s after Intan
            tc.addIntan(tc.Subj, "260916_120000");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual(T.EpsychFile, e);
            tc.verifyEqual(T.DeltaT, seconds(40));

            T = tc.find(tc.Subj, "260916", MaxLagTime=seconds(30));
            tc.verifyEqual(sort(T.Status), ["epsych_only"; "recording_only"]);
        end

        function leadBeyondMaxLeadIsNotPaired(tc)
            tc.addEpsych(tc.Subj, "260916T114900");       % 11 min before
            tc.addIntan(tc.Subj, "260916_120000");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(sort(T.Status), ["epsych_only"; "recording_only"]);
        end

        function sessionCrossingMidnight(tc)
            e = tc.addEpsych(tc.Subj, "260916T235830");
            i = tc.addIntan(tc.Subj, "260917_000030");
            for spec = {"260916", "260917", datetime(2026, 9, 16), datetime(2026, 9, 17) + [0 1]}
                T = tc.find(tc.Subj, spec{1});
                tc.verifyEqual(height(T), 1);
                tc.verifyEqual(T.Status, "paired");
                tc.verifyEqual([T.EpsychFile, T.RecordingDir], [e, i]);
                tc.verifyEqual(T.DeltaT, -seconds(120));
            end
            tc.verifyEmpty(tc.find(tc.Subj, "260918"));
        end

        function durationAndTrialsFromHeaders(tc)
            % Real headers give the recording duration and the trial count;
            % the dummy files of an unreadable session leave NaN.
            e = fullfile(tc.Epsych, tc.Subj, tc.Subj + "_260916T110742.mat");
            mkdir(fileparts(e));
            Data = repmat(struct('TrialID', 1, 'RespCode', 0), 1, 7); %#ok<NASGU>
            Info = struct('Subject', tc.Subj); %#ok<NASGU>
            save(e, 'Data', 'Info');
            [~, R] = tc.addSyntheticIntan("260916_110907");
            tc.addEpsych(tc.Subj, "260916T140000");       % dummy file, no recording

            % the synthetic recording is shorter than the default minimum
            T = tc.find(tc.Subj, "260916", MinRecordingDuration=seconds(0));
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"]);
            tc.verifyEqual(seconds(T.RecordingDuration(1)), R.duration, 'AbsTol', 1e-9);
            tc.verifyEqual(T.EpsychTrials(1), 7);
            tc.verifyTrue(isnan(T.RecordingDuration(2)));
            tc.verifyTrue(isnan(T.EpsychTrials(2)));
        end

        function shortRecordingIsNotPaired(tc)
            % A recording shorter than MinRecordingDuration (2 min by default)
            % is never a candidate, so it cannot make a set ambiguous; one
            % whose headers cannot be read (the dummy folder) pairs as usual.
            e = tc.addEpsych(tc.Subj, "260916T115900");
            short = tc.addSyntheticIntan("260916_120000");   % -60 s, well under 2 min
            other = tc.addIntan(tc.Subj, "260916_120010");   % -70 s, unreadable headers
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.RecordingDir, [short; other]);
            tc.verifyEqual(T.Status, ["recording_only"; "paired"]);
            tc.verifyEqual(T.EpsychFile(2), e);
            tc.verifyLessThan(T.RecordingDuration(1), minutes(2));
            tc.verifySubstring(char(T.Note(1)), 'shorter than the 00:02:00 minimum');
            tc.verifyTrue(isnan(T.RecordingDuration(2)));

            T = tc.find(tc.Subj, "260916", MinRecordingDuration=seconds(0));
            tc.verifyEqual(T.Status, repmat("ambiguous", 3, 1), "without the minimum, 10 s apart is a tie");

            % the minimum itself is long enough
            rmdir(other, 's');
            d = T.RecordingDuration(T.RecordingDir == short);
            T = tc.find(tc.Subj, "260916", MinRecordingDuration=d);
            tc.verifyEqual(T.Status, "paired");
            T = tc.find(tc.Subj, "260916", MinRecordingDuration=d + milliseconds(1));
            tc.verifyEqual(T.Status, ["epsych_only"; "recording_only"]);
            tc.verifySubstring(char(T.Note(1)), 'no recording of at least');
        end

        function similarSubjectIDsNeverMix(tc)
            own = tc.addEpsych("SUBJ-ID-125", "260916T110742");
            tc.addIntan("SUBJ-ID-125", "260916_110907");
            tc.addEpsych(tc.Subj, "260916T110742");
            tc.addIntan(tc.Subj, "260916_110907");
            % a longer ID's files filed in the shorter ID's folders
            misE = tc.addFile(fullfile(tc.Epsych, "SUBJ-ID-125", "SUBJ-ID-1255_260916T130000.mat"));
            misI = fullfile(tc.Intan, "SUBJ-ID-125", "SUBJ-ID-1255_260916_130100");
            mkdir(misI);

            [T, S] = tc.find("SUBJ-ID-125", "260916");
            tc.verifyEqual(height(T), 1);
            tc.verifyEqual(T.EpsychFile, own);
            tc.verifyEqual(T.Subject, "SUBJ-ID-125");
            tc.verifyTrue(all(ismember([misE; misI], S.Path)));

            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 1);
            tc.verifyTrue(contains(T.RecordingDir, "SUBJ-ID-1255" + filesep + "SUBJ-ID-1255_"));
        end

        function subjectPatternsAndEverySubject(tc)
            % A pattern stands for the subject folders under the roots whose
            % names it matches (* any characters, ? one), blank for every
            % subject. Each subject pairs on its own, and the rows come one
            % subject after another.
            e125 = tc.addEpsych("SUBJ-ID-125", "260916T110742");
            i125 = tc.addIntan("SUBJ-ID-125", "260916_110907");      % -85 s
            e1255 = tc.addEpsych(tc.Subj, "260916T110700");
            i1255 = tc.addIntan(tc.Subj, "260916_110830");          % -90 s; SUBJ-ID-125's file is -48 s from it
            tc.addIntan("SUBJ-ID-128", "260916_100000");            % a subject with recordings only
            tc.addEpsych("SUBJ-ID-130", "260916T080000");           % and one with ePsych files only
            mkdir(fullfile(tc.Epsych, "notes"));                     % a folder is a subject, however named
            tc.addFile(fullfile(tc.Intan, "readme.txt"));            % a file never is

            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            T = tc.find("SUBJ-ID-12*", "260916", LogFcn=@(m) appendLog(logged, m));
            tc.verifyEqual(T.Subject, ["SUBJ-ID-125"; "SUBJ-ID-1255"; "SUBJ-ID-128"]);
            tc.verifyEqual(T.Status, ["paired"; "paired"; "recording_only"]);
            tc.verifyEqual([T.EpsychFile(1:2), T.RecordingDir(1:2)], [e125, i125; e1255, i1255], ...
                "one subject's ePsych file never pairs with another's recording");
            tc.verifyEqual(T.DestDir(3), string(fullfile(tc.Dest, "SUBJ-ID-128", "SUBJ-ID-128_260916_100000")));
            lines = string(logged.values);
            tc.verifyTrue(any(lines == "SUBJ-ID-12* matches 3 subject(s): SUBJ-ID-125, SUBJ-ID-1255, SUBJ-ID-128"));
            tc.verifyEqual(lines(end), "SUBJ-ID-12*: 3 subject(s), 260916 to 260916: 2 paired, 1 recording only, " + ...
                "0 ePsych only, 0 ambiguous, 0 name(s) skipped");

            T = tc.find("SUBJ-ID-12?", "260916");
            tc.verifyEqual(unique(T.Subject), ["SUBJ-ID-125"; "SUBJ-ID-128"], "? is one character");
            T = tc.find("SUBJ-ID-125, SUBJ-ID-13*", "260916");
            tc.verifyEqual(T.Subject, ["SUBJ-ID-125"; "SUBJ-ID-130"], "an ID in a list stays exact");
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"]);
            T = tc.find(["SUBJ-ID-1255" "SUBJ-ID-12*"], "260916");
            tc.verifyEqual(T.Subject, ["SUBJ-ID-125"; "SUBJ-ID-1255"; "SUBJ-ID-128"], "each subject once");

            every = ["SUBJ-ID-125"; "SUBJ-ID-1255"; "SUBJ-ID-128"; "SUBJ-ID-130"];
            for blank = {"", "  ", "*", strings(1, 0), "SUBJ-ID-125 *"}
                T = tc.find(blank{1}, "260916");
                tc.verifyEqual(unique(T.Subject, 'stable'), every, "every subject");
            end

            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            T = tc.find("subj-id-12*", "260916", LogFcn=@(m) appendLog(logged, m));
            tc.verifyEmpty(T, "a pattern is case sensitive, as the names are");
            tc.verifyTrue(ismember("StitchFiles", string(T.Properties.VariableNames)), "an empty T has every column");
            tc.verifyTrue(any(string(logged.values) == "No subject folder matches subj-id-12*"));
            for bad = ["../SUBJ-ID-125", "..", "SUBJ:125", "SUBJ|*"]
                tc.verifyError(@() tc.find(bad, "260916"), 'findCopySessions:BadSubject');
            end
        end

        function malformedNamesSkippedAndLogged(tc)
            tc.addEpsych(tc.Subj, "260916T110742");
            tc.addIntan(tc.Subj, "260916_110907");
            ed = fullfile(tc.Epsych, tc.Subj);
            nd = fullfile(tc.Intan, tc.Subj);
            bad = [ ...
                tc.addFile(fullfile(ed, tc.Subj + "_260916T1107.mat"))
                tc.addFile(fullfile(ed, tc.Subj + "_260916T110742 (1).mat"))
                tc.addFile(fullfile(ed, tc.Subj + "_261316T110742.mat"))     % month 13
                tc.addFile(fullfile(ed, "notes.txt"))
                string(fullfile(nd, tc.Subj + "_260916_110907_old"))
                string(fullfile(nd, tc.Subj + "_260931_110907"))             % 31 September
                tc.addFile(fullfile(nd, tc.Subj + "_260916_120000"))];       % a file, not a folder
            mkdir(bad(5)); mkdir(bad(6));

            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            [T, S] = findCopySessions(tc.Subj, "260916", EpsychRoot=tc.Epsych, RecordingRoots=tc.Intan, ...
                DestRoot=tc.Dest, LogFcn=@(m) appendLog(logged, m));
            tc.verifyEqual(height(T), 1);
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual(sort(S.Path), sort(bad));
            lines = string(logged.values);
            for b = bad.'
                tc.verifyTrue(any(startsWith(lines, "Skipped " + b)), "not logged: " + b);
            end
        end

        function impedanceFilesGoWithTheirRecordings(tc)
            % RHX saves the impedances just before a recording (named as it
            % is) or just after it: each recording takes the impedance file
            % of its day nearest its start; a file of a day without a
            % recording is logged, never a skipped name.
            i1 = tc.addIntan(tc.Subj, "260916_110000");
            i2 = tc.addIntan(tc.Subj, "260916_140000");
            i3 = tc.addIntan(tc.Subj, "260917_100000");
            z1 = tc.addImpedance(tc.Subj, "260916_110000");   % saved with the recording's name
            z2 = tc.addImpedance(tc.Subj, "260916_143000");   % half an hour after the second
            z0 = tc.addImpedance(tc.Subj, "260915_090000");   % a day without a recording
            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            [T, S] = findCopySessions(tc.Subj, ["260915" "260917"], EpsychRoot=tc.Epsych, RecordingRoots=tc.Intan, ...
                DestRoot=tc.Dest, LogFcn=@(m) appendLog(logged, m));
            tc.verifyEqual(T.RecordingDir, [i1; i2; i3]);
            tc.verifyEqual(T.ImpedanceFile, [z1; z2; ""], 'each recording the file of its day nearest its start; none on a day without one');
            tc.verifyEmpty(S, 'impedance files are not skipped names');
            lines = string(logged.values);
            tc.verifyTrue(any(startsWith(lines, "Impedance file not copied: " + z0)), 'a file no recording takes is logged');
            tc.verifyFalse(any(contains(lines, "Impedance file not copied: " + z1)));

            delete(z2);
            z3 = tc.addImpedance(tc.Subj, "260916_120000");   % 2 h after the second recording's start; z1 is 3 h before it
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.ImpedanceFile, [z1; z3], 'the nearest, before or after');
            delete(z3);
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.ImpedanceFile, [z1; z1], 'two recordings of a day share its one file');

            tc.addEpsych(tc.Subj, "260916T105900");          % paired with the first recording
            e2 = tc.addEpsych(tc.Subj, "260916T112000");     % 20 min after it: ePsych only
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.ImpedanceFile(T.EpsychFile == e2), "", 'an ePsych-only row has none');
            T = stitchCopySessions(T, [find(T.RecordingDir == i1), find(T.EpsychFile == e2)]);
            tc.verifyEqual(T.ImpedanceFile(T.Status == "stitched"), z1, 'a stitched row keeps its recording''s impedance file');
        end

        function epsychNamedByTheDayPairsByItsStartTime(tc)
            % ePsych names its files by the day only: the start time is the file's (Info.StartTime, a date vector)
            ed = fullfile(tc.Epsych, tc.Subj);
            e = tc.addDaySession(ed, tc.Subj + "_16-Sep-2026_4Hr.mat", tc.Subj, [2026 9 16 11 5 30.25], 3);
            i = tc.addIntan(tc.Subj, "260916_110907");
            other = tc.addDaySession(ed, tc.Subj + "_16-Sep-2026_Other.mat", "SUBJ-ID-9999", [2026 9 16 14 0 0], 2);
            noTime = tc.addDaySession(ed, tc.Subj + "_16-Sep-2026_NoTime.mat", tc.Subj, [], 2);
            notEpsych = string(fullfile(ed, "RUNTIME_DATA_Box_01_260916T1114.mat"));   % a MAT file without Info
            Data = struct('TrialType', {1, 0}); save(notEpsych, 'Data');
            old = tc.addDaySession(ed, tc.Subj + "_01-Sep-2026_4Hr.mat", tc.Subj, [2026 9 16 9 0 0], 2);
            ms = posixtime(datetime(2026, 9, 1, 'TimeZone', 'local')) * 1000;
            tc.assertTrue(java.io.File(old).setLastModified(ms));   % written before the range: not read

            [T, S] = tc.find(tc.Subj, "260916");
            tc.verifyEqual(height(T), 1);
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual([T.EpsychFile, T.RecordingDir], [e, i]);
            tc.verifyEqual(T.EpsychTime, datetime(2026, 9, 16, 11, 5, 30.25));
            tc.verifyEqual(T.EpsychTrials, 3);
            tc.verifyEqual(sort(S.Path), sort([other; noTime; notEpsych]));
            tc.verifySubstring(char(S.Reason(S.Path == other)), 'of SUBJ-ID-9999');
            tc.verifySubstring(char(S.Reason(S.Path == noTime)), 'Info.StartTime');
            tc.verifySubstring(char(S.Reason(S.Path == notEpsych)), 'not an ePsych session file');

            % stitching takes each file's time from its row
            e2 = tc.addDaySession(ed, tc.Subj + "_16-Sep-2026_4Hr-2.mat", tc.Subj, [2026 9 16 11 30 0], 1);
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"]);
            T = stitchCopySessions(T, [1 2]);
            tc.verifyEqual(T.StitchFiles{1}, [e; e2]);
            tc.verifyEqual(T.EpsychTrials, 4);
        end

        function epsychFilesDirectlyInTheRoot(tc)
            % no subject folder under the ePsych root: the files named <subject>_*.mat in the root itself
            flat = fullfile(tc.Root, "epsych_flat");
            e = tc.addDaySession(flat, tc.Subj + "_4Hr_260916_110907.mat", tc.Subj, [2026 9 16 11 5 30], 3);
            tc.addDaySession(flat, tc.Subj + "5_4Hr_260916_110907.mat", tc.Subj + "5", [2026 9 16 11 5 30], 3);
            tc.addIntan(tc.Subj, "260916_110907");
            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            [T, S] = findCopySessions(tc.Subj, "260916", EpsychRoot=flat, RecordingRoots=tc.Intan, ...
                DestRoot=tc.Dest, LogFcn=@(m) appendLog(logged, m));
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual(T.EpsychFile, e);
            tc.verifyEmpty(S);
            tc.verifyTrue(any(contains(string(logged.values), "reading the 1 file(s)")));
        end

        function openEphysSessionsPairAcrossRoots(tc)
            % An Open Ephys GUI session (named <subject>_yyyy-MM-dd_HH-mm-ss
            % with appended text) under a second root pairs like an Intan
            % folder; its duration and format come from its headers.
            [o, R] = tc.addSyntheticOpenEphys("2026-09-16_11-09-07_active");
            eO = tc.addEpsych(tc.Subj, "260916T110742");
            i = tc.addIntan(tc.Subj, "260916_140000");
            eI = tc.addEpsych(tc.Subj, "260916T135900");
            T = tc.find(tc.Subj, "260916", RecordingRoots=[tc.Intan tc.OpenEphys], MinRecordingDuration=seconds(0));
            tc.verifyEqual(T.Status, ["paired"; "paired"]);
            tc.verifyEqual([T.RecordingDir, T.EpsychFile], [o, eO; i, eI]);
            tc.verifyEqual(T.Reader, ["openephys"; "intan"]);
            tc.verifyEqual(T.RecordingTime(1), datetime(2026, 9, 16, 11, 9, 7));
            tc.verifyEqual(T.DeltaT(1), -seconds(85));
            tc.verifyEqual(seconds(T.RecordingDuration(1)), R.duration, 'AbsTol', 1e-9);
            tc.verifyTrue(isnan(T.RecordingDuration(2)));   % dummy Intan headers
            tc.verifyEqual(T.DestDir(1), string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_2026-09-16_11-09-07_active")));

            % one root only: the other root's sessions are not listed
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["epsych_only"; "paired"]);

            % only the name patterns asked for are matched
            [T, S] = tc.find(tc.Subj, "260916", RecordingRoots=tc.OpenEphys, ...
                NamePatterns=EphysDataset.DefaultNamePattern, MinRecordingDuration=seconds(0));
            tc.verifyEqual(T.Status, ["epsych_only"; "epsych_only"]);
            tc.verifyEqual(S.Path, o);
            tc.verifySubstring(char(S.Reason), 'does not match');
        end

        function projectNamePatternFindsItsFolders(tc)
            % NamePattern (the Project tab's) is tried before the formats'
            % patterns: a folder with text between the subject and the date
            % is found, and a default-named one still is.
            p = tc.addIntan(tc.Subj, "Psychometric_260916_110907");
            eP = tc.addEpsych(tc.Subj, "260916T110742");
            i = tc.addIntan(tc.Subj, "260916_140000");
            eI = tc.addEpsych(tc.Subj, "260916T135900");
            pattern = "{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}";

            [T, S] = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["epsych_only"; "paired"], "without it the folder is skipped");
            tc.verifyEqual(S.Path, p);

            [T, S] = tc.find(tc.Subj, "260916", NamePattern=pattern);
            tc.verifyEmpty(S);
            tc.verifyEqual(T.Status, ["paired"; "paired"]);
            tc.verifyEqual([T.RecordingDir, T.EpsychFile], [p, eP; i, eI]);
            tc.verifyEqual(T.RecordingTime(1), datetime(2026, 9, 16, 11, 9, 7));
            tc.verifyEqual(T.DestDir(1), string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_Psychometric_260916_110907")));

            % the name does not match: the log names the project's pattern first
            q = tc.addIntan(tc.Subj, "Psychometric_260916");
            [~, S] = tc.find(tc.Subj, "260916", NamePattern=pattern);
            tc.verifyEqual(S.Path, q);
            tc.verifyTrue(startsWith(S.Reason, "the name does not match " + replace(pattern, "{SubjectID}", tc.Subj) + " or "));

            % a pattern without a start time is logged and left out, not an error
            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            [T, S] = findCopySessions(tc.Subj, "260916", EpsychRoot=tc.Epsych, RecordingRoots=tc.Intan, ...
                DestRoot=tc.Dest, NamePattern="{SubjectID}_*", LogFcn=@(m) appendLog(logged, m));
            tc.verifyEqual(T.Status, ["epsych_only"; "paired"]);
            tc.verifyEqual(sort(S.Path), sort([p; q]));
            tc.verifyTrue(any(startsWith(string(logged.values), ...
                "Recording folders are not matched with the project's name pattern")));
        end

        function tdtBlockPaired(tc)
            % A TDT Synapse block (<subject>-yymmdd-hhmmss) in a tank named by
            % the subject pairs like an Intan folder with the default name
            % patterns; its duration and reader come from its headers.
            [b, R] = tc.addSyntheticTDT("260916-110907");
            e = tc.addEpsych(tc.Subj, "260916T110742");
            T = tc.find(tc.Subj, "260916", RecordingRoots=tc.TDT, MinRecordingDuration=seconds(0));
            tc.verifyEqual(T.Status, "paired");
            tc.verifyEqual([T.RecordingDir, T.EpsychFile], [b, e]);
            tc.verifyEqual(T.Reader, "tdt");
            tc.verifyEqual(T.RecordingTime, datetime(2026, 9, 16, 11, 9, 7));
            tc.verifyEqual(T.DeltaT, -seconds(85));
            tc.verifyEqual(seconds(T.RecordingDuration), R.duration, 'AbsTol', 1e-9);
            tc.verifyEqual(T.DestDir, string(fullfile(tc.Dest, tc.Subj, tc.Subj + "-260916-110907")));
        end

        function openEphysBadNamesSkipped(tc)
            d = fullfile(tc.OpenEphys, tc.Subj);
            bad = string(fullfile(d, [tc.Subj + "_2026-09-31_11-09-07"; ...    % 31 September
                "SUBJ-ID-12555_2026-09-16_11-09-07"; tc.Subj + "_2026-09-16_11-09"]));
            for b = bad.'
                mkdir(b);
            end
            [T, S] = tc.find(tc.Subj, "260916", RecordingRoots=tc.OpenEphys);
            tc.verifyEmpty(T);
            tc.verifyEqual(sort(S.Path), sort(bad));
            tc.verifyEqual(S.Reason(S.Path == bad(1)), "the name holds an invalid date or time");
        end

        function missingRootErrors(tc)
            tc.verifyError(@() findCopySessions(tc.Subj, "260916", EpsychRoot=fullfile(tc.Root, "nope"), ...
                RecordingRoots=tc.Intan, LogFcn=@(~) []), 'findCopySessions:RootNotFound');
            tc.verifyError(@() findCopySessions(tc.Subj, "261340", EpsychRoot=tc.Epsych, ...
                RecordingRoots=tc.Intan, LogFcn=@(~) []), 'findCopySessions:BadDate');
            tc.verifyError(@() findCopySessions(tc.Subj, "260916", EpsychRoot=tc.Epsych, ...
                RecordingRoots=[tc.Intan fullfile(tc.Root, "nope")], LogFcn=@(~) []), 'findCopySessions:RootNotFound');
            tc.verifyError(@() findCopySessions(tc.Subj, "260916", EpsychRoot=tc.Epsych, RecordingRoots=tc.Intan, ...
                NamePatterns="{SubjectID}_{Date:yyMMdd}", LogFcn=@(~) []), 'findCopySessions:BadPattern');
        end

        function cancelStopsTheSearch(tc)
            % CancelFcn is asked before each subject, folder listing and
            % header read: true stops the search with findCopySessions:Canceled,
            % never a list that is missing subjects.
            tc.addPair("260916T110742", "260916_110907");
            tc.addEpsych("SUBJ-ID-125", "260916T110742");
            tc.addIntan("SUBJ-ID-125", "260916_110907");
            tc.verifyError(@() tc.find(tc.Subj, "260916", CancelFcn=@() true), 'findCopySessions:Canceled');

            logged = containers.Map('KeyType', 'double', 'ValueType', 'any');
            firstDone = @() any(startsWith(string(logged.values), "SUBJ-ID-125,"));   % its summary line
            tc.verifyError(@() tc.find("SUBJ-ID-12*", "260916", LogFcn=@(m) appendLog(logged, m), CancelFcn=firstDone), ...
                'findCopySessions:Canceled');
            tc.verifyFalse(any(startsWith(string(logged.values), tc.Subj + ",")), ...
                "canceled after the first subject: the second is not listed");

            T = tc.find(tc.Subj, "260916", CancelFcn=@() false);
            tc.verifyEqual(T.Status, "paired");
        end

        % ---------------------------------------------------------------- pairing by hand
        function pairMergesARecordingAndAnEpsychFile(tc)
            i = tc.addIntan(tc.Subj, "260916_120000");
            tc.addEpsych(tc.Subj, "260916T115900");
            e2 = tc.addEpsych(tc.Subj, "260916T120100");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, repmat("ambiguous", 3, 1));
            rec = find(T.RecordingDir == i);
            ep = find(T.EpsychFile == e2);

            [S, row, kept] = pairCopySessions(T, [ep rec]);   % any order
            tc.verifyEqual(height(S), 2);
            tc.verifyEqual(find(~kept), ep);
            tc.verifyEqual([S.Status(row), S.RecordingDir(row), S.EpsychFile(row)], ["paired", i, e2]);
            tc.verifyEqual(S.DeltaT(row), seconds(60));
            tc.verifyEqual(S.EpsychTime(row), T.EpsychTime(ep));
            tc.verifyEqual(S.DestDir(row), T.DestDir(rec));
            tc.verifySubstring(char(S.Note(row)), 'paired by hand: SUBJ-ID-1255_260916T120100.mat (+60 s)');
            tc.verifyEqual(S.Status(setdiff(1:2, row)), "ambiguous", "the file not picked stays as it was");

            tc.assumeTrue(ispc, "robocopy needs Windows");
            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus(row), "copied", R.Message(row));
            [~, n, x] = fileparts(e2);
            tc.verifyEqual(string({dir(fullfile(S.DestDir(row), "*.mat")).name}), n + x, "one session folder holds both");
        end

        function pairRefusesBadRows(tc)
            tc.addPair("260916T110742", "260916_110907");
            tc.addPair("260916T140000", "260916_140130");
            tc.addEpsych(tc.Subj, "260916T114000");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"; "paired"]);
            tc.verifyError(@() pairCopySessions(T, 1), 'pairCopySessions:BadRows');
            tc.verifyError(@() pairCopySessions(T, [1 3]), 'pairCopySessions:BadRows', "two recording folders");
            tc.verifyError(@() pairCopySessions(T, [1 2]), 'pairCopySessions:BadRows', "two ePsych files");
            T.EpsychFile(1:2) = "";
            tc.verifyError(@() pairCopySessions(T, [1 2]), 'pairCopySessions:BadRows', "no ePsych file");
        end

        % ---------------------------------------------------------------- stitching
        function stitchMergesRowsInChronologicalOrder(tc)
            [e1, i] = tc.addPair("260916T110742", "260916_110907");
            e2 = tc.addEpsych(tc.Subj, "260916T114000");   % restarted during the recording
            e3 = tc.addEpsych(tc.Subj, "260916T121500");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"; "epsych_only"]);

            [S, row, kept] = stitchCopySessions(T, [2 1]);   % any order, any status
            tc.verifyEqual([height(S), row], [2, 1]);
            tc.verifyEqual(kept, [true; false; true]);
            tc.verifyEqual(S.Status, ["stitched"; "epsych_only"]);
            tc.verifyEqual(S.RecordingDir(1), i);
            tc.verifyEqual(S.StitchFiles{1}, [e1; e2]);
            tc.verifyEqual([S.EpsychFile(1), S.EpsychFile(2)], [e1, e3]);
            tc.verifyEqual(S.DeltaT(1), -seconds(85));
            tc.verifyEqual(S.DestDir(1), T.DestDir(1));
            tc.verifySubstring(char(S.Note(1)), 'T110742.mat (-85 s); SUBJ-ID-1255_260916T114000.mat (+1853 s)');
            tc.verifyTrue(isempty(T.StitchFiles{1}) && isempty(S.StitchFiles{2}));

            S = stitchCopySessions(S, logical([1 1]));       % a stitched row takes in more files
            tc.verifyEqual(height(S), 1);
            tc.verifyEqual(S.StitchFiles{1}, [e1; e2; e3]);
        end

        function stitchRefusesBadRows(tc)
            tc.addPair("260916T110742", "260916_110907");
            tc.addPair("260916T140000", "260916_140130");
            tc.addEpsych(tc.Subj, "260916T114000");
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, ["paired"; "epsych_only"; "paired"]);
            tc.verifyError(@() stitchCopySessions(T, 1), 'stitchCopySessions:BadRows');
            tc.verifyError(@() stitchCopySessions(T, [1 3]), 'stitchCopySessions:BadRows', "two recording folders");
            tc.verifyError(@() stitchCopySessions(T, [1 4]), 'stitchCopySessions:BadRows', "no such row");
            T.EpsychFile(2) = "";
            tc.verifyError(@() stitchCopySessions(T, [1 2]), 'stitchCopySessions:BadRows', "one ePsych file");
        end

        % ---------------------------------------------------------------- copying
        function dryRunWritesNothing(tc)
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            before = tc.listTree(fullfile(tc.Root, "nas"));
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);   % DryRun defaults to true
            tc.verifyEqual(R.CopyStatus, "planned");
            tc.verifyEqual(R.NumFiles, 5);   % 4 Intan files + the ePsych file
            tc.verifyFalse(isfolder(tc.Dest));
            tc.verifyEqual(tc.listTree(fullfile(tc.Root, "nas")), before);
        end

        function neverCopiesASessionOntoItself(tc)
            % With Destination the recording root, the session folder is the
            % recording folder: every file would count as its own copy, and
            % Clean up would then remove the only one.
            [~, i] = tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            before = tc.listTree(fullfile(tc.Root, "nas"));
            roots = [tc.Intan, fullfile(tc.Intan, ".", ""), i];   % the last: inside the recording folder
            if ispc; roots(end+1) = upper(tc.Intan); end
            for root = roots
                for dry = [true false]
                    R = copySessions(T, DestRoot=root, DryRun=dry, LogFcn=@(~) []);
                    tc.verifyEqual(R.CopyStatus, "failed", root);
                    tc.verifySubstring(char(R.Message), 'the recording folder itself, or inside it');
                end
            end
            tc.verifyEqual(tc.listTree(fullfile(tc.Root, "nas")), before, "nothing is written into the source");
            R = copySessions(T, DestRoot=tc.Intan + "2", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned", "a root whose name only starts the same is another folder");
        end

        function copyVerifiesAndWritesManifest(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            [e, i] = tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            before = tc.listTree(fullfile(tc.Root, "nas"));
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            dest = fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916_110907");
            tc.verifyEqual(R.DestDir, string(dest));
            tc.verifyTrue(isfile(fullfile(dest, tc.Subj + "_260916T110742.mat")));   % original ePsych name
            tc.verifyTrue(isfile(fullfile(dest, "amplifier.dat")));
            tc.verifyTrue(isfile(fullfile(dest, "sub", "nested.bin")));
            tc.verifyTrue(isfolder(fullfile(dest, "empty_sub")));
            tc.verifyEqual(tc.listTree(fullfile(tc.Root, "nas")), before);   % source untouched

            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(m.manifestVersion, 3);
            tc.verifyEqual(string(m.copy.status), "copied");
            tc.verifyEqual(string(m.recording.sourceDir), i);
            tc.verifyEqual(string(m.recording.reader), "intan");
            tc.verifyEqual(string(m.epsych.sourceFile), e);
            tc.verifyEqual(m.deltaT_s, -85);
            tc.verifyEqual(string(m.pairingStatus), "paired");
            tc.verifyNotEmpty(m.copy.host);
            abc = m.recording.files(strcmp({m.recording.files.relativePath}, 'abc.txt'));
            tc.verifyEqual(string(abc.sha256Source), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
            tc.verifyEqual(abc.sha256Destination, abc.sha256Source);
            tc.verifyEqual(numel(m.epsych.files), 1);
        end

        function copyTakesTheImpedanceFile(tc)
            % The recording's impedance file is copied into its session
            % folder, verified with its files and named in the manifest.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            z = tc.addImpedance(tc.Subj, "260916_112500");
            [~, n, x] = fileparts(z);
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.ImpedanceFile, z);
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);   % dry run
            tc.verifyEqual(R.NumFiles, 6, 'the 4 Intan files, the ePsych file and the impedance file');

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            copied = string(fullfile(R.DestDir, n + x));
            tc.verifyTrue(isfile(copied), 'beside the recording''s files, under its own name');
            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.impedance.sourceFile), z);
            tc.verifyEqual(string(m.impedance.destFile), copied);
            rec = m.impedance.files;
            tc.verifyEqual(string(rec.relativePath), n + x, 'its own file record, checksummed');
            tc.verifyEqual(rec.sha256Destination, rec.sha256Source);
            tc.verifyFalse(any(strcmp({m.recording.files.relativePath}, char(n + x))), ...
                'not with the recording''s files: Clean up never takes it for a raw recording file');
            P = planLocalCleanup(EphysDataset(R.DestDir, AutoMetadata=false), Remove="raw");
            tc.verifyEqual(P.Action(endsWith(P.File, filesep + n + x)), "keep", 'Clean up keeps it');
            tc.verifyEqual(P.Action(endsWith(P.File, filesep + "amplifier.dat")), "remove", '(while it removes the raw files)');

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            delete(copied);   % as a session copied before impedance files were
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyTrue(isfile(copied), 'a copy made without it is completed with it');

            R = copySessions(removevars(T, "ImpedanceFile"), DestRoot=fullfile(tc.Root, "EPHYS2"), DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyFalse(isfile(fullfile(R.DestDir, n + x)), 'a table without the column copies as before');
            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.impedance.sourceFile), "");
        end

        function copiesAnOpenEphysSession(tc)
            % The whole session folder is copied (Record Node and all); the
            % copy reads as the source does, and the manifest lists its files
            % below the session folder.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            [o, R0] = tc.addSyntheticOpenEphys("2026-09-16_11-09-07");
            e = tc.addEpsych(tc.Subj, "260916T110742");
            T = tc.find(tc.Subj, "260916", RecordingRoots=tc.OpenEphys, MinRecordingDuration=seconds(0));
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            dest = string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_2026-09-16_11-09-07"));
            tc.verifyEqual(R.DestDir, dest);
            [~, en, ex] = fileparts(e);
            tc.verifyTrue(isfile(fullfile(dest, en + ex)));

            src = EphysReader.forFolder(o);
            cpy = EphysReader.forFolder(dest);
            tc.verifyEqual(string(class(cpy)), "OpenEphysReader");
            src.refreshMetadata(); cpy.refreshMetadata();
            tc.verifyEqual(cpy.Files, src.Files);
            tc.verifyEqual(cpy.Duration, R0.duration, 'AbsTol', 1e-9);

            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.recording.reader), "openephys");
            tc.verifyEqual(string(m.recording.sourceDir), o);
            rel = replace(string({m.recording.files.relativePath}), "\", "/");
            tc.verifyTrue(any(startsWith(rel, "Record Node 101/")));
            tc.verifyTrue(all(ismember(replace(src.Files, "\", "/"), rel)));
        end

        function destinationExists(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", "dry run");

            amp = fullfile(R.DestDir, "amplifier.dat");
            tc.writeBytes(amp, uint8(1:10));
            info = dir(amp);
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IfExists="skip", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.verifySubstring(char(R.Message), 'amplifier.dat');
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IfExists="error", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            after = dir(amp);
            tc.verifyEqual([after.bytes, after.datenum], [info.bytes, info.datenum], ...
                "skip and error never touch the destination");
        end

        function resumeCompletesAPartialCopy(tc)
            % A copy that stopped part way is finished, not started again and
            % not refused: the short file is completed, the missing one copied
            % and the ones already there left alone.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            dest = R.DestDir;
            full = dir(fullfile(dest, "amplifier.dat"));

            tc.writeBytes(fullfile(dest, "amplifier.dat"), uint8(1:7));   % interrupted mid-file
            delete(fullfile(dest, "sub", "nested.bin"));                  % never reached

            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);        % dry run first
            tc.verifyEqual(R.CopyStatus, "planned");
            tc.verifySubstring(char(R.Message), 'would complete a partial copy');
            tc.verifySubstring(char(R.Message), '3 of 5 file');

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifySubstring(char(R.Message), '3 of them were already there');
            done = dir(fullfile(dest, "amplifier.dat"));
            tc.verifyEqual(done.bytes, full.bytes, "the partial file was completed");
            tc.verifyTrue(isfile(fullfile(dest, "sub", "nested.bin")), "the missing file was copied");
            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.copy.ifExists), "resume");
            tc.verifyEqual(m.copy.filesAlreadyPresent, 3);
        end

        function backgroundCopyReturnsAtOnce(tc)
            % Background=true launches the engine and hands control straight
            % back; polling the job reports it through to "copied".
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            t0 = tic;
            [R, job] = copySessions(T, DestRoot=tc.Dest, DryRun=false, Background=true, LogFcn=@(~) []);
            tc.verifyLessThan(toc(t0), 5, "the call must not wait for the copy");
            tc.verifyEqual(R.CopyStatus, "copying");
            tc.verifyFalse(job.Done);
            tc.verifyTrue(startsWith(job.Dir, tc.jobsFolder()), "batches in flight keep their job folder there");

            % While the batch is in flight, no other copy writes its session.
            R2 = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R2.CopyStatus, "skipped");
            tc.verifySubstring(char(R2.Message), 'another copy');

            polls = 0;
            while ~job.Done
                pause(0.05);
                [R, job] = copySessions(job);
                polls = polls + 1;
                tc.assertLessThan(polls, 1200, "the background copy never finished");
            end
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyTrue(isfile(fullfile(R.DestDir, "amplifier.dat")));
            tc.verifyTrue(isfile(R.ManifestFile));
            tc.verifyFalse(isfolder(job.Dir), "a finished batch removes its job folder");
            tc.verifyError(@() copySessions(job, DestRoot=tc.Dest), 'copySessions:JobTakesNoOptions');
        end

        function progressIsReportedAndNeverGoesBackwards(tc)
            % Every ProgressFcn call carries the fraction, a message and the
            % info a caller needs to show more than a percentage; the fraction
            % only ever grows, through the copy and the checksum pass alike.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            seen = containers.Map('KeyType', 'double', 'ValueType', 'any');
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", ...
                ProgressFcn=@(fr, m, info) appendProgress(seen, fr, info), LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);

            v = values(seen);            % numeric keys: values come back in call order
            calls = [v{:}];
            tc.verifyNotEmpty(calls);
            fracs = [calls.frac];
            tc.verifyGreaterThanOrEqual(min(diff(fracs)), 0, "the percentage never steps back");
            tc.verifyEqual(fracs(end), 1);

            info = [calls.info];
            tc.verifyEqual(sort(unique(string(fieldnames(info)))).', ...
                sort(["Bytes" "Phase" "Session" "SessionBytes" "Sessions"]));
            tc.verifyEqual(info(end).Phase, "done");
            tc.verifyTrue(any([info.Phase] == "copying") && any([info.Phase] == "verifying"), ...
                "both phases report themselves");
            tc.verifyTrue(all(arrayfun(@(i) i.Sessions(2) == 1, info)), "one session in the batch");
            tc.verifyEqual(info(end).Bytes, [R.TotalBytes R.TotalBytes], "the batch ends on its own size");
        end

        function verificationFailureIsReported(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            truncate = @(f) tc.overwriteIf(f, "amplifier.dat", uint8(1:3));
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, BeforeVerifyFcn=truncate, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), 'VERIFICATION FAILED');
            tc.verifySubstring(char(R.Message), 'amplifier.dat');
            tc.verifyTrue(isfile(fullfile(R.DestDir, "amplifier.dat")), "the copy is kept");
            [~, n, x] = fileparts(T.EpsychFile);
            tc.verifyTrue(isfile(fullfile(R.DestDir, n + x)), ...
                "a session is copied whole before it is verified, so the other files are there");
            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.copy.status), "failed");
        end

        function checksumCatchesSameSizeCorruption(tc)
            % The same number of different bytes, the copy's time kept (a
            % silent corruption), passes the size check and fails the SHA-256
            % checksum of that file, which stops the session.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            src = dir(fullfile(T.RecordingDir, "amplifier.dat"));
            corrupt = @(f) tc.overwriteIf(f, "amplifier.dat", zeros(1, src.bytes, 'uint8'), true);

            R = copySessions(T, DestRoot=fullfile(tc.Root, "size_only"), DryRun=false, ...
                BeforeVerifyFcn=corrupt, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", "a size check cannot see it");

            shown = containers.Map('KeyType', 'double', 'ValueType', 'any');
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", BeforeVerifyFcn=corrupt, ...
                ProgressFcn=@(~, m, ~) appendLog(shown, m), LogFcn=@(~) []);
            tc.verifyTrue(any(contains(string(shown.values), "SHA-256 checksum")), "each checksum is shown");
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), 'amplifier.dat SHA-256 differs');
            m = jsondecode(fileread(R.ManifestFile));
            amp = m.recording.files(strcmp({m.recording.files.relativePath}, 'amplifier.dat'));
            tc.verifyNotEmpty(amp.sha256Source);
            tc.verifyNotEqual(amp.sha256Destination, amp.sha256Source);
        end

        function aFileThatFailedItsChecksumIsCopiedAgain(tc)
            % A corrupt copy has its source's size and time, so only the
            % manifest of the copy that failed says it is bad: the next copy
            % replaces it, whichever check it uses, and never calls the
            % session complete before.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            src = dir(fullfile(T.RecordingDir, "amplifier.dat"));
            corrupt = @(f) tc.overwriteIf(f, "amplifier.dat", zeros(1, src.bytes, 'uint8'), true);
            for verify = ["size" "hash"]
                R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", BeforeVerifyFcn=corrupt, LogFcn=@(~) []);
                tc.assertEqual(R.CopyStatus, "failed", R.Message);
                bad = fileread(R.ManifestFile);
                manifestFile = R.ManifestFile;

                R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
                tc.verifyEqual(R.CopyStatus, "planned", "not already present");
                tc.verifySubstring(char(R.Message), '4 of 5 file(s) already there');
                tc.verifySubstring(char(R.Message), 'amplifier.dat SHA-256 differed');
                R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IfExists="skip", LogFcn=@(~) []);
                tc.verifyEqual(R.CopyStatus, "skipped");
                tc.verifyEqual(fileread(manifestFile), bad, "the record of the bad file stays");

                R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify=verify, LogFcn=@(~) []);
                tc.verifyEqual(R.CopyStatus, "copied", R.Message);
                fid = fopen(fullfile(R.DestDir, "amplifier.dat"));
                got = fread(fid, inf, '*uint8');
                fclose(fid);
                tc.verifyEqual(got.', uint8(mod(0:300000, 256)), "the copy holds the source's bytes");
                m = jsondecode(fileread(R.ManifestFile));
                tc.verifyEqual(string(m.copy.status), "copied");
            end
        end

        function oneFailureDoesNotStopTheBatch(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.addPair("260916T140000", "260916_140130");
            T = tc.find(tc.Subj, "260916");
            rmdir(T.RecordingDir(1), 's');   % Source folder vanished after the search
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, ["failed"; "copied"]);
            tc.verifySubstring(char(R.Message(1)), 'not found');
        end

        function unpairedCopiedOnlyWhenIncluded(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            e = tc.addEpsych(tc.Subj, "260916T090000");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.verifyFalse(isfolder(tc.Dest));
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, IncludeUnpaired=true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            [~, n, x] = fileparts(e);
            tc.verifyTrue(isfile(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916T090000", n + x)));
        end

        function copyStitchedSession(tc)
            % The Intan files are copied; the two ePsych files become one
            % stitched session file, and nothing else ePsych is copied.
            [e1, i] = tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);             % replace the dummy with a real session
            e2 = tc.addSession("260916T114000", 2);
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.EpsychTrials, [3; 2]);
            S = stitchCopySessions(T, [1 2]);
            tc.verifyEqual(S.EpsychTrials, 5);

            R = copySessions(S, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned");
            tc.verifyEqual(R.NumFiles, 5);   % 4 Intan files + the stitched file
            tc.verifySubstring(char(R.Message), 'stitch 2 ePsych files into SUBJ-ID-1255_260916T110742_stitched.mat');
            tc.verifyFalse(isfolder(tc.Dest));

            tc.assumeTrue(ispc, "robocopy needs Windows");
            before = tc.listTree(fullfile(tc.Root, "nas"));
            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyEqual(tc.listTree(fullfile(tc.Root, "nas")), before, "source untouched");
            out = fullfile(R.DestDir, tc.Subj + "_260916T110742_stitched.mat");
            [~, n1, x1] = fileparts(e1);
            [~, n2, x2] = fileparts(e2);
            tc.verifyTrue(isfile(out));
            tc.verifyFalse(isfile(fullfile(R.DestDir, n1 + x1)) || isfile(fullfile(R.DestDir, n2 + x2)), ...
                "the individual ePsych files are not copied");
            tc.verifyTrue(isfile(fullfile(R.DestDir, "sub", "nested.bin")));
            tc.verifyEqual(height(findEpsychSessions(R.DestDir)), 1, "one behavior file in the session folder");
            B = readEpsychSession(out);
            tc.verifyEqual(B.StitchPart, [1; 1; 1; 2; 2]);
            tc.verifyEqual(B.TrialIndex, (1:5).');

            m = jsondecode(fileread(R.ManifestFile));
            tc.verifyEqual(string(m.pairingStatus), "stitched");
            tc.verifyEqual(string(m.recording.sourceDir), i);
            tc.verifyEqual(string(m.epsych.sourceFile), "");
            tc.verifyEqual(string(m.epsych.destFile), string(out));
            tc.verifyEqual(m.epsych.stitch.nTrials, 5);
            tc.verifyEqual(string({m.epsych.stitch.parts.source}).', [e1; e2]);
            tc.verifyEqual([m.epsych.stitch.parts.nTrials], [3 2]);
            tc.verifyEqual(strlength(string({m.epsych.stitch.parts.sha256Source})), [64 64]);
            tc.verifyEqual(strlength(string(m.epsych.stitch.sha256)), 64);

            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);

            tc.addSession("260916T114000", 4);             % the source changed since
            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, IfExists="skip", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.verifySubstring(char(R.Message), 'other versions');

            % resume rebuilds it from what the sources now hold
            S2 = stitchCopySessions(tc.find(tc.Subj, "260916"), [1 2]);
            R = copySessions(S2, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyEqual(height(readEpsychSession(out)), 7, "3 + 4 trials after the source changed");
        end

        function unstitchableFilesFailInPreview(tc)
            % Two ambiguous ePsych files stitched by hand, but the second
            % starts before the first one's last trial: the dry run refuses it.
            tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);             % trials end 10, 20, 30 s after the start
            tc.addSession("260916T110750", 2);             % starts 8 s after it
            T = tc.find(tc.Subj, "260916");
            tc.verifyEqual(T.Status, repmat("ambiguous", 3, 1));
            S = stitchCopySessions(T, 1:3);
            tc.verifyEqual(S.Status, "stitched");
            R = copySessions(S, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), 'cannot be stitched');
            tc.verifySubstring(char(R.Message), 'before the last trial');
            tc.verifyFalse(isfolder(tc.Dest));
        end

        function stitchedFileVerificationFailure(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);
            tc.addSession("260916T114000", 2);
            S = stitchCopySessions(tc.find(tc.Subj, "260916"), [1 2]);
            % a stitched file that lost a trial after it was written
            drop = @(f) tc.dropTrialIf(f, tc.Subj + "_260916T110742_stitched.mat");
            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, BeforeVerifyFcn=drop, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), 'holds 4 trials, its parts 5');
        end

        function appFindPreviewCopy(tc)
            % The Copy tab end to end: find, tick an ambiguous row,
            % dry run writes nothing, copy writes the ticked sessions.
            g = EphysPipelineApp.PrefGroup;
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's

            tc.addPair("260916T110742", "260916_110907");
            z = tc.addImpedance(tc.Subj, "260916_110907");  % saved with the recording's name
            tc.addIntan(tc.Subj, "260916_150000");        % ambiguous: two ePsych files 60 s either side
            tc.addEpsych(tc.Subj, "260916T145900");
            tc.addEpsych(tc.Subj, "260916T150100");
            tc.addEpsych(tc.Subj, "260916T170000");       % ePsych only

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig));
            tc.verifyEqual(app.Tabs.SelectedTab, app.TabProject);
            app.selectTab(app.TabCopy);
            app.CopySubjectField.Value = char(tc.Subj);
            app.CopyFromDatePicker.Value = datetime(2026, 9, 16);
            app.CopyToDatePicker.Value = NaT;
            app.CopyEpsychRootField.Value = char(tc.Epsych);
            app.CopyRecordingRootsField.Value = char(tc.Intan);
            app.CopyDestRootField.Value = char(tc.Dest);
            app.CopyScanAfterCheckBox.Value = false;

            app.onCopyFind();
            T = app.CopySessions;
            tc.verifyEqual(T.Status, ["paired"; "ambiguous"; "ambiguous"; "ambiguous"; "epsych_only"]);
            tc.verifyEqual(app.CopyTicked, T.Status == "paired", "only paired rows ticked");
            tc.verifyEqual(height(app.CopyTable.Data), 5);
            tc.verifyTrue(all(ismember(["Duration" "Trials"], string(app.CopyTable.Data.Properties.VariableNames))));
            [~, zn, zx] = fileparts(z);
            tc.verifyEqual(app.CopyTable.Data.Impedance, [zn + zx; ""; zn + zx; ""; ""], ...
                "the Impedance column names each recording's impedance file (the day's one for both), none for an ePsych file alone");
            tc.verifyTrue(contains(string(app.CopyLogArea.Value{end}), "1 paired"));

            app.CopySubjectField.Value = '';                 % blank: every subject, one here
            app.onCopyFind();
            tc.verifyEqual(app.CopySessions.Status, T.Status);
            logLines = string(app.CopyLogArea.Value);        % each after its time stamp
            tc.verifyTrue(any(contains(logLines, "  Find sessions: every subject, 2026-09-16")));
            tc.verifySubstring(logLines(end), "  Every subject: 1 subject(s), 260916 to 260916: 1 paired");

            amb = find(T.Status == "ambiguous", 1);
            app.onCopyTableEdited(struct('Indices', [amb 1], 'NewData', true));
            tc.verifyTrue(app.CopyTicked(amb), "an ambiguous row can be ticked by hand");
            app.onCopyTableEdited(struct('Indices', [5 1], 'NewData', true));
            tc.verifyTrue(app.CopyTicked(5), "an unpaired row can be ticked by hand");
            app.onCopyTableEdited(struct('Indices', [5 1], 'NewData', false));

            app.onCopyRun(true);
            others = setdiff(1:5, [1 amb]);
            tc.verifyEqual(app.CopyStatus([1 amb]), ["planned"; "planned"]);
            tc.verifyEqual(app.CopyStatus(others), strings(3, 1), "only the ticked rows");
            tc.verifyFalse(isfolder(tc.Dest), "preview writes nothing");

            tc.assumeTrue(ispc, "robocopy needs Windows");
            app.onCopyRun(false);
            tc.verifyNotEmpty(app.CopyJob, "the copy runs in the background");
            tc.verifyEqual(app.CopyStatus(1), "copying");
            tc.verifyEqual(string(app.CopyRunButton.Text), "Cancel copy");
            tc.verifyEqual(string(app.CopyFindButton.Enable), "off");
            tc.waitForCopy(app);
            tc.verifyEqual(string(app.CopyRunButton.Text), "Copy selected");
            tc.verifyEqual(string(app.CopyFindButton.Enable), "on");
            tc.verifyEqual(app.CopyStatus(1), "copied", app.CopyMessage(1));
            tc.verifyEqual(app.CopyStatus(amb), "copied", app.CopyMessage(amb));
            tc.verifyTrue(isfile(fullfile(T.DestDir(amb), "session_manifest.json")));
            tc.verifyTrue(isfile(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916_110907", "session_manifest.json")));
            tc.verifyEqual(app.CopyTable.Data.Result(1), "copied");
            p = AppPrefs.getpref(g, 'CopyOptions');
            tc.verifyEqual(string(p.destRoot), tc.Dest, "the Copy tab settings are preferences");
            tc.verifyEqual(p.minDurationMin, 2);
        end

        function appFindUsesTheProjectNamePattern(tc)
            % The Copy tab's Name pattern is the Project tab's (editing either
            % changes both), and Find sessions matches recording folders with
            % it too, so it finds what the project will scan.
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's
            p = tc.addIntan(tc.Subj, "Psychometric_260916_110907");
            tc.addEpsych(tc.Subj, "260916T110742");
            pattern = '{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}';

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig));
            tc.verifyEqual(app.CopyNamePatternField.Value, app.NamePatternField.Value, "the same at start");
            app.NamePatternField.Value = '{SubjectID}-{Date:yyMMdd}-{Time:HHmmss}';   % typed on the Project tab
            app.onNameTokensChanged();
            tc.verifyEqual(app.CopyNamePatternField.Value, app.NamePatternField.Value, "the Copy tab follows the Project tab");
            app.selectTab(app.TabCopy);
            app.CopyNamePatternField.Value = pattern;                            % typed on the Copy tab
            app.onNameTokensChanged(app.CopyNamePatternField);
            tc.verifyEqual(app.NamePatternField.Value, pattern, "the Project tab follows the Copy tab");
            tc.verifyEqual(string({app.NameTokenChecks.Text}), ["SubjectID" "Date" "Time"]);
            app.CopySubjectField.Value = char(tc.Subj);
            app.CopyFromDatePicker.Value = datetime(2026, 9, 16);
            app.CopyToDatePicker.Value = NaT;
            app.CopyEpsychRootField.Value = char(tc.Epsych);
            app.CopyRecordingRootsField.Value = char(tc.Intan);
            app.CopyDestRootField.Value = char(tc.Dest);
            app.onCopyFind();
            tc.verifyEqual(app.CopySessions.Status, "paired");
            tc.verifyEqual(app.CopySessions.RecordingDir, p);
        end

        function appStitchAndUnstitch(tc)
            % Select an Intan row and an ePsych-only row, Stitch, then Unstitch.
            g = EphysPipelineApp.PrefGroup;
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's

            tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);
            tc.addSession("260916T114000", 2);
            tc.addEpsych(tc.Subj, "260916T170000");

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig));
            app.selectTab(app.TabCopy);
            app.CopySubjectField.Value = char(tc.Subj);
            app.CopyFromDatePicker.Value = datetime(2026, 9, 16);
            app.CopyToDatePicker.Value = NaT;
            app.CopyEpsychRootField.Value = char(tc.Epsych);
            app.CopyRecordingRootsField.Value = char(tc.Intan);
            app.CopyDestRootField.Value = char(tc.Dest);
            app.CopyScanAfterCheckBox.Value = false;
            app.onCopyFind();
            found = app.CopySessions;
            tc.verifyEqual(found.Status, ["paired"; "epsych_only"; "epsych_only"]);

            app.CopyTable.Selection = [1 2];
            app.onCopyStitch();
            tc.verifyEqual(app.CopySessions.Status, ["stitched"; "epsych_only"]);
            tc.verifyEqual(app.CopyTicked, [true; false]);
            tc.verifyEqual(app.CopyTable.Data.("ePsych file")(1), ...
                tc.Subj + "_260916T110742.mat + " + tc.Subj + "_260916T114000.mat");
            tc.verifyTrue(startsWith(app.CopySummaryLabel.Text, "0 paired, 1 stitched"));

            app.onCopyRun(true);
            tc.verifyEqual(app.CopyStatus(1), "planned", app.CopyMessage(1));

            app.CopyTable.Selection = 1;
            app.onCopyUnstitch();
            tc.verifyEqual(app.CopySessions.Status, found.Status);
            tc.verifyEqual(app.CopySessions.EpsychFile, found.EpsychFile);
            tc.verifyEqual(app.CopyTicked, [true; false; false]);
            tc.verifyEqual(app.CopyStatus, strings(3, 1));
        end

        function appPairAndUnpair(tc)
            % Select an ambiguous recording and one of its ePsych files, Pair, then Unpair.
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's
            tc.addPair("260916T110742", "260916_110907");
            i = tc.addIntan(tc.Subj, "260916_150000");
            tc.addEpsych(tc.Subj, "260916T145900");
            e2 = tc.addEpsych(tc.Subj, "260916T150100");

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig));
            app.selectTab(app.TabCopy);
            app.CopySubjectField.Value = char(tc.Subj);
            app.CopyFromDatePicker.Value = datetime(2026, 9, 16);
            app.CopyToDatePicker.Value = NaT;
            app.CopyEpsychRootField.Value = char(tc.Epsych);
            app.CopyRecordingRootsField.Value = char(tc.Intan);
            app.CopyDestRootField.Value = char(tc.Dest);
            app.onCopyFind();
            found = app.CopySessions;
            tc.verifyEqual(found.Status, ["paired"; repmat("ambiguous", 3, 1)]);

            app.CopyTable.Selection = [find(found.RecordingDir == i), find(found.EpsychFile == e2)];
            app.CopyPairButton.ButtonPushedFcn(app.CopyPairButton, []);
            r = find(app.CopySessions.RecordingDir == i);
            tc.verifyEqual(app.CopySessions.EpsychFile(r), e2);
            tc.verifyEqual(sort(app.CopySessions.Status), ["ambiguous"; "paired"; "paired"]);
            tc.verifyEqual(app.CopyTicked, app.CopySessions.Status == "paired", "the paired row is ticked");
            tc.verifyEqual(app.CopyTable.Selection, r);

            app.onCopyRun(true);
            tc.verifyEqual(app.CopyStatus(r), "planned", app.CopyMessage(r));

            app.CopyTable.Selection = [1 r];   % row 1 was paired by Find sessions: left alone
            app.onCopyUnstitch();
            tc.verifyEqual(sort(app.CopySessions.EpsychFile), sort(found.EpsychFile));
            tc.verifyEqual(app.CopySessions.Status, found.Status);
            tc.verifyEqual(app.CopyTicked, found.Status == "paired");
        end

        function appRemembersRecentFolders(tc)
            % The root and destination boxes list the folders entered in
            % them, newest first, each once, at most 10; Forget removes
            % entries and leaves the box as it is; the lists are preferences.
            g = EphysPipelineApp.PrefGroup;
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig(isvalid(app.Fig))));
            f = app.CopyDestRootField;
            f.Items = {};
            for d = ["D:/A", "D:/B", " d:\a\ ", "D:/C"]
                f.Value = char(d);
                f.ValueChangedFcn(f, []);   % as when a folder is typed or picked
            end
            tc.verifyEqual(string(f.Items), ["D:/C" "d:\a\" "D:/B"], "newest first, the same folder once");
            tc.verifyEqual(string(f.Value), "D:/C");
            for k = 1:12
                f.Value = sprintf('E:/%d', k);
                app.rememberCopyFolder(f);
            end
            tc.verifyEqual(string(f.Items), "E:/" + string(12:-1:3), "at most 10");

            r = app.CopyRecordingRootsField;
            r.Items = {};
            r.Value = 'S:/intan; S:/oe';
            app.rememberCopyFolder(r);
            r.Value = 's:\intan;S:/OE/';
            app.rememberCopyFolder(r);
            r.Value = 'S:/intan';
            app.rememberCopyFolder(r);
            tc.verifyEqual(string(r.Items), ["S:/intan" "s:\intan;S:/OE/"], "whole lists, compared root by root");
            tc.verifyEqual(app.copyRecordingRoots(), "S:/intan");

            f.Value = 'E:/12';
            app.forgetCopyFolders(f, ["E:/12" "E:/5"]);
            tc.verifyEqual(string(f.Items), "E:/" + string([11:-1:6, 4 3]));
            tc.verifyEqual(string(f.Value), "E:/12", "the box keeps what it shows");
            p = AppPrefs.getpref(g, 'CopyOptions');
            tc.verifyEqual(string(p.destRootRecent), string(f.Items), "Forget saves the list at once");

            app.CopyEpsychRootField.Items = {};
            app.CopyEpsychRootField.Value = 'S:/epsych';
            tc.verifyEqual(app.copyPrecomputeSteps(), strings(1, 0), "the Precompute panel starts with nothing ticked");
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "pairing").Value = true;
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "artifacts").Value = true;
            app.CopyPrecomputeConfigField.Value = 'D:/configs/curate.json';
            app.CopyPrecomputeMaxField.Value = 30;
            app.CopyPrecomputeParallelCheckBox.Value = true;
            app.savePreferences();
            delete(app.Fig);
            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig(isvalid(app.Fig))));
            tc.verifyEqual(string(app.CopyDestRootField.Items), "E:/" + string([11:-1:6, 4 3]));
            tc.verifyEqual(string(app.CopyDestRootField.Value), "E:/12");
            tc.verifyEqual(string(app.CopyRecordingRootsField.Items), ["S:/intan" "s:\intan;S:/OE/"]);
            tc.verifyEmpty(app.CopyEpsychRootField.Items, "an emptied list stays empty");
            tc.verifyEqual(string(app.CopyEpsychRootField.Value), "S:/epsych");
            tc.verifyEqual(app.copyPrecomputeSteps(), ["pairing" "artifacts"], "the Precompute panel as it was left");
            tc.verifyEqual(string(app.CopyPrecomputeConfigField.Value), "D:/configs/curate.json");
            tc.verifyEqual(app.CopyPrecomputeMaxField.Value, 30);
            tc.verifyTrue(app.CopyPrecomputeParallelCheckBox.Value);
            [file, why] = app.copyPrecomputeConfig();
            tc.verifyEqual(file, "D:/configs/curate.json");
            tc.verifySubstring(why, "is not there");
        end

        function cancelStopsBeforeCopying(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, CancelFcn=@() true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "canceled");
            tc.verifySubstring(char(R.Message), 'before the copy started');
            tc.verifyFalse(isfolder(R.DestDir), "nothing is created for a canceled batch");
        end

        % ---------------------------------------------------------------- partial copies, manifests
        function aCopyStoppedPartWayIsNotPresent(tc)
            % robocopy gives a file its full size as soon as it starts it and
            % the source's time only once it has finished it: a copy stopped
            % part way has the right size, and only its time tells. It is
            % completed, never taken as present, and the check after a copy
            % looks at the time too.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.age(fullfile(tc.Root, "nas"), hours(1));
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            amp = fullfile(R.DestDir, "amplifier.dat");
            src = dir(fullfile(T.RecordingDir, "amplifier.dat"));
            tc.writeBytes(amp, zeros(1, src.bytes, 'uint8'));   % full size, zeros, the time of now

            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned", "not already present");
            tc.verifySubstring(char(R.Message), 'would complete a partial copy');
            tc.verifySubstring(char(R.Message), '4 of 5 file(s) already there, 293.0 KB to copy (amplifier.dat modified');
            tc.verifySubstring(char(R.Message), 'also one newer than its source', "the preview says a newer file here is replaced");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            fid = fopen(amp);
            got = fread(fid, inf, '*uint8');
            fclose(fid);
            tc.verifyEqual(got.', uint8(mod(0:300000, 256)), "the copy holds the source's bytes");

            touch = @(f) tc.touchIf(f, "amplifier.dat");
            R = copySessions(T, DestRoot=fullfile(tc.Root, "other"), DryRun=false, BeforeVerifyFcn=touch, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), 'VERIFICATION FAILED (amplifier.dat modified');
        end

        function robocopyEndedFromOutsideFailsTheSession(tc)
            % robocopy ended from outside (Task Manager, taskkill) exits with
            % code 1, as if it had copied everything: the engine sees the file
            % it did not finish, and the session fails rather than being
            % reported copied. Ended with code -1 (another program's Kill),
            % it fails too, rather than passing for a cancel. A later copy
            % completes it.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.age(fullfile(tc.Root, "nas"), hours(1));
            T = tc.find(tc.Subj, "260916");
            amp = fullfile(T.RecordingDir, "amplifier.dat");
            ends = {@(pid) system(sprintf('taskkill /F /PID %d', pid)), ...
                @(pid) System.Diagnostics.Process.GetProcessById(pid).Kill()};
            said = ["robocopy ended without finishing amplifier.dat", "robocopy failed (exit code -1)"];
            for k = 1:2
                lock = tc.lockFile(amp);                     % robocopy waits 5 s to try it again
                [R, job] = copySessions(T, DestRoot=tc.Dest, DryRun=false, Background=true, LogFcn=@(~) []);
                tc.assertEqual(R.CopyStatus, "copying");
                pid = [];
                t0 = tic;
                while isempty(pid) && toc(t0) < 20
                    pid = tc.robocopyFor(R.DestDir);
                end
                tc.assertNotEmpty(pid, "the session's robocopy was not found");
                ends{k}(pid);
                lock.Dispose();
                polls = 0;
                while ~job.Done
                    pause(0.1);
                    [R, job] = copySessions(job);
                    polls = polls + 1;
                    tc.assertLessThan(polls, 600, "the copy never finished");
                end
                tc.verifyEqual(R.CopyStatus, "failed", R.Message);
                tc.verifySubstring(char(R.Message), char(said(k)));
                m = jsondecode(fileread(fullfile(R.DestDir, "session_manifest.json")));
                tc.verifyEqual(string(m.copy.status), "failed");
            end

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
        end

        function aStaleLookingHeartbeatIsNotADeadEngine(tc)
            % After the computer slept, the engine's heartbeat is old by the
            % clock until the engine beats again. Only a beat that stops
            % changing while MATLAB watches means the engine is gone.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            lock = tc.lockFile(fullfile(T.RecordingDir, "amplifier.dat"));   % robocopy waits 5 s to retry it
            [~, job] = copySessions(T, DestRoot=tc.Dest, DryRun=false, Background=true, LogFcn=@(~) []);
            beat = fullfile(job.Dir, "copy_heartbeat");
            t0 = tic;
            while ~isfile(beat) && toc(t0) < 20
                pause(0.02);
            end
            tc.assertTrue(isfile(beat), "the engine never beat");
            ms = posixtime(datetime('now', 'TimeZone', 'local') - minutes(10)) * 1000;
            tc.assertTrue(java.io.File(beat).setLastModified(ms), "cannot set the time of " + beat);
            [R, job] = copySessions(job);
            tc.verifyEqual(R.CopyStatus, "copying", "a beat 10 min old by the clock is not a dead engine");
            lock.Dispose();
            polls = 0;
            while ~job.Done
                pause(0.1);
                [R, job] = copySessions(job);
                polls = polls + 1;
                tc.assertLessThan(polls, 600, "the copy never finished");
            end
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
        end

        function freeSpaceCountsWhatIsLeftToCopy(tc)
            % A session larger than the free space, all but a few files
            % already copied, is resumed; one complete but not yet
            % checksummed needs no space at all. Only copying it afresh is
            % refused. (Sparse files: they take no space. Every copy here is
            % canceled once checked, before anything is copied.)
            tc.assumeTrue(ispc, "sparse files and robocopy need Windows");
            [~, i] = tc.addPair("260916T110742", "260916_110907");
            free = double(java.io.File(tc.Root).getUsableSpace());
            tc.assumeGreaterThan(free, 0, "the free space cannot be read");
            bytes = free + 10 * 2^30;
            amp = fullfile(i, "amplifier.dat");
            delete(amp);
            tc.sparseFile(amp, bytes);
            T = tc.find(tc.Subj, "260916");

            fresh = fullfile(tc.Root, "fresh");
            tc.verifyError(@() copySessions(T, DestRoot=fresh, DryRun=false, CancelFcn=@() true, LogFcn=@(~) []), ...
                'copySessions:InsufficientSpace');
            tc.verifyFalse(isfolder(fresh), "nothing is written");

            dest = T.DestDir;
            mkdir(dest);
            tc.sparseFile(fullfile(dest, "amplifier.dat"), bytes);
            tc.sameTime(fullfile(dest, "amplifier.dat"), amp);   % finished, as robocopy leaves it
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned");
            tc.verifySubstring(char(R.Message), '1 of 5 file(s) already there');
            tc.verifyFalse(contains(R.Message, "not enough free space"), R.Message);
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, CancelFcn=@() true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "canceled", "checked, not refused");

            ms = java.io.File(amp).lastModified() + 3600e3;   % not finished: copied again, whole
            tc.assertTrue(java.io.File(fullfile(dest, "amplifier.dat")).setLastModified(ms));
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifySubstring(char(R.Message), 'not enough free space');

            tc.sameTime(fullfile(dest, "amplifier.dat"), amp);
            [~, en, ex] = fileparts(T.EpsychFile);
            for f = ["abc.txt", "info.rhd", fullfile("sub", "nested.bin"), en + ex]
                from = fullfile(i, f);
                if f == en + ex; from = T.EpsychFile; end
                if ~isfolder(fileparts(fullfile(dest, f))); mkdir(fileparts(fullfile(dest, f))); end
                copyfile(from, fullfile(dest, f));
                tc.sameTime(fullfile(dest, f), from);
            end
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", CancelFcn=@() true, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "canceled", "a checksum pass needs no space");
        end

        function cancelWhileChecksummingIsCanceled(tc)
            % A cancel during the SHA-256 pass stops it part way through a
            % big file, and the session is reported canceled, not failed.
            % The copy was complete before, so its manifest is kept.
            tc.assumeTrue(ispc, "sparse files and robocopy need Windows");
            [~, i] = tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            manifest = fileread(R.ManifestFile);
            amp = fullfile(i, "amplifier.dat");   % 20 GB each side: about 25 s of checksums
            delete(amp);
            tc.sparseFile(amp, 20 * 2^30);
            delete(fullfile(R.DestDir, "amplifier.dat"));
            tc.sparseFile(fullfile(R.DestDir, "amplifier.dat"), 20 * 2^30);
            tc.sameTime(fullfile(R.DestDir, "amplifier.dat"), amp);
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.assertEqual(R.CopyStatus, "already_present", "robocopy must have nothing to copy: " + R.Message);

            seen = containers.Map('KeyType', 'char', 'ValueType', 'any');
            t0 = tic;
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", ...
                ProgressFcn=@(~, ~, info) noteVerifying(seen, info), CancelFcn=@() isKey(seen, 'verifying'), ...
                LogFcn=@(~) []);
            tc.verifyLessThan(toc(t0), 12, "the checksum of a big file stops part way");
            tc.verifyEqual(R.CopyStatus, "canceled", R.Message);
            tc.verifySubstring(char(R.Message), 'canceled while checksumming');
            tc.verifyEqual(fileread(fullfile(R.DestDir, "session_manifest.json")), manifest, ...
                "the manifest of the finished copy is kept");
        end

        function aSessionFolderNeverGetsASecondBehaviorFile(tc)
            % A session copied with its first ePsych file alone is not
            % stitched into, and one copied stitched does not take the single
            % file: the folder would hold two behavior files, and Scan would
            % associate neither. The manifest keeps the pairing the folder was
            % copied with; removing the other file by hand lets the copy go.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            e1 = tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);
            tc.addSession("260916T114000", 2);
            T = tc.find(tc.Subj, "260916");
            tc.assertEqual(T.Status, ["paired"; "epsych_only"]);
            S = stitchCopySessions(T, [1 2]);
            [~, n1, x1] = fileparts(e1);
            single = n1 + x1;
            stitched = n1 + "_stitched.mat";

            R = copySessions(T(1, :), DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            for dryRun = [true false]
                R = copySessions(S, DestRoot=tc.Dest, DryRun=dryRun, LogFcn=@(~) []);
                tc.verifyEqual(R.CopyStatus, "failed");
                tc.verifySubstring(char(R.Message), char("already holds " + single + ...
                    " from an earlier paired copy; remove it by hand first"));
            end
            tc.verifyFalse(isfile(fullfile(R.DestDir, stitched)), "no stitched file next to the single one");
            m = jsondecode(fileread(fullfile(R.DestDir, "session_manifest.json")));
            tc.verifyEqual(string(m.pairingStatus), "paired");

            delete(fullfile(R.DestDir, single));
            R = copySessions(S, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            tc.verifyEqual(height(findEpsychSessions(R.DestDir, Recursive=false)), 1);

            other = fullfile(tc.Root, "other");
            R = copySessions(S, DestRoot=other, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            R = copySessions(T(1, :), DestRoot=other, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "failed");
            tc.verifySubstring(char(R.Message), char("already holds " + stitched + " from an earlier stitched copy"));
            tc.verifyFalse(isfile(fullfile(R.DestDir, single)), "no single file next to the stitched one");
            m = jsondecode(fileread(fullfile(R.DestDir, "session_manifest.json")));
            tc.verifyEqual(string(m.pairingStatus), "stitched");
        end

        function manifestsAreWrittenAndKept(tc)
            % A session found complete gets a manifest when it has none, or
            % only one of a copy that did not finish; the manifest of a
            % finished copy is kept, and with Verify="hash" checksums that it
            % already records are not taken again.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            f = R.ManifestFile;
            first = fileread(f);

            phases = containers.Map('KeyType', 'double', 'ValueType', 'any');
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", ...
                ProgressFcn=@(~, ~, info) appendLog(phases, info.Phase), LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            tc.verifySubstring(char(R.Message), 'checksummed when it was copied');
            tc.verifyFalse(any(string(phases.values) == "verifying"), "no file is read again");
            tc.verifyEqual(fileread(f), first, "the manifest of the copy is kept");

            delete(f);
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            tc.assertTrue(isfile(f), "a session found complete gets its manifest");
            m = jsondecode(fileread(f));
            tc.verifyEqual(string(m.copy.status), "already_present");

            m.copy.status = "canceled";
            writeJsonFile(f, m);
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            m = jsondecode(fileread(f));
            tc.verifyEqual(string(m.copy.status), "already_present", "the manifest of a canceled copy is replaced");

            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "already_present", R.Message);
            tc.verifySubstring(char(R.Message), 'hash check', "no checksums recorded yet: they are taken");
            R = copySessions(T, DestRoot=tc.Dest, DryRun=false, Verify="hash", LogFcn=@(~) []);
            tc.verifySubstring(char(R.Message), 'checksummed when it was copied', "and then recorded");
        end

        % ---------------------------------------------------------------- still changing, in flight
        function quietTimeLeavesAChangingSessionForLater(tc)
            % A session whose source changed within MinQuietTime may still be
            % being recorded or synced: it is left for a later copy. A folder
            % counts as well as a file, since removing a file changes it.
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            quiet = @() copySessions(T, DestRoot=tc.Dest, MinQuietTime=minutes(15), LogFcn=@(~) []);
            R = quiet();
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.verifySubstring(char(R.Message), 'still being written');

            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned", "no quiet time by default");
            tc.age(fullfile(tc.Root, "nas"), hours(1));
            R = quiet();
            tc.verifyEqual(R.CopyStatus, "planned", R.Message);

            delete(fullfile(T.RecordingDir, "sub", "nested.bin"));   % only a folder changes
            R = quiet();
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.age(fullfile(tc.Root, "nas"), hours(1));
            tc.addEpsych(tc.Subj, "260916T110742");              % the ePsych file rewritten
            R = quiet();
            tc.verifyEqual(R.CopyStatus, "skipped");
        end

        function aSessionAnotherCopyIsWritingIsLeftAlone(tc)
            % A batch in another MATLAB (or a scheduled copy) writing the same
            % session folder: this one leaves it alone until that batch is over.
            tc.addPair("260916T110742", "260916_110907");
            T = tc.find(tc.Subj, "260916");
            job = tc.fakeBatch(T.DestDir);
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "skipped");
            tc.verifySubstring(char(R.Message), 'another copy (started 2026-09-18 10:00)');

            tc.age(job, minutes(5));   % its heartbeat stopped: that batch is gone
            R = copySessions(T, DestRoot=tc.Dest, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "planned", R.Message);
        end

        % ---------------------------------------------------------------- scheduled copy
        function scheduledCopyTakesTheNewPairedSessions(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.addPair("260915T090000", "260915_090130");      % yesterday
            tc.addPair("260910T090000", "260910_090130");      % before the days searched
            tc.addIntan(tc.Subj, "260916_150000");             % ambiguous: two ePsych files 60 s either side
            tc.addEpsych(tc.Subj, "260916T145900");
            tc.addEpsych(tc.Subj, "260916T150100");
            tc.addEpsych(tc.Subj, "260916T170000");            % ePsych only
            mkdir(tc.Dest);
            s = tc.schedule(LookBackDays=2);
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16, 13, 0, 0), LogFcn=@(~) []);
            tc.verifyEmpty(out.Errors);
            tc.verifyEqual(out.Days, datetime(2026, 9, [15 16]));
            S = out.Sessions;
            tc.verifyEqual(S.Session(S.Status == "copied"), tc.Subj + ["_260915_090130"; "_260916_110907"]);
            tc.verifyEqual(nnz(S.Status == "ambiguous"), 3);
            tc.verifyEqual(S.Status(S.Session == tc.Subj + "_260916T170000"), "unpaired");
            tc.verifyTrue(all(S.Message ~= ""));
            tc.verifyFalse(isfolder(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260910_090130")), ...
                "a day before the ones searched");
            tc.verifyFalse(isfolder(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916_150000")), "never an ambiguous one");

            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(CopySchedule.countText(out.Sessions.Status), "2 already present, 3 ambiguous, 1 unpaired.");
        end

        function scheduledCopyWaitsForAQuietSource(tc)
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            mkdir(tc.Dest);
            s = tc.schedule(QuietMin=15);
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "skipped");
            tc.verifySubstring(char(out.Sessions.Message), 'still being written');
            tc.age(fullfile(tc.Root, "nas"), hours(1));
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);
        end

        function scheduledCopyLeavesSessionsToStitchToAPerson(tc)
            % A paired recording with another ePsych file that starts during
            % it: ePsych was restarted, and the files are stitched by hand.
            [i, R] = tc.addSyntheticIntan("260916_110907");
            tc.addEpsych(tc.Subj, "260916T110742");            % 85 s before: paired
            later = datetime(2026, 9, 16, 11, 9, 7) + seconds(floor(R.duration / 2));
            tc.assertGreaterThan(later, datetime(2026, 9, 16, 11, 9, 7), "the recording is long enough to start a file in");
            tc.addEpsych(tc.Subj, string(later, 'yyMMdd''T''HHmmss'));
            mkdir(tc.Dest);
            s = tc.schedule(MinDurationMin=0, MaxLagMin=0);
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, ["needs_stitching"; "needs_stitching"]);
            [~, name] = fileparts(i);
            tc.verifySubstring(char(out.Sessions.Message(1)), char(name + " has more than one ePsych file"));
            tc.verifyFalse(isfolder(fullfile(tc.Dest, tc.Subj)), "nothing is copied");
        end

        function scheduledCopyKeepsAHandStitchedCopy(tc)
            % Copying the paired row would put a second behavior file next
            % to the stitched one; the session is left as it was copied.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.addSession("260916T110742", 3);
            tc.addSession("260916T114000", 2);
            T = tc.find(tc.Subj, "260916");
            R = copySessions(stitchCopySessions(T, [1 2]), DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(R.CopyStatus, "copied", R.Message);
            out = CopySchedule.copyNew(tc.schedule(), Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, ["stitched_by_hand"; "unpaired"]);
            [~, n, x] = fileparts(T.EpsychFile(1));
            tc.verifyFalse(isfile(fullfile(R.DestDir, n + x)), "still one behavior file in the session folder");
        end

        function scheduledCopyDoesNotAskToStitchAStitchedSession(tc)
            % A restarted session is reported as needing stitching until a
            % person stitches and copies it; then both of its rows are the
            % copy made by hand, not a session still to stitch.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            [~, R] = tc.addSyntheticIntan("260916_110907");
            tc.addSession("260916T110742", 3);                 % 85 s before: paired
            later = datetime(2026, 9, 16, 11, 9, 7) + seconds(floor(R.duration / 2));
            tc.addSession(string(later, 'yyMMdd''T''HHmmss'), 2);   % ePsych restarted
            mkdir(tc.Dest);
            s = tc.schedule(MinDurationMin=0, MaxLagMin=0);
            day = datetime(2026, 9, 16);
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, ["needs_stitching"; "needs_stitching"]);
            T = tc.find(tc.Subj, "260916", 'MinRecordingDuration', minutes(0), 'MaxLagTime', minutes(0));
            C = copySessions(stitchCopySessions(T, [1 2]), DestRoot=tc.Dest, DryRun=false, LogFcn=@(~) []);
            tc.verifyEqual(C.CopyStatus, "copied", C.Message);
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, ["stitched_by_hand"; "stitched_by_hand"]);
        end

        function scheduledCopyAddsTheEpsychFileOfARecordingCopiedAlone(tc)
            % A recording copied on its own before its ePsych file existed
            % gains that file once it pairs; the paired copy is then left
            % alone, and so is a recording-only copy cleaned up since.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addIntan(tc.Subj, "260916_110907");
            mkdir(tc.Dest);
            s = tc.schedule(IncludeUnpaired=true);
            day = datetime(2026, 9, 16);
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);
            f = tc.addEpsych(tc.Subj, "260916T110742");        % 85 s before: now paired
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);
            [~, n, x] = fileparts(f);
            tc.verifyTrue(isfile(fullfile(out.Sessions.DestDir, n + x)), "the ePsych file is added");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "already_present");

            % the same, but Clean up has been at the recording-only copy
            tc.addIntan(tc.Subj, "260916_150000");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            alone = out.Sessions.Session == tc.Subj + "_260916_150000";
            tc.verifyEqual(out.Sessions.Status(alone), "copied", out.Sessions.Message(alone));
            dest = out.Sessions.DestDir(alone);
            writeJsonFile(fullfile(dest, tc.Subj + "_260916_150000_cleanup.json"), ...
                struct('schema', "ephys-local-cleanup/2"));
            tc.addEpsych(tc.Subj, "260916T145900");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            alone = out.Sessions.DestDir == dest;
            tc.verifyEqual(out.Sessions.Status(alone), "already_present");
            tc.verifySubstring(char(out.Sessions.Message(alone)), 'cleaned up since');
        end

        function scheduledCopyNeverCopiesFilesBack(tc)
            % A file missing from a session copied before was removed on
            % purpose (Clean up) or by hand: a run leaves the session as it
            % is. A copy that did not finish is completed, unless Clean up has
            % removed files from it since.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            mkdir(tc.Dest);
            s = tc.schedule();
            day = datetime(2026, 9, 16);
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);
            dest = out.Sessions.DestDir;
            amp = fullfile(dest, "amplifier.dat");
            delete(amp);                                     % as Clean up removes a raw file
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "already_present");
            tc.verifySubstring(char(out.Sessions.Message), 'already copied (its session_manifest.json says copied)');
            tc.verifyFalse(isfile(amp), "the file is not copied back");

            f = fullfile(dest, "session_manifest.json");
            m = jsondecode(fileread(f));
            m.copy.status = "canceled";                     % a copy that did not finish ...
            writeJsonFile(f, m);
            record = fullfile(dest, out.Sessions.Session + "_cleanup.json");
            writeJsonFile(record, struct('schema', "ephys-local-cleanup/2"));   % ... cleaned up since
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "already_present");
            tc.verifySubstring(char(out.Sessions.Message), 'cleaned up since');
            tc.verifyFalse(isfile(amp), "the file is not copied back");

            delete(record);
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);
            tc.verifyTrue(isfile(amp), "an unfinished copy is completed");
        end

        function scheduledCopyReportsWhatStopsIt(tc)
            tc.addPair("260916T110742", "260916_110907");
            s = tc.schedule();                                % the destination is not there
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifyEqual(height(out.Sessions), 0);
            tc.verifySubstring(char(out.Errors), 'does not exist (is its disk connected?)');
            tc.verifyFalse(isfolder(tc.Dest), "a missing destination is not created");

            mkdir(tc.Dest);
            s.EpsychRoot = fullfile(tc.Root, "not_mounted");
            out = CopySchedule.copyNew(s, Today=datetime(2026, 9, 16), LogFcn=@(~) []);
            tc.verifySubstring(char(out.Errors), 'Folder not found');
        end

        function scheduledCopyFindsNewSubjects(tc)
            % A pattern is matched against the subject folders on every run,
            % so a subject whose folder appears later is copied too; "*" is
            % every subject.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addPair("260916T110742", "260916_110907");
            tc.addEpsych("SUBJ-ID-999", "260916T120000");
            tc.addIntan("SUBJ-ID-999", "260916_120100");
            mkdir(tc.Dest);
            day = datetime(2026, 9, 16);
            s = tc.schedule(Subjects="SUBJ-ID-12*");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Subject, tc.Subj);
            tc.verifyEqual(out.Sessions.Status, "copied", out.Sessions.Message);

            other = "SUBJ-ID-120";                               % a new subject
            tc.addEpsych(other, "260916T130000");
            tc.addIntan(other, "260916_130100");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Subject, [other; tc.Subj]);
            tc.verifyEqual(out.Sessions.Status, ["copied"; "already_present"], strjoin(out.Sessions.Message, newline));
            tc.verifyTrue(isfolder(fullfile(tc.Dest, other, other + "_260916_130100")));
            tc.verifyFalse(isfolder(fullfile(tc.Dest, "SUBJ-ID-999")), "a subject the pattern does not match");

            out = CopySchedule.copyNew(tc.schedule(Subjects="*"), Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Subject, [other; tc.Subj; "SUBJ-ID-999"]);
            tc.verifyEqual(out.Sessions.Status, ["already_present"; "already_present"; "copied"], ...
                strjoin(out.Sessions.Message, newline));
        end

        function runTaskKeepsALogAndASummary(tc)
            % What the Windows task runs: the settings from a file, every line
            % appended to a log, last_run.json, and MATLAB's exit code.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            stamp = string(datetime('today'), 'yyMMdd');
            tc.addPair(stamp + "T090000", stamp + "_090130");
            mkdir(tc.Dest);
            folder = fullfile(tc.Root, "schedule");
            mkdir(folder);
            file = fullfile(folder, "schedule.json");
            writeJsonFile(file, tc.schedule(LookBackDays=1));

            tc.verifyEqual(CopySchedule.runTask(file), 0);
            L = jsondecode(fileread(fullfile(folder, "last_run.json")));
            tc.verifyEqual(string(L.State), "done");
            tc.verifyEqual(string(L.Sessions.Status), "copied");
            log = fileread(fullfile(folder, "copy_schedule.log"));
            tc.verifySubstring(log, 'Scheduled copy started: ' + tc.Subj);
            tc.verifySubstring(log, 'Scheduled copy done: 1 copied.');
            tc.verifyTrue(isfolder(fullfile(tc.Dest, tc.Subj, tc.Subj + "_" + stamp + "_090130")));

            rmdir(tc.Dest, 's');                              % its disk is not connected
            tc.verifyEqual(CopySchedule.runTask(file), 1);
            L = jsondecode(fileread(fullfile(folder, "last_run.json")));
            tc.verifyEqual(string(L.State), "failed");
            tc.verifySubstring(fileread(fullfile(folder, "copy_schedule.log")), 'Scheduled copy failed: the destination');
        end

        function scheduleSettingsAreChecked(tc)
            s = CopySchedule.normalize(struct('Subjects', 'A-1, B-2;C-3  A-1', 'EveryMin', "30"));
            tc.verifyEqual(s.Subjects, ["A-1", "B-2", "C-3"]);
            tc.verifyEqual(s.EveryMin, 30);
            tc.verifyEqual([s.RunWhen, s.Verify, s.IfExists], ["signed_in", "size", "resume"]);
            tc.verifyEqual(string(fieldnames(s)), string(fieldnames(CopySchedule.defaults())));
            s = CopySchedule.normalize(struct('Subjects', "SUBJ-ID-12*, A-?"));
            tc.verifyEqual(s.Subjects, ["SUBJ-ID-12*", "A-?"], "patterns");
            tc.verifyEqual(CopySchedule.subjectText(s.Subjects), "SUBJ-ID-12*, A-?");
            s = CopySchedule.normalize(struct('Subjects', "A-1 * B-2*"));
            tc.verifyEqual(s.Subjects, "*", "* takes in every other subject");
            tc.verifyEqual(CopySchedule.subjectText(s.Subjects), "every subject");
            bad = {struct('Subjects', ""), struct('Subjects', "A", 'EveryMin', 2), ...
                struct('Subjects', ".."), struct('Subjects', "A|*"), ...
                struct('Subjects', "A", 'LookBackDays', 1.5), struct('Subjects', "A/B"), ...
                struct('Subjects', "A", 'RunWhen', "sometimes"), struct('Subjects', "A", 'DestRoot', "")};
            for k = 1:numel(bad)
                tc.verifyError(@() CopySchedule.normalize(bad{k}), 'CopySchedule:BadSettings');
            end

            % Precompute: steps in their order, a config needed with them
            s = CopySchedule.normalize(struct('Subjects', "A"));
            tc.verifyEqual([numel(s.Precompute), s.PrecomputeMaxMin], [0, 120]);
            tc.verifyEqual([s.PrecomputeConfig, string(s.PrecomputeParallel)], ["", "false"]);
            s = CopySchedule.normalize(struct('Subjects', "A", 'Precompute', "artifacts, ICA", ...
                'PrecomputeConfig', " C:\cfg\p.json ", 'PrecomputeMaxMin', "30", 'PrecomputeParallel', 1));
            tc.verifyEqual(s.Precompute, ["ica" "artifacts"]);
            tc.verifyEqual([s.PrecomputeConfig, string(s.PrecomputeMaxMin)], ["C:\cfg\p.json", "30"]);
            tc.verifyTrue(s.PrecomputeParallel);
            bad = {struct('Subjects', "A", 'Precompute', "ica"), ...
                struct('Subjects', "A", 'Precompute', "sorting", 'PrecomputeConfig', "p.json"), ...
                struct('Subjects', "A", 'PrecomputeMaxMin', 0), struct('Subjects', "A", 'PrecomputeMaxMin', 721), ...
                struct('Subjects', "A", 'PrecomputeParallel', "yes")};
            for k = 1:numel(bad)
                tc.verifyError(@() CopySchedule.normalize(bad{k}), 'CopySchedule:BadSettings');
            end
        end

        function scheduledCopyPrecomputesTheCopiedSessions(tc)
            % With Precompute a run readies the copied sessions of its days
            % for curation after copying (SessionPrecompute.run); the next
            % run finds them ready; a precompute that cannot run does not
            % fail the copy.
            tc.assumeTrue(ispc, "robocopy needs Windows");
            tc.addSession("260916T110742", 4);
            tc.addSyntheticIntan("260916_110907");
            mkdir(tc.Dest);
            cfgFile = fullfile(tc.Root, "pipeline.json");
            cfg = EphysPipelineConfig();
            cfg.Project.OutputRoot = fullfile(tc.Root, "out");
            cfg.save(cfgFile);
            s = tc.schedule(MinDurationMin=0, Precompute=["pairing" "envelope"], PrecomputeConfig=cfgFile);
            day = datetime(2026, 9, 16, 13, 0, 0);
            lines = containers.Map('KeyType', 'double', 'ValueType', 'any');
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(m) appendLog(lines, m));
            tc.verifyEmpty(out.Errors);
            tc.verifyEqual(out.Sessions.Status, "copied");
            tc.verifyEqual(out.PrecomputeError, "");
            P = out.Precompute;
            tc.assertEqual(height(P), 1);
            session = string(fullfile(tc.Dest, tc.Subj, tc.Subj + "_260916_110907"));
            tc.verifyEqual(P.Session, session);
            tc.verifyEqual([P.Pairing P.ICA P.Artifacts P.Envelope], ["computed" "" "" "computed"], P.Message);
            logged = string(lines.values);
            tc.verifyTrue(any(startsWith(logged, "Precompute: trial pairing, overview envelope for 1 session(s)")));
            tc.verifyTrue(any(logged == "Precompute: 1 dataset(s): 2 computed."));

            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEqual(out.Sessions.Status, "already_present");
            tc.verifyEqual([out.Precompute.Pairing out.Precompute.Envelope], ["ready" "ready"], ...
                "a session of the days is checked again, and is current");

            s.PrecomputeConfig = fullfile(tc.Root, "gone.json");
            out = CopySchedule.copyNew(s, Today=day, LogFcn=@(~) []);
            tc.verifyEmpty(out.Errors, "the copy itself went well");
            tc.verifySubstring(out.PrecomputeError, "gone.json");
            tc.verifyEqual(height(out.Precompute), 0);
        end

        function taskDefinitionRunsMatlabInTheBackground(tc)
            file = fullfile(tc.Root, "sched", "schedule.json");
            xml = string(CopySchedule.taskXml(tc.schedule(EveryMin=30), "\ephys_analysis_test\t", file));
            for part = ["<Interval>PT30M</Interval>", "<MultipleInstancesPolicy>IgnoreNew<", ...
                    "<DisallowStartIfOnBatteries>false<", "<StopIfGoingOnBatteries>false<", ...
                    "<StartWhenAvailable>true<", "<LogonType>InteractiveToken<", ...
                    "<Command>" + fullfile(matlabroot, "bin", "win64", "MATLAB.exe") + "<", ...
                    "-sd """ + fileparts(file) + """ -batch", "exit(CopySchedule.runTask('" + file + "'))"]
                tc.verifySubstring(xml, part);
            end
            start = datetime(regexp(xml, '<StartBoundary>([^<]+)<', 'tokens', 'once'), ...
                'InputFormat', "yyyy-MM-dd'T'HH:mm:ss");
            tc.verifyTrue(start > datetime('now') && start <= datetime('now') + minutes(30));
            tc.verifyEqual(mod(minutes(timeofday(start)), 30), 0, "runs are on the clock");

            xml = string(CopySchedule.taskXml(tc.schedule(RunWhen="always"), "\ephys_analysis_test\t", file));
            tc.verifySubstring(xml, "<LogonType>Password</LogonType>");
            f = fullfile(tc.Root, "task.xml");                 % well formed
            fid = fopen(f, 'w');
            fwrite(fid, replace(xml, "UTF-16", "UTF-8"), 'char');
            fclose(fid);
            doc = xmlread(f);
            tc.verifyEqual(doc.getElementsByTagName('Exec').getLength(), 1);
        end

        function uncPathOnlyForNetworkDrives(tc)
            tc.verifyEqual(CopySchedule.uncPath(tc.Root), tc.Root);
            tc.verifyEqual(CopySchedule.uncPath("\\server\share\x"), "\\server\share\x");
            tc.assumeTrue(ispc, "drive letters are Windows");
            net = actxserver('WScript.Network');
            drives = net.EnumNetworkDrives;
            letter = "";
            for k = 0:2:drives.Count - 1
                if drives.Item(k) ~= ""
                    letter = string(drives.Item(k));
                    remote = string(drives.Item(k + 1));
                    break
                end
            end
            tc.assumeNotEqual(letter, "", "no network drive is mapped here");
            tc.verifyEqual(CopySchedule.uncPath(letter + "/a/b"), strip(remote, "right", "\") + "\a\b");
        end

    end

    methods (Test, TestTags = {'Slow'})
        function scheduleRunsAsAWindowsTask(tc)
            % End to end: save creates the task, Run now has Windows start
            % MATLAB in the background, the run copies today's session and
            % reports, and remove takes the task away again. Tagged Slow (a
            % second MATLAB, polled for up to 5 min): run_all_tests'
            % ExcludeTag="Slow" leaves it out; CI runs it.
            tc.assumeTrue(ispc, "Task Scheduler needs Windows");
            tc.assumeNotEqual(string(getenv("RUNNER_ENVIRONMENT")), "github-hosted", ...
                "on a GitHub-hosted runner the MATLAB that Task Scheduler starts exits before running any code " + ...
                "(most likely unlicensed: only the MATLAB the MathWorks action starts is licensed there)");
            stamp = string(datetime('today'), 'yyMMdd');
            tc.addPair(stamp + "T090000", stamp + "_090130");
            mkdir(tc.Dest);
            sch = tc.testSchedule("task");
            s = sch.save(tc.schedule(LookBackDays=1, EveryMin=720));
            st = sch.status();
            tc.verifyTrue(st.Scheduled && st.Enabled && ~st.Running);
            tc.verifyEqual([st.RunWhen, st.Problem], ["signed_in", ""]);
            tc.verifyEqual(st.EveryMin, 720);
            tc.verifyTrue(st.NextRun > datetime('now') && st.NextRun <= datetime('now') + hours(12));
            tc.verifyEqual(s.Code, string(fileparts(which('CopySchedule'))));
            tc.verifyTrue(isfile(fullfile(sch.Folder, "startup.m")));
            tc.verifyEqual(sch.read(), s);

            sch.startNow();
            t0 = tic;
            while toc(t0) < 300
                pause(2);
                st = sch.status();
                if ~st.Running && ~isempty(st.LastRun) && st.LastRun.State ~= "running"; break; end
            end
            tc.assertFalse(st.Running, "the scheduled run did not finish in 5 min");
            logFile = fullfile(sch.Folder, "matlab.log");   % deleted with the test's folder: quote it
            logText = "(no matlab.log)";
            if isfile(logFile); logText = string(fileread(logFile)); end
            tc.verifyEqual(st.LastResult, 0, "MATLAB's exit code reaches Task Scheduler; " + logFile + ": " + logText);
            tc.assertNotEmpty(st.LastRun, "the run wrote no last_run.json; " + logFile + ": " + logText);
            tc.verifyEqual(st.LastRun.State, "done");
            tc.verifyEqual(st.LastRun.Sessions.Status, "copied");
            tc.verifyTrue(isfile(fullfile(tc.Dest, tc.Subj, tc.Subj + "_" + stamp + "_090130", "session_manifest.json")));

            sch.remove();
            st = sch.status();
            tc.verifyFalse(st.Scheduled);
            tc.verifyEmpty(st.Settings);
            tc.verifyNotEmpty(st.LastRun, "the last run's summary is kept");
        end
    end

    methods (Test)
        function appSchedulesACopy(tc)
            % The Copy tab's Scheduled copy panel: Save with the tab's roots
            % and the Subject ID, the status line, Remove.
            tc.assumeTrue(ispc, "Task Scheduler needs Windows");
            g = EphysPipelineApp.PrefGroup;
            tc.applyFixture(AppPrefsFixture);   % preferences in a temporary file, never the user's

            app = EphysPipelineApp;
            tc.addTeardown(@() delete(app.Fig));
            sch = tc.testSchedule("app");
            app.CopyScheduler = sch;
            app.refreshCopySchedule(Fill=true);
            tc.verifySubstring(app.CopyScheduleStatusLabel.Text, 'Not scheduled.');
            tc.verifyEqual(string(app.CopyScheduleRunNowButton.Enable), "off");

            app.selectTab(app.TabCopy);
            app.CopySubjectField.Value = char(tc.Subj);
            app.CopyEpsychRootField.Value = char(tc.Epsych);
            app.CopyRecordingRootsField.Value = char(tc.Intan);
            app.CopyDestRootField.Value = char(tc.Dest);
            app.CopyScheduleSubjectsField.Value = '';          % blank: the Subject ID above
            app.CopyScheduleEveryField.Value = 30;
            app.CopyScheduleDaysField.Value = 2;
            app.NamePatternField.Value = '{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}';
            app.onCopyScheduleSave();
            s = sch.read();
            tc.assertNotEmpty(s, "the schedule was not saved");
            tc.verifyEqual([s.Subjects, s.DestRoot, s.EpsychRoot], [tc.Subj, tc.Dest, tc.Epsych]);
            tc.verifyEqual(s.NamePattern, "{SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}", "the Project tab's Name pattern");
            tc.verifySubstring(string(app.CopyScheduleStatusLabel.Tooltip), ...
                "Recording folders named {SubjectID}_*_{Date:yyMMdd}_{Time:HHmmss}, or as a recording format names them");
            tc.verifyEqual([s.EveryMin, s.LookBackDays, s.QuietMin], [30, 2, 15]);
            tc.verifyEqual(string(app.CopyScheduleSubjectsField.Value), tc.Subj, "the panel shows what is saved");
            txt = string(app.CopyScheduleStatusLabel.Text);
            tc.verifySubstring(txt, "Every 30 min, while you are signed in: " + tc.Subj + " to " + tc.Dest);
            tc.verifySubstring(txt, "Next run");
            tc.verifySubstring(txt, "Not run yet.");
            tc.verifyEqual(string(app.CopyScheduleRunNowButton.Enable), "on");
            tc.verifySubstring(string(app.CopyLogArea.Value{end}), "Scheduled copy saved");
            tc.verifyEmpty(s.Precompute, "nothing ticked on the Precompute panel");

            % the Precompute panel: its steps, config and time limit go with the schedule
            cfgFile = fullfile(tc.Root, "pipeline.json");
            cfg = EphysPipelineConfig();
            cfg.save(cfgFile);
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "ica").Value = true;
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "envelope").Value = true;
            app.CopyPrecomputeConfigField.Value = char(cfgFile);
            app.CopyPrecomputeMaxField.Value = 45;
            app.onCopyScheduleSave();
            s = sch.read();
            tc.verifyEqual(s.Precompute, ["ica" "envelope"]);
            tc.verifyEqual([s.PrecomputeConfig, string(s.PrecomputeMaxMin)], [string(cfgFile), "45"]);
            tc.verifyFalse(s.PrecomputeParallel);
            tc.verifySubstring(string(app.CopyScheduleStatusLabel.Tooltip), ...
                "Then precomputes ICA fit, overview envelope, for 45 min at most, with " + cfgFile);
            tc.verifySubstring(strjoin(string(app.CopyLogArea.Value), newline), ...
                "Each run then precomputes ICA fit, overview envelope for curation, for 45 min at most");
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "ica").Value = false;
            app.CopyPrecomputeStepBoxes(SessionPrecompute.Steps == "envelope").Value = false;

            app.CopySubjectField.Value = '';                   % blank both: every subject
            app.CopyScheduleSubjectsField.Value = '';
            app.onCopyScheduleSave();
            s = sch.read();
            tc.verifyEqual(s.Subjects, "*");
            tc.verifyEqual(string(app.CopyScheduleSubjectsField.Value), "*");
            tc.verifySubstring(string(app.CopyScheduleStatusLabel.Text), ": every subject to " + tc.Dest);

            app.onCopyScheduleRemove();
            st = sch.status();
            tc.verifyFalse(st.Scheduled);
            tc.verifySubstring(app.CopyScheduleStatusLabel.Text, 'Not scheduled.');
        end
    end

    methods
        function s = schedule(tc, varargin)
            %schedule  Scheduled-copy settings for this tree; name-value pairs override.
            %   QuietMin is 0: the tree has just been written.
            s = CopySchedule.defaults();
            s.Subjects = tc.Subj;
            s.EpsychRoot = tc.Epsych;
            s.RecordingRoots = tc.Intan;
            s.DestRoot = tc.Dest;
            s.QuietMin = 0;
            for k = 1:2:numel(varargin)
                s.(varargin{k}) = varargin{k + 1};
            end
        end

        function sch = testSchedule(tc, label)
            %testSchedule  A schedule of its own for a test, removed when the test ends.
            sch = CopySchedule(Folder=fullfile(tc.Root, "schedule_" + label), ...
                TaskName="\ephys_analysis_test\Copy sessions " + label + " " + feature('getpid'));
            tc.addTeardown(@() sch.remove());
        end

        function d = jobsFolder(~)
            %jobsFolder  Where copySessions keeps the job folders of batches in flight.
            base = string(getenv('LOCALAPPDATA'));
            if base == ""; base = string(tempdir); end
            d = fullfile(base, "ephys_analysis", "copy_jobs");
        end

        function folder = fakeBatch(tc, dest)
            %fakeBatch  The job folder of a batch writing DEST, as another MATLAB keeps it.
            [~, name] = fileparts(tempname);
            folder = fullfile(tc.jobsFolder(), "test_" + name);
            mkdir(folder);
            tc.addTeardown(@() rmdir(folder, 's'));
            spec = struct('version', 1, 'started', "2026-09-18 10:00", 'pid', 1, ...
                'sessions', {{struct('index', 1, 'dest', dest)}});
            writeJsonFile(fullfile(folder, "copy_job.json"), spec);
            tc.writeBytes(fullfile(folder, "copy_heartbeat"), uint8('1'));
        end

        function age(tc, root, dt)
            %age  Set the modification time of ROOT and everything in it DT back.
            ms = posixtime(datetime('now', 'TimeZone', 'local') - dt) * 1000;
            D = dir(fullfile(root, '**', '*'));
            D = D(~strcmp({D.name}, '..'));
            for k = 1:numel(D)
                p = fullfile(D(k).folder, D(k).name);
                if strcmp(D(k).name, '.'); p = D(k).folder; end   % the folder itself
                tc.assertTrue(java.io.File(p).setLastModified(ms), "cannot set the time of " + p);
            end
        end

        function waitForCopy(tc, app, timeout)
            %waitForCopy  Pump the event queue until the app's copy timer is done.
            if nargin < 3; timeout = 120; end
            t0 = tic;
            while ~isempty(app.CopyJob) && toc(t0) < timeout
                pause(0.05);
                drawnow;
            end
            tc.assertEmpty(app.CopyJob, "the background copy did not finish in time");
        end

        function [T, S] = find(tc, subj, spec, varargin)
            [T, S] = findCopySessions(subj, spec, 'EpsychRoot', tc.Epsych, 'RecordingRoots', tc.Intan, ...
                'DestRoot', tc.Dest, 'LogFcn', @(~) [], varargin{:});
        end

        function f = addEpsych(tc, subj, stamp)
            f = tc.addFile(fullfile(tc.Epsych, subj, subj + "_" + stamp + ".mat"));
        end

        function d = addIntan(tc, subj, stamp)
            d = string(fullfile(tc.Intan, subj, subj + "_" + stamp));
            mkdir(d);
            tc.writeBytes(fullfile(d, "info.rhd"), uint8(1:100));
        end

        function f = addImpedance(tc, subj, stamp)
            %addImpedance  An Intan impedance file <subj>_<stamp>_impedance.csv beside the subject's recording folders.
            f = string(fullfile(tc.Intan, subj, subj + "_" + stamp + "_impedance.csv"));
            if ~isfolder(fileparts(f)); mkdir(fileparts(f)); end
            writelines(["Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms)," + ...
                "Impedance Phase at 1000 Hz (degrees),Series RC equivalent R (Ohms),Series RC equivalent C (Farads)"
                "A-000,A-000,Port A,1,3.51e+05,-72,1.10e+05,4.77e-10"
                "A-001,A-001,Port A,0,3.10e+05,-71,1.03e+05,5.44e-10"], f);
        end

        function [d, R] = addSyntheticOpenEphys(tc, name)
            %addSyntheticOpenEphys  An Open Ephys GUI session (Binary format) <Subj>_<name> under tc.OpenEphys.
            d = string(fullfile(tc.OpenEphys, tc.Subj, tc.Subj + "_" + name));
            R = makeSyntheticRecording(d, Subject=tc.Subj, Format="openephys-binary", ...
                NumChannels=2, NumTrials=4, Fs=2000, SortedOutput=false, Artifacts=false, WriteManifest=false);
            delete(R.behaviorFile);
        end

        function [d, R] = addSyntheticTDT(tc, stamp)
            %addSyntheticTDT  A TDT block <Subj>-<stamp> in the subject's tank under tc.TDT.
            d = string(fullfile(tc.TDT, tc.Subj, tc.Subj + "-" + stamp));
            R = makeSyntheticRecording(d, Subject=tc.Subj, Format="tdt", NumChannels=2, NumTrials=4, ...
                Fs=3051.7578125, SortedOutput=false, Artifacts=false, WriteManifest=false);
            delete(R.behaviorFile);
        end

        function [d, R] = addSyntheticIntan(tc, stamp)
            %addSyntheticIntan  An Intan folder with readable headers: a short synthetic recording.
            d = string(fullfile(tc.Intan, tc.Subj, tc.Subj + "_" + stamp));
            R = makeSyntheticRecording(d, Subject=tc.Subj, Format="one-file-per-signal", ...
                NumChannels=2, NumTrials=4, Fs=2000, SortedOutput=false, Artifacts=false, WriteManifest=false);
            delete(R.behaviorFile);
        end

        function [e, i] = addPair(tc, epsychStamp, intanStamp)
            %addPair  A session with a few Intan files, a subfolder and an empty subfolder.
            e = tc.addEpsych(tc.Subj, epsychStamp);
            i = tc.addIntan(tc.Subj, intanStamp);
            tc.writeBytes(fullfile(i, "amplifier.dat"), uint8(mod(0:300000, 256)));
            tc.writeBytes(fullfile(i, "abc.txt"), uint8('abc'));
            mkdir(fullfile(i, "sub"));
            tc.writeBytes(fullfile(i, "sub", "nested.bin"), uint8(7:77));
            mkdir(fullfile(i, "empty_sub"));
        end

        function f = addSession(tc, stamp, nTrials)
            %addSession  A real ePsych session file (Data + Info) starting at its name's time.
            f = string(fullfile(tc.Epsych, tc.Subj, tc.Subj + "_" + stamp + ".mat"));
            if ~isfolder(fileparts(f)); mkdir(fileparts(f)); end
            t0 = datetime(stamp, 'InputFormat', 'yyMMdd''T''HHmmss');
            Data = struct('TrialType', num2cell(mod(1:nTrials, 2)), 'TrialIndex', num2cell(1:nTrials), ...
                'computerTimestamp', num2cell(t0 + seconds(10 * (1:nTrials))));
            Info = struct('Subject', struct('Name', tc.Subj), 'StartTime', t0);
            save(f, 'Data', 'Info');
        end

        function f = addDaySession(~, folder, name, subject, startVec, nTrials)
            %addDaySession  An ePsych session file as ePsych saves it: Info.Name and Info.StartTime
            %   a date vector ([] leaves StartTime out); the name holds no time.
            f = string(fullfile(folder, name));
            if ~isfolder(folder); mkdir(folder); end
            Data = struct('TrialType', num2cell(mod(1:nTrials, 2)));
            Info = struct('BoxID', 1, 'Name', char(subject), 'Date', '16-Sep-2026');
            if ~isempty(startVec); Info.StartTime = startVec; end
            save(f, 'Data', 'Info');
        end

        function dropTrialIf(~, f, name)
            %dropTrialIf  Remove the last trial of a just-written stitched file named NAME (a BeforeVerifyFcn).
            [~, n, x] = fileparts(f);
            if n + x ~= name; return; end
            L = load(f, 'Data', 'Info');
            Data = L.Data(1:end-1);
            Info = L.Info;
            save(f, 'Data', 'Info');
        end

        function f = addFile(tc, f)
            f = string(f);
            if ~isfolder(fileparts(f)); mkdir(fileparts(f)); end
            tc.writeBytes(f, uint8('dummy ePsych'));
        end

        function writeBytes(~, f, bytes)
            fid = fopen(f, 'w');
            fwrite(fid, bytes, 'uint8');
            fclose(fid);
        end

        function touchIf(tc, f, name)
            %touchIf  Give a just-copied file named NAME the time of now (a BeforeVerifyFcn).
            [~, n, x] = fileparts(f);
            if n + x ~= name; return; end
            ms = posixtime(datetime('now', 'TimeZone', 'local')) * 1000;
            tc.assertTrue(java.io.File(f).setLastModified(ms), "cannot set the time of " + f);
        end

        function sameTime(~, f, like)
            %sameTime  Give file F the last write time of file LIKE, exactly, as robocopy does.
            System.IO.File.SetLastWriteTimeUtc(char(f), System.IO.File.GetLastWriteTimeUtc(char(like)));
        end

        function sparseFile(tc, f, bytes)
            %sparseFile  A file of BYTES zeros that takes no disk space (an NTFS sparse file).
            fclose(fopen(f, 'w'));
            [s1, o1] = system(sprintf('fsutil sparse setflag "%s"', f));
            [s2, o2] = system(sprintf('fsutil file seteof "%s" %d', f, bytes));
            tc.assumeEqual([s1 s2], [0 0], "cannot make a sparse file: " + o1 + o2);
        end

        function lock = lockFile(tc, f)
            %lockFile  Open F so that no other process can read it until LOCK.Dispose().
            %   robocopy then fails to open it and waits 5 s (/W:5) to try again.
            lock = System.IO.File.Open(char(f), System.IO.FileMode.Open, System.IO.FileAccess.Read, ...
                System.IO.FileShare.None);
            tc.addTeardown(@() lock.Dispose());
        end

        function pid = robocopyFor(~, dest)
            %robocopyFor  The process ID of a robocopy.exe copying into DEST ([] when none).
            NET.addAssembly('System.Management');
            q = System.Management.ManagementObjectSearcher( ...
                "SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name = 'robocopy.exe'");
            e = q.Get().GetEnumerator();
            pid = [];
            while e.MoveNext()
                line = e.Current.GetPropertyValue('CommandLine');
                if ~isempty(line) && contains(lower(string(char(line))), lower(dest))
                    pid = double(e.Current.GetPropertyValue('ProcessId'));
                    return
                end
            end
        end

        function overwriteIf(tc, f, name, bytes, keepTime)
            %overwriteIf  Replace a just-copied file named NAME (a BeforeVerifyFcn).
            %   KEEPTIME (default false) gives it back its time afterwards.
            [~, n, x] = fileparts(f);
            if n + x ~= name; return; end
            ms = java.io.File(f).lastModified();
            tc.writeBytes(f, bytes);
            if nargin > 4 && keepTime
                tc.assertTrue(java.io.File(f).setLastModified(ms), "cannot set the time of " + f);
            end
        end

        function L = listTree(~, root)
            D = dir(fullfile(root, '**', '*'));
            D = D(~ismember({D.name}, {'.', '..'}));
            L = sort(string(fullfile({D.folder}, {D.name})) + " " + string([D.bytes]) + " " + string([D.datenum]));
        end
    end
end


function appendProgress(map, frac, info)
%appendProgress  Keep every ProgressFcn call, in order (a Map: the handle is shared).
map(map.Count + 1) = struct('frac', frac, 'info', info);
end


function appendLog(map, msg)
map(map.Count + 1) = string(msg); %#ok<NASGU> containers.Map is a handle
end


function noteVerifying(map, info)
%noteVerifying  Remember that the checksum pass has begun (a ProgressFcn; the Map is a handle).
if info.Phase == "verifying"
    map('verifying') = true; %#ok<NASGU>
end
end
