function T = plan(obj, opts)
%plan  What a run would do, per step and dataset, without writing anything.
%   T = pipe.plan() returns a table (Step, Dataset, Key, Output, Status, Note)
%   for every enabled step (or Steps=...) and selected dataset:
%     ready                        will run
%     ok / no probe / probe file missing / probe-channel mismatch
%                                  the probe check (probeFor: the dataset's
%                                  own probe, else the default)
%     associated                   the associated Epsych2 session is kept
%     behavior file missing        the associated session file is not there
%                                  (kept; nothing is paired or written)
%     no session                   none associated and Behavior.Search is off
%     exists: up to date           the output file exists and was made with these
%                                  options (the hash its Processing record holds,
%                                  stepHash); kept unless Overwrite is on
%     exists: stale (options changed)
%                                  it exists but was made with other options
%                                  (the config, or what the step reads of the
%                                  dataset, changed since); kept unless Overwrite
%                                  is on or OverwriteStale rewrites stale outputs
%     exists: overwrite (stale)    OverwriteStale is on and the output is stale
%     exists: skip / overwrite     the output file exists (Overwrite decides; for
%                                  Signals each file's own <TYPE>_Overwrite,
%                                  signalsDecision); skip also when no record
%                                  says what it was made with
%     skip: no aux inputs recorded the Signals step's _AUX file: the last run
%                                  asked for AUX and the recording had none
%                                  (written along when another file is, or
%                                  with AUX_Overwrite)
%     skip: no probe column for CSD
%                                  the Signals step's _CSD file: the
%                                  channels the run keeps, on the dataset's
%                                  probe (its own, a rule, the default),
%                                  give the CSD no column of 3 or more
%                                  channels with positions, or there is no
%                                  probe (the Note says which, and that a
%                                  CSD file there is kept, not up to date);
%                                  one file holding the other signals too
%                                  says it in its Note. The _CSD file is
%                                  otherwise stale on the CSD's own
%                                  settings, the shared ones and the probe
%                                  (EphysPipeline.configHash "signals:csd"),
%                                  the other files on theirs alone
%     exists: skip (SkipExisting)  sorted output exists and Sorting.SkipExisting
%                                  (the Note says "up to date" or "stale")
%     skip: Kilosort4 running / queued
%                                  a run for this dataset is going or waits
%                                  in a queue (PriorRuns, LaunchedRuns)
%     skip: in use by another session
%                                  another MATLAB or machine holds the dataset's
%                                  run or sort lock (RunLock); the Note says
%                                  where and since when. The steps that write
%                                  (sorting, signals, spikes, export) skip it
%     no recording files           the folder holds no readable recording
%     no sorting output            a step needs sorted units this dataset lacks
%     no extract file              export needs the Signals output (the files
%                                  of Export.Signals only, exportExtractFiles)
%     duplicate output             another dataset of the project, selected or
%                                  not, writes the same file (e.g. both in a
%                                  configured Signals / Spikes / Export
%                                  OutputDir under one name)
%     error: output folder shared with <key>
%                                  another dataset of the project has the same
%                                  name, so both would use <OutputRoot>/<Name>
%                                  and read or overwrite each other's outputs
%     error: .bin shared with <key>
%                                  Sorting.BinDir is set and another dataset of
%                                  the project has the same name, so both would
%                                  write <BinDir>/<Name>.bin (sorting rows only)
%     error: probe-channel mismatch
%                                  the probe has more sites than the recording has
%                                  channels (sorting rows; the .bin would be
%                                  written and Kilosort4 fail on it)
%     error: sorting folder missing
%                                  a step reads sorted units but the dataset's
%                                  hand-picked sorted-output folder (SortingDir)
%                                  is not there (a disk or share not connected)
%     error: unit identity         a step reads sorted units but the dataset
%                                  name does not give the subject and
%                                  recording start (Project.NamePattern)
%     error: unit label collision  another sorted or selected dataset has the
%                                  same subject and recording start minute,
%                                  so their unit labels would be the same
%     error: local reference       Reference.Local is on and the dataset's
%                                  local reference cannot be used (Note: why,
%                                  EphysDataset.localReferenceProblems: a
%                                  shank of its probe without a reference, a
%                                  reference excluded or bad, a map drawn on
%                                  another probe); rows of the steps that
%                                  read the recording through it. With
%                                  Reference.LocalAutoAssign, a dataset
%                                  without a map is checked with its
%                                  probe's default (localReferenceDefault)
%     error: ICA                   ICA.Enabled is on and the dataset's
%                                  recording must not be read yet (Note: why,
%                                  EphysDataset.icaProblems: with
%                                  ICA.Selection "manual", its components
%                                  were never chosen; a choice made on
%                                  another model; with Selection "auto", a
%                                  choice made by hand that a refit voided;
%                                  no random access); rows of
%                                  the steps that read the recording through
%                                  it. Nothing is fitted to tell: a dataset
%                                  without a model under "auto" is fitted and
%                                  its components suggested when it runs.
%                                  An ICA value out of range is left to
%                                  validate (checkRun), not marked per row.
%                                  What icaProblems only notes (a local
%                                  reference channel ICA does not clean, with
%                                  ICA before the reference) is added to the
%                                  Note of the rows that take both; their
%                                  Status stays
%     error: ...                   a setting cannot apply to this dataset
%                                  (e.g. LFP_Fs, MUA_Fs or CSD_Fs above the
%                                  recording rate)
%     error: analysis config       the Analysis step's config cannot be
%                                  loaded (Note: why)
%     error: figure folder / report folder
%                                  an analysis config's folder pattern
%                                  cannot be filled for this dataset
%   The Analysis step has a row per dataset and enabled figure
%   ("analysis:<figure id>", Output its figure folder), per session figure
%   (Dataset "") and per report
%   ("analysis:report"; Dataset "" for one report over every dataset): see
%   analysisTargets. What each dataset can draw is known only when it runs
%   (a figure it cannot have is a "skipped" result row).
%   With Transfer.Enabled, each dataset also has a "transfer" row, Output
%   the folder its outputs would be copied to (<Destination>/<dataset
%   key>, or its new version folder): "ready" (not there yet), "exists:
%   new version", "exists: overwrite", "exists: skip" (Transfer.IfExists),
%   or "error: destination is the output folder" (the copies would land on
%   the dataset's own files).
%   Rows whose Status starts with "duplicate" or "error" stop run()
%   (checkRun). Only the selected datasets are planned; their output folders
%   and files are compared with those of every dataset in the project, from
%   names and folders alone (nothing is read).
%
%   See also EphysPipeline.run, EphysPipeline.checkRun, EphysPipelineConfig.validate.

arguments
    obj (1,1) EphysPipeline
    opts.Steps (1,:) string = string.empty(1,0)
end

c = obj.Config;
steps = opts.Steps;
if isempty(steps); steps = c.enabledSteps(); end
P = obj.Project;
allKeys = P.datasetKeys();
ds = obj.selected();
keys = allKeys(obj.DatasetIdx);

% Whether each output exists is asked of one listing of the output root when
% many datasets are planned: a share answers a listing far faster than a
% single file check per output (hundreds of them over a project). Outputs
% elsewhere (a step's OutputDir) are checked one by one.
rootKey = "";
listed = strings(0, 1);
if numel(ds) >= 8 && P.OutputRoot ~= "" && isfolder(P.OutputRoot)
    L = listTree(P.OutputRoot);
    rootKey = EphysDataset.pathKey(string(P.OutputRoot)) + "/";
    listed = sort(EphysDataset.pathKey(string(fullfile({L.folder}, {L.name})).'));
end

Step = strings(0, 1); Dataset = strings(0, 1); Key = strings(0, 1);
Output = strings(0, 1); Status = strings(0, 1); Note = strings(0, 1);
Idx = zeros(0, 1);      % the row's dataset: its index in Project.Datasets
Units = false(0, 1);    % the row reads sorted units (labeled from the dataset name)
    function add(step, k, out, st, note, units)
        if nargin < 6; units = false; end
        Step(end+1, 1) = step; Dataset(end+1, 1) = ds(k).Name; Key(end+1, 1) = keys(k);
        Output(end+1, 1) = out; Status(end+1, 1) = st; Note(end+1, 1) = note;
        Idx(end+1, 1) = obj.DatasetIdx(k); Units(end+1, 1) = units;
    end

    function tf = has(paths)
        % isfile(PATHS), from the listing of the output root when it covers them.
        paths = string(paths);
        tf = false(size(paths));
        for ii = 1:numel(paths)
            if rootKey ~= "" && startsWith(EphysDataset.pathKey(paths(ii)), rootKey)
                tf(ii) = ismember(EphysDataset.pathKey(paths(ii)), listed);
            else
                tf(ii) = isfile(paths(ii));
            end
        end
    end

    function addAnalysis()
        % The analysis rows come for every dataset at once (one report may
        % cover them all), from the analysis config read now.
        if isempty(ds); return; end
        [acfg, msg] = obj.analysisConfig(obj.DatasetIdx);
        if isempty(acfg)
            for kk = 1:numel(ds)
                add("analysis", kk, c.Analysis.ConfigFile, "error: analysis config", msg);
            end
            return
        end
        AT = obj.analysisTargets(acfg, obj.DatasetIdx);
        for ra = 1:height(AT)
            kk = find(obj.DatasetIdx == AT.Index(ra), 1);
            if isempty(kk)   % the report over every dataset
                Step(end+1, 1) = AT.Step(ra); Dataset(end+1, 1) = ""; Key(end+1, 1) = ""; %#ok<AGROW>
                Output(end+1, 1) = AT.Output(ra); Status(end+1, 1) = AT.Status(ra); Note(end+1, 1) = AT.Note(ra); %#ok<AGROW>
                Idx(end+1, 1) = 0; Units(end+1, 1) = false; %#ok<AGROW>
            else
                add(AT.Step(ra), kk, AT.Output(ra), AT.Status(ra), AT.Note(ra));
            end
        end
    end

for step = steps
    if step == "analysis"
        addAnalysis();
        continue
    end
    for k = 1:numel(ds)
        d = ds(k);
        hasFiles = d.NumFiles > 0 && d.RecordingFormat ~= "unknown";
        busy = "";   % another session works on the dataset (RunLock), for the steps that write
        if ismember(step, ["sorting" "signals" "spikes" "export"]) && hasFiles
            busy = obj.inUse(d);
        end
        switch step
            case "probe"
                [probe, src] = obj.probeFor(d);
                [st, note] = EphysPipeline.probeStatus(probe, d);
                if src == "rule"
                    note = "probe rule, will be saved to the manifest" + ternary(note == "", "", "; " + note);
                elseif d.ProbeFile == "" && probe ~= ""
                    note = "default probe" + ternary(c.Probe.WriteDefaultToManifest, ", will be saved to the manifest", "") ...
                        + ternary(note == "", "", "; " + note);
                end
                add(step, k, probe, st, note);

            case "behavior"
                note = "";
                if c.Behavior.WriteFile
                    note = "writes " + obj.outputPathFor("behavior", d) + " when associated";
                end
                if c.Behavior.PairTrials
                    pr = "pairs trials with " + c.Behavior.TrialLine;
                    if c.Behavior.AutoApprove
                        pr = pr + ", approving matching counts";
                    end
                    if ~isempty(d.TrialPairing)
                        pr = pr + " (recorded pairing: " + d.TrialPairing.status + ")";
                    end
                    if ~isempty(c.Behavior.DerivedEvents)
                        pr = pr + ", deriving " + strjoin([c.Behavior.DerivedEvents.Name], ", ");
                    end
                    note = strjoin([note(note ~= ""), pr], "; ");
                end
                keep = ~c.Behavior.Overwrite || ~c.Behavior.Search;
                if d.BehaviorFile == "" && ~c.Behavior.Search
                    add(step, k, "", "no session", "no session associated (Behavior.Search is off: associate one by hand)");
                elseif d.BehaviorFile ~= "" && keep && isfile(d.BehaviorFile)
                    add(step, k, d.BehaviorFile, "associated", note);
                elseif d.BehaviorFile ~= "" && keep
                    add(step, k, d.BehaviorFile, "behavior file missing", ...
                        "the association is kept (Behavior.Overwrite re-matches); nothing is paired or written");
                else
                    add(step, k, "", "ready", strjoin(["will search " + strjoin(c.Behavior.SearchDirs, "; "), note(note ~= "")], "; "));
                end

            case "artifacts"
                out = obj.outputPathFor("artifacts", d);
                if ~hasFiles
                    add(step, k, out, "no recording files", "");
                elseif ~c.Artifacts.Enabled
                    add(step, k, out, "ready", "manual periods only (auto-detection off)");
                elseif has(out)
                    add(step, k, out, "ready", "cache present (reused when the settings match)");
                else
                    add(step, k, out, "ready", "");
                end

            case "sorting"
                out = obj.outputPathFor("sorting", d);
                probe = obj.probeFor(d);
                run = obj.activeRun(d);
                if ~hasFiles
                    add(step, k, out, "no recording files", "");
                elseif ~isempty(run)
                    state = ternary(run.queued, "queued", "running");
                    who = EphysDataset.sorterLabel(EphysDataset.sorterOfRunDir(run.resultsDir));
                    add(step, k, out, "skip: " + who + " " + state, "a " + who + " run for this dataset is " + state);
                elseif busy ~= ""
                    add(step, k, out, "skip: in use by another session", busy);
                elseif probe == ""
                    add(step, k, out, "no probe", "");
                elseif ~isfile(probe)
                    add(step, k, out, "probe file missing", probe);
                elseif d.hasKilosortResults() && c.Sorting.SkipExisting
                    add(step, k, out, "exists: skip (SkipExisting)", string(d.sortingResultsDir()) + sortedState(obj, d));
                elseif d.sortingMissing() && c.Sorting.SkipExisting
                    add(step, k, out, "exists: skip (SkipExisting)", d.SortingDir + " (not there now)");
                else
                    [pst, pnote] = EphysPipeline.probeStatus(probe, d);
                    if pst == "probe-channel mismatch"
                        add(step, k, out, "error: probe-channel mismatch", pnote);
                    elseif d.hasKilosortResults()
                        add(step, k, out, "exists: will re-sort", string(d.sortingResultsDir()) + sortedState(obj, d));
                    else
                        add(step, k, out, "ready", ternary(c.Sorting.DryRun, "dry run", executionText(c.Sorting)));
                    end
                end

            case "signals"
                % One row per output file (per signal type when SeparateFiles);
                % each file's own <TYPE>_Overwrite decides it (signalsDecision).
                outs = obj.outputPathFor("signals", d);
                there = has(outs);
                [~, sst, smsg] = EphysPipeline.signalsDecision(c, d, there);
                for j = 1:numel(outs)
                    out = outs(j);
                    if ~hasFiles
                        add(step, k, out, "no recording files", "");
                    elseif c.Signals.LFP && ~isnan(d.Fs) && c.Signals.LFP_Fs > d.Fs
                        add(step, k, out, "error: LFP_Fs above the recording rate", sprintf("%g > %g Hz", c.Signals.LFP_Fs, d.Fs));
                    elseif c.Signals.MUA && ~isnan(d.Fs) && c.Signals.MUA_Fs > d.Fs
                        add(step, k, out, "error: MUA_Fs above the recording rate", sprintf("%g > %g Hz", c.Signals.MUA_Fs, d.Fs));
                    elseif c.Signals.CSD && ~isnan(d.Fs) && c.Signals.CSD_Fs > d.Fs
                        add(step, k, out, "error: CSD_Fs above the recording rate", sprintf("%g > %g Hz", c.Signals.CSD_Fs, d.Fs));
                    elseif busy ~= ""
                        add(step, k, out, "skip: in use by another session", busy);
                    elseif there(j) && ~startsWith(sst(j), "skip:")
                        add(step, k, out, sst(j), existingNote(sst(j), smsg(j), true));
                    else
                        add(step, k, out, sst(j), smsg(j));   % ready, or skip: no aux inputs recorded / no probe column for CSD
                    end
                end

            case "spikes"
                out = obj.outputPathFor("spikes", d);
                note = "";
                if c.Spikes.Coincidence ~= "none"
                    probe = obj.probeFor(d);
                    if probe == "" || ~isfile(probe)
                        note = "no probe: coincident copies kept";
                    end
                end
                if ~hasFiles
                    add(step, k, out, "no recording files", "");
                elseif busy ~= ""
                    add(step, k, out, "skip: in use by another session", busy);
                elseif has(out)
                    [~, st, msg] = obj.existingOutput("spikes", d, c.Spikes.Overwrite, c.Spikes.OverwriteStale);
                    parts = [existingNote(st, msg, true), note];
                    add(step, k, out, st, strjoin(parts(parts ~= ""), "; "));
                else
                    add(step, k, out, "ready", note);
                end

            case "export"
                extract = obj.exportExtractFiles(d);
                units = c.Export.IncludeUnits && d.hasKilosortResults();
                for fmt = c.Export.Formats
                    out = obj.outputPathFor("export:" + fmt, d);
                    note = "";
                    if c.Export.IncludeUnits && ~d.hasKilosortResults()
                        note = "no sorted units (left out)";
                    end
                    if fmt == "nwb"
                        note = strjoin([note(note ~= ""), "NWB 2 through pynwb, checked with nwbinspector"], "; ");
                    end
                    pairing = pairingNote(d, c, steps, has(obj.outputPathFor("behavior", d)));
                    if busy ~= ""
                        add("export:" + fmt, k, out, "skip: in use by another session", busy);
                    elseif (isempty(extract) || ~all(has(extract))) && ~(c.Signals.Enabled && ismember("signals", steps))
                        add("export:" + fmt, k, out, "no extract file", "expected " + strjoin(extract(~has(extract)), ", "));
                    elseif c.Export.IncludeUnits && d.sortingMissing()
                        add("export:" + fmt, k, out, "error: sorting folder missing", missingSortNote(d));
                    elseif has(out)
                        [~, st, msg] = obj.existingOutput("export:" + fmt, d, c.Export.Overwrite, c.Export.OverwriteStale);
                        if ~startsWith(st, "exists: overwrite"); pairing = ""; end   % the file there is kept
                        parts = [existingNote(st, msg, true), note, pairing];
                        add("export:" + fmt, k, out, st, strjoin(parts(parts ~= ""), "; "), units);
                    else
                        parts = [note, pairing];
                        add("export:" + fmt, k, out, "ready", strjoin(parts(parts ~= ""), "; "), units);
                    end
                end
        end
    end
end

T = table(Step, Dataset, Key, Output, Status, Note);

% Two recordings with the same name map to the same <OutputRoot>/<Name>,
% where each would read or overwrite the other's outputs. Every dataset of
% the project counts, selected or not: a later run of the other one would
% collide just the same.
folderKey = strings(1, P.NumDatasets);
for i = 1:P.NumDatasets
    folderKey(i) = EphysDataset.pathKey(P.Datasets(i).outputFolder());
end
for k = 1:numel(ds)
    i = obj.DatasetIdx(k);
    others = find(folderKey == folderKey(i));
    others(others == i) = [];
    rows = Idx == i & T.Step ~= "probe";
    if isempty(others) || ~any(rows); continue; end
    T.Status(rows) = "error: output folder shared with " + strjoin(allKeys(others), ", ");
    T.Note(rows) = sprintf("%s is also the output folder of %s (the same name under Project.OutputRoot). " + ...
        "Rename one recording folder, or leave OutputRoot empty (outputs next to each recording).", ...
        ds(k).outputFolder(), strjoin(allKeys(others), ", "));
end

% One Sorting.BinDir holds every dataset's .bin, named by the dataset: two
% recordings with the same name would write the same file. (Without a BinDir
% the .bin is in the output folder, which the check above covers.)
if c.Sorting.BinDir ~= "" && any(T.Step == "sorting")
    binKey = strings(1, P.NumDatasets);
    for i = 1:P.NumDatasets
        binKey(i) = EphysDataset.pathKey(P.Datasets(i).BinFile);
    end
    for k = 1:numel(ds)
        i = obj.DatasetIdx(k);
        others = find(binKey == binKey(i));
        others(others == i) = [];
        rows = Idx == i & T.Step == "sorting" & ~startsWith(T.Status, "error");
        if isempty(others) || ~any(rows); continue; end
        T.Status(rows) = "error: .bin shared with " + strjoin(allKeys(others), ", ");
        T.Note(rows) = sprintf("%s is also the .bin of %s (the same name under Sorting.BinDir). " + ...
            "Rename one recording folder, or leave Sorting.BinDir empty (each .bin goes in its output folder).", ...
            ds(k).BinFile, strjoin(allKeys(others), ", "));
    end
end

% Rows that read sorted units label them from the dataset name: the name must
% match the pattern, and no two recordings may share labels. Datasets that are
% neither selected nor sorted never get labels, so they cannot collide.
readsUnits = Units & startsWith(T.Status, ["ready" "exists: overwrite"]);
if any(readsUnits)
    sorted = false(1, P.NumDatasets);
    for i = 1:P.NumDatasets
        sorted(i) = isSorted(P.Datasets(i));
    end
    I = P.unitIdentities(Among=union(obj.DatasetIdx, find(sorted)));
    for r = find(readsUnits).'
        at = find(I.Key == T.Key(r), 1);
        if isempty(at) || I.Status(at) == "ok"; continue; end
        if I.Status(at) == "collision"
            T.Status(r) = "error: unit label collision";
        else
            T.Status(r) = "error: unit identity";
        end
        T.Note(r) = I.Message(at);
    end
end

% With Reference.Local on, every step that reads the recording subtracts each
% dataset's local reference first: a dataset whose map a run would refuse
% stops the run here, before any step, not at its first read. Only the rows
% that read through the reference: detection when it is on, the signals when
% one of them takes the reference. With Reference.LocalAutoAssign, a dataset
% without a map is checked with the one its probe's default gives it (a run
% assigns it before the first step).
if c.Reference.Local
    G = c.Signals;
    reads = startsWith(T.Status, ["ready" "exists: overwrite" "exists: will re-sort"]) & ...
        (T.Step == "sorting" | T.Step == "spikes" | (T.Step == "artifacts" & c.Artifacts.Enabled) | ...
        (T.Step == "signals" & any([G.LFP & G.LFP_Reference, G.MUA & G.MUA_Reference, G.SPIKE & G.SPIKE_Reference, ...
        G.CSD & G.CSD_Reference])));
    for k = 1:numel(ds)
        rows = reads & Idx == obj.DatasetIdx(k);
        if ~any(rows); continue; end
        pf = obj.probeFor(ds(k));
        byDefault = false;
        if c.Reference.LocalAutoAssign && isempty(ds(k).LocalReferenceMap)
            [defMap, ~, why, byDefault] = EphysPipeline.localReferenceDefault(ds(k), c.Probe, c.Reference);
        end
        if byDefault && isempty(defMap)
            p = "The default local reference cannot be given: " + why + ".";
        elseif byDefault
            p = ds(k).localReferenceProblems(Map=defMap, ProbeFile=pf);
        else
            p = ds(k).localReferenceProblems(ProbeFile=pf);
        end
        if isempty(p); continue; end
        T.Status(rows) = "error: local reference";
        T.Note(rows) = strjoin(p, " ");
    end
end

% With ICA.Enabled on, every step that reads the recording takes each
% dataset's ICA components out first: a dataset a run must not read that way
% (with Selection "manual", components never chosen for it) stops the run
% here, before any step. Only the rows that read through it: detection when
% it is on and ICA is placed before it in Denoise.Order, the signals when
% one of them takes it or they erase the periods such a detection found.
% Detection placed before ICA reads without it (artifactIntervalsFor), and
% the ICA fit leaves the periods it finds out. Nothing is fitted:
% icaProblems looks at the dataset as it stands (a hand-made choice a refit
% voided under Selection "auto", waiting for a person, is one of its
% problems). An ICA value out of its range is validate()'s to report, once:
% the rows are not marked for it per dataset. What icaProblems only notes (ICA
% before a local reference it does not clean) goes to the Note of the rows
% that read through both, their Status as it was.
icaValid = true;
try
    EphysDataset.validateICA(c.ICA);
catch
    icaValid = false;
end
if c.ICA.Enabled && icaValid
    G = c.Signals;
    detICA = c.Artifacts.Enabled ...   % the detection reads through ICA (placed before it)
        && EphysDataset.configBefore(EphysPipeline.detectionConfig(c), "Detection").ICA.Enabled;
    reads = startsWith(T.Status, ["ready" "exists: overwrite" "exists: will re-sort"]) & ...
        (T.Step == "sorting" | T.Step == "spikes" | (T.Step == "artifacts" & detICA) | ...
        (T.Step == "signals" & (any([G.LFP & G.LFP_ICA, G.MUA & G.MUA_ICA, G.SPIKE & G.SPIKE_ICA, G.CSD & G.CSD_ICA]) | ...
        (G.BlankArtifacts & detICA & c.Artifacts.ApplyToSignals))));   % or erases periods detected on the denoised signal
    order = EphysPipeline.detectionConfig(c).DenoiseOrder;
    detBoth = detICA && find(order == "Reference", 1) < find(order == "Detection", 1);   % the detection reads through the reference too
    both = reads & (T.Step == "sorting" | T.Step == "spikes" | (T.Step == "artifacts" & detBoth) | ...
        (T.Step == "signals" & (any([G.LFP & G.LFP_ICA & G.LFP_Reference, G.MUA & G.MUA_ICA & G.MUA_Reference, ...
        G.SPIKE & G.SPIKE_ICA & G.SPIKE_Reference, G.CSD & G.CSD_ICA & G.CSD_Reference]) | ...
        (G.BlankArtifacts & detBoth & c.Artifacts.ApplyToSignals))));
    for k = 1:numel(ds)
        rows = reads & Idx == obj.DatasetIdx(k);
        if ~any(rows); continue; end
        [p, notes] = ds(k).icaProblems();
        if isempty(p)
            for r = find(both & rows & ~isempty(notes)).'
                parts = [T.Note(r), notes];
                T.Note(r) = strjoin(parts(parts ~= ""), "; ");
            end
            continue
        end
        T.Status(rows) = "error: ICA";
        T.Note(rows) = strjoin(p, " ");
    end
end

% No two datasets may write one file (case-insensitive): each file a selected
% row writes is compared with what every dataset of the project writes for
% that step. The Analysis step's folders and its report over every dataset
% are shared by design (its figure names tell the datasets apart, and the
% analysis config's validation warns when they do not).
fileRows = find(~ismember(T.Step, ["probe" "behavior"]) & ~startsWith(T.Step, "analysis") ...
    & T.Output ~= "" & startsWith(T.Status, ["ready" "exists"]));
if ~isempty(fileRows)
    owners = containers.Map('KeyType', 'char', 'ValueType', 'any');
    for step = unique(T.Step(fileRows)).'
        for i = 1:P.NumDatasets
            for f = obj.outputPathFor(step, P.Datasets(i))
                fk = char(EphysDataset.pathKey(f));
                if isKey(owners, fk); owners(fk) = [owners(fk) i]; else; owners(fk) = i; end
            end
        end
    end
    for r = fileRows.'
        others = setdiff(owners(char(EphysDataset.pathKey(T.Output(r)))), Idx(r));
        if isempty(others); continue; end
        T.Status(r) = "duplicate output";
        T.Note(r) = "also written by " + strjoin(allKeys(others), ", ");
    end
end

% Where each dataset's outputs would be copied (the Transfer section): one
% "transfer" row per selected dataset, after the checks above.
if c.Transfer.Enabled && strtrim(c.Transfer.Destination) ~= ""
    T = [T; transferRows(obj, ds, keys)];
end
end


function T = transferRows(obj, ds, keys)
%transferRows  The plan's "transfer" rows: the folder each dataset's outputs would go to.
%   ready                       the folder is not there (or is empty)
%   exists: new version         it holds something: a new <key>_v<n> (IfExists "version")
%   exists: overwrite / skip    it holds something (IfExists "overwrite" / "skip")
%   error: destination is the output folder
%                               the copies would land on the outputs themselves
X = obj.Config.Transfer;
how = X.Method + ternary(X.When == "step", ", each output once its step has written it", ", once the run is over");
if X.Method == "move"; how = how + " (removed here once the run is over)"; end
n = numel(ds);
Step = repmat("transfer", n, 1); Dataset = strings(n, 1); Key = strings(n, 1);
Output = strings(n, 1); Status = strings(n, 1); Note = repmat(how, n, 1);
for k = 1:n
    d = ds(k);
    Dataset(k) = d.Name;
    Key(k) = keys(k);
    try
        base = OutputTransfer.versionFolder(X.Destination, EphysPipeline.transferKey(d), "overwrite");
        Output(k) = OutputTransfer.versionFolder(X.Destination, EphysPipeline.transferKey(d), X.IfExists);
    catch ME
        Status(k) = "error: destination";
        Note(k) = string(ME.message);
        continue
    end
    there = isfolder(base) && numel(dir(base)) > 2;
    if any(EphysDataset.pathKey([base Output(k)]) == EphysDataset.pathKey(d.outputFolder())) ...
            || any(EphysDataset.pathKey([base Output(k)]) == EphysDataset.pathKey(d.Folder))
        Status(k) = "error: destination is the output folder";
        Note(k) = base + " is where the dataset's files are: choose another Transfer.Destination";
    elseif Output(k) == ""
        Output(k) = base;
        Status(k) = "error: no free version folder";
        Note(k) = base + "_v2 ... _v999 are all taken";
    elseif ~there
        Status(k) = "ready";
    elseif X.IfExists == "version"
        Status(k) = "exists: new version";
        Note(k) = base + " holds an earlier copy; " + how;
    else
        Status(k) = "exists: " + X.IfExists;
        Note(k) = base + " holds an earlier copy (the files already there: " + X.IfExists + "); " + how;
    end
end
T = table(Step, Dataset, Key, Output, Status, Note);
end


function tf = isSorted(d)
%isSorted  Whether dataset D has sorted units: its sorting folder holds them,
%   or a hand-picked folder is recorded - on D, or in its manifest when D was
%   not refreshed (the pipeline refreshes the selected datasets only).
tf = d.hasKilosortResults() || d.SortingDir ~= "";
if tf; return; end
m = EphysDataset.readManifest(d.manifestFile());
tf = isstruct(m) && isfield(m, 'sorting') && isstruct(m.sorting) && isfield(m.sorting, 'source') ...
    && string(m.sorting.source) == "manual";
end


function s = sortedState(obj, d)
%sortedState  "; up to date" / "; stale: ..." for dataset D's existing sort, "" when unknown.
%   Whether it was sorted with the Sorting options as they are (outputState);
%   a stale sort is never sorted again by itself: that is SkipExisting off.
switch obj.outputState("sorting", d)
    case "current"
        s = "; up to date";
    case "stale"
        s = "; stale: sorted with other options (SkipExisting off sorts it again)";
    otherwise
        s = "";
end
end


function note = existingNote(status, message, wanted)
%existingNote  The plan Note for an existing output: why a kept one is kept (stale / up to date).
note = "";
if wanted && (contains(status, "stale") || contains(status, "up to date"))
    note = message;
end
end


function note = pairingNote(d, c, steps, written)
%pairingNote  The export row's note when dataset D's recorded trial pairing is not approved, "" otherwise.
%   The trials are exported as paired all the same (exportNWB, whose
%   result then says so too). Told from the manifest's record alone:
%   nothing for a dataset without a session or a recorded pairing, nor when
%   there is no behavior file (WRITTEN) and the run (STEPS) writes none.
note = "";
o = EphysPipelineConfig.exportOptions(c.Export);   % Trials is Export.NWB's
if ~o.Trials || d.BehaviorFile == "" || isempty(d.TrialPairing) || d.TrialPairing.status == "approved"
    return
end
pairs = ismember("behavior", steps) && c.Behavior.PairTrials;
if ~written && ~(pairs && c.Behavior.WriteFile); return; end
note = "the trial pairing is not approved (""" + d.TrialPairing.status + """): review it on the Trials tab";
if pairs && c.Behavior.AutoApprove
    note = note + " (the Behavior step approves it first when the counts match)";
end
end


function s = missingSortNote(d)
%missingSortNote  Why a step that reads D's sorted units cannot run.
s = d.SortingDir + " is not there (a disk or share not connected?); connect it, or choose another " + ...
    "sorted-output folder (a sort is never read from anywhere else)";
end


function out = ternary(cond, a, b)
if cond; out = string(a); else; out = string(b); end
end


function t = executionText(S)
%executionText  "blocking", or "background, N at a time", and the devices.
t = S.Execution;
if t == "background"
    t = t + ", " + S.MaxConcurrent + " at a time";
end
if ~isempty(S.Devices)
    t = t + ", on " + strjoin(S.Devices, " / ");
end
end
