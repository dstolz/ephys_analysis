classdef test_LabDB < matlab.unittest.TestCase
    %test_LabDB  This toolbox's side of the shared lab database client: LabBridge and the hooks it registers.
    %   The client itself (settings, vault, storage roots, connection, window,
    %   lamp, outbox, sending) is the submodule external/CarasLabDB-client and
    %   is tested in its own repository. What is tested here is what this
    %   toolbox adds: the bridge's door to the package (found only in the
    %   submodule; a missing one turns recording off with a sentence), the
    %   session-file hooks it registers under the name ephys_analysis, the
    %   hand-over of the test preference store to the client, the lamp, and
    %   that a step's record is the same with the database off and on.
    %
    %   Everything runs in a temporary preference store, a fake password vault
    %   and a temporary client folder: no server, nothing of the user's touched.
    %
    %   Usage:  runtests("test_LabDB")

    properties (Access = private)
        Restore = {}
    end

    methods (TestMethodSetup)
        function isolate(tc)
            tc.Restore = {AppPrefs.useTemporary(), labclient.Secrets.useFake(), labclient.DB.useTemporary(), ...
                labclient.Sync.useManual()};
            tc.addTeardown(@() tc.clearRestore());
        end
    end

    methods (Access = private)
        function clearRestore(tc)
            for k = numel(tc.Restore):-1:1
                tc.Restore{k} = [];
            end
        end
    end

    methods (Test)
        function theClientIsThere(tc)
            tc.verifyTrue(LabBridge.available());
            [ok, why] = LabBridge.available();
            tc.verifyTrue(ok);
            tc.verifyEqual(why, "");
            tc.verifyTrue(labclient.Api.atLeast(LabBridge.ClientVersion), "the interface version this toolbox is written for");
            tc.verifyEqual(LabBridge.Tool, "ephys_analysis");
            tc.verifyFalse(LabCapture.enabled(), "off until set up");
            s = labclient.Settings.defaults();
            s.Enabled = true; s.Server = "labdb.test"; s.Username = "jdoe";
            labclient.Settings.save(s);
            tc.verifyTrue(LabCapture.enabled(), "on once set up (the client is loaded)");
        end

        function enabledRegistersTheHooks(tc)
            labclient.Sync.unregisterTool(LabBridge.Tool);
            tc.verifyFalse(labclient.Sync.hasTool("ephys_analysis"));
            s = labclient.Settings.defaults();
            s.Enabled = true; s.Server = "labdb.test"; s.Username = "jdoe";
            labclient.Settings.save(s);
            tc.verifyTrue(LabCapture.enabled());
            tc.verifyTrue(labclient.Sync.hasTool("ephys_analysis"), "the first time it is true");
            tc.verifyTrue(labclient.Sync.hasHooks("ephys_analysis"), "with its three session-file hooks");
            h = labclient.Sync.hooks("ephys_analysis");
            top = string(tempname);
            mkdir(top);
            tc.addTeardown(@() rmdir(top, "s"));
            ses = h.readSession(top, "x");
            tc.verifyEqual(ses.session_id, "", "no session file: no id");
            tc.verifyEqual(ses.subject_id, "");
        end

        function theHooksReadAndWriteTheSessionFile(tc)
            top = string(tempname);
            mkdir(top);
            tc.addTeardown(@() rmdir(top, "s"));
            name = "G-1_260702_141210";
            ses = LabCapture.session(top, name);
            tc.verifyNotEqual(ses.session_id, "");
            LabBridge.registerTool();
            h = labclient.Sync.hooks("ephys_analysis");
            h.assignSubject(top, name, "G-2");
            tc.verifyEqual(string(h.readSession(top, name).subject_id), "G-2");
            other = labclient.Bundles.newId();
            h.copyOfSession(top, name, other, "recording", "");
            tc.verifyEqual(string(h.readSession(top, name).session_id), other, "the folder takes the recording's session");
        end

        function aRecordNamesThisTool(tc)
            b = labclient.Bundles.event(Tool=LabBridge.Tool, EventId=labclient.Bundles.newId(), EventType="analysis", ...
                OccurredAt=labclient.Bundles.now(), Dataset=struct("name", "n", "folder", "/f/n", ...
                "session_id", "", "subject_folder_id", "G-1", "recording_start", ""));
            tc.verifyEqual(labclient.Bundles.toolOf(b), "ephys_analysis");
            tc.verifyError(@() labclient.Bundles.event(EventId=labclient.Bundles.newId(), EventType="analysis", ...
                OccurredAt=labclient.Bundles.now()), "labclient:Bundles:BadTool");
        end

        function aMissingClientTurnsRecordingOffWithASentence(tc)
            empty = string(tempname);
            mkdir(empty);
            tc.addTeardown(@() rmdir(empty, "s"));
            [ok, why] = LabBridge.loadClient(empty);
            tc.verifyFalse(ok);
            tc.verifySubstring(why, "git submodule update --init");
            tc.verifyFalse(contains(why, "CarasLabDB checkout"), "no word of a checkout to find or update");
        end

        function aStepIsTheSameWithTheDatabaseOffAndOn(tc)
            top = string(tempname);
            mkdir(top);
            tc.addTeardown(@() rmdir(top, "s"));
            kept = strings(1, 2);
            for on = [false true]
                if on
                    s = labclient.Settings.defaults();
                    s.Enabled = true; s.Server = "labdb.test"; s.Username = "jdoe";
                    s.Roots = struct("Name", "nas", "Path", top);
                    labclient.Settings.save(s);
                end
                folder = string(fullfile(top, "S" + on, "SYNTH-01", "SYNTH-01_260702_141210"));
                makeSyntheticRecording(folder, Subject="SYNTH-01", Format="one-file-per-signal", ...
                    NumChannels=2, NumTrials=4, Fs=2000, SortedOutput=false, Artifacts=false, WriteManifest=false);
                ds = EphysDataset(folder);
                f = string(fullfile(ds.outputFolder(), ds.Name + "_spikes.mat"));
                fid = fopen(f, "w"); fwrite(fid, uint8(1:64), "uint8"); fclose(fid);
                r = EphysDataset.processingRecord("file", f, struct("runId", "run1"), struct("A", 1));
                ds.setProcessing("spikes", r);
                p = ds.Processing.spikes;
                tc.verifyEqual(LabCapture.enabled(), on);
                tc.verifyEqual(p.outputs{1}.bytes, 64);
                tc.verifyEqual(labclient.Outbox.counts(Tool=LabBridge.Tool).pending, double(on), ...
                    "only the database being on writes to the outbox");
                % what the step is, apart from the stamps the database adds
                for k = ["event_id" "created" "created_at" "started_at" "outputs" "performer" "code_version"]
                    if isfield(p, k); p = rmfield(p, k); end
                end
                p = rmfield(p, intersect(fieldnames(p), {'file', 'results_dir', 'files'}));
                kept(on + 1) = string(jsonencode(p));
            end
            tc.verifyEqual(kept(1), kept(2), "the step's own record is the same");
        end

        function theTestPreferenceStoreCarriesToTheClient(tc)
            tc.verifyNotEqual(labclient.Prefs.storeFile(), "", "AppPrefs.useTemporary hands over its file");
            s = labclient.Settings.defaults();
            s.Server = "kept-in-the-file";
            labclient.Settings.save(s);
            tc.verifyEqual(labclient.Settings.load().Server, "kept-in-the-file");
            file = labclient.Prefs.storeFile();
            tc.verifyTrue(isfile(file), "in the temporary file, not in MATLAB's preferences");
            tc.Restore{1} = [];
            tc.verifyFalse(isfile(file), "deleted with the temporary store");
            tc.verifyNotEqual(labclient.Prefs.storeFile(), file, "and the store before it is back");
            tc.Restore{1} = AppPrefs.useTemporary();   % what the teardown expects to clear
        end

        function theLampIsTheClientsLamp(tc)
            f = uifigure("Visible", "off");
            tc.addTeardown(@() delete(f));
            g = uigridlayout(f, [1 2]);
            labclient.DB.disconnect();   % the state the (empty) settings give
            LabBridge.lamp(g, Row=1, Column=2, Parent=f);
            b = findobj(f, "Tag", "LabClientLamp");
            tc.verifyEqual(string(b.Text), "Database: off");
        end

        function theHelpIsTheClientsWiki(tc)
            opened = containers.Map("KeyType", "char", "ValueType", "logical");
            restore = labclient.Help.useBrowser(@(u) keep(opened, u)); %#ok<NASGU>
            LabBridge.openHelp("lamp");
            LabBridge.openHelp("database_window");
            tc.verifyEqual(sort(string(opened.keys)), ...
                sort([labclient.Help.url("lamp"), labclient.Help.url("database_window")]));
        end

        function ctrlShiftDOpensTheWindow(tc)
            key = @(k, mods) LabBridge.isWindowKey(struct("Key", k, "Modifier", {mods}));
            tc.verifyTrue(key("d", {'shift', 'control'}));
            tc.verifyTrue(key("d", {'shift', 'command'}), "Cmd on a Mac");
            tc.verifyFalse(key("d", {}));
            tc.verifyFalse(key("d", {'control'}));
            tc.verifyFalse(key("d", {'shift', 'control', 'alt'}));
            tc.verifyFalse(key("a", {'shift', 'control'}));
        end

        function theDoorDoesNotThrow(tc)
            % the client's lamp cannot be made in a grid that is gone: nothing is raised
            f = uifigure("Visible", "off");
            g = uigridlayout(f, [1 1]);
            delete(f);
            LabBridge.lamp(g);
            quiet = LabBridge.suspend();
            r = LabBridge.flush(Budget=0);
            clear quiet
            tc.verifyEqual(sort(string(fieldnames(r))), sort(string(fieldnames(labclient.Sync.flush(Budget=0)))), ...
                "suspended: the fields labclient.Sync.flush gives");
            tc.verifySubstring(r.message, "A run is going");
        end

        function theStampsDoNotNeedTheGoldenPath(tc)
            % what every step stamps, from the bridge: the same shapes the client gives
            tc.verifyNotEmpty(regexp(LabBridge.newId(), '^[0-9a-f]{8}-[0-9a-f]{4}-4', 'once'));
            f = string(fullfile(tempname));
            writelines("abc", f);
            tc.addTeardown(@() delete(f));
            it = LabBridge.item(f, Role="derived", Kind="x");
            tc.verifyEqual(sort(string(fieldnames(it))), sort(string(fieldnames(labclient.Bundles.noItems()))));
            tc.verifyEqual(LabBridge.sha256(f), labclient.fileSha256(f));
            tc.verifyTrue(LabBridge.sameSnapshot(LabBridge.snapshot(f), LabBridge.snapshot(f)));
        end
    end
end


function status = keep(opened, url)
%keep  Stands in for the web browser: note URL in the map OPENED.
opened(char(url)) = true;
status = 0;
end
