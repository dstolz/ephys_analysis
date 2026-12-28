function stitchRefused(obj, title, action, ME)
%stitchRefused  Say why the recordings were not stitched or unstitched (onStitchRecordings, onUnstitchRecording).
AppDialog.alert(obj.Fig, AppDialog.failure(action, "", string(ME.message)), title, "Icon", "error");
obj.setStatus(title + ": nothing was changed. " + string(ME.message), "");
end
