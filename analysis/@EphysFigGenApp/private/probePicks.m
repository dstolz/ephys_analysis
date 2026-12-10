function tf = probePicks(source)
%probePicks  Whether the Probe... window can pick a signal's channels: true when its columns are probe sites.
%   TF = probePicks(SOURCE) for a figure's signal (observe.data or a
%   layer's source): LFP, MUA and SPIKE, whose channels are the probe's
%   sites. Not AUX, which has no probe, nor the CSD, whose columns are the
%   points it was estimated at (Signal channels counts them, 1-based),
%   not the sites the window draws: their numbers are typed.
%
%   See also EphysFigGenApp.pickChannels, probeButton, syncFigureEditor.
tf = ~ismember(string(source), ["AUX" "CSD"]);
end
