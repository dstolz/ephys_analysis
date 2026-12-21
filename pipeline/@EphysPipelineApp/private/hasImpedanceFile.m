function tf = hasImpedanceFile(d)
%hasImpedanceFile  Whether dataset D has an Intan impedance file.
%   The file ImpedanceViewer opens for D (ImpedanceViewer.fileFor): one in
%   D's folder (a session folder the Copy tab copied holds its own), else
%   one beside it measured on the recording's day. A folder that cannot be
%   listed has none. It lists D's folder, and its parent when D's has none.
%
%   The Tools panel's Impedance button (syncToolsPanel) and the Project
%   table's Has impedance status box (refreshDatasetsTable) ask it.
%
%   See also ImpedanceViewer.fileFor, impedanceFiles.
try
    tf = ImpedanceViewer.fileFor(d.Folder, d.AcqDate) ~= "";
catch
    tf = false;
end
end
