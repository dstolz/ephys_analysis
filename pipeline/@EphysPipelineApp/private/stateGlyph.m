function g = stateGlyph(state)
%stateGlyph  The sign after a tab's name for a state that needs attention (the color alone is not enough).
%   " !" for "warn", " x" for "error", "" otherwise: the main tab strip's
%   buttons (syncTabStrip) and the Artifacts tab's settings tabs
%   (syncArtSettingsTabs).
switch state
    case "warn";   g = " !";
    case "error";  g = " x";
    otherwise;     g = "";
end
end
