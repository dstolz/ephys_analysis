function v = onViewImpedance(obj)
%onViewImpedance  Open the active dataset's impedance file in an ImpedanceViewer (Dataset menu -> View impedance...).
%   The file is the one in the dataset's folder (a session folder the Copy
%   tab copied holds its recording's), else the one beside the folder
%   measured on the recording's day nearest its start
%   (ImpedanceViewer.fileFor). The impedances are drawn on the probe the
%   steps would use for the dataset (its own, a rule's or the default:
%   EphysPipeline.resolveProbe), as its file has it: every site, matched
%   to the file's channels by hardware number. A dataset without an
%   impedance file opens the window empty, saying so, with Open... to
%   choose one. V is the viewer ([] when no dataset is active).
%
%   See also ImpedanceViewer, readImpedance, impedanceFiles.
v = [];
d = obj.currentDataset();
if isempty(d)
    obj.alertNoProject("View impedance");
    return
end
probe = [];
pf = EphysPipeline.resolveProbe(obj.Config.Probe, d);
if pf ~= ""; probe = pf; end
try
    v = ImpedanceViewer(d.Folder, Time=d.AcqDate, Probe=probe, Dataset=d.Name, Parent=obj.Fig);
catch ME
    uialert(obj.Fig, "The impedance file of " + d.Name + " cannot be read: " + string(ME.message), "View impedance");
    return
end
if v.File == ""
    obj.setStatus("No impedance file for " + d.Name + ".", "Press Open... in the window to choose one.");
else
    obj.setStatus("Opened the impedance file of " + d.Name + ".", "");
end
end
