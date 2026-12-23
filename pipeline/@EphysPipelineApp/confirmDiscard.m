function ok = confirmDiscard(obj)
%confirmDiscard  Ask Save / Discard / Cancel when the config has unsaved changes.
%   Returns true when it is fine to proceed (saved, discarded or clean).
%   While a text field does not parse (gatherConfig), the controls cannot be
%   compared with the saved config: an alert names the field and it is not
%   fine to proceed, so that no edit is lost unseen.
ok = true;
try
    cfg = obj.gatherConfig();
catch ME
    AppDialog.alert(obj.Fig, "A setting cannot be read, so your changes cannot be checked or saved:" + newline + ...
        string(ME.message) + newline + newline + "Correct that field, then try again. You can still discard your changes then.", ...
        "Unsaved changes", "Icon", "warning");
    ok = false;
    return
end
if isequaln(cfg.toStruct(), obj.SavedConfigStruct); return; end
sel = uiconfirm(obj.Fig, "The config """ + cfg.Name + """ has unsaved changes.", "Unsaved changes", ...
    "Options", {'Save', 'Discard', 'Cancel'}, "DefaultOption", 1, "CancelOption", 3);
switch sel
    case 'Save'
        ok = obj.onSaveConfig();
    case 'Discard'
        ok = true;
    otherwise
        ok = false;
end
end
