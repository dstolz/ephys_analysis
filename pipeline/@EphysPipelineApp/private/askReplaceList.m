function askReplaceList(obj, d, field, old, new, useFcn)
%askReplaceList  Ask before Suggest replaces a channel list set by hand.
%   askReplaceList(OBJ, D, FIELD, OLD, NEW, USEFCN): FIELD ("Bad channels" or
%   "Left out") of dataset D holds OLD, set by hand, and Suggest found NEW.
%   The question shows both; USEFCN() is called when Use the suggestion is
%   pressed. Keep my list, or closing the question, changes nothing. It does
%   not wait for the answer. Under AppDialog.capture the question is kept,
%   not shown, and the list stays.
%
%   See also onSuggestBadChannels, onSuggestReferenceExclude, AppDialog.
use = "Use the suggestion";
obj.setStatus(d.Name + ": the list set by hand is kept unless you choose the suggestion.", "");
AppDialog.alert(obj.Fig, field + " of " + d.Name + " was set by hand. Replace it with the suggestion?" + newline + newline + ...
    "Set by hand: " + listText(old) + newline + "Suggested: " + listText(new), field, ...
    "Icon", "question", "Options", [use, "Keep my list"], "DefaultOption", 2, "CancelOption", 2, ...
    "CloseFcn", @(~, evt) answered(evt, use, useFcn));
end


function answered(evt, use, useFcn)
% CloseFcn of the question.
if string(evt.SelectedOption) == use
    useFcn();
end
end


function s = listText(ch)
% The channels, or "none".
s = EphysDataset.formatChannelList(ch);
if s == ""; s = "none"; end
end
