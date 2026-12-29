function files = wikiScreenshots(outFolder, opts)
%wikiScreenshots  Take the wiki's EphysPipelineApp screenshots headlessly.
%   FILES = wikiScreenshots(OUTFOLDER) opens the app on a generated
%   synthetic project (createSyntheticProject, "standard" preset) at
%   1240x800, drives it through its own methods and saves each shot with
%   exportapp into OUTFOLDER under the name the wiki's images/ folder uses:
%     app-copy-tab.png      Copy tab after Find sessions and Preview (dry
%                           run), over a source made from the project's
%                           recordings and ePsych files (in
%                           wiki_shots_work beside the project, removed at
%                           the end): four sessions paired, one ePsych file
%                           unpaired
%     app-trials-mismatch.png  Trials tab: the late-start dataset (the
%                           second) loaded, its count mismatch not yet cut
%     app-trials-resolved.png  the same after its cuts and Approve pairing
%     app-trials-clean.png  Trials tab: auto approval, prefetch, a clean
%                           dataset loaded
%                           (The Trials shots show the TrialType and
%                           RespCode columns and TrialType labels.)
%     app-project-empty.png Project tab before a project is scanned: the
%                           "No project is loaded yet." card (taken first,
%                           on the app as it opens)
%     app-project-tab.png   Project tab, first dataset active
%     app-probe-tab.png     Probe tab: the project's probe with channel 13
%                           of the first dataset excluded (cleared again
%                           after the shot)
%     app-artifacts-tab.png Artifacts tab after Detect / Preview; the first
%                           dataset has a manual period
%     app-ica-components.png  the ICA components window on the first
%                           dataset (ICA enabled, its model fitted): the
%                           suggested components ticked (the first one when
%                           none is suggested), the first ticked one shown
%     app-ica-panel.png     Artifacts tab, its ICA settings tab, once that
%                           choice is saved (ICA switched off again after
%                           the shot; the dataset keeps its model and choice)
%     app-sorting-tab.png   Sorting tab
%     app-signals-tab.png   Signals tab
%     app-spikes-tab.png    Spikes tab after its Preview
%     app-export-tab.png    Export tab, the step on with NWB ticked, and its
%                           plan (as it was again after the shot)
%     app-analysis-tab.png  Analysis tab: the step on, an analysis config
%                           like wikiToolScreenshots' (a figure of each
%                           kind and a session figure) chosen, its figures
%                           table and its plan (switched off
%                           again after the shot)
%     app-diagram-tab.png   Diagram tab, Every parameter view
%     app-diagram-overview.png  Diagram tab, Data-flow overview view
%     app-synthetic-tab.png Synthetic tab after Preview (built-in task)
%     app-run-plan.png      Run tab after Validate + Plan (run diagram and
%                           resource monitor shown)
%     app-run-results.png   Run tab after a full serial run
%     app-visualize-traces.png   Visualize tab: the first dataset's
%                           recording around its manual and first automatic
%                           artifact period, units, detected spikes and TTL
%                           rows over the traces
%     app-visualize-heatmap.png  the same window as a heatmap, high-passed
%     app-review-tab.png    Review tab, the first dataset's second unit
%                           (the ground-truth sort has no .bin, so its
%                           shank plot shows the template)
%     app-review-notes.png  the units table scrolled to Notes, two typed
%     app-cleanup-tab.png   Clean up tab after Preview
%   Run it with MATLAB R2025a under -batch (see README.md here):
%     matlab -batch "addpath('C:\src\ephys_analysis\tools\wiki'); wikiScreenshots('C:\temp\shots', Source='C:\temp\src', Project='C:\temp\wiki_shots\synthetic_ephys')"
%
%   Options
%     Source   source tree to run (default: this repository). Give a
%              git archive snapshot of the commit the wiki documents; only
%              its pipeline, analysis, vendor and toolboxes folders go on
%              the path, so .claude/worktrees copies never shadow the app.
%     Shots    names of the shots to take (default: all, as listed above)
%     Project  folder for the synthetic project (default: a new temp
%              folder). A folder that already holds one (its
%              synthetic_pipeline.json) is opened as it is, not rewritten:
%              the Visualize and Review shots then use its run outputs
%              when it has them, so a subset of shots needs no new run.
%              The run shots always run the pipeline. wikiToolScreenshots
%              takes such a folder too
%     Config   a pipeline config of a real project to take the shots on,
%              instead of the synthetic one (Project is then ignored). Its
%              project is opened as it is and written to as the synthetic
%              one would be (Review notes, the ICA choice, trial
%              pairings, a Run), so give it a copy of the data, with the
%              config's and the manifests' paths pointing into the copy and
%              Transfer and AnalysisCopy off. Each shot that changes a
%              setting puts it back (ICA, the probe's excluded channels);
%              the Trials shots use the first dataset whose pairing needed
%              cuts, the Copy shot the subject with the most sessions, and
%              the Probe shot the first dataset's own excluded channels
%              (channel 13 only when it has none)
%     Work     folder for the Copy tab's source and the probe files, made
%              for the run and removed at its end (default:
%              wiki_shots_work beside the project). Give two calls that
%              share a project one each
%     Wait     seconds to let the page render before each shot (default 2;
%              the results shot waits 10x as long). On a busy machine
%              exportapp can capture a stale frame, so run it when no other
%              MATLAB is working
%
%   The pipeline runs when app-run-results is wanted, or when a Visualize or
%   Review shot is and the synthetic project has no run outputs yet (a real
%   project's are shown as they are). The run leaves
%   the project processed; the Review notes are written to its sorted
%   output (cluster_notes.tsv).
%
%   Every shot is in the light theme (wikiLightTheme).
%
%   The app keeps its preferences in a temporary file for the run
%   (AppPrefs.useTemporary), so every shot shows the defaults and your own
%   preferences are never read or changed, even when MATLAB has to be
%   killed (kill it if exportapp hangs: it has, now and then). SOURCE must
%   be a commit that has AppPrefs.
%
%   See also wikiToolScreenshots, AppPrefs, EphysPipelineApp, exportapp.

arguments
    outFolder (1,1) string
    opts.Source (1,1) string = string(fileparts(fileparts(fileparts(mfilename('fullpath')))))
    opts.Shots (1,:) string = ["app-copy-tab.png" "app-project-empty.png" "app-project-tab.png" "app-trials-clean.png" ...
        "app-trials-mismatch.png" "app-trials-resolved.png" "app-probe-tab.png" "app-artifacts-tab.png" ...
        "app-ica-components.png" "app-ica-panel.png" "app-sorting-tab.png" "app-signals-tab.png" "app-spikes-tab.png" "app-export-tab.png" ...
        "app-analysis-tab.png" "app-diagram-tab.png" "app-diagram-overview.png" "app-synthetic-tab.png" "app-run-plan.png" ...
        "app-run-results.png" "app-visualize-traces.png" "app-visualize-heatmap.png" ...
        "app-review-tab.png" "app-review-notes.png" "app-cleanup-tab.png"]
    opts.Project (1,1) string = ""
    opts.Config (1,1) string = ""
    opts.Work (1,1) string = ""
    opts.Wait (1,1) double {mustBeNonnegative} = 2
end
realData = opts.Config ~= "";   % a real project's copy, not the synthetic one

src = opts.Source;
addpath(src);   % addpath_nogit and the root-level functions
for d = ["pipeline" "analysis" "vendor" "toolboxes"]
    if isfolder(fullfile(src, d)); addpath_nogit(fullfile(src, d)); end
end
fprintf('app: %s\n', which('EphysPipelineApp'));
if ~isfolder(outFolder); mkdir(outFolder); end
proj = opts.Project;
if realData
    assert(isfile(opts.Config), "wikiScreenshots:NoConfig", "No config file %s.", opts.Config);
    proj = string(fileparts(opts.Config));
    cfgFile = opts.Config;
else
    if proj == ""
        proj = string(fullfile(tempdir, "wiki_shots_" + string(datetime('now', 'Format', 'yyyyMMdd_HHmmss')), "proj"));
    end
    cfgFile = fullfile(proj, 'synthetic_pipeline.json');
end
reuse = realData || isfile(cfgFile);
work = opts.Work;   % the Copy tab's source and the probe folder, removed at the end
if work == ""; work = fullfile(fileparts(proj), "wiki_shots_work"); end
if ~isfolder(work); mkdir(work); end
removeWork = onCleanup(@() rmdir(work, 's'));
files = strings(1, 0);

restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU> the app starts from no preferences; yours are untouched
wikiLightTheme();   % the wiki's pictures are light, whatever this computer's theme

app = EphysPipelineApp;
closeApp = onCleanup(@() closeIt(app));
app.Fig.Position = [40 40 1240 800];
drawnow;
if want("app-project-empty.png")   % before any project: the empty-state card
    app.selectTab(app.TabProject);
    shot("app-project-empty.png", 1);
end
mismatch = 2;   % the late-start dataset: makeSyntheticProject's second scenario
wantTrials = want("app-trials-mismatch.png") || want("app-trials-resolved.png");
if reuse
    fprintf('project: %s (reused)\n', proj);
    app.openConfigFile(cfgFile);
    app.onScan();
    app.selectTab(app.TabProject);
else
    S = app.createSyntheticProject(proj, Preset="standard", Overwrite=true);
    for k = 1:numel(S.datasets)   % approve each pairing with the cuts its scenario needs
        c = S.datasets(k).expectedCuts;
        if (any(c.trials) || any(c.intervals)) && ~(k == mismatch && wantTrials)
            d = app.Project.dataset(S.datasets(k).name);
            P = d.pairTrials(Cuts=c, Warn=false);
            d.setTrialPairing(P, "approved");
        end
    end
    % A manual artifact period on the first dataset, just after its first
    % automatic one, for the Artifacts and Visualize shots.
    d = app.Project.Datasets(1);
    a = S.datasets(1).artifacts(1, 2) + 0.6;
    d.addArtifact(a, a + 0.3);
    app.saveManifests(d);
end
app.refreshDatasetsTable();
app.selectDataset(1);
app.TrialsAutoApproveCheckBox.Value = true;
app.onTrialsSettingsChanged();
app.TrialsParamColumns = ["TrialType" "RespCode"];   % what the Trials table's and plot's context menus set
app.TrialsLabelParams = "TrialType";

if want("app-copy-tab.png")
    % A source like the lab's, from the project: its ePsych files in
    % nas/epsych_files/<subject>/, its recording folders (the .rhd files
    % only) in nas/intan_files/<subject>/, plus one ePsych file two hours
    % later that no recording pairs with.
    subj = string(app.Project.Datasets(1).Name).extractBefore("_");
    if realData   % the subject with the most sessions: a fuller table
        all = extractBefore(string({app.Project.Datasets.Name}), "_");
        [u, ~, k] = unique(all);
        [~, m] = max(accumarray(k(:), 1));
        subj = u(m);
    end
    ep = fullfile(work, "nas", "epsych_files", subj);
    mkdir(ep);
    E = dir(fullfile(proj, subj, subj + "_*", subj + "_*.mat"));
    E = E(~cellfun(@isempty, regexp({E.name}, '^.+_\d{6}T\d{6}\.mat$', 'once')));
    for k = 1:numel(E)
        copyfile(fullfile(E(k).folder, E(k).name), ep);
        [~, rec] = fileparts(E(k).folder);
        mkdir(fullfile(work, "nas", "intan_files", subj, rec));
        copyfile(fullfile(E(k).folder, "*.rhd"), fullfile(work, "nas", "intan_files", subj, rec));
    end
    [~, last] = fileparts(E(end).name);
    t = datetime(extractAfter(last, subj + "_"), 'InputFormat', 'yyMMdd''T''HHmmss') + hours(2);
    copyfile(fullfile(E(end).folder, E(end).name), fullfile(ep, subj + "_" + string(t, 'yyMMdd''T''HHmmss') + ".mat"));
    days = arrayfun(@(k) datetime(extractBetween(string(E(k).name), subj + "_", "T"), 'InputFormat', 'yyMMdd'), 1:numel(E));
    app.selectTab(app.TabCopy);
    app.CopySubjectField.Value = char(subj);
    app.CopyFromDatePicker.Value = min(days);
    app.CopyToDatePicker.Value = max(days);
    app.CopyEpsychRootField.Value = char(fullfile(work, "nas", "epsych_files"));
    app.CopyRecordingRootsField.Value = char(fullfile(work, "nas", "intan_files"));
    app.CopyDestRootField.Value = char(fullfile(work, "local"));
    if ~realData
        app.CopyMinDurationField.Value = 0.5;   % the synthetic recordings are about a minute long
    end
    app.onCopyFind();
    app.onCopyRun(true);
    scroll(app.CopyLogArea, 'top');   % scrolled to the bottom, the log exported blank
    shot("app-copy-tab.png", 1);
end

if wantTrials
    % As the Quick Start does it: load the late-start dataset, see the
    % mismatch, cut from the start and approve. A reused project had it
    % approved already, so its record is cleared first. This comes before
    % the Prefetch below, which has no pairing left to review then.
    app.selectTab(app.TabTrials);
    if realData   % the first dataset whose pairing needed cuts, else the second
        mismatch = min(2, app.Project.NumDatasets);
        for k = 1:app.Project.NumDatasets
            rec = app.Project.Datasets(k).TrialPairing;
            if isstruct(rec) && isfield(rec, 'cut_trials') && (any(rec.cut_trials) || any(rec.cut_intervals))
                mismatch = k;
                break
            end
        end
    end
    app.selectDataset(mismatch);
    d = app.currentDataset();
    if reuse
        rec = d.TrialPairing;
        c = struct('trials', [0 0], 'intervals', [0 0]);   % never approved: no cuts
        if isstruct(rec) && isfield(rec, 'cut_trials')
            c = struct('trials', rec.cut_trials, 'intervals', rec.cut_intervals);
        end
        d.setTrialPairing([]);
        app.saveManifests(d);
    else
        c = S.datasets(mismatch).expectedCuts;
    end
    app.onTrialsLoad("recorded");
    shot("app-trials-mismatch.png", 1);
    s = app.TrialsCutSpinners;
    s(1, 1).Value = c.trials(1);    s(1, 2).Value = c.trials(2);
    s(2, 1).Value = c.intervals(1); s(2, 2).Value = c.intervals(2);
    app.onTrialsCutsChanged();
    app.onTrialsApprove("approved");
    shot("app-trials-resolved.png", 1);
    app.selectDataset(1);
end

if want("app-trials-clean.png")
    app.selectTab(app.TabTrials);
    app.onSelectDatasets("all");
    app.onTrialsPrefetch();
    app.onSelectDatasets("none");
    app.selectDataset(1);
    app.onTrialsLoad("recorded");
    shot("app-trials-clean.png", 1);
end

app.selectDataset(1);
app.selectTab(app.TabProject);
shot("app-project-tab.png", 1);

if want("app-probe-tab.png")
    % A probe folder with the project's probe and the repository's library.
    pf = fullfile(work, "probes");
    mkdir(pf);
    copyfile(fullfile(src, "pipeline", "probes", "*.json"), pf);
    probe = app.Config.Probe.DefaultProbeFile;
    copyfile(probe, pf);
    app.selectTab(app.TabProbe);
    app.ProbeFolderField.Value = char(pf);
    app.refreshProbeList();
    [~, n, e] = fileparts(probe);
    app.selectProbeRow(find(endsWith(app.ProbePaths, n + e), 1));
    ex0 = app.ExcludeChannelsField.Value;   % the dataset's own (syncExcludeField)
    if strtrim(string(ex0)) == ""
        app.ExcludeChannelsField.Value = '13';
        app.onApplyExclude("selected");
    end
    app.onProbeSelected();
    shot("app-probe-tab.png", 1);
    app.ExcludeChannelsField.Value = ex0;
    app.onApplyExclude("selected");
end

if want("app-artifacts-tab.png")
    app.selectTab(app.TabArtifacts);
    app.onDetectArtifacts();
    app.showArtResults(true);   % the preview's summary, hidden at first
    shot("app-artifacts-tab.png", 1.5);
    app.showArtResults(false);
end

if want("app-ica-components.png") || want("app-ica-panel.png")
    % ICA enabled for these two shots only: ICA components... fits the
    % first dataset's model (or reads it back), its suggestion is ticked
    % and saved as the dataset's choice, then ICA is switched off again so
    % the run and the other shots are as before.
    app.selectDataset(1);
    app.selectTab(app.TabArtifacts);
    icaTab = app.ICAEnableCheckBox.Parent.Parent;
    tab0 = app.ArtSettingsTabs.SelectedTab;
    ica0 = app.ICAEnableCheckBox.Value;   % a real project's config may have ICA on: put back after
    app.ICAEnableCheckBox.Value = true;
    app.onArtifactControlsChanged();
    app.onICAComponents();
    dlg = app.ICADialog;
    if ~realData || isempty(dlg.remove())   % a real dataset shows the components picked for it
        dlg.suggest();
    end
    if isempty(dlg.remove()); dlg.tick(1); end
    r = dlg.remove();
    dlg.select(r(1));
    shot("app-ica-components.png", 2, dlg.Fig);
    dlg.save();
    app.ArtSettingsTabs.SelectedTab = icaTab;
    shot("app-ica-panel.png", 1.5);
    app.ArtSettingsTabs.SelectedTab = tab0;
    app.ICAEnableCheckBox.Value = ica0;
    app.onArtifactControlsChanged();
end

app.selectTab(app.TabSorting);
shot("app-sorting-tab.png", 1);
app.selectTab(app.TabSignals);
shot("app-signals-tab.png", 1);
if want("app-spikes-tab.png")
    app.selectTab(app.TabSpikes);
    app.onSpikesPreview();
    shot("app-spikes-tab.png", 1);
end
app.selectTab(app.TabExport);
if want("app-export-tab.png")
    % The step on with NWB ticked, so its plan shows, for the shot only: the
    % run needs no Python with pynwb.
    exp0 = [app.ExpEnableCheckBox.Value app.ExpNWBCheckBox.Value];
    app.ExpEnableCheckBox.Value = true;
    app.ExpNWBCheckBox.Value = true;
    app.ExpNWBCheckBox.ValueChangedFcn(app.ExpNWBCheckBox, []);
    app.refreshStepPlan("export");
    shot("app-export-tab.png", 1);
    app.ExpEnableCheckBox.Value = exp0(1);
    app.ExpNWBCheckBox.Value = exp0(2);
    app.ExpNWBCheckBox.ValueChangedFcn(app.ExpNWBCheckBox, []);
end
if want("app-analysis-tab.png")
    % wikiToolScreenshots' "Synthetic quick look", saved in the work folder.
    % The step is switched off again, so the run does not draw it.
    a = EphysAnalysisConfig();
    a.Name = "Synthetic quick look";
    file = fullfile(work, "synthetic_quicklook.json");
    if realData
        a.Name = "Quick look";
        file = fullfile(work, "quicklook.json");
    end
    a.Description = "A figure of each kind, grouped by Depth";
    a.Defaults.Selection.groupBy = "Depth";
    a.Export.Formats = "png";
    a = a.addFigure("rasterPsth", Id="unit_card");
    a = a.addFigure("tuning", Id="tuning");
    a = a.addFigure("heatmap", Id="heatmap");
    a = a.addFigure("probemap", Id="probemap");
    a = a.addFigure("corrmap", Id="corrmap");
    a = a.addFigure("continuous", Id="lfp");
    a = a.addFigure("rasterPsth", Id="unit_days");   % drawn once across the sessions: "across sessions" in the table
    a.Figures(end).sessions.enabled = true;
    a.save(file);
    app.AnaEnableCheckBox.Value = true;
    app.onAnalysisControlsChanged("enable");
    app.AnaConfigField.Value = char(file);
    app.onAnalysisControlsChanged("file");
    app.selectTab(app.TabAnalysis);
    app.refreshStepPlan("analysis");
    shot("app-analysis-tab.png", 1.5);
    app.AnaEnableCheckBox.Value = false;
    app.AnaConfigField.Value = '';
    app.onAnalysisControlsChanged("file");
end
if want("app-diagram-tab.png") || want("app-diagram-overview.png")
    app.selectTab(app.TabFlow);
    app.FlowViewDropDown.Value = "detail";   % the overview is the default
    app.onFlowViewChanged();
    shot("app-diagram-tab.png", 2.5);
    app.FlowViewDropDown.Value = "overview";
    app.onFlowViewChanged();
    shot("app-diagram-overview.png", 2.5);
end
if want("app-synthetic-tab.png")
    app.selectTab(app.TabSynthetic);
    app.onSynthPreview();
    shot("app-synthetic-tab.png", 1.5);
end

afterRun = ["app-visualize-traces.png" "app-visualize-heatmap.png" "app-review-tab.png" "app-review-notes.png"];
needRun = want("app-run-results.png") || (~realData && any(ismember(afterRun, opts.Shots)) && ~hasOutputs(app.Project));
if want("app-run-plan.png") || needRun
    app.RunParallelCheckBox.Value = false;   % a serial run
    app.onParallelControlsChanged();
    app.selectTab(app.TabRun);   % starts the resource monitor
    waitSample(30);
    app.onValidate();
    app.onPlan();
    waitSample(5);
    shot("app-run-plan.png", 2);
    if needRun
        t0 = tic;
        app.runPipeline(Confirm=false);   % no "Run ... ?" question: nobody is there to answer it
        fprintf('run: %s (%.0f s)\n', app.RunStepLabel.Text, toc(t0));
        waitSample(5);
        % Freeze the panel on its last sample: exportapp has hung while the
        % monitor's 2 s timer kept updating the page.
        app.stopResourceMonitor();
        shot("app-run-results.png", 10);
    end
    app.stopResourceMonitor();
end

if want("app-visualize-traces.png") || want("app-visualize-heatmap.png")
    app.selectDataset(1);
    d = app.currentDataset();
    t0 = 0;
    if ~isempty(d.ManualArtifacts)
        t0 = max(0, d.ManualArtifacts(1, 1) - 2);
    elseif realData   % no manual period: around the first detected one
        try
            A = d.outputs().Artifacts;
            if ~isempty(A.intervals); t0 = max(0, A.intervals(1, 1) - 1.5); end
        catch
        end
    end
    app.VizStartField.Value = t0;
    app.VizDurField.Value = 3;
    app.VizTraceColorDropDown.Value = 'shank';
    app.selectTab(app.TabVisualize);   % loads the dataset (onPlotVisualization)
    if any(strcmp(app.VizSourceDropDown.ItemsData, 'recording'))
        app.VizSourceDropDown.Value = 'recording';
        app.onVizControlsChanged("source");
    end
    if realData   % a real recording: from just before its third trial's onset
        E = app.VizData.events;
        k = [];
        if ~isempty(E); k = find([E.name] == "InTrial", 1); end
        if ~isempty(k) && numel(E(k).on) >= 3
            app.VizStartField.Value = max(0, E(k).on(3) - 0.5);
            app.onVizControlsChanged("view");
        end
    end
    % The automatic scale fits the artifact; a fixed one shows the signal.
    app.VizSpacingField.Value = 400;
    app.onVizControlsChanged("spacing");
    shot("app-visualize-traces.png", 2);
    app.VizModeDropDown.Value = 'heatmap';
    app.onVizControlsChanged("mode");
    app.VizHighpassField.Value = '300';
    app.onVizControlsChanged("processing");
    app.VizSpacingField.Value = 100;     % the heatmap's color range: +-100 uV
    app.onVizControlsChanged("spacing");
    shot("app-visualize-heatmap.png", 2);
end

if want("app-review-tab.png") || want("app-review-notes.png")
    app.selectDataset(1);
    app.selectTab(app.TabReview);      % names its sort (syncReviewDataset, Load=false)
    app.syncReviewDataset();           % Load dataset: reads it
    u = 2;
    if realData   % a real sort: its good unit with the most spikes
        R = app.ReviewData;
        n = double(R.nSpikes(:));
        n(lower(string(R.group(:))) ~= "good") = -1;
        [~, u] = max(n);
    end
    app.ReviewUnitsTable.Selection = u;
    app.onReviewUnitSelected(struct('Indices', [u 1]));
    shot("app-review-tab.png", 2);
    notes = ["look at it again in phy" "compare with the next unit"];   % true of any unit, a real one too
    for r = 1:2
        app.onReviewNoteEdited(struct('Indices', [r 11], 'NewData', notes(r)));
    end
    scroll(app.ReviewUnitsTable, 'column', 11);
    shot("app-review-notes.png", 1);
end

if want("app-cleanup-tab.png")
    app.selectTab(app.TabCleanup);
    app.onCleanupPreview();
    shot("app-cleanup-tab.png", 1);
end
fprintf('project: %s\n', proj);


    function tf = want(name)
        tf = any(opts.Shots == name);
    end

    function shot(name, waitFactor, fig)
        %shot  Save FIG (default: the app's window) as NAME.
        if ~want(name); return; end
        if nargin < 3; fig = app.Fig; end
        drawnow; pause(opts.Wait * waitFactor); drawnow;
        f = fullfile(outFolder, name);
        exportapp(fig, f);
        files(end+1) = f;
        fprintf('wrote %s\n', f);
    end

    function waitSample(tmax)
        %waitSample  Until the resource monitor has shown a sample (or TMAX s).
        t0 = tic;
        while toc(t0) < tmax && ~startsWith(string(app.RunMonitorNote.Text), "Sampled every")
            pause(0.5);
        end
    end
end


function tf = hasOutputs(P)
%hasOutputs  Every dataset of the project has a spikes file (a run finished).
tf = P.NumDatasets > 0 && all(arrayfun(@(d) d.outputs().has("spikes"), P.Datasets));
end


function closeIt(app)
try
    if ~isempty(app) && isvalid(app.Fig)
        app.stopKSMonitor();
        app.stopResourceMonitor();
        delete(app.Fig);
    end
catch
end
end
