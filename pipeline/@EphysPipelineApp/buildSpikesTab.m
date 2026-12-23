function buildSpikesTab(obj)
%buildSpikesTab  Spikes step: threshold detection -> .mat.
%   Edits the config's Spikes section (gatherSpikesSection /
%   applySpikesSection): detection settings (EphysDataset.detectSpikes),
%   what to do with one spike seen on neighboring sites (Spikes.Coincidence;
%   Neighbors... opens SpikeNeighborsDialog on the active dataset's probe)
%   and output. Sorted units are not read here; they stay in the sorting folder.
%   The right panel previews detection on a short window of the active
%   dataset, draws the threshold over time from its spikes file (Threshold
%   over time..., onSpikesStability) and runs the step.

g = uigridlayout(obj.TabSpikes, [1 2]);
g.ColumnWidth = {660, '1x'};
g.Padding     = [10 10 10 10];
changed = @(~,~) obj.onSpikesControlsChanged();

opt = uipanel(g, "Title", "Spike options (config: Spikes; EphysDataset.spikesToMat)");
opt.Layout.Column = 1;
nRows = 26;
cg = uigridlayout(opt, [nRows 5]);
cg.Scrollable  = "on";
cg.RowHeight   = repmat({26}, 1, nRows);
cg.ColumnWidth = {135, '1x', 130, 95, 95};

r = 1;
obj.SpkEnableCheckBox = uicheckbox(cg, "Text", "Enable the Spikes step", "FontWeight", "bold", ...
    "Value", false, "ValueChangedFcn", changed);
obj.SpkEnableCheckBox.Layout.Row = r; obj.SpkEnableCheckBox.Layout.Column = [1 2];
obj.SpkOverwriteCheckBox = uicheckbox(cg, "Text", "Overwrite existing", "FontWeight", "bold", "Value", false, ...
    "Tooltip", "Replace the spikes file where it already exists (off = skip those datasets).", ...
    "ValueChangedFcn", changed);
obj.SpkOverwriteCheckBox.Layout.Row = r; obj.SpkOverwriteCheckBox.Layout.Column = [3 5];

% --- Filter ---
r = r + 1; sep(cg, "Detection: filter", r);
r = r + 1;
obj.SpkFilterCheckBox = uicheckbox(cg, "Text", "Band-pass before detecting", "Value", true, ...
    "ValueChangedFcn", changed);
obj.SpkFilterCheckBox.Layout.Row = r; obj.SpkFilterCheckBox.Layout.Column = [1 2];
l = lab(cg, "Band (Hz):", r); l.Layout.Column = 3;
obj.SpkBandLoField = numField(cg, 500, "Band(1): low edge of the zero-phase Butterworth band-pass.", changed);
obj.SpkBandLoField.Layout.Row = r; obj.SpkBandLoField.Layout.Column = 4;
obj.SpkBandHiField = numField(cg, 5000, "Band(2): high edge (below Fs/2).", changed);
obj.SpkBandHiField.Layout.Row = r; obj.SpkBandHiField.Layout.Column = 5;
r = r + 1;
lab(cg, "Filter order:", r);
obj.SpkFilterOrderField = uieditfield(cg, "numeric", "Value", 4, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "ValueChangedFcn", changed);
obj.SpkFilterOrderField.Layout.Row = r; obj.SpkFilterOrderField.Layout.Column = 2;

% --- Threshold ---
r = r + 1; sep(cg, "Detection: threshold", r);
r = r + 1;
lab(cg, "Polarity:", r);
obj.SpkPolarityDropDown = uidropdown(cg, "Items", {'negative', 'positive', 'both'}, "Value", 'negative', ...
    "ValueChangedFcn", changed);
obj.SpkPolarityDropDown.Layout.Row = r; obj.SpkPolarityDropDown.Layout.Column = 2;
l = lab(cg, "Method:", r); l.Layout.Column = 3;
obj.SpkThreshMethodDropDown = uidropdown(cg, "Items", {'mad', 'std', 'rms', 'percentile', 'absolute'}, ...
    "Value", 'mad', "Tooltip", "How the threshold is derived from the noise (absolute = microvolts).", ...
    "ValueChangedFcn", changed);
obj.SpkThreshMethodDropDown.Layout.Row = r; obj.SpkThreshMethodDropDown.Layout.Column = [4 5];
r = r + 1;
l = lab(cg, "Threshold (x noise MAD):", r);   % follows the method (syncSpikesEnableStates)
obj.SpkThresholdLabel = l;
l.Tooltip = ["Multiplier of the noise estimate the method gives (microvolts for 'absolute'). Blank = the method's default." ...
    "Script name: Spikes.Threshold"];
obj.SpkThresholdField = uieditfield(cg, "text", "Placeholder", "blank = default", ...
    "ValueChangedFcn", changed);
obj.SpkThresholdField.Layout.Row = r; obj.SpkThresholdField.Layout.Column = 2;
l = lab(cg, "Max amplitude (µV):", r); l.Layout.Column = 3;
obj.SpkMaxAmpField = uieditfield(cg, "text", "Value", "Inf", "Placeholder", "Inf = none", ...
    "Tooltip", "Events larger than this are rejected (artifact guard).", "ValueChangedFcn", changed);
obj.SpkMaxAmpField.Layout.Row = r; obj.SpkMaxAmpField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Noise measured over:", r);
obj.SpkThreshScopeDropDown = uidropdown(cg, "Items", {'each chunk', 'the whole recording'}, ...
    "ItemsData", {'chunk', 'recording'}, "Value", 'chunk', ...
    "Tooltip", "ThresholdScope. Each chunk: each chunk of the recording (a file, or MaxChunkSamples) gets " + ...
        "thresholds from its own noise. The whole recording: one threshold per channel, from its noise over " + ...
        "the whole recording, which a first pass measures (the recording is read twice; ""mad"" and " + ...
        """percentile"" come from a 0.05 µV histogram, ""std"" and ""rms"" are exact). Not used by ""absolute"". " + ...
        "The Preview always measures its own window.", ...
    "ValueChangedFcn", changed);
obj.SpkThreshScopeDropDown.Layout.Row = r; obj.SpkThreshScopeDropDown.Layout.Column = [2 5];

% --- Events ---
r = r + 1; sep(cg, "Detection: events", r);
r = r + 1;
l = lab(cg, "Align:", r);
l.Tooltip = ["The sample that is each event's time and its waveform's center." "Script name: Spikes.Align"];
obj.SpkAlignDropDown = uidropdown(cg, "Items", {'auto', 'trough', 'peak', 'extremum', 'none'}, "Value", 'auto', ...
    "Tooltip", "Each event's time and its waveform's center: auto (default; the extremum the polarity looks " + ...
        "for: the trough for negative, the peak for positive, the larger |x| for both), the trough (the lowest " + ...
        "sample in the align window after the crossing), the peak, the extremum, or none: the " + ...
        "threshold crossing itself. Coincident spikes are compared at this sample.", ...
    "ValueChangedFcn", changed);
obj.SpkAlignDropDown.Layout.Row = r; obj.SpkAlignDropDown.Layout.Column = 2;
l = lab(cg, "Align window (ms):", r); l.Layout.Column = 3;
obj.SpkAlignWindowField = numField0(cg, 1, "Search window after the crossing for the alignment point.", changed);
obj.SpkAlignWindowField.Layout.Row = r; obj.SpkAlignWindowField.Layout.Column = [4 5];
r = r + 1;
lab(cg, "Min period (ms):", r);
obj.SpkMinPeriodField = numField0(cg, 1, "Refractory guard: events closer than this are merged.", changed);
obj.SpkMinPeriodField.Layout.Row = r; obj.SpkMinPeriodField.Layout.Column = 2;

% --- Coincident spikes: one spike seen on several neighboring sites ---
r = r + 1; sep(cg, "Detection: one spike on neighboring sites", r);
r = r + 1;
cg.RowHeight{r} = 30;   % the Neighbors button
lab(cg, "Coincident spikes:", r);
obj.SpkCoincModeDropDown = uidropdown(cg, "Items", {'remove copies', 'tag copies', 'off'}, ...
    "ItemsData", {'remove', 'tag', 'none'}, ...   % starts on the first, remove (a Value here is refused)
    "Tooltip", "Spikes.Coincidence. One spike is often detected on several neighboring sites. Two events " + ...
        "are copies of one spike when their sites lie within the radius of each other on the probe and their " + ...
        "troughs within the jitter. Remove copies: keep the spike once, on the site where its trough is deepest. " + ...
        "Tag copies: keep them all; the spikes file numbers each spike (info.eventId) and marks its deepest copy " + ...
        "(info.primary). Off: each channel on its own. Needs the dataset's probe; without one every copy is kept.", ...
    "ValueChangedFcn", changed);
obj.SpkCoincModeDropDown.Layout.Row = r; obj.SpkCoincModeDropDown.Layout.Column = 2;
l = lab(cg, "Site radius (um):", r); l.Layout.Column = 3;
% The radius and the button that shows it on the probe share the two field
% columns: the button as wide as its icon and text, the radius the rest.
ng = uigridlayout(cg, [1 2], "Padding", [0 0 0 0]);
ng.Layout.Row = r; ng.Layout.Column = [4 5];
ng.RowHeight = {'1x'}; ng.ColumnWidth = {'1x', 'fit'};
obj.SpkCoincRadiusField = numField(ng, 50, "Spikes.CoincidenceRadiusUm: sites at most this far apart on " + ...
    "the probe (xc, yc) are neighbors. Neighbors... shows which they are.", @(~,~) radiusChanged(obj));
obj.SpkCoincRadiusField.Layout.Row = 1; obj.SpkCoincRadiusField.Layout.Column = 1;
obj.SpkNeighborsButton = uibutton(ng, "Text", "Neighbors...", "Icon", buttonIcon("neighbors"), ...
    "Tooltip", "The active dataset's probe, with each site's neighbors at this radius.", ...
    "ButtonPushedFcn", @(~,~) obj.onSpikesNeighbors());
obj.SpkNeighborsButton.Layout.Row = 1; obj.SpkNeighborsButton.Layout.Column = 2;
r = r + 1;
lab(cg, "Jitter (ms):", r);
obj.SpkCoincJitterField = numField0(cg, 0.5, "Spikes.CoincidenceJitterMs: troughs on neighboring sites at " + ...
    "most this far apart are one spike; further apart, separate spikes.", changed);
obj.SpkCoincJitterField.Layout.Row = r; obj.SpkCoincJitterField.Layout.Column = 2;
l = uilabel(cg, "Text", "Same spike: neighbors, troughs within the jitter", "FontColor", [0.4 0.4 0.4]);
l.Layout.Row = r; l.Layout.Column = [3 5];

% --- Waveforms ---
r = r + 1; sep(cg, "Detection: waveforms", r);
r = r + 1;
obj.SpkWaveformsCheckBox = uicheckbox(cg, "Text", "Save waveforms, centered on the aligned sample", "Value", false, ...
    "Tooltip", "Store one [nSpikes x nWin] block per channel (can be large), each window around the " + ...
        "event's aligned sample (Align: the trough of a negative spike by default).", "ValueChangedFcn", changed);
obj.SpkWaveformsCheckBox.Layout.Row = r; obj.SpkWaveformsCheckBox.Layout.Column = [1 2];
l = lab(cg, "Window (ms):", r); l.Layout.Column = 3;
obj.SpkWinBeforeField = uieditfield(cg, "numeric", "Value", -0.5, "ValueDisplayFormat", "%.10g", ...
    "Tooltip", "WindowMs(1): before the aligned sample, the trough by default (negative).", "ValueChangedFcn", changed);
obj.SpkWinBeforeField.Layout.Row = r; obj.SpkWinBeforeField.Layout.Column = 4;
obj.SpkWinAfterField = uieditfield(cg, "numeric", "Value", 1.5, "ValueDisplayFormat", "%.10g", ...
    "Tooltip", "WindowMs(2): after the aligned sample.", "ValueChangedFcn", changed);
obj.SpkWinAfterField.Layout.Row = r; obj.SpkWinAfterField.Layout.Column = 5;
r = r + 1;
lab(cg, "Waveform source:", r);
obj.SpkWaveSourceDropDown = uidropdown(cg, "Items", {'filtered', 'raw'}, "Value", 'filtered', ...
    "ValueChangedFcn", changed);
obj.SpkWaveSourceDropDown.Layout.Row = r; obj.SpkWaveSourceDropDown.Layout.Column = 2;
l = lab(cg, "Edge handling:", r); l.Layout.Column = 3;
obj.SpkEdgeDropDown = uidropdown(cg, "Items", {'nan', 'drop'}, "Value", 'nan', ...
    "Tooltip", "Waveforms cut by the recording edges: NaN-pad or drop the event.", "ValueChangedFcn", changed);
obj.SpkEdgeDropDown.Layout.Row = r; obj.SpkEdgeDropDown.Layout.Column = [4 5];

% --- Channels & artifacts ---
r = r + 1; sep(cg, "Detection: channels and artifacts", r);
r = r + 1;
lab(cg, "Channels:", r);
obj.SpkChannelsDropDown = uidropdown(cg, ...
    "Items", {'all', 'all except manifest exclusions', 'list'}, ...
    "ItemsData", {'all', 'excludeManifest', 'list'}, "Value", 'all', "ValueChangedFcn", changed);
obj.SpkChannelsDropDown.Layout.Row = r; obj.SpkChannelsDropDown.Layout.Column = 2;
obj.SpkChannelListField = uieditfield(cg, "text", "Placeholder", "e.g. 1-16, 20", "Enable", "off", ...
    "ValueChangedFcn", changed);
obj.SpkChannelListField.Layout.Row = r; obj.SpkChannelListField.Layout.Column = [3 5];
r = r + 1;
lab(cg, "Artifact periods:", r);
obj.SpkArtifactModeDropDown = uidropdown(cg, ...
    "Items", {'Reject the events inside them', 'Erase them before detection (the cleaned recording)', 'Ignore them'}, ...
    "ItemsData", {'reject', 'erase', 'none'}, "Value", 'erase', ...
    "Tooltip", "ArtifactMode. Erase (default): detect on the cleaned recording - the periods' samples are left " + ...
        "out of the thresholds, the band-pass runs a line across them and no event can lie inside one, so an " + ...
        "artifact neither rings into the samples around it nor raises the threshold. Reject: detect on the " + ...
        "recording as read, then drop the events inside a period (the band-pass of an unerased artifact " + ...
        "crosses threshold for milliseconds on either side of it). Manual periods always; the automatic " + ...
        "detector's periods when the Artifacts tab's ""Apply in spike detection"" is on.", ...
    "ValueChangedFcn", changed);
obj.SpkArtifactModeDropDown.Layout.Row = r; obj.SpkArtifactModeDropDown.Layout.Column = [2 5];

% --- Performance ---
r = r + 1; sep(cg, "Detection: chunking", r);
r = r + 1;
lab(cg, "Max chunk samples:", r);
obj.SpkChunkField = uieditfield(cg, "text", "Placeholder", "blank = auto", ...
    "Tooltip", "Cap on samples per streamed chunk (readers with random access).", "ValueChangedFcn", changed);
obj.SpkChunkField.Layout.Row = r; obj.SpkChunkField.Layout.Column = 2;
l = lab(cg, "Edge pad (ms):", r); l.Layout.Column = 3;
obj.SpkEdgePadField = uieditfield(cg, "text", "Placeholder", "blank = auto", ...
    "Tooltip", "Context carried across chunk boundaries. Blank = auto (10 ms).", "ValueChangedFcn", changed);
obj.SpkEdgePadField.Layout.Row = r; obj.SpkEdgePadField.Layout.Column = 4;

% --- Output ---
r = r + 1; sep(cg, "Output", r);
r = r + 1;
lab(cg, "Output folder:", r);
% The folder with its browse icon at its end (30 px, as on the other step tabs; a field column here is 95).
fg = uigridlayout(cg, [1 2], "Padding", [0 0 0 0]);
fg.Layout.Row = r; fg.Layout.Column = [2 5];
fg.RowHeight = {'1x'}; fg.ColumnWidth = {'1x', 30};
obj.SpkOutputDirField = uieditfield(fg, "text", "Placeholder", "blank = each dataset's output folder", ...
    "ValueChangedFcn", changed);
obj.SpkOutputDirField.Layout.Row = 1; obj.SpkOutputDirField.Layout.Column = 1;
obj.SpkBrowseOutputButton = uibutton(fg, "Text", "", "Icon", buttonIcon("browse"), ...
    "Tooltip", "Browse: choose the output folder for the spikes .mat files.", ...
    "ButtonPushedFcn", @(~,~) obj.onBrowseSpikesOutput());
obj.SpkBrowseOutputButton.Layout.Row = 1; obj.SpkBrowseOutputButton.Layout.Column = 2;
r = r + 1;
lab(cg, "File suffix:", r);
obj.SpkSuffixField = uieditfield(cg, "text", "Value", "_spikes", "ValueChangedFcn", changed);
obj.SpkSuffixField.Layout.Row = r; obj.SpkSuffixField.Layout.Column = 2;
l = lab(cg, "MAT version:", r); l.Layout.Column = 3;
obj.SpkMatVersionDropDown = uidropdown(cg, "Items", {'-v7.3', '-v7'}, "Value", '-v7.3', "ValueChangedFcn", changed);
obj.SpkMatVersionDropDown.Layout.Row = r; obj.SpkMatVersionDropDown.Layout.Column = [4 5];

% =================== right: preview + run ===================
% From the top, in the order they are used: the active dataset (its box the
% full width); Preview with the length of its window; what the preview found,
% in a line of its own (it can run to three) and in the table; then the
% step's row, laid out as on every step tab: Run this step (150 px) at the
% left of a 30 px row.
right = uigridlayout(g, [6 2]);
right.Layout.Column = 2;
right.ColumnWidth = {150, '1x'};
right.RowHeight = {'fit', 26, 'fit', 'fit', '1x', 30};
right.Padding = [0 0 0 0];
pp = uigridlayout(right, [1 2]);
pp.Layout.Row = 1; pp.Layout.Column = [1 2];
pp.RowHeight = {'fit'}; pp.ColumnWidth = {'fit', '1x'}; pp.Padding = [0 0 0 0];   % the box with its step buttons
uilabel(pp, "Text", "Dataset:");
obj.SpkDatasetDropDown = obj.datasetPicker(pp, "spikes");
pv = uigridlayout(right, [1 4]);
pv.Layout.Row = 2; pv.Layout.Column = [1 2];
pv.RowHeight = {'1x'}; pv.ColumnWidth = {100, 70, '1x', 'fit'}; pv.Padding = [0 0 0 0];
obj.SpkPreviewButton = uibutton(pv, "Text", "Preview", "Icon", buttonIcon("preview"), ...
    "Tooltip", "Detect on the first seconds of this dataset with the settings on the left.", ...
    "ButtonPushedFcn", @(~,~) obj.onSpikesPreview());
obj.SpkPreviewButton.Layout.Row = 1; obj.SpkPreviewButton.Layout.Column = 1;
obj.SpkPreviewSecondsField = uieditfield(pv, "numeric", "Value", 10, "Limits", [0.1 Inf], ...
    "ValueDisplayFormat", "%g s", "Tooltip", "Length of the preview window.");
obj.SpkPreviewSecondsField.Layout.Row = 1; obj.SpkPreviewSecondsField.Layout.Column = 2;
% What the step found, from the spikes file; on when there is one (syncSpikesEnableStates, its tooltip).
obj.SpkStabilityButton = uibutton(pv, "Text", "Threshold over time...", "Icon", buttonIcon("display"), ...
    "Tooltip", "Scan a project first.", "Enable", "off", "ButtonPushedFcn", @(~,~) obj.onSpikesStability());
obj.SpkStabilityButton.Layout.Row = 1; obj.SpkStabilityButton.Layout.Column = 4;
obj.SpkPreviewLabel = uilabel(right, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.SpkPreviewLabel.Layout.Row = 3; obj.SpkPreviewLabel.Layout.Column = [1 2];
l = uilabel(right, "Text", "Preview: per-channel rates and thresholds", "FontWeight", "bold");
l.Layout.Row = 4; l.Layout.Column = [1 2];
obj.SpkPreviewTable = uitable(right, "ColumnName", {'Ch', 'Name', 'Threshold (µV)', 'Events', 'Rate (Hz)', 'Copies'}, ...
    "ColumnWidth", {44, '1x', 110, 80, 90, 70}, "RowName", {});
obj.SpkPreviewTable.Layout.Row = 5; obj.SpkPreviewTable.Layout.Column = [1 2];
makeSortable(obj, obj.SpkPreviewTable);
obj.RunStepSpikesButton = uibutton(right, "Text", "Run this step", "Icon", buttonIcon("run"), ...
    "Tooltip", "Run the Spikes step for the selected datasets (progress on the Run tab).", ...
    "ButtonPushedFcn", @(~,~) obj.onRunStep("spikes"));
obj.RunStepSpikesButton.Layout.Row = 6; obj.RunStepSpikesButton.Layout.Column = 1;

obj.syncSpikesEnableStates();
% Another active dataset, and what sets the tab strip again (this tab shown,
% a config edit, a run's end), may mean another spikes file.
addlistener(obj, 'SelectedDatasetIdx', 'PostSet', @(~,~) syncIfShown(obj));
addlistener(obj, 'TabState', 'PostSet', @(~,~) syncIfShown(obj));
end


function syncIfShown(obj)
%syncIfShown  The enable states again while the Spikes tab is the one shown (it is synced when shown).
if ~isvalid(obj) || isempty(obj.Tabs) || ~isvalid(obj.Tabs); return; end
if obj.Tabs.SelectedTab == obj.TabSpikes
    obj.syncSpikesEnableStates();
end
end


function radiusChanged(obj)
%radiusChanged  The radius into the config, and into the Neighbors window when it is open.
obj.onSpikesControlsChanged();
dlg = obj.SpkNeighborsDialog;
if ~isempty(dlg) && isvalid(dlg)
    dlg.setRadius(obj.SpkCoincRadiusField.Value);
end
end


function f = numField(parent, value, tip, cb)
f = uieditfield(parent, "numeric", "Value", value, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.10g", "Tooltip", tip, "ValueChangedFcn", cb);
end


function f = numField0(parent, value, tip, cb)
f = uieditfield(parent, "numeric", "Value", value, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Tooltip", tip, "ValueChangedFcn", cb);
end


function l = lab(parent, txt, row)
l = uilabel(parent, "Text", txt);
l.Layout.Row = row;
l.Layout.Column = 1;
end


function sep(parent, txt, row)
l = uilabel(parent, "Text", txt, "FontWeight", "bold");
l.Layout.Row = row;
l.Layout.Column = [1 5];
end
