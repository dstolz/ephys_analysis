classdef test_NWBExport < matlab.unittest.TestCase
    %test_NWBExport  EphysDataset.exportNWB: what is staged, the file pynwb writes, the errors.
    %   A six-channel recording on a laminar probe with an extract (LFP at
    %   1 kHz, MUA at 2 kHz, AUX, a bad channel, an artifact period, two
    %   digital lines), two sorted units and four trials, one unpaired.
    %   StageOnly checks every staged number against the inputs (no Python
    %   needed): the signals as stored, the electrodes on the probe, the
    %   units, the trial and pulse times moved to the continuous clock, the
    %   periods erased, the session start in its time zone. With a Python
    %   that has pynwb and nwbinspector (NWB_PYTHON, else MATLAB's pyenv)
    %   the file is written and read back with h5read, and DatasetOutputs
    %   finds it; without one that test is skipped.
    %   The CSD (a spline iCSD of the six channels, on the grid "sites" and
    %   "step"): what is staged and what the file holds (a TimeSeries in
    %   A/m^3, conversion 1e3, with the CSD_points table beside it, read
    %   back and checked by the driver), a dataset without a CSD and an
    %   extract without the Y.CSD field (as before), and Signals choosing
    %   or leaving out the CSD, from a struct and from per-type files.
    %   Per-type files of runs with different channels, bad channels and
    %   periods, a behavior file of another session, and the pairing status
    %   in the result.
    %
    %   Usage:  runtests("test_NWBExport")

    properties (SetAccess = private)
        Root = ""
        Data = struct()
    end

    methods (TestMethodSetup)
        function makeData(tc)
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            tc.Root = string(tmp.Folder);
            tc.Data = fixture(tc.Root);
        end
    end

    methods (Test)
        function staged(tc)
            D = tc.Data;
            D.ds.Tags = {'pilot', 'Draft'};
            D.ds.setVariables(DatasetVariables.require(struct('probeDepth', DatasetVariables.entry("Probe Depth", 1200, Units="um"))));
            out = D.ds.exportNWB(Extract=D.S, Units=D.U, Behavior=D.B, ProbeFile=D.probe, StageOnly=true, ...
                Metadata=D.meta);
            tc.verifyEqual(out.file, "");
            tc.verifyTrue(isfolder(out.stage), 'StageOnly keeps the staging folder');
            st = readJsonFile(fullfile(out.stage, "stage.json"));
            A = readNPZ(fullfile(out.stage, "stage.npz"));
            tc.verifyEqual(string(st.format), "ephys_analysis-nwb-stage/1");
            % signals as stored, (channels, samples)
            tc.verifyEqual(readNPY(fullfile(out.stage, "signal_LFP.npy")), D.S.Y.LFP.', 'the LFP as the extract holds it');
            tc.verifyEqual(readNPY(fullfile(out.stage, "signal_MUA.npy")), D.S.Y.MUA.');
            tc.verifyEqual(readNPY(fullfile(out.stage, "signal_AUX.npy")), D.S.Y.AUX.');
            tc.verifyEqual([A.LFP_rate A.MUA_rate A.AUX_rate], [1000 2000 500]);
            tc.verifyEqual([A.LFP_conversion A.MUA_conversion A.AUX_conversion], [1e-6 1e-6 1]);
            tc.verifyEqual(A.LFP_electrodes, int64(0:5).');
            % electrodes on the probe
            tc.verifyEqual(A.electrodes_recording_channel, int64(1:6).');
            tc.verifyEqual(A.electrodes_rel_y, (0:5).' * 50);
            tc.verifyEqual(A.electrodes_interpolated, [false; false; true; false; false; false]);
            tc.verifyEqual(string(st.electrodes.group), repmat("shank0", 6, 1));
            tc.verifyEqual(string(st.electrodes.location), repmat("CA1", 6, 1));
            % units
            tc.verifyEqual(A.units_spike_times, vertcat(D.U.times{:}));
            tc.verifyEqual(A.units_spike_index, int64([3; 5]));
            tc.verifyEqual(A.units_id, int64([3; 8]));
            tc.verifyEqual(A.units_electrode, int64([1; 4]), 'the peak channels'' rows, 0-based');
            tc.verifyEqual(A.units_resolution, 1 / 30000);
            tc.verifyEqual(A.units_isi_violations_ratio, [0.1; NaN]);
            uc = tc.asCell(st.units.columns);
            uc = uc{cellfun(@(c) string(c.name) == "amplitude", uc)};
            tc.verifyTrue(contains(string(uc.description), "not in uV") && contains(string(uc.description), "SpikeInterface"), ...
                'the amplitude column says it is not in uV, and what it is for a SpikeInterface sort');
            % trials and pulses on the continuous clock
            on = D.B.trials.TrialOnset;
            keep = isfinite(on);
            tc.verifyEqual(A.trials_start_time, (round(on(keep) * 30000) - 1) / 30000);
            tc.verifyEqual(out.nTrials, 3);
            tc.verifyEqual(out.nTrialsLeftOut, 1);
            tc.verifyTrue(ismember("TrialEvents", out.trialColumnsLeftOut), 'a struct column is left out and listed');
            cols = st.trials.columns;
            if ~iscell(cols); cols = num2cell(cols); end
            names = string(cellfun(@(c) c.name, cols, 'UniformOutput', false));
            flag = cols{names == "PairingFlag"};
            tc.verifyEqual(string(flag.values), ["ok"; "ok"; "partial"]);
            tc.verifyEqual(A.event_1, (round(D.S.events.din0 * 30000) - 1) / 30000);
            tc.verifyFalse(isfield(A, 'event_2'), 'a line without a pulse makes no table');
            tc.verifyEqual(A.invalid_times, D.S.info.artifacts.intervals);
            % session and subject
            tc.verifyEqual(string(st.session.start_time), "2026-09-08T10:39:49.000-04:00");
            tc.verifyEqual(string(st.session.session_id), D.ds.Name);
            tc.verifyEqual(string(st.subject.subject_id), "S1");
            tc.verifyEqual(string(st.subject.species), "Mus musculus");
            notes = jsondecode(char(st.session.notes));
            tc.verifyEqual(string(notes.tool), "EphysDataset.exportNWB");
            tc.verifyEqual(notes.tags, {'draft'; 'pilot'}, 'the dataset''s tags are in the notes');
            tc.verifyEmpty(st.session.keywords, 'the tags are not NWB keywords: those stay the config''s');
            tc.verifyEqual(notes.variables.probeDepth.value, 1200, 'the dataset''s variables are in the notes, with their labels and units');
            tc.verifyEqual(string(notes.variables.probeDepth.label), "Probe Depth");
            tc.verifyEqual(string(notes.variables.probeDepth.units), "um");
        end

        function writesAndReadsBack(tc)
            py = nwbPython();
            tc.assumeTrue(py ~= "", "no Python with pynwb and nwbinspector (set NWB_PYTHON)");
            D = tc.Data;
            out = D.ds.exportNWB(Extract=D.S, Units=D.U, Behavior=D.B, ProbeFile=D.probe, Metadata=D.meta, PythonExe=py);
            f = char(out.file);
            tc.verifyTrue(isfile(f));
            tc.verifyEqual(out.verified, "verified", out.verifiedMessage);
            tc.verifyTrue(contains(out.verifiedMessage, "2 units, 5 spike times"), 'the file read back: the units and spike times compared');
            tc.verifyEmpty(dir(fullfile(D.ds.outputFolder(), '~*')), 'no staging folder or partial file is left');
            tc.verifyEqual(h5read(f, '/processing/ecephys/LFP/LFP/data').', D.S.Y.LFP, 'the LFP, sample for sample');
            tc.verifyEqual(h5readatt(f, '/processing/ecephys/LFP/LFP/data', 'conversion'), 1e-6);
            tc.verifyEqual(h5read(f, '/processing/ecephys/MUA/MUA/data').', D.S.Y.MUA);
            tc.verifyEqual(h5read(f, '/units/spike_times'), vertcat(D.U.times{:}));
            tc.verifyEqual(double(h5read(f, '/units/id')), [3; 8]);
            tc.verifyEqual(h5read(f, '/intervals/trials/start_time'), (round([3001; 9001; 21001] / 30000 * 30000) - 1) / 30000);
            tc.verifyEqual(h5read(f, '/general/extracellular_ephys/electrodes/rel_y'), (0:5).' * 50);
            tc.verifyEqual(h5read(f, '/intervals/invalid_times/start_time'), D.S.info.artifacts.intervals(:, 1));
            t = string(h5read(f, '/session_start_time'));
            tc.verifyTrue(startsWith(t, "2026-09-08T10:39:49") && endsWith(t, "-04:00"), "session start " + t);
            I = out.inspector;
            tc.verifyFalse(any(ismember(I.importance, ["ERROR" "PYNWB_VALIDATION"])), ...
                strjoin(I.check + ": " + I.message, newline));
            tc.verifyTrue(isfile(out.inspectorFile));
            o = D.ds.outputs();
            tc.verifyTrue(o.has("nwb"), 'DatasetOutputs finds <Name>.nwb');
            tc.verifyEqual(string(o.NWB.notes.dataset), D.ds.Name);
        end

        function readBackCheck(tc)
            % nwb_export.py's check of the finished file, its comparison logic, with any Python that has numpy
            py = numpyPython();
            tc.assumeTrue(py ~= "", "no Python with numpy");
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            script = fullfile(tmp.Folder, "check.py");
            lines = [
                "import sys, numpy as np"
                "import importlib.util"
                "spec = importlib.util.spec_from_file_location('nwb_export', sys.argv[1])"
                "m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)"
                "t = np.array([0.5, 0.1, 2.0])"
                "arrays = {'units_spike_index': np.array([2, 3]), 'units_spike_times': np.concatenate([t, [9.0]])}"
                "e = m.staged_units({'units': {'count': 2}}, arrays)"
                "assert e['count'] == 2 and e['spikes'] == 3 and len(e['sha256']) == 64, e"
                "assert m.compare_units(e, 2, t.copy()) == []"
                "assert 'units in the file' in m.compare_units(e, 1, t)[0]"
                "t2 = t.copy(); t2[1] += 1e-12"
                "assert 'differ' in m.compare_units(e, 2, t2)[0]"
                "assert 'spike times in the file' in m.compare_units(e, 2, t[:2])[0]"
                "assert m.compare_units(None, 0, np.zeros(0)) == []"
                "assert m.compare_units(None, 1, t) != []"
                "assert m.staged_units({'units': None}, arrays) is None"
                "assert m.staged_units({}, arrays) is None"
                "v = m.verify(sys.argv[2], e)"
                "assert v['state'] == 'unchecked' and 'could not read' in v['message'], v"
                "print('PY_OK')"];
            fid = fopen(script, 'w'); fprintf(fid, '%s\n', lines); fclose(fid);
            nwbScript = fullfile(fileparts(mfilename('fullpath')), '@EphysDataset', 'nwb_export.py');
            [st, txt] = system(sprintf('"%s" -I "%s" "%s" "%s"', py, script, nwbScript, fullfile(tmp.Folder, "not_a_file.nwb")));
            tc.verifyEqual(st, 0, txt);
            tc.verifyTrue(contains(txt, "PY_OK"), txt);
        end

        function stagedCSDAtTheSites(tc)
            D = tc.Data;
            [S, E] = withCSD(D, "sites");
            out = D.ds.exportNWB(Extract=S, Units=false, ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            tc.verifyEqual(out.signals, ["LFP" "MUA" "AUX" "CSD"], 'Export.Signals empty: every signal of the extract, the CSD too');
            [st, A] = tc.readStage(out);
            tc.verifyEqual(readNPY(fullfile(out.stage, "signal_CSD.npy")), S.Y.CSD.', 'the CSD as the extract holds it: uA/mm^3, no scaling');
            tc.verifyEqual(A.CSD_rate, 500);
            tc.verifyEqual(A.CSD_conversion, 1e3, 'uA/mm^3 x 1e3 = A/m^3, not the volts'' 1e-6');
            tc.verifyFalse(isfield(A, 'CSD_electrodes'), 'no electrode region: the CSD is no voltage at an electrode');
            sig = tc.signalOf(st, "CSD");
            tc.verifyEqual(string(sig.kind), "csd");
            tc.verifyEqual(string(sig.unit), "A/m^3");
            tc.verifyTrue(contains(string(sig.description), ["spline" "iCSD toolbox" "grid sites" "uA/mm^3" "CSD_points" "reference: car"]), ...
                'the description says how it was made');
            tc.verifyTrue(contains(string(sig.description), "Hz, filter: " + string(S.info.CSD.filter)), 'the potentials'' filter');
            c = jsondecode(char(sig.comments));
            tc.verifyEqual(string(c.method), "spline");
            tc.verifyEqual(string(c.grid), "sites");
            tc.verifyEqual(c.potentials.Fs, 500);
            tc.verifyEqual(string(c.potentials.reference), "car");
            tc.verifyEqual(string(c.options.Method), "spline", 'the options as run');
            tc.verifyEqual(string(c.units), "uA/mm^3");
            % the point table: one row per column of the series, the electrode under each point
            pts = sig.points;
            tc.verifyEqual(pts.count, 6);
            names = string(cellfun(@(x) x.name, tc.asCell(pts.columns), 'UniformOutput', false));
            tc.verifyEqual(names(:).', ["label" "column" "shank" "x_um" "y_um" "depth_mm" "electrode"]);
            lab = tc.asCell(pts.columns); lab = lab{1};
            tc.verifyEqual(string(lab.values), string(E.labels(:)));
            tc.verifyEqual(A.csd_points_electrode, int64([5; 4; 3; 2; 1; 0]), 'the rows of the electrodes table, top site first');
            tc.verifyEqual(A.csd_points_y_um, E.points.y_um(:));
            tc.verifyEqual(A.csd_points_depth_mm, E.points.depth_mm(:));
            tc.verifyEqual(A.csd_points_shank, int64(zeros(6, 1)));
            tc.verifyEqual(A.csd_points_column, int64(ones(6, 1)));
            % a CSD alone: the channels under its points are the electrodes
            out = D.ds.exportNWB(Extract=S, Units=false, Signals="CSD", ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            tc.verifyEqual(out.signals, "CSD");
            [~, A] = tc.readStage(out);
            tc.verifyEqual(A.electrodes_recording_channel, int64(1:6).', 'the electrodes table holds the channels under the points');
            tc.verifyEqual(A.electrodes_rel_y, (0:5).' * 50);
            tc.verifyEqual(A.csd_points_electrode, int64([5; 4; 3; 2; 1; 0]));
            tc.verifyEqual(out.nElectrodes, 6);
        end

        function descriptionStatesTheGrid(tc)
            D = tc.Data;
            args = {'Units', false, 'ProbeFile', D.probe, 'StageOnly', true, 'Metadata', D.meta, 'Signals', "CSD"};
            desc = @(S) string(tc.signalOf(tc.readStage(D.ds.exportNWB('Extract', S, args{:})), "CSD").description);
            noStepUm = @(d) tc.verifyEmpty(regexp(d, 'step\s+um', 'once'), 'no "step um" without the number: ' + d);
            % sites: the points are at the electrode sites
            S = withCSD(D, "sites");
            d = desc(S);
            tc.verifyTrue(contains(d, "at the electrode sites") && contains(d, "(grid sites)"), d);
            noStepUm(d);
            tc.verifyFalse(contains(d, "requested"), 'no step to request on the grid "sites"');
            tc.verifyFalse(contains(d, "bad channel"), 'no bad channel: no sentence about it');
            % step: the step used (25 um, the request) is in the text
            S = withCSD(D, "step");
            d = desc(S);
            tc.verifyTrue(contains(d, "every 25 um along each column") && contains(d, "requested 25 um"), d);
            noStepUm(d);
            % the request larger than the spacing: what was asked and what the column used
            S.info.CSD.options.StepUm = 80;
            S.info.CSD.columns(1).step_um = 50;
            d = desc(S);
            tc.verifyTrue(contains(d, "every 50 um along each column") && contains(d, "requested 80 um"), d);
            noStepUm(d);
            % columns that used different steps: each is named
            S.info.CSD.columns(2) = S.info.CSD.columns(1);
            S.info.CSD.columns(2).step_um = 30;
            d = desc(S);
            tc.verifyTrue(contains(d, "column 1 (shank 0) 50 um") && contains(d, "column 2 (shank 0) 30 um") ...
                && contains(d, "requested 80 um"), d);
            noStepUm(d);
            % the JSON comments carry the step each column used, and the request
            [st, ~] = tc.readStage(D.ds.exportNWB('Extract', S, args{:}));
            c = jsondecode(char(tc.signalOf(st, "CSD").comments));
            cc = tc.asCell(c.columns);
            tc.verifyEqual(cellfun(@(x) x.step_um, cc).', [50 30]);
            tc.verifyEqual(c.options.StepUm, 80);
            tc.verifyTrue(~isfield(cc{1}, 'bad') || isempty(cc{1}.bad), 'no bad channel: none in the JSON');
            % bad channels left out of the estimate (a column's "bad"): the points are model estimates
            S = withCSD(D, "sites");
            S.info.CSD.columns(1).bad = 3;
            d = desc(S);
            tc.verifyTrue(contains(d, "left out of the estimate") && contains(d, "column 1: recording channel(s) 3") ...
                && contains(d, "model estimates"), d);
            [st, ~] = tc.readStage(D.ds.exportNWB('Extract', S, args{:}));
            cc = tc.asCell(jsondecode(char(tc.signalOf(st, "CSD").comments)).columns);
            tc.verifyEqual(cc{1}.bad, 3, 'the JSON lists the bad channels of the column');
            S.info.CSD.columns(1).bad = zeros(0, 1);
            tc.verifyFalse(contains(desc(S), "model estimates"), 'an empty list: no sentence');
        end

        function stagedCSDOnAStepGrid(tc)
            D = tc.Data;
            [S, E] = withCSD(D, "step");
            nPts = numel(E.labels);
            tc.verifyGreaterThan(nPts, 6, 'points between the sites');
            out = D.ds.exportNWB(Extract=S, Units=false, Signals="CSD", ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            [st, A] = tc.readStage(out);
            tc.verifyEqual(readNPY(fullfile(out.stage, "signal_CSD.npy")), S.Y.CSD.');
            tc.verifyEqual(A.csd_points_electrode, int64(-ones(nPts, 1)), 'no point is at an electrode');
            tc.verifyEqual(out.nElectrodes, 0, 'a CSD between the sites needs no electrode');
            tc.verifyEqual(string(tc.signalOf(st, "CSD").unit), "A/m^3");
            lab = tc.asCell(tc.signalOf(st, "CSD").points.columns); lab = lab{1};
            tc.verifyEqual(string(lab.values), string(E.labels(:)), 'the labels made from shank and depth');
            tc.verifyEqual(A.csd_points_depth_mm, E.points.depth_mm(:));
        end

        function exportsWithoutACSDAsBefore(tc)
            D = tc.Data;
            % an extract of before the CSD existed: no Y.CSD field at all
            tc.verifyFalse(isfield(D.S.Y, 'CSD'));
            out = D.ds.exportNWB(Extract=D.S, Units=false, ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            tc.verifyEqual(out.signals, ["LFP" "MUA" "AUX"]);
            tc.verifyFalse(isfile(fullfile(out.stage, "signal_CSD.npy")));
            [st, A] = tc.readStage(out);
            tc.verifyEqual(string(cellfun(@(s) s.name, tc.asCell(st.signals), 'UniformOutput', false)).', ["LFP" "MUA" "AUX"]);
            tc.verifyEmpty(intersect(fieldnames(A), {'CSD_rate'; 'CSD_conversion'; 'csd_points_electrode'}));
            % a dataset the Signals step gave no CSD: Y.CSD empty, no info.CSD
            S = D.S;
            S.Y.CSD = single([]);
            out2 = D.ds.exportNWB(Extract=S, Units=false, ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            tc.verifyEqual(out2.signals, ["LFP" "MUA" "AUX"]);
            [~, A2] = tc.readStage(out2);
            tc.verifyEqual(A2.electrodes_recording_channel, A.electrodes_recording_channel);
            % "CSD" named among other signals: left out with a warning; alone: an error
            tc.verifyWarning(@() D.ds.exportNWB(Extract=S, Units=false, Signals=["LFP" "CSD"], ProbeFile=D.probe, ...
                StageOnly=true, Metadata=D.meta), 'EphysDataset:exportNWB:NoCSD');
            ws = warning('off', 'EphysDataset:exportNWB:NoCSD');
            restore = onCleanup(@() warning(ws));
            out3 = D.ds.exportNWB(Extract=S, Units=false, Signals=["LFP" "CSD"], ProbeFile=D.probe, StageOnly=true, Metadata=D.meta);
            tc.verifyEqual(out3.signals, "LFP");
            tc.verifyError(@() D.ds.exportNWB(Extract=S, Units=false, Signals="CSD", ProbeFile=D.probe, StageOnly=true, ...
                Metadata=D.meta), 'EphysDataset:exportNWB:SignalMissing');
        end

        function signalsOptionChoosesTheCSD(tc)
            D = tc.Data;
            S = withCSD(D, "sites");
            args = {'Extract', S, 'Units', false, 'ProbeFile', D.probe, 'StageOnly', true, 'Metadata', D.meta};
            o = D.ds.exportNWB(args{:}, 'Signals', ["LFP" "MUA"]);
            tc.verifyEqual(o.signals, ["LFP" "MUA"], 'CSD left out of Export.Signals: not exported though the extract holds it');
            tc.verifyFalse(isfile(fullfile(o.stage, "signal_CSD.npy")));
            o = D.ds.exportNWB(args{:}, 'Signals', ["LFP" "CSD"]);
            tc.verifyEqual(o.signals, ["LFP" "CSD"], 'named: exported with the other');
            tc.verifyTrue(isfile(fullfile(o.stage, "signal_CSD.npy")) && ~isfile(fullfile(o.stage, "signal_MUA.npy")));
            % the per-type files of toMat(SeparateFiles=true): only those of Signals are read
            f = fullfile(tc.Root, "split");
            mkdir(f);
            names = string(D.ds.Name) + "_extract_" + ["LFP" "CSD" "MUA"] + ".mat";
            for k = 1:3
                T = S;
                sig = extractBefore(extractAfter(names(k), "_extract_"), ".mat");
                T.Y = struct(sig, S.Y.(sig));
                T.info = rmfield(T.info, setdiff(["LFP" "MUA" "AUX" "CSD"], sig));
                save(fullfile(f, names(k)), '-struct', 'T');
            end
            files = fullfile(f, names);
            o = D.ds.exportNWB('Extract', files, 'Units', false, 'ProbeFile', D.probe, 'StageOnly', true, ...
                'Metadata', D.meta, 'Signals', "CSD");
            tc.verifyEqual(o.signals, "CSD");
            o = D.ds.exportNWB('Extract', files, 'Units', false, 'ProbeFile', D.probe, 'StageOnly', true, ...
                'Metadata', D.meta);
            tc.verifyEqual(sort(o.signals), sort(["LFP" "CSD" "MUA"]), 'the files merged, the CSD file too');
            % the default extract: the per-type files beside the dataset's outputs
            if ~isfolder(D.ds.outputFolder()); mkdir(D.ds.outputFolder()); end
            for k = 1:3; copyfile(files(k), D.ds.outputFolder()); end
            o = D.ds.exportNWB('Units', false, 'ProbeFile', D.probe, 'StageOnly', true, 'Metadata', D.meta);
            tc.verifyEqual(sort(o.signals), sort(["LFP" "CSD" "MUA"]), 'found by the dataset''s name');
        end

        function perTypeFilesOfDifferentRuns(tc)
            % the LFP of an earlier run over channels 1-6, the MUA of a later one over 3-5
            D = tc.Data;
            L = D.S;
            L.Y = struct('LFP', D.S.Y.LFP);
            L.info = rmfield(D.S.info, {'MUA', 'AUX'});
            M = D.S;
            M.Y = struct('MUA', D.S.Y.MUA(:, 3:5));
            M.info = rmfield(D.S.info, {'LFP', 'AUX'});
            M.info.importOptions.keepAmpChannels = 3:5;
            M.info.labels = "c" + (3:5);
            files = fullfile(tc.Root, "mix_" + ["LFP" "MUA"] + ".mat");
            save(files(1), '-struct', 'L');
            save(files(2), '-struct', 'M');
            args = {'Units', false, 'ProbeFile', D.probe, 'StageOnly', true, 'Metadata', D.meta};
            for order = {[1 2], [2 1]}   % whichever file is read first
                out = D.ds.exportNWB('Extract', files(order{1}), args{:});
                [~, A] = tc.readStage(out);
                tc.verifyEqual(out.signals, ["LFP" "MUA"]);
                tc.verifyEqual(A.electrodes_recording_channel, int64(1:6).');
                tc.verifyEqual(A.LFP_electrodes, int64(0:5).');
                tc.verifyEqual(A.MUA_electrodes, int64([2; 3; 4]), 'the MUA''s columns are channels 3-5, its own file''s, not 1-3');
                tc.verifyEmpty(out.notes, 'the same bad channels and periods: nothing to note');
            end
            % other bad channels, periods and filter in the later run
            M.info.badChannels = struct('columns', zeros(1, 0), 'channels', zeros(1, 0));
            M.info.artifacts.intervals = [0.205 0.3];
            M.info.importOptions.MUA_bpLoHi = [500 6000];
            save(files(2), '-struct', 'M');
            out = tc.verifyWarning(@() D.ds.exportNWB('Extract', files, args{:}), 'EphysDataset:exportNWB:MixedBadChannels');
            [st, A] = tc.readStage(out);
            tc.verifyEqual(A.electrodes_interpolated, [false; false; true; false; false; false], 'channel 3: interpolated in the LFP');
            tc.verifyEqual(A.invalid_times, [0.2005 0.3], 'the periods of both files, merged');
            tc.verifyTrue(contains(string(tc.signalOf(st, "MUA").filtering), "MUA_bpLoHi=[500 6000]"), 'the filter of its own file');
            tc.verifyTrue(contains(string(tc.signalOf(st, "MUA").description), "MUA: none") ...
                && contains(string(tc.signalOf(st, "LFP").description), "LFP: 3"), 'each signal says which channels were interpolated in it');
            tc.verifyEqual(numel(out.notes), 2);
            tc.verifyWarning(@() D.ds.exportNWB('Extract', files, args{:}), 'EphysDataset:exportNWB:MixedArtifacts');
        end

        function behaviorFileOfAnotherSession(tc)
            D = tc.Data;
            ds = D.ds;
            S = D.S;
            S.events.Held = [0.3 0.4];                      % a derived line an earlier behavior step put in the extract
            S.info.derivedEvents = struct('name', "Held");
            V = struct('behavior', D.B);
            V.behavior.file = "D:\beh\S1_a.mat";
            V.behavior.startTime = datetime(2026, 9, 8, 10, 0, 0);
            V.behavior.derivedEvents = struct('name', "Go", 'intervals', [0.1 0.2], 'description', "made up");
            mkdir(ds.outputFolder());
            save(fullfile(ds.outputFolder(), ds.Name + "_behavior.mat"), '-struct', 'V');
            args = {'Extract', S, 'Units', false, 'StageOnly', true, 'Metadata', D.meta};
            % no manifest and no BehaviorFile: nothing says it is of another session
            out = ds.exportNWB(args{:});
            tc.verifyEqual([out.nTrials out.nEventLines], [3 3], 'the trials; din0, Held and Go');
            % the same session file, in another folder
            ds.BehaviorFile = "S:\copy\S1_a.mat";
            out = ds.exportNWB(args{:});
            tc.verifyEqual([out.nTrials out.nEventLines], [3 3]);
            % another session associated since
            ds.BehaviorFile = "D:\beh\S1_b.mat";
            out = tc.verifyWarning(@() ds.exportNWB(args{:}), 'EphysDataset:exportNWB:OtherSession');
            tc.verifyEqual([out.nTrials out.nEventLines], [0 1], 'no trials of the old session, nor its derived events: din0 alone');
            tc.verifyEqual(out.pairingStatus, "");
            tc.verifyTrue(any(contains(out.notes, "another session")), 'the result says so');
            tc.verifyWarning(@() ds.readDerivedEvents(), 'EphysDataset:readDerivedEvents:OtherSession');
            % the file named, as the Export step names it
            f = fullfile(ds.outputFolder(), ds.Name + "_behavior.mat");
            out = tc.verifyWarning(@() ds.exportNWB(args{:}, 'Behavior', f), 'EphysDataset:exportNWB:OtherSession');
            tc.verifyEqual(out.nTrials, 0);
            % a struct the caller gives is taken as it is
            ws = warning('off', 'EphysDataset:readDerivedEvents:OtherSession');
            restore = onCleanup(@() warning(ws));
            out = ds.exportNWB(args{:}, 'Behavior', D.B);
            tc.verifyEqual(out.nTrials, 3);
            % the same file name, but a session that started at another time
            T = struct();
            T.Data = struct('TrialIndex', {1, 2});
            T.Info = struct('Subject', 'S1', 'StartTime', datetime(2026, 9, 9, 10, 0, 0));
            save(fullfile(tc.Root, "S1_a.mat"), '-struct', 'T');
            ds.BehaviorFile = fullfile(tc.Root, "S1_a.mat");
            out = tc.verifyWarning(@() ds.exportNWB(args{:}), 'EphysDataset:exportNWB:OtherSession');
            tc.verifyEqual(out.nTrials, 0);
            % the session cleared
            ds.BehaviorFile = "";
            ds.writeManifest();
            out = tc.verifyWarning(@() ds.exportNWB(args{:}), 'EphysDataset:exportNWB:OtherSession');
            tc.verifyEqual([out.nTrials out.nEventLines], [0 1]);
            % and the old file deleted: the extract's derived line is still that session's
            delete(f);
            out = ds.exportNWB(args{:});
            tc.verifyEqual([out.nTrials out.nEventLines], [0 1]);
        end

        function pairingStatusInTheResult(tc)
            D = tc.Data;
            args = {'Extract', D.S, 'Units', false, 'StageOnly', true, 'Metadata', D.meta};
            out = D.ds.exportNWB(args{:}, 'Behavior', D.B);
            tc.verifyEqual(out.pairingStatus, "approved");
            tc.verifyFalse(out.countMismatch);
            tc.verifyEqual(out.notes, "1 trial(s) without a paired interval left out");
            B = D.B;
            B.pairing.status = "unreviewed";
            B.pairing.countMismatch = true;
            out = tc.verifyWarning(@() D.ds.exportNWB(args{:}, 'Behavior', B), 'EphysDataset:exportNWB:PairingNotApproved');
            tc.verifyEqual(out.pairingStatus, "unreviewed");
            tc.verifyTrue(out.countMismatch);
            tc.verifyEqual(numel(out.notes), 3);
            tc.verifyTrue(any(contains(out.notes, "not approved")) && any(contains(out.notes, "intervals differ")));
            % trials that were never paired
            B = D.B;
            B.trials = removevars(B.trials, {'TrialOnset', 'TrialOffset'});
            out = D.ds.exportNWB(args{:}, 'Behavior', B);
            tc.verifyEqual(out.nTrials, 0);
            tc.verifyTrue(isscalar(out.notes) && contains(out.notes, "not paired"));
        end

        function writesTheCSDAndReadsItBack(tc)
            py = nwbPython();
            tc.assumeTrue(py ~= "", "no Python with pynwb and nwbinspector (set NWB_PYTHON)");
            D = tc.Data;
            for grid = ["sites" "step"]
                [S, E] = withCSD(D, grid);
                nPts = numel(E.labels);
                target = fullfile(tc.Root, "csd_" + grid + ".nwb");
                out = D.ds.exportNWB(File=target, Extract=S, Units=false, ProbeFile=D.probe, Metadata=D.meta, PythonExe=py);
                f = char(out.file);
                tc.verifyEqual(out.verified, "verified", out.verifiedMessage);
                tc.verifyTrue(contains(out.verifiedMessage, sprintf("CSD of 500 samples x %d points", nPts)), out.verifiedMessage);
                tc.verifyEqual(h5read(f, '/processing/ecephys/CSD/data').', S.Y.CSD, 'the CSD, sample for sample');
                tc.verifyEqual(string(h5readatt(f, '/processing/ecephys/CSD/data', 'unit')), "A/m^3");
                tc.verifyEqual(h5readatt(f, '/processing/ecephys/CSD/data', 'conversion'), 1e3);
                tc.verifyEqual(h5read(f, '/processing/ecephys/CSD/starting_time'), 0);
                tc.verifyEqual(h5readatt(f, '/processing/ecephys/CSD/starting_time', 'rate'), 500);
                tc.verifyEqual(string(h5readatt(f, '/processing/ecephys/CSD', 'neurodata_type')), "TimeSeries", ...
                    'a TimeSeries, not an ElectricalSeries (volts)');
                desc = string(h5readatt(f, '/processing/ecephys/CSD', 'description'));
                tc.verifyTrue(contains(desc, ["spline" "grid " + grid "uA/mm^3" "reference: car" "filter:"]), desc);
                tc.verifyEqual(string(h5readatt(f, '/processing/ecephys/CSD_points', 'neurodata_type')), "DynamicTable");
                tc.verifyEqual(string(h5read(f, '/processing/ecephys/CSD_points/label')), string(E.labels(:)));
                tc.verifyEqual(h5read(f, '/processing/ecephys/CSD_points/depth_mm'), E.points.depth_mm(:));
                tc.verifyEqual(h5read(f, '/processing/ecephys/CSD_points/y_um'), E.points.y_um(:));
                tc.verifyEqual(double(h5read(f, '/processing/ecephys/CSD_points/shank')), zeros(nPts, 1));
                el = double(h5read(f, '/processing/ecephys/CSD_points/electrode'));
                if grid == "sites"
                    tc.verifyEqual(el, [5; 4; 3; 2; 1; 0], 'the electrode under each site');
                    rec = double(h5read(f, '/general/extracellular_ephys/electrodes/recording_channel'));
                    tc.verifyEqual(rec(el + 1), E.points.channel(:), 'the electrodes row is the point''s recording channel');
                else
                    tc.verifyEqual(el, -ones(nPts, 1), 'between the sites: no electrode');
                end
                % the other signals are as without a CSD
                tc.verifyEqual(h5read(f, '/processing/ecephys/LFP/LFP/data').', S.Y.LFP);
                I = out.inspector;
                tc.verifyFalse(any(ismember(I.importance, ["ERROR" "PYNWB_VALIDATION" "CRITICAL"])), ...
                    strjoin(I.importance + " " + I.check + ": " + I.message, newline));
                tc.verifyFalse(any(contains(I.objectName, "CSD")), ...
                    "nwbinspector's findings on the CSD: " + strjoin(I.check(contains(I.objectName, "CSD")), ", "));
            end
        end

        function csdReadBackCheck(tc)
            % nwb_export.py's staged CSD summary and its comparison with the file's, with any Python that has numpy
            py = numpyPython();
            tc.assumeTrue(py ~= "", "no Python with numpy");
            tmp = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            X = single(reshape(1:60, 12, 5)) / 7;                  % (samples, points)
            writeNPY(fullfile(tmp.Folder, "signal_CSD.npy"), X, "", Shape="transpose");
            script = fullfile(tmp.Folder, "check.py");
            lines = [
                "import sys, json, copy, numpy as np"
                "import importlib.util"
                "spec = importlib.util.spec_from_file_location('nwb_export', sys.argv[1])"
                "m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)"
                "folder = sys.argv[2]"
                "labels = ['a', 'b', 'c', 'd', 'e']"
                "pts = {'count': 5, 'columns': [{'name': 'label', 'kind': 'text', 'values': labels},"
                "        {'name': 'shank', 'kind': 'int', 'key': 'p_shank'}, {'name': 'depth_mm', 'kind': 'number', 'key': 'p_depth'}]}"
                "st = {'signals': [{'name': 'CSD', 'kind': 'csd', 'file': 'signal_CSD.npy', 'unit': 'A/m^3',"
                "       'rate_key': 'CSD_rate', 'conversion_key': 'CSD_conversion', 'points': pts}]}"
                "arrays = {'CSD_rate': np.array(500.0), 'CSD_conversion': np.array(1e3),"
                "          'p_shank': np.array([0, 0, 1, 1, 1], dtype=np.int64), 'p_depth': np.array([0.0, 0.1, 0.2, np.nan, 0.4])}"
                "e = m.staged_csd(st, folder, arrays)"
                "assert e['shape'] == [12, 5] and len(e['sha256']) == 64 and e['unit'] == 'A/m^3' and e['rate'] == 500.0, e"
                "assert m.staged_csd({'signals': [{'name': 'LFP', 'kind': 'lfp'}]}, folder, arrays) is None"
                "assert m.staged_csd({}, folder, arrays) is None"
                "assert e['sha256'] == m.chunk_digest([X.astype('<f4') for X in [np.load(folder + '/signal_CSD.npy').T]])"
                "assert e['sha256'] == m.chunk_digest(np.load(folder + '/signal_CSD.npy').T[a:a + 5] for a in range(0, 12, 5)), 'chunking does not change it'"
                "g = copy.deepcopy(e)"
                "g['points'] = {'label': labels, 'shank': np.array([0, 0, 1, 1, 1.0]), 'depth_mm': arrays['p_depth'].copy()}"
                "assert m.compare_csd(e, g) == [], m.compare_csd(e, g)"
                "assert m.compare_csd(None, None) == [] and m.compare_csd(e, None) != [] and m.compare_csd(None, g) != []"
                "h = copy.deepcopy(g); h['unit'] = 'volts'; assert any('unit' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['conversion'] = 1e-6; assert any('conversion' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['rate'] = 250.0; assert any('rate' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['sha256'] = '0' * 64; assert any('differ' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['shape'] = [12, 4]; assert any('samples' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['points']['label'] = labels[::-1]; assert any('label' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['points']['depth_mm'][0] = 9.0; assert any('depth_mm' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); del h['points']['shank']; assert any('shank' in p for p in m.compare_csd(e, h))"
                "h = copy.deepcopy(g); h['points'] = None; assert any('point table' in p for p in m.compare_csd(e, h))"
                "print('PY_OK')"];
            fid = fopen(script, 'w'); fprintf(fid, '%s\n', lines); fclose(fid);
            nwbScript = fullfile(fileparts(mfilename('fullpath')), '@EphysDataset', 'nwb_export.py');
            [stt, txt] = system(sprintf('"%s" -I "%s" "%s" "%s"', py, script, nwbScript, tmp.Folder));
            tc.verifyEqual(stt, 0, txt);
            tc.verifyTrue(contains(txt, "PY_OK"), txt);
        end

        function errors(tc)
            D = tc.Data;
            tc.verifyError(@() D.ds.exportNWB(Extract=D.S, Units=false, ProbeFile=D.probe, Metadata=D.meta), ...
                'EphysDataset:exportNWB:NoPython');
            noStart = rmfield(D.meta, 'SessionStartTime');
            % a dataset with no recording has no AcqDate (a binary recording's is at least its data
            % file's modified time), and the name "bare" gives no start
            bare = fullfile(tc.Root, "bare");
            mkdir(bare);
            dsBare = EphysDataset(bare, AutoMetadata=false, OutputDir=fullfile(tc.Root, "out_bare"));
            tc.verifyError(@() dsBare.exportNWB(Extract=D.S, Units=false, StageOnly=true, Metadata=noStart), ...
                'EphysDataset:exportNWB:NoStartTime');
            badZone = D.meta;
            badZone.TimeZone = "Mars/Olympus";
            tc.verifyError(@() D.ds.exportNWB(Extract=D.S, Units=false, StageOnly=true, Metadata=badZone), ...
                'EphysDataset:exportNWB:BadTimeZone');
            tc.verifyError(@() D.ds.exportNWB(Extract=D.S, Units=false, StageOnly=true, Metadata=D.meta, Behavior="nope.mat"), ...
                'EphysDataset:exportNWB:NoBehavior');
            if ~isfolder(D.ds.outputFolder()); mkdir(D.ds.outputFolder()); end
            f = fullfile(D.ds.outputFolder(), D.ds.Name + ".nwb");
            fid = fopen(f, 'w'); fclose(fid);
            tc.verifyError(@() D.ds.exportNWB(Extract=D.S, Units=false, StageOnly=true, Metadata=D.meta), ...
                'EphysDataset:exportNWB:Exists');
        end
    end

    methods (Access = private)
        function [st, A] = readStage(~, out)
            %readStage  The staged structure and numbers of a StageOnly export.
            st = readJsonFile(fullfile(out.stage, "stage.json"));
            A = readNPZ(fullfile(out.stage, "stage.npz"));
        end

        function c = asCell(~, x)
            %asCell  A decoded JSON list as a cell (jsondecode makes a struct array of one that is uniform).
            if iscell(x); c = x; else; c = num2cell(x); end
        end

        function s = signalOf(tc, st, name)
            %signalOf  The staged entry of signal NAME.
            c = tc.asCell(st.signals);
            s = c{cellfun(@(x) string(x.name) == name, c)};
        end
    end
end


function D = fixture(root)
%fixture  A recording on a laminar probe, its extract, two units and four trials.
origFs = 30000;
nCh = 6;
rec = fullfile(root, "rec_A");
mkdir(rec);
fid = fopen(fullfile(rec, 'rec.bin'), 'w'); fwrite(fid, zeros(nCh, 100, 'int16'), 'int16'); fclose(fid);
BinaryReader.writeDescriptor(rec, struct('data_file', "rec.bin", 'dtype', "int16", 'n_chan', nCh, ...
    'fs', origFs, 'gain_to_uV', 0.195));
ds = EphysDataset(rec);
ds.OutputDir = fullfile(root, "out_A");
probe = fullfile(root, "laminar.json");
writeProbeMap(probe, struct('chanMap', 0:5, 'xc', zeros(1, 6), 'yc', (0:5) * 50, 'kcoords', zeros(1, 6), 'n_chan', 6));

X = (1:1000).' + 1000 * (1:nCh);
S = struct();
S.Y = struct('LFP', single(X), 'MUA', single(repmat((1:2000).', 1, nCh) * 0.5), ...
    'AUX', single(reshape(1:1500, 500, 3) / 1000));
S.info = struct('LFP', struct('Fs', 1000, 'reference', "none"), 'MUA', struct('Fs', 2000, 'reference', "none"), ...
    'AUX', struct('Fs', 500), 'labels', "c" + (1:nCh), 'origFs', origFs, ...
    'importOptions', struct('LFP_Fs', 1000, 'LFP_bpLoHi', [0 300], 'MUA_Fs', 2000, 'MUA_bpLoHi', [300 5000]), ...
    'badChannels', struct('columns', 3, 'channels', 3), ...
    'artifacts', struct('intervals', [0.2005 0.2105], 'fill', "line", 'nSamples', 300));
S.events = struct('din0', [3001 3100; 9001 9030] / origFs, 'Stim', zeros(0, 2));

U = struct();
U.unitId = [3; 8];
U.class = ["su"; "mua"];
U.group = ["good"; "mua"];
U.label = ["su003_S1_260908T1039"; "mua008_S1_260908T1039"];
U.channel = [2; 5];
U.channelName = ["c2"; "c5"];
U.shank = [0; 0];
U.x = [0; 0];
U.y = [50; 200];
U.amplitude = [12.5; 30];
U.contamPct = [1; 20];
U.times = {[0.01; 0.25; 0.5]; [0.1; 0.9]};
U.fs = origFs;
U.resultsDir = string(fullfile(root, "sort"));
U.groupSource = "phy";
U.isiViolationsRatio = [0.1; NaN];
U.presenceRatio = [0.95; 0.5];

T = table((1:4).', [3001; 9001; NaN; 21001] / origFs, [6001; 12001; NaN; 24001] / origFs, [10; 20; 30; 40], ...
    ["ok"; "ok"; "unpaired"; "partial"], 'VariableNames', {'TrialNumber', 'TrialOnset', 'TrialOffset', 'Depth', 'PairingFlag'});
T.TrialEvents = repmat(struct('Stim', zeros(0, 2)), 4, 1);
B = struct('trials', T, 'pairing', struct('Fs', origFs, 'status', "approved"), 'subject', "S1");

meta = struct('SessionStartTime', "2026-09-08 10:39:49", 'TimeZone', "America/New_York", 'Location', "CA1", ...
    'Species', "Mus musculus", 'Sex', "F", 'Age', "P90D", 'SubjectId', "S1", 'Experimenter', "Doe, Jane");
D = struct('ds', ds, 'probe', string(probe), 'S', S, 'U', U, 'B', B, 'meta', meta);
end


function [S, E] = withCSD(D, grid)
%withCSD  The fixture's extract with a CSD: spline iCSD (no Python for the estimate) over the six channels.
%   GRID "sites" (a point per channel) or "step" (every 25 um). E is the estimator; info.CSD is
%   what deriveSignals writes (its potentials' Fs, filter and reference, and every field of E).
lay = D.ds.channelLayout(ProbeFile=D.probe);
keep = (1:6).';
chan = table(double(keep), string(D.S.info.labels(:)), reshape(lay.x(keep), [], 1), reshape(lay.y(keep), [], 1), reshape(lay.shank(keep), [], 1), ...
    'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
E = csdEstimator(chan, struct('Method', "spline", 'Grid', grid, 'StepUm', 25));
rng(5);
POT = 50 * randn(500, 6);                              % uV, 500 samples at 500 Hz
S = D.S;
S.Y.CSD = csdApply(E, POT);
C = struct('Fs', 500, 'bpLoHi', [1 Inf], 'NotchHz', zeros(1, 0), 'NotchBW', 2, ...
    'filter', "zero-phase (filtfilt) at 500 Hz: high-pass 1 Hz (butter order 4)", 'nSamples', 500, ...
    'reference', "car", 'ica', false);
for f = string(fieldnames(E)).'
    C.(f) = E.(f);
end
S.info.CSD = C;
S.info.importOptions.CSD_Fs = 500;
S.info.importOptions.CSD_bpLoHi = [1 Inf];
end


function py = nwbPython()
%nwbPython  A Python with pynwb and nwbinspector: NWB_PYTHON, else pyenv's ("" for none).
py = "";
cands = string(getenv('NWB_PYTHON'));
try
    pe = pyenv;
    cands(end+1) = string(pe.Executable);
catch
end
for c = cands(cands ~= "")
    if ~isfile(c); continue; end
    [st, ~] = system(sprintf('"%s" -c "import pynwb, nwbinspector"', c));
    if st == 0; py = c; return; end
end
end


function py = numpyPython()
%numpyPython  A Python with numpy (enough for nwb_export.py's comparison helpers): NWB_PYTHON, pyenv's, a miniconda base, the PATH's ("" for none).
py = "";
cands = [string(getenv('NWB_PYTHON')), string(fullfile(getenv('LOCALAPPDATA'), 'miniconda3', 'python.exe')), "python"];
try
    pe = pyenv;
    cands(end+1) = string(pe.Executable);
catch
end
for c = cands(cands ~= "" & ~ismissing(cands))
    if contains(c, filesep) && ~isfile(c); continue; end
    [st, ~] = system(sprintf('"%s" -c "import numpy"', c));
    if st == 0; py = c; return; end
end
end
