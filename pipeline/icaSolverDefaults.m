function d = icaSolverDefaults(method)
%icaSolverDefaults  The iteration limit and convergence tolerance icaFit runs a method with when they are NaN.
%   D = icaSolverDefaults(METHOD), METHOD "picard" or "rica": D.MaxIterations
%   and D.Tolerance, the method's own, which icaFit takes for its options
%   MaxIterations and Tolerance when they are NaN (the default):
%       "picard"   500 and 1e-7  (python-picard's max_iter and tol)
%       "rica"     1000 (for each of its fits) and 1e-6  (rica's
%                  IterationLimit and GradientTolerance)
%   The one place these numbers are kept: icaFit runs them, the pipeline
%   app's ICA tab shows them while Method's default is ticked, and a
%   Tolerance equal to the method's own fits the same model as NaN, so the
%   ICA model's fingerprint and the outputs' hashes take it as NaN
%   (EphysDataset.prepareICA, EphysPipeline.configHash).
%
%   Example
%       d = icaSolverDefaults("picard");   % d.MaxIterations 500, d.Tolerance 1e-7
%
%   See also icaFit, EphysDataset.prepareICA.

arguments
    method (1,1) string {mustBeMember(method, ["picard" "rica"])}
end

switch method
    case "picard"
        d = struct('MaxIterations', 500, 'Tolerance', 1e-7);    % python-picard's max_iter and tol
    otherwise
        d = struct('MaxIterations', 1000, 'Tolerance', 1e-6);   % rica's IterationLimit and GradientTolerance
end
end
