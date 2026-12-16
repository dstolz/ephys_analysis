function syncDenoiseOrder(obj)
%syncDenoiseOrder  The Artifacts tab's Denoise order list: the orders of the steps that are on.
%   syncDenoiseOrder(obj) fills ArtDenoiseOrderDropDown with every order of
%   the steps whose controls have them on (Remove line noise; Enable ICA
%   denoising; a common reference other than None, or Local reference
%   first; Enable automatic detection, the place the detection reads the
%   recording at), the default order of those first, and selects the one
%   the whole order in its UserData (Denoise.Order, all four steps) gives
%   them. With fewer than two steps on there is nothing to order: the list
%   shows the one step, or that none is on, and is off. The whole order is
%   kept as it is, so a step turned on takes the place it had.
%
%   Called from buildArtifactsTab, applyDenoiseSection and
%   refreshReferencePanel (on every change to the Artifacts tab's controls).
%
%   See also orderDenoiseTabs, gatherDenoiseSection, EphysDataset.denoiseSteps.
dd = obj.ArtDenoiseOrderDropDown;
if isempty(dd) || ~isvalid(dd); return; end
full = EphysDataset.checkDenoiseOrder(dd.UserData);   % the four steps
steps = EphysDataset.DefaultDenoiseOrder;
on = stepsOn(obj);
act = full(ismember(full, steps(on)));   % the steps on, in the whole order
if numel(act) < 2
    if isempty(act)
        item = "No denoising step is on";
        key = "";
    else
        item = stepName(act) + " (the only step on)";
        key = act;
    end
    dd.Items = {char(item)};
    dd.ItemsData = {char(key)};
    dd.Value = char(key);
    dd.Enable = "off";
    return
end
base = steps(on);   % the default order of the steps on
P = sortrows(perms(1:numel(base)));   % (1 2 ...) first: the default
items = cell(1, size(P, 1));
keys = cell(1, size(P, 1));
for i = 1:size(P, 1)
    o = base(P(i, :));
    keys{i} = char(strjoin(o, ">"));
    items{i} = char(strjoin(stepName(o), " " + char(8594) + " "));
end
dd.Items = items;
dd.ItemsData = keys;
dd.Value = char(strjoin(act, ">"));
dd.Enable = "on";
end


function on = stepsOn(obj)
% [LineNoise ICA Reference Detection]: on in the Artifacts tab's controls.
on = false(1, 4);
on(1) = controlOn(obj.LineNoiseEnableCheckBox);
on(2) = controlOn(obj.ICAEnableCheckBox);
if ~isempty(obj.ArtRefDropDown) && isvalid(obj.ArtRefDropDown)
    on(3) = string(obj.ArtRefDropDown.Value) ~= "none" || controlOn(obj.ArtRefLocalCheckBox);
end
on(4) = controlOn(obj.ArtEnableCheckBox);
end


function tf = controlOn(c)
tf = ~isempty(c) && isvalid(c) && logical(c.Value);
end


function t = stepName(s)
% Steps as the list words them (a string array).
t = string(s);
t(t == "LineNoise") = "Line noise";
end
