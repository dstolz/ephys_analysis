function P = gatherParallelSection(obj)
%gatherParallelSection  Parallel section from the Run tab's controls.
P = obj.Config.Parallel;
P.Enabled = logical(obj.RunParallelCheckBox.Value);
t = strtrim(string(obj.RunMaxWorkersField.Value));
if t == "" || any(lower(t) == ["auto" "nan"])
    P.MaxWorkers = NaN;
else
    v = str2double(t);
    if contains(t, ","); v = NaN; end   % str2double drops commas: "1,5" would be 15
    if isnan(v)
        error('EphysPipelineApp:ParallelNumber', 'Max workers "%s" is not a number.', t);
    end
    P.MaxWorkers = v;
end
end
