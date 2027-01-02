function pickSpectrumChannel(obj, which, ch)
%pickSpectrumChannel  Pick channel CH of the plot WHICH for the spectrum window: marked on the plots, and shown there.
%   obj.pickSpectrumChannel(WHICH) takes the lane under the pointer: a
%   click on a lane of the Visualize or the Artifacts plot (one that did
%   not drag) does this. A click on the lane already picked lets it go
%   (the window keeps the channel it shows). Off the lanes nothing
%   happens. An open spectrum window that is not locked shows the channel.
%
%   See also onSpectrum, markSpectrumLane, onVizButtonUp, onArtViewInput.
if nargin < 3
    if which == "artifacts"
        ch = artLaneChannel(obj);
    else
        ch = vizLaneChannel(obj);
    end
end
if isempty(ch); return; end
V = obj.Spectrum;
isOpen = ~isempty(V) && isvalid(V) && V.isOpen();
if isequal(ch, obj.SpectrumChannel)
    obj.SpectrumChannel = NaN;
else
    obj.SpectrumChannel = ch;
    if isOpen && obj.SpectrumFrom == which && ~V.Locked && ismember(ch, [V.Signals.Channels])
        V.follow(V.Start, V.Width, Channel=ch);
    end
end
markSpectrumLane(obj, "visualize");
markSpectrumLane(obj, "artifacts");
end
