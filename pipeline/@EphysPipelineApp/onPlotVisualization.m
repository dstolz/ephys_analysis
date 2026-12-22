function onPlotVisualization(obj)
%onPlotVisualization  Load the active dataset into the Visualize tab and draw it.
%   Finds what the dataset has on disk (EphysDataset.outputs): the
%   recording when its files can be read, the Sorting .bin, the Signals
%   step's LFP / MUA / SPIKE / AUX / CSD (EphysTraceSource.forDataset), its
%   sorted units (readSortedUnits on the associated sort, with every
%   channel's template for the units' footprints, then let go), the Spikes
%   step's detected spikes (<Name>_spikes.mat), the artifact periods the
%   last run detected (<Name>_artifacts.json) and the digital-input events
%   (loadVizEvents). The Show box then offers
%   those signals, keeping the kind shown before when this dataset has it,
%   and the viewer draws the window in the Start / Window fields. Nothing
%   is read beyond that window: the signals are read a window at a time as
%   you move (EphysTraceViewer), so this is quick for any recording length,
%   but for the ICA model with ICA denoising on (shown "As the pipeline"),
%   fitted once per recording under the dialog (prepareICAInDialog). With
%   ICA on and the dataset's components not
%   reviewed (ICA.Selection "manual"), an alert says so and the traces are
%   shown without ICA; the Reference box and the status line then say
%   "without ICA" for as long as that lasts (vizWithoutICA). An ICA
%   components window left open on a model that this fit replaced is
%   closed, its unsaved ticks dropped (closeICADialog, Stale=true; said on
%   the status line). A dataset that was loaded already keeps its view.
%
%   Runs when the tab opens or the active dataset changes while it is open
%   (onTabChanged, selectDataset), and from Reload data, which finds the
%   files again after a run has written new ones.
%
%   See also buildVisualizeTab, onVizControlsChanged, EphysTraceSource,
%   EphysTraceViewer.unitLayer, EphysTraceViewer.detectedLayer.

d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("Visualize");
    return
end
same = ~isempty(obj.VizDataset) && isvalid(obj.VizDataset) && obj.VizDataset == d;

obj.VizPlotButton.Enable = "off";
restore = onCleanup(@() set(obj.VizPlotButton, "Enable", "on"));
dlg = uiprogressdlg(obj.Fig, "Title", "Visualize", "Indeterminate", "on", ...
    "Message", "Finding the processed files of " + d.Name + "...");
closer = onCleanup(@() delete(dlg));
notes = strings(1, 0);
artifacts = [];
try
    out = d.outputs();
    if out.has("artifacts")
        % The automatic detection the last run used (refreshVizShading).
        try
            A = out.Artifacts;
            if isstruct(A) && isfield(A, 'intervals')
                artifacts = struct('intervals', double(reshape(A.intervals, [], 2)), ...
                    'file', string(out.ArtifactsFile));
            end
        catch ME
            notes(end+1) = "Artifact periods of the last run not read: " + string(ME.message);
        end
    end
    [sources, skipped] = EphysTraceSource.forDataset(d, Outputs=out);
    notes = [notes, skipped];

    units = [];
    if out.has("sorting")
        dlg.Message = "Reading the sorted units of " + d.Name + "...";
        try
            units = out.readUnits(FullTemplates=true);
        catch ME
            notes(end+1) = "Sorted units not read: " + string(ME.message);
        end
    end
    detected = [];
    if out.has("spikes")
        dlg.Message = "Reading the detected spikes of " + d.Name + "...";
        try
            S = out.load("spikes", "detected");
            if isstruct(S.detected) && isfield(S.detected, 'ts')
                detected = S.detected;
            end
        catch ME
            notes(end+1) = "Detected spikes not read: " + string(ME.message);
        end
    end
catch ME
    obj.reportFailure("Visualize", "show the signals", string(d.Name), ME, ...
        "check that the dataset's recording or its Signals output is there, then press Reload data");
    obj.setStatus("Visualize failed: " + string(ME.message));
    return
end

layers = EphysTraceViewer.emptyLayers();
if ~isempty(units) && ~isempty(units.unitId)
    layers(end+1) = EphysTraceViewer.unitLayer(units);
end
if ~isempty(units)
    units.templateFull = [];      % the footprints are in the layer; the full templates can be large
end
if ~isempty(detected) && ~isempty(detected.ts)
    layers(end+1) = EphysTraceViewer.detectedLayer(detected);
end

obj.VizData = struct('sources', sources, 'units', units, 'detected', detected, ...
    'layers', layers, 'notes', notes, 'events', EphysTraceViewer.emptyEvents(), 'eventsNote', "", ...
    'artifacts', artifacts);
obj.VizDataset = d;
dlg.Message = "Reading the events of " + d.Name + "...";
obj.loadVizEvents(out, false);

% The Show box: this dataset's signals, then "None" when it has spikes.
names = cell(1, numel(sources));
kinds = cell(1, numel(sources));
for i = 1:numel(sources)
    names{i} = sourceItem(sources(i));
    kinds{i} = char(sourceKey(sources(i)));
end
if ~isempty(layers)
    names{end+1} = 'None (spikes only)';
    kinds{end+1} = 'none';
end
if isempty(kinds)
    names = {'(nothing to show)'};
    kinds = {'none'};
end
want = obj.VizSourceKind;
obj.VizSourceDropDown.Items = names;
obj.VizSourceDropDown.ItemsData = kinds;
if any(kinds == want)
    obj.VizSourceDropDown.Value = char(want);
else
    obj.VizSourceDropDown.Value = kinds{1};
end

v = obj.Viewer;
t0 = obj.VizStartField.Value;
w = obj.VizDurField.Value;
if same
    t0 = v.TStart;
    w = v.TWidth;
end
v.Duration = datasetDuration(d, sources, layers);
v.DefaultWidth = min(2, v.Duration);
obj.applyVizSettings("all");
v.setView(t0, w);
src = v.Source;
icaAlert = "";   % said once the progress dialog is closed
if ~isempty(src) && src.Kind == "recording" && src.Reference == "pipeline"
    dlg.Message = "Reading " + d.Name + "...";
    p = d.icaProblems();   % nothing fitted or loaded
    if ~isempty(p)   % ICA on, its components not reviewed: the traces take none out (said, not fitted here)
        icaAlert = "ICA denoising: a run would stop: " + strjoin(p, " ") + ...
            " The traces are shown without ICA denoising until then.";
        notes(end+1) = "ICA: a run would stop (" + strjoin(p, " ") + "); the traces are shown without it.";
    end
    try
        if isempty(p)
            prepareICAInDialog(d, dlg, Pipeline=@() obj.buildPipeline());   % the ICA model, its fit shown, before the first window is read
            if closeICADialog(obj, Stale=true)   % a window on the model just replaced: its ticks would be saved on the old one
                notes(end+1) = "ICA: the model was fitted again (an ICA setting changed), so the ICA components " + ...
                    "window on the old model was closed (nothing saved).";
            end
        end
    catch
        % the viewer's read meets the same error and shows it, as without this
    end
    if d.localReferenceOn() && ~isempty(d.LocalReferenceMap)   % a map a run would refuse: said, since the read takes it as it is (no map: the read itself refuses)
        p = d.localReferenceProblems(ProbeFile=EphysPipeline.resolveProbe(obj.Config.Probe, d));
        if ~isempty(p)
            notes(end+1) = "Local reference: a run would stop (" + strjoin(p, " ") + ...
                "); the traces take it as assigned so far, channels without a reference as recorded.";
        end
    end
end
v.render();                       % now, not after RenderDelay
if icaAlert ~= ""
    if isvalid(dlg); close(dlg); end
    uialert(obj.Fig, icaAlert, "Visualize");
end

obj.syncVizDataset();
obj.updateVizArtStatus();
obj.refreshSortingLabel();        % the phy button: phy may have saved since
msg = sprintf("Visualize: %s, %d signal(s)", d.Name, numel(sources));
if ~isempty(units); msg = msg + sprintf(", %d units", numel(units.unitId)); end
if ~isempty(detected); msg = msg + ", detected spikes"; end
if ~isempty(notes); msg = msg + ". " + strjoin(notes, " "); end
obj.setStatus(msg, "Wheel zooms time, Ctrl+wheel scales the voltage, drag pans.");
end


function s = sourceItem(src)
%sourceItem  The Show box's text for a source: its rate and its columns (the CSD's are points, not channels).
unit = "ch";
if ~isempty(src.Geometry); unit = "points"; end
s = sprintf('%s (%g Hz, %d %s)', src.Name, src.Fs, src.NumChannels, unit);
end


function k = sourceKey(src)
%sourceKey  The kind shown, kept from one dataset to the next.
switch src.Kind
    case "recording", k = "recording";
    case "bin",       k = "bin";
    otherwise,        k = src.Name;          % LFP, MUA, SPIKE, AUX, CSD
end
end


function dur = datasetDuration(d, sources, layers)
%datasetDuration  The time axis: the longest signal, else the recording, else the last spike.
dur = max([0, arrayfun(@(s) s.Duration, sources)]);
if ~(dur > 0) && isfinite(d.Duration); dur = d.Duration; end
if ~(dur > 0)
    for L = layers
        if ~isempty(L.t); dur = max(dur, L.t(end)); end
    end
end
if ~(dur > 0); dur = 1; end
end
