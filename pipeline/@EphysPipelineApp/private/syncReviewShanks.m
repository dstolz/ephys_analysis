function syncReviewShanks(obj)
%syncReviewShanks  Fit the Review tab's Shanks row to the sort shown.
%   A toggle per shank of the sort (ReviewData.shankIDs), all on, and All
%   with two shanks or more (shankButtonRow), as the Artifacts plot's
%   Shanks row: the units table and the plots show the units on the shanks
%   on (reviewShownUnits); the summary counts every unit. When the sort is
%   on the probe the row already has (ReviewShankKey: the active dataset's
%   probe file, activeProbeFile, and the same shanks), the row is kept as
%   it is, so the shanks hidden stay hidden from one dataset to the next on
%   that probe. With no sort shown the row keeps its buttons, turned off,
%   for the next sort; before any it says "no sort". renderReviewPlots
%   colors the buttons as the plots draw their shanks (shankPalette).
%
%   Called by buildReviewTab, loadReviewResults and syncReviewDataset (a
%   dataset without a sort).
%
%   See also reviewShownUnits, shankButtonRow, syncArtProbeControls.

if isempty(obj.ReviewShankGrid) || ~isvalid(obj.ReviewShankGrid); return; end
R = obj.ReviewData;
b = obj.ReviewShankButtons(isvalid(obj.ReviewShankButtons));
if isempty(R)
    if isempty(b)
        build(obj, []);
    else
        styleShankRow(b, obj.ReviewShankAllButton, shankColors(1:numel(b), 1:numel(b)), false);
    end
    return
end
shanks = reshape(double(R.shankIDs), 1, []);
key = activeProbeFile(obj) + "|" + strjoin(string(shanks), ",");
if ~(key == obj.ReviewShankKey && ~isempty(b) && isequal([b.UserData], shanks))
    build(obj, shanks);
end
obj.ReviewShankKey = key;
end


function build(obj, shanks)
[obj.ReviewShankButtons, obj.ReviewShankAllButton] = shankButtonRow(obj.ReviewShankGrid, shanks, ...
    @() shanksChanged(obj), ...
    What="show or hide its units in the table and the plots (drawn in this color)", ...
    EmptyText="no sort", ...
    EmptyTip="Load a sort to show its shanks apart, each in its color.");
end


function shanksChanged(obj)
% A shank shown or hidden: the table and the plots again. A focused unit on
% a shank now hidden is let go.
if isempty(obj.ReviewData); return; end
show = reviewShownUnits(obj);
u = obj.ReviewSelectedUnit;
if u >= 1 && u <= numel(show) && ~show(u)
    obj.ReviewSelectedUnit = 0;
end
obj.showReviewUnits();
obj.renderReviewPlots();
end
