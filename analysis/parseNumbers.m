function v = parseNumbers(txt, name, opts)
%parseNumbers  Numbers typed in a field: "1:4", "1 3", "[-1 -0.5]", "1, 2", "1:2:7" (blank = []); never eval.
%   V = parseNumbers(TXT, NAME) reads TXT as a row of numbers: single
%   values and ranges a:b or a:step:b, apart by spaces, commas or
%   semicolons, brackets ignored. Blank text gives [] (= all, or none, as
%   a settings file gives it back). Anything else raises
%   parseNumbers:BadValue, its message starting with NAME (the field's
%   name), e.g. 'Channels: "x" is not a number or a range a:b.'. So does a
%   range that holds no number, such as one typed backwards ("32:17"): it
%   would read as blank, all.
%   ErrorId=ID raises ID instead (the dataset browser's
%   EphysDatasetBrowser:BadValue).
%
%   numbersText writes a row back so that parseNumbers reads it again.
%
%   See also numbersText, EphysDatasetBrowser, ProbePickDialog.
arguments
    txt
    name (1,1) string = "Value"
    opts.ErrorId (1,1) string = "parseNumbers:BadValue"
end
t = strtrim(string(txt));
v = [];   % blank: [] (= all / none), as a settings file gives it back
if t == ""; return; end
v = zeros(1, 0);
t = regexprep(t, '[\[\]\(\)]', ' ');
t = regexprep(t, '[,;]', ' ');
t = regexprep(t, '\s*:\s*', ':');
parts = split(strtrim(t));
for p = reshape(parts(parts ~= ""), 1, [])
    q = split(p, ":");
    x = str2double(q);
    if any(isnan(x)) || ~isreal(x) || numel(q) > 3 || (numel(q) > 1 && any(isinf(x)))
        error(char(opts.ErrorId), '%s: "%s" is not a number or a range a:b.', name, p);
    end
    switch numel(q)
        case 1; r = x;
        case 2; r = x(1):x(2);
        case 3; r = x(1):x(2):x(3);
    end
    if isempty(r)
        error(char(opts.ErrorId), '%s: the range "%s" holds no number: write its low end first, e.g. 17:32.', name, p);
    end
    v = [v r]; %#ok<AGROW>
end
end
