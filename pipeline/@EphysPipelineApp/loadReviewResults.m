function loadReviewResults(obj)
%loadReviewResults  Parse a sorted-output folder and populate the Review tab.
%   Any sort in phy's files: Kilosort4's, or a SpikeInterface sorter's
%   (runSpikeInterface writes them in Kilosort4's layout). The summary
%   names the sorter (the run's settings.json, else the folder's name) and
%   where the unit groups come from, and Use this sort turns on for a sort
%   that is not the dataset's own (showReviewSorts). Reads the .npy + .tsv outputs once, derives per-unit summary
%   statistics (spike counts, firing rates, peak channel, shank, position,
%   amplitude, contamination, notes, mean waveform), caches them in
%   obj.ReviewData, fills the summary label and units table, and draws the
%   plots. Selecting a unit later only re-renders from the cache (see
%   renderReviewPlots). The units' quality metrics come from
%   EphysDataset.unitQuality (the active dataset's sort) or unitQualityOf
%   (any other, without SNR), through the folder's quality_metrics.json when
%   it is current; the QC column judges them by the criteria above the table
%   (Sorting.Quality). A folder belonging to the active dataset is read with
%   its identity, so units carry their full labels ("su042_1255_260908T1039");
%   any other folder gives "<class><id>" labels. Notes typed in the Notes
%   column are saved by onReviewNoteEdited.
%
%   Firing rates are spike counts over the part of the recording the sort
%   covers (sortedSpan): Kilosort4 sorts from tmin to tmax (its
%   settings.json) and counts spike times from the recording's start; the
%   SpikeInterface sorters sort the whole .bin.
%
%   .npy files are read with the repository's small reader (READNPY, in
%   pipeline/); no external toolbox is required. Numeric arrays are assumed
%   little-endian, which is what Kilosort4 and SpikeInterface write on x86.

folder = strtrim(obj.ReviewFolderField.Value);
if isempty(folder)
    uialert(obj.Fig, "Select a sorted-output folder first.", "Review");
    return
end
% Tolerate pointing at the dataset folder above a kilosort4 run folder instead
% of the exact results dir (see EphysDataset.resolvePhyDir).
resolved = EphysDataset.resolvePhyDir(folder);
if ~strcmp(resolved, folder)
    folder = resolved;
    obj.ReviewFolderField.Value = folder;
end
if ~isfolder(folder)
    uialert(obj.Fig, sprintf("Not a folder:\n%s", folder), "Review");
    return
end
need = fullfile(folder, 'spike_clusters.npy');
if ~isfile(need)
    uialert(obj.Fig, sprintf(['No sorted output here (missing spike_clusters.npy):' ...
        newline '%s'], folder), "Review");
    return
end

dlg = uiprogressdlg(obj.Fig, "Title", "Review", ...
    "Message", "Reading the sorted output...", "Indeterminate", "on");
drawnow;
cleanup = onCleanup(@() closeIfValid(dlg));

try
    % One canonical reader for every consumer of sorted output. Every cluster
    % is shown here (IncludeNoise), labels prefer the phy curation file.
    [U0, ui, labelNote, nativeNames] = readReviewUnits(obj, folder);
    fs = U0.fs;
    [span, spanText] = sortedSpan(obj, folder, U0.durationSec);

    nCh = U0.nChannelsSorted;
    if ~isfinite(nCh); nCh = numel(ui.chanShanks); end
    chanShanks = ui.chanShanks;
    if numel(chanShanks) < nCh; chanShanks(end+1:nCh, 1) = 0; end

    R = struct();
    R.folder   = folder;
    R.sorter   = sorterOfSort(folder);   % "kilosort4", or a SpikeInterface sorter
    R.fs       = fs;
    R.span     = span;         % [start end] s of the recording the sort covers (NaN: unknown)
    R.spanText = spanText;
    R.durSec   = diff(span);
    R.nChan    = nCh;
    R.chanShanks = chanShanks;
    R.chanPos  = ui.chanPos;
    R.chanLabels = channelLabels(U0.channelMap, nCh, nativeNames);
    R.shankIDs = unique(chanShanks);
    R.nShank   = numel(R.shankIDs);
    R.clusterID = U0.unitId;
    R.unitLabel = U0.label;
    R.labelNote = labelNote;
    R.group    = U0.group;
    R.groupSource = U0.groupSource;
    R.notes    = U0.notes;
    R.nSpikes  = U0.nSpikes;
    R.firingRate = U0.nSpikes / R.durSec;   % per second of the sorted time
    R.peakChan = U0.ksChannel;
    R.recChan  = U0.channel;
    R.channelName = U0.channelName;
    R.shank    = U0.shank;
    R.x        = U0.x;
    R.y        = U0.y;
    R.ampUnit  = U0.amplitude;
    R.contam   = U0.contamPct;
    R.tms      = U0.templateTimeMs;
    R.wfFull   = U0.templateFull;
    R.spikeSec = double(ui.spikeSamples) / fs;
    R.spikeAmp = ui.spikeAmplitudes;
    R.spikeUnitIdx = ui.spikeUnitIdx;
    R.nGood    = sum(R.group == "good");
    R.nMua     = sum(R.group == "mua");
    dlg.Message = "Quality metrics...";
    [R.units, R.qualityNote] = reviewQuality(obj, folder, U0, ui);
    [S, err] = obj.gatherSortingSection();
    if err ~= ""; S = obj.Config.Sorting; end
    R.qc = judgeUnits(R.units, S.Quality);

    obj.ReviewData = R;
    stylePhyButton(obj.ReviewPhyButton, folder);   % green "Open in phy (curated)" once curated
    obj.ReviewSelectedUnit = 0;
    obj.ReviewSpikeWaves = struct([]);
    syncReviewShanks(obj);   % the Shanks row: kept on the same probe, else every shank on

    fillSummary(obj, R);
    obj.showReviewSorts(folder);
    obj.showReviewUnits();   % in the table's remembered sort, no row selected
    obj.renderReviewPlots();

    obj.setStatus(sprintf("Loaded the %s sort: %d unit(s) (good %d, mua %d).", ...
        EphysDataset.sorterLabel(R.sorter), numel(R.clusterID), R.nGood, R.nMua), ...
        "Click a unit row to focus its waveform and stats.");
catch ME
    closeIfValid(dlg);
    uialert(obj.Fig, sprintf("Failed to load results:\n%s", ME.message), "Review");
    rethrow(ME);
end
end


%% ---------------------------------------------------------------------------
function fillSummary(obj, R)
%fillSummary  Compose the aggregate-stats text block.
U = numel(R.clusterID);
lines = strings(0, 1);
if U > 0 && R.units.datasetKey(1) ~= ""
    lines(end+1) = "Dataset : " + R.units.datasetKey(1);
    lines(end+1) = "Labels  : <class><id>_" + extractAfter(R.unitLabel(1), "_");
else
    lines(end+1) = "Folder  : " + string(R.folder);
    lines(end+1) = "Labels  : <class><id> only (" + R.labelNote + ")";
end
switch R.groupSource
    case "phy";            groups = "groups curated in phy";
    case "kilosort";       groups = "groups Kilosort4's (KSLabel)";
    case "spikeinterface"; groups = "groups by the good-unit criteria (SILabel)";
    otherwise;             groups = "no groups";
end
lines(end+1) = "Sorter  : " + EphysDataset.sorterLabel(R.sorter) + "; " + groups;
lines(end+1) = sprintf("Fs      : %g kHz", R.fs / 1000);
if isfinite(R.durSec)
    lines(end+1) = sprintf("Sorted  : %s (%.1f to %.1f s%s)", durStr(R.durSec), R.span(1), R.span(2), R.spanText);
end
lines(end+1) = sprintf("Channels: %d   Shanks: %d", R.nChan, R.nShank);
lines(end+1) = "";
lines(end+1) = sprintf("Total units : %d", U);
lines(end+1) = sprintf("  good=%d  mua=%d  other=%d", R.nGood, R.nMua, U - R.nGood - R.nMua);
lines(end+1) = sprintf("Total spikes: %s", commaSep(sum(R.nSpikes)));
if isfinite(R.durSec)
    lines(end+1) = sprintf("Mean rate   : %.1f Hz/unit (over the sorted time)", mean(R.firingRate, 'omitnan'));
end
if isfield(R, 'qc') && R.qc.has
    lines(end+1) = sprintf("Quality     : %d of %d unit(s) meet the criteria (QC)", nnz(R.qc.pass), U);
elseif isfield(R, 'qualityNote') && R.qualityNote ~= ""
    lines(end+1) = "Quality     : not computed: " + R.qualityNote;
end
lines(end+1) = "";
lines(end+1) = "Units per shank:";
for s = 1:R.nShank
    sid = R.shankIDs(s);
    m = R.shank == sid;
    lines(end+1) = sprintf("  shank %g : %d  (good %d)", sid, sum(m), ...
        sum(m & R.group == "good"));   %#ok<AGROW>
end
obj.ReviewSummaryLabel.Text = lines;
end


function [U, note] = reviewQuality(obj, folder, U0, ui)
%reviewQuality  The units with their quality metrics (EphysDataset.unitQuality), or as read.
%   The active dataset's sort: ds.unitQuality (the sort's .bin length, else
%   the recording's; the recording's noise for SNR). Any other folder:
%   unitQualityOf on the length of the .bin its settings.json names, without
%   SNR. Both use the folder's quality_metrics.json when it is current. A
%   failure leaves the units as read; NOTE says why.
U = U0; note = "";
try
    d = obj.currentDataset();
    if ~isempty(d) && ownsFolder(d, folder)
        U = d.unitQuality(U0, ui);
        return
    end
    S = readJsonFile(fullfile(folder, 'settings.json'), ErrorOnFail=false);
    total = NaN;
    if isstruct(S) && all(isfield(S, {'filename', 'n_chan_bin', 'fs'}))
        total = round(binSeconds(S) * U0.fs);
    end
    if ~(total > 0)
        note = "the length of the sorted recording is unknown (no .bin, not the active dataset's sort)";
        return
    end
    U = EphysDataset.unitQualityOf(U0, ui, NumSamples=total, NumSamplesSource="the sorted .bin");
catch ME
    note = string(ME.message);
end
end


function [U0, ui, note, names] = readReviewUnits(obj, folder)
%readReviewUnits  Units in FOLDER, with the active dataset's identity when it owns FOLDER.
%   NAMES: that dataset's native channel names (none for any other folder).
note = "not the active dataset's sort";
names = strings(1, 0);
d = obj.currentDataset();
if ~isempty(d) && ownsFolder(d, folder)
    try
        [U0, ui] = d.readSortedUnits(ResultsDir=folder, IncludeNoise=true, FullTemplates=true);
        note = "";
        names = string(d.NativeNames);
        return
    catch ME
        if ~startsWith(string(ME.identifier), "EphysDataset:unitIdentity:")
            rethrow(ME);
        end
        note = string(ME.message);
    end
end
[U0, ui] = EphysDataset.readPhyUnits(folder, IncludeNoise=true, FullTemplates=true);
end


function [span, txt] = sortedSpan(obj, folder, lastSpike)
%sortedSpan  The part of the recording the sort in FOLDER covers, [start end] s.
%   Kilosort4 sorts from tmin to tmax (the run's settings.json; 0 and the
%   end by default), and its spike times count from the recording's start
%   (its io.py adds tmin back), so the sort covers tmin to min(tmax,
%   duration). The duration is the active dataset's when FOLDER is its
%   sort, else that of the .bin the settings name; without either, the
%   last spike (LASTSPIKE, s) ends the span and TXT says so. NaN when
%   nothing gives an end past tmin.
S = readJsonFile(fullfile(folder, 'settings.json'), ErrorOnFail=false);
tmin = 0;
tmax = Inf;
dur = NaN;
if isstruct(S)
    if isfield(S, 'tmin') && isnumeric(S.tmin) && isscalar(S.tmin) && S.tmin > 0; tmin = double(S.tmin); end
    if isfield(S, 'tmax') && isnumeric(S.tmax) && isscalar(S.tmax) && S.tmax > 0; tmax = double(S.tmax); end
end
d = obj.currentDataset();
if ~isempty(d) && ownsFolder(d, folder) && d.Duration > 0
    dur = d.Duration;
elseif isstruct(S) && all(isfield(S, {'filename', 'n_chan_bin', 'fs'}))
    dur = binSeconds(S);
end
txt = "";
tEnd = min(tmax, dur);
if ~(tEnd > tmin)
    tEnd = min(tmax, lastSpike);
    txt = "; to the last spike: the recording's length is unknown";
end
span = [tmin tEnd];
if ~(tEnd > tmin); span = [NaN NaN]; end
end


function sec = binSeconds(S)
%binSeconds  Seconds of recording in the .bin that Kilosort4 settings S name (NaN: unknown).
sec = NaN;
f = dir(char(string(S.filename)));
if ~isscalar(f); return; end
dtype = "int16";
if isfield(S, 'data_dtype'); dtype = string(S.data_dtype); end
switch dtype
    case {"int16", "uint16"}; bytes = 2;
    case {"int32", "uint32", "float32"}; bytes = 4;
    case "float64"; bytes = 8;
    otherwise; return
end
sec = f.bytes / (double(S.n_chan_bin) * bytes) / double(S.fs);
end


function tf = ownsFolder(d, folder)
%ownsFolder  FOLDER is the dataset's folder, output folder or pinned SortingDir, or under one.
f = lower(EphysProject.normalizeKey(folder));
roots = [string(d.Folder), string(d.outputFolder()), d.SortingDir];
roots = lower(EphysProject.normalizeKey(roots(roots ~= "")));
tf = any(f == roots) || any(startsWith(f, roots + "/"));
end


function lbl = channelLabels(channelMap, nCh, names)
%channelLabels  Each sorted channel's name ("A-012"), else its recording channel number.
lbl = strings(nCh, 1);
n = min(nCh, numel(channelMap));
rec = channelMap(1:n);
lbl(1:n) = string(rec);
ok = find(isfinite(rec) & rec >= 1 & rec <= numel(names));
ok = ok(names(rec(ok)) ~= "");
lbl(ok) = names(rec(ok));
end


%% --- small helpers ---------------------------------------------------------
function s = durStr(sec)
s = char(string(seconds(sec), 'hh:mm:ss'));
end


function s = commaSep(n)
s = regexprep(sprintf('%d', round(n)), '\d(?=(\d{3})+$)', '$0,');
end


function closeIfValid(dlg)
if ~isempty(dlg) && isvalid(dlg); close(dlg); end
end

