function D = gatherDenoiseSection(obj)
%gatherDenoiseSection  Denoise section from the Artifacts tab's Denoise order list.
%   Order is the whole order of the four steps (the line noise, ICA, the
%   reference and the detection) the list keeps in its UserData (the list
%   itself shows the orders of the steps that are on; a step that is off
%   keeps its place there: syncDenoiseOrder).
%
%   See also applyDenoiseSection, orderDenoiseTabs, buildArtifactsTab.
D = obj.Config.Denoise;
if isempty(obj.ArtDenoiseOrderDropDown) || ~isvalid(obj.ArtDenoiseOrderDropDown)
    return   % controls not built yet
end
D.Order = reshape(string(obj.ArtDenoiseOrderDropDown.UserData), 1, []);
end
