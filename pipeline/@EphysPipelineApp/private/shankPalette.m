function pal = shankPalette()
%shankPalette  The app's shank colors: row k for the k-th shank of the probe.
%   PAL = shankPalette() is 8 x 3 RGB: blues, greens, purple and gray,
%   clear of the red of removed samples and the orange of detected
%   artifacts (lines() is not). A shank takes the row of its place among
%   the probe's shanks, wrapping after 8 (shankColors). The Artifacts plot
%   and its Shanks buttons, Visualize's By shank traces and the Review
%   tab's Shanks buttons and plots all use it, so a shank has one color
%   across the app.
%
%   See also shankColors, shankButtonRow.

pal = [0.00 0.45 0.74
       0.13 0.55 0.13
       0.49 0.18 0.56
       0.00 0.60 0.60
       0.35 0.35 0.35
       0.30 0.70 0.95
       0.47 0.67 0.19
       0.25 0.25 0.60];
end
