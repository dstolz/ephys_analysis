function orderDenoiseTabs(obj)
%orderDenoiseTabs  Put the Artifacts tab's settings tabs in the order a read applies them.
%   orderDenoiseTabs(obj): Bad channels first, then Line noise, ICA,
%   Reference and Detection in the whole order the Denoise order list keeps
%   (ArtDenoiseOrderDropDown.UserData; a step that is off has its tab at
%   its place too), then any other tab. The tab shown stays shown.
%
%   See also buildArtifactsTab, applyDenoiseSection, syncArtSettingsTabs.
tg = obj.ArtSettingsTabs;
dd = obj.ArtDenoiseOrderDropDown;
if isempty(tg) || ~isvalid(tg) || isempty(dd) || ~isvalid(dd); return; end
order = reshape(EphysDataset.checkDenoiseOrder(dd.UserData), [], 1);
tags = ["badchannels"; lower(order)];   % the tabs' tags: "linenoise", "ica", "reference", "detection"
tabs = tg.Children;
have = string(get(tabs, 'Tag'));
pos = zeros(numel(tabs), 1);
for i = 1:numel(tabs)
    k = find(tags == have(i), 1);
    if isempty(k)
        k = numel(tags) + i;   % a tab not named here keeps its place after the others
    end
    pos(i) = k;
end
[~, idx] = sort(pos);
if ~isequal(idx(:).', 1:numel(tabs))
    shown = tg.SelectedTab;
    tg.Children = tabs(idx);
    tg.SelectedTab = shown;
end
end
