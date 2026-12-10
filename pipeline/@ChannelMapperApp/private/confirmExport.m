function ok = confirmExport(obj, verb)
%confirmExport  Before a button writes a probe .json: a chain, a probe design, and its problems accepted.
%   OK = confirmExport(OBJ, VERB) says why not (status line, alert) and
%   returns false when there is no chain or no probe design; with problems
%   it asks "<VERB> anyway?" first. VERB names the action: "Export", "Save".
ok = false;
R = obj.Result;
if isempty(R)
    obj.setStatus('Choose a package and a headstage first.', true);
    return
end
if all(isnan(R.Table.X))
    uialert(obj.Fig, 'The probe file needs site positions: choose a probe design in panel 1 first.', 'No probe design');
    return
end
if ~isempty(R.Problems)
    anyway = verb + " anyway";
    answer = uiconfirm(obj.Fig, sprintf('The chain has %d problem(s), the first:\n\n%s\n\n%s? Sites that reach no recorded channel are left out.', ...
        numel(R.Problems), R.Problems(1), anyway), verb + " with problems", ...
        'Options', {char(anyway), 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
    if answer ~= anyway
        return
    end
end
ok = true;
end
