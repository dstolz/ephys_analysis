function updateRunDiagram(obj, evt)
%updateRunDiagram  Move the Run tab's diagram on with one EphysPipeline event.
%   EVT is what EphysPipeline sends its ProgressFcn (see onPipelineProgress).
%   Its step becomes the one underway and the steps of the run before it
%   are done, but for the steps that run together with it (M.together,
%   see resetRunDiagram): those stay underway until the last of them
%   reaches its last dataset, or a later step starts. The step's percentage is how far it is through its datasets,
%   (index - 1 + done/total) / count, and never goes back. The results so
%   far (obj.Pipe.Results) give each step its counts.

M = obj.RunDiagram;
if M.phase ~= "running"; return; end
key = extractBefore(evt.step + ":", ":");   % "export:nwb" -> "export"
j = find([M.steps.key] == key, 1);
if isempty(j) || ~M.steps(j).inRun; return; end

together = strings(1, 0);
if isfield(M, 'together'); together = M.together; end
partner = ismember(key, together);
last = partner && key == together(end) && evt.count > 0 && evt.index >= evt.count;
for i = 1:j - 1
    if partner && ismember(M.steps(i).key, together) && ~last
        continue   % going on with this one, dataset by dataset
    end
    if M.steps(i).inRun && ismember(M.steps(i).state, ["queued" "running"])
        M.steps(i).state = "done";
        M.steps(i).pct = 100;
    end
end

frac = 0;
if evt.total > 0; frac = min(max(evt.done / evt.total, 0), 1); end
if evt.count > 0
    frac = (max(evt.index, 1) - 1 + frac) / evt.count;   % index 0: the step is starting
end
s = M.steps(j);
s.state = "running";
s.pct = max(s.pct, 100 * min(max(frac, 0), 1));
s.index = evt.index;
s.count = evt.count;
s.dataset = evt.dataset;
s.message = evt.message;
M.steps(j) = s;
if ~isempty(obj.Pipe); M.results = obj.Pipe.Results; end
obj.RunDiagram = M;
obj.refreshRunDiagram();
end
