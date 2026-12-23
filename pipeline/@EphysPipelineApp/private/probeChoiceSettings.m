function s = probeChoiceSettings(c)
%probeChoiceSettings  The settings of config C that give a dataset without a probe of its own its probe.
%   S = probeChoiceSettings(C): the default probe and Probe.AutoAssign and,
%   with it on, the probe rules and the name pattern their subjects are read
%   with (EphysPipeline.fallbackProbe). onConfigChanged and applyConfig
%   compare S before and after a change: when it differs, what shows each
%   dataset's probe is built again.
%
%   See also EphysPipeline.resolveProbe, activeProbeFile.

s = {string(c.Probe.DefaultProbeFile), logical(c.Probe.AutoAssign)};
if c.Probe.AutoAssign
    s = [s, {reshape(string(c.Probe.RuleSubjects), 1, []), reshape(string(c.Probe.RuleProbes), 1, []), ...
        string(c.Project.NamePattern)}];
end
end
