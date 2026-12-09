function C = shankColors(shank, shanks, offColor)
%shankColors  One color per element of SHANK, by its place among SHANKS.
%   C = shankColors(SHANK, SHANKS) is numel(SHANK) x 3: the shankPalette
%   row of each shank's place among SHANKS (the probe's shanks), wrapping
%   after the palette's last row; gray for a shank not among them (off the
%   probe). C = shankColors(SHANK, SHANKS, OFFCOLOR) uses OFFCOLOR there.
%
%   See also shankPalette.

if nargin < 3; offColor = [0.55 0.55 0.55]; end
pal = shankPalette();
C = repmat(offColor, numel(shank), 1);
[on, si] = ismember(shank(:), shanks(:));
C(on, :) = pal(mod(si(on) - 1, size(pal, 1)) + 1, :);
end
