function onICAComponents(obj)
%onICAComponents  Open the ICA components window on the active dataset.
%   The ICA settings as shown in the app go onto the datasets first
%   (applyArtifactConfigToProject); with ICA denoising off an alert says to
%   tick Enable. The active dataset's model is then worked out, or read
%   back (EphysDataset.prepareICA, under a progress dialog:
%   prepareICAInDialog), and the window (ICAComponentsDialog) opens on it:
%   the components, the dataset's choice (ICARemove, ICARemoveSource),
%   the probe the steps would use (EphysPipeline.resolveProbe, the sites
%   of channels disabled at acquisition left out; the window opens without
%   one too), stretches of the recording read as stored, the suggestion
%   rules of ArtifactConfig.ICA (Suggest_*), Fit again
%   (prepareICA(Refresh=true)). Save keeps the ticked components on the
%   dataset as its choice ("manual", with the model's key) and writes its
%   manifest. An open window is closed first: it belongs to the dataset
%   it was opened on.
%
%   See also ICAComponentsDialog, prepareICAInDialog, refreshICAPanel,
%   EphysDataset.prepareICA, icaSuggest.

d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("ICA components");
    return
end
if obj.refuseWhileRunning("ICA components")
    return
end
obj.applyArtifactConfigToProject();   % the ICA section as shown, on the dataset (ArtifactConfig.ICA)
if ~d.icaOn()
    uialert(obj.Fig, "ICA denoising is off. Tick Enable ICA denoising on the ICA tab first, then press " + ...
        "ICA components... again.", "ICA components", "Icon", "warning");
    return
end
if ~isempty(obj.ICADialog) && isvalid(obj.ICADialog)
    delete(obj.ICADialog);
end
if isnan(d.Fs) || isempty(d.PerFile) || ~isfield(d.PerFile, 'numAmplifierSamples')
    d.refreshMetadata();   % the sampling rate and the length of the recording
end

dlg = uiprogressdlg(obj.Fig, "Title", "ICA components", "Indeterminate", "on", "Cancelable", "off", ...
    "Message", "Fitting the components on a sample of the recording, as stored...");
before = struct('remove', d.ICARemove, 'source', d.ICARemoveSource, 'model', d.ICAModelKey);
try
    st = prepareICAInDialog(d, dlg);
    if isvalid(dlg); close(dlg); end
catch ME
    if isvalid(dlg); close(dlg); end
    obj.refreshICAPanel();
    obj.reportFailure("ICA components", "fit the ICA components", string(d.Name), ME, ...
        "check that the recording files are there and can be read at any point, then press ICA components... again");
    obj.setStatus("ICA fit failed: " + string(ME.message));
    return
end
obj.refreshICAPanel();   % the model, and a choice it voided or suggested
if isempty(st)
    return
end
voided = "";
hadChoice = ~isempty(before.remove) || before.source ~= "";
hasChoice = ~isempty(d.ICARemove) || d.ICARemoveSource ~= "";
if hadChoice && before.model ~= "" && (~hasChoice || d.ICAModelKey ~= before.model)
    % prepareICA voided a choice made on another model (and wrote the manifest): said, not only warned.
    % Told from the state it left: no choice (under "auto", a hand-made one keeps the old key), or a new suggestion.
    was = "none";
    if ~isempty(before.remove); was = EphysDataset.formatChannelList(before.remove); end
    voided = sprintf("The components chosen before (%s, %s) belonged to another model; the model was " + ...
        "fitted again (other settings, channels or recording), so that choice is void (saved so)", was, before.source);
    if hasChoice
        voided = voided + ", and the rules suggested again: check them and Save.";
    else
        voided = voided + ": pick them again.";
    end
    obj.setStatus(d.Name + ": " + voided, "Pick the components to remove again, and Save.");
end

% the probe the steps would use; the window shows the weights by channel without one
probe = [];
pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
if pf ~= ""
    probe = readJsonFile(pf, ErrorOnFail=false);
end
if isempty(probe) || ~isstruct(probe) || ~all(isfield(probe, {'chanMap', 'xc', 'yc'}))
    probe = [];
else
    probe = d.recordedProbe(probe);   % channels disabled at acquisition: their sites left out, the others at their rows
end

c = EphysDataset.normalizeArtifactConfig(d.ArtifactConfig).ICA;
rules = struct('Breadth', c.Suggest_Breadth, 'CarCorr', c.Suggest_CarCorr, 'LineRatio', c.Suggest_LineRatio, ...
    'Kurtosis', c.Suggest_Kurtosis, 'ArtifactRatio', c.Suggest_ArtifactRatio);
obj.ICADialog = ICAComponentsDialog(st, Remove=d.ICARemove, Source=d.ICARemoveSource, Dataset=d.Name, ...
    Probe=probe, NumChannels=d.NumChannels, NumSamples=d.NumSamples, ...
    ReadFcn=@(off, n) d.readWindowUV(off, n, Reference=false), ...   % as stored: no ICA, no reference
    Rules=rules, FitFcn=@(pd) refitICA(obj, d, pd), OnSave=@(remove) saveICAChoice(obj, d, remove), ...
    Message=voided, Parent=obj.Fig);
end


function st = refitICA(obj, d, pd)
%refitICA  Fit dataset D's components again (Fit again), the progress in PD; the panel shows the new model.
if obj.RunActive
    error('EphysPipelineApp:onICAComponents:RunActive', ...
        'A run is under way: wait for it to finish (or Cancel it), then press Fit again.');
end
st = prepareICAInDialog(d, pd, Refresh=true);
obj.refreshICAPanel();
end


function saveICAChoice(obj, d, remove)
%saveICAChoice  Keep the components REMOVE as dataset D's choice ("manual", on the window's model) and write its manifest.
if obj.RunActive
    error('EphysPipelineApp:onICAComponents:RunActive', ...
        'A run is under way: wait for it to finish (or Cancel it), then press Save again.');
end
st = d.ICAState;   % the model the window shows (after Fit again too), else the dataset's
if ~isempty(obj.ICADialog) && isvalid(obj.ICADialog)
    st = obj.ICADialog.State;
end
key = "";
if isstruct(st) && isfield(st, 'key') && ~isempty(st.key)
    key = string(st.key);
end
d.ICARemove = reshape(double(remove), 1, []);
d.ICARemoveSource = "manual";
d.ICAModelKey = key;
obj.saveManifests(d);
obj.refreshICAPanel();
obj.drawArtifactView();   % a preview read with the old choice is out of date
shown = obj.currentVizDataset();
if ~isempty(shown) && shown == d
    obj.applyVizSettings("processing");   % Visualize's Reference box: "without ICA" no longer
end
if isempty(remove)
    msg = d.Name + ": no ICA component is removed (reviewed and saved).";
else
    msg = sprintf("%s: ICA component(s) %s removed (saved).", d.Name, strjoin(string(remove), ", "));
end
obj.setStatus(msg, "Every step that reads the recording removes them first, before the reference.");
end
