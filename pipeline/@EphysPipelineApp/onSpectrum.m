function V = onSpectrum(obj, which, opts)
%onSpectrum  Open the spectrum window on one channel of the plot shown, following it.
%   obj.onSpectrum(WHICH), WHICH "visualize" or "artifacts" (default: the
%   tab showing), opens a SpectrumViewer on the stretch that plot shows,
%   or points the one already open at it: the power spectrum and the
%   spectrogram of one channel, for what the plot draws and for the
%   dataset's signals at each step of the pipeline (spectrumSignals). The
%   channel is Channel when given, else the one picked with a click on
%   its lane (pickSpectrumChannel), else the top lane's. Show names the
%   signals ticked (default: those ticked last time). Called by the
%   Spectrum... buttons of both tabs, by F over either plot (the lane under
%   the pointer) and by the ICA components window.
%
%   The window then follows the plot (followSpectrum): its stretch as it
%   is panned, zoomed and paged, a channel clicked, a filter changed, the
%   ICA components ticked. Its Lock stops that. It only reads. V is the
%   window ([] when there is nothing to show).
%
%   See also SpectrumViewer, followSpectrum, pickSpectrumChannel.
arguments
    obj (1,1) EphysPipelineApp
    which (1,1) string {mustBeMember(which, ["" "visualize" "artifacts"])} = ""
    opts.Channel double = []
    opts.Show (1,:) string = string.empty(1, 0)
end
V = [];
if which == ""
    which = "visualize";
    if obj.Tabs.SelectedTab == obj.TabArtifacts; which = "artifacts"; end
end
[t0, width, key, kind] = spectrumView(obj, which);
if isnan(t0)
    obj.setStatus("Spectrum: the plot shows no signal yet.", ...
        "Show one first (Detect / Preview or Go to on the Artifacts tab, a dataset on the Visualize tab).");
    return
end
[S, names, title] = spectrumSignals(obj, which);
if isempty(S)
    obj.setStatus("Spectrum: there is no signal to show.");
    return
end
ch = opts.Channel;
if isempty(ch) && ~isnan(obj.SpectrumChannel); ch = obj.SpectrumChannel; end
if isempty(ch) || ~ismember(ch, [S.Channels])
    if which == "artifacts"
        ch = obj.ArtView.drawn.ch;
    else
        ch = vizLaneChannel(obj, obj.Viewer.FirstLane);
    end
end
if isempty(ch); ch = S(1).Channels; end
ch = ch(1);

obj.SpectrumChannel = ch;
obj.SpectrumFrom = which;
obj.SpectrumKind = kind;
markSpectrumLane(obj, "visualize");
markSpectrumLane(obj, "artifacts");
V = obj.Spectrum;
if ~isempty(V) && isvalid(V) && V.isOpen()
    V.OnUnlock = [];
    V.lock(false);
    V.OnUnlock = @() obj.followSpectrum(obj.SpectrumFrom, obj.SpectrumChannel);
    V.setSignals(S, Show=opts.Show, ChannelNames=names, Title=title, Channel=ch);
    V.follow(t0, width, Channel=ch, Key=key);
    if obj.Fig.Visible == "on"; figure(V.Fig); end
else
    V = SpectrumViewer(S, ChannelNames=names, Title=title, Channel=ch, Start=t0, Width=width, Show=opts.Show, ...
        Key=key, Parent=obj.Fig, Visible=obj.Fig.Visible == "on");
    V.OnUnlock = @() obj.followSpectrum(obj.SpectrumFrom, obj.SpectrumChannel);
    obj.Spectrum = V;
end
if isempty(obj.SpectrumListener) || ~isvalid(obj.SpectrumListener)
    % a zoom inside the Artifacts plot's window moves only its axes' limits: nothing is redrawn
    obj.SpectrumListener = addlistener(obj.ArtViewAxes, 'XLim', 'PostSet', @(~, ~) obj.followSpectrum("artifacts"));
end
obj.setStatus("Spectrum of channel " + ch + " of " + title + ".", ...
    "It follows this plot; click a lane to change the channel, or Lock it in its window.");
end
