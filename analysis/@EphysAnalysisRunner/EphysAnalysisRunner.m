classdef EphysAnalysisRunner < handle
    % EphysAnalysisRunner  Draw, export and report an analysis config's figures.
    %   r = EphysAnalysisRunner(cfg) finds the config's datasets (an
    %   EphysProject's recordings, or a list of output folders) and runs its
    %   figures over them. It has no GUI: EphysFigGenApp drives one for its
    %   previews and runs, and EphysAnalysisScript writes out the same steps
    %   as a script.
    %
    %     r = EphysAnalysisRunner(EphysAnalysisConfig.load("am.json"));
    %     disp(r.plan());          % dataset x figure, and why a figure is skipped
    %     R = r.run();             % compute, render, export, report
    %
    %   A figure (Config.Figures; one observation's panels) is drawn once
    %   per observation, a page each; run draws the enabled figures on each
    %   dataset (runDataset, Figures=), and plan lists them. One figure on
    %   one dataset is always the same sequence of public calls:
    %     src = loadAnalysisSource(out)
    %     spec = cfg.figureFor(id)
    %     [reason, layerReasons] = figureSkipReason(src, spec)
    %     T = figureObservations(src, spec)          (its units, channels, or the dataset)
    %     per observation, one at a time:
    %       F = r.computeFigure(src, spec, Observation=T(i,:))   (figureCompute)
    %       fig = newExportFigure(cfg.Export, F, spec); h = renderFigure(F, spec, fig)
    %       exportFigure(fig, <folder>/<figureOutputName(...)>, Format=, Dpi=)
    %       reportImage(fig, report, Title=h.title, Files=)   (HTML report)
    %       reportPdfPage(fig, report, Files=)                (PDF report)
    %     addReportFigure(report, spec, F, Files=, Images=, Pages=, Caption=figureCaption(spec, T, Auroc=<figureAurocCalls of each F>))
    %   and then writeHtmlReport / writePdfReport. computeFigure reads only
    %   the observation's data (one unit's spike train, one extract column)
    %   where a layer follows it, and stops at its checkpoints while PollFcn
    %   is set. Figures= and SessionFigures= of run and plan (Figures= of
    %   runDataset): [] (the default) = the enabled ones (plan: all of
    %   them), string.empty(1, 0) = none, else the ids (idList).
    %
    %   Properties
    %     Config        the EphysAnalysisConfig. run() reads it once, when it
    %                   starts, and passes that config down to every step of
    %                   the run (runDataset, runSessionFigure, batchYLimits,
    %                   source, sessionTable, outputRoot, the report, the run
    %                   record and LabCapture.analysisRun: Config=), so Config
    %                   may be set while a run goes (EphysFigGenApp's edits, a
    %                   ProgressFcn) and the run still draws, writes and
    %                   records the config it started with; the new one is
    %                   the next run's. Each of those methods called alone
    %                   reads Config
    %     ProgressFcn   ProgressFcn(fraction, message), called before each
    %                   dataset, figure and observation; FRACTION is how far
    %                   the whole run is (dataset j of n spans [(j-1)/n,
    %                   j/n], its figures share it). cancel() makes the next
    %                   call throw EphysAnalysisRunner:Canceled
    %     PollFcn       PollFcn() called at computeFigure's checkpoints
    %                   (between its panels and inside the long ones;
    %                   computeProbeFigure's between its tiles too); the
    %                   app's preview sets it to let a Cancel button act
    %                   while a figure computes. cancel() then makes the
    %                   next checkpoint throw EphysAnalysisRunner:Canceled.
    %                   While it is empty (a run, a script) there are no
    %                   checkpoints
    %     LogFcn        LogFcn(message) per line (default: print); [] = quiet
    %     Workers       process workers that draw and write the pages (0, the
    %                   default = this MATLAB): a run's pages go to an open
    %                   process pool, or to one of Workers workers started
    %                   once the run has MinPoolPages (20) pages (usePagePool).
    %                   Each figure's observations are computed here, in turn;
    %                   their pages are drawn on the workers meanwhile and
    %                   put in the report in order (submitPage, pageOutput).
    %                   EphysFigGenApp sets it from its Workers preference.
    %                   Every page of a run, here or on a worker, is drawn
    %                   in the user's plot design and remembered plot rules
    %                   as they were when the run started (holdPageLooks):
    %                   a design chosen or a look remembered while it goes
    %                   is the next run's
    %     SearchDirs    further folders each dataset's outputs are searched in
    %                   (DatasetOutputs SearchDirs), e.g. a pipeline's
    %                   Signals / Spikes OutputDir; set before datasets()
    %     Outputs       DatasetOutputs per dataset (CacheData=true)
    %     Keys, Names   dataset keys (root-relative, or the folder) and names
    %     Sources       containers.Map key -> loadAnalysisSource struct
    %     Results       last run: Dataset ("sessions: <label>" for a session
    %                   figure), Plot (the figure's id), Kind ("figure"),
    %                   Status (done | skipped | error | canceled), Message,
    %                   Files (an error or canceled row's: the files its
    %                   figure's finished pages wrote, stopPages), Seconds
    %     Report        the last run's report struct (newAnalysisReport)
    %     ReportFiles   the report files the last run wrote (each one as it is
    %                   written: a run that throws lists those written before).
    %                   With Report.PerDataset, each dataset's in the run's
    %                   order (datasetReports), then the session figures'
    %                   own; a later dataset of the same name has its report
    %                   as <FileName>_<Name>_2, _3, ... (run)
    %     KeptFiles     the figure files of the last run's Results that were on
    %                   disk already and kept (Export.Overwrite off): listed
    %                   in Files, not written by the run, so the lab
    %                   database's record does not make them its outputs
    %                   (LabCapture.analysisRun: kept_outputs). A file the
    %                   run itself wrote is never one of them
    %     WrittenFiles  the figure files, and the session figures' data
    %                   files, the last run wrote, as each page's
    %                   are taken (also those of a figure that failed or was
    %                   canceled part way: stopPages). A page of the run
    %                   whose file is one of them (another dataset's or
    %                   figure's page at the same path: the file names do not
    %                   tell them apart) is not written over, whatever
    %                   Export.Overwrite says: its row's Message says so
    %                   (overlapText), and the file stays the first page's,
    %                   in that page's row
    %     RunRecordFile the run record the last run wrote: the config, the code
    %                   version, MATLAB, host, user and the Results rows, in
    %                   <report folder>/analysis_runs (see run)
    %     BatchYLim     the last run's shared y ranges: a struct row (figure,
    %                   id, lim, n) per panel with options.yLimMode "batch"
    %                   (batchYLimits: lim the union of the y extents of the
    %                   run's every observation of that figure, n how many;
    %                   a session figure's over its matched observations)
    %
    %   A figure with a panel whose options.yLimMode is "batch" is measured
    %   first: run() computes and draws (hidden) every observation of the
    %   run on every dataset (batchYLimits: figureYExtents, figureBatchYLim)
    %   and then draws each page at the union (renderFigure BatchYLim=), so
    %   every observation of the run is on one scale; a figure computed
    %   while measuring is kept for its page while the kept ones stay under
    %   BatchCacheMB, else computed again. runDataset alone measures its own
    %   dataset.
    %
    %   Session figures (a figure whose sessions.enabled is true) are drawn
    %   across the datasets, never per dataset: sessionFigureObservations
    %   matches the observed unit (site or mapping cell), channel or
    %   dataset across them, computeSessionFigure computes one observation
    %   per dataset and merges each layer (figureSessionCompute),
    %   runSessionFigure exports and reports every observation (and, with
    %   Export.Data.Enabled, writes its data file); run does it after the
    %   datasets.
    %
    %   Probe figures (a figure whose probe.enabled is true) are drawn per
    %   dataset, one page each: figureProbeTiles picks the units or
    %   channels with a site on the probe, computeProbeFigure computes the
    %   whole figure for each of them, a tile each (figureProbeCompute:
    %   figureCompute per tile, the steps they share computed once), and
    %   runDataset draws the page (renderFigure dispatches to
    %   renderProbeFigure), exports it and reports it.
    %
    %   See also EphysAnalysisConfig, EphysAnalysisScript, EphysFigGenApp.

    properties
        Config EphysAnalysisConfig = EphysAnalysisConfig()
        ProgressFcn = []
        PollFcn = []
        LogFcn = @(msg) fprintf('%s\n', msg)
        SearchDirs (1,:) string = string.empty(1, 0)
        Workers (1,1) double {mustBeInteger, mustBeNonnegative} = 0   % process workers that draw the pages (0 = here)
    end

    properties (SetAccess = protected)
        CancelRequested (1,1) logical = false
        Outputs = DatasetOutputs.empty(1, 0)
        Keys (1,:) string = string.empty(1, 0)
        Names (1,:) string = string.empty(1, 0)
        Sources = []
        Project = []
        Results table = EphysAnalysisRunner.emptyResults()
        Report = []
        ReportFiles (1,:) string = string.empty(1, 0)
        KeptFiles (1,:) string = string.empty(1, 0)   % the last run's figure files kept from an earlier run (Export.Overwrite off)
        WrittenFiles (1,:) string = string.empty(1, 0)   % the figure files and session figures' data files the last run wrote (noteWritten): a file that is one of them is not written again
        RunRecordFile (1,1) string = ""   % the run record the last run wrote ("" = none)
        BatchYLim = struct('figure', cell(1, 0), 'id', cell(1, 0), 'lim', cell(1, 0), 'n', cell(1, 0))   % the last run's shared y ranges
    end

    properties (Hidden, SetAccess = protected)
        BatchCache = []                  % containers.Map 'k|figure|i' -> F: figures computed while measuring, for their pages
        BatchCacheUsedMB (1,1) double = 0
        FigureCache = struct('kind', {}, 'dataset', {}, 'key', {}, 'value', {}, 'bytes', {}, 'from', {})   % what the preview's computes found or made (computeFigure Reuse), the most recent first
        PagesSeen (1,1) double = 0       % the pages the run has come to (usePagePool starts the workers at MinPoolPages)
        PoolFailed (1,1) logical = false % the workers could not start this run: its pages are drawn here
        PageLooks = []                   % the design and plot rules every page draws in, here or on a worker (holdPageLooks: taken when a run starts)
        SourceStamps = []                % containers.Map key -> the outputs' stamp a DatasetRuns run last loaded the dataset under (freshOutputs)
        StrayFiles (1,:) string = string.empty(1, 0)   % the files a page wrote before it failed (its report image or PDF page): the figure's row lists them (takeStrayFiles)
        LastFraction (1,1) double = 0    % the fraction last reported (progress)
    end

    properties (Constant, Hidden)
        BatchCacheMB = 512               % the most computed figures batchYLimits keeps for the drawing pass, MB
        FigureCacheMB = 256              % the most FigureCache keeps, MB
        MinPoolPages = 20                % the pages a run comes to before usePagePool starts the workers
    end

    methods
        % --- methods defined in separate files ---
        outs = datasets(obj)
        src = source(obj, k, cfg)
        T = plan(obj, opts)
        F = computeFigure(obj, src, spec, opts)
        PF = computeProbeFigure(obj, src, spec, opts)
        rows = runDataset(obj, k, opts)
        T = run(obj, opts)
        cancel(obj)
        clearCancel(obj)
        progress(obj, fraction, message)
        checkpoint(obj)
        log(obj, fmt, varargin)
        S = sessionTable(obj, idx, cfg)
        idx = sessionFigureIndices(obj, spec, idx)
        [T, sessions, sources] = sessionFigureObservations(obj, fig, idx, opts)
        [res, sessions, spec, Fs] = computeSessionFigure(obj, fig, idx, opts)
        rows = runSessionFigure(obj, id, idx, opts)
        B = batchYLimits(obj, idx, spec, opts)
        tf = usePagePool(obj, n)
        job = submitPage(obj, F, spec, onPool, page)
        out = pageOutput(obj, job, fraction, message)
        [files, stopped] = stopPages(obj, jobs)

        function obj = EphysAnalysisRunner(cfg, opts)
            %EphysAnalysisRunner  Find the config's datasets (Scan=false: later, with datasets()).
            arguments
                cfg (1,1) EphysAnalysisConfig = EphysAnalysisConfig()
                opts.ProgressFcn = []
                opts.LogFcn = @(msg) fprintf('%s\n', msg)
                opts.SearchDirs (1,:) string = string.empty(1, 0)
                opts.Scan (1,1) logical = true
            end
            obj.Config = cfg;
            obj.ProgressFcn = opts.ProgressFcn;
            obj.LogFcn = opts.LogFcn;
            obj.SearchDirs = opts.SearchDirs;
            obj.Sources = containers.Map('KeyType', 'char', 'ValueType', 'any');
            obj.SourceStamps = containers.Map('KeyType', 'char', 'ValueType', 'any');
            if opts.Scan
                obj.datasets();
                if cfg.Source.Mode == "folders"
                    [~, ~, ~, repeated] = EphysAnalysisRunner.selectedFolders(cfg.Source);
                    if ~isempty(repeated)
                        obj.logQuietly("Source.Folders lists a folder more than once; each counts as one dataset. Left out: %s", ...
                            strjoin(repeated, ", "));
                    end
                end
            end
        end

        function k = index(obj, key)
            %index  Dataset index of a key, a name or an index (0 = none).
            if isnumeric(key)
                k = key;
                if k < 1 || k > numel(obj.Outputs); k = 0; end
                return
            end
            k = find(obj.Keys == string(key), 1);
            if isempty(k); k = find(obj.Names == string(key), 1); end
            if isempty(k); k = 0; end
        end

        function root = outputRoot(obj, cfg)
            %outputRoot  The {OutputRoot} token: Source.OutputRoot, else Root,
            %   else the folder above the first dataset's output folder.
            %   ROOT = r.outputRoot(CFG) reads CFG's Source (run passes the
            %   config it started with); without CFG, Config's.
            if nargin < 2 || isempty(cfg); cfg = obj.Config; end
            S = cfg.Source;
            root = S.OutputRoot;
            if root == ""; root = S.Root; end
            if root == "" && ~isempty(obj.Outputs)
                root = string(fileparts(obj.datasetFolder(1)));
            end
        end

        function f = datasetFolder(obj, k)
            %datasetFolder  The {OutputFolder} token of dataset K: its output folder.
            out = obj.Outputs(k);
            if ~isempty(out.Dataset)
                f = string(out.Dataset.outputFolder());
            else
                f = out.Folder;
            end
        end

        function F = takeBatchFigure(obj, k, id, i)
            %takeBatchFigure  The figure batchYLimits kept for dataset K, figure ID, observation I (and forget it); [] = none.
            F = [];
            key = sprintf('%d|%s|%d', k, id, i);
            if isempty(obj.BatchCache) || ~isKey(obj.BatchCache, key); return; end
            F = obj.BatchCache(key);
            w = whos('F');
            obj.BatchCacheUsedMB = max(0, obj.BatchCacheUsedMB - w.bytes / 2^20);
            remove(obj.BatchCache, key);
        end

        function clearBatchCache(obj, k, id)
            %clearBatchCache  Forget the figures batchYLimits kept: every one, or those of dataset K and figure ID.
            if isempty(obj.BatchCache); return; end
            if nargin < 2
                obj.BatchCache = [];
                obj.BatchCacheUsedMB = 0;
                return
            end
            stale = keys(obj.BatchCache);
            stale = stale(startsWith(stale, sprintf('%d|%s|', k, id)));
            for s = stale
                F = obj.BatchCache(s{1}); %#ok<NASGU>
                w = whos('F');
                obj.BatchCacheUsedMB = max(0, obj.BatchCacheUsedMB - w.bytes / 2^20);
                remove(obj.BatchCache, s{1});
            end
        end

        function clearSources(obj)
            %clearSources  Forget the loaded sources, every dataset's cached data and what the preview's computes kept (FigureCache).
            if ~isempty(obj.Sources); remove(obj.Sources, keys(obj.Sources)); end
            if ~isempty(obj.SourceStamps); remove(obj.SourceStamps, keys(obj.SourceStamps)); end
            for k = 1:numel(obj.Outputs); obj.Outputs(k).clearCache(); end
            obj.FigureCache = obj.FigureCache([]);
        end

        function keepFigureCache(obj, K)
            %keepFigureCache  Keep what a compute found or made (figureCompute's K) first in FigureCache, the rest after it, up to FigureCacheMB.
            %   An entry K took from FigureCache (K.from) moves to the front;
            %   the oldest go once the entries pass FigureCacheMB.
            C = obj.FigureCache;
            old = true(1, numel(C));
            old([K([K.from] > 0).from]) = false;
            C = [reshape(K, 1, []) C(old)];
            for i = 1:numel(C); C(i).from = 0; end
            n = find(cumsum([C.bytes]) > obj.FigureCacheMB * 2^20, 1);
            if ~isempty(n); C = C(1:max(numel(K), n - 1)); end
            obj.FigureCache = C;
        end

        function back = holdPageLooks(obj)
            %holdPageLooks  Take the user's plot design and remembered plot rules once, for every page drawn until BACK is cleared.
            %   BACK = r.holdPageLooks() keeps them in PageLooks
            %   (pageLooksNow: PlotDesign.current and the PlotAesthetics
            %   preference group), unless they are held already, and
            %   returns an onCleanup that forgets them when this call took
            %   them ([] otherwise). run() takes them when it starts, so the
            %   runDataset and runSessionFigure it calls draw in the run's;
            %   called alone, each takes its own. submitPage draws every
            %   page in them, in this MATLAB and on the workers alike: a
            %   design chosen or a look remembered while the pages are
            %   drawn (EphysFigGenApp's window stays usable during a run)
            %   is the next run's.
            back = [];
            if ~isempty(obj.PageLooks); return; end
            obj.PageLooks = EphysAnalysisRunner.pageLooksNow();
            back = onCleanup(@() obj.forgetPageLooks());
        end
    end

    methods (Hidden)
        function freshOutputs(obj, k, stamp)
            %freshOutputs  Before dataset K (an index, key or name) is computed from outputs of STAMP: forget what was loaded under another stamp.
            %   DatasetRuns.run calls it with its StampFcn's text (outputsStamp).
            %   The source kept in Sources (hasUnits, the trials, ...) and the
            %   data the dataset's DatasetOutputs caches (the sorting, the
            %   signals) are of the files as they were when they were read: when
            %   STAMP is not the one of the last call for K, they are dropped and
            %   read again. The first call only notes STAMP. "" (outputs
            %   ignored) does nothing.
            i = obj.index(k);
            if i == 0 || stamp == ""; return; end
            key = char(obj.Keys(i));
            if isKey(obj.SourceStamps, key) && obj.SourceStamps(key) ~= stamp
                if isKey(obj.Sources, key); remove(obj.Sources, key); end
                obj.Outputs(i).clearCache();
                obj.FigureCache = obj.FigureCache([]);
            end
            obj.SourceStamps(key) = stamp;
        end

        function files = datasetReports(obj, m)
            %datasetReports  The report file(s) the last run wrote for the M-th dataset it ran (Report.PerDataset).
            %   FILES = r.datasetReports(M), M the dataset's place in run's
            %   Datasets=: none when the run was canceled before that
            %   dataset's report. ReportFiles holds each dataset's files
            %   together, in the run's order, so two datasets of one name
            %   are told apart whatever their reports are called ("_2").
            %   EphysPipeline.runAnalysis lists them on the dataset's row.
            n = 1 + (obj.Config.Report.Format == "both");   % an HTML and a PDF
            at = (m - 1) * n + (1:n);
            files = obj.ReportFiles(at(at <= numel(obj.ReportFiles)));
        end

        function forgetPageLooks(obj)
            %forgetPageLooks  Forget the looks holdPageLooks took (the next pages read them anew).
            if isvalid(obj); obj.PageLooks = []; end
        end

        function noteWritten(obj, files)
            %noteWritten  Add FILES (figure files, or a session figure's data file, this run just wrote) to WrittenFiles, each once (EphysDataset.pathKey).
            files = reshape(string(files), 1, []);
            files = files(files ~= "");
            if isempty(files); return; end
            files = files(~ismember(EphysDataset.pathKey(files), EphysDataset.pathKey(obj.WrittenFiles)));
            obj.WrittenFiles = [obj.WrittenFiles unique(files, 'stable')];
        end

        function addFailureEntry(obj, rspec, status, message, label, id)
            %addFailureEntry  The report entry of a figure that failed or drew nothing (STATUS, MESSAGE); never throws.
            %   runDataset and runSessionFigure write the figure's Results row
            %   first: an entry that cannot be added (addReportFigure throws)
            %   is said in the Log ("<label>: <id>: its report entry could not
            %   be added: ...") and appended to that row's Message, so the row
            %   stays and the error that stopped the figure is not hidden.
            try
                obj.Report = addReportFigure(obj.Report, rspec, [], Status=status, Message=message);
            catch MR
                obj.logQuietly("%s: %s: its report entry could not be added: %s", label, id, MR.message);
                if height(obj.Results) > 0
                    obj.Results.Message(end) = obj.Results.Message(end) + "; its report entry could not be added: " + string(MR.message);
                end
            end
        end

        function logQuietly(obj, fmt, varargin)
            %logQuietly  log, but a LogFcn that throws is the warning EphysAnalysisRunner:LogFcn, never an error.
            %   What a run says while it draws, records and ends: a LogFcn that
            %   throws must not turn a figure that was drawn into a failure
            %   (a second row), hide the error that stopped a figure or a run,
            %   or fail a run that finished.
            try
                obj.log(fmt, varargin{:});
            catch ME
                warning('EphysAnalysisRunner:LogFcn', 'The Log could not be written: %s', ME.message);
            end
        end

        function keepStray(obj, files)
            %keepStray  FILES a page wrote before it failed (drawExportPage Partial=: its report image or PDF page threw after exportFigure had written them): this run's (noteWritten), and the figure's row's (takeStrayFiles).
            obj.noteWritten(files);
            files = reshape(string(files), 1, []);
            obj.StrayFiles = [obj.StrayFiles files(files ~= "")];
        end

        function files = takeStrayFiles(obj)
            %takeStrayFiles  The files pages that failed wrote since the last call (keepStray), and forget them: for the figure's row.
            files = obj.StrayFiles;
            obj.StrayFiles = string.empty(1, 0);
        end

        function tf = writtenByThisRun(obj, files)
            %writtenByThisRun  Whether any of FILES is one this run wrote (WrittenFiles, compared as paths).
            tf = ~isempty(obj.WrittenFiles) && any(ismember(EphysDataset.pathKey(reshape(string(files), 1, [])), ...
                EphysDataset.pathKey(obj.WrittenFiles)));
        end
    end

    methods (Static, Hidden)
        function L = pageLooksNow()
            %pageLooksNow  The user's plot design and remembered plot rules as they are now: what a run's pages are drawn in.
            %   L.design: PlotDesign.current() (a design struct: drawExportPage
            %   Design=); L.rules: the PlotAesthetics preference group as a
            %   struct, a field per kind (drawExportPage UserRules=;
            %   PlotAesthetics.userRules FROM), struct() when none is
            %   remembered.
            rules = struct();
            g = PlotAesthetics.PrefGroup;
            if AppPrefs.ispref(g); rules = AppPrefs.getpref(g); end
            L = struct('design', PlotDesign.current(), 'rules', rules);
        end
    end

    methods (Static)
        function ids = idList(sel, all)
            %idList  The ids a Figures= / SessionFigures= option names.
            %   IDS = EphysAnalysisRunner.idList(SEL, ALL): [] (an empty
            %   numeric, the options' default) = ALL() (e.g. the enabled
            %   ones); any empty string (string.empty(1, 0)) = none; else
            %   SEL's ids as a string row ("" dropped).
            if isnumeric(sel) && isempty(sel)
                ids = reshape(string(all()), 1, []);
                return
            end
            ids = reshape(string(sel), 1, []);
            ids = ids(ids ~= "");
        end

        function T = emptyResults()
            T = table(strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), zeros(0, 1), ...
                'VariableNames', {'Dataset', 'Plot', 'Kind', 'Status', 'Message', 'Files', 'Seconds'});
        end

        function [folders, missing, legacy, repeated] = selectedFolders(S)
            %selectedFolders  The output folders a folders-mode Source runs: Folders, or with Selection "list" those Datasets names.
            %   [FOLDERS, MISSING] = EphysAnalysisRunner.selectedFolders(S)
            %   (a config's Source): every folder of S.Folders with Selection
            %   "all"; with "list" the folders of S.Folders that S.Datasets
            %   names (the analysis app's Run ticks, gatherSourceSection),
            %   compared as paths (EphysDataset.pathKey: "\" or "/", a
            %   trailing separator, and on Windows case, alike), in Folders'
            %   order. MISSING: the entries of S.Datasets that name no folder
            %   of S.Folders. A folder S.Folders lists more than once
            %   (compared the same way) is in FOLDERS once, as first written:
            %   twice, it would be two sessions of one recording.
            %
            %   [..., LEGACY, REPEATED] = ... also returns the later entries
            %   left out of FOLDERS for that (the constructor logs them).
            %
            %   [..., LEGACY] = ... is true for a "list" written before folders
            %   mode had a selection of its own: a project's dataset keys
            %   (root-relative, "Subj/Rec") that the analysis app carried into
            %   folders mode (File > Open from database..., the mode drop-down)
            %   and that folders mode then ignored, running every folder. Such
            %   a list is not empty, names no folder of S.Folders and holds no
            %   absolute path, and every entry of S.Folders is absolute (the app
            %   gives absolute folders: Open from database..., Add folder...;
            %   its folders-mode ticks are Folders entries themselves, so a
            %   folder ticked and then taken off Folders stays absolute). A
            %   config whose Folders are relative (a script's: "recA") is never
            %   read so: there a relative name that is no folder of Folders (one
            %   taken off since) is missing, as any. It runs as it ran then: FOLDERS is every
            %   folder of S.Folders, MISSING none. datasets() warns
            %   (EphysAnalysisRunner:LegacySelection), validate lists it as a
            %   warning, and the analysis app says it on its status bar and in
            %   its Log and ticks every folder.
            %
            %   This is the one reading of a folders-mode selection: datasets(),
            %   EphysAnalysisScript.standalone, validate and the analysis app's
            %   ticks (selectionTicks) take it from here.
            folders = reshape(string(S.Folders), 1, []);
            repeated = string.empty(1, 0);
            if numel(folders) > 1
                [~, first] = unique(EphysDataset.pathKey(folders), 'stable');
                again = true(1, numel(folders));
                again(first) = false;
                repeated = folders(again);
                folders = folders(~again);
            end
            missing = string.empty(1, 0);
            legacy = false;
            if S.Selection ~= "list"; return; end
            want = reshape(string(S.Datasets), 1, []);
            have = EphysDataset.pathKey(folders);
            key = EphysDataset.pathKey(want);
            named = ismember(key, have);
            if ~isempty(want) && ~any(named) && ~any(isAbsolutePath(want)) && ~isempty(folders) && all(isAbsolutePath(folders))
                legacy = true;   % a project's keys from before folders mode had ticks: every folder, as then
                return
            end
            missing = want(~named);
            folders = folders(ismember(have, key));
            repeated = repeated(ismember(EphysDataset.pathKey(repeated), key));
        end

        function m = keptText(n)
            %keptText  What a Results row's Message adds for N pages whose files were kept ("" for none).
            %   With Export.Overwrite off a page whose files all exist is
            %   not written again: its files are listed in the row's Files
            %   all the same, and the Message ("<n> observation(s)", "<n>
            %   tile(s)") gains "; <N> kept: files on disk from an earlier
            %   run, not overwritten (Export.Overwrite off)", so a reader can
            %   tell them from the files this run wrote.
            m = "";
            if n > 0
                m = sprintf("; %d kept: files on disk from an earlier run, not overwritten (Export.Overwrite off)", n);
            end
        end

        function m = overlapText(n)
            %overlapText  What a Results row's Message adds for N pages not written because a file this run wrote is at their path ("" for none).
            %   Two datasets (or figures) whose pages the file name does not
            %   tell apart (an Export.FilenamePattern and Folder without {Name}
            %   or {OutputFolder}; validate warns of it) would write one file:
            %   the first page's is written, and a later page of the same run
            %   at that path is not written over, whatever Export.Overwrite
            %   says (nor is it "kept": the file is this run's, of another
            %   page). Its row's Message gains "; <N> not written: this run
            %   already wrote a file at that path (the file names do not tell
            %   the datasets or figures apart)", and its Files leave it out.
            m = "";
            if n > 0
                m = sprintf("; %d not written: this run already wrote a file at that path (the file names do not tell the datasets or figures apart)", n);
            end
        end

        function files = reportFiles(cfg, tokens)
            %reportFiles  The report file(s) a run writes, for one dataset's folder tokens.
            %   FILES = EphysAnalysisRunner.reportFiles(CFG, TOKENS):
            %   Report.Folder filled with TOKENS (OutputFolder, OutputRoot,
            %   Root, Name; figureFileName Kind "folder"), Report.FileName,
            %   "_<Name>" with Report.PerDataset, then ".html" and / or ".pdf"
            %   as Report.Format says. TOKENS are those of the first dataset
            %   for a report over all of them (run).
            arguments
                cfg (1,1) EphysAnalysisConfig
                tokens (1,1) struct
            end
            P = cfg.Report;
            base = fullfile(figureFileName(P.Folder, tokens, Kind="folder"), P.FileName);
            if P.PerDataset; base = base + "_" + regexprep(tokens.Name, '[^\w\-\.]', '_'); end
            files = string.empty(1, 0);
            if ismember(P.Format, ["html" "both"]); files(end+1) = base + ".html"; end
            if ismember(P.Format, ["pdf" "both"]); files(end+1) = base + ".pdf"; end
        end

        function f = sessionOutputName(pattern, spec, row, facet, group, i, n)
            %sessionOutputName  The file name (no extension) of a session figure's observation.
            %   F = EphysAnalysisRunner.sessionOutputName(PATTERN, SPEC, ROW,
            %   FACET, GROUP, I, N): figureOutputName for observation I of N
            %   (ROW, a row of sessionFigureObservations' table) of the
            %   session figure SPEC, {Name} the FACET's label and {Group}
            %   GROUP. Its {Unit}: "site_ch<N>" (units matched by site), the
            %   mapping's cell, "ch<N>" or "dataset". runSessionFigure adds
            %   "_2", "_3", ... when two observations' names meet.
            switch string(row.kind)
                case "unit"
                    if spec.sessions.match == "mapping"
                        unit = string(row.label);
                    else
                        unit = "site_ch" + row.channel;
                    end
                case "channel"
                    unit = "ch" + row.channel;
                    if ~isfinite(row.channel); unit = string(row.label); end
                otherwise
                    unit = "dataset";
            end
            obs = struct('kind', row.kind, 'label', row.label, 'unitId', NaN, 'channel', row.channel, 'column', row.column, ...
                'meta', table(unit, "", 'VariableNames', {'label', 'class'}), 'groupLabel', group);
            f = figureOutputName(pattern, facet, spec, obs, i, n);
        end
    end
end


function tf = isAbsolutePath(p)
%isAbsolutePath  Whether each path is absolute on some system: "C:\" or "C:/", "\\server", or "/" first (selectedFolders).
%   A Windows path is absolute on any computer (a config written on one may
%   be read on another), so the test does not depend on where it runs. A
%   project's dataset key is relative to the root (EphysProject.datasetKey;
%   absolute only for a recording outside it, which then is no list of a
%   project's keys this test can tell from folders).
p = reshape(string(p), 1, []);
tf = false(1, numel(p));
for k = 1:numel(p)
    tf(k) = ~isempty(regexp(char(p(k)), '^([A-Za-z]:[\\/]|[\\/])', 'once'));
end
end
