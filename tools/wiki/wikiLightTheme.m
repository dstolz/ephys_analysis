function wikiLightTheme()
%wikiLightTheme  Draw this MATLAB's windows and figures in the light theme, for the wiki's pictures.
%   wikiLightTheme() sets the light theme until this MATLAB ends (temporary
%   values: your own setting is not changed). A MATLAB before R2025a has
%   no themes and is light already.
%
%   See also wikiScreenshots, wikiToolScreenshots.

try
    s = settings;
    s.matlab.appearance.MATLABTheme.TemporaryValue = "Light";
    s.matlab.appearance.figure.GraphicsTheme.TemporaryValue = "light";
catch
    % no themes in this release
end
end