function applyDenoiseSection(obj, D)
%applyDenoiseSection  Denoise section -> the Artifacts tab's Denoise order list.
%   The list keeps Order, the whole order of the three steps, in its
%   UserData and offers the orders of the steps that are on
%   (syncDenoiseOrder; applyConfig shows the LineNoise, ICA and Reference
%   sections first). An Order that is not an order of the three steps
%   keeps the list as it is and joins ApplyRejected. The settings tabs
%   follow the order (orderDenoiseTabs).
%
%   See also gatherDenoiseSection, orderDenoiseTabs, syncDenoiseOrder.
dd = obj.ArtDenoiseOrderDropDown;
if isempty(dd) || ~isvalid(dd); return; end
D = EphysPipelineConfig.normalizeSection("Denoise", D);
order = reshape(string(D.Order), 1, []);
if isequal(sort(order), sort(EphysDataset.DenoiseSteps))
    dd.UserData = order;
else
    obj.ApplyRejected(end+1) = "Denoise.Order = """ + strjoin(order, ">") + """ (shown as """ ...
        + strjoin(string(dd.UserData), ">") + """)";
end
syncDenoiseOrder(obj);
orderDenoiseTabs(obj);
end
