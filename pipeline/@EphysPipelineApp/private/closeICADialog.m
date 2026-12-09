function closed = closeICADialog(obj, opts)
%closeICADialog  Close the ICA components window, and put the Artifacts plot back on the dataset's saved choice.
%   CLOSED = closeICADialog(OBJ) deletes OBJ.ICADialog (unsaved ticks are
%   dropped, as Cancel drops them). Deleting the window skips its own
%   close, so its OnChange (refreshArtifactICA) is not called; it is
%   called here instead when the window was open on the active dataset,
%   so the plot stops drawing the window's ticks as taken out (and
%   Measure stops scoring them). CLOSED is true when a window that was
%   open was closed. Save and Cancel close the window but leave the
%   ICAComponentsDialog object valid (OBJ.ICADialog still holds it): that
%   object is deleted too, with CLOSED false, so the callers do not say
%   that a window was closed when none was open.
%
%   closeICADialog(OBJ, Stale=true) closes it only when its model is no
%   longer its dataset's (the dataset's ICAState has another key, or none:
%   Fit ticked, or Detect / Preview, Visualize or the Spikes preview after
%   an ICA setting changed, fitted it again), so that ticking and Save
%   cannot keep component numbers of a model the dataset no longer has.
%   With its window already closed (Save, Cancel) and its model still the
%   dataset's, the object is left as it is.
%
%   Used by onICAComponents, applyConfig, onICAFitTicked,
%   onDetectArtifacts, onPlotVisualization and onSpikesPreview.
%   selectDataset and onClose delete the window
%   themselves: the plot is cleared with the dataset, or the app closes.
%
%   See also ICAComponentsDialog, onICAComponents, refreshArtifactICA, icaDialogOn.
arguments
    obj (1,1) EphysPipelineApp
    opts.Stale (1,1) logical = false
end
closed = false;
dlg = obj.ICADialog;
if isempty(dlg) || ~isvalid(dlg)
    return
end
d = obj.ICADialogDataset;
if opts.Stale && ~isempty(d) && isvalid(d) && sameKey(d.ICAState, dlg.State)
    return
end
cur = obj.currentDataset();
wasOpen = dlg.isOpen();   % false once Save or Cancel closed it: the object outlives its window
followed = wasOpen && ~isempty(d) && isvalid(d) && ~isempty(cur) && cur == d;
delete(dlg);
closed = wasOpen;
if followed
    try
        obj.refreshArtifactICA();   % the plot: the dataset's saved choice again
    catch ME
        obj.setStatus("The Artifacts plot could not go back to the saved ICA choice: " + string(ME.message));
    end
end
end


function tf = sameKey(a, b)
%sameKey  A and B are ICA states with the same key.
tf = keyOf(a) ~= "" && keyOf(a) == keyOf(b);
end


function k = keyOf(st)
%keyOf  ST's key as one string ("" when it has none).
k = "";
if isstruct(st) && isfield(st, 'key') && ~isempty(st.key)
    k = string(st.key);
    k = k(1);
end
end
