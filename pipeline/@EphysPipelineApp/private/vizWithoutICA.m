function tf = vizWithoutICA(obj, d, src)
%vizWithoutICA  True when Visualize's "As the pipeline" read of dataset D leaves the ICA denoising out.
%   TF = vizWithoutICA(APP, D, SRC): SRC (an EphysTraceSource, or []) is
%   D's recording read "pipeline", D has ICA denoising on and a run would
%   stop on it (icaReviewProblems: chiefly, components never reviewed
%   under ICA.Selection "manual"). Such a read takes no component out (the
%   recording, then the reference), so the view must not be labeled as the
%   pipeline's signal: the Reference box's item and the status line say
%   "without ICA" (applyVizSettings, onVizViewChanged). From properties
%   only: nothing is fitted or read.
%
%   See also icaReviewProblems, onPlotVisualization, applyVizSettings, onVizViewChanged.
tf = false;
if isempty(d) || isempty(src) || ~isvalid(src) || src.Kind ~= "recording" || src.Reference ~= "pipeline"
    return
end
tf = ~isempty(icaReviewProblems(d, obj.Config.ICA.Selection));
end
