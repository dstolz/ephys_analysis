function [t, trials] = ownAlignmentWords(p, spec, opts)
%ownAlignmentWords  What a figure's panel has of its own -- its event, its window, its trials -- in the words figureCaption uses; "" when it is the figure's.
%   T = ownAlignmentWords(P, SPEC) for the panel P of the figure SPEC
%   (figureFor), e.g. "aligned to Stim offset", "window [-0.1 0.3] s",
%   "its own trials (Hit, filter Depth > 0, groups by Level)", joined by
%   ", ". The event and window are an aligned panel's with an enabled layer
%   (not one on the "range" time base, which reads no epochs), the trials
%   such a panel's or a trial panel's. How the groups are ordered and
%   capped (groupOrder, maxGroups) does not make the trials its own.
%   [T, TRIALS] = ownAlignmentWords(..., Grouping=false) leaves out a
%   selection that keeps the figure's trials and only groups them otherwise
%   (renderFigure titles that itself: groupingTitle). TRIALS: T names the
%   panel's trials, their grouping with them.
%
%   See also figureCaption, renderFigure, renderProbeFigure, eventRefLabel.
arguments
    p (1,1) struct
    spec (1,1) struct
    opts.Grouping (1,1) logical = true
end
t = "";
trials = false;
if isempty(p.layers) || ~any([p.layers.enabled]); return; end
onRange = isfield(p.options, 'timeBase') && p.options.timeBase == "range";   % segments of the recording, no epochs
at = isfield(p, 'aligned') && p.aligned && ~onRange;
has = strings(1, 0);
if at
    ownRef = isstruct(p.ref) && ~isequaln(p.ref, spec.ref);
    if ownRef
        lab = eventRefLabel(p.ref, Detail=true);
        if isstruct(spec.ref) && lab == eventRefLabel(spec.ref, Detail=true); lab = lab + " with event settings of its own"; end
        has(end+1) = "aligned to " + lab;
    end
    if isstruct(p.window) && (~isequaln(windowKey(p.window), windowKey(spec.window)) ...
            || (ownRef && isBetween(p.window)))   % a "between" window starts at the panel's own event
        has(end+1) = windowWords(p.window, p.ref);
    end
end
if (at || ismember(p.type, EphysAnalysisConfig.TrialPanelTypes)) && isstruct(p.selection) && isstruct(spec.selection)
    s = p.selection;
    f = spec.selection;
    for x = setdiff(string(fieldnames(f)).', ["groupBy" "groupOrder" "maxGroups"])
        trials = trials || ~(isequaln(s.(x), f.(x)) || (isempty(s.(x)) && isempty(f.(x))));
    end
    regrouped = ~isequal(reshape(string(s.groupBy), 1, []), reshape(string(f.groupBy), 1, []));
    trials = trials || (opts.Grouping && regrouped);
    if trials; has(end+1) = "its own trials (" + trialWords(s, f) + ")"; end
end
if ~isempty(has); t = strjoin(has, ", "); end
end


function tf = isBetween(w)
tf = isstruct(w) && w.mode == "between" && ~isempty(w.stop);
end


function w = windowKey(w)
%windowKey  An epoch window as it is compared: a fixed one without its stop event, which is not its end.
if isstruct(w) && ~isBetween(w); w.stop = []; end
end


function s = windowWords(w, ref)
%windowWords  "window [-0.2 0.8] s", or "window from <REF> to <stop>" for a "between" window.
if isBetween(w)
    s = "window from " + eventRefLabel(ref, Detail=true) + offs(w.pre) + " to " + eventRefLabel(w.stop, Detail=true) + offs(w.post);
else
    s = string(sprintf("window [%g %g] s", w.pre, w.post));
end
end


function t = trialWords(s, f)
%trialWords  A panel's own selection S in words, with what else differs from the figure's, F.
w = strings(1, 0);
if ~isempty(s.response); w(end+1) = strjoin(s.response, " or "); end
if s.filter ~= ""; w(end+1) = "filter " + s.filter; end
if ~isempty(s.trials); w(end+1) = sprintf("%d trial%s picked by number", numel(s.trials), plural(numel(s.trials))); end
if isempty(w); w = "all"; end
if ~isempty(setxor(string(s.pairingFlags), string(f.pairingFlags)))
    fl = "any pairing flag";
    if ~isempty(s.pairingFlags); fl = "pairing flag " + strjoin(string(s.pairingFlags), " or "); end
    w(end+1) = fl;
end
if s.excludeArtifacts ~= f.excludeArtifacts
    a = "epochs that touch an artifact period kept";
    if s.excludeArtifacts; a = "epochs that touch an artifact period left out"; end
    w(end+1) = a;
end
if s.minArtifactSec ~= f.minArtifactSec
    w(end+1) = sprintf("artifact periods of %g s or longer count", s.minArtifactSec);
end
if ~isempty(s.groupBy)
    w(end+1) = "groups by " + strjoin(s.groupBy, " x ");
elseif ~isempty(f.groupBy)
    w(end+1) = "not grouped";
end
t = strjoin(w, ", ");
end


function s = plural(n)
s = "";
if n ~= 1; s = "s"; end
end


function s = offs(x)
s = "";
if x ~= 0; s = sprintf(" %+g s", x); end
end
