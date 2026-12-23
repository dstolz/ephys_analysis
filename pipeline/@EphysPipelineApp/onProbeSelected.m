function onProbeSelected(obj)
%onProbeSelected  Show probe metadata, whether Kilosort4 can read the probe
%   (probeMapProblems) and the channel-count check, and draw the probe
%   (ProbePreview, a ProbePicker): its sites colored by kcoords group, the
%   active dataset's excluded channels crossed out, labeled as Show channel
%   numbers and Show kcoords say.
%
%   The check is the run's (EphysPipeline.probeStatus): only a probe with
%   more sites than the recording has channels is a MISMATCH, the sites of
%   channels disabled at acquisition left out first
%   (EphysDataset.recordedProbe). The sorted count is the recording's sites
%   without the excluded channels.

pf = obj.selectedProbeFile();
if pf == "" || ~isfile(pf)
    obj.ProbeInfoLabel.Text = "Select a probe.";
    obj.ProbeCheckLabel.Text = "";
    obj.ProbePreview.setProbe([]);
    return
end

[nProbe, info] = probeChannelCount(pf);
problems = probeMapProblems(pf);

% Compare against the active dataset.
d = obj.currentDataset();
exclude = double.empty(1,0);
if ~isempty(d); exclude = EphysDataset.parseChannelList(d.ExcludeChannels); end

showNumbers = ~isempty(obj.ShowChanNumbersCheckBox) ...
    && isvalid(obj.ShowChanNumbersCheckBox) ...
    && logical(obj.ShowChanNumbersCheckBox.Value);
showKCoords = ~isempty(obj.ShowKCoordsCheckBox) ...
    && isvalid(obj.ShowKCoordsCheckBox) ...
    && logical(obj.ShowKCoordsCheckBox.Value);
labels = ["none" "kcoords"; "channel" "both"];
% The excluded channels are recording rows; the picture's sites are the probe file's (chanMap + 1).
% Where the recording's channels are matched to the sites by hardware number (channels disabled at
% acquisition), a row's site is the one of its hardware number.
shownExclude = exclude;
if ~isempty(d) && ~isempty(exclude)
    [~, m0] = d.recordedProbe(readJsonFile(pf, ErrorOnFail=false));
    if m0.remapped
        in = exclude(exclude >= 1 & exclude <= numel(m0.probeChannel) & exclude == round(exclude));
        shownExclude = m0.probeChannel(in) + 1;
    end
end
drawProbeArrangement(obj.ProbePreview, pf, shownExclude, labels(1 + showNumbers, 1 + showKCoords));
[~, pn, pe] = fileparts(pf);
ks4File = EphysPipelineConfig.ks4ParamsFile(pf);
[~, kn, ke] = fileparts(ks4File);
if isfile(ks4File)
    ks4Txt = "Kilosort4 parameters: " + kn + ke;
else
    ks4Txt = "Kilosort4 parameters: no " + kn + ke + " yet (Sorting tab > Optimize for probe offers to generate it)";
end
obj.ProbeInfoLabel.Text = sprintf("%s%s\nn_chan: %s\n%s\n%s", pn, pe, ...
    num2str(nProbe), info, ks4Txt);

% A probe Kilosort4 could not read: say why, in place of the count check
% (runKilosort refuses it with the same reasons).
if ~isempty(problems)
    obj.ProbeCheckLabel.Text = "Kilosort4 cannot read this probe: " + strjoin(problems, "; ");
    obj.ProbeCheckLabel.FontColor = [0.8 0 0];
    return
end

if isempty(d) || isnan(d.NumChannels)
    obj.ProbeCheckLabel.Text = "Scan a project to check the channel count against a dataset.";
    obj.ProbeCheckLabel.FontColor = [0.4 0.4 0.4];
    return
end

% The probe as the recording's channels sit on it (the sites of channels
% disabled at acquisition left out), as the sorters take it.
[probe, match] = d.recordedProbe(readJsonFile(pf, ErrorOnFail=false));
rows = zeros(0, 1);   % the .bin rows (0-based) with a site
if isstruct(probe) && isfield(probe, 'chanMap')
    rows = double(probe.chanMap(:));
    rows = rows(rows >= 0 & rows < d.NumChannels);
end

% Excluded channels are dropped from the probe at run time; report how many
% sites Kilosort will actually sort.
exTxt = "";
if ~isempty(exclude)
    exTxt = sprintf(" | %d excluded -> %d sorted", ...
        numel(exclude), nnz(~ismember(rows, exclude - 1)));
end

if isnan(nProbe)
    obj.ProbeCheckLabel.Text = "Could not read channel count from probe JSON." + exTxt;
    obj.ProbeCheckLabel.FontColor = [0.85 0.5 0];
elseif EphysPipeline.probeStatus(pf, d) == "probe-channel mismatch"
    obj.ProbeCheckLabel.Text = sprintf("MISMATCH: probe %d ch vs '%s' %d ch%s.", ...
        nProbe, d.Name, d.NumChannels, exTxt);
    obj.ProbeCheckLabel.FontColor = [0.8 0 0];
else
    if match.remapped
        txt = sprintf("OK: probe %d ch on '%s' (%d ch), matched by channel number", ...
            nProbe, d.Name, d.NumChannels);
        if ~isempty(match.missing)
            txt = txt + sprintf("; %d site(s) not recorded", numel(match.missing));
        end
    elseif nProbe == d.NumChannels
        txt = sprintf("OK: probe %d ch matches '%s' (%d ch)", nProbe, d.Name, d.NumChannels);
    else   % fewer sites than channels
        txt = sprintf("OK: probe %d ch on '%s' (%d ch); %d channel(s) have no site", ...
            nProbe, d.Name, d.NumChannels, d.NumChannels - numel(unique(rows)));
    end
    obj.ProbeCheckLabel.Text = txt + exTxt + ".";
    obj.ProbeCheckLabel.FontColor = [0 0.5 0];
    hw = reshape(double(d.ChannelNumbers), 1, []);
    if ~match.remapped && numel(hw) == d.NumChannels && ~isequal(hw, 0:numel(hw) - 1)
        % Channels were disabled or reordered at acquisition and the sites could not be matched by
        % channel number (the recording has numbers the probe lacks): the chanMap is read as rows.
        obj.ProbeCheckLabel.Text = replace(txt, "OK:", "CHECK:") + exTxt + ...
            ". The recording's channel numbers are not 0.." + (numel(hw) - 1) + ...
            " and not all on the probe, so its chanMap is read as rows: check that each site is on its channel.";
        obj.ProbeCheckLabel.FontColor = [0.75 0.45 0];
    end
end
end


function [n, info] = probeChannelCount(pf)
%probeChannelCount  Return n_chan (else numel(chanMap)) and a short summary.
n = NaN;
try
    probe = jsondecode(fileread(pf));
catch ME
    info = "invalid JSON: " + string(ME.message);
    return
end
% A chanMap can never have more sites than total channels, so an n_chan that
% is missing or smaller than numel(chanMap) (e.g. written from a 0-based map's
% max index) is bogus -- fall back to the map length.
nMap = NaN;
if isfield(probe, 'chanMap'); nMap = numel(probe.chanMap); end
if isfield(probe, 'n_chan');  n = double(probe.n_chan);     end
if ~isnan(nMap); n = max([n, nMap], [], 'omitnan'); end
parts = strings(0,1);
if isfield(probe, 'chanMap'); parts(end+1) = "chanMap: " + numel(probe.chanMap); end
if isfield(probe, 'kcoords')
    parts(end+1) = "shanks: " + numel(unique(probe.kcoords));
end
info = strjoin(parts, "  |  ");
end


function drawProbeArrangement(P, pf, exclude, labels)
%drawProbeArrangement  Draw the probe file PF in ProbePicker P, as the ICA window draws a probe, its sites colored by kcoords group.
%   EXCLUDE (the probe file's channels, chanMap + 1, of the excluded recording channels): their sites white, crossed out.
%   LABELS: what is written beside each site (ProbePicker.Labels:
%   "channel", "kcoords", "both", "none"). When the probe has more than
%   one kcoords group, a shank's body whose sites are all in one group is
%   tinted that group's color. Without a chanMap, site i is recording
%   channel i.
P.Labels = labels;
try
    probe = jsondecode(fileread(pf));
catch
    P.setProbe([], "The probe file is not valid JSON.");
    return
end
if ~isstruct(probe) || ~isfield(probe, 'xc') || ~isfield(probe, 'yc') ...
        || isempty(probe.xc) || isempty(probe.yc)
    P.setProbe([], "The probe file has no site positions (xc, yc).");
    return
end
if ~isfield(probe, 'chanMap')
    probe.chanMap = (0:min(numel(probe.xc), numel(probe.yc)) - 1).';
end
P.setProbe(probe, "No site of this probe has a position and is connected.");
S = P.Sites;
if height(S) == 0; return; end

groups = unique(S.shank);
cmap = lines(numel(groups));
[on, g] = ismember(S.shank, groups);
siteColor = NaN(height(S), 3);   % NaN: white
siteColor(on, :) = cmap(g(on), :);
isExcl = ismember(S.channel, exclude);
siteColor(isExcl, :) = NaN;   % not sorted
bodyColor = NaN(numel(P.BodyChannels), 3);   % NaN: steel
if numel(groups) > 1
    for b = 1:numel(P.BodyChannels)
        k = unique(S.shank(ismember(S.channel, P.BodyChannels{b})));
        if isscalar(k) && any(groups == k); bodyColor(b, :) = cmap(groups == k, :); end
    end
end
P.paintGroups(siteColor, bodyColor);
P.crossOut(S.channel(isExcl));
end
