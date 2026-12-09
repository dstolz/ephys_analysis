function pf = activeProbeFile(obj, d)
%activeProbeFile  The probe file dataset D is laid out on, as the pipeline uses it.
%   PF = activeProbeFile(OBJ, D): D's ProbeFile, else the config's default
%   probe (as EphysPipeline.probeFor); "" without either, or without D.
%   PF = activeProbeFile(OBJ) is the active dataset's.
%
%   The Artifacts tab (syncArtProbeControls) and the Review tab
%   (syncReviewShanks) keep their Shanks selections across datasets on the
%   same PF.

if nargin < 2; d = obj.currentDataset(); end
pf = "";
if isempty(d); return; end
pf = string(d.ProbeFile);
if pf == ""; pf = string(obj.Config.Probe.DefaultProbeFile); end
end
