classdef LabBridge
    % LabBridge  ephys_analysis's door to the lab database client, the labclient package of CarasLabDB-client.
    %   The client is the git submodule external/CarasLabDB-client of this
    %   repository (a clone needs --recurse-submodules, or git submodule
    %   update --init). It is shared with the other programs of the lab:
    %   one settings struct, one vault password, one storage-root map and one
    %   lamp per computer; this program's records have an outbox of their own
    %   (Tool). This class is the only place that loads the client and the
    %   only place that knows it may be absent (documentation/database.md).
    %
    %   Without it, or on a MATLAB it does not run on (it needs R2024b and the
    %   Database Toolbox), the apps still work, as with the database turned
    %   off: the lamp's place holds a grey button, "Database: not available",
    %   that says why, File > Lab Database... says the same, nothing is
    %   recorded or sent, and the few helpers
    %   every step needs to stamp its record (a uuid, a time, a file's size and
    %   time) are done here.
    %
    %     LabBridge.available()          the client is loaded and can be used here
    %     LabBridge.lamp(grid, Row=, Column=, Parent=)   the status-bar lamp
    %     LabBridge.openWindow(Parent=)  the Database window
    %     LabBridge.start(Parent=, IfEnabled=)           the sending timer
    %     g = LabBridge.isolate()        tests: temporary folder and vault, no sender, until G is cleared
    %     r = LabBridge.suspend()        no sending until R is cleared
    %     res = LabBridge.flush(Budget=) send what waits, for up to Budget s
    %     LabBridge.registerTool()       this program's hooks with the client
    %
    %   The tool hooks (labclient.Sync.registerTool) are the program's session
    %   files: readSession, copyOfSession, assignSubject of LabCapture. They
    %   are registered the first time LabCapture.enabled() is true, by the
    %   lamp, the window and a flush, so a MATLAB that captured a dataset's
    %   record is one that can send it.
    %
    %   See also LabCapture, labclient.Sync, labclient.Lamp.

    properties (Constant)
        Tool = "ephys_analysis"   % the name of this program in the lab database: its outbox, its hooks, the tool of its records
        ClientVersion = 10        % the interface version of the client this program is written for (labclient.Api.Version)
    end

    methods (Static)
        function [tf, why] = available()
            %available  True when the client (the submodule external/CarasLabDB-client) is loaded and usable here.
            %   WHY is "" or one sentence for a person. Never an error.
            persistent known reason
            if isempty(known) || ~known
                [known, reason] = LabBridge.loadClient(fileparts(fileparts(mfilename("fullpath"))));
            end
            tf = known;
            why = string(reason);
        end

        function [tf, why] = loadClient(root)
            %loadClient  Put the client of the program checked out in ROOT on the path (useLabClient); never an error.
            folder = fullfile(root, "external", "CarasLabDB-client");
            if isfile(fullfile(folder, "useLabClient.m"))
                addpath(folder);   % never genpath
                [tf, why] = useLabClient(LabBridge.ClientVersion);
            else
                tf = false;
                why = "The lab database client is missing: run git submodule update --init.";
            end
        end

        function m = missingMessage()
            %missingMessage  What the lamp and the window say while the client cannot be used.
            [~, why] = LabBridge.available();
            m = why + " Nothing is recorded or sent to the lab database until then; the apps work as before.";
        end

        function registerTool()
            %registerTool  Give the client this program's session-file hooks (once per MATLAB).
            if ~LabBridge.available() || labclient.Sync.hasHooks(LabBridge.Tool); return; end
            labclient.Sync.registerTool(LabBridge.Tool, struct( ...
                "readSession", @(folder, name) LabCapture.readSession(folder, name), ...
                "copyOfSession", @(folder, name, sessionId, kind, eventId) ...
                    LabCapture.copyOfSession(folder, name, sessionId, kind, eventId), ...
                "assignSubject", @(folder, name, subjectId) LabCapture.assignSubject(folder, name, subjectId)));
        end

        function s = offSettings()
            %offSettings  The settings of a computer with the database off, for use while the package is missing.
            s = struct("Enabled", false, "Server", "", "Port", 5432, "DatabaseName", "lab", "Username", "", ...
                "PersonEmail", "", "PersonId", "", "LabTimeZone", string(datetime("now", "TimeZone", "local").TimeZone), ...
                "ConnectTimeout", 5, "StatementTimeout", 30, "Roots", struct("Name", {}, "Path", {}), ...
                "HashInProcessMB", 256);
        end

        function lamp(grid, opts)
            %lamp  The Database lamp in cell (Row, Column) of GRID: labclient.Lamp, or a grey "Database: not available" button while the client is missing.
            arguments
                grid
                opts.Row (1,1) double = 1
                opts.Column (1,1) double = 1
                opts.Parent = []
            end
            if LabBridge.available()
                LabBridge.registerTool();
                labclient.Lamp(grid, Row=opts.Row, Column=opts.Column, Parent=opts.Parent);
                return
            end
            b = uibutton(grid, "Text", "Database: not available", "FontSize", 11, "Tag", "LabClientLamp", ...
                "FontColor", [0.45 0.45 0.45], "Tooltip", char(LabBridge.missingMessage()), ...
                "ButtonPushedFcn", @(~, ~) LabBridge.openWindow(Parent=opts.Parent));
            b.Layout.Row = opts.Row;
            b.Layout.Column = opts.Column;
        end

        function openWindow(opts)
            %openWindow  The Database window (labclient.Panel), or the reason there is none while the client is missing.
            arguments
                opts.Parent = []
            end
            if LabBridge.available()
                LabBridge.registerTool();
                if isempty(opts.Parent) || ~isvalid(opts.Parent)
                    labclient.Panel.open();
                else
                    labclient.Panel.open(Parent=opts.Parent);
                end
                return
            end
            if ~isempty(opts.Parent) && isvalid(opts.Parent)
                AppDialog.alert(opts.Parent, LabBridge.missingMessage(), "Lab database", "Icon", "warning");
            else
                warning("LabBridge:Missing", "%s", LabBridge.missingMessage());
            end
        end

        function start(opts)
            %start  The sending timer of this MATLAB (labclient.Sync.start); nothing while the client is missing.
            arguments
                opts.Parent = []
                opts.IfEnabled (1,1) logical = false
            end
            if ~LabBridge.available(); return; end
            LabBridge.registerTool();
            labclient.Sync.start(Parent=opts.Parent, IfEnabled=opts.IfEnabled);
        end

        function g = isolate()
            %isolate  Test support: the client keeps its records in a temporary folder, its password in memory and starts no sender, until G is cleared.
            %   With the temporary preference store the test runner already
            %   uses (AppPrefs.useTemporary, which the client's settings
            %   follow), no suite then reads this computer's database
            %   settings, puts a record in a person's outbox or starts their
            %   sender, whatever window it opens or step it runs. The Lab*
            %   suites set up their own fake on top. An object whose clearing
            %   does nothing while the client is missing. Never an error.
            g = onCleanup(@() []);
            try
                if LabBridge.available()
                    h = {labclient.DB.useTemporary(), labclient.Secrets.useFake(), labclient.Sync.useManual()};
                    g = onCleanup(@() LabBridge.release(h));
                end
            catch ME
                warning("LabBridge:Isolate", "The lab database client could not be isolated: %s", ME.message);
            end
        end

        function release(h)
            %release  Clear the cleanup objects H, last first (isolate).
            for k = numel(h):-1:1
                if isvalid(h{k}); delete(h{k}); end
            end
        end

        function r = suspend()
            %suspend  No sending until R is cleared (labclient.Sync.suspend); [] while the client is missing.
            r = [];
            if LabBridge.available(); r = labclient.Sync.suspend(); end
        end

        function res = flush(opts)
            %flush  labclient.Sync.flush, with this toolbox's hooks registered; the same fields while the client is missing.
            %   Nothing is sent while sending is suspended in this MATLAB
            %   (suspend: a run of this or another program that must not be
            %   disturbed is going): labclient.Sync.flush sends whatever is
            %   suspended, so it is not called then. RES counts what waits
            %   and its message says why nothing went.
            arguments
                opts.Budget (1,1) double {mustBeNonnegative} = 10
            end
            if ~LabBridge.available()
                res = struct("sent", 0, "pending", 0, "held", 0, "failed", 0, "message", LabBridge.missingMessage());
                return
            end
            LabBridge.registerTool();
            if labclient.Sync.suspended()
                c = labclient.Outbox.counts();
                res = struct("sent", 0, "pending", c.pending + c.claimed, "held", c.held, "failed", c.failed, ...
                    "message", "A run is going in this MATLAB: what waits is sent when it ends.");
                return
            end
            res = labclient.Sync.flush(Budget=opts.Budget);
        end

        function b = connect(opts)
            %connect  labclient.DB.connect (the open backend or []); [] while the client is missing.
            arguments
                opts.Force (1,1) logical = false
                opts.MaxWait (1,1) double {mustBePositive} = Inf
            end
            b = [];
            if LabBridge.available(); b = labclient.DB.connect(Force=opts.Force, MaxWait=opts.MaxWait); end
        end

        function m = statusMessage()
            %statusMessage  Why the database is in the state it is (labclient.DB.status().Message).
            if LabBridge.available()
                m = labclient.DB.status().Message;
            else
                m = LabBridge.missingMessage();
            end
        end

        % ---- what every step needs to stamp its record, with or without the client ----------------

        function id = newId()
            %newId  A random uuid (labclient.Bundles.newId).
            if LabBridge.available()
                id = labclient.Bundles.newId();
            else
                id = string(lower(char(java.util.UUID.randomUUID().toString())));
            end
        end

        function t = timeText(dt)
            %timeText  A zoned datetime as text with its offset and microseconds (labclient.Bundles.timeText).
            if LabBridge.available()
                t = labclient.Bundles.timeText(dt);
                return
            end
            if isnat(dt); t = ""; return; end
            if isempty(dt.TimeZone)
                error("LabBridge:Unzoned", "A time recorded for the lab database must carry its time zone.");
            end
            dt.Format = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSxxx";
            t = string(dt);
        end

        function t = now()
            %now  This moment as timeText.
            t = LabBridge.timeText(datetime("now", "TimeZone", "local"));
        end

        function u = osUser()
            u = string(getenv('USERNAME'));
            if u == ""; u = string(getenv('USER')); end
        end

        function h = host()
            h = string(getenv('COMPUTERNAME'));
            if h == ""; h = string(getenv('HOSTNAME')); end
        end

        function items = noItems()
            %noItems  An empty list of items, with every field (labclient.Bundles.noItems).
            if LabBridge.available(); items = labclient.Bundles.noItems(); return; end
            names = ["artifact_id" "path" "root" "rel" "bytes" "mtime" "sha256" "role" "format" "kind" ...
                "replaces" "attributes_json"];
            c = cell(1, 2 * numel(names));
            c(1:2:end) = cellstr(names);
            c(2:2:end) = {{}};
            items = struct(c{:});
        end

        function items = toItems(in)
            %toItems  IN (a struct array, a cell of structs, [] or a decoded JSON list) as a row of items with every field.
            if LabBridge.available(); items = labclient.Bundles.toItems(in); return; end
            items = LabBridge.noItems();
            if isempty(in); return; end
            if isstruct(in); in = num2cell(in); end
            for k = 1:numel(in)
                x = in{k};
                it = struct();
                for f = string(fieldnames(items)).'
                    if isfield(x, f); v = x.(f); else; v = []; end
                    if f == "bytes"
                        if isempty(v); v = NaN; end
                        it.(f) = double(v);
                    else
                        if isempty(v); v = ""; end
                        it.(f) = string(v);
                    end
                end
                items(1, end + 1) = it; %#ok<AGROW>
            end
        end

        function s = snapshot(file)
            %snapshot  FILE's size in bytes and modification time (ms, zoned text); NaN and "" when it is not there.
            if LabBridge.available(); s = labclient.Bundles.snapshot(file); return; end
            s = struct("bytes", NaN, "mtime", "");
            d = dir(file);
            if ~isscalar(d) || d.isdir; return; end
            s.bytes = double(d.bytes);
            dt = datetime(d.datenum, "ConvertFrom", "datenum", "TimeZone", "local");
            dt.Format = "yyyy-MM-dd'T'HH:mm:ss.SSSxxx";
            s.mtime = string(dt);
        end

        function tf = sameSnapshot(a, b)
            %sameSnapshot  True when snapshots (or items) A and B have the same size and time.
            tf = isequal(double(a.bytes), double(b.bytes)) && ~isnan(double(a.bytes)) ...
                && string(a.mtime) == string(b.mtime);
        end

        function it = item(path, opts)
            %item  An input or output file of a record, snapshot taken now (labclient.Bundles.item).
            arguments
                path (1,1) string
                opts.Role (1,1) string = "derived"
                opts.Kind (1,1) string = ""
                opts.Attributes (1,1) struct = struct()
                opts.Snapshot = []
                opts.Sha256 (1,1) string = ""
                opts.ArtifactId (1,1) string = ""
            end
            if LabBridge.available()
                it = labclient.Bundles.item(path, Role=opts.Role, Kind=opts.Kind, Attributes=opts.Attributes, ...
                    Snapshot=opts.Snapshot, ArtifactId=opts.ArtifactId, Sha256=opts.Sha256);
                return
            end
            [~, ~, ext] = fileparts(path);
            snap = opts.Snapshot;
            if isempty(snap); snap = LabBridge.snapshot(path); end
            a = struct("kind", opts.Kind);
            for f = string(fieldnames(opts.Attributes)).'
                a.(f) = opts.Attributes.(f);
            end
            it = struct("artifact_id", opts.ArtifactId, "path", path, "root", "", "rel", "", "bytes", snap.bytes, ...
                "mtime", string(snap.mtime), "sha256", opts.Sha256, "role", opts.Role, "format", lower(erase(string(ext), ".")), ...
                "kind", opts.Kind, "replaces", "", "attributes_json", string(jsonencode(a)));
        end

        function h = sha256(file)
            %sha256  The SHA-256 of FILE as 64 lowercase hex digits (labclient.fileSha256, which needs the package).
            if LabBridge.available(); h = labclient.fileSha256(file); return; end
            md = java.security.MessageDigest.getInstance('SHA-256');
            fid = fopen(file, 'r');
            if fid < 0; error("LabBridge:CannotRead", "Cannot open %s to hash it.", file); end
            closer = onCleanup(@() fclose(fid));
            while true
                b = fread(fid, 64 * 2^20, '*uint8');
                if isempty(b); break; end
                md.update(typecast(b, 'int8'));
            end
            h = string(lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2).', 1, [])));
        end
    end
end
