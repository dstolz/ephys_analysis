function [btns, allBtn] = shankButtonRow(g, shanks, onChange, opts)
%shankButtonRow  A Shanks row in grid G: a toggle per shank of SHANKS, all on, and All.
%   [BTNS, ALLBTN] = shankButtonRow(G, SHANKS, ONCHANGE) replaces the
%   contents of the grid layout G with a state button per shank (its shank
%   number as its text and in UserData), all on (but Hidden). A click shows or hides
%   that shank; the last shank shown stays on. With two shanks or more,
%   ALLBTN, after them, shows every shank again (styleShankRow turns it on
%   while a shank is hidden; else ALLBTN is empty). ONCHANGE() is called
%   after a toggle or All. Without SHANKS the row is a gray label. The
%   column G sits in, in the grid around it, is sized to the buttons.
%
%   Options:
%     What      what a toggle shows or hides, for its tooltip
%     EmptyText the label without shanks ("no probe")
%     EmptyTip  its tooltip
%     Hidden    shanks to start off instead (the row's remembered ones,
%               shankMemory); those not in SHANKS are skipped, and when it
%               names them all every shank starts on
%
%   Used by the Artifacts plot (setShankButtons), the Visualize tab
%   (syncVizShanks) and the Review tab (syncReviewShanks), so the rows
%   work alike. styleShankRow colors them.
%
%   See also styleShankRow, shankPalette.

arguments
    g (1,1) matlab.ui.container.GridLayout
    shanks
    onChange (1,1) function_handle
    opts.What (1,1) string = "show or hide its channels"
    opts.EmptyText (1,1) string = "no probe"
    opts.EmptyTip (1,1) string = ""
    opts.Hidden double = zeros(1, 0)
end

delete(g.Children);
btns = matlab.ui.control.StateButton.empty(1, 0);
allBtn = matlab.ui.control.Button.empty(1, 0);
shanks = reshape(shanks, 1, []);
n = numel(shanks);
if n == 0
    g.ColumnWidth = {'1x'};
    uilabel(g, "Text", opts.EmptyText, "FontColor", [0.5 0.5 0.5], "Tooltip", opts.EmptyTip);
    width = 60;
else
    g.ColumnWidth = repmat({30}, 1, n);
    on = ~ismember(shanks, opts.Hidden);
    if ~any(on); on(:) = true; end   % one shank at least stays shown
    for k = 1:n
        btns(k) = uibutton(g, "state", "Text", string(shanks(k)), "Value", on(k), ...
            "UserData", shanks(k), "FontSize", 13, "Tooltip", ...
            "Shank " + shanks(k) + ": " + opts.What + ". " + ...
            "Filled while shown; one shank at least stays shown.");
    end
    for k = 1:n
        btns(k).ValueChangedFcn = @(src, ~) shankToggled(src, btns, onChange);
    end
    width = n * 30 + (n - 1) * g.ColumnSpacing;
    if n > 1
        g.ColumnWidth{n + 1} = 36;
        allBtn = uibutton(g, "Text", "All", "Tooltip", "Show every shank.", ...
            "ButtonPushedFcn", @(~, ~) allShanks(btns, onChange));
        styleButton(allBtn);   % built after buildUI's styling
        width = width + 36 + g.ColumnSpacing;
    end
end
row = g.Parent;
row.ColumnWidth{g.Layout.Column} = width;
end


function shankToggled(b, btns, onChange)
% A shank shown or hidden. The last one shown stays on.
if ~any([btns.Value])
    b.Value = true;
    return
end
onChange();
end


function allShanks(btns, onChange)
% All: every shank shown again.
set(btns, 'Value', true);
onChange();
end
