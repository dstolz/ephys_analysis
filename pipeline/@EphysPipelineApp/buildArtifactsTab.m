function buildArtifactsTab(obj)
%buildArtifactsTab  Artifacts step: automatic detection settings + preview,
%   an artifact viewer, and the manual periods of the active dataset (the
%   Dataset box). Edits the config's Artifacts section (gatherArtifactsSection /
%   applyArtifactsSection) and its Reference section (below). Manual
%   periods are per dataset (marked here, saved in the manifest) and always
%   apply; the automatic detector applies when the step is enabled. Where
%   the intervals are used (sorting, spike detection) is chosen here too.
%   After a preview the viewer steps through
%   the detected artifacts one at a time, each with the signal around it,
%   the kept and removed samples drawn apart; Go to (s) shows any stretch
%   of the recording instead.
%
%   One plot holds both kinds of period: the detected (automatic) artifacts
%   shaded orange and the manual periods purple (artifactColors). The
%   manual periods have a window of their own, opened by Manual periods...
%   (ArtManualButton, which counts them; onManualArtifacts): their list,
%   Mark artifacts and Clear all. It does not block the app, and stays in
%   front of it unless Keep on top of the app is unticked. With Mark
%   artifacts on, a drag over the plot adds a manual period and a click on
%   one removes it (onArtViewInput).
%
%   The left column holds the settings on tabs (ArtSettingsTabs), in the
%   order a read of the recording applies them: Bad channels, then Line
%   noise, ICA, Reference and Detection in the Denoise order
%   (orderDenoiseTabs; Detection shown first). Above the tabs, the active
%   dataset (the Dataset box), which every tab and the manual periods act
%   on, and under it the Denoise order (ArtDenoiseOrderDropDown, the
%   config's Denoise.Order: gatherDenoiseSection / applyDenoiseSection):
%   the order in which every read takes out the line noise, the ICA
%   components and the reference, and where among them the automatic
%   detection reads the recording (the steps before it only; ICA after it
%   is fitted without the periods it finds). It offers the orders of the
%   steps that are on (syncDenoiseOrder) and keeps the whole order of the
%   four in its UserData: a step that is
%   off keeps its place, which it takes again when it is turned on;
%   below the tabs, Detect / Preview with its status line, then Manual
%   periods.... A tab that
%   needs attention carries the main tab strip's sign after its name
%   (syncArtSettingsTabs), and a setting opened from the Diagram or the
%   Run tab's issues shows its tab (openSetting).
%
%   The common reference (CAR / CMR) has a tab of its own: it
%   is the config's Reference section (gatherReferenceSection /
%   applyReferenceSection), not part of Artifacts, since every step that
%   reads the recording subtracts it (artifact detection, the sorting .bin,
%   spike detection, the signals ticked on the Signals tab, Visualize "As
%   the pipeline"). It sits here because detection is the first of those
%   reads and the viewer shows its effect. The tab also holds the active
%   dataset's channels left out of the reference, suggested by the
%   noise-floor rule of Ludwig et al. 2009 (onSuggestReferenceExclude) or
%   typed in (onReferenceExcludeEdited). At its top, the local reference
%   (Reference.Local, Local reference first): a reference channel per shank
%   or per probe subtracted before the common reference, each dataset's
%   own, picked on its probe map (onLocalReference, LocalReferenceDialog);
%   under it, Give new datasets their probe's default
%   (Reference.LocalAutoAssign: saveLocalReferenceDefault makes a probe's).
%
%   On a tab of its own, ICA denoising (the config's ICA section:
%   gatherICASection / applyICASection; refreshICAPanel): a model fitted
%   once per recording on a sample of it, as the steps before ICA in the
%   Denoise order leave it (EphysDataset.prepareICA, kept in
%   <Name>_ica.mat), whose chosen components are removed from every read
%   of the recording at ICA's place in that order (by default after the
%   line noise, before the local and the common reference). Which
%   components is each dataset's own, kept in its
%   manifest (EphysDataset.ICARemove), picked in ICA components...
%   (onICAComponents, ICAComponentsDialog); Fit ticked, beside it, fits the
%   ticked datasets' models beforehand (onICAFitTicked), so that review
%   needs no fit between datasets. The two sit under Enable, above the
%   settings, which take no room while ICA is off.
%
%   On another, the line noise (the config's LineNoise section:
%   gatherLineNoiseSection / applyLineNoiseSection; refreshLineNoisePanel):
%   the line frequency and its harmonics, fitted window by window and
%   subtracted from every read (removeLineNoise, through
%   EphysDataset.applyDenoise), first in the default order.
%
%   Before them all, the bad channels: the active dataset's Bad list,
%   treated as channels that were never recorded, left out of every step -
%   the reference, the ICA fit, artifact detection, spike detection, the
%   sorter's chanMap (they stay in the .bin) and the signals, so the
%   exports (EphysDataset.excludedChannels). With Find bad channels
%   automatically (Artifacts.ExcludeBadChannels) ticked, a run finds them,
%   the channels whose noise floor lies outside the reference's Good noise
%   band, when the list was never set (EphysDataset.prepareBadChannels); Suggest
%   (onSuggestBadChannels) or the field (onBadChannelsEdited) set them here,
%   and so does a right-click on a channel's lane in the viewer (laneMenu),
%   which draws them gray (drawArtifactView), as the table grays their rows.
%
%   Three columns: the settings' tabs with Detect / Preview and Manual
%   periods... below them, the viewer (the plot takes the full height), and the preview's
%   summary with its per-channel table. The third column is hidden when the
%   app opens, so the plot takes its width: the Preview / Selection button
%   at the right end of the viewer's top row (ArtResultsButton) shows and
%   hides it (showArtResults), and stays in view when the row is too narrow
%   for its other controls. The buttons carry icons (buttonIcon); the
%   artifact stepper's two are icons alone. With a probe assigned to the
%   dataset the viewer and the table can follow the probe layout, and the
%   viewer colors the channels by shank and draws the shanks toggled on
%   in Shanks: a button per shank, in its color, which stands for the
%   plot's legend (ArtViewShankButtons; syncArtProbeControls). The
%   plot has no legend and no text under it, so it takes the height: "?"
%   (ArtViewHelpButton) tells the mouse, the keys and the colors. The
%   wheel and keys scale the plot's voltage and time, S or Shade artifacts
%   turns the shading off and on, and Ctrl+drag moves the chosen artifact's
%   onset or offset, kept for the dataset (Restore bounds puts them back;
%   onArtViewInput). Hide controls, at the right end of the plot's buttons
%   (or H over the plot), folds every row above the plot away, so that the
%   plot takes their height, and leaves Show controls beside the note
%   (showPlotControls). On a row of their own, ICA's views (I over the plot
%   switches to Original and back) and Heatmap: a colored picture of the
%   channels under the lanes, or alone with Traces on top unticked
%   (drawArtifactView). At that row's right, Events draws the dataset's
%   digital lines as the Visualize tab does (over the traces, above them as
%   TTL rows, or both), and Lines opens a menu of them to pick from, with
%   Read events while none are found (artEventLines; eventLinesMenu).
%
%   Under the plot, a strip of the whole recording, as on the Visualize tab
%   (ArtOverview, an EphysTraceOverview; drawArtifactOverview): its signal,
%   the detected artifacts and the manual periods, a blue box where the
%   plot is, and with an ICA model lines where its components are active
%   (the ones removed, the one picked in the ICA components window). A
%   click on it shows that time in the plot (overviewClick): the detected
%   artifact clicked, else a stretch of the recording around it. Its
%   envelope builds (the recording's and the ICA components') stop when the
%   app closes (dropEnvelope).
%
%   Measure (beside Shade artifacts) turns a drag over the plot into a
%   selection instead: the stretch dragged over is scored by every
%   detection method at once (running RMS, MAD, absolute, common mode;
%   measureArtifactSelection) and shown on the right column's Selection
%   tab (shown if it was hidden), per method and per channel, to see what
%   each would make of it and how far it is from its threshold. A click
%   clears the selection.
%
%   See also EphysDataset.detectArtifacts, EphysDataset.analyzeArtifacts,
%   EphysDataset.artifactIntervals, EphysDataset.channelLayout,
%   onDetectArtifacts, showArtifactView, drawArtifactView, onArtViewInput.

g = uigridlayout(obj.TabArtifacts, [1 3]);
g.ColumnWidth = {400, '1x', 350};   % the third hidden below (showArtResults)
g.Padding     = [10 10 10 10];
changed = @(~,~) obj.onArtifactControlsChanged();

% =========== left: the dataset, the denoising order, the settings' tabs, Detect / Preview, then Manual periods... ===========
left = uigridlayout(g, [7 1]);
left.Layout.Column = 1;
left.Padding = [0 0 0 0];
left.RowSpacing = 6;
left.RowHeight = {'fit', 'fit', '1x', 30, 30, 'fit', 30};

% the active dataset: every tab below and the manual periods act on it
dg = uigridlayout(left, [1 2]);
dg.Layout.Row = 1;
dg.Padding = [0 0 0 0]; dg.ColumnSpacing = 6;
dg.ColumnWidth = {'fit', '1x'};
uilabel(dg, "Text", "Dataset:", "VerticalAlignment", "top");   % beside the box, its step buttons under it
obj.ArtDatasetDropDown = obj.datasetPicker(dg, "artifacts", Buttons="below");

% the order of the three denoising steps and of the detection's read (Denoise.Order); the tabs below follow it
og = uigridlayout(left, [1 2]);
og.Layout.Row = 2;
og.Padding = [0 0 0 0]; og.ColumnSpacing = 6;
og.ColumnWidth = {'fit', '1x'};
uilabel(og, "Text", "Denoise order:");
obj.ArtDenoiseOrderDropDown = uidropdown(og, "Items", {''}, "ItemsData", {''}, ...
    "UserData", EphysDataset.DefaultDenoiseOrder, ...   % the order of all four (Denoise.Order); the list shows those on
    "Tooltip", "The order in which every read of the recording takes out the line noise, the ICA components " + ...
    "and the reference (local, then common): artifact detection, the sorting .bin, spike detection, the " + ...
    "signals and Visualize's ""As the pipeline"". Detection is where the automatic artifact detection reads " + ...
    "the recording: it sees the steps before it and not those after it, and ICA placed after it is fitted " + ...
    "without the artifact periods it finds. Only the steps that are on are listed: turn a step on in " + ...
    "its tab below, and it takes its place in the order (where it was last, else the default). The ICA " + ...
    "model is fitted on the recording as the steps before ICA leave it, so a change to those steps (or to " + ...
    "the order) fits a new model, and its components are picked again. The default, Line noise, then ICA, " + ...
    "then Reference, then Detection, is how the pipeline has always read the recording. The tabs below " + ...
    "follow the order." + newline + "Script name: Denoise.Order", ...
    "ValueChangedFcn", @(~,~) denoiseOrderChanged(obj));

% the settings, a tab each, in the order a read applies them (orderDenoiseTabs)
obj.ArtSettingsTabs = uitabgroup(left);
obj.ArtSettingsTabs.Layout.Row = 3;
buildBadChannelsPanel(obj, settingsTab(obj, "Bad channels", "badchannels", ...
    "Bad channels, left out of every step as if they were not recorded."), changed);
buildLineNoisePanel(obj, settingsTab(obj, "Line noise", "linenoise", ...
    "Line noise removal, at its place in the denoise order, for every step that reads the recording (the config's LineNoise section)."), changed);
buildICAPanel(obj, settingsTab(obj, "ICA", "ica", ...
    "ICA denoising, at its place in the denoise order, for every step that reads the recording (the config's ICA section)."), changed);
buildReferencePanel(obj, settingsTab(obj, "Reference", "reference", ...
    "The local and the common reference, at their place in the denoise order, for every step that reads the recording (the config's Reference section)."), changed);
det = settingsTab(obj, "Detection", "detection", ...
    "Automatic artifact detection (the config's Artifacts section), at its place in the denoise order " + ...
    "(it reads the recording as the steps before it leave it), and the steps its periods reach.");
buildDetectionPanel(obj, det, changed);
obj.ArtSettingsTabs.SelectedTab = det;
syncDenoiseOrder(obj);   % the orders of the steps on, now that their controls are built
orderDenoiseTabs(obj);   % the tabs in the order

obj.ArtDetectButton = uibutton(left, "Text", "Detect / Preview", "Icon", buttonIcon("detect"), ...
    "Tooltip", "Analyze the active dataset with these settings (read-only): the summary and per-channel " + ...
    "table on the right, the detected artifacts in the viewer.", ...
    "ButtonPushedFcn", @(~,~) obj.onDetectArtifacts());
obj.ArtDetectButton.Layout.Row = 4;

% the denoising's kept results, worked out again (onRerunDenoising)
rr = uigridlayout(left, [1 2]);
rr.Layout.Row = 5;
rr.Padding = [0 0 0 0]; rr.ColumnSpacing = 6;
rr.ColumnWidth = {'1x', '1x'};
rerunTip = "with the denoise order and settings shown: artifact detection (while it is on) reads the " + ...
    "recording again and replaces what was kept, and the ICA model (while ICA is on) is fitted if its " + ...
    "settings or the recording changed, else read back with your components. Line noise and the reference " + ...
    "are applied on every read. No signal, sorting .bin or spike file is written.";
obj.ArtRerunCurrentButton = uibutton(rr, "Text", "Rerun current", "Icon", buttonIcon("run"), ...
    "Tooltip", "Rerun the denoising of the active dataset " + rerunTip, ...
    "ButtonPushedFcn", @(~,~) obj.onRerunDenoising("current"));
obj.ArtRerunTickedButton = uibutton(rr, "Text", "Rerun ticked", "Icon", buttonIcon("run"), ...
    "Tooltip", "Rerun the denoising of every ticked dataset (Project tab), one after another, " + rerunTip, ...
    "ButtonPushedFcn", @(~,~) obj.onRerunDenoising("ticked"));
obj.ArtStatusLabel = uilabel(left, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.ArtStatusLabel.Layout.Row = 6;

% the manual periods are listed and marked from a window of their own
% (onManualArtifacts); the button counts them (refreshManualArtifactsTable)
obj.ArtManualButton = uibutton(left, "Text", "Manual periods...", "Icon", buttonIcon("manualPeriods"), "Tooltip", ...
    "The periods you mark by hand on the plot, which a run always erases. Opens a window that lists the " + ...
    "active dataset's periods, with Mark artifacts (drag over the plot to mark one, click a purple one to " + ...
    "remove it) and Clear all. The app stays usable beside it.", ...
    "ButtonPushedFcn", @(~,~) obj.onManualArtifacts());
obj.ArtManualButton.Layout.Row = 7;

% =========== middle: the artifact viewer, full height ===========
% One detected artifact at a time with the signal around it, or a stretch of
% the recording (showArtifactView reads, drawArtifactView draws); the
% detected and the manual periods are shaded on it, and marked on it. Under
% it, the whole recording (drawArtifactOverview): a click goes there.
% The controls above the plot are a block of their own (row 1), which
% Hide controls (H over the plot) folds away so that the plot takes its
% height (showPlotControls); the second column is that button's while they
% are hidden, beside the note (0 wide while they are shown).
mid = uigridlayout(g, [4 2]);
mid.Layout.Column = 2;
mid.Padding = [0 0 0 0];
mid.RowSpacing = 4;
mid.ColumnSpacing = 0;
mid.RowHeight = {'fit', 'fit', '1x', 64};
mid.ColumnWidth = {'1x', 0};
% Five rows of controls, one height: the stepper; what is drawn (channels,
% filter); ICA and the heatmap; the scale and the digital lines; then the
% plot's buttons in a row of their own. Each fits the plot's width in a
% 1240 px window with the right column hidden.
ctl = uigridlayout(mid, [5 1]);
ctl.Layout.Row = 1; ctl.Layout.Column = [1 2];
ctl.Padding = [0 0 0 0];
ctl.RowSpacing = 4;
ctl.RowHeight = {26, 26, 26, 26, 26};

% The top row: the artifact stepper, Go to and Context, then Preview /
% Selection in a column of its own at the right end, so that it stays in
% view when the row is too narrow for the rest (the column it shows takes
% 350 px from the plot, and the button is what hides it again).
navRow = uigridlayout(ctl, [1 2]);
navRow.Padding = [0 0 0 0]; navRow.ColumnSpacing = 6;
navRow.ColumnWidth = {'1x', 'fit'};
nav = uigridlayout(navRow, [1 11]);
nav.Padding = [0 0 0 0]; nav.ColumnSpacing = 6;
nav.ColumnWidth = {'fit', 30, 64, 'fit', 30, 'fit', '1x', 'fit', 64, 'fit', 56};
uilabel(nav, "Text", "Detected artifacts", "FontWeight", "bold");
% the stepper's buttons are icons alone (their tooltips name them)
obj.ArtViewPrevButton = uibutton(nav, "Text", "", "Icon", buttonIcon("prev"), "Tooltip", ...
    "Previous artifact (PgUp or P over the plot). From a stretch shown with Go to (s): the last artifact before it.", ...
    "ButtonPushedFcn", @(~,~) stepArtifact(obj, -1));
obj.ArtViewSpinner = uispinner(nav, "Limits", [1 Inf], "Step", 1, "RoundFractionalValues", "on", ...
    "Value", 1, "Tooltip", "Artifact number, in recording order", ...
    "ValueChangedFcn", @(~,~) obj.showArtifactView("artifact"));
obj.ArtViewCountLabel = uilabel(nav, "Text", "of 0");
obj.ArtViewNextButton = uibutton(nav, "Text", "", "Icon", buttonIcon("next"), "Tooltip", ...
    "Next artifact (PgDn or N over the plot). From a stretch shown with Go to (s): the first artifact after its start.", ...
    "ButtonPushedFcn", @(~,~) stepArtifact(obj, 1));
obj.ArtViewRestoreButton = uibutton(nav, "Text", "Restore bounds", "Icon", buttonIcon("reset"), "Enable", "off", "Tooltip", ...
    "Put this artifact's onset and offset back where the detector found them " + ...
    "(Ctrl+drag over the plot moves them).", ...
    "ButtonPushedFcn", @(~,~) obj.onArtViewInput("restore", []));
uilabel(nav, "Text", "");
uilabel(nav, "Text", "Go to (s):", "HorizontalAlignment", "right");
% empty unless a stretch is shown (drawArtifactView), so that any time typed is a change, 0 included
obj.ArtViewGotoField = uieditfield(nav, "numeric", "AllowEmpty", "on", "Value", [], "Limits", [0 Inf], ...
    "Placeholder", "time", "ValueDisplayFormat", "%.4g", "Enable", "off", "Tooltip", ...
    "Show the recording from this time, to mark manual periods anywhere: 2 s, or the width " + ...
    "of the stretch shown (PgDn / PgUp then page through it). The artifact number goes back " + ...
    "to the detected artifacts.", ...
    "ValueChangedFcn", @(src, ~) gotoTime(obj, src.Value));
uilabel(nav, "Text", "Context (ms):", "HorizontalAlignment", "right");
obj.ArtViewContextField = uieditfield(nav, "numeric", "Value", 0, "Limits", [0 60000], ...
    "Tooltip", "Signal shown before and after the artifact. 0 = auto (twice its length, 25 ms to 5 s). " + ...
    "Zooming out past it reads more. Not used for a stretch shown with Go to (s).", ...
    "ValueChangedFcn", @(~,~) obj.showArtifactView("artifact"));   % the Context typed, not a zoom out
% the right column, beside it: hidden until asked for (showArtResults)
obj.ArtResultsButton = uibutton(navRow, "state", "Text", "Preview / Selection", "Value", false, ...
    "Tooltip", "Show or hide the column on the right: the Preview tab (Detect / Preview's summary " + ...
    "and per-channel table) and the Selection tab (a stretch scored with Measure, which shows it). " + ...
    "Hidden, the plot takes its width.", ...
    "ValueChangedFcn", @(src, ~) obj.showArtResults(src.Value));

chans = uigridlayout(ctl, [1 12]);
chans.Padding = [0 0 0 0]; chans.ColumnSpacing = 4;   % narrow, so that Low-pass stays in view with two shanks
chans.ColumnWidth = {'fit', 44, 'fit', 60, 'fit', '1x', 'fit', 110, 'fit', 50, 'fit', 50};   % 4: the shanks' (setShankButtons)
uilabel(chans, "Text", "Channels:");
obj.ArtViewChannelsField = uieditfield(chans, "numeric", "Value", 8, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "Tooltip", ...
    "How many channels to draw: the ones the artifact is largest on (on the chosen shank). " + ...
    "Shift+wheel or Shift+up / down over the plot scrolls through the others.", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
uilabel(chans, "Text", "Shanks:", "HorizontalAlignment", "right");
% A toggle per shank of the probe, in its color (syncArtProbeControls
% builds them and the All button, drawArtifactView colors them): the plot's legend.
obj.ArtViewShankGrid = uigridlayout(chans, [1 1], "Padding", [0 0 0 0], "ColumnSpacing", 3);
setShankButtons(obj, []);   % no probe yet
obj.ArtViewShankColorCheckBox = uicheckbox(chans, "Text", "Color by shank", "Value", true, ...
    "Enable", "off", "Tooltip", ...
    "Draw each shank's kept signal in its own color (needs a probe assigned to the dataset).", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
uilabel(chans, "Text", "");
% the plot's filter (artViewFilter): the display only, never what detection, the ICA fit or a run uses
uilabel(chans, "Text", "Filter:", "HorizontalAlignment", "right");
bands = displayBands();   % the EEG bands (SignalFilter's presets); High-pass / Low-pass show their edges
obj.ArtViewFilterDropDown = uidropdown(chans, "Items", [{'As detected', 'Raw recording', 'As the ICA fit', 'Custom'}, {bands.label}], ...
    "ItemsData", [{'detected', 'raw', 'icafit', 'custom'}, {bands.key}], "Value", 'detected', "Tooltip", ...
    "The filter the plot draws the signal with. As detected (default): as artifact detection " + ...
    "filters it (the Detection tab's filter, as the last Detect / Preview ran). Raw recording: no " + ...
    "filter at all, broadband (the reference and the ICA menu still apply; ICA: Original for none). As the ICA fit: " + ...
    "the ICA tab's Fit high-pass and Fit low-pass, the band the ICA model is fitted on (taken " + ...
    "when the plot reads the recording). Custom: the High-pass and Low-pass beside it. Then the " + ...
    "frequency bands: " + strjoin(string({bands.item}), ", ") + ", band-passed. The plot " + ...
    "only: detection, the ICA fit and every run keep their own filters, and the ICA components " + ...
    "are still removed from the whole band.", ...
    "ValueChangedFcn", @(~,~) obj.showArtifactView());
uilabel(chans, "Text", "High-pass (Hz):", "HorizontalAlignment", "right");
obj.ArtViewHighpassField = uieditfield(chans, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Tooltip", ...
    "The plot's high-pass (0 = none): shows the one drawn; type one to filter the plot your way " + ...
    "(Filter: Custom). With a low-pass, the plot is band-passed between the two.", ...
    "ValueChangedFcn", @(src, evt) viewCutoffChanged(obj, src, evt));
uilabel(chans, "Text", "Low-pass (Hz):", "HorizontalAlignment", "right");
obj.ArtViewLowpassField = uieditfield(chans, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Tooltip", ...
    "The plot's low-pass (0 = none): shows the one drawn; type one to filter the plot your way " + ...
    "(Filter: Custom). It must be above the high-pass and below half the sample rate.", ...
    "ValueChangedFcn", @(src, evt) viewCutoffChanged(obj, src, evt));

% ICA's views and the heatmap under the lanes, a row of their own
ir = uigridlayout(ctl, [1 7]);
ir.Padding = [0 0 0 0]; ir.ColumnSpacing = 6;
ir.ColumnWidth = {'fit', 170, 'fit', 'fit', 170, 'fit', '1x'};
uilabel(ir, "Text", "ICA:");
obj.ArtViewICADropDown = uidropdown(ir, ...
    "Items", {'Original (no ICA)', 'ICA removed', 'ICA removed + original', 'What ICA removes'}, ...
    "ItemsData", {'original', 'after', 'overlay', 'removed'}, "Value", 'after', "Enable", "off", "Tooltip", ...
    "With ICA denoising on and a model fitted: draw the recording without ICA (Original), with the " + ...
    "chosen components taken out (ICA removed), that with the original under it in light blue, or " + ...
    "what the components take out (What ICA removes: the original less ICA removed). " + ...
    "While ICA components... is open, the components ticked there are taken out as you tick them " + ...
    "(saved or not); once it closes, the dataset's saved choice. I over the plot switches to " + ...
    "Original and back.", ...
    "ValueChangedFcn", @(src, evt) icaViewChanged(obj, src, evt));
obj.ArtViewICAFollowCheckBox = uicheckbox(ir, "Text", "Follow component", "Value", true, ...
    "Enable", "off", "Tooltip", ...
    "While ICA components... is open: draw the channels that carry most of the component picked " + ...
    "there (the largest mixing weights; Channels: how many), instead of those the artifact is largest on.", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
uilabel(ir, "Text", "Heatmap:");
obj.ArtViewHeatDropDown = uidropdown(ir, ...
    "Items", {'Off', 'Selected component', 'What ICA removes', 'Signal'}, ...
    "ItemsData", {'off', 'component', 'removed', 'signal'}, "Value", 'off', "Enable", "off", "Tooltip", ...
    "A colored picture of the channels against time under the lanes: blue negative, white zero, red " + ...
    "positive (the y label gives the microvolts at full color; the voltage keys scale it). Selected " + ...
    "component: what the component picked in ICA components... contributes to each channel. What ICA " + ...
    "removes: what the ticked components together take out. Both need ICA denoising on and a fitted " + ...
    "model. Signal: the signal the lanes draw.", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
obj.ArtViewHeatTracesCheckBox = uicheckbox(ir, "Text", "Traces on top", "Value", true, "Enable", "off", ...
    "Tooltip", "Draw the lanes over the heatmap. Unticked, the heatmap alone, with every channel on the " + ...
    "shanks shown (Channels and Follow component then do not apply).", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
uilabel(ir, "Text", "");

% Scale, Lanes and Clip to lanes; at the right the digital lines (Events,
% Lines), as on the Visualize tab
sc = uigridlayout(ctl, [1 9]);
sc.Padding = [0 0 0 0]; sc.ColumnSpacing = 6;
sc.ColumnWidth = {'fit', 150, 'fit', 70, 'fit', '1x', 'fit', 170, 'fit'};
uilabel(sc, "Text", "Scale:");
obj.ArtViewScaleDropDown = uidropdown(sc, "Items", {'Fit the artifact', 'Fit the kept signal', 'Manual'}, ...
    "ItemsData", {'artifact', 'kept', 'manual'}, "Value", 'artifact', ...
    "Tooltip", "Fit the kept signal to check that nothing of the artifact is left either side, " + ...
    "or set the lane spacing by hand (Lanes). Larger values cross into the neighboring lanes, " + ...
    "or are cut at the lane's edges with Clip to lanes. " + ...
    "A over the plot fits again (from Manual, Fit the artifact).", ...
    "ValueChangedFcn", @(~,~) scaleChanged(obj));
uilabel(sc, "Text", "Lanes (µV):", "HorizontalAlignment", "right");
obj.ArtViewLanesField = uieditfield(sc, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.4g", "Tooltip", ...
    "Microvolts between lanes: shows the spacing drawn; type one to set it by hand (Scale: Manual).", ...
    "ValueChangedFcn", @(~,~) lanesChanged(obj));
obj.ArtViewClipCheckBox = uicheckbox(sc, "Text", "Clip to lanes", "Value", false, "Enable", "off", ...
    "Tooltip", "Cut each lane's signal at the lane's edges, so a large deflection stays in its lane " + ...
    "(the y label then says so). Off (the default): it crosses into the neighboring lanes.", ...
    "ValueChangedFcn", @(~,~) obj.drawArtifactView());
uilabel(sc, "Text", "");
uilabel(sc, "Text", "Events:", "HorizontalAlignment", "right");
obj.ArtViewEventsDropDown = uidropdown(sc, "Items", {'Off', 'Over the traces', 'Above the traces (TTL)', 'Both'}, ...
    "ItemsData", {'off', 'overlay', 'strip', 'both'}, "Value", 'off', "Enable", "off", "Tooltip", ...
    "The dataset's digital lines (TTL inputs), as on the Visualize tab. Over the traces: a solid line " + ...
    "at each onset and a dotted one at each offset, across the lanes, in the line's color. Above the " + ...
    "traces: each line as a TTL trace in a row of its own, named at the left. Lines picks them. They " + ...
    "come from the Signals step's extract or <Name>_events.mat; when there are none, Read events in " + ...
    "Lines reads them from the recording.", ...
    "ValueChangedFcn", @(~,~) eventsChanged(obj));
obj.ArtViewEventLinesButton = uibutton(sc, "Text", "Lines...", "Icon", buttonIcon("eventLines"), "Enable", "off", ...
    "ButtonPushedFcn", @(src, ~) eventLinesMenu(obj, src));   % its text and tooltip: artEventLines

% The plot's buttons, a row of their own: the two toggles (Measure, Shade
% artifacts) one width, which holds their longest text ("Measure: ON", and
% the bold of a toggle that is on), so that nothing moves when one is
% pressed; then Reset view, "?" and, at the right end, Hide controls.
pb = uigridlayout(ctl, [1 6]);
pb.Padding = [0 0 0 0]; pb.ColumnSpacing = 6;
pb.ColumnWidth = {136, 136, 'fit', '1x', 30, 30};
obj.ArtMeasureButton = uibutton(pb, "state", "Text", "Measure: off", "Icon", buttonIcon("measure"), ...
    "Value", false, "Enable", "off", ...
    "Tooltip", "Drag over the plot to select a stretch and score it with every detection method " + ...
    "(running RMS, MAD, absolute, common mode) against the window shown; the results are on the " + ...
    "Selection tab (right). A click clears the selection; Esc (or M) turns it off.", ...
    "ValueChangedFcn", @(src, ~) obj.onArtViewInput("measure", src.Value));
obj.ArtViewShadeButton = uibutton(pb, "state", "Text", "Shade artifacts", "Icon", buttonIcon("shade"), "Value", true, ...
    "Tooltip", "Shade the detected artifacts (orange) and the manual periods (purple) over the " + ...
    "signal; off to see the signal under them (S over the plot). The chosen artifact's bounds " + ...
    "stay drawn as dashed lines.", ...
    "ValueChangedFcn", @(~,~) obj.onArtViewInput("shade", []));
obj.ArtViewResetButton = uibutton(pb, "Text", "Reset view", "Icon", buttonIcon("fitView"), ...
    "Tooltip", "Show the whole window at the Scale fit, with the largest channels (R over the plot). Moved away " + ...
    "from the artifact, the plot goes back to it.", ...
    "ButtonPushedFcn", @(~,~) obj.onArtViewInput("reset", []));
uilabel(pb, "Text", "");
obj.ArtViewHelpButton = uibutton(pb, "Text", "", "Icon", buttonIcon("help"), ...
    "Tooltip", "Help: the plot's mouse and keys, and what its colors mean.", ...
    "ButtonPushedFcn", @(~,~) uialert(obj.Fig, plotHelp(), "The artifact plot", "Icon", "info"));
% Hide controls: here while they are shown, beside the note while they are
% hidden (showPlotControls moves it)
obj.ArtControlsButton = plotControlsButton(obj, "artifacts", pb, ctl, 2);

obj.ArtViewNoteLabel = uilabel(mid, "Text", "", "WordWrap", "on");
obj.ArtViewNoteLabel.Layout.Row = 2; obj.ArtViewNoteLabel.Layout.Column = 1;

% The wheel and the drags are onArtViewInput's (they move through the whole
% recording), so the axes keep only the data tips of their built-in
% interactions, and a toolbar without the built-in pan and zoom.
obj.ArtViewAxes = uiaxes(mid);
obj.ArtViewAxes.Layout.Row = 3; obj.ArtViewAxes.Layout.Column = [1 2];
axtoolbar(obj.ArtViewAxes, {'export', 'datacursor'});
obj.ArtViewAxes.Interactions = dataTipInteraction;
obj.ArtViewAxes.ContextMenu = uicontextmenu(obj.Fig, ...
    "ContextMenuOpeningFcn", @(m, ~) laneMenu(obj, m));

% The whole recording, as on the Visualize tab: a click shows that time
% above, and a drag moves the plot along. The press reaches onArtViewInput first (routeFigureInput), which
% leaves a press off the plot alone; then the strip's own ButtonDownFcn.
obj.ArtOverviewAxes = uiaxes(mid);
obj.ArtOverviewAxes.Layout.Row = 4; obj.ArtOverviewAxes.Layout.Column = [1 2];
obj.ArtOverviewAxes.FontSize = 9;
obj.ArtOverview = EphysTraceOverview(obj.ArtOverviewAxes, Caption="whole recording: click or drag to show it above");
obj.ArtOverviewAxes.ButtonDownFcn = @(~, evt) overviewPress(obj, evt.IntersectionPoint(1));
addlistener(obj.ArtOverviewAxes, 'ObjectBeingDestroyed', @(~, ~) dropEnvelope(obj));   % its build stops with the app
obj.drawArtifactView();   % the empty state

% =========== right: the preview's summary and per-channel table, and the selection's ===========
% Hidden at the start (the button Preview / Selection, above the plot, shows it).
obj.ArtResultTabs = uitabgroup(g);
obj.ArtResultTabs.Layout.Column = 3;
previewTab = uitab(obj.ArtResultTabs, "Title", "Preview");
right = uigridlayout(previewTab, [3 1]);
right.Padding = [4 6 4 4];
right.RowSpacing = 6;
right.RowHeight = {'fit', 215, '1x'};

uilabel(right, "Text", "Preview summary", "FontWeight", "bold");
summaryPanel = uipanel(right);
sg = uigridlayout(summaryPanel, [1 1]);
sg.Padding = [8 6 8 6];
obj.ArtSummaryLabel = uilabel(sg, "Text", "Pick a dataset and press Detect / Preview.", ...
    "VerticalAlignment", "top", "WordWrap", "on", "FontName", "monospaced", "FontColor", [0.2 0.2 0.2]);
obj.ArtChannelTable = uitable(right, "RowName", {});
makeSortable(obj, obj.ArtChannelTable);
obj.refreshArtChannelTable();   % its columns

% The stretch selected with Measure, scored by every method.
obj.ArtSelectionTab = uitab(obj.ArtResultTabs, "Title", "Selection");
sel = uigridlayout(obj.ArtSelectionTab, [3 1]);
sel.Padding = [4 6 4 4];
sel.RowSpacing = 6;
sel.RowHeight = {'fit', 125, '1x'};
selPanel = uipanel(sel);
pg = uigridlayout(selPanel, [1 1]);
pg.Padding = [8 6 8 6];
obj.ArtSelectionLabel = uilabel(pg, "VerticalAlignment", "top", "WordWrap", "on", ...
    "FontColor", [0.2 0.2 0.2]);
obj.ArtSelectionMethodTable = uitable(sel, "RowName", {}, "Tooltip", ...
    "Each detection method on the selection: its largest statistic over the channels, its " + ...
    "threshold (the method chosen on the left at the threshold set there, the others at their " + ...
    "defaults), the channels that cross it, and the share of the selection it would flag " + ...
    "(Min channels applied; no stitching or padding). Rows that would flag are shaded.");
makeSortable(obj, obj.ArtSelectionMethodTable);
obj.ArtSelectionTable = uitable(sel, "RowName", {}, "ColumnSortable", true, ...
    "DisplayDataChangedFcn", @(~, evt) obj.onTableSorted("ArtSelection", evt), ...
    "ContextMenu", uicontextmenu(obj.Fig, "ContextMenuOpeningFcn", @(m, ~) obj.onTableSortMenu(m, "ArtSelection")));
obj.measureArtifactSelection();   % the empty state
obj.showArtResults(false);

obj.routeFigureInput();         % the wheel, keys and buttons on the plot
end


function s = plotHelp()
% What "?" beside Reset view says: the plot's colors (it has no legend:
% the Shanks buttons are the shanks'), then its mouse and keys.
la = char(8592); ra = char(8594); ua = char(8593); da = char(8595);
s = join([
    "COLORS"
    "- Black, or the shank's color (the Shanks buttons): the signal a run keeps. Red: the samples a run removes (replaced)."
    "- Bars at the left edge: the channels of each shank, in its color, with the shank's number once per shank."
    "- Shading: orange, the detected (automatic) artifacts; purple, the manual periods; blue, the stretch measured."
    "- Dashed lines: the shown artifact's bounds. Dotted gray: where the detector put bounds moved by hand."
    "- Gray lanes: bad or excluded channels; their names end in (bad) or (excluded)."
    "- Light blue: the recording before ICA (ICA: ICA removed + original)."
    "- The heatmap (Heatmap, beside ICA): blue negative, white zero, red positive; the y label gives the microvolts at full color."
    "- Digital lines (Events, at the right of that row; Lines picks them), each in a color of its own: over the traces, a solid line at each onset and a dotted one at each offset; above the traces, a TTL row per line, named at the left, high while the line is on."
    ""
    "MOUSE AND KEYS (pointer over the plot; as on the Visualize plot)"
    "- Wheel zooms time; drag or " + la + " / " + ra + " pans through the recording (Ctrl+" + la + " / " + ra + ": a whole view); Shift+" + la + " / " + ra + " zooms time. " + ...
        "Zooming out past the signal shown reads more of the recording: up to about 17 s of 64 channels at 30 kHz, longer with fewer (10 s at least)."
    "- Ctrl+wheel, " + ua + " / " + da + " or + / " + char(8722) + " scale the voltage (and the heatmap's colors). A fits it again (auto scale), S shades, R resets."
    "- Shift+wheel or Shift+" + ua + " / " + da + " scrolls the lanes through the other channels; a drag then moves them too. R goes back to the largest ones."
    "- I switches ICA to Original (no ICA) and back to the view shown before."
    "- H hides the controls above the plot, so that the plot takes their height, and shows them again (as the button at the right end of the plot's buttons)."
    "- PgDn / N and PgUp / P: the next and previous artifact (Shift: ten); End and Home: the last and first. " + ...
        "On a stretch shown with Go to (s) they page through the recording."
    "- Ctrl+drag moves the artifact's nearer bound (dashed); it is saved for the dataset."
    "- Mark artifacts on (in the Manual periods... window): drag to mark a manual period, click a purple one to remove it; Esc stops marking."
    "- Measure on (M): drag to select a stretch and score it with every method (Selection tab, right); a click clears it."
    "- Right-click a lane to mark its channel bad or not."
    ""
    "The strip under the plot is the whole recording: click it to go there (the detected artifact clicked, " + ...
        "else the recording around that time), or drag to move the plot along it. With ICA components... open, the plot follows its ticks and " + ...
        "the component picked there (ICA, Follow component). With an ICA model, lines on the strip show where " + ...
        "ICA is active, the microvolts at full height in its words: dark red, the components removed; teal, the " + ...
        "component picked in ICA components..., whose Go to peak shows where it is largest."
    ], newline);
end


function stepArtifact(obj, step)
% Previous / next artifact; the spinner's limits keep it in range. From a
% stretch of the recording (Go to), the first artifact after its start or
% the last before it.
sp = obj.ArtViewSpinner;
free = artStretch(obj);
if ~isempty(free)
    iv = obj.ArtView.intervals;
    if step > 0
        v = find(iv(:, 1) >= free(1), 1);
    else
        v = find(iv(:, 1) < free(1), 1, 'last');
    end
    if isempty(v); return; end
else
    v = min(max(sp.Value + step, sp.Limits(1)), sp.Limits(2));
    if v == sp.Value; return; end
end
sp.Value = v;
obj.showArtifactView("artifact");
end


function gotoTime(obj, t)
% Go to (s): the recording from time T, as wide as the stretch shown or 2 s. Emptied: nothing.
if isempty(t); return; end
wid = 2;
if ~isempty(obj.ArtView.free)
    wid = diff(artStretch(obj));
end
obj.showArtifactView([t, t + wid]);
end


function overviewPress(obj, t)
% A plain press on the strip at time T (s): what a click there shows
% (overviewClick), then a drag moves the plot along (onArtViewInput).
if ~strcmp(obj.Fig.SelectionType, 'normal'); return; end
overviewClick(obj, t);
obj.onArtViewInput("strip", []);
end


function overviewClick(obj, t)
% A click on the strip under the plot, at time T (s): the detected artifact
% clicked (within three pixels of it, the nearest) with its context, else
% the recording around T, as wide as the stretch shown or 2 s (Go to).
% Only a plain left click: a right-click or Ctrl+click is not a seek.
d = obj.currentDataset();
if isempty(d) || ~isfinite(t) || ~strcmp(obj.Fig.SelectionType, 'normal'); return; end
ax = obj.ArtOverviewAxes;
secPerPixel = diff(ax.XLim) / max(ax.InnerPosition(3), 1);
iv = d.adjustArtifacts(obj.ArtView.intervals);   % as drawn on the strip
if ~isempty(iv)
    [gap, k] = min(max(max(iv(:, 1) - t, t - iv(:, 2)), 0));   % 0 inside one
    if gap <= 3 * secPerPixel
        obj.ArtViewSpinner.Value = k;
        obj.showArtifactView("artifact");
        return
    end
end
wid = 2;
if ~isempty(obj.ArtView.free)
    wid = diff(artStretch(obj));
end
obj.showArtifactView(t + [-0.5 0.5] * wid);
end


function dropEnvelope(obj)
% The strip's envelope builds stop with the app (its axes go): the
% recording's and the ICA components'.
if ~isvalid(obj); return; end
for E = {obj.ArtEnvelope, obj.ArtICAEnvelope}
    if ~isempty(E{1}) && isvalid(E{1})
        delete(E{1});
    end
end
end


function laneMenu(obj, menu)
% The plot's right-click menu, built as it opens: mark the channel of the
% lane under the pointer bad, or not (its Bad field, onBadChannelsEdited).
delete(menu.Children);
d = obj.currentDataset();
k = laneChannel(obj);
if isempty(d) || isempty(k)
    uimenu(menu, "Text", "No channel here", "Enable", "off");
else
    name = obj.ArtView.win.names(k);
    if ismember(k, d.BadChannels)
        txt = sprintf("Unmark ch %d (%s) as bad", k, name);
    else
        txt = sprintf("Mark ch %d (%s) as bad", k, name);
    end
    uimenu(menu, "Text", txt, "MenuSelectedFcn", @(~,~) toggleBad(obj, k));
end
end


function k = laneChannel(obj)
% The channel of the lane under the figure's pointer, [] when none: read
% through the axes' inner box, as onArtViewInput reads the time.
k = [];
w = obj.ArtView.win;
D = obj.ArtView.drawn;
if isempty(w) || isfield(w, 'error') || isempty(D.key) || isempty(D.ch); return; end
ax = obj.ArtViewAxes;
pp = getpixelposition(ax, true);
box = [pp(1:2) + ax.InnerPosition(1:2) - ax.OuterPosition(1:2), ax.InnerPosition(3:4)];
f = (obj.Fig.CurrentPoint - box(1:2)) ./ max(box(3:4), 1);
if any(f < 0 | f > 1); return; end
y = ax.YLim(1) + f(2) * diff(ax.YLim);
i = numel(D.ch) - round(y / D.spacing);   % lane i sits at (n - i) * spacing
if i >= 1 && i <= numel(D.ch)
    k = D.ch(i);
end
end


function toggleBad(obj, k)
% Channel K in or out of the active dataset's bad channels, as typed in the Bad field.
d = obj.currentDataset();
if isempty(d); return; end
bad = d.BadChannels;
if ismember(k, bad)
    bad = setdiff(bad, k);
else
    bad = union(bad, k);
end
obj.ArtBadField.Value = EphysDataset.formatChannelList(bad);
obj.onBadChannelsEdited();
end


function probeOrderChanged(obj)
% The table and the plot follow the probe order (or the recording order).
obj.refreshArtChannelTable();
obj.drawArtifactView();
end


function icaViewChanged(obj, dd, evt)
% An ICA view picked: the plot redrawn. The view it replaces, unless
% Original, is kept in the list's UserData, for I over the plot to go back
% to from Original (onArtViewInput).
if ~isempty(evt) && string(evt.PreviousValue) ~= "original"
    dd.UserData = char(evt.PreviousValue);
end
obj.drawArtifactView();
end


function scaleChanged(obj)
% A new Scale fit starts from its own voltage scale.
obj.ArtView.gain = 1;
obj.drawArtifactView();
end


function lanesChanged(obj)
% A lane spacing typed in sets the scale by hand; 0 goes back to fitting.
if obj.ArtViewLanesField.Value > 0
    obj.ArtViewScaleDropDown.Value = 'manual';
elseif obj.ArtViewScaleDropDown.Value == "manual"
    obj.ArtViewScaleDropDown.Value = 'artifact';
end
obj.ArtView.gain = 1;
obj.drawArtifactView();
end


function eventsChanged(obj)
% Events picked: the active dataset's digital lines looked for (again,
% when none were found before) unless Off, then the plot redrawn.
if string(obj.ArtViewEventsDropDown.Value) ~= "off"
    artEventLines(obj, "again");
end
obj.drawArtifactView();
end


function eventLinesMenu(obj, b)
% Lines pressed: a menu of the active dataset's digital lines, looked for
% again first when none were found (a run, the Trials tab or Visualize may
% have kept them since). Each line with its count of events, ticked while
% it is drawn: a pick turns it on or off. Then All lines with events and
% None, and Read events, which reads the recording's digital inputs, while
% there are none. Kept on the button (appdata "EventLinesMenu") until the
% next press, so a test can pick an item.
if isempty(obj.currentDataset()); return; end
E = artEventLines(obj, "again");
if isappdata(b, 'EventLinesMenu')
    old = getappdata(b, 'EventLinesMenu');
    delete(old(isvalid(old)));
end
cm = uicontextmenu(obj.Fig);
if isempty(E)
    uimenu(cm, "Text", "No digital lines found", "Enable", "off");
else
    for i = 1:numel(E)
        uimenu(cm, "Text", sprintf("%s (%d)", E(i).name, numel(E(i).on)), "Tag", char(E(i).name), ...
            "Checked", matlab.lang.OnOffSwitchState(E(i).show), "MenuSelectedFcn", @(~,~) pickLines(obj, i));
    end
    uimenu(cm, "Text", "All lines with events", "Separator", "on", "Tag", "all", ...
        "MenuSelectedFcn", @(~,~) pickLines(obj, "all"));
    uimenu(cm, "Text", "None", "Tag", "none", "MenuSelectedFcn", @(~,~) pickLines(obj, "none"));
end
uimenu(cm, "Text", "Read events (the recording's digital inputs)", "Separator", "on", "Tag", "read", ...
    "Enable", matlab.lang.OnOffSwitchState(isempty(E)), "MenuSelectedFcn", @(~,~) readEvents(obj));
setappdata(b, 'EventLinesMenu', cm);
p = getpixelposition(b, true);      % under the button (the column does not scroll)
% the new menu reaches the window first: R2025a's open, called in the turn
% that made the menu, shows nothing (as labelVariableButton in the analysis app)
drawnow;
try
    open(cm, p(1), p(2));
catch   % (no screen: the menu is built, a test picks from it)
end
end


function pickLines(obj, which)
% A pick in the Lines menu: line WHICH (its index) on or off, "all" (the
% lines with an event) or "none"; the plot redrawn.
E = artEventLines(obj, "kept");
if isempty(E); return; end          % another dataset's menu, or none
if isnumeric(which)
    E(which).show = ~E(which).show;
else
    for i = 1:numel(E)
        E(i).show = which == "all" && ~isempty(E(i).on);
    end
end
obj.ArtView.events.E = E;
obj.drawArtifactView();
end


function readEvents(obj)
% Read events (the Lines menu): the active dataset's digital inputs read
% from the recording (it can mean reading all of it; kept in
% <Name>_events.mat), then drawn. The Dataset boxes then say its lines are
% kept, as after Visualize's Read events.
d = obj.currentDataset();
if isempty(d); return; end
dlg = uiprogressdlg(obj.Fig, "Title", "Artifacts", "Indeterminate", "on", ...
    "Message", "Reading the digital inputs of " + d.Name + "...");
closer = onCleanup(@() delete(dlg));
artEventLines(obj, "read");
obj.drawArtifactView();
obj.setStatus("Artifacts plot, " + d.Name + ": " + strtrim(obj.ArtView.events.note));
obj.refreshDatasetFacts(find(obj.Project.Datasets == d, 1));
clear closer
end


function viewCutoffChanged(obj, src, evt)
% A cut-off typed in the plot's High-pass or Low-pass filters the plot that
% way (Filter: Custom) and reads it again. A low-pass not above the
% high-pass, or a cut-off at or above half the active dataset's sample
% rate, is refused: the field goes back, and the status line says why.
hp = obj.ArtViewHighpassField.Value;
lp = obj.ArtViewLowpassField.Value;
why = "";
if hp > 0 && lp > 0 && lp <= hp
    why = sprintf("the low-pass (%g Hz) must be above the high-pass (%g Hz), or 0 (none)", lp, hp);
end
d = obj.currentDataset();
if why == "" && ~isempty(d) && isfinite(d.Fs) && src.Value >= d.Fs / 2
    why = sprintf("%g Hz is not below half the sample rate of %s (%g Hz)", src.Value, d.Name, d.Fs / 2);
end
if why ~= ""
    src.Value = evt.PreviousValue;
    obj.setStatus("The plot's filter: " + why + ".");
    return
end
obj.ArtViewFilterDropDown.Value = 'custom';
obj.showArtifactView();
end


function buildDetectionPanel(obj, parent, changed)
% Automatic artifact detection (the config's Artifacts section): whether it
% runs, the detector's settings, what fills the periods and which steps
% they reach, then the display-only probe order. The Dataset box, Detect /
% Preview and its status line sit outside the tabs (buildArtifactsTab).
nRows = 16;
cg = uigridlayout(parent, [nRows 2]);
cg.RowHeight   = repmat({'fit'}, 1, nRows);
cg.ColumnWidth = {'fit', '1x'};
cg.RowSpacing  = 6;
cg.Scrollable  = "on";

row = 1;
obj.ArtEnableCheckBox = uicheckbox(cg, "Text", "Enable automatic detection", "FontWeight", "bold", "Value", false, ...
    "Tooltip", "Manual periods (Mark artifacts, below) always apply, whether or not this is on.", ...
    "ValueChangedFcn", changed);
obj.ArtEnableCheckBox.Layout.Row = row; obj.ArtEnableCheckBox.Layout.Column = [1 2];

row = row + 1;
lab(cg, "Method:", row);
obj.ArtMethodDropDown = uidropdown(cg);
obj.ArtMethodDropDown.Items = {'Running RMS (per-channel SD)', 'MAD (per-channel SD)', ...
              'Absolute microvolts', 'Common-mode (mean)'};
obj.ArtMethodDropDown.ItemsData = {'rms', 'mad', 'microvolts', 'commonmode'};
obj.ArtMethodDropDown.Value = 'rms';
obj.ArtMethodDropDown.ValueChangedFcn = changed;
obj.ArtMethodDropDown.Layout.Row = row; obj.ArtMethodDropDown.Layout.Column = 2;

row = row + 1;
lab(cg, "Threshold:", row);
obj.ArtThresholdField = uieditfield(cg, "numeric", "Value", 9, "Limits", [0 Inf], ...
    "Tooltip", "Robust SDs above the per-channel baseline (microvolts for the absolute method).", ...
    "ValueChangedFcn", changed);
obj.ArtThresholdField.Layout.Row = row; obj.ArtThresholdField.Layout.Column = 2;

row = row + 1;
lab(cg, "RMS window (ms):", row);
obj.ArtRmsWindowField = uieditfield(cg, "numeric", "Value", 1, "Limits", [0 Inf], ...
    "Tooltip", "Running-RMS window length (ms). 0 = auto (~1 ms). RMS method only.", ...
    "ValueChangedFcn", changed);
obj.ArtRmsWindowField.Layout.Row = row; obj.ArtRmsWindowField.Layout.Column = 2;

row = row + 1;
lab(cg, "Stitch gap (ms):", row);
obj.ArtMergeGapField = uieditfield(cg, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "Tooltip", "Merge artifacts separated by at most this much clean signal.", ...
    "ValueChangedFcn", changed);
obj.ArtMergeGapField.Layout.Row = row; obj.ArtMergeGapField.Layout.Column = 2;

row = row + 1;
lab(cg, "Pad (ms):", row);
obj.ArtPadField = uieditfield(cg, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "Tooltip", "Expand each flagged region by this much on both sides.", ...
    "ValueChangedFcn", changed);
obj.ArtPadField.Layout.Row = row; obj.ArtPadField.Layout.Column = 2;

row = row + 1;
lab(cg, "Min channels:", row);
obj.ArtMinChannelsField = uieditfield(cg, "numeric", "Value", 2, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "Tooltip", ...
    "Channels that must exceed the threshold at the same sample (ignored for common-mode).", ...
    "ValueChangedFcn", changed);
obj.ArtMinChannelsField.Layout.Row = row; obj.ArtMinChannelsField.Layout.Column = 2;

row = row + 1;
obj.ArtCommonModeUnrefCheckBox = uicheckbox(cg, "Text", "Also test the unreferenced signal for common-mode artifacts", "Value", true, ...
    "Tooltip", ["Under a common or a local reference, broad artifacts the reference cancels (movement, chewing) would never be flagged for the unreferenced LFP; this runs the common-mode test on the signal as recorded too. Only while the reference (or ICA) comes before Detection in the Denoise order: after it, the detection reads the unreferenced signal already." ...
        "Script name: Artifacts.CommonModeUnreferenced"], ...
    "ValueChangedFcn", changed);
obj.ArtCommonModeUnrefCheckBox.Layout.Row = row; obj.ArtCommonModeUnrefCheckBox.Layout.Column = [1 2];

row = row + 1;
obj.ArtFilterCheckBox = uicheckbox(cg, "Text", "High-pass before detecting", "Value", false, ...
    "Tooltip", "Detect on the high-pass-filtered signal instead of broadband (applies to runs and previews alike).", ...
    "ValueChangedFcn", changed);
obj.ArtFilterCheckBox.Layout.Row = row; obj.ArtFilterCheckBox.Layout.Column = [1 2];

row = row + 1;
lab(cg, "High-pass (Hz):", row);
obj.ArtHighpassField = uieditfield(cg, "numeric", "Value", 300, "Limits", [0 Inf], "Enable", "off", ...
    "ValueChangedFcn", changed);
obj.ArtHighpassField.Layout.Row = row; obj.ArtHighpassField.Layout.Column = 2;

row = row + 1;
lab(cg, "Erase with:", row);
obj.ArtFillDropDown = uidropdown(cg);
obj.ArtFillDropDown.Items = {'Gaussian noise (recording level)', 'Zeros'};
obj.ArtFillDropDown.ItemsData = {'noise', 'zero'};
obj.ArtFillDropDown.Value = 'noise';
obj.ArtFillDropDown.Tooltip = "What replaces the artifact samples, manual periods included. " + ...
    "A sorter such as Kilosort4 reads a block of zeros across every channel as a signal discontinuity, " + ...
    "so the periods are filled with per-channel Gaussian noise at the recording's own " + ...
    "level (measured over the whole recording, above 300 Hz; the band and the random " + ...
    "seed are the config's NoiseBandHz and NoiseSeed).";
obj.ArtFillDropDown.ValueChangedFcn = changed;
obj.ArtFillDropDown.Layout.Row = row; obj.ArtFillDropDown.Layout.Column = 2;

row = row + 1;
obj.ArtApplySortingCheckBox = uicheckbox(cg, "Text", "Erase in sorting (in the .bin the sorter sorts)", ...
    "Value", true, "ValueChangedFcn", changed);
obj.ArtApplySortingCheckBox.Layout.Row = row; obj.ArtApplySortingCheckBox.Layout.Column = [1 2];
row = row + 1;
obj.ArtApplySpikesCheckBox = uicheckbox(cg, "Text", "Apply in spike detection (reject or erase: Spikes tab)", ...
    "Value", true, "Tooltip", "Spike detection takes these periods as the Spikes tab's ""Artifact periods"" " + ...
    "says: rejecting the events inside them, or erasing them before detection so it runs on the cleaned " + ...
    "recording. Manual periods always apply unless that setting ignores the periods.", ...
    "ValueChangedFcn", changed);
obj.ArtApplySpikesCheckBox.Layout.Row = row; obj.ArtApplySpikesCheckBox.Layout.Column = [1 2];
row = row + 1;
obj.ArtApplySignalsCheckBox = uicheckbox(cg, "Text", "Erase in the signals (LFP / MUA / SPIKE / CSD, before filtering)", ...
    "Value", true, "Tooltip", "The Signals step erases the periods in the recording before it derives " + ...
    "any signal, so no filter spreads an artifact into its neighbors, and records them in every " + ...
    "signal file; the analysis and Export's epochs (Artifact periods: drop) drop the epochs that touch one. Manual periods always " + ...
    "apply while the Signals tab's erase switch is on.", "ValueChangedFcn", changed);
obj.ArtApplySignalsCheckBox.Layout.Row = row; obj.ArtApplySignalsCheckBox.Layout.Column = [1 2];
row = row + 1;
obj.ArtCacheCheckBox = uicheckbox(cg, "Text", "Cache intervals (<Name>_artifacts.json)", ...
    "Value", true, "Tooltip", "Reuse detected intervals across steps and runs while the settings and manual periods are unchanged.", ...
    "ValueChangedFcn", changed);
obj.ArtCacheCheckBox.Layout.Row = row; obj.ArtCacheCheckBox.Layout.Column = [1 2];

% Display only (the detectors treat every channel alike), so it is not part
% of the config; syncArtProbeControls sets it per probe (kept across datasets on the same one).
row = row + 1;
obj.ArtProbeOrderCheckBox = uicheckbox(cg, "Text", "Order channels by probe layout", ...
    "Value", false, "Enable", "off", "Tooltip", ...
    "Show the channels in the plot and the per-channel table as they sit on the probe: " + ...
    "by shank, then from the top of each shank down. Needs a probe assigned to the dataset " + ...
    "(Probe tab), and is on by default when it has one; another dataset on the same probe keeps " + ...
    "your choice. Detection is the same either way.", ...
    "ValueChangedFcn", @(~,~) probeOrderChanged(obj));
obj.ArtProbeOrderCheckBox.Layout.Row = row; obj.ArtProbeOrderCheckBox.Layout.Column = [1 2];
end


function buildBadChannelsPanel(obj, parent, changed)
% The bad channels, on the tab PARENT: the active dataset's list
% (manifest), always left out of every step, and whether a run finds them
% for a dataset whose list was never set (the config's
% Artifacts.ExcludeBadChannels). refreshReferencePanel fills the dataset part.
bg = uigridlayout(parent, [5 2]);
bg.RowHeight   = {'fit', 'fit', 30, 30, 'fit'};
bg.ColumnWidth = {'fit', '1x'};
bg.RowSpacing  = 6;
bg.Scrollable  = "on";

note = uilabel(bg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Bad channels are treated as if they were not recorded: left out of every step (the reference, ICA, " + ...
    "artifact detection, spike detection, the sorter and the signals).");
note.Layout.Row = 1; note.Layout.Column = [1 2];

obj.ArtBadCheckBox = uicheckbox(bg, "Text", "Find bad channels automatically", "FontWeight", "bold", "Value", false, ...
    "Tooltip", "Find bad channels automatically: a run or preview marks as bad, on a dataset whose list was " + ...
    "never set, the channels whose noise floor lies outside the Good noise band on the Reference tab " + ...
    "(Reference.BadLow / BadHigh, x the median across channels; Ludwig et al. 2009), whatever the reference. " + ...
    "Ticked or not, the channels on a dataset's Bad list take no part in any step: the common reference, the " + ...
    "ICA fit, artifact detection, spike detection and the sorter (dropped from its chanMap; they stay in the " + ...
    ".bin), and the Signals step drops them, so no export holds them. The recording is never changed." + ...
    newline + "Script name: Artifacts.ExcludeBadChannels", ...
    "ValueChangedFcn", changed);
obj.ArtBadCheckBox.Layout.Row = 2; obj.ArtBadCheckBox.Layout.Column = [1 2];

lab(bg, "Bad:", 3);
xg = uigridlayout(bg, [1 2]);
xg.Layout.Row = 3; xg.Layout.Column = 2;
xg.Padding = [0 0 0 0]; xg.ColumnSpacing = 6;
xg.ColumnWidth = {'1x', 'fit'};
obj.ArtBadField = uieditfield(xg, "text", "Value", "", "Placeholder", "none", ...
    "Tooltip", "The active dataset's bad channels (1-based, e.g. ""3,7,12-14""), left out of every step as " + ...
    "if they were not recorded. Saved in its manifest.", ...
    "ValueChangedFcn", @(~,~) obj.onBadChannelsEdited());
obj.ArtBadSuggestButton = uibutton(xg, "Text", "Suggest", "Icon", buttonIcon("suggest"), ...   % as the Reference tab's
    "Tooltip", "Measure each channel's noise floor on a sample of the recording, as is (no reference), and " + ...
    "mark the channels outside the Good noise band (Reference tab) as bad.", ...
    "ButtonPushedFcn", @(~,~) obj.onSuggestBadChannels());

tg = uigridlayout(bg, [1 2]);
tg.Layout.Row = 4; tg.Layout.Column = 2;
tg.Padding = [0 0 0 0];
tg.ColumnWidth = {'fit', '1x'};
obj.ArtBadTickedButton = uibutton(tg, "Text", "Apply to ticked datasets", "Icon", buttonIcon("applyTicked"), ...   % as the Probe tab's
    "Tooltip", "Give every dataset ticked in the Project table the bad channels in the field, in place of its " + ...
    "own list (set by hand), and save them in its manifest.", ...
    "ButtonPushedFcn", @(~,~) obj.onBadChannelsEdited("ticked"));

obj.ArtBadStatusLabel = uilabel(bg, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.ArtBadStatusLabel.Layout.Row = 5; obj.ArtBadStatusLabel.Layout.Column = [1 2];
end


function buildLineNoisePanel(obj, parent, changed)
% Line noise removal (the config's LineNoise section), on the tab PARENT: a
% note, Enable, the settings (live, and shown, only while Enable is ticked:
% refreshLineNoisePanel), then what the active dataset's reads remove, or
% in red what a run would stop on. Harmonics is a list ("1-3", "1,3,5":
% harmonicsEdited); Smoothing is odd (oddWindows), live only while the
% frequency is tracked per window; Min SNR only for the hard gate.
lg = uigridlayout(parent, [4 1]);
lg.RowHeight   = {'fit', 'fit', 0, 'fit'};   % the settings' row (3): no room while it is off (refreshLineNoisePanel)
lg.ColumnWidth = {'1x'};
lg.RowSpacing  = 6;
lg.Scrollable  = "on";

note = uilabel(lg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Subtracts the mains interference (the line frequency and its harmonics), fitted window by window, " + ...
    "from every read of the recording, at its place in the Denoise order: artifact detection, the sorting " + ...
    ".bin, spike detection, the signals, the ICA fit when it comes before ICA, and Visualize's ""As the pipeline"".");
place(note, 1, 1);

obj.LineNoiseEnableCheckBox = uicheckbox(lg, "Text", "Remove line noise", "FontWeight", "bold", "Value", false, ...
    "Tooltip", "Remove line noise: sinusoids at the line frequency and its harmonics, their frequency, amplitude " + ...
    "and phase fitted in each window of the recording, are subtracted from every read, so nothing is filtered " + ...
    "(the signal beside the line keeps its phase, and transients do not ring as they do through a notch). The " + ...
    "manual artifact periods take no part in the fit. Off by default." + newline + "Script name: LineNoise.Enabled", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseEnableCheckBox, 2, 1);

sg = uigridlayout(lg, [9 3]);
sg.Layout.Row = 3; sg.Layout.Column = 1;
sg.Visible = "off";
sg.Padding = [0 0 0 0]; sg.RowSpacing = 4; sg.ColumnSpacing = 6;
sg.RowHeight = repmat({22}, 1, 9);
sg.ColumnWidth = {'fit', 70, '1x'};
hint = @(txt, row) place(uilabel(sg, "Text", txt, "FontColor", [0.4 0.4 0.4]), row, 3);

place(uilabel(sg, "Text", "Line frequency (Hz):"), 1, 1);
obj.LineNoiseHzField = uieditfield(sg, "numeric", "Value", 60, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "The nominal line frequency: 60 Hz in the Americas, 50 Hz in Europe and most of the world." + ...
        newline + "Script name: LineNoise.Hz", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseHzField, 1, 2);
hint("60 or 50", 1);

place(uilabel(sg, "Text", "Harmonics:"), 2, 1);
obj.LineNoiseHarmonicsField = uieditfield(sg, "text", "Value", "1-3", "Enable", "off", ...
    "Tooltip", "The harmonics removed, 1 being the line frequency itself: ""1-3"" removes 60, 120 and 180 Hz " + ...
        "at 60 Hz; ""1,3,5"" the odd ones. Each must stay below half the sample rate." + ...
        newline + "Script name: LineNoise.Harmonics", ...
    "ValueChangedFcn", @(src, evt) harmonicsEdited(obj, src, evt));
place(obj.LineNoiseHarmonicsField, 2, 2);
hint("1 = the line itself", 2);

place(uilabel(sg, "Text", "Window (s):"), 3, 1);
obj.LineNoiseWindowField = uieditfield(sg, "numeric", "Value", 2, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "The fit window (default 2 s); windows overlap by half. Longer: finer frequency estimates and a " + ...
        "narrower band taken from the signal (about 2 / window Hz around each harmonic), but slower to follow " + ...
        "changes in the line's amplitude." + newline + "Script name: LineNoise.WindowSec", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseWindowField, 3, 2);

place(uilabel(sg, "Text", "Frequency:"), 4, 1);
obj.LineNoiseTrackingDropDown = uidropdown(sg, ...
    "Items", {'Tracked per window', 'One for the recording', 'Fixed at the line frequency'}, ...
    "ItemsData", {'window', 'global', 'fixed'}, "Value", 'window', "Enable", "off", ...
    "Tooltip", "Tracked per window (default): the line's frequency is found again in each window, within Max " + ...
        "deviation of the line frequency, and smoothed over the windows. One for the recording: the best " + ...
        "frequency over all the windows together (short or quiet recordings); a read of part of the recording " + ...
        "then finds it over that part. Fixed: the line frequency exactly." + newline + "Script name: LineNoise.Tracking", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseTrackingDropDown, 4, [2 3]);

place(uilabel(sg, "Text", "Max deviation (Hz):"), 5, 1);
obj.LineNoiseMaxDevField = uieditfield(sg, "numeric", "Value", 0.25, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "How far the line's frequency may be from the line frequency (default 0.25 Hz). Power grids hold " + ...
        "well within 0.1 Hz; a wider range costs time and, on a weak line, lets the search wander. Not used " + ...
        "when the frequency is fixed." + newline + "Script name: LineNoise.MaxDeviationHz", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseMaxDevField, 5, 2);

place(uilabel(sg, "Text", "Smoothing (windows):"), 6, 1);
obj.LineNoiseSmoothField = uieditfield(sg, "numeric", "Value", 5, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "ValueDisplayFormat", "%d", "Enable", "off", ...
    "Tooltip", "An odd number of windows (default 5): the running median that steadies the frequency found in " + ...
        "each window; 1 = each window's own. An even number is raised by one. Only while the frequency is " + ...
        "tracked per window." + newline + "Script name: LineNoise.SmoothWindows", ...
    "ValueChangedFcn", @(src, ~) oddWindows(obj, src));
place(obj.LineNoiseSmoothField, 6, 2);
hint("odd", 6);

obj.LineNoisePerChannelCheckBox = uicheckbox(sg, "Text", "Each channel its own frequency", "Value", false, ...
    "Enable", "off", ...
    "Tooltip", "Off (default): one frequency for all the channels, found from all of them at once, since the " + ...
        "mains is the same on every channel recorded together; each channel's amplitude and phase are still " + ...
        "its own. On: each channel's own frequency, for channels not recorded together; slower, and weak on a " + ...
        "quiet channel." + newline + "Script name: LineNoise.PerChannel", ...
    "ValueChangedFcn", changed);
place(obj.LineNoisePerChannelCheckBox, 7, [1 3]);

place(uilabel(sg, "Text", "Removed:"), 8, 1);
obj.LineNoiseGateDropDown = uidropdown(sg, ...
    "Items", {'As far as it stands out (soft)', 'Only above Min SNR (hard)', 'Always, whole'}, ...
    "ItemsData", {'soft', 'hard', 'none'}, "Value", 'soft', "Enable", "off", ...
    "Tooltip", "As far as it stands out (default): each fit is scaled by how far the line stands out of the " + ...
        "background beside it, so a strong line is removed whole and a channel or window without one is " + ...
        "barely touched. Only above Min SNR: removed whole where it stands at least Min SNR above the " + ...
        "background, else left. Always: removed whole everywhere." + newline + "Script name: LineNoise.Gate", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseGateDropDown, 8, [2 3]);

place(uilabel(sg, "Text", "Min SNR (dB):"), 9, 1);
obj.LineNoiseMinSNRField = uieditfield(sg, "numeric", "Value", 6, "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "The hard gate's threshold (default 6 dB): the line is removed where it stands at least this far " + ...
        "above the background beside it. Only for Removed: Only above Min SNR." + newline + "Script name: LineNoise.MinSNR", ...
    "ValueChangedFcn", changed);
place(obj.LineNoiseMinSNRField, 9, 2);

obj.LineNoiseStatusLabel = uilabel(lg, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
place(obj.LineNoiseStatusLabel, 4, 1);
end


function harmonicsEdited(obj, src, evt)
% Harmonics typed: a list of whole numbers of 1 or more ("1-3", "1,3,5"),
% shown again in its short form; anything else goes back, and the status
% line says why.
try
    k = EphysPipelineConfig.parseOrderedList(src.Value, "Harmonics");
    if isempty(k)
        error('EphysPipelineApp:Harmonics', 'Harmonics: give at least one, e.g. 1-3.');
    end
catch ME
    src.Value = evt.PreviousValue;
    obj.setStatus("Line noise: " + string(ME.message));
    return
end
src.Value = EphysDataset.formatChannelList(unique(k));
obj.onArtifactControlsChanged();
end


function oddWindows(obj, src)
% Smoothing must be odd: an even number is raised by one.
if mod(src.Value, 2) == 0
    src.Value = src.Value + 1;
end
obj.onArtifactControlsChanged();
end


function denoiseOrderChanged(obj)
% Another Denoise order of the steps on (the detection among them): they take
% it in the places they hold in the whole order (the list's UserData), a step
% that is off keeping its own; the tabs follow, then the config and the viewer.
dd = obj.ArtDenoiseOrderDropDown;
picked = reshape(split(string(dd.Value), ">"), 1, []);
full = reshape(string(dd.UserData), 1, []);
slots = ismember(full, picked);
if nnz(slots) == numel(picked)
    full(slots) = picked;
    dd.UserData = full;
end
orderDenoiseTabs(obj);
obj.onArtifactControlsChanged();
end


function buildICAPanel(obj, parent, changed)
% ICA denoising (the config's ICA section): Enable, then ICA components...
% and Fit ticked on a row of their own under it (one width; beside Enable
% there is no room for their icons), the settings below them (live, and
% shown, only while Enable is ticked: refreshICAPanel), then the active
% dataset's state, on the tab PARENT. FitSegmentSec, FitSamples, LineHz and the Suggest_*
% rules have no control (gatherICASection keeps the config's values).
% Convergence tolerance (ICA.Tolerance) and Max iterations
% (ICA.MaxIterations) show the method's own while their Method's default is
% ticked (refreshICAPanel), with Keep a fit that did not converge
% (ICA.KeepUnconverged) under them; Fit on (ICA.Device) is live only for
% Picard. Fit high-pass (ICA.FitHighpassHz) and, under it, Fit low-pass
% (ICA.FitLowpassHz) filter the fit sample. The last two rows: Fit
% (ICA.Groups: all the channels together, or each shank on its own) and,
% under it, Distance taper (ICA.TaperUm).
ig = uigridlayout(parent, [4 1]);
ig.RowHeight   = {'fit', 30, 0, 'fit'};   % the settings' row (3): no room while ICA is off (refreshICAPanel)
ig.ColumnWidth = {'1x'};
ig.RowSpacing  = 6;
ig.Scrollable  = "on";

obj.ICAEnableCheckBox = uicheckbox(ig, "Text", "Enable ICA denoising", "FontWeight", "bold", "Value", false, ...
    "Tooltip", "ICA denoising: an independent component analysis (ICA) model is fitted once per recording, on a " + ...
    "sample of it, and kept in <Name>_ica.mat; the components chosen are then removed from every read of the " + ...
    "recording, at ICA's place in the Denoise order (by default after the line noise and before the local and " + ...
    "the common reference; the model is fitted on the recording as the steps before it leave it, without the " + ...
    "artifact periods: the manual ones, and the detected ones when Detection comes before ICA): artifact detection " + ...
    "when it comes after ICA, the sorting .bin, spike " + ...
    "detection, the signals ticked for it on the Signals tab and Visualize's ""As the pipeline"". Which components are " + ...
    "removed is each dataset's own, kept in its manifest (ICA components...). Off by default: the recording is read " + ...
    "as stored." + newline + "Script name: ICA.Enabled", ...
    "ValueChangedFcn", changed);
place(obj.ICAEnableCheckBox, 1, 1);
% the active dataset's components, then the ticked datasets' fits
ag = uigridlayout(ig, [1 3]);
place(ag, 2, 1);
ag.Padding = [0 0 0 0]; ag.ColumnSpacing = 6;
ag.ColumnWidth = {150, 150, '1x'};
obj.ICAComponentsButton = uibutton(ag, "Text", "ICA components...", "Icon", buttonIcon("components"), "Enable", "off", ...
    "Tooltip", "Review the active dataset's components (the model is fitted first if it is not yet: this can take " + ...
    "minutes): their measures, their weights on the probe, their time course and spectrum, and the recording " + ...
    "before and after; tick the ones to remove and Save, in its manifest.", ...
    "ButtonPushedFcn", @(~, ~) obj.onICAComponents());
obj.ICAFitTickedButton = uibutton(ag, "Text", "Fit ticked", "Icon", buttonIcon("run"), "Enable", "off", ...
    "Tooltip", "Fit the ICA model of every ticked dataset (Project tab) now, one after another, and keep each in " + ...
    "<Name>_ica.mat; a model already kept for these settings is only read back. Start it over a batch (it can " + ...
    "take minutes a dataset) and leave it: ICA components... then opens on each of them at once, with no fit " + ...
    "between datasets. Under ""Automatically"", the rules also pick the components of each dataset never reviewed.", ...
    "ButtonPushedFcn", @(~, ~) obj.onICAFitTicked());

% the settings: two label / field pairs a row
sg = uigridlayout(ig, [7 5]);
sg.Layout.Row = 3; sg.Layout.Column = 1;
sg.Visible = "off";
sg.Padding = [0 0 0 0]; sg.RowSpacing = 4; sg.ColumnSpacing = 6;
sg.RowHeight = {22, 22, 22, 74, 22, 22, 48};   % row 4: the tolerance, the iteration limit and keeping a fit that did not converge, three rows of their own grid; row 7: Fit and Distance taper, two
sg.ColumnWidth = {'fit', 40, 'fit', 'fit', '1x'};
place(uilabel(sg, "Text", "Method:"), 1, 1);
obj.ICAMethodDropDown = uidropdown(sg, ...
    "Items", {'Picard (maximum likelihood)', 'RICA (MATLAB)'}, "ItemsData", {'picard', 'rica'}, "Value", 'picard', ...
    "Enable", "off", ...
    "Tooltip", "Picard (default; Ablin, Cardoso & Gramfort 2018): maximum-likelihood ICA (the Infomax objective), " + ...
        "from the Picard package (github.com/pierreablin/picard), which comes with this repository. RICA: reconstruction ICA " + ...
        "(rica) of the Statistics and Machine Learning Toolbox, nothing to install. Another method fits another " + ...
        "model, and its components are picked again." + newline + "Script name: ICA.Method", ...
    "ValueChangedFcn", changed);
place(obj.ICAMethodDropDown, 1, [2 5]);

place(uilabel(sg, "Text", "Components:"), 2, 1);
obj.ICAComponentsField = uieditfield(sg, "numeric", "Value", 16, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "ValueDisplayFormat", "%d", "Enable", "off", ...
    "Tooltip", "How many components the model has, when Automatic is off (at most the channels fitted)." + ...
        newline + "Script name: ICA.NumComponents", ...
    "ValueChangedFcn", changed);
place(obj.ICAComponentsField, 2, 2);
obj.ICAComponentsAutoCheckBox = uicheckbox(sg, "Text", "Automatic", "Value", true, "Enable", "off", ...
    "Tooltip", "NumComponents = NaN (default): as many components as the rank of the fit sample (the channels " + ...
        "fitted, less any the data cannot tell apart). Untick to give a number." + newline + "Script name: ICA.NumComponents", ...
    "ValueChangedFcn", changed);
place(obj.ICAComponentsAutoCheckBox, 2, 3);
place(uilabel(sg, "Text", "Fit high-pass (Hz):", "HorizontalAlignment", "right"), 2, 4);
obj.ICAHighpassField = uieditfield(sg, "numeric", "Value", 1, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "Fit high-pass (default 1 Hz; 0 = none): zero-phase high-pass of the sample the model is fitted " + ...
        "on, so slow drifts do not steer the fit. The components are removed from the broadband read. With " + ...
        "a Fit low-pass, the sample is band-passed between the two. Another value fits another model, and its " + ...
        "components are picked again." + newline + "Script name: ICA.FitHighpassHz", ...
    "ValueChangedFcn", changed);
place(obj.ICAHighpassField, 2, 5);
place(uilabel(sg, "Text", "Fit low-pass (Hz):", "HorizontalAlignment", "right"), 3, 4);
obj.ICALowpassField = uieditfield(sg, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "Fit low-pass (default 0 = none): zero-phase low-pass of the sample the model is fitted on, " + ...
        "so the fit is steered by the slower activity only (LFP-band artifacts, movement, line noise) and " + ...
        "not by spikes. With a Fit high-pass, the sample is band-passed between the two, so it must be above " + ...
        "it, and below half the sample rate. The components are still removed from the broadband read. The " + ...
        "components' measures are taken on the filtered sample: below 6000 Hz it lowers their Spike band " + ...
        "(at 300 Hz or below, none looks like a neuron). Another value fits another model, and its components are " + ...
        "picked again." + newline + "Script name: ICA.FitLowpassHz", ...
    "ValueChangedFcn", changed);
place(obj.ICALowpassField, 3, 5);

tg = uigridlayout(sg, [3 4]);   % its own label column, as the rows below; one for both, so the fields line up
tg.Layout.Row = 4; tg.Layout.Column = [1 5];
tg.Padding = [0 0 0 0]; tg.ColumnSpacing = 6; tg.RowSpacing = 4;
tg.RowHeight = {22, 22, 22};
tg.ColumnWidth = {'fit', 70, 'fit', '1x'};
place(uilabel(tg, "Text", "Convergence tolerance:"), 1, 1);
obj.ICAToleranceField = uieditfield(tg, "numeric", "Value", 1e-7, "Limits", [0 Inf], ...
    "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.3g", "Enable", "off", ...
    "Tooltip", "The fit stops once its convergence measure is below this: for Picard the largest entry of its " + ...
        "projected gradient (default 1e-7), for RICA its gradient tolerance (default 1e-6). When a fit ends with " + ...
        """did not converge"", raise it ten times at a time (Picard: 1e-6, then 1e-5); a smaller value fits more " + ...
        "closely and takes longer. Another value fits another model, and its components are picked again; the " + ...
        "method's own, typed in, is the default and keeps the model." + ...
        newline + "Script name: ICA.Tolerance", ...
    "ValueChangedFcn", changed);
place(obj.ICAToleranceField, 1, 2);
obj.ICAToleranceDefaultCheckBox = uicheckbox(tg, "Text", "Method's default", "Value", true, "Enable", "off", ...
    "Tooltip", "Tolerance = NaN (default): the method's own, 1e-7 for Picard, 1e-6 for RICA (shown in the " + ...
        "field). Untick to give a value." + newline + "Script name: ICA.Tolerance", ...
    "ValueChangedFcn", changed);
place(obj.ICAToleranceDefaultCheckBox, 1, 3);
place(uilabel(tg, "Text", "Max iterations:"), 2, 1);
obj.ICAMaxIterField = uieditfield(tg, "numeric", "Value", 500, "Limits", [1 Inf], ...
    "RoundFractionalValues", "on", "ValueDisplayFormat", "%d", "Enable", "off", ...
    "Tooltip", "The most iterations the fit may take before it gives up with ""did not converge"": Picard 500 " + ...
        "by default, RICA 1000 (for each of its fits). When a fit ends with ""did not converge"", raise it " + ...
        "(2000, say), or raise the convergence tolerance. A fit stops where it converges, so this changes no " + ...
        "model that converged: the models already fitted are kept, and a slow fit only runs longer. A model " + ...
        "kept though it did not converge (below) is fitted again when this changes." + ...
        newline + "Script name: ICA.MaxIterations", ...
    "ValueChangedFcn", changed);
place(obj.ICAMaxIterField, 2, 2);
obj.ICAMaxIterDefaultCheckBox = uicheckbox(tg, "Text", "Method's default", "Value", true, "Enable", "off", ...
    "Tooltip", "MaxIterations = NaN (default): the method's own, 500 for Picard, 1000 for RICA (shown in the " + ...
        "field). Untick to give a number." + newline + "Script name: ICA.MaxIterations", ...
    "ValueChangedFcn", changed);
place(obj.ICAMaxIterDefaultCheckBox, 2, 3);
obj.ICAKeepUnconvergedCheckBox = uicheckbox(tg, "Text", "Keep a fit that did not converge", "Value", false, ...
    "Enable", "off", ...
    "Tooltip", "Off (default): a fit that reaches Max iterations without converging fails, and nothing is " + ...
        "kept. On: its components are kept as the fit left them, with a warning, and can be reviewed and " + ...
        "removed as any others; the ICA components window says the fit did not converge. They may not be " + ...
        "fully separated (one source split over two components, or two mixed in one), so check them before " + ...
        "removing any. Such a model is fitted again when Max iterations changes or this is unticked. A model " + ...
        "that converged is the same either way." + newline + "Script name: ICA.KeepUnconverged", ...
    "ValueChangedFcn", changed);
place(obj.ICAKeepUnconvergedCheckBox, 3, [1 4]);

dg = uigridlayout(sg, [1 3]);   % its own label column, as the rows around it
dg.Layout.Row = 5; dg.Layout.Column = [1 5];
dg.Padding = [0 0 0 0]; dg.ColumnSpacing = 6;
dg.ColumnWidth = {'fit', 210, '1x'};
uilabel(dg, "Text", "Fit on:");
obj.ICADeviceDropDown = uidropdown(dg, ...
    "Items", {'CPU', 'GPU (NVIDIA graphics card)'}, "ItemsData", {'cpu', 'gpu'}, "Value", 'cpu', ...
    "Enable", "off", ...
    "Tooltip", "Where the Picard fit runs. CPU (default): the computer's processor. GPU: its NVIDIA graphics " + ...
        "card, through the Parallel Computing Toolbox, many times faster (a fit of minutes takes seconds). " + ...
        "Where MATLAB finds no GPU it can use, the fit runs on the CPU and a warning says so. RICA always fits " + ...
        "on the CPU, so this is off for it. Changing it keeps the models already fitted: the CPU and the GPU " + ...
        "fit the same model, to rounding." + newline + "Script name: ICA.Device", ...
    "ValueChangedFcn", changed);

pg = uigridlayout(sg, [1 2]);   % its own label column: the long label would widen the rows above
pg.Layout.Row = 6; pg.Layout.Column = [1 5];
pg.Padding = [0 0 0 0]; pg.ColumnSpacing = 6;
pg.ColumnWidth = {'fit', '1x'};
uilabel(pg, "Text", "Components picked:");
obj.ICASelectionDropDown = uidropdown(pg, ...
    "Items", {'By hand (a run stops until reviewed)', 'Automatically (suggestion rules)'}, ...
    "ItemsData", {'manual', 'auto'}, "Value", 'manual', "Enable", "off", ...
    "Tooltip", "By hand (default): a run stops on a dataset whose components were never reviewed; open " + ...
        "ICA components..., tick the ones to remove and Save. Automatically: a dataset never reviewed takes the " + ...
        "components the suggestion rules pick (broad, common-reference-like components and line noise; the " + ...
        "config's ICA.Suggest_* thresholds), saved in its manifest; a choice made by hand is kept. A model " + ...
        "fitted again (other settings or channels) voids the choice." + newline + "Script name: ICA.Selection", ...
    "ValueChangedFcn", changed);

% the channels fitted together, and under that how far from its peak a component is taken out
wg = uigridlayout(sg, [2 4]);   % its own label column, as the rows above; one for both, so the fields line up
wg.Layout.Row = 7; wg.Layout.Column = [1 5];
wg.Padding = [0 0 0 0]; wg.ColumnSpacing = 6; wg.RowSpacing = 4;
wg.RowHeight = {22, 22};
wg.ColumnWidth = {'fit', 60, 124, '1x'};   % the dropdown spans the middle two: 190 wide
place(uilabel(wg, "Text", "Fit:"), 1, 1);
obj.ICAGroupsDropDown = uidropdown(wg, ...
    "Items", {'All channels together', 'Each shank on its own'}, "ItemsData", {'all', 'shank'}, ...
    "Value", 'all', "Enable", "off", ...
    "Tooltip", "All channels together (default): one model over every channel fitted. Each shank on its own: " + ...
        "a model per shank of the dataset's probe (its own probe, else the default probe; the shanks are the " + ...
        "probe's kcoords), so a component is made from, and removed from, one shank only, and an artifact on " + ...
        "one shank cannot leak into the others. The components of all the shanks are listed together, with " + ...
        "their shank; Components is then per shank. Channels off the probe are fitted together, as one more " + ...
        "group; without a probe, or with one shank, all together. Another choice fits another model, and its " + ...
        "components are picked again." + newline + "Script name: ICA.Groups", ...
    "ValueChangedFcn", changed);
place(obj.ICAGroupsDropDown, 1, [2 3]);
place(uilabel(wg, "Text", "Distance taper (µm):"), 2, 1);
obj.ICATaperField = uieditfield(wg, "numeric", "Value", 0, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.10g", "Enable", "off", ...
    "Tooltip", "0 (default) = no taper: each removed component is taken out of every channel in full, as " + ...
        "fitted. A distance in micrometers: each removed component is taken out in full at the site where it " + ...
        "is largest, and less with distance from there (a Gaussian of this width: 61% at this distance, 14% " + ...
        "at twice it, 1% at three times), so its removal stays local. It applies to every removed component: " + ...
        "a broad one (the common reference, line noise) is then left partly in place far from its peak, so " + ...
        "keep the taper off, or wider than the probe, when you remove such components. Channels off the probe " + ...
        "lose the full share. Changing it keeps the model and the components picked." + ...
        newline + "Script name: ICA.TaperUm", ...
    "ValueChangedFcn", changed);
place(obj.ICATaperField, 2, 2);
place(uilabel(wg, "Text", "0 = off", "FontColor", [0.4 0.4 0.4]), 2, 3);

obj.ICAStatusLabel = uilabel(ig, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
place(obj.ICAStatusLabel, 4, 1);
end


function buildReferencePanel(obj, parent, changed)
% The reference: the local reference first (whether it is on, the
% config's Reference.Local; the active dataset's map, its manifest, set in
% LocalReferenceDialog), then the common reference: its mode and noise
% bounds (the config's Reference section) and the active dataset's
% channels left out of it (manifest), on the tab PARENT.
% refreshReferencePanel fills the dataset part.
rg = uigridlayout(parent, [8 2]);
rg.RowHeight   = {'fit', 30, 'fit', 'fit', 'fit', 'fit', 30, 'fit'};
rg.ColumnWidth = {'fit', '1x'};
rg.RowSpacing  = 6;
rg.Scrollable  = "on";

note = uilabel(rg, "WordWrap", "on", "FontColor", [0.4 0.4 0.4], "Text", ...
    "Subtracted once from every read of the recording: artifact detection, the sorting .bin, " + ...
    "spike detection, the signals ticked on the Signals tab and Visualize's ""As the pipeline"".");
note.Layout.Row = 1; note.Layout.Column = [1 2];

% the local reference, first: its box with Local reference... beside it,
% and under them Give new datasets their probe's default, on a row of its
% own (the tab is too narrow for the three side by side)
lg = uigridlayout(rg, [1 2]);
lg.Layout.Row = 2; lg.Layout.Column = [1 2];
lg.Padding = [0 0 0 0]; lg.ColumnSpacing = 12;
lg.ColumnWidth = {'1x', 'fit'};
obj.ArtRefLocalCheckBox = uicheckbox(lg, "Text", "Local reference first", "Value", false, ...
    "Tooltip", "Local reference: before the common reference below, subtract from every channel of a shank " + ...
    "(or of the whole probe) one reference channel of that dataset, as recorded, sample by sample. Each " + ...
    "dataset's reference channels are set with Local reference... and saved in its manifest; a run stops " + ...
    "while a shank on the probe has none, or a reference is excluded or bad. A reference on its own shank " + ...
    "becomes zeros and is left out of every step. The common reference (if any) is then taken over the " + ...
    "locally referenced channels." + newline + "Script name: Reference.Local", ...
    "ValueChangedFcn", changed);
obj.ArtRefLocalButton = uibutton(lg, "Text", "Local reference...", "Icon", buttonIcon("neighbors"), ...
    "Tooltip", "Pick the active dataset's reference channel for each shank, or one for the whole probe, by " + ...
    "clicking its probe map.", ...
    "ButtonPushedFcn", @(~,~) obj.onLocalReference());
obj.ArtRefLocalAutoCheckBox = uicheckbox(rg, "Text", "Give new datasets their probe's default", "Value", false, ...
    "Tooltip", "A dataset without a local reference of its own takes the default of its probe, on its own " + ...
    "channels, and keeps it in its manifest: on Scan, and when a run starts. A dataset's own map is never " + ...
    "replaced. Make a probe's default in Local reference... with Save and use for new datasets." + newline + ...
    "Script names: Reference.LocalAutoAssign, Reference.LocalDefaultProbes, Reference.LocalDefaultMaps", ...
    "ValueChangedFcn", changed);
obj.ArtRefLocalAutoCheckBox.Layout.Row = 3; obj.ArtRefLocalAutoCheckBox.Layout.Column = [1 2];
obj.ArtRefLocalLabel = uilabel(rg, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.ArtRefLocalLabel.Layout.Row = 4; obj.ArtRefLocalLabel.Layout.Column = [1 2];

lab(rg, "Reference:", 5);
obj.ArtRefDropDown = uidropdown(rg, ...
    "Items", {'None (as recorded)', 'CAR: common average', 'CMR: common median'}, ...
    "ItemsData", {'none', 'car', 'cmr'}, "Value", 'none', ...
    "Tooltip", "Common reference: subtract, sample by sample, the mean (CAR) or median (CMR) of the good " + ...
    "channels from every channel, once, as each step reads the recording: artifact detection, the sorting " + ...
    ".bin (the sorter's own common reference, such as Kilosort4's do_CAR, is then kept out), spike detection, the derived signals " + ...
    "ticked on the Signals tab (MUA and SPIKE by default, not the LFP), and the Visualize tab's " + ...
    """As the pipeline"" view. CMR is not dragged along by a large spike or artifact on a few channels." + newline + "Script name: Reference.Mode", ...
    "ValueChangedFcn", changed);
obj.ArtRefDropDown.Layout.Row = 5; obj.ArtRefDropDown.Layout.Column = 2;

lab(rg, "Good noise (x median):", 6);
bg = uigridlayout(rg, [1 3]);
bg.Layout.Row = 6; bg.Layout.Column = 2;
bg.Padding = [0 0 0 0]; bg.ColumnSpacing = 6;
bg.ColumnWidth = {'1x', 'fit', '1x'};
tip = "Reference.BadLow / BadHigh: a channel whose noise floor lies outside this band, relative to the " + ...
    "median across channels, is suggested to stay out of the reference, and is a bad channel while Leave out " + ...
    "bad channels is ticked (Ludwig et al. 2009: 0.3 to 2; broken sites run 3-6x).";
obj.ArtRefLowField = uieditfield(bg, "numeric", "Value", 0.3, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.3g", "Tooltip", tip, "ValueChangedFcn", changed);
uilabel(bg, "Text", "to");
obj.ArtRefHighField = uieditfield(bg, "numeric", "Value", 2, "Limits", [0 Inf], ...
    "ValueDisplayFormat", "%.3g", "Tooltip", tip, "ValueChangedFcn", changed);

lab(rg, "Left out:", 7);
xg = uigridlayout(rg, [1 2]);
xg.Layout.Row = 7; xg.Layout.Column = 2;
xg.Padding = [0 0 0 0]; xg.ColumnSpacing = 6;
xg.ColumnWidth = {'1x', 'fit'};
obj.ArtRefExcludeField = uieditfield(xg, "text", "Value", "", "Placeholder", "none", ...
    "Tooltip", "The active dataset's channels left out of the reference (1-based, e.g. ""3,7,12-14""); " + ...
    "they are still referenced. Channels excluded on the Probe tab are left out as well. Saved in its manifest.", ...
    "ValueChangedFcn", @(~,~) obj.onReferenceExcludeEdited());
obj.ArtRefSuggestButton = uibutton(xg, "Text", "Suggest", "Icon", buttonIcon("suggest"), ...   % as the Bad channels tab's
    "Tooltip", "Measure each channel's noise floor on a sample of the recording and leave out the channels " + ...
    "outside the band above.", ...
    "ButtonPushedFcn", @(~,~) obj.onSuggestReferenceExclude());

obj.ArtRefStatusLabel = uilabel(rg, "Text", "", "FontColor", [0.4 0.4 0.4], "WordWrap", "on");
obj.ArtRefStatusLabel.Layout.Row = 8; obj.ArtRefStatusLabel.Layout.Column = [1 2];
end


function tab = settingsTab(obj, title, tag, tip)
% A tab of the left column's settings (ArtSettingsTabs), titled TITLE,
% tagged TAG (syncArtSettingsTabs finds the config issues it shows by its
% tag) and described by TIP. Its UserData keeps the plain title and
% description, and the config's state on the tab, for syncArtSettingsTabs
% to add a sign and the reasons to.
tab = uitab(obj.ArtSettingsTabs, "Title", title, "Tag", tag, "Tooltip", tip);
tab.UserData = struct('title', string(title), 'tip', string(tip), 'state', "ok", 'reasons', strings(1, 0));
end


function place(c, row, col)
% Put control C at ROW, COL of its grid.
c.Layout.Row = row;
c.Layout.Column = col;
end


function lab(parent, txt, row)
l = uilabel(parent, "Text", txt);
l.Layout.Row = row;
l.Layout.Column = 1;
end
