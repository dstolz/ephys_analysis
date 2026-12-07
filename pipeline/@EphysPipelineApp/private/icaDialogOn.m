function dlg = icaDialogOn(obj, d)
%icaDialogOn  The ICA components window open on dataset D, or [] when there is none.
%   DLG = icaDialogOn(OBJ, D) is OBJ.ICADialog while it is open
%   (ICAComponentsDialog.isOpen) and was opened on D (ICADialogDataset);
%   [] otherwise, or when D is empty. Its ticks (remove), the component it
%   shows (Selected) and its model (State) are what the Artifacts plot
%   draws while it is open.
%
%   See also onICAComponents, artICAModel, refreshArtifactICA.

dlg = [];
if isempty(d) || isempty(obj.ICADialog) || ~isvalid(obj.ICADialog) || ~obj.ICADialog.isOpen()
    return
end
if isempty(obj.ICADialogDataset) || ~isvalid(obj.ICADialogDataset) || obj.ICADialogDataset ~= d
    return
end
dlg = obj.ICADialog;
end
