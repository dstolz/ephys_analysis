function tf = askStitch(obj, msg, title, button)
%askStitch  Ask on the app's window; true for BUTTON, false for Cancel (onStitchRecordings, onUnstitchRecording).
answer = uiconfirm(obj.Fig, msg, title, "Options", [button, "Cancel"], "DefaultOption", 1, "CancelOption", 2, "Icon", "question");
tf = string(answer) == button;
end
