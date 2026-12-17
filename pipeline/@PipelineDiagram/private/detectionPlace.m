function s = detectionPlace(cfg)
%detectionPlace  Where the automatic artifact detection reads, in words.
%   S = detectionPlace(CFG) says it for the pipeline config CFG while its
%   Denoise.Order puts Detection before a denoising step that acts (the line
%   noise removal while LineNoise is on, ICA while it is on, the references
%   while a common or the local reference is set): "reads after the line
%   noise removal, before ICA and the references", or "reads the recording
%   as stored, before ...", then, while the automatic detection is on, a
%   second line, "fills the periods there for the steps after it" (the
%   reads fill them at Detection's place, EphysDataset.fillsAtDetection).
%   S is strings(1, 0) when the detection
%   reads after every step that acts: the default order, where the diagrams
%   say nothing, as before the order took Detection.
%
%   See also PipelineDiagram.detail, PipelineDiagram.overview,
%   EphysDataset.detectionOrderKey.

order = EphysDataset.checkDenoiseOrder(cfg.Denoise.Order);
k = find(order == "Detection");
before = strings(1, 0);
after = strings(1, 0);
for i = [1:k-1, k+1:numel(order)]
    w = stepWords(cfg, order(i));
    if w == ""
        continue
    elseif i < k
        before(end+1) = w; %#ok<AGROW>
    else
        after(end+1) = w; %#ok<AGROW>
    end
end
if isempty(after)
    s = strings(1, 0);
    return
elseif isempty(before)
    s = "reads the recording as stored, before " + join(after, " and ");
else
    s = "reads after " + join(before, " and ") + ", before " + join(after, " and ");
end
if cfg.Artifacts.Enabled   % the reads fill only the automatic detection's place
    s = [s, "fills the periods there for the steps after it"];
end
end


function w = stepWords(cfg, step)
% The step in words while it acts, "" while it is off.
w = "";
switch step
    case "LineNoise"
        if cfg.LineNoise.Enabled; w = "the line noise removal"; end
    case "ICA"
        if cfg.ICA.Enabled; w = "ICA"; end
    case "Reference"
        if cfg.Reference.Mode ~= "none" || cfg.Reference.Local; w = "the references"; end
end
end
