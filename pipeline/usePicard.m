function found = usePicard()
%usePicard  Put Picard's MATLAB code (picard.m) on the MATLAB path when it is not.
%   FOUND = usePicard() returns true when picard is on the path. When it is
%   not, it looks for the folder that holds picard.m in, in order: the
%   folder the environment variable PICARD_DIR names (that folder itself,
%   or its matlab_octave folder when it names a checkout of the
%   repository), the matlab_octave folder of a checkout named picard
%   beside this repository's folder, and of one next to the folder above
%   that. Where it finds one it adds that folder (only that folder) and
%   returns whether picard is now found. It does nothing, and returns the
%   answer, when picard is already there.
%
%   Picard (Ablin, Cardoso & Gramfort; BSD 3-clause) is not bundled: get it
%   from https://github.com/pierreablin/picard. icaFit calls this before it
%   says Picard is missing; EphysPipelineConfig.validate does too.
%
%   See also icaFit, useCarasLabDB, addpath_nogit.

found = hasPicard();
if found; return; end
here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
env = string(getenv("PICARD_DIR"));
candidates = string.empty(1, 0);
if strlength(env) > 0
    candidates = [env, fullfile(env, "matlab_octave")];
end
candidates = [candidates, string(fullfile(fileparts(repo), "picard", "matlab_octave")), ...
    string(fullfile(fileparts(fileparts(repo)), "picard", "matlab_octave"))];
for c = candidates
    if strlength(c) > 0 && isfile(fullfile(c, "picard.m"))
        addpath(char(c));
        found = hasPicard();
        if found; return; end
    end
end
end


function tf = hasPicard()
%hasPicard  True when picard (an M- or P-file) is on the path.
tf = any(exist('picard', 'file') == [2 6]);
end
