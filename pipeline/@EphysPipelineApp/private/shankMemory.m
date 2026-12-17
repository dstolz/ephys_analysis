function hidden = shankMemory(obj, row, pf, btns)
%shankMemory  The shanks a plot's Shanks row last hid on a probe, kept across sessions.
%   HIDDEN = shankMemory(OBJ, ROW, PF): the shanks last hidden on the
%   Shanks row ROW ("Artifacts": the Artifacts plot's, or "Visualize") for
%   the probe file PF ([] when none, or without PF). shankButtonRow starts
%   them off (Hidden).
%
%   shankMemory(OBJ, ROW, PF, BTNS) remembers the shanks of the row's
%   buttons BTNS that are off, after a toggle or All, and saves them at
%   once as the HiddenShanks preference (loadPreferences), so the next
%   session opens the row the same way.
%
%   A probe is known by its file's name, not its folder: the same probe
%   file copied or moved elsewhere keeps its shanks. Each row keeps its
%   own. A probe with every shank shown has no entry.
%
%   Used by setShankButtons (the Artifacts plot) and syncVizShanks (the
%   Visualize tab).
%
%   See also shankButtonRow, setShankButtons, syncVizShanks.

hidden = zeros(1, 0);
key = probeKey(pf);
if key == ""; return; end
m = obj.HiddenShanks.(row);
k = find(arrayfun(@(e) string(e.probe) == key, m), 1);
if nargin < 4
    if ~isempty(k); hidden = reshape(double(m(k).hidden), 1, []); end
    return
end

btns = btns(isvalid(btns));
if ~isempty(btns)
    hidden = [btns(~[btns.Value]).UserData];
end
m(k) = [];
if ~isempty(hidden)
    m(end + 1) = struct('probe', char(key), 'hidden', double(hidden));
end
obj.HiddenShanks.(row) = m;
try
    AppPrefs.setpref(obj.PrefGroup, 'HiddenShanks', obj.HiddenShanks);
catch
    % a preference that cannot be written: the row still works this session
end
end


function key = probeKey(pf)
% The probe file's name, the same however its path is spelled.
key = "";
pf = string(pf);
if ismissing(pf) || strtrim(pf) == ""; return; end
[~, n, e] = fileparts(pf);
key = lower(n + e);
end
