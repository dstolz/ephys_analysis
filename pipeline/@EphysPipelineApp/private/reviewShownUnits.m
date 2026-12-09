function [show, onShanks] = reviewShownUnits(obj)
%reviewShownUnits  The Review tab's units on the shanks its Shanks row shows.
%   [SHOW, ONSHANKS] = reviewShownUnits(OBJ): SHOW is a logical column, one
%   per unit of ReviewData, true for a unit on a shank toggled on
%   (syncReviewShanks); ONSHANKS the shanks on, [] while every shank is
%   (SHOW then all true).
%
%   See also syncReviewShanks.

R = obj.ReviewData;
onShanks = [];
if isempty(R); show = false(0, 1); return; end
show = true(numel(R.clusterID), 1);
b = obj.ReviewShankButtons(isvalid(obj.ReviewShankButtons));
if isempty(b); return; end
on = logical([b.Value]);
if any(on) && ~all(on)
    onShanks = [b(on).UserData];
    show = ismember(R.shank(:), onShanks);
end
end
