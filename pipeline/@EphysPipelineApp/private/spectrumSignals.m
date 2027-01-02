function [S, names, title] = spectrumSignals(obj, which)
%spectrumSignals  The signals the spectrum window offers for the plot WHICH ("visualize" or "artifacts").
%   First what the plot draws, taken from the samples it holds wherever it
%   can, so that following it reads nothing again:
%     "As plotted"          the signal as drawn: its reference and display
%                           filter on it, and on the Artifacts plot its ICA
%                           view (original, removed, or what is taken out)
%     "Plot: before ICA"    the Artifacts plot with an ICA view only: its
%     "Plot: ICA removed"   window before and after the components are taken
%                           out (the ICA components window's ticks while it
%                           is open), both under the plot's filter
%   Then the dataset's signals at each step of the pipeline
%   (SpectrumViewer.datasetSignals), which carry no display filter and are
%   read from the disk. NAMES the channels' names and TITLE the dataset's.
%   Empty S when the plot shows nothing.
%
%   See also onSpectrum, followSpectrum, SpectrumViewer.
S = [];
names = string.empty(1, 0);
title = "";
if which == "visualize"
    d = obj.currentVizDataset();
    v = obj.Viewer;
    if isempty(d) || isempty(v) || ~isvalid(v); return; end
    title = d.Name;
    names = reshape(string(d.ChannelNames), 1, []);
    src = v.Source;
    recorded = true;
    if ~isempty(src)
        [ids, recorded] = vizChannelIds(src);
        S = SpectrumViewer.signal("As plotted", src.Fs, src.NumSamples, ids, ...
            @(off, n, ch) plotted(v, src, off, n, find(ids == ch, 1)), Units=src.Units, ...
            Note=src.Name + filterNote(v), Cost=src.NumChannels);
        if ~recorded; names = src.ChannelNames; end
    end
    if recorded   % else the dataset's channel numbers are not the plot's columns
        have = EphysTraceSource.empty(1, 0);
        if isstruct(obj.VizData) && isfield(obj.VizData, 'sources'); have = obj.VizData.sources; end
        S = [S, SpectrumViewer.datasetSignals(d, Sources=have)];
    end
    return
end

d = obj.currentDataset();
w = obj.ArtView.win;
if isempty(d) || isempty(w) || ~isstruct(w) || isfield(w, 'error'); return; end
title = d.Name;
names = reshape(w.names, 1, []);
ch = 1:size(w.X, 2);
Fs = w.Fs;
view = w.view;
hasICA = isfield(w, 'ica') && ~isempty(w.ica);
clear w   % the function below would keep the whole window in memory with it
one = @(name, kind) SpectrumViewer.signal(name, Fs, d.NumSamples, ch, ...
    @(off, n, c) fromWindow(obj, d, kind, off, n, c), Note=view);
S = one("As plotted", "shown");
if hasICA
    S = [S, one("Plot: before ICA", "before"), one("Plot: ICA removed", "after")];
end
S = [S, SpectrumViewer.datasetSignals(d)];
end


function x = plotted(v, src, off, n, col)
%plotted  N samples of column COL from sample OFF, as viewer V draws source SRC.
if ~isvalid(v) || isempty(v.Source) || v.Source ~= src
    error('EphysPipelineApp:Spectrum:Moved', 'The plot shows another signal now.');
end
x = v.shownSamples(off, n, col);
end


function x = fromWindow(obj, d, kind, off, n, ch)
%fromWindow  N samples of channel CH from recording sample OFF, from the window the Artifacts plot holds.
w = obj.ArtView.win;
cur = obj.currentDataset();
if isempty(cur) || cur ~= d || ~isstruct(w) || isfield(w, 'error')
    error('EphysPipelineApp:Spectrum:Moved', 'The Artifacts plot no longer shows %s.', d.Name);
end
a = off - w.s0 + 1;
if a == 0; a = 1; end   % the view's edge, rounded
if a < 1 || a > size(w.X, 1)
    error('EphysPipelineApp:Spectrum:Outside', ...
        'The Artifacts plot holds only %.4g to %.4g s.', w.s0 / w.Fs, (w.s0 + size(w.X, 1) - 1) / w.Fs);
end
r = a : min(size(w.X, 1), a + n - 1);
hasICA = isfield(w, 'ica') && ~isempty(w.ica);
if kind == "shown" && hasICA
    switch string(obj.ArtViewICADropDown.Value)
        case "original", kind = "before";
        case "removed",  kind = "taken";
    end
    if ~logical(obj.ICAEnableCheckBox.Value); kind = "before"; end   % drawn without ICA (drawArtifactView)
end
if ~hasICA || ismember(kind, ["shown" "after"])
    x = double(w.X(r, ch));
elseif kind == "before"
    x = double(w.ica.before(r, ch));
else
    x = double(w.ica.before(r, ch)) - double(w.X(r, ch));
end
end


function s = filterNote(v)
%filterNote  The display filter and reference viewer V draws with, in words.
s = "";
f = v.Filter;
if isstruct(f) && isfield(f, 'type') && f.type ~= ""
    s = s + ", display " + f.type + " " + strjoin(compose("%g", f.cutoff), "-") + " Hz";
end
if v.Reference ~= "none"; s = s + ", " + upper(v.Reference) + " over the channels shown"; end
end
