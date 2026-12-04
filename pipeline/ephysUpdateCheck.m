function u = ephysUpdateCheck(info, opts)
%ephysUpdateCheck  Whether GitHub has a newer version of this code than the one running.
%   U = ephysUpdateCheck() compares this copy (ephysVersion) with the main
%   branch of the repository on GitHub and returns a struct with
%     State     "newer"   GitHub's main has commits this copy lacks (or,
%                         without git, a higher release number)
%               "current" nothing on GitHub is newer
%               "unknown" GitHub could not be asked or could not tell
%     Behind    commits on GitHub's main that this copy lacks (NaN when
%               unknown)
%     Latest    the release number on GitHub's main (VERSION), read only
%               when it is newer ("" otherwise)
%     Message   one line saying so, for the apps' startup window
%   No file changes: nothing is fetched or pulled.
%
%   U = ephysUpdateCheck(INFO) uses INFO from ephysVersion instead of asking
%   git again. The apps' startup window (AppSplash) asks once a session, on
%   a thread of the backgroundPool, and passes INFO in: git cannot run there.
%
%   Options:
%     Repo     "owner/name" on GitHub (default "dstolz/ephys_analysis")
%     Branch   the branch compared with (default "main")
%     Timeout  seconds to wait for GitHub (default 5)
%
%   The commit is compared by GitHub's compare API; a copy without git (a
%   zip download) compares the VERSION file's release number instead. A
%   commit that is not on GitHub (one not pushed) is "unknown". Offline, or
%   past GitHub's limit of 60 unauthenticated requests an hour, it is
%   "unknown" too.
%
%   See also ephysVersion, AppSplash.
arguments
    info struct = ephysVersion()
    opts.Repo (1,1) string = "dstolz/ephys_analysis"
    opts.Branch (1,1) string = "main"
    opts.Timeout (1,1) double {mustBePositive} = 5
end
u = struct('State', "unknown", 'Behind', NaN, 'Latest', "", ...
    'Message', "Could not reach GitHub to check for a newer version.");
web = weboptions('Timeout', opts.Timeout, 'HeaderFields', ["Accept" "application/vnd.github+json"]);

if info.Commit ~= ""
    url = sprintf("https://api.github.com/repos/%s/compare/%s...%s?per_page=1", opts.Repo, info.Commit, opts.Branch);
    try
        r = webread(url, web);
    catch err
        if contains(err.identifier, "HTTP404") || contains(err.message, "404")
            u.Message = "Could not check GitHub for a newer version: this commit is not on GitHub.";
        end
        return
    end
    % base = this commit, head = the branch: ahead_by is what the branch has that this copy lacks
    if ~isfield(r, 'ahead_by'); return; end
    u.Behind = double(r.ahead_by);
    if u.Behind == 0
        u.State = "current";
        u.Message = "This is the latest version on GitHub.";
        return
    end
    u.State = "newer";
    u.Latest = remoteVersion(opts, web);
    commits = sprintf("%d commit%s", u.Behind, repmat('s', 1, u.Behind ~= 1));
    if u.Latest ~= "" && newerRelease(u.Latest, info.Version)
        u.Message = "A newer version (" + u.Latest + ") is on GitHub: " + commits + " newer. Update with git pull.";
    else
        u.Message = "A newer version is on GitHub: " + commits + " newer. Update with git pull.";
    end
    return
end

% no git: compare the release numbers
if info.Version == ""
    u.Message = "Could not check GitHub for a newer version: the version of this copy is not known.";
    return
end
latest = remoteVersion(opts, web);
if latest == ""; return; end
if newerRelease(latest, info.Version)
    u.State = "newer";
    u.Latest = latest;
    u.Message = "A newer version (" + latest + ") is on GitHub. Download it from github.com/" + opts.Repo + ".";
else
    u.State = "current";
    u.Message = "Version " + info.Version + " is the latest on GitHub.";
end
end


function v = remoteVersion(opts, web)
%remoteVersion  The VERSION file of the branch on GitHub ("" when it cannot be read or is not a.b.c).
v = "";
try
    web.ContentType = 'text';
    t = strtrim(string(webread(sprintf("https://raw.githubusercontent.com/%s/%s/VERSION", opts.Repo, opts.Branch), web)));
    if ~isempty(regexp(t, '^\d+\.\d+\.\d+$', 'once')); v = t; end
catch
end
end


function tf = newerRelease(a, b)
%newerRelease  Release number A ("major.minor.patch") is higher than B; false when either is not one.
tf = false;
pa = str2double(split(a, "."));
pb = str2double(split(b, "."));
if numel(pa) ~= 3 || numel(pb) ~= 3 || any(isnan([pa; pb])); return; end
d = pa - pb;
k = find(d, 1);
tf = ~isempty(k) && d(k) > 0;
end
