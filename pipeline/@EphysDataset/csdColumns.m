function [C, why] = csdColumns(obj, opts)
%csdColumns  The probe columns a current source density of the dataset is estimated along.
%   [C, WHY] = ds.csdColumns(ProbeFile=F, Channels=CH, Options=O) places
%   the recording channels CH (1-based; [] = every channel) on the probe
%   (channelLayout of F, else the dataset's ProbeFile, else its
%   DefaultProbeFile) and groups them into laminar columns as the CSD's
%   estimator does (laminarColumns: each shank's sites from the top down,
%   columns of 3 or more channels with positions). O holds the CSD options
%   that decide the grouping (csdOptions' Layout and Columns: "2d" layouts
%   take one column per shank; missing fields take "1d" and "auto").
%   C is laminarColumns' struct array (rows index CH); empty when the
%   dataset can have no CSD, WHY then saying why in words ("" otherwise).
%   Only the probe file is read, not the recording: deriveSignals asks it
%   before its read, and EphysPipeline.signalsDecision (the plan) for each
%   dataset whose CSD file is missing.
%
%   See also EphysDataset.deriveSignals, EphysDataset.channelLayout,
%   laminarColumns, csdEstimator.

arguments
    obj (1,1) EphysDataset
    opts.ProbeFile (1,1) string = ""
    opts.Channels (1,:) double = []
    opts.Options (1,1) struct = struct()
end

o = opts.Options;
mode = "auto";
if isfield(o, 'Columns') && strlength(string(o.Columns)) > 0
    mode = string(o.Columns);
end
if isfield(o, 'Layout') && string(o.Layout) == "2d"
    mode = "2d";
end

L = obj.channelLayout(ProbeFile=opts.ProbeFile);
ch = opts.Channels;
if isempty(ch); ch = 1:numel(L.x); end
n = numel(ch);
x = NaN(n, 1);
y = NaN(n, 1);
shank = NaN(n, 1);
on = ch(:) >= 1 & ch(:) <= numel(L.x);
x(on) = L.x(ch(on));
y(on) = L.y(ch(on));
shank(on) = L.shank(ch(on));
T = table(ch(:), x, y, shank, 'VariableNames', {'channel', 'x', 'y', 'shank'});
C = laminarColumns(T, Columns=mode);

why = "";
if ~isempty(C); return; end
probe = opts.ProbeFile;
if probe == ""; probe = obj.ProbeFile; end
if probe == ""; probe = obj.DefaultProbeFile; end
if probe == ""
    why = "no probe file (its own, a probe rule or the default) places its channels";
elseif ~isfile(probe)
    why = "its probe file " + probe + " is not there";
elseif ~L.hasProbe
    why = "its probe " + probe + " places none of its channels";
else
    why = "no shank of its probe " + probe + " has a column of 3 or more of the channels with positions";
end
end
