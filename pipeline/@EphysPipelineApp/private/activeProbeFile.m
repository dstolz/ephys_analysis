function pf = activeProbeFile(obj, d)
%activeProbeFile  The probe file dataset D is laid out on, as the pipeline uses it.
%   PF = activeProbeFile(OBJ, D): D's ProbeFile, else its probe rule's,
%   else the config's default probe (EphysPipeline.resolveProbe); "" without
%   any, or without D.
%   PF = activeProbeFile(OBJ) is the active dataset's.
%
%   The Artifacts tab (syncArtProbeControls) and the Review tab
%   (syncReviewShanks) keep their Shanks selections across datasets on the
%   same PF.

if nargin < 2; d = obj.currentDataset(); end
pf = "";
if isempty(d); return; end
pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
end
