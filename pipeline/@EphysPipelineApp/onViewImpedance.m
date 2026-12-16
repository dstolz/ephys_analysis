function v = onViewImpedance(obj, idx)
%onViewImpedance  Open datasets' impedance files in ImpedanceViewer windows.
%   onViewImpedance(obj) opens the active dataset's (Dataset menu -> View
%   impedance...); onViewImpedance(obj, IDX) each of datasets IDX, a
%   window each, cascaded (the Tools panel's Impedance button). The file
%   is the one in the dataset's folder (a session folder the Copy tab
%   copied holds its recording's), else the one beside the folder
%   measured on the recording's day nearest its start
%   (ImpedanceViewer.fileFor). The impedances are drawn on the probe the
%   steps would use for the dataset (its own, a rule's or the default:
%   EphysPipeline.resolveProbe), as its file has it: every site, matched
%   to the file's channels by hardware number. A dataset without an
%   impedance file opens the window empty, saying so, with Open... to
%   choose one. V: the viewers opened (empty when there is no dataset).
%
%   See also ImpedanceViewer, readImpedance, impedanceFiles,
%   EphysPipelineApp.onOpenTool.
arguments
    obj (1,1) EphysPipelineApp
    idx (1,:) double = obj.SelectedDatasetIdx
end
v = ImpedanceViewer.empty(1, 0);
if isempty(obj.Project) || isempty(idx) || any(idx < 1 | idx > obj.Project.NumDatasets)
    obj.alertNoProject("View impedance");
    return
end
found = strings(1, 0);
missing = strings(1, 0);
failed = strings(0, 1);
for i = idx
    d = obj.Project.Datasets(i);
    probe = [];
    pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
    if pf ~= ""; probe = pf; end
    try
        w = ImpedanceViewer(d.Folder, Time=d.AcqDate, Probe=probe, Dataset=d.Name, Parent=obj.Fig);
    catch ME
        failed(end + 1) = "The impedance file of " + d.Name + " cannot be read: " + string(ME.message); %#ok<AGROW>
        continue
    end
    step = 24 * mod(numel(v), 6);   % each window down and right of the last
    w.Fig.Position(1:2) = w.Fig.Position(1:2) + [step, -step];
    v(end + 1) = w; %#ok<AGROW>
    if w.File == ""
        missing(end + 1) = d.Name; %#ok<AGROW>
    else
        found(end + 1) = d.Name; %#ok<AGROW>
    end
end
if isscalar(v) && isscalar(missing)
    obj.setStatus("No impedance file for " + missing + ".", "Press Open... in the window to choose one.");
elseif isscalar(v)
    obj.setStatus("Opened the impedance file of " + found + ".", "");
elseif ~isempty(v)
    s = sprintf("Opened the impedance files of %d dataset(s).", numel(found));
    if ~isempty(missing)
        s = s + sprintf(" No impedance file for %d: %s.", numel(missing), strjoin(missing, ", "));
    end
    obj.setStatus(s, "");
end
if ~isempty(failed)
    uialert(obj.Fig, strjoin(failed, newline), "View impedance");
end
end
