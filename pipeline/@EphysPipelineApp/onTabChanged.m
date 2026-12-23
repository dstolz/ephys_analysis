function onTabChanged(obj)
%onTabChanged  Refresh the tab strip, the status hint and per-tab previews on tab change.
%   A tab shown for the first time is laid out now (revealTab: the startup
%   leaves the tabs it does not show hidden). The Probe tab reads its probe
%   folder again (refreshProbeList), keeping the probe selected. A tab with
%   a Dataset box (or Review) shown while the active dataset is unticked
%   makes a ticked one active first, since the boxes list only those
%   (keepActiveTicked).
revealTab(obj, obj.Tabs.SelectedTab);
keepActiveTicked(obj);
obj.syncTabStrip();
obj.clearFlowHighlight();   % a control marked by a Diagram click stays marked only while its tab is shown
if obj.Tabs.SelectedTab ~= obj.TabArtifacts && (obj.ArtView.mark.on || ~isempty(obj.ArtView.pan))
    obj.onArtViewInput("stop", []);   % marking, measuring and a drag stop on leaving the Artifacts tab
end
switch obj.Tabs.SelectedTab
    case obj.TabCopy
        msg = "Copy: find a subject's sessions, check the pairing, Preview, then Copy selected (nothing on the source is changed).";
        obj.refreshCopySchedule();   % a scheduled run may have happened since
    case obj.TabProject
        msg = "Project: set the root and Scan; tick rows to select datasets (none = all).";
    case obj.TabTrials
        msg = "Trials: Load a dataset, check how its Epsych2 trials pair with the trial line, edit if needed, then Approve.";
    case obj.TabProbe
        msg = "Probe: pick a probe .json and assign it; exclusions are saved per dataset.";
        obj.refreshProbeList();   % a probe saved since (a channel mapper opened on its own, by hand) is listed
    case obj.TabArtifacts
        msg = "Artifacts: tune the detector and preview what would be silenced; Manual periods... to mark periods on the plot.";
        obj.refreshManualArtifactsTable();
        obj.refreshReferencePanel();
        if ~obj.ArtView.previewed
            obj.showCachedArtifacts();   % a detection kept with these settings (a run's, the precompute's)
        end
    case obj.TabSorting
        msg = "Sorting: " + EphysDataset.sorterLabel(obj.Config.Sorting.Sorter) + " settings; Run this step or the whole pipeline.";
        obj.refreshSortingLabel();
    case obj.TabSignals
        msg = "Signals: derive LFP / MUA / SPIKE / AUX / CSD for the selected datasets.";
        obj.refreshStepPlan("signals");
    case obj.TabSpikes
        msg = "Spikes: threshold detection on each channel (not sorted units; those come from the Sorting tab).";
    case obj.TabExport
        msg = "Export: write NWB files from the extract, the sorted units and the behavior file.";
        obj.refreshStepPlan("export");
    case obj.TabAnalysis
        msg = "Analysis: choose an analysis config (made in the analysis app); the step draws its plots and writes its report for the selected datasets.";
        obj.refreshAnalysisSummary();   % the analysis app may have saved it since
        obj.refreshStepPlan("analysis");
    case obj.TabRun
        msg = "Run: validate, plan, then run the enabled steps.";
        if obj.ResourceMonitor.dir == ""
            obj.startResourceMonitor();   % the sampler starts when the tab is first shown, and runs until the app closes
        end
    case obj.TabFlow
        msg = "Diagram: every parameter each step applies, or (View) how the data flows from step to step.";
        obj.refreshFlowChart();
    case obj.TabVisualize
        msg = "Visualize: any signal of the active dataset with its spikes; wheel zooms, drag pans.";
        d = obj.currentDataset();
        shown = obj.currentVizDataset();
        if ~isempty(d) && (isempty(shown) || shown ~= d || isempty(obj.VizData))
            obj.onPlotVisualization();      % it sets the status line itself
            return
        end
        obj.refreshSortingLabel();           % the phy button: phy may have saved since
        if ~isempty(shown)
            obj.refreshVizShading();         % the Artifacts tab's preview may have changed
            obj.updateVizArtStatus();
        end
    case obj.TabReview
        msg = "Review: the active dataset's sorted units (or browse, with the folder button, for any results folder).";
    case obj.TabSynthetic
        msg = "Synthetic: set up units and evoked potentials, Preview, then Generate.";
    case obj.TabCleanup
        msg = "Clean up: Preview what would be removed from the selected datasets and what would remain, then Remove files.";
        obj.refreshCleanupScope();
    otherwise
        msg = "Ready.";
end
obj.setStatus(msg);
% The Review tab shows which of the active dataset's sorts Load dataset
% would read, without reading it (syncReviewDataset), and its Datasets
% table reads the rows it has not read yet and the active dataset's again,
% which phy may have saved since (refreshReviewDatasets).
if obj.Tabs.SelectedTab == obj.TabReview
    if obj.ReviewDatasetIdx ~= obj.SelectedDatasetIdx
        obj.syncReviewDataset(Load=false);
    else
        obj.refreshReviewDatasets(Datasets=obj.SelectedDatasetIdx);
    end
end
end
