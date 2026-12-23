function tf = sameOnDisk(a, b)
%sameOnDisk  Whether two paths name the same file or folder on disk.
%   TF = sameOnDisk(A, B) is true when the canonical paths of A and B (. and
%   .. resolved, case ignored on Windows) are equal, or when the file system
%   says that both are one file or folder: a mapped drive and its \\server
%   path, a subst drive or a junction. What removes a file because a copy of
%   it exists elsewhere asks this first: a file is no copy of itself. A path
%   that does not exist is compared by its spelling alone.
%
%   See also copySessions, planLocalCleanup, runLocalCleanup.
arguments
    a (1,1) string
    b (1,1) string
end
a = canonical(a);
b = canonical(b);
if ispc
    tf = strcmpi(a, b);
else
    tf = strcmp(a, b);
end
if tf; return; end
try
    tf = logical(java.nio.file.Files.isSameFile(java.io.File(char(a)).toPath(), java.io.File(char(b)).toPath()));
catch
    tf = false;   % one of them is not there, or cannot be asked
end
end


function p = canonical(p)
%canonical  P absolute (a relative one taken from pwd), . and .. resolved.
if isempty(regexp(p, '^([A-Za-z]:[\\/]|[\\/])', 'once'))
    p = fullfile(pwd, p);
end
try
    p = string(char(java.io.File(char(p)).getCanonicalPath()));
catch
    p = strip(replace(p, "/", filesep), 'right', filesep);
end
end
