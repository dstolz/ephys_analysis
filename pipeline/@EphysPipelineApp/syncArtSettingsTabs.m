function syncArtSettingsTabs(obj, issues)
%syncArtSettingsTabs  Sign the Artifacts tab's settings tabs that need attention.
%   The Artifacts tab keeps its settings on tabs in its left column
%   (ArtSettingsTabs: Bad channels, Line noise, ICA, Reference, Detection), so a problem on
%   a tab not shown would go unseen. A tab's title takes the sign the main
%   tab strip uses (syncTabStrip, stateGlyph): " x" for an error, " !" for
%   a warning; its tooltip adds the reasons. Two sources:
%     - the config's issues (EphysPipelineConfig.validate, without path
%       checks) about the fields the tab edits, found by its Tag:
%       "badchannels" Artifacts.ExcludeBadChannels, "linenoise" the
%       LineNoise section and "ica" the ICA section (validate files them
%       under step "reference", fields "LineNoise.*" and "ICA.*"),
%       "reference" the Reference section (not Denoise.Order, which no tab
%       holds), "detection" the rest of the Artifacts section
%       while automatic detection is on (as the main tab: syncTabStrip);
%     - the tab's own status lines: a line drawn in red says what a run
%       would stop on (the local reference's: refreshReferencePanel; ICA's:
%       refreshICAPanel; the line noise's: refreshLineNoisePanel), an error.
%
%   syncArtSettingsTabs(obj, ISSUES) takes the config's issues (syncTabStrip
%   passes those it read) and keeps each tab's share in the tab's UserData.
%   syncArtSettingsTabs(obj) keeps the config's share and reads the status
%   lines again (refreshReferencePanel: a dataset chosen, a control changed).
%
%   See also buildArtifactsTab, syncTabStrip, refreshReferencePanel.
tg = obj.ArtSettingsTabs;
if isempty(tg) || ~isvalid(tg); return; end
for t = reshape(tg.Children, 1, [])
    u = t.UserData;
    if ~isstruct(u) || ~isfield(u, 'title'); continue; end
    if nargin > 1
        [u.state, u.reasons] = configState(obj, string(t.Tag), issues);
        t.UserData = u;
    end
    state = u.state;
    reasons = u.reasons;
    red = redLines(t);
    if ~isempty(red)
        state = "error";
        reasons = [reasons, red];
    end
    t.Title = u.title + stateGlyph(state);
    tip = u.tip;
    if ~isempty(reasons)
        tip = tip + newline + newline + strjoin(reasons, newline);
    end
    t.Tooltip = tip;
end
end


function [state, reasons] = configState(obj, tag, issues)
% The config's issues about the fields the tab tagged TAG edits: error,
% warn or ok, and their messages.
switch tag
    case "badchannels"
        on = issues.Step == "artifacts" & issues.Field == "ExcludeBadChannels";
    case "linenoise"
        on = issues.Step == "reference" & startsWith(issues.Field, "LineNoise.");
    case "ica"
        on = issues.Step == "reference" & startsWith(issues.Field, "ICA.");
    case "reference"
        on = issues.Step == "reference" & ~startsWith(issues.Field, ["ICA." "LineNoise." "Denoise."]);
    case "detection"
        on = issues.Step == "artifacts" & issues.Field ~= "ExcludeBadChannels" & obj.Config.Artifacts.Enabled;
    otherwise
        on = false(height(issues), 1);
end
rows = issues(on, :);
reasons = reshape(string(rows.Message), 1, []);
if any(rows.Severity == "error")
    state = "error";
elseif height(rows) > 0
    state = "warn";
else
    state = "ok";
end
end


function txt = redLines(tab)
% The status lines on TAB drawn in red (what a run would stop on), as text.
txt = strings(1, 0);
for L = reshape(findall(tab, 'Type', 'uilabel'), 1, [])
    if isequal(L.FontColor, [0.75 0.1 0.1])
        s = strjoin(string(L.Text), " ");
        if strlength(s) > 0
            txt(end + 1) = s; %#ok<AGROW>
        end
    end
end
end
