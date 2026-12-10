function found = useICSD()
%useICSD  Put the iCSD toolbox (iCSD_spline and its methods folder) on the MATLAB path when it is not.
%   FOUND = useICSD() returns true when the iCSD toolbox is on the path:
%   its four methods (iCSD_spline, iCSD_delta, iCSD_step, iCSD_standard)
%   and the functions of its methods folder they call (F_delta). When it is
%   not, it looks for a folder that holds iCSD_spline.m and
%   methods/F_delta.m in, in order: the folder the environment variable
%   ICSD_DIR names (an explicit choice, so it wins), the copy bundled in
%   this repository (toolboxes/iCSD), and a checkout named iCSD beside this
%   repository's folder. Where it finds one it adds that folder and its
%   methods folder (only those two) and returns whether the toolbox is now
%   found. It does nothing, and returns the answer, when the toolbox is
%   already there.
%
%   The iCSD toolbox (the CSDplotter methods of Pettersen, Devor, Ulbert,
%   Dale & Einevoll 2006, J Neurosci Methods 154:116, as the fork
%   https://github.com/dstolz/iCSD packages them; GNU GPL version 2 or
%   later, see THIRD_PARTY_NOTICES.md) is bundled in toolboxes/iCSD, so
%   this finds it without any setup. The bundled copy keeps the inversion
%   matrices it caches in tempdir (folder ephys_analysis_iCSD), never in
%   the repository. icsdEstimate calls this before it says the toolbox is
%   missing.
%
%   See also icsdEstimate, csdEstimator, usePicard.

found = hasICSD();
if found; return; end
here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
env = string(getenv("ICSD_DIR"));
candidates = string.empty(1, 0);
if strlength(env) > 0
    candidates = env;
end
candidates = [candidates, string(fullfile(repo, "toolboxes", "iCSD")), ...
    string(fullfile(fileparts(repo), "iCSD"))];
for c = candidates
    if strlength(c) > 0 && isfile(fullfile(c, "iCSD_spline.m")) && isfile(fullfile(c, "methods", "F_delta.m"))
        addpath(char(c), char(fullfile(c, "methods")));
        found = hasICSD();
        if found; return; end
    end
end
end


function tf = hasICSD()
%hasICSD  True when the four iCSD methods and the methods folder are on the path.
names = ["iCSD_spline" "iCSD_delta" "iCSD_step" "iCSD_standard" "F_delta"];
tf = all(arrayfun(@(n) any(exist(n, 'file') == [2 6]), names));
end
