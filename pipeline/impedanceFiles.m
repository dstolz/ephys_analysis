function [files, times] = impedanceFiles(folder, opts)
%impedanceFiles  The Intan impedance files (*_impedance.csv) in a folder, with when each was measured.
%   [FILES, TIMES] = impedanceFiles(FOLDER) lists the files directly in
%   FOLDER whose names end in _impedance.csv (any letter case), the files
%   Intan RHX writes when its impedances are saved, oldest first: FILES
%   their full paths and TIMES when each was measured, both columns. The
%   time is the one in the name, <anything>_<yyMMdd>_<HHmmss>_impedance.csv
%   (SUBJ-ID-1172_261211_152800_impedance.csv: 2026-12-11 15:28:00), else
%   the file's modified time. A FOLDER that is not a folder has none.
%
%   [FILES, TIMES] = impedanceFiles(FOLDER, Near=T) gives, for each time in
%   T, the file measured on T's day that is nearest to T, before or after
%   it ("" and NaT when that day has none, or T is NaT). RHX saves the
%   impedances either just before a recording or just after it, so a
%   recording's own measurement is the one of its day nearest its start.
%   FILES and TIMES then have one row per element of T.
%
%   Examples
%     [f, t] = impedanceFiles("S:/RIG3_Backup_2025/intan_files/Data/SUBJ-ID-1172");
%     f = impedanceFiles(fileparts(ds.Folder), Near=ds.AcqDate);
%
%   findCopySessions pairs each recording with its impedance file this way,
%   and copySessions copies it into the session folder.
%
%   See also readImpedance, ImpedanceViewer, findCopySessions, copySessions.

arguments
    folder (1,1) string
    opts.Near datetime = datetime.empty(0, 1)
end

files = strings(0, 1);
times = NaT(0, 1);
if isfolder(folder)
    D = dir(folder);
    D = D(~[D.isdir] & endsWith({D.name}, '_impedance.csv', 'IgnoreCase', true));
    files = strings(numel(D), 1);
    times = NaT(numel(D), 1);
    for k = 1:numel(D)
        files(k) = string(fullfile(D(k).folder, D(k).name));
        times(k) = measuredAt(D(k));
    end
    [times, order] = sort(times);
    files = files(order);
end

if isempty(opts.Near)
    return
end
t = opts.Near(:);
t.TimeZone = '';
near = strings(numel(t), 1);
nearT = NaT(numel(t), 1);
for k = 1:numel(t)
    if isnat(t(k)); continue; end
    same = find(dateshift(times, 'start', 'day') == dateshift(t(k), 'start', 'day'));
    if isempty(same); continue; end
    [~, j] = min(abs(times(same) - t(k)));
    near(k) = files(same(j));
    nearT(k) = times(same(j));
end
files = near;
times = nearT;
end


function t = measuredAt(d)
%measuredAt  The time in the name (_yyMMdd_HHmmss_impedance.csv), else the file's modified time.
tok = regexpi(d.name, '_(\d{6})_(\d{6})_impedance\.csv$', 'tokens', 'once');
t = NaT;
if ~isempty(tok)
    try
        t = datetime([tok{1} tok{2}], 'InputFormat', 'yyMMddHHmmss');
        if string(t, 'yyMMddHHmmss') ~= string([tok{1} tok{2}])
            t = NaT;   % 31 September and the like roll over: not a date
        end
    catch
        t = NaT;
    end
end
if isnat(t)
    t = datetime(d.datenum, 'ConvertFrom', 'datenum');
end
t.Format = 'default';
end
