function applyDenoiseSection(obj, D)
%applyDenoiseSection  Denoise section -> the Artifacts tab's Denoise order list.
%   The list keeps Order, the whole order of the four steps (the line
%   noise, ICA, the reference and the detection), in its UserData and
%   offers the orders of the steps that are on (syncDenoiseOrder;
%   applyConfig shows the LineNoise, ICA, Reference and Artifacts sections
%   first). An Order of the three denoising steps alone puts Detection last
%   (EphysDataset.checkDenoiseOrder); one that is not an order of the steps
%   keeps the list as it is and joins ApplyRejected. The settings tabs
%   follow the order (orderDenoiseTabs).
%
%   See also gatherDenoiseSection, orderDenoiseTabs, syncDenoiseOrder.
dd = obj.ArtDenoiseOrderDropDown;
if isempty(dd) || ~isvalid(dd); return; end
D = EphysPipelineConfig.normalizeSection("Denoise", D);
order = reshape(string(D.Order), 1, []);
try
    dd.UserData = EphysDataset.checkDenoiseOrder(order);
catch
    obj.ApplyRejected(end+1) = "Denoise.Order = """ + strjoin(order, ">") + """ (shown as """ ...
        + strjoin(string(dd.UserData), ">") + """)";
end
syncDenoiseOrder(obj);
orderDenoiseTabs(obj);
end
