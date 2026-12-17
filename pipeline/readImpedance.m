function [T, info] = readImpedance(file)
%readImpedance  Read an Intan impedance file (.csv) into a table, one row per channel.
%   [T, INFO] = readImpedance(FILE) reads the .csv Intan RHX (and the older
%   RHD2000 interface) writes when its impedances are saved:
%
%     Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms),...
%     A-000,A-000,Port A,1,3.51e+05,-72,1.10e+05,4.77e-10
%
%   T has one row per channel, in the file's order:
%     Channel         string, the native channel name ("A-000")
%     Name            string, its custom name (the native name unless renamed in RHX)
%     Port            string ("Port A")
%     Enabled         logical, whether the channel was switched on in RHX
%                     when the impedances were saved (a disabled channel is
%                     still measured, but a recording made then leaves it out)
%     Magnitude       double, the impedance magnitude (ohms)
%     Phase           double, its phase (degrees)
%     SeriesR         double, the series RC equivalent's R (ohms)
%     SeriesC         double, the series RC equivalent's C (farads)
%     HardwareNumber  double, the channel's 0-based hardware number, the
%                     number a probe map's chanMap holds for it: the number
%                     in the native name ("A-012" is 12), as IntanReader
%                     numbers a recording's channels. When the names repeat
%                     a number (ports A and B both have A-000 and B-000), the
%                     channels are numbered by their position in the file,
%                     0, 1, 2, ..., as a recording of every one of them is
%   A column the file lacks is NaN ("" for text; Enabled true).
%
%   INFO has File (the full path), Frequency (Hz, the frequency the
%   magnitude and phase were measured at, from the column header; NaN when
%   it does not say), Time (when the impedances were measured: impedanceFiles'
%   time for the file) and NumberedBy ("name" or "position", how
%   HardwareNumber was found).
%
%   Errors with readImpedance:NotFound when FILE is not a file, and with
%   readImpedance:NotImpedance when it has no Channel Number or Impedance
%   Magnitude column.
%
%   Example
%     [T, info] = readImpedance("SUBJ-ID-1172_261211_152800_impedance.csv");
%     median(T.Magnitude(T.Enabled)) / 1e3        % kOhm
%
%   See also impedanceFiles, ImpedanceViewer, IntanReader.channelNumbersFor.

arguments
    file (1,1) string
end
if ~isfile(file)
    error('readImpedance:NotFound', 'Impedance file not found: %s', file);
end
D = dir(file);
file = string(fullfile(D.folder, D.name));

io = detectImportOptions(file, 'FileType', 'text', 'Delimiter', ',', 'VariableNamingRule', 'preserve');
heads = string(io.VariableNames);
col = @(prefix) find(startsWith(strtrim(heads), prefix, 'IgnoreCase', true), 1);
cChan = col("Channel Number");
cMag = col("Impedance Magnitude");
if isempty(cChan) || isempty(cMag)
    error('readImpedance:NotImpedance', ...
        '%s is not an Intan impedance file: it has no "Channel Number" or "Impedance Magnitude" column.', file);
end
cols = struct('Channel', cChan, 'Name', col("Channel Name"), 'Port', col("Port"), 'Enabled', col("Enabled"), ...
    'Magnitude', cMag, 'Phase', col("Impedance Phase"), 'SeriesR', col("Series RC equivalent R"), ...
    'SeriesC', col("Series RC equivalent C"));
text = ["Channel" "Name" "Port"];
for f = string(fieldnames(cols)).'
    c = cols.(f);
    if isempty(c); continue; end
    if ismember(f, text)
        io = setvartype(io, io.VariableNames{c}, 'string');
    else
        io = setvartype(io, io.VariableNames{c}, 'double');
    end
end
R = readtable(file, io);
n = height(R);

T = table('Size', [n 8], 'VariableTypes', ["string" "string" "string" "logical" "double" "double" "double" "double"], ...
    'VariableNames', ["Channel" "Name" "Port" "Enabled" "Magnitude" "Phase" "SeriesR" "SeriesC"]);
for f = string(fieldnames(cols)).'
    c = cols.(f);
    if isempty(c)
        if ismember(f, text)
            T.(f) = strings(n, 1);
        elseif f == "Enabled"
            T.(f) = true(n, 1);
        else
            T.(f) = NaN(n, 1);
        end
        continue
    end
    v = R{:, c};
    if ismember(f, text)
        v(ismissing(v)) = "";
        T.(f) = strtrim(v);
    elseif f == "Enabled"
        T.(f) = ~(v == 0);   % NaN (blank) counts as enabled
    else
        T.(f) = v;
    end
end
T.Name(T.Name == "") = T.Channel(T.Name == "");

nums = EphysReader.trailingNumbers(T.Channel);
numberedBy = "name";
w = warning('off', 'EphysReader:ChannelNumbersNotUnique');
restore = onCleanup(@() warning(w));
hw = IntanReader.channelNumbersFor(T.Channel, file);
if n > 0 && ~isequal(hw, nums)
    numberedBy = "position";
end
T.HardwareNumber = reshape(double(hw), [], 1);

freq = NaN;
tok = regexp(char(heads(cMag)), 'at\s+([\d.]+)\s*(k?)Hz', 'tokens', 'once', 'ignorecase');
if ~isempty(tok)
    freq = str2double(tok{1}) * (1 + 999 * strcmpi(tok{2}, 'k'));
end
[f, t] = impedanceFiles(D.folder);
t = t(f == file);
if isempty(t)   % a name impedanceFiles does not list (no _impedance.csv): the file's time
    t = datetime(D.datenum, 'ConvertFrom', 'datenum');
end
info = struct('File', file, 'Frequency', freq, 'Time', t(1), 'NumberedBy', numberedBy);
end
