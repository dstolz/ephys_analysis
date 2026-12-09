function onTrialsApproveNext(obj)
%onTrialsApproveNext  Approve the shown pairing, then load the next one to review.
%   Approves as Approve pairing does (onTrialsApprove), then makes active
%   the next dataset in the Dataset box (the ticked datasets, or every
%   dataset when none is ticked: selectedDatasetIndices) that has a trial
%   source and no approved pairing (the box marks it ○: datasetPickerItems),
%   and loads it (onTrialsLoad). The search starts after the approved
%   dataset and wraps around to the first (datasetsAfter), as the box's
%   Next ○ does. When no dataset is left to review, the approved one stays
%   shown and the status bar says so.
if ~obj.onTrialsApprove("approved"); return; end
done = obj.currentDataset().Name;
cur = obj.SelectedDatasetIdx;
next = toReview(obj, cur);
if isempty(next)
    obj.setStatus("Trials: approved " + done + ". No other dataset in the Dataset box has a pairing to review.", "");
    return
end
obj.selectDataset(next(1));
obj.setStatus("", "");
obj.onTrialsLoad("recorded");   % its status, if any: a count mismatch, an automatic approval, a read error
said = string(obj.StatusBar.Text);
msg = sprintf("Trials: approved %s; loaded %s (%d more to review after it).", ...
    done, obj.currentDataset().Name, numel(next) - 1);
if said ~= ""
    msg = msg + " " + erase(said, textBoundary("start") + "Trials: ");
end
obj.setStatus(msg, obj.StatusHint.Text);
end


function idx = toReview(obj, cur)
%toReview  The datasets in the Dataset box, after CUR and wrapping around,
%   that have a trial source and no approved pairing.
list = datasetsAfter(obj.selectedDatasetIndices(), cur);
[~, states] = datasetPickerItems(obj, "trials", list);
idx = list(states == "todo");
end
