function steps = copyPrecomputeSteps(obj)
%copyPrecomputeSteps  The steps the Copy tab's Precompute panel ticks (SessionPrecompute.Steps), in their order.
b = obj.CopyPrecomputeStepBoxes;
steps = strings(1, 0);
if isempty(b) || ~all(isvalid(b)); return; end
on = arrayfun(@(x) logical(x.Value), b);
steps = SessionPrecompute.Steps(on);
end
