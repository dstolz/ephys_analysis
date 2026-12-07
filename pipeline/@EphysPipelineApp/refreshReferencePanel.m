function refreshReferencePanel(obj)
%refreshReferencePanel  The Artifacts tab's Reference settings tab for the
%   active dataset: its channels left out of the reference, where they came
%   from, and how many channels the reference is taken over. The bounds and
%   the Left out field are live only while a reference is chosen, the
%   weighted CAR's options only while it is (Q while Automatic Q is off),
%   and shown only then. The bad-channels tab too: the active
%   dataset's bad channels and where they came from; the bounds stay live
%   while Leave out bad channels is ticked, since they suggest those. The
%   local reference line: the active dataset's map in words and, while
%   Local reference first is ticked, what a run would stop on
%   (EphysDataset.localReferenceProblems, on the probe the steps resolve).
%   With Give new datasets their probe's default ticked, a dataset without
%   a map is shown and checked with the one its probe's default gives it
%   (EphysPipeline.localReferenceDefault). A line in red signs its
%   settings tab too (syncArtSettingsTabs), as the tab may not be shown.
%   The ICA tab is refreshed here too (refreshICAPanel).
%
%   See also buildArtifactsTab, onSuggestReferenceExclude, onReferenceExcludeEdited,
%   onSuggestBadChannels, onBadChannelsEdited, onLocalReference, refreshICAPanel,
%   syncArtSettingsTabs.

if isempty(obj.ArtRefExcludeField) || ~isvalid(obj.ArtRefExcludeField); return; end
refreshBadChannels(obj);
obj.refreshICAPanel();   % the ICA tab too
on = string(obj.ArtRefDropDown.Value) ~= "none";
bounds = on || logical(obj.ArtBadCheckBox.Value);
obj.ArtRefLowField.Enable  = matlab.lang.OnOffSwitchState(bounds);
obj.ArtRefHighField.Enable = matlab.lang.OnOffSwitchState(bounds);
wcar = string(obj.ArtRefDropDown.Value) == "wcar";
set([obj.ArtRefWCAREstimateDropDown, obj.ArtRefWCAROrderField, obj.ArtRefWCARAlphaField, ...
    obj.ArtRefWCARDriftField, obj.ArtRefWCARHighpassField, obj.ArtRefWCARQAutoCheckBox], ...
    'Enable', matlab.lang.OnOffSwitchState(wcar));
obj.ArtRefWCARQField.Enable = matlab.lang.OnOffSwitchState(wcar && ~obj.ArtRefWCARQAutoCheckBox.Value);
wg = obj.ArtRefWCAROrderField.Parent;   % their grid takes no room for the other references
wg.Visible = matlab.lang.OnOffSwitchState(wcar);
wg.Parent.RowHeight{wg.Layout.Row} = 0;
if wcar
    wg.Parent.RowHeight{wg.Layout.Row} = 'fit';
end

d = obj.currentDataset();
hasData = ~isempty(d);
refreshLocal(obj, d);
obj.syncArtSettingsTabs();   % a red line (what a run would stop on) signs its settings tab
obj.ArtRefExcludeField.Enable  = matlab.lang.OnOffSwitchState(on && hasData);
obj.ArtRefSuggestButton.Enable = matlab.lang.OnOffSwitchState(on && hasData);
if ~hasData
    obj.ArtRefExcludeField.Value = "";
    obj.ArtRefStatusLabel.Text = "";
    return
end

obj.ArtRefExcludeField.Value = EphysDataset.formatChannelList(d.ReferenceExclude);
if ~on && logical(obj.ArtRefLocalCheckBox.Value)
    obj.ArtRefStatusLabel.Text = "No common reference: only the local reference above is subtracted.";
    return
elseif ~on
    obj.ArtRefStatusLabel.Text = "Channels are read as recorded.";
    return
end
switch d.ReferenceExcludeSource
    case "suggested", src = "suggested";
    case "manual",    src = "set by hand";
    otherwise,        src = "not set yet: suggested on the first run or preview";
end
txt = sprintf("%s: %s.", d.Name, src);
if ~isnan(d.NumChannels)
    txt = txt + sprintf(" Reference over %d of %d channels", numel(d.referenceChannels()), d.NumChannels);
    if ~isempty(d.excludedChannels())
        txt = txt + sprintf(" (Probe-tab exclusions and bad channels %s left out too)", ...
            EphysDataset.formatChannelList(d.excludedChannels()));
    end
    txt = txt + ".";
end
if string(obj.ArtRefDropDown.Value) == "wcar"
    txt = txt + " Weighted CAR: its state is worked out on the first read of the recording " + ...
        "(once; kept in " + d.Name + "_wcar.mat).";
end
obj.ArtRefStatusLabel.Text = txt;
end


function refreshLocal(obj, d)
% The local reference line for the active dataset D ([] = none).
obj.ArtRefLocalButton.Enable = matlab.lang.OnOffSwitchState(~isempty(d));
L = obj.ArtRefLocalLabel;
L.FontColor = [0.4 0.4 0.4];
if isempty(d)
    L.Text = "";
    return
end
local = logical(obj.ArtRefLocalCheckBox.Value);
M = d.LocalReferenceMap;
pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
check = M;   % the map a run would use: its own, else (Give new datasets ...) its probe's default
byDefault = false;
if isempty(M) && logical(obj.ArtRefLocalAutoCheckBox.Value)
    [check, ~, why, byDefault] = EphysPipeline.localReferenceDefault(d, obj.Config.Probe, obj.Config.Reference);
end
if byDefault && ~isempty(check)
    [~, nm, ext] = fileparts(pf);
    txt = d.Name + ": no local reference of its own; it takes the default of probe " + string(nm) + string(ext) + ...
        " on the next Scan or run (" + ManifestText.localReference(EphysDataset.localReferenceRecord(check)) + ").";
elseif byDefault
    txt = d.Name + ": no local reference assigned, and its probe's default cannot be given: " + why + ".";
elseif isempty(M)
    txt = d.Name + ": no local reference assigned.";
else
    txt = d.Name + ": " + ManifestText.localReference(EphysDataset.localReferenceRecord(M)) + ".";
    own = arrayfun(@(g) ismember(g.reference, g.channels), M);
    if any(own)
        txt = txt + " Channel(s) " + EphysDataset.formatChannelList([M(own).reference]) + ...
            ": a reference on its own shank, zeros and left out of every step.";
    end
end
if ~local
    if ~isempty(M); txt = txt + " Not used: Local reference first is off."; end
    L.Text = txt;
    return
end
try
    if byDefault && isempty(check)
        p = "No reference channel is assigned to any shank.";
    elseif byDefault
        p = d.localReferenceProblems(Map=check, ProbeFile=pf);
    else
        p = d.localReferenceProblems(ProbeFile=pf);
    end
catch ME
    p = "It cannot be checked: " + string(ME.message);
end
if ~isempty(p)
    txt = txt + " A run would stop: " + strjoin(p, " ");
    L.FontColor = [0.75 0.1 0.1];
end
L.Text = txt;
end


function refreshBadChannels(obj)
% The Bad channels tab for the active dataset.
on = logical(obj.ArtBadCheckBox.Value);
d = obj.currentDataset();
hasData = ~isempty(d);
obj.ArtBadField.Enable         = matlab.lang.OnOffSwitchState(hasData);
obj.ArtBadSuggestButton.Enable = matlab.lang.OnOffSwitchState(hasData);
obj.ArtBadTickedButton.Enable  = matlab.lang.OnOffSwitchState(hasData);
if ~hasData
    obj.ArtBadField.Value = "";
    obj.ArtBadStatusLabel.Text = "";
    return
end
obj.ArtBadField.Value = EphysDataset.formatChannelList(d.BadChannels);
switch d.BadChannelsSource
    case "suggested", src = "suggested";
    case "manual",    src = "set by hand";
    otherwise,        src = "not set yet: suggested on the first run or preview";
end
if on
    txt = sprintf("%s: %s; left out of every step.", d.Name, src);
else
    txt = sprintf("%s: %s; not used (tick the box to leave them out).", d.Name, src);
end
obj.ArtBadStatusLabel.Text = txt;
end
