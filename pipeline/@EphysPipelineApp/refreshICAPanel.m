function refreshICAPanel(obj)
%refreshICAPanel  The Artifacts tab's ICA settings tab for the active dataset.
%   Every control but Enable ICA denoising is live only while it is ticked,
%   and the settings are shown only then (they take no room while ICA is
%   off); the Components number only while Automatic is unticked, the
%   Convergence tolerance only while Method's default is unticked (ticked,
%   it shows the method's own, icaFit's (icaSolverDefaults): 1e-7 for
%   Picard, 1e-6 for RICA), Max iterations likewise (its method's own: 500
%   for Picard, 1000 for RICA), Keep a fit that did not converge, Fit and
%   Distance taper whenever ICA is on,
%   Fit on only for Picard (RICA always fits on the CPU; the value is kept);
%   ICA components... only with a dataset, Fit ticked only with a scanned
%   project. The line below says the active
%   dataset's state, from its properties and files only, never fitting
%   (the fit can take minutes): whether a model was fitted (ICAState, or
%   <Name>_ica.mat), how many components it has (and, for a model held,
%   whether it was kept though its fit did not converge,
%   ICA.KeepUnconverged) and which are removed, set
%   by hand or suggested by the rules, and, in red, what a run would stop
%   on (icaReviewProblems). The Signals tab's ICA ticks follow Enable
%   (syncConvertEnableStates).
%
%   Called from refreshReferencePanel, so wherever the reference panel is
%   refreshed (a dataset chosen, a config applied, a control changed, a
%   run ended), and from applyICASection. On its way out it signs the
%   settings tabs again (syncArtSettingsTabs): the line in red signs the
%   ICA tab, which may not be shown.
%
%   See also buildArtifactsTab, gatherICASection, applyICASection, onICAComponents.
if isempty(obj.ICAEnableCheckBox) || ~isvalid(obj.ICAEnableCheckBox); return; end
signTab = onCleanup(@() obj.syncArtSettingsTabs());   %#ok<NASGU> the status line in red signs the ICA tab
onOff = @(tf) matlab.lang.OnOffSwitchState(logical(tf));
on = logical(obj.ICAEnableCheckBox.Value);
set([obj.ICAMethodDropDown, obj.ICAComponentsAutoCheckBox, obj.ICAHighpassField, obj.ICALowpassField, ...
    obj.ICAToleranceDefaultCheckBox, obj.ICAMaxIterDefaultCheckBox, obj.ICAKeepUnconvergedCheckBox, ...
    obj.ICASelectionDropDown, obj.ICAGroupsDropDown, obj.ICATaperField], 'Enable', onOff(on));
obj.ICAComponentsField.Enable = onOff(on && ~obj.ICAComponentsAutoCheckBox.Value);
obj.ICAToleranceField.Enable = onOff(on && ~obj.ICAToleranceDefaultCheckBox.Value);
obj.ICAMaxIterField.Enable = onOff(on && ~obj.ICAMaxIterDefaultCheckBox.Value);
isRica = string(obj.ICAMethodDropDown.Value) == "rica";
obj.ICADeviceDropDown.Enable = onOff(on && ~isRica);
def = icaSolverDefaults(string(obj.ICAMethodDropDown.Value));   % the method's own, as icaFit runs it
if obj.ICAToleranceDefaultCheckBox.Value
    obj.ICAToleranceField.Value = def.Tolerance;
end
if obj.ICAMaxIterDefaultCheckBox.Value
    obj.ICAMaxIterField.Value = def.MaxIterations;
end
sg = obj.ICAMethodDropDown.Parent;   % the settings' grid takes no room while ICA is off
sg.Visible = onOff(on);
sg.Parent.RowHeight{sg.Layout.Row} = 0;
if on
    sg.Parent.RowHeight{sg.Layout.Row} = 'fit';
end
obj.syncConvertEnableStates();

d = obj.currentDataset();
obj.ICAComponentsButton.Enable = onOff(on && ~isempty(d));
obj.ICAFitTickedButton.Enable = onOff(on && ~isempty(obj.Project) && obj.Project.NumDatasets > 0);
L = obj.ICAStatusLabel;
L.FontColor = [0.4 0.4 0.4];
if ~on
    L.Text = "Off: no ICA components are taken out of the reads.";
    return
end
if isempty(d)
    L.Text = "";
    return
end

% the model: held, or in its file (not read: the count is in the model)
st = d.ICAState;
nComp = NaN;
unconverged = false;
if isstruct(st) && isfield(st, 'nComponents')
    nComp = st.nComponents;
    unconverged = isfield(st, 'converged') && ~isempty(st.converged) && ~logical(st.converged(1));
end
inFile = false;
if isnan(nComp)
    try
        inFile = isfile(fullfile(d.outputFolder(), d.Name + "_ica.mat"));
    catch
    end
end
selection = string(obj.ICASelectionDropDown.Value);
switch d.ICARemoveSource
    case "manual",    how = "set by hand";
    case "suggested", how = "suggested by the rules";
    otherwise,        how = "";
end
if how == "" && ~isempty(d.ICARemove)
    how = "set by hand";   % set without a source (a script): the first read marks it "manual" (prepareICA)
end
if ~isnan(nComp)
    txt = sprintf("%s: %d components", d.Name, nComp);
    if isfield(st, 'groups') && numel(st.groups) > 1   % fitted shank by shank (ICA.Groups "shank")
        txt = txt + sprintf(" (%d shanks, each fitted on its own)", nnz(~isnan(st.groups)));
    end
    if unconverged
        txt = txt + " (kept though the fit did not converge)";
    end
elseif inFile
    txt = d.Name + ": model fitted (kept in " + d.Name + "_ica.mat)";
else
    txt = d.Name + ": not fitted yet (fitted on the first read, by ICA components..., or for every ticked dataset by Fit ticked)";
end
if how == "" && d.ICAModelKey ~= ""   % a hand-made choice a refit voided ("waiting": no suggestion replaces it)
    txt = txt + "; none removed (the choice made by hand was voided by a new fit).";
elseif how == "" && selection == "auto"
    txt = txt + "; the suggestion rules pick the components on the first read.";
elseif how == ""
    txt = txt + ".";
elseif isempty(d.ICARemove) && d.ICARemoveSource == "manual"
    txt = txt + ", none removed (reviewed).";
elseif isempty(d.ICARemove)
    txt = txt + ", none removed (" + how + ").";
else
    txt = txt + sprintf(", %d removed (%s): %s.", numel(d.ICARemove), how, ...
        EphysDataset.formatChannelList(d.ICARemove));
end
p = icaReviewProblems(d, selection);
if ~isempty(p)
    txt = txt + " A run would stop: " + strjoin(p, " ");
    L.FontColor = [0.75 0.1 0.1];
end
L.Text = txt;
end
