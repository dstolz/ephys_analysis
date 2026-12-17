function pipe = buildPipeline(obj)
%buildPipeline  An EphysPipeline over the scanned project with the working config.
%   The background Kilosort4 runs the monitor follows are its PriorRuns: the
%   ones still going and the queued ones (KSQueue, prepared but not
%   started), so a plan says their datasets are skipped and a run leaves
%   them alone. Errors before a scan (EphysPipelineApp:NoProject),
%   when the scanned project is not the one under the config's root
%   (EphysPipelineApp:OtherProject: the root was edited, or a config
%   for another root was opened, since the scan), on a text field that does
%   not parse (gatherConfig) and while a run is under way
%   (EphysPipelineApp:RunActive: building one pushes the config onto
%   the datasets the run is processing). Its automatic detections are
%   kept in the app's store (artDetectionStore): what Detect / Preview
%   found is taken by an ICA fit that leaves the detected periods out
%   (prepareICAInDialog), and what such a fit detects stays for the next.
%   A run starts a store of its own (EphysPipeline.reset).
if obj.RunActive
    error('EphysPipelineApp:RunActive', 'Wait for the run to finish (or Cancel it) first.');
end
if isempty(obj.Project) || obj.Project.NumDatasets == 0
    error('EphysPipelineApp:NoProject', '%s', AppDialog.noProject());
end
obj.Config = obj.gatherConfig();
if ~obj.projectAtRoot(obj.Config.Project.Root)
    error('EphysPipelineApp:OtherProject', ...
        'The datasets scanned are those under %s, not under the project root %s. On the Project tab, press Scan.', ...
        obj.Project.Root, obj.Config.Project.Root);
end
pipe = EphysPipeline(obj.Config, Project=obj.Project, Refresh=false, Detections=artDetectionStore(obj));
pipe.LogFcn = @(m) obj.runLog("%s", m);
runs = obj.KSRuns(~[obj.KSRuns.done]);
for q = obj.KSQueue
    runs(end+1) = EphysPipeline.sortRun(q.Name, q.prepared, Queued=true); %#ok<AGROW>
end
pipe.PriorRuns = runs;
end
