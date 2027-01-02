function buildVisualizeTab(obj)
%buildVisualizeTab  Controls, toolbar, plot and overview strip of the Visualize tab.
%   The tab shows any signal of the active dataset - the recording, the
%   Sorting .bin, the Signals step's LFP / MUA / SPIKE / AUX / CSD - with its
%   sorted units and detected spikes over it, through an EphysTraceViewer
%   (obj.Viewer) that reads only the window shown; a wider view, and the
%   signal in the overview strip, come from the signal's envelope
%   (EphysTraceEnvelope), built once in the background while the tab is
%   used and kept next to the dataset's outputs. Opening the tab (or
%   choosing another dataset while it is open) loads the active dataset:
%   onPlotVisualization finds its processed files, and Reload finds them
%   again after a run. Every control applies at once and never changes a
%   file: the detected and manual artifact periods are only shaded here
%   (the manual ones are marked on the Artifacts tab's plot, which Mark
%   manual periods opens on the stretch shown here, vizToMarkView). At the
%   right of the toolbar an event line's arrows step the view from onset
%   to onset (onVizEventJump), and the "?" lists the mouse and key
%   controls (showVizHelp). Save view as SVG writes the view shown as
%   vectors (onVizSaveSVG). phy, after the Dataset box's buttons, opens
%   the dataset's sorted output in phy (onLaunchPhy). The display options are in the panel on the
%   left, but for the lanes drawn (Channels, Lanes, Shanks, Order channels
%   by probe layout), in a row of their own between the toolbar and the
%   plot. Hide controls, at the right end of the toolbar (or H over the
%   plot), folds the toolbar and that row away, so that the plot takes
%   their height, and leaves Show controls beside the status line
%   (showPlotControls).
%
%   See also onPlotVisualization, onVizControlsChanged, onVizInput,
%   onVizEventJump, showVizHelp, EphysTraceViewer, EphysTraceSource.

g = uigridlayout(obj.TabVisualize, [1 2]);
g.ColumnWidth = {384, '1x'};
g.Padding     = [10 10 10 10];

% --- left: controls ---------------------------------------------------------
ctrl = uipanel(g, "Title", "Display options (never change the data)");
ctrl.Layout.Column = 1;

nRows = 33;
cg = uigridlayout(ctrl, [nRows 4]);
cg.RowHeight   = [repmat({'fit'}, 1, nRows - 1), {'1x'}];
cg.ColumnWidth = {84, 80, 66, 80};   % fixed: wrapped labels never widen the panel
cg.ColumnSpacing = 8;
cg.Padding = [8 8 8 8];
cg.RowSpacing  = 5;
cg.Scrollable  = "on";
changed = @(what) @(~, ~) obj.onVizControlsChanged(what);

row = 1;
heading(cg, "Data", row);

row = row + 1;
l = lab(cg, "Dataset:", row);
l.VerticalAlignment = "top";   % beside the box, its step buttons under it
[obj.VizDatasetDropDown, dsBox] = obj.datasetPicker(cg, "visualize", Buttons="below");
dsBox.Layout.Row = row; dsBox.Layout.Column = [2 4];
% phy, after Next: the Sorting tab's Open in phy, green too once curated
% (refreshSortingLabel, stylePhyButton).
dsBox.ColumnWidth = {30, 30, 'fit', 'fit', '1x'};
obj.VizDatasetDropDown.Layout.Column = [1 5];
obj.VizPhyButton = uibutton(dsBox, "Text", "phy", "Icon", buttonIcon("phy"), ...
    "Tooltip", "Opens the sorted output in phy's template-gui.", ...
    "ButtonPushedFcn", @(~, ~) obj.onLaunchPhy());
obj.VizPhyButton.Layout.Row = 2; obj.VizPhyButton.Layout.Column = 4;

row = row + 1;
lab(cg, "Show:", row);
obj.VizSourceDropDown = uidropdown(cg, "Items", {'(press Reload)'}, "ItemsData", {'none'}, ...
    "Tooltip", ["The continuous signal drawn: the recording (as every step reads it), the " ...
        ".bin the sorter sorted, or a signal the Signals step wrote (LFP, MUA, SPIKE, AUX, or the " ...
        "current source density, CSD: one lane per point, in uA/mm^3). Only the files that " ...
        "exist for this dataset are offered."], ...
    "ValueChangedFcn", changed("source"));
obj.VizSourceDropDown.Layout.Row = row; obj.VizSourceDropDown.Layout.Column = [2 4];

row = row + 1;
obj.VizSourceNoteLabel = uilabel(cg, "Text", "", "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.VizSourceNoteLabel.Layout.Row = row; obj.VizSourceNoteLabel.Layout.Column = [1 4];

row = row + 1;
lab(cg, "Reference:", row);
obj.VizRefDropDown = uidropdown(cg);
obj.VizRefDropDown.Items = {'As the pipeline (Artifacts tab)', 'None (as recorded)', ...
    'Common average (mean)', 'Common median'};
obj.VizRefDropDown.ItemsData = {'pipeline', 'none', 'car', 'cmr'};
obj.VizRefDropDown.Value = 'pipeline';
obj.VizRefDropDown.Tooltip = "The recording only (the other signals carry their own), one reference at most: " + ...
    "the pipeline's common reference (the config's Reference section, set on the Artifacts tab; over its " + ...
    "good channels), none, or this view's own " + ...
    "mean / median across the channels shown, taken from the recording as stored.";
obj.VizRefDropDown.ValueChangedFcn = changed("processing");
obj.VizRefDropDown.Layout.Row = row; obj.VizRefDropDown.Layout.Column = [2 4];

% Band fills High-pass / Low-pass with an EEG band's, or the spike band's, edges (displayBands);
% typing a cut-off sets it to the band typed, else Custom (syncVizBand).
row = row + 1;
lab(cg, "Band:", row);
bands = displayBands();
obj.VizBandDropDown = uidropdown(cg, ...
    "Items", [{'Custom (High-pass / Low-pass)', 'Raw (no filter)'}, {bands.item}], ...
    "ItemsData", [{'custom', 'none'}, {bands.key}], "Value", 'none', ...
    "Tooltip", "A common EEG frequency band, or the spike band (300-6000 Hz): picking one sets High-pass and Low-pass to its edges " + ...
        "(the display only). Raw clears both: the signal as stored, unfiltered. A band at or above half the signal's sample rate " + ...
        "cannot be drawn (an LFP sampled at 1 kHz: up to 500 Hz).", ...
    "ValueChangedFcn", @(~, ~) vizBandPicked(obj));
obj.VizBandDropDown.Layout.Row = row; obj.VizBandDropDown.Layout.Column = [2 4];

row = row + 1;
lab(cg, "High-pass:", row);
obj.VizHighpassField = uieditfield(cg, "text", "Value", "", "Placeholder", "off", ...
    "Tooltip", "Display high-pass cut-off (Hz); blank = off. Both set = band-pass.", ...
    "ValueChangedFcn", @(~, ~) vizCutoffTyped(obj));
obj.VizHighpassField.Layout.Row = row; obj.VizHighpassField.Layout.Column = 2;
lab(cg, "Low-pass:", row, 3);
obj.VizLowpassField = uieditfield(cg, "text", "Value", "", "Placeholder", "off", ...
    "Tooltip", "Display low-pass cut-off (Hz); blank = off. Both set = band-pass.", ...
    "ValueChangedFcn", @(~, ~) vizCutoffTyped(obj));
obj.VizLowpassField.Layout.Row = row; obj.VizLowpassField.Layout.Column = 4;

row = row + 1;
lab(cg, "Filter order:", row);
obj.VizOrderField = uieditfield(cg, "numeric", "Value", 4, "Limits", [1 8], ...
    "RoundFractionalValues", "on", "ValueChangedFcn", changed("processing"));
obj.VizOrderField.Layout.Row = row; obj.VizOrderField.Layout.Column = 2;
obj.VizOffsetCheckBox = uicheckbox(cg, "Text", "Remove offset", "Value", true, ...
    "Tooltip", "Center each lane on its median in view.", "ValueChangedFcn", changed("processing"));
obj.VizOffsetCheckBox.Layout.Row = row; obj.VizOffsetCheckBox.Layout.Column = [3 4];

row = row + 1;
obj.VizPlotButton = uibutton(cg, "Text", "Reload data", "Icon", buttonIcon("redraw"), ...
    "Tooltip","Find the active dataset's processed files again (after a run) and draw it.", ...
    "ButtonPushedFcn", @(~, ~) obj.onPlotVisualization());
obj.VizPlotButton.Layout.Row = row; obj.VizPlotButton.Layout.Column = [1 4];
cg.RowHeight{row} = 30;

row = row + 1;
heading(cg, "Spikes", row);

row = row + 1;
obj.VizUnitsCheckBox = uicheckbox(cg, "Text", "Sorted units", "Value", true, ...
    "Tooltip", "The sorted (phy) units associated with the dataset (Review tab), one color per unit.", ...
    "ValueChangedFcn", changed("spikes"));
obj.VizUnitsCheckBox.Layout.Row = row; obj.VizUnitsCheckBox.Layout.Column = [1 2];
obj.VizUnitStyleDropDown = styleDropDown(cg, changed("spikes"));
obj.VizUnitStyleDropDown.Layout.Row = row; obj.VizUnitStyleDropDown.Layout.Column = [3 4];

row = row + 1;
lab(cg, "Units:", row);
obj.VizUnitGroupsDropDown = uidropdown(cg, "Items", {'All but noise', 'Good + MUA', 'Good only'}, ...
    "ItemsData", {'all', 'goodmua', 'good'}, "Value", 'all', "ValueChangedFcn", changed("spikes"), ...
    "Tooltip", "Which units by their label (phy's curation, else the sorter's own).");
obj.VizUnitGroupsDropDown.Layout.Row = row; obj.VizUnitGroupsDropDown.Layout.Column = [2 4];

row = row + 1;
obj.VizFootprintCheckBox = uicheckbox(cg, "Text", "Waveforms on every channel of the unit", "Value", false, ...
    "Tooltip", ["With Waveforms on their channel's lane: each unit's spikes are recolored, in the " ...
        "unit's color, on every channel its template reaches (at least 25% of its peak channel's " ...
        "peak to peak), not only on its peak channel."], ...
    "ValueChangedFcn", changed("spikes"));
obj.VizFootprintCheckBox.Layout.Row = row; obj.VizFootprintCheckBox.Layout.Column = [1 4];

row = row + 1;
obj.VizDetectedCheckBox = uicheckbox(cg, "Text", "Detected spikes", "Value", true, ...
    "Tooltip", "Threshold crossings from the Spikes step (<Name>_spikes.mat), one color per channel.", ...
    "ValueChangedFcn", changed("spikes"));
obj.VizDetectedCheckBox.Layout.Row = row; obj.VizDetectedCheckBox.Layout.Column = [1 2];
obj.VizDetectedStyleDropDown = styleDropDown(cg, changed("spikes"));
obj.VizDetectedStyleDropDown.Layout.Row = row; obj.VizDetectedStyleDropDown.Layout.Column = [3 4];

row = row + 1;
lab(cg, "Draw on:", row);
obj.VizPlacementDropDown = uidropdown(cg, "Items", {'Their channel''s lane', 'Lanes of their own'}, ...
    "ItemsData", {'channels', 'raster'}, "Value", 'channels', "ValueChangedFcn", changed("spikes"), ...
    "Tooltip", ["On their (peak) channel's trace lane, or one lane per unit / channel after " ...
        "the traces (a raster). Without a signal they always get lanes of their own."]);
obj.VizPlacementDropDown.UserData = obj.VizPlacementDropDown.Tooltip;   % applyVizSettings restores it
obj.VizPlacementDropDown.Layout.Row = row; obj.VizPlacementDropDown.Layout.Column = [2 4];

row = row + 1;
obj.VizSpikesLabel = uilabel(cg, "Text", "", "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.VizSpikesLabel.Layout.Row = row; obj.VizSpikesLabel.Layout.Column = [1 4];

row = row + 1;
heading(cg, "Events (digital inputs)", row);

row = row + 1;
lab(cg, "Draw:", row);
obj.VizEventsDropDown = uidropdown(cg, "Items", {'Off', 'Over the traces', 'Above the traces (TTL)', 'Both'}, ...
    "ItemsData", {'off', 'overlay', 'strip', 'both'}, "Value", 'strip', "ValueChangedFcn", changed("events"), ...
    "Tooltip", ["Over the traces: a solid line at each onset and a dotted one at each offset, " ...
        "across the lanes. Above the traces: each line as a TTL trace in a row of its own."]);
obj.VizEventsDropDown.Layout.Row = row; obj.VizEventsDropDown.Layout.Column = [2 4];

row = row + 1;
lab(cg, "Lines:", row);
obj.VizEventLinesListBox = uilistbox(cg, "Items", {}, "Multiselect", "on", ...
    "Tooltip", "The lines drawn (Ctrl+click for several). Lines with no event start unselected.", ...
    "ValueChangedFcn", changed("events"));
obj.VizEventLinesListBox.Layout.Row = row; obj.VizEventLinesListBox.Layout.Column = [2 4];
cg.RowHeight{row} = 66;

% Read events under the list it fills, in a row of its own (a button's
% height, whatever the note's length); then the note on where the events
% came from, across the panel.
row = row + 1;
obj.VizEventsReadButton = uibutton(cg, "Text", "Read events", "Icon", buttonIcon("events"), "Enable", "off", ...
    "Tooltip", ["Read the recording's digital inputs (can mean reading the whole recording; " ...
        "kept in <Name>_events.mat for next time)."], ...
    "ButtonPushedFcn", @(~, ~) obj.onVizReadEvents());
obj.VizEventsReadButton.Layout.Row = row; obj.VizEventsReadButton.Layout.Column = [3 4];
cg.RowHeight{row} = 26;

row = row + 1;
obj.VizEventsLabel = uilabel(cg, "Text", "", "WordWrap", "on", "FontColor", [0.4 0.4 0.4]);
obj.VizEventsLabel.Layout.Row = row; obj.VizEventsLabel.Layout.Column = [1 4];

row = row + 1;
heading(cg, "View", row);

row = row + 1;
lab(cg, "Start (s):", row);
obj.VizStartField = uieditfield(cg, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.4f", "ValueChangedFcn", changed("view"));
obj.VizStartField.Layout.Row = row; obj.VizStartField.Layout.Column = 2;
lab(cg, "Window (s):", row, 3);
obj.VizDurField = uieditfield(cg, "numeric", "Value", 2, "Limits", [1e-4 Inf], ...
    "ValueDisplayFormat", "%.4g", "ValueChangedFcn", changed("view"));
obj.VizDurField.Layout.Row = row; obj.VizDurField.Layout.Column = 4;

row = row + 1;
spl = lab(cg, "Spacing (µV):", row);
spl.Tag = "VizSpacingLabel";    % applyVizSettings names the signal's unit in it
spl.WordWrap = "on";            % "Spacing (uA/mm^3):" for the CSD takes two lines
obj.VizSpacingField = uieditfield(cg, "numeric", "Value", 100, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.4g", ...
    "Tooltip", "The signal between neighboring lanes, in the signal's unit (the scale bar at the top right).", ...
    "ValueChangedFcn", changed("spacing"));
obj.VizSpacingField.Layout.Row = row; obj.VizSpacingField.Layout.Column = 2;
lab(cg, "Plot:", row, 3);
obj.VizModeDropDown = uidropdown(cg, "Items", {'Traces', 'Heatmap'}, "ItemsData", {'traces', 'heatmap'}, ...
    "Value", 'traces', "ValueChangedFcn", changed("mode"));
obj.VizModeDropDown.Layout.Row = row; obj.VizModeDropDown.Layout.Column = 4;

row = row + 1;
lab(cg, "Traces:", row);
obj.VizTraceColorDropDown = uidropdown(cg, ...
    "Items", {'Black', 'Blue', 'Red', 'Green', 'Magenta', 'Orange', 'Gray', 'By shank', 'By depth', 'By channel'}, ...
    "ItemsData", {'black', 'blue', 'red', 'green', 'magenta', 'orange', 'gray', 'shank', 'depth', 'channel'}, ...
    "Value", 'shank', ...
    "Tooltip", "Trace color: one color, one per shank (the colors of the Shanks buttons and of the " + ...
        "Artifacts plot), or a colormap (the Colors box) by depth on the probe or by lane.", ...
    "ValueChangedFcn", changed("channels"));
obj.VizTraceColorDropDown.Layout.Row = row; obj.VizTraceColorDropDown.Layout.Column = 2;
lab(cg, "Colors:", row, 3);
obj.VizColormapDropDown = uidropdown(cg, "Items", {'turbo', 'parula', 'hot', 'gray', 'jet'}, ...
    "Value", 'turbo', "Tooltip", "Colormap: the heatmap, and traces colored by depth or channel", ...
    "ValueChangedFcn", @(~, ~) cellfun(@(w) obj.onVizControlsChanged(w), {"channels", "mode"}));
obj.VizColormapDropDown.Layout.Row = row; obj.VizColormapDropDown.Layout.Column = 4;

row = row + 1;
obj.VizClipCheckBox = uicheckbox(cg, "Text", "Clip to lanes", "Value", false, ...
    "Tooltip", "Cut each trace at its lane's edges, so a large deflection stays in its lane. " + ...
        "Off (the default): it crosses into the neighboring lanes. Traces only, not the heatmap.", ...
    "ValueChangedFcn", changed("mode"));
obj.VizClipCheckBox.Layout.Row = row; obj.VizClipCheckBox.Layout.Column = [1 4];

row = row + 1;
obj.VizShadingCheckBox = uicheckbox(cg, "Text", "Shade artifact periods", "Value", true, ...
    "Tooltip", "Shade the detected artifacts (orange) and the manual periods (purple); S over the plot, as on the Artifacts tab's plot.", ...
    "ValueChangedFcn", changed("shading"));
obj.VizShadingCheckBox.Layout.Row = row; obj.VizShadingCheckBox.Layout.Column = [1 4];

row = row + 1;
obj.VizSaveSVGButton = uibutton(cg, "Text", "Save view as SVG...", "Icon", buttonIcon("exportPreview"), ...
    "Tooltip",["Save what the plot shows as an SVG of vectors: the traces (a path per lane), " ...
        "each unit or channel's spikes as a path of its own on top of them, and the events. " ...
        "The shaded artifact periods and the overview strip are left out."], ...
    "ButtonPushedFcn", @(~, ~) obj.onVizSaveSVG());
obj.VizSaveSVGButton.Layout.Row = row; obj.VizSaveSVGButton.Layout.Column = [1 4];
cg.RowHeight{row} = 30;

row = row + 1;
obj.VizSpectrumButton = uibutton(cg, "Text", "Spectrum of a channel...", "Icon", buttonIcon("waveform"), ...
    "Tooltip", ["The power spectrum and spectrogram of one channel over the stretch shown, for the signal " ...
        "drawn and at every step of the pipeline, in a window that follows this plot. Click a lane to pick " ...
        "its channel (the top lane otherwise); F over the plot takes the lane under the pointer."], ...
    "ButtonPushedFcn", @(~, ~) obj.onSpectrum("visualize"));
obj.VizSpectrumButton.Layout.Row = row; obj.VizSpectrumButton.Layout.Column = [1 4];
cg.RowHeight{row} = 30;

row = row + 1;
heading(cg, "Artifact periods", row);

row = row + 1;
obj.VizArtEditButton = uibutton(cg, "Text", "Mark manual periods (Artifacts tab)", "Icon", buttonIcon("manualPeriods"), ...
    "Tooltip",["The detected periods (orange) and the manual ones (purple) are shaded here. " ...
        "This opens the Artifacts tab's plot on the stretch shown here (up to 10 s) and its Manual " ...
        "periods window with Mark artifacts on: drag to mark a period, click one to remove it; " ...
        "Clear all is in the window too."], ...
    "ButtonPushedFcn", @(~, ~) vizToMarkView(obj));
obj.VizArtEditButton.Layout.Row = row; obj.VizArtEditButton.Layout.Column = [1 4];
cg.RowHeight{row} = 30;

row = row + 1;
obj.VizArtStatusLabel = uilabel(cg, "Text", "No artifacts defined.", "WordWrap", "on", ...
    "FontColor", [0.6 0.2 0.2]);
obj.VizArtStatusLabel.Layout.Row = row; obj.VizArtStatusLabel.Layout.Column = [1 4];

% --- right: toolbar, lanes, status line, plot, overview ---------------------
% The toolbar, every button an icon with its name and keys in the tooltip.
% On the left the view's buttons in pairs, a gap between the pairs: page
% back / forward, zoom in / out, taller / shorter, auto scale / reset view.
% On the right the event line to step through with its previous / next
% onset (onVizEventJump), then, after a gap, the "?" and Hide controls.
% The toolbar and the lanes' row are a block of their own (row 1), which
% Hide controls (H over the plot) folds away so that the plot takes its
% height (showPlotControls); the second column is that button's while they
% are hidden, beside the status line (0 wide while they are shown).
rg = uigridlayout(g, [4 2]);
rg.Layout.Column = 2;
rg.RowHeight = {'fit', 'fit', '1x', 64};
rg.ColumnWidth = {'1x', 0};
rg.Padding = [0 0 0 0];
rg.RowSpacing = 4;
rg.ColumnSpacing = 0;
ctl = uigridlayout(rg, [2 1]);
ctl.Layout.Row = 1; ctl.Layout.Column = [1 2];
ctl.RowHeight = {30, 26};
ctl.Padding = [0 0 0 0];
ctl.RowSpacing = 4;

wBtn = 32;   % an icon button
wGap = 8;    % an empty column between two groups
pair = {wBtn, wBtn, wGap};
tb = uigridlayout(ctl, [1 18]);
tb.Layout.Row = 1;
tb.Padding = [0 0 0 0];
tb.ColumnSpacing = 4;
tb.ColumnWidth = [pair, pair, pair, {wBtn, wBtn, '1x', 160, wBtn, wBtn, wGap, wBtn, wBtn}];
act = @(f) @(~, ~) vizAction(obj, f);
% name (the tooltip starts with it), what it does and its keys, the action, the icon
specs = { ...
    "Page back",    "the window before this one (Page Up, P or Ctrl+Left)",   @(v) v.panTime(-1), "pagePrev"; ...
    "Page forward", "the window after this one (Page Down, N or Ctrl+Right)", @(v) v.panTime(1),  "pageNext"; ...
    "Zoom in",  "a narrower window (wheel up; Shift+Right)", @(v) v.zoomTime(1 / 1.5), "zoomIn"; ...
    "Zoom out", "a wider window (wheel down; Shift+Left)",   @(v) v.zoomTime(1.5),     "zoomOut"; ...
    "Taller",   "larger traces and own-lane waveforms (Ctrl+wheel up; Up arrow)", @(v) v.scaleVoltage(1.5), "taller"; ...
    "Shorter",  "smaller traces and own-lane waveforms (Ctrl+wheel down; Down arrow)", @(v) v.scaleVoltage(1 / 1.5), "shorter"; ...
    "Auto scale", "fit the traces to the signal in view (A)", @(v) v.autoScale(), "autoScale"; ...
    "Reset view", "the default window, top lane, automatic scale (R)", @(v) v.resetView(), "fitView"};
obj.VizToolbarButtons = gobjects(1, size(specs, 1));
for k = 1:size(specs, 1)
    b = uibutton(tb, "Text", "", "Icon", buttonIcon(specs{k, 4}), ...
        "Tooltip", specs{k, 1} + ": " + specs{k, 2}, "ButtonPushedFcn", act(specs{k, 3}));
    b.Layout.Column = k + floor((k - 1) / 2);   % 1 2, 4 5, 7 8, 10 11: a gap column after each pair
    obj.VizToolbarButtons(k) = b;
end
obj.VizEventJumpDropDown = uidropdown(tb, "Items", {}, "Enable", "off", ...
    "Tooltip", ["The event line the arrows step through (its onsets in brackets). " ...
        "It starts on the dataset's trial line."]);
obj.VizEventJumpDropDown.Layout.Column = 13;
obj.VizEventPrevButton = uibutton(tb, "Text", "", "Icon", buttonIcon("prev"), "Enable", "off", ...
    "Tooltip", "Previous onset of the event line (the window keeps its width)", ...
    "ButtonPushedFcn", @(~, ~) obj.onVizEventJump(-1));
obj.VizEventPrevButton.Layout.Column = 14;
obj.VizEventNextButton = uibutton(tb, "Text", "", "Icon", buttonIcon("next"), "Enable", "off", ...
    "Tooltip", "Next onset of the event line (the window keeps its width)", ...
    "ButtonPushedFcn", @(~, ~) obj.onVizEventJump(1));
obj.VizEventNextButton.Layout.Column = 15;
obj.VizHelpButton = uibutton(tb, "Text", "", "Icon", buttonIcon("help"), ...
    "Tooltip", "Help: mouse and keyboard controls of the plot", ...
    "ButtonPushedFcn", @(~, ~) obj.showVizHelp());
obj.VizHelpButton.Layout.Column = 17;
% Hide controls, at the right end: beside the status line while they are
% hidden (showPlotControls moves it)
obj.VizControlsButton = plotControlsButton(obj, "visualize", tb, ctl, 2);
obj.VizControlsButton.Layout.Column = 18;

% Under the toolbar, the lanes drawn: the channels, how many lanes at once,
% and the probe's shanks and order, as on the Artifacts plot: a toggle per
% shank in its color (syncVizShanks builds them, kept on the same probe).
cb = uigridlayout(ctl, [1 10]);
cb.Layout.Row = 2;
cb.Padding = [0 0 0 0];
cb.ColumnSpacing = 4;
cb.ColumnWidth = {'fit', 100, 'fit', 50, wGap, 'fit', 60, wGap, 'fit', '1x'};   % 7: the shanks' (shankButtonRow sizes it)
lab(cb, "Channels:", 1, 1);
obj.VizChannelsField = uieditfield(cb, "text", "Value", "all", "Placeholder", "all, or e.g. 1:16", ...
    "Tooltip", "Recording channels to draw (1-based): all, or a list such as 1:16 or 1 3 5.", ...
    "ValueChangedFcn", changed("channels"));
obj.VizChannelsField.UserData = obj.VizChannelsField.Tooltip;   % applyVizSettings restores it
obj.VizChannelsField.Layout.Column = 2;
lab(cb, "Lanes:", 1, 3);
obj.VizLanesField = uieditfield(cb, "numeric", "Value", 16, "Limits", [1 512], ...
    "RoundFractionalValues", "on", "Tooltip", "Lanes shown at once; scroll for the others (Shift+wheel, or drag up / down).", ...
    "ValueChangedFcn", changed("lanes"));
obj.VizLanesField.Layout.Column = 4;
lab(cb, "Shanks:", 1, 6);
obj.VizShankGrid = uigridlayout(cb, [1 1], "Padding", [0 0 0 0], "ColumnSpacing", 3);
obj.VizShankGrid.Layout.Column = 7;
obj.VizSortByProbeCheckBox = uicheckbox(cb, "Text", "Order channels by probe layout", "Value", false, ...
    "Enable", "off", "Tooltip", ...
    "Lanes as they sit on the probe: by shank, then from the top of each shank down (the dataset's " + ...
    "probe, else the default probe). On by default when there is a probe; another dataset on the " + ...
    "same probe keeps your choice, as on the Artifacts plot.", ...
    "ValueChangedFcn", changed("channels"));
obj.VizSortByProbeCheckBox.Layout.Column = 9;
syncVizShanks(obj, []);   % no probe yet: "no probe", probe order off

obj.VizStatusLabel = uilabel(rg, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.VizStatusLabel.Layout.Row = 2; obj.VizStatusLabel.Layout.Column = 1;

obj.VizAxes = uiaxes(rg);
obj.VizAxes.Layout.Row = 3; obj.VizAxes.Layout.Column = [1 2];
xlabel(obj.VizAxes, "Time (s)");
obj.VizOverviewAxes = uiaxes(rg);
obj.VizOverviewAxes.Layout.Row = 4; obj.VizOverviewAxes.Layout.Column = [1 2];
obj.VizOverviewAxes.FontSize = 9;

obj.Viewer = EphysTraceViewer(obj.VizAxes, OverviewAxes=obj.VizOverviewAxes);
obj.Viewer.ViewChangedFcn = @(~) obj.onVizViewChanged();
obj.Viewer.EnvelopeChangedFcn = @(~) obj.onVizViewChanged();   % the envelope's build, in the status line
obj.Viewer.BusyFcn = @(msg) vizBusy(obj, msg);
obj.Viewer.render();

% The figure's buttons: drag to pan (onVizButtonDown); a
% press on the overview strip is its own (vizSeekStart), so it takes the
% time clicked from the strip itself; the wheel and keys come through
% routeFigureInput (onVizInput).
obj.Fig.WindowButtonDownFcn = @(~, ~) obj.onVizButtonDown();
obj.Fig.WindowButtonUpFcn   = @(~, ~) obj.onVizButtonUp();
obj.VizOverviewAxes.ButtonDownFcn = @(~, evt) vizSeekStart(obj, evt.IntersectionPoint(1));
end


function vizSeekStart(obj, t)
%vizSeekStart  A press on the overview strip: center the view on time T; a drag follows the pointer.
if ~obj.vizActive(); return; end
v = obj.Viewer;
ov = obj.VizOverviewAxes;
obj.VizGesture = "seek";
v.seekOverview(t);
obj.Fig.WindowButtonMotionFcn = @(~, ~) v.seekOverview(ov.CurrentPoint(1, 1));
end


function vizToMarkView(obj)
%vizToMarkView  Open the Artifacts tab's plot on the stretch shown here, marking.
%   The plot shows the recording from the start of this view, as wide (up
%   to 10 s; showArtifactView), and the Manual periods window opens
%   (onManualArtifacts) with Mark artifacts on. Periods go to the active
%   dataset, so with a plot of another one (or none) the tab and the window
%   just open.
obj.selectTab(obj.TabArtifacts);
v = obj.Viewer;
shown = obj.currentVizDataset();
d = obj.currentDataset();
if isempty(d) || isempty(shown) || shown ~= d || isempty(v) || ~isvalid(v) || isempty(v.Source)
    obj.onManualArtifacts();
    return
end
obj.showArtifactView([v.TStart, v.TStart + v.TWidth]);
obj.onManualArtifacts();   % Mark artifacts is in it
obj.onArtViewInput("mark", true);
end


function vizBandPicked(obj)
%vizBandPicked  A band picked: High-pass and Low-pass take its edges (None: both off), and the plot redraws.
key = string(obj.VizBandDropDown.Value);
if key == "custom"; return; end   % the cut-offs as they are
hp = ''; lp = '';
b = displayBands();
b = b(string({b.key}) == key);
if ~isempty(b)
    hp = sprintf('%g', b.cutoff(1));
    lp = sprintf('%g', b.cutoff(2));
end
obj.VizHighpassField.Value = hp;
obj.VizLowpassField.Value = lp;
obj.onVizControlsChanged("processing");
end


function vizCutoffTyped(obj)
%vizCutoffTyped  A cut-off typed: Band says which band that is (or Custom), and the plot redraws.
syncVizBand(obj);
obj.onVizControlsChanged("processing");
end


function vizAction(obj, f)
%vizAction  A toolbar button: act on the viewer when a dataset is shown.
if isempty(obj.Viewer) || ~isvalid(obj.Viewer); return; end
f(obj.Viewer);
end


function vizBusy(obj, msg)
%vizBusy  The status line while the viewer reads a long window.
if msg ~= ""
    obj.VizStatusLabel.Text = msg;
    drawnow limitrate
end
end


function dd = styleDropDown(parent, fcn)
dd = uidropdown(parent, "Items", {'Ticks', 'Waveforms'}, "ItemsData", {'ticks', 'waveforms'}, ...
    "Value", 'ticks', "ValueChangedFcn", fcn, ...
    "Tooltip", ["Ticks: a mark per spike. Waveforms: on a trace lane the trace itself is " ...
        "recolored over each spike (a spike-band signal, zoomed in); on lanes of their " ...
        "own, the detected snippet or the unit's template, on a voltage scale of their " ...
        "own (the status line gives it)."]);
end


function heading(parent, txt, row)
%heading  A bold section title across the grid.
l = uilabel(parent, "Text", txt, "FontWeight", "bold");
l.Layout.Row = row;
l.Layout.Column = [1 4];
end


function l = lab(parent, txt, row, col)
%lab  A label at the given grid row (column 1 unless given).
if nargin < 4; col = 1; end
l = uilabel(parent, "Text", txt);
l.Layout.Row = row;
l.Layout.Column = col;
end
