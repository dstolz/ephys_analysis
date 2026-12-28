function [values, names, ok, formats] = parseNameTokens(name, pattern)
%parseNameTokens  Extract named tokens from a dataset / file name.
%   [VALUES, NAMES, OK, FORMATS] = parseNameTokens(NAME, PATTERN) matches the
%   whole NAME (a file stem, no extension) against PATTERN and returns the
%   token names (string row, in pattern order), their text VALUES (string
%   row, "" when NAME does not match), whether it matched, and each token's
%   datetime-style FORMATS (e.g. "yyMMdd"; "" for free-text and regex tokens).
%
%   PATTERN is literal text with tokens in braces:
%     {Token}            any text (as short as possible)
%     {Token:yyMMdd}     a datetime-style format: runs of the letters
%     {Token:yyyy-MM-dd} y M d H h m s, each matching that many digits,
%                        optionally joined by separators (any characters
%                        other than letters and digits, matched literally)
%     {Token:regex}      any other format is used as a regular expression
%     *                  any text that is not kept (e.g. a trailing suffix)
%   Token names must be valid MATLAB identifiers and unique.
%
%   Default (Project.NamePattern): "{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"
%   splits "SUBJ-ID-1245_260916_143015" into SubjectID = "SUBJ-ID-1245",
%   Date = "260916", Time = "143015". A fixed prefix written as literal text,
%   "SUBJ-ID-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}", leaves SubjectID = "1245".
%   Open Ephys session folders ("SUBJ-ID-1245_2026-09-16_14-30-15", with an
%   optional appended text) match "{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*".
%   Unit labels use the SubjectID, Date and Time tokens (see
%   EphysDataset.nameIdentity).
%
%   A stitched dataset is named after its first recording ("<name>_stitched",
%   "<name>_stitched2"; stitchRecordings): its tokens are that recording's,
%   whatever the pattern, so its units carry the same subject and start.
%
%   NAMES = parseNameTokens("", PATTERN) just lists the tokens; an invalid
%   pattern throws parseNameTokens:BadPattern.

arguments
    name (1,1) string
    pattern (1,1) string
end

[expr, names, formats] = compilePattern(pattern);
values = strings(1, numel(names));
ok = false;
if isempty(names)
    return
end
tok = regexp(regexprep(name, '_stitched\d*$', ''), expr, 'tokens', 'once');
if isempty(tok); tok = regexp(name, expr, 'tokens', 'once'); end
if ~isempty(tok)
    ok = true;
    values = string(tok);
end
end


function [expr, names, formats] = compilePattern(pattern)
names = string.empty(1, 0);
formats = string.empty(1, 0);
expr = "^";
p = char(pattern);
i = 1;
lit = '';
while i <= numel(p)
    c = p(i);
    if c == '{'
        j = find(p(i+1:end) == '}', 1);
        if isempty(j)
            bad(pattern, "unclosed ""{""");
        end
        body = strtrim(p(i+1:i+j-1));
        i = i + j + 1;
        expr = expr + regexptranslate('escape', lit);
        lit = '';
        k = find(body == ':', 1);
        if isempty(k)
            tname = string(body); fmt = "";
        else
            tname = string(strtrim(body(1:k-1))); fmt = string(strtrim(body(k+1:end)));
        end
        if ~isvarname(tname)
            bad(pattern, sprintf("token name ""%s"" is not a valid identifier", tname));
        end
        if any(names == tname)
            bad(pattern, sprintf("token ""%s"" appears twice", tname));
        end
        names(end+1) = tname; %#ok<AGROW>
        formats(end+1) = ""; %#ok<AGROW>
        if fmt == ""
            expr = expr + "(.+?)";
        elseif ~isempty(regexp(fmt, '^[yMdHhms]+([^A-Za-z0-9]+[yMdHhms]+)*$', 'once'))
            expr = expr + "(" + dateRegex(fmt) + ")";
            formats(end) = fmt;
        else
            try
                regexp("", fmt, 'once');
            catch ME
                bad(pattern, sprintf("token ""%s"": %s", tname, ME.message));
            end
            expr = expr + "(" + stripCaptures(fmt) + ")";
        end
    elseif c == '}'
        bad(pattern, "unmatched ""}""");
    elseif c == '*'
        expr = expr + regexptranslate('escape', lit) + ".*?";
        lit = '';
        i = i + 1;
    else
        lit(end+1) = c; %#ok<AGROW>
        i = i + 1;
    end
end
expr = expr + regexptranslate('escape', lit) + "$";
end


function s = dateRegex(fmt)
%dateRegex  "yyyy-MM-dd" -> "\d{4}\-\d{2}\-\d{2}": digits per letter run,
%   separators literal.
runs = regexp(char(fmt), '[yMdHhms]+|[^yMdHhms]+', 'match');
s = "";
for k = 1:numel(runs)
    if any(runs{k}(1) == 'yMdHhms')
        s = s + sprintf("\\d{%d}", numel(runs{k}));
    else
        s = s + regexptranslate('escape', runs{k});
    end
end
end


function s = stripCaptures(fmt)
%stripCaptures  Make plain groups in a user regex non-capturing so token
%   positions stay aligned with the pattern's tokens.
s = regexprep(fmt, '(?<!\\)\((?!\?)', '(?:');
s = regexprep(s, '(?<!\\)\(\?<[A-Za-z]\w*>', '(?:');
end


function bad(pattern, why)
error('parseNameTokens:BadPattern', 'Invalid name pattern "%s": %s.', pattern, why);
end
