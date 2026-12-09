function styleShankRow(btns, allBtn, colors, enable)
%styleShankRow  Color a Shanks row (shankButtonRow) and turn it on or off.
%   styleShankRow(BTNS, ALLBTN, COLORS, ENABLE): button k in COLORS(k, :)
%   (n x 3, or one row for all), filled with white bold text while its
%   shank is shown, its color in its text on the ordinary face while it is
%   hidden, so the row reads as the plot's legend. The buttons are on while
%   ENABLE; All only while ENABLE and a shank is hidden.
%
%   See also shankButtonRow, shankPalette.

btns = btns(isvalid(btns));
if isempty(btns); return; end
if size(colors, 1) == 1; colors = repmat(colors, numel(btns), 1); end
for k = 1:numel(btns)
    c = colors(k, :);
    if btns(k).Value
        set(btns(k), 'BackgroundColor', c, 'FontColor', [1 1 1], 'FontWeight', 'bold');
    else
        set(btns(k), 'BackgroundColor', [0.89 0.92 0.96], 'FontColor', c, 'FontWeight', 'normal');
    end
end
set(btns, 'Enable', matlab.lang.OnOffSwitchState(enable));
allBtn = allBtn(isvalid(allBtn));
set(allBtn, 'Enable', matlab.lang.OnOffSwitchState(enable && ~all([btns.Value])));
end
