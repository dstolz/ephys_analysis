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
%   (prepareICA(Refresh=true); the window then ticks the choice the
%   dataset holds for the new model, new suggestions under Selection
%   "auto": ChoiceFcn). Cancel in the progress dialog stops a fit
%   (prepareICAInDialog:Canceled): the status line says so, nothing is
%   kept and no window opens. A fit that did not converge
%   (icaFit:NotConverged) is reported with what to change on the ICA tab:
%   Max iterations, or Keep a fit that did not converge (ICA.KeepUnconverged,
%   which keeps it, and the window then says so). Save keeps the ticked components on the
%   dataset as its choice ("manual", with the model's key) and writes its
%   manifest; it refuses (the window says why and stays open) when the
%   dataset's model was fitted again since the window opened, so a choice
%   is never saved on a model the dataset no longer has. An open window is
%   closed first (closeICADialog: its unsaved ticks dropped, the Artifacts
%   plot back on the saved choice, so a fit canceled or failed here leaves
%   no ticks drawn): it belongs to the dataset and the model it was opened
%   on.
%
%   The Artifacts plot follows the window (its OnChange is
%   refreshArtifactICA): it takes out the components ticked as they are
%   ticked, its lanes follow the component picked (Follow component), and
%   once the window closes it goes back to the dataset's saved choice. With
%   nothing on the plot (no preview, no Go to), it shows 2 s from the
%   middle of the recording when the window opens. The
%   window's time course and spectrum are over the stretch the plot shows
%   (read from the window the plot holds, else as stored), filtered as the
%   plot is (its Filter: artICADialogFilter; the spectrum draws the
%   unfiltered one under it). The window stays
%   above the app without blocking it, so the plot can be zoomed, panned
%   and paged without hiding it, and opens where the last one was when it
%   closed (preference ICADialogPosition; centered on the app the first
%   time).
%
%   The strip under the Artifacts plot draws where the components are
%   active (drawArtifactOverview), from the envelope of their activity
%   over the whole recording (ArtICAEnvelope). The window's Go to peak
%   (OnGoTo, goToICAPeak) shows the plot there, around the block where the
%   component shown is largest, as wide as the stretch shown (2 s without
%   one); while that envelope is not built yet it starts the build if it
%   can and says to try again (error EphysPipelineApp:ICAPeak:NotReady,
%   shown in the window). Its average around the artifact onsets takes the
%   periods of the plot (ArtifactsFcn, artifactPeriods): the detected
%   artifacts of the last Detect / Preview, with the bounds moved by hand,
%   and the manual periods.
%
%   See also ICAComponentsDialog, prepareICAInDialog, refreshICAPanel,
%   refreshArtifactICA, EphysDataset.prepareICA, icaSuggest,
%   drawArtifactOverview, icaActivity.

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
closeICADialog(obj);   % its unsaved ticks dropped, the plot back on the saved choice (a canceled fit below opens none)
if isnan(d.Fs) || isempty(d.PerFile) || ~isfield(d.PerFile, 'numAmplifierSamples')
    d.refreshMetadata();   % the sampling rate and the length of the recording
end

dlg = uiprogressdlg(obj.Fig, "Title", "ICA components", "Indeterminate", "on", "Cancelable", "on", ...
    "Message", "Fitting the components on a sample of the recording...");
before = struct('remove', d.ICARemove, 'source', d.ICARemoveSource, 'model', d.ICAModelKey);
try
    st = prepareICAInDialog(d, dlg, Pipeline=@() obj.buildPipeline());   % the detection kept, before ICA
    if isvalid(dlg); close(dlg); end
catch ME
    if isvalid(dlg); close(dlg); end
    obj.refreshICAPanel();
    if strcmp(ME.identifier, 'prepareICAInDialog:Canceled')
        obj.setStatus("ICA components: the fit of " + d.Name + " was canceled; nothing was kept.", ...
            "Lower the components (untick Automatic) for a shorter fit, or press ICA components... again.");
        return
    end
    hint = "check that the recording files are there and can be read at any point, then press ICA components... again";
    if strcmp(ME.identifier, 'icaFit:NotConverged')
        hint = "raise Max iterations (or the Convergence tolerance) on the ICA tab, or tick Keep a fit that " + ...
            "did not converge there to review the components as the fit left them, then press ICA components... again";
    end
    obj.reportFailure("ICA components", "fit the ICA components", string(d.Name), ME, hint);
    obj.setStatus("ICA fit failed: " + string(ME.message));
    return
end
obj.refreshICAPanel();   % the model, and a choice it voided or suggested
obj.refreshDatasetFacts();   % the model held: its note in the Artifacts tab's Dataset box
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
% the stretch the Artifacts plot shows, for the time course and spectrum (NaN: the middle of the recording)
tSec = NaN;
wSec = 2;
w = obj.ArtView.win;
if isstruct(w) && ~isfield(w, 'error') && ~isempty(w.X)
    tSec = (w.s0 + size(w.X, 1) / 2) / w.Fs;
    wSec = size(w.X, 1) / w.Fs;
end
g = obj.PrefGroup;   % a value: OnClose may run as the app closes
pos = [];
if AppPrefs.ispref(g, 'ICADialogPosition')
    pos = AppPrefs.getpref(g, 'ICADialogPosition');   % checked by the window: [] or a bad value centers it on the app
end
obj.ICADialogDataset = d;
obj.ICADialog = ICAComponentsDialog(st, Remove=d.ICARemove, Source=d.ICARemoveSource, Dataset=d.Name, ...
    Probe=probe, NumChannels=d.NumChannels, NumSamples=d.NumSamples, ...
    ReadFcn=@(off, n) readAsStored(obj, d, off, n), ...   % as the model sees it: the steps before ICA only
    Rules=rules, FitFcn=@(pd) refitICA(obj, d, pd), ...
    ChoiceFcn=@() deal(d.ICARemove, d.ICARemoveSource), ...   % after Fit again: the new suggestions it stored (Selection "auto"), or none
    OnSave=@(remove) saveICAChoice(obj, d, remove), ...
    OnChange=@() obj.refreshArtifactICA(), Time=tSec, Window=wSec, ...
    Position=pos, OnClose=@(p) AppPrefs.setpref(g, 'ICADialogPosition', p), ...
    OnGoTo=@(k) goToICAPeak(obj, d, k), ArtifactsFcn=@() artifactPeriods(obj, d), ...
    OnSpectrum=@(ch) obj.onSpectrum("artifacts", Channel=ch, Show=["Plot: before ICA", "Plot: ICA removed"]), ...
    Message=voided, Parent=obj.Fig, Taper=d.icaTaperKey(), ...   % the reads' distance taper ([] = none)
    Filter=artICADialogFilter(obj.ArtView.win));   % the plot's Filter ([] = none: drawn unfiltered or nothing drawn)
try
    w = obj.ArtView.win;
    if isempty(w) || ~isstruct(w)
        % nothing on the plot (no preview, no Go to): 2 s from the middle of the recording, for the window to act on
        t0 = 0;
        dur = d.NumSamples / d.Fs;
        if isscalar(dur) && isfinite(dur)
            t0 = max(0, dur / 2 - 1);
        end
        obj.showArtifactView([t0, t0 + 2]);   % read with the window's ticks; tells the window the stretch
    else
        obj.refreshArtifactICA();   % the plot takes the window's ticks (read again as stored if it was read without a model)
    end
catch ME
    obj.setStatus("ICA components: the Artifacts plot could not follow the window: " + string(ME.message));
end
end


function X = readAsStored(obj, d, off, n)
%readAsStored  N samples of dataset D from sample OFF (0-based), as the ICA model sees them: from the Artifacts plot's window when it holds them.
%   The recording as stored through the denoising steps placed before ICA
%   (Denoise.Order: by default the line noise, while it is on), as the
%   model is fitted on (readWindowUV, Until="ICA"); the plot's window
%   keeps it so (showArtifactView).
w = obj.ArtView.win;
if isstruct(w) && isfield(w, 'ica') && ~isempty(w.ica) && isequal(obj.currentDataset(), d)
    a = off - w.ica.raw0;
    if a >= 0 && a + n <= size(w.ica.raw, 1)
        X = double(w.ica.raw(a + (1:n), :));
        return
    end
end
X = d.readWindowUV(off, n, Until="ICA");
end


function goToICAPeak(obj, d, k)
%goToICAPeak  Go to peak: show the Artifacts plot where ICA component K of dataset D is largest.
%   The window's OnGoTo. From the envelope of the components' activity
%   (ArtICAEnvelope: the window's model, drawArtifactOverview) at its full
%   resolution (icaActivity, one block a column): the block where
%   component K goes farthest from its middle. The plot shows the recording
%   around the block's middle, as wide as the stretch shown (2 s without
%   one), kept inside the recording (showArtifactView), as a click on the
%   strip does. While the envelope is not built, it is started when it can
%   be (the Artifacts tab showing, the recording's own envelope not being
%   built) and the error EphysPipelineApp:ICAPeak:NotReady says to try
%   again; the window shows its message as it is.
cur = obj.currentDataset();
if isempty(cur) || cur ~= d
    error('EphysPipelineApp:ICAPeak:Dataset', '%s is no longer the active dataset; open ICA components... on it again.', d.Name);
end
obj.drawArtifactOverview();   % the envelope of the window's model, its build started if it can be
E = obj.ArtICAEnvelope;
if isempty(E) || ~isvalid(E)
    error('EphysPipelineApp:ICAPeak:NoEnvelope', ['the components'' activity over the recording cannot be read ' ...
        '(its length is not known, or its reader cannot read a window of it)']);
end
switch E.State
    case "building"
        error('EphysPipelineApp:ICAPeak:NotReady', ['the components'' activity over the recording is still ' ...
            'being read (%.0f%%): try again when the strip under the Artifacts plot shows its lines'], 100 * E.Progress);
    case "failed"
        error('EphysPipelineApp:ICAPeak:Failed', 'the components'' activity over the recording could not be read: %s', ...
            E.Message);
end
if ~E.isReady()
    error('EphysPipelineApp:ICAPeak:NotReady', ['the components'' activity over the recording is not read yet ' ...
        '(it is read while the Artifacts tab shows, after the strip''s own signal): try again when the strip ' ...
        'under the Artifacts plot shows its lines']);
end
A = icaActivity(E, Inf);
nComp = size(A.amp, 2);
if ~(isscalar(k) && k >= 1 && k <= nComp && k == round(k))
    error('EphysPipelineApp:ICAPeak:Component', 'there is no component %s: the model has %d.', mat2str(k), nComp);
end
[~, i] = max(A.amp(:, k));
t = A.t(i) + A.block / E.Source.Fs / 2;   % the middle of its block
wid = 2;
if ~isempty(obj.ArtView.free)
    wid = diff(artStretch(obj));
end
obj.showArtifactView(t + [-0.5 0.5] * wid);
end


function iv = artifactPeriods(obj, d)
%artifactPeriods  The artifact periods of dataset D, [n x 2] s by onset: for the window's average around their onsets.
%   The window's ArtifactsFcn: the detected artifacts of the last Detect /
%   Preview with their bounds as moved by hand (EphysDataset.adjustArtifacts),
%   while that preview is D's (D the active dataset, as the plot and its
%   strip shade them), and D's manual periods. [0 x 2] when there are none.
iv = zeros(0, 2);
if isempty(d) || ~isvalid(d); return; end
cur = obj.currentDataset();
if ~isempty(cur) && cur == d && ~isempty(obj.ArtView.intervals)
    iv = double(reshape(d.adjustArtifacts(obj.ArtView.intervals), [], 2));
end
man = d.ManualArtifacts;
if ~isempty(man)
    iv = [iv; double(reshape(man, [], 2))];
end
iv = sortrows(iv, 1);
end


function st = refitICA(obj, d, pd)
%refitICA  Fit dataset D's components again (Fit again), the progress in PD; the panel shows the new model.
if obj.RunActive
    error('EphysPipelineApp:onICAComponents:RunActive', ...
        'A run is under way: wait for it to finish (or Cancel it), then press Fit again.');
end
st = prepareICAInDialog(d, pd, Refresh=true, Pipeline=@() obj.buildPipeline());
obj.refreshICAPanel();
obj.refreshDatasetFacts();   % the new model (a choice it voided): the Dataset box notes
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
key = keyOf(st);
held = keyOf(d.ICAState);
if held ~= "" && key ~= held
    % the dataset's model was fitted again while the window was open (Fit ticked, an ICA setting changed):
    % these component numbers belong to the old model
    error('EphysPipelineApp:onICAComponents:ModelChanged', ...
        ['%s''s ICA model was fitted again since this window opened, so these component numbers belong to ' ...
         'a model it no longer has. Close the window and press ICA components... again.'], d.Name);
end
d.ICARemove = reshape(double(remove), 1, []);
d.ICARemoveSource = "manual";
d.ICAModelKey = key;
obj.saveManifests(d);
obj.refreshICAPanel();
obj.refreshDatasetFacts();   % "ICA: n removed" in the Artifacts tab's Dataset box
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


function k = keyOf(st)
%keyOf  ICA state ST's key as one string ("" when it has none).
k = "";
if isstruct(st) && isfield(st, 'key') && ~isempty(st.key)
    k = string(st.key);
    k = k(1);
end
end
