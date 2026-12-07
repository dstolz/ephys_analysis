function [remove, why] = icaSuggest(model, rules)
%icaSuggest  The ICA components whose measures pass the suggestion rules.
%   [REMOVE, WHY] = icaSuggest(MODEL, RULES) looks at the measures icaFit
%   put in MODEL.measures and returns the components that pass at least one
%   rule: REMOVE, their numbers (a sorted row vector, zeros(1, 0) when
%   none), and WHY, a string per component of REMOVE ([1 x numel(REMOVE)])
%   naming the rule(s) it passed, with the measures.
%
%   Rules (fields of RULES; each NaN, or a missing field, turns its rule off)
%     Breadth, CarCorr  "global": breadth >= Breadth AND |carCorr| >=
%                       CarCorr. A component spread evenly over the
%                       channels that follows their common average: the
%                       reference electrode, volume-conducted movement or
%                       muscle noise. Either NaN turns the rule off.
%     LineRatio         "line": lineRatio >= LineRatio (mains pickup).
%     Kurtosis          "kurtosis": kurtosis >= Kurtosis (spiky sources).
%     ArtifactRatio     "artifact": artifactRatio >= ArtifactRatio (a
%                       component that lives in the manual artifact
%                       periods). Never passes a model fitted without
%                       Exclude rows (artifactRatio NaN).
%   EphysDataset.defaultICA's Suggest_* fields are the pipeline's
%   thresholds (Breadth 0.8, CarCorr 0.8, LineRatio 10, the others off).
%   They are starting values: check the suggestion on your recordings.
%   Every rule off suggests nothing. A field not named above is error
%   icaSuggest:Rules, and so is a threshold that is not a real scalar.
%
%   See also icaFit, icaProjection, EphysDataset.prepareICA.

arguments
    model (1,1) struct
    rules (1,1) struct
end

known = ["Breadth" "CarCorr" "LineRatio" "Kurtosis" "ArtifactRatio"];
given = string(fieldnames(rules)).';
unknown = setdiff(given, known, 'stable');
if ~isempty(unknown)
    error('icaSuggest:Rules', 'Unknown rule(s) %s; the rules are %s.', ...
        strjoin(unknown, ", "), strjoin(known, ", "));
end
th = struct();
for f = known
    th.(f) = NaN;
    if isfield(rules, f)
        v = rules.(f);
        if ~(isnumeric(v) && isscalar(v) && isreal(v))
            error('icaSuggest:Rules', 'Rule %s must be a real number (NaN = off).', f);
        end
        th.(f) = double(v);
    end
end
if ~isfield(model, 'measures')
    error('icaSuggest:Model', 'MODEL must hold icaFit''s measures.');
end
m = model.measures;
k = numel(m.breadth);
pass = false(k, 4);
txt = strings(k, 4);
if ~isnan(th.Breadth) && ~isnan(th.CarCorr)
    pass(:, 1) = m.breadth(:) >= th.Breadth & abs(m.carCorr(:)) >= th.CarCorr;
    txt(:, 1) = compose("global (breadth %.2f, CAR correlation %.2f)", m.breadth(:), m.carCorr(:));
end
if ~isnan(th.LineRatio)
    pass(:, 2) = m.lineRatio(:) >= th.LineRatio;
    txt(:, 2) = compose("line (line ratio %.3g)", m.lineRatio(:));
end
if ~isnan(th.Kurtosis)
    pass(:, 3) = m.kurtosis(:) >= th.Kurtosis;
    txt(:, 3) = compose("kurtosis (%.3g)", m.kurtosis(:));
end
if ~isnan(th.ArtifactRatio)
    pass(:, 4) = m.artifactRatio(:) >= th.ArtifactRatio;
    txt(:, 4) = compose("artifact (artifact ratio %.3g)", m.artifactRatio(:));
end
remove = reshape(find(any(pass, 2)), 1, []);
why = strings(1, numel(remove));
for j = 1:numel(remove)
    c = remove(j);
    why(j) = strjoin(txt(c, pass(c, :)), "; ");
end
end
