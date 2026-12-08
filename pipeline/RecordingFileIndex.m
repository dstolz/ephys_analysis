classdef RecordingFileIndex
    % RecordingFileIndex  What was read from each recording file, kept on this machine so a scan opens it once.
    %   A scan needs every recording's header metadata, and reading it
    %   opens every file of every recording: for a project of a hundred
    %   Intan recordings, over a thousand *.rhd files, most of the scan's
    %   time. A finished recording's files never change, so the index keeps
    %   what was read from each file, under its path, size and modification
    %   time, and a later scan (in any MATLAB on this machine) opens only
    %   the files that are new or changed since:
    %
    %     value = RecordingFileIndex.lookup(file, bytes, modified, kind)   % [] = not known, or changed since
    %     RecordingFileIndex.store(file, bytes, modified, kind, value)
    %     RecordingFileIndex.save()     % write what store added, merged with what the file holds now
    %
    %   BYTES and MODIFIED are the file's dir() bytes and datenum. KIND
    %   names what VALUE is, so one file can have several values; a reader
    %   puts a version in it ("rhd-header/1") and raises it when what it
    %   stores changes, which leaves the old entries unread. VALUE is any
    %   value but [] (a struct, for the readers). IntanReader keeps each
    %   traditional file's parsed header and the scan of its clock
    %   (rhdHeader, rhdClock).
    %
    %   A file whose content changes while its size and modification time
    %   (to the second, as dir gives it) stay the same is not seen as
    %   changed: acquisition software does not write such files, but a
    %   script that rewrites a recording in place within the second can.
    %   restore = RecordingFileIndex.bypass() makes every file be read
    %   again until RESTORE is cleared (EphysProject.refresh with
    %   Force=true, the pipeline app's Refresh metadata); so does deleting
    %   the index file, once.
    %
    %   The index file is %LOCALAPPDATA%\ephys_analysis\recording_index.mat
    %   (tempdir without LOCALAPPDATA), or the file the environment
    %   variable EPHYS_RECORDING_INDEX_FILE names; useTemporary() points it
    %   at a new file until the object it returns is cleared (tests). It
    %   keeps the MaxEntries values stored last. A file that cannot be read
    %   counts as empty, and one that cannot be written warns once a
    %   session (RecordingFileIndex:Save). EphysProject saves it after it
    %   discovers its recordings and after refresh.
    %
    %   See also FileFactIndex, OutputFileIndex, IntanReader, EphysProject.refresh.

    properties (Constant)
        EnvVar = "EPHYS_RECORDING_INDEX_FILE"   % names the index file; "" = the default
        MaxEntries = 50000
    end

    methods (Static)
        function value = lookup(file, bytes, modified, kind)
            %lookup  The KIND value stored for FILE while it has this size and modification time; [] otherwise.
            value = [];
            if RecordingFileIndex.bypassed() > 0; return; end
            facts = RecordingFileIndex.current().lookup(RecordingFileIndex.key(file, kind), bytes, modified);
            if ~isempty(facts); value = facts.value; end
        end

        function store(file, bytes, modified, kind, value)
            %store  Keep the KIND value of FILE at this size and modification time (save writes it).
            arguments
                file (1,1) string
                bytes (1,1) double
                modified (1,1) double
                kind (1,1) string
                value
            end
            RecordingFileIndex.current().store(RecordingFileIndex.key(file, kind), bytes, modified, struct('value', {value}));
        end

        function save()
            %save  Write the values stored since the last save into the index file.
            %   What the file holds now (another MATLAB may have written it)
            %   is kept beside them; a value stored again replaces its entry.
            RecordingFileIndex.current().save();
        end

        function restore = bypass()
            %bypass  Read every file again until RESTORE is cleared.
            %   Meanwhile lookup knows no file, so the readers open each
            %   one; store still keeps what they read, replacing the entry.
            %   RESTORE is an onCleanup object. EphysProject.refresh with
            %   Force=true and the pipeline app's Refresh metadata use it.
            RecordingFileIndex.bypassed(1);
            restore = onCleanup(@() RecordingFileIndex.bypassed(-1));
        end

        function f = file()
            %file  The index file: EPHYS_RECORDING_INDEX_FILE, else %LOCALAPPDATA%\ephys_analysis\recording_index.mat.
            f = string(getenv(RecordingFileIndex.EnvVar));
            if f ~= ""; return; end
            base = string(getenv('LOCALAPPDATA'));
            if base == ""; base = string(tempdir); end
            f = string(fullfile(base, "ephys_analysis", "recording_index.mat"));
        end

        function restore = useTemporary()
            %useTemporary  Use a new, empty index file until RESTORE is cleared.
            %   RESTORE is an onCleanup object: clearing it deletes the file
            %   and puts back the index file in use before.
            previous = string(getenv(RecordingFileIndex.EnvVar));
            f = string(tempname) + "_recording_index.mat";
            setenv(RecordingFileIndex.EnvVar, char(f));
            restore = onCleanup(@() RecordingFileIndex.endTemporary(f, previous));
        end
    end

    methods (Static, Hidden)
        function n = bypassed(step)
            %bypassed  How many bypass() objects are alive; STEP adds to the count.
            persistent depth
            if isempty(depth); depth = 0; end
            if nargin > 0; depth = max(0, depth + step); end
            n = depth;
        end

        function endTemporary(file, previous)
            %endTemporary  Delete the temporary index file and restore the previous one.
            FileFactIndex.close(file);
            if isfile(file); delete(file); end
            setenv(RecordingFileIndex.EnvVar, char(previous));
        end
    end

    methods (Static, Access = private)
        function ix = current()
            %current  The index of the file in use, read once a session (FileFactIndex.open).
            %   Held here too: a scan looks up thousands of files.
            persistent kept
            f = RecordingFileIndex.file();
            if isempty(kept) || ~isvalid(kept) || kept.File ~= f
                kept = FileFactIndex.open(f, MaxEntries=RecordingFileIndex.MaxEntries, ...
                    Columns="cell", WarningId="RecordingFileIndex:Save", What="recording file index");
            end
            ix = kept;
        end

        function k = key(file, kind)
            %key  The key of the KIND value of FILE.
            k = FileFactIndex.key(file) + "|" + string(kind);
        end
    end
end
