function list = datasetsAfter(list, cur)
%datasetsAfter  The datasets of LIST after CUR, wrapping around to the first, CUR left out.
%   LIST = datasetsAfter(LIST, CUR): LIST (dataset indices, in the order a
%   Dataset box lists them) starting after CUR and going on from its start
%   up to CUR. When CUR is not in LIST, it starts after where CUR would be
%   (LIST is in project order). The order the Next ○ button and Approve,
%   next search in (onDatasetStep, onTrialsApproveNext).
list = reshape(list, 1, []);
k = find(list == cur, 1);
if isempty(k); k = find(list > cur, 1) - 1; end   % CUR not listed: start after where it would be
if isempty(k); k = numel(list); end
list = [list(k + 1:end), list(1:k)];
list(list == cur) = [];
end
