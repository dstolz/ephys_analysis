classdef OutputFileIndex
    % OutputFileIndex  What each output file holds, kept on this machine so a scan opens it once.
    %   DatasetOutputs.refresh tells a dataset's files apart by what is in
    %   them (a .mat by its variable names, a .npz by its meta member, a
    %   .nwb by its /general/notes, each also by the dataset and recording
    %   folder its provenance names), and finding that out opens every
    %   file: over a network share a few tenths of a second a file, most of
    %   a scan. The index keeps those facts per file, under its path, size
    %   and modification time, so a later scan (in any MATLAB on this
    %   machine) opens only the files that are new or changed since:
    %
    %     facts = OutputFileIndex.lookup(file, bytes, modified)   % [] = not known, or changed since
    %     OutputFileIndex.store(file, bytes, modified, facts)
    %     OutputFileIndex.save()     % write what store added, merged with what the file holds now
    %
    %   BYTES and MODIFIED are the file's dir() bytes and datenum. FACTS is
    %   a scalar struct of string scalars (DatasetOutputs: vars, prov,
    %   tool, dataset, sourceFolder); the index does not look inside it,
    %   but every entry has the same fields (facts with other fields
    %   start the index again).
    %
    %   The index file is %LOCALAPPDATA%\ephys_analysis\output_index.mat
    %   (tempdir without LOCALAPPDATA), or the file the environment
    %   variable EPHYS_OUTPUT_INDEX_FILE names; useTemporary() points it at
    %   a new file until the object it returns is cleared (tests). It keeps
    %   the MaxEntries files stored last. Deleting it costs only the next
    %   scan's time; a file that cannot be read counts as empty, and one
    %   that cannot be written warns once a session (OutputFileIndex:Save).
    %   The index itself is a FileFactIndex, which RecordingFileIndex (the
    %   recordings' own files) uses too.
    %
    %   See also DatasetOutputs, FileFactIndex, RecordingFileIndex.

    properties (Constant)
        EnvVar = "EPHYS_OUTPUT_INDEX_FILE"   % names the index file; "" = the default
        MaxEntries = 20000
    end

    methods (Static)
        function facts = lookup(file, bytes, modified)
            %lookup  The facts stored for FILE while it has this size and modification time; [] otherwise.
            facts = OutputFileIndex.current().lookup(FileFactIndex.key(file), bytes, modified);
        end

        function store(file, bytes, modified, facts)
            %store  Keep FACTS for FILE at this size and modification time (save writes them).
            arguments
                file (1,1) string
                bytes (1,1) double
                modified (1,1) double
                facts (1,1) struct
            end
            OutputFileIndex.current().store(FileFactIndex.key(file), bytes, modified, facts);
        end

        function save()
            %save  Write the facts stored since the last save into the index file.
            %   What the file holds now (another MATLAB may have written it)
            %   is kept beside them; a file stored again replaces its entry.
            OutputFileIndex.current().save();
        end

        function f = file()
            %file  The index file: EPHYS_OUTPUT_INDEX_FILE, else %LOCALAPPDATA%\ephys_analysis\output_index.mat.
            f = string(getenv(OutputFileIndex.EnvVar));
            if f ~= ""; return; end
            base = string(getenv('LOCALAPPDATA'));
            if base == ""; base = string(tempdir); end
            f = string(fullfile(base, "ephys_analysis", "output_index.mat"));
        end

        function restore = useTemporary()
            %useTemporary  Use a new, empty index file until RESTORE is cleared.
            %   RESTORE is an onCleanup object: clearing it deletes the file
            %   and puts back the index file in use before.
            previous = string(getenv(OutputFileIndex.EnvVar));
            f = string(tempname) + "_output_index.mat";
            setenv(OutputFileIndex.EnvVar, char(f));
            restore = onCleanup(@() OutputFileIndex.endTemporary(f, previous));
        end
    end

    methods (Static, Hidden)
        function endTemporary(file, previous)
            %endTemporary  Delete the temporary index file and restore the previous one.
            FileFactIndex.close(file);
            if isfile(file); delete(file); end
            setenv(OutputFileIndex.EnvVar, char(previous));
        end
    end

    methods (Static, Access = private)
        function ix = current()
            %current  The index of the file in use, read once a session (FileFactIndex.open).
            %   Held here too: a scan looks up every output file.
            persistent kept
            f = OutputFileIndex.file();
            if isempty(kept) || ~isvalid(kept) || kept.File ~= f
                kept = FileFactIndex.open(f, MaxEntries=OutputFileIndex.MaxEntries, ...
                    WarningId="OutputFileIndex:Save", What="output file index");
            end
            ix = kept;
        end
    end
end
