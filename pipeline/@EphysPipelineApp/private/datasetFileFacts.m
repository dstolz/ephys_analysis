function F = datasetFileFacts(d)
%datasetFileFacts  What dataset D's files say of how far it is processed.
%   F = datasetFileFacts(D) reads what the Dataset boxes say of D beyond
%   what D holds in memory (datasetPickerItems), and what the Project
%   table's Sorting cell and status filter say (refreshDatasetsTable, which
%   reads it for every dataset it lists and keeps it: datasetFacts):
%     trialSource  trialSource(D, true): "epsych2", "epocs" or ""
%     events       its digital lines are kept in <Name>_events.mat
%                  (EphysDataset.digitalEvents: Load or Prefetch ticked on
%                  the Trials tab, the precompute's pairing step)
%     ica          an ICA model is kept in <Name>_ica.mat (prepareICA: ICA
%                  components..., Fit ticked, the precompute)
%     artifacts    an automatic artifact detection is recorded
%                  (Processing.artifacts) and its cache, when it names one,
%                  is there (<Name>_artifacts.json: a run, the precompute)
%     sort         the sort in use (sortingStruct): there (its folder holds
%                  params.py), missing (a pinned folder that is not there
%                  now), source ("auto" | "manual": pinned), good (good
%                  units by the labels in use, EphysDataset.labelCounts; NaN
%                  when not known), curated (phy changed it: the labels in
%                  use are phy's, or a save labeled, merged or split a
%                  cluster, EphysDataset.phyStatus)
%     signals, spikes, nwb
%                  the step's output is there: the files its Processing
%                  record names (toMat, spikesToMat, exportNWB)
%   The files in the output folder are answered by one listing of it: a
%   share answers a listing faster than a check per file.
%
%   See also datasetFacts, datasetPickerItems, refreshDatasetsTable.
F = struct('trialSource', "", 'events', false, 'ica', false, 'artifacts', false, ...
    'sort', struct('there', false, 'missing', false, 'source', "auto", 'good', NaN, 'curated', false), ...
    'signals', false, 'spikes', false, 'nwb', false);
F.trialSource = trialSource(d, true);

out = string(d.outputFolder());
names = strings(0, 1);
if out ~= ""
    L = dir(out);   % none when the folder is not there yet
    names = lower(string({L(~[L.isdir]).name})).';
end
F.events = ismember(lower(d.Name + "_events.mat"), names);
F.ica = ismember(lower(d.Name + "_ica.mat"), names);

s = d.sortingStruct();
F.sort.source = s.source;
F.sort.missing = s.results_dir ~= "" && ~s.exists;
if s.exists
    F.sort.there = true;
    n = EphysDataset.labelCounts(s.results_dir);
    F.sort.good = n.good;
    F.sort.curated = n.source == "phy" || EphysDataset.phyStatus(s.results_dir).modified;
end

P = d.Processing;
F.artifacts = recorded(P.artifacts, out, names);
F.signals = recorded(P.signals, out, names);
F.spikes = recorded(P.spikes, out, names);
F.nwb = recorded(P.nwb, out, names);
end


function tf = recorded(r, out, names)
%recorded  Whether the output a Processing record R describes is there:
%   every file it names (file, or files), from the listing NAMES of the
%   output folder OUT when it is there, else asked of the disk. A record
%   that names no file (a detection kept nowhere) counts as there.
tf = false;
if isempty(r) || ~isstruct(r); return; end
f = strings(1, 0);
if isfield(r, 'file')
    f = string(r.file);
elseif isfield(r, 'files')
    f = string(r.files);
end
f = reshape(f(f ~= ""), 1, []);
tf = true;
for x = f
    [p, n, e] = fileparts(x);
    if out ~= "" && EphysDataset.pathKey(string(p)) == EphysDataset.pathKey(out)
        tf = ismember(lower(string(n) + e), names);
    else
        tf = isfile(x);
    end
    if ~tf; return; end
end
end
