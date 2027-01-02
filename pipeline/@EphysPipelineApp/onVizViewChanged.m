function onVizViewChanged(obj)
%onVizViewChanged  The viewer moved: show its view in the fields and the status line.
%   Called by obj.Viewer after every draw and every pan inside what is
%   drawn (EphysTraceViewer.ViewChangedFcn), and as the signal's envelope
%   is built (EnvelopeChangedFcn), so it only sets values.
%   The status line names the dataset, signal and time shown (and the
%   event onset the toolbar's arrows stepped to, while it is, and how far
%   the envelope's build is), or says the plot shows another dataset than
%   the active one (syncVizDataset). A recording shown "As the pipeline"
%   whose ICA components were not reviewed is said, in amber, to be NOT
%   ICA denoised (vizWithoutICA).
%
%   See also buildVisualizeTab, syncVizDataset.

v = obj.Viewer;
if isempty(v) || ~isvalid(v) || isempty(obj.VizStatusLabel) || ~isvalid(obj.VizStatusLabel); return; end
shown = obj.currentVizDataset();
active = obj.currentDataset();
if isempty(shown)
    obj.VizStatusLabel.Text = "Open this tab with a dataset active, or press Reload data.";
    obj.VizStatusLabel.FontColor = [0.4 0.4 0.4];
    return
end
obj.VizStartField.Value = v.TStart;
obj.VizDurField.Value = v.TWidth;
obj.VizSpacingField.Value = v.Spacing;
markSpectrumLane(obj, "visualize");   % the channel picked for the spectrum window,
obj.followSpectrum("visualize");      % which goes along when it follows this plot

if isempty(active) || shown ~= active
    txt = "The plot shows " + shown.Name + ".";
    if ~isempty(active)
        txt = txt + " " + active.Name + " loads when you open this tab (or press Reload data).";
    end
    obj.VizStatusLabel.Text = txt;
    obj.VizStatusLabel.FontColor = [0.75 0.4 0];
    return
end
what = "spikes";
if ~isempty(v.Source); what = v.Source.Name; end
txt = sprintf("%s | %s | %.4g - %.4g s of %.4g s", shown.Name, what, v.TStart, ...
    v.TStart + v.TWidth, v.TotalDuration);
J = v.EventJump;
if ~isempty(J) && J.tStart == v.TStart && J.width == v.TWidth
    txt = txt + sprintf(" | %s onset %d of %d at %.4f s", J.name, J.index, J.count, J.t);
end
R = v.LastRender;
if R.error ~= ""
    txt = txt + " | " + R.error;
elseif ~isempty(R.notes)
    txt = txt + " | " + strjoin(R.notes, "; ");
end
note = v.envelopeNote();
if note ~= ""
    txt = txt + " | " + note;
end
color = [0.4 0.4 0.4];
if vizWithoutICA(obj, shown, v.Source)   % "As the pipeline", but the components were not reviewed: no ICA taken out
    txt = txt + " | NOT ICA denoised: its ICA components were not reviewed (ICA components... on the Artifacts tab)";
    color = [0.75 0.4 0];
end
obj.VizStatusLabel.Text = txt;
obj.VizStatusLabel.FontColor = color;
end
