function onCancelRun(obj)
%onCancelRun  Ask the running pipeline to stop at its next progress report.
%   The pipeline looks for the request each time it reports progress, also
%   while it works on a dataset: a dataset it stops in is left unfinished
%   (marked canceled). Work that reports no progress, such as a blocking
%   sort, finishes first.
if ~obj.RunActive || isempty(obj.Pipe); return; end
obj.Pipe.cancel();
obj.RunCancelButton.Enable = "off";
obj.ToolbarCancelTool.Enable = "off";
obj.RunStepLabel.Text = "Canceling: the dataset in progress may be left unfinished (marked canceled)...";
end
