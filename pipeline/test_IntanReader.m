function test_IntanReader()
%test_IntanReader  Verification suite for the Intan reader (IntanReader, read_Intan_RHD2000_file_modified).
%   Writes small RHD2000 recordings with the synthetic writers - every data
%   block layout (60 / 128 samples per block, unsigned / signed timestamps,
%   aux, supply, temperature, ADC, digital inputs and outputs, disabled
%   channels, the software notch) and every layout on disk (traditional,
%   one-file-per-signal, one-file-per-channel) - and checks: a whole-file
%   read decodes every signal as written; a truncated last block is ignored
%   and no file is left open, errors included; window reads equal the rows
%   of a whole read at any offset, across files; readDigitalEvents equals
%   readData's events and the written lines, without reading the amplifier
%   data; the run helpers (EphysReader.highRuns / joinRuns / planWindows);
%   the one-file-per-channel digital file names (RHX and RHD2000 Interface)
%   and the warning for a missing one; the recording start (AcqDate) from
%   RHX names and from modification times, and the Epsych2 session it
%   matches; the streamPlan chunks (recording offsets, no short last
%   chunk); readData's KeepChannels / Precision; synthetic recordings
%   stamped as RHX leaves its files; the software notch of files before
%   version 3.0 (IntanReader.notchFilter against Intan's per-sample loop,
%   kept here as intanNotchLoop, its speed-up, the state carried from file
%   to file, the lead-in, and every read of a recording longer than the
%   lead-in, toBin included, against the loop run over the whole recording);
%   a channel switched off, or on, during a recording (the recording's
%   channels are those every file holds; the reads, DroppedChannels, the
%   warning, the manifest and the .bin); digital lines that differ between
%   the files, and a first file without data.
%
%   Usage:  test_IntanReader

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('IntanReader_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
mkdir(root);
cleanup = onCleanup(@() rmdirQuiet(root));

nPass = 0; nFail = 0;
    function check(cond, msg)
        if cond
            nPass = nPass + 1;
            fprintf('  PASS: %s\n', msg);
        else
            nFail = nFail + 1;
            fprintf(2, '  FAIL: %s\n', msg);
            LegacySuiteTest.checkFailed(msg);   % one failure per check in run_all_tests' report
        end
    end
    function id = errorId(fcn)
        id = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
        end
    end
    function id = lastWarningId(fcn)
        lastwarn('');
        fcn();
        [~, id] = lastwarn();
    end

rng(21);

%% ---- 1. whole-file reads: every block layout -------------------------------------
fprintf('\n== 1. whole-file reads: every block layout ==\n');
base = struct('nAmp', 3, 'nBlocks', 6, 'spb', 128, 'Fs', 20000, 'version', [2 0], 'nAux', 0, ...
    'nSupply', 0, 'nTemp', 0, 'nAdc', 0, 'digOrders', 0, 'doutOrders', [], 'disabled', [], ...
    'boardMode', 0, 'notch', 0, 'firstTs', 0);
specs = { ...
    "v1.0: 60 samples a block, unsigned timestamps past 2^31", ...
        struct('version', [1 0], 'spb', 60, 'nBlocks', 40, 'firstTs', 2^32 - 3000, 'nAux', 2, 'digOrders', [0 1]); ...
    "v1.1: temperature sensors", struct('version', [1 1], 'spb', 60, 'nTemp', 2); ...
    "v1.2: signed timestamps, negative", struct('version', [1 2], 'spb', 60, 'firstTs', -500, 'nTemp', 1); ...
    "v1.3: board ADC in board mode 1", struct('version', [1 3], 'spb', 60, 'nAdc', 2, 'boardMode', 1); ...
    "v2.0: aux, supply, temperature, ADC (mode 13), 16 inputs, 2 outputs, disabled channels", ...
        struct('nAux', 3, 'nSupply', 2, 'nTemp', 1, 'nAdc', 3, 'boardMode', 13, 'digOrders', 0:15, ...
        'doutOrders', [0 3], 'disabled', [2 5]); ...
    "v3.0 (RHX): inputs at bits 1..6, ADC in board mode 0", ...
        struct('version', [3 0], 'nAux', 3, 'nAdc', 1, 'digOrders', 1:6, 'firstTs', 12345); ...
    "no digital inputs", struct('digOrders', []); ...
    "v2.0 with the 60 Hz software notch (applied)", struct('notch', 2, 'nBlocks', 20); ...
    "v3.0 with the notch set (RHX saved it filtered: not applied)", struct('version', [3 0], 'notch', 2)};
layoutFiles = strings(1, 0);
for k = 1:size(specs, 1)
    s = base;
    for f = string(fieldnames(specs{k, 2})).'
        s.(f) = specs{k, 2}.(f);
    end
    folder = fullfile(root, sprintf('layout%d', k));
    mkdir(folder);
    file = fullfile(folder, sprintf('lay%d.rhd', k));
    F = writeLayout(file, s);
    D = read_Intan_RHD2000_file_modified(file, Verbosity="silent");
    bad = decodedAsWritten(D, F);
    check(isempty(bad), specs{k, 1} + ": every signal as written" + failed(bad));
    r = IntanReader(folder);
    r.refreshMetadata();
    n = s.nBlocks * s.spb;
    a = randi([0 n - 70]); m = randi([1 70]);
    plan = r.streamPlan();
    check(r.supportsRandomAccess() && isequal(r.readChunkUV(plan(1)), D.amplifier_data.') ...
        && isequal(r.readWindowUV(a, m), D.amplifier_data(:, a + (1:m)).'), ...
        specs{k, 1} + ": chunk and window reads equal the whole read");
    layoutFiles(end+1) = file; %#ok<AGROW>
end
D = read_Intan_RHD2000_file_modified(layoutFiles(5), Verbosity="silent");
check(numel(D.amplifier_channels) == 3 && isequal(string({D.amplifier_channels.native_channel_name}), ["A-000" "A-001" "A-002"]), ...
    'disabled channels are skipped (their records carry no samples)');

%% ---- 2. truncated last block, bad file, no file left open ---------------------------
fprintf('\n== 2. truncated last block, bad file, open files ==\n');
open0 = openedFiles();
tf = fullfile(root, 'trunc'); mkdir(tf);
copyfile(layoutFiles(5), fullfile(tf, 'cut.rhd'));
fid = fopen(fullfile(tf, 'cut.rhd'), 'a'); fwrite(fid, uint8(1:100)); fclose(fid);
Dw = read_Intan_RHD2000_file_modified(layoutFiles(5), Verbosity="silent");
Dt = read_Intan_RHD2000_file_modified(fullfile(tf, 'cut.rhd'), Verbosity="silent");
check(isequal(Dt.amplifier_data, Dw.amplifier_data) && isequal(Dt.board_dig_in_data, Dw.board_dig_in_data) ...
    && isequal(Dt.t_amplifier, Dw.t_amplifier), 'a truncated last block is ignored: the whole blocks read as before');
rt = IntanReader(tf);
lastwarn('');
evalc('rt.refreshMetadata();');                             % the warning text is captured, not shown
[~, id] = lastwarn();
check(strcmp(id, 'IntanReader:refreshMetadata:PartialBlock') && rt.PerFile.numDataBlocks == 6, ...
    'refreshMetadata warns and counts the whole blocks');
ws = warning('off', 'IntanReader:refreshMetadata:PartialBlock');
Et = rt.readDigitalEvents();
warning(ws);
check(isequal(rt.readWindowUV(0, 768), Dw.amplifier_data.') && Et.nSamples == 768, ...
    'window reads and readDigitalEvents work on the truncated file');
bf = fullfile(root, 'bad.rhd');
fid = fopen(bf, 'w'); fwrite(fid, uint32(12345), 'uint32'); fwrite(fid, zeros(1, 64)); fclose(fid);
check(strcmp(errorId(@() read_Intan_RHD2000_file_modified(bf, Verbosity="silent")), ...
    'read_Intan_RHD2000_file_modified:BadMagic'), 'a file that is not RHD2000 is refused with an identifier');
check(isequal(sort(openedFiles()), sort(open0)), 'no file is left open, after a read or an error');
movefile(fullfile(tf, 'cut.rhd'), fullfile(tf, 'cut2.rhd'));
check(isfile(fullfile(tf, 'cut2.rhd')), 'the files read can be renamed (not locked)');

%% ---- 3. window reads over a multi-file recording ----------------------------------------
fprintf('\n== 3. window reads across files ==\n');
Fs = 20000;
fa = fullfile(root, 'multi');
names = ["rec_260101_100000.rhd" "rec_260101_100001.rhd" "rec_260101_100002.rhd" "rec_260101_100003.rhd"];
blocks = [5 0 7 3];                                          % the second file holds no data block
N = sum(blocks) * 128;
W = zeros(1, N, 'uint16');
W(600:700) = 1;                                              % bit 0 across the file 1 | file 3 boundary (640)
W(1530:1540) = bitor(W(1530:1540), 8);                       % bit 3 across the file 3 | file 4 boundary (1536)
W(end - 2:end) = bitor(W(end - 2:end), 8);
R = writeTraditional(fa, names, blocks, 128, Fs, W, 'DigInNames', ["p" "q"], 'DigInOrders', [0 3], ...
    'AuxRaw', 3, 'Version', [3 0]);
ra = IntanReader(fa);
ra.refreshMetadata();
ws = warning('off', 'IntanReader:readData:NoData');
full = ra.readData();
warning(ws);
X = 0.195 * (double(R.amp.') - 32768);
check(isequal(full.amplifier, X), 'readData: the recording as written (the empty file adds nothing)');
wins = [0 1; 0 N; 635 10; 1530 12; N - 5 10; N 3; 100 0; 639 1; 640 1];
wins = [wins; [randi([0 N - 1], 20, 1), randi([1 400], 20, 1)]];
ok = true;
for k = 1:size(wins, 1)
    a = wins(k, 1); m = wins(k, 2);
    ok = ok && isequal(ra.readWindowUV(a, m), X(a + 1 : min(a + m, N), :));
end
check(ra.supportsRandomAccess() && ok, sprintf('%d windows equal the rows of the whole read (across files, clipped at the end, empty)', size(wins, 1)));
plan = ra.streamPlan();
check(isequal([plan.sampleOffset], [0 640 640 1536]) && isequal([plan.nSamples], [640 0 896 384]), ...
    'rhd chunks carry their recording offsets');
check(isequal(ra.readChunkUV(plan(3)), X(641:1536, :)) && isempty(ra.readChunkUV(plan(2))), ...
    'readChunkUV reads one file (empty for a file without data)');
ps = ra.streamPlan(Files=[names(4) names(1) "nope.rhd"]);
check(isequaln([ps.sampleOffset], [1536 0 NaN]), ...
    'a Files subset keeps each file''s recording offset (NaN for a file not in the recording)');
% pre-v3 files with the software notch: one stream over the files (section 11)
fb = fullfile(root, 'notch');
Wb = uint16(randi([0 1], 1, 70 * 60));
Rb = writeTraditional(fb, ["n_a.rhd" "n_b.rhd"], [40 30], 60, 25000, Wb, 'Version', [1 0], 'NotchMode', 1);
rb = IntanReader(fb);
rb.refreshMetadata();
Xb = intanLoopRows(0.195 * (double(Rb.amp) - 32768), 25000, 50);   % Intan's loop over the recording
fb1 = read_Intan_RHD2000_file_modified(fullfile(fb, 'n_a.rhd'), Verbosity="silent");
check(near(rb.readWindowUV(2350, 200), Xb(2351:2550, :)) && near(rb.readWindowUV(17, 5), Xb(18:22, :)) ...
    && near(rb.readData().amplifier, Xb) && near(fb1.amplifier_data.', Xb(1:2400, :)), ...
    'notch-filtered (pre-3.0) files: windows and readData equal Intan''s loop run over the recording as one file');

%% ---- 4. readDigitalEvents: the events readData gives, without the amplifier data ------
fprintf('\n== 4. readDigitalEvents ==\n');
% one-file-per-signal: lines at bits 0, 7 and 15
fs = fullfile(root, 'signal_rec');
mkdir(fs);
ns = 9000;
writeInfoRHD(fullfile(fs, 'info.rhd'), 3, Fs, 0, DigInNames=["x" "y" "z"], DigInOrders=[0 7 15], ...
    DigInNative=["DIGITAL-IN-01" "DIGITAL-IN-08" "DIGITAL-IN-16"], Version=[3 0]);
As = int16(randi([-3000 3000], 3, ns));
writeDat(fullfile(fs, 'amplifier.dat'), As, 'int16');
Ws = zeros(1, ns, 'uint16'); Ws(1:10) = 1; Ws(4000:4100) = 128; Ws(ns - 20:ns) = bitor(Ws(ns - 20:ns), 32768);
writeDat(fullfile(fs, 'digitalin.dat'), Ws, 'uint16');
% one-file-per-channel, RHX file names
fc = fullfile(root, 'channel_rhx');
mkdir(fc);
writeInfoRHD(fullfile(fc, 'info.rhd'), 2, Fs, 0, DigInNames=["p" "q"], DigInOrders=[0 3], ...
    DigInNative=["DIGITAL-IN-01" "DIGITAL-IN-04"], Version=[3 0]);
Ac = int16(randi([-3000 3000], 2, ns));
for c = 1:2; writeDat(fullfile(fc, sprintf('amp-A-%03d.dat', c - 1)), Ac(c, :), 'int16'); end
p = zeros(1, ns, 'uint16'); p(50:60) = 1; p(ns) = 1;
q = zeros(1, ns, 'uint16'); q(1:3) = 1; q(5000:5999) = 1;
writeDat(fullfile(fc, 'board-DIGITAL-IN-01.dat'), p, 'uint16');
writeDat(fullfile(fc, 'board-DIGITAL-IN-04.dat'), q, 'uint16');
cases = { ...
    "traditional, 4 files (one empty), lines across file boundaries", fa, {W, [0 3]}; ...
    "traditional, v1.0 files with the notch", fb, {Wb, 0}; ...
    "one-file-per-signal, lines at bits 0 / 7 / 15", fs, {Ws, [0 7 15]}; ...
    "one-file-per-channel, RHX file names", fc, {[p; q], []}};
for k = 1:size(cases, 1)
    r = IntanReader(cases{k, 2});
    r.refreshMetadata();
    nProg = 0;
    E = r.readDigitalEvents(ProgressFcn=@(varargin) progress());
    ws = warning('off', 'IntanReader:readData:NoData');
    d = r.readData(KeepChannels=1, Precision="single");
    warning(ws);
    Eref = struct('events', d.events, 'Fs', d.Fs, 'nSamples', size(d.amplifier, 1), ...
        'digInNames', string(d.digInNames), 'digInNativeNames', string(d.digInNativeNames));
    words = cases{k, 3}{1}; bits = cases{k, 3}{2};
    truth = true;
    keys = string(fieldnames(E.events)).';
    for j = 1:numel(keys)
        if isempty(bits)
            x = words(j, :) > 0;
        else
            x = bitget(words, bits(j) + 1) > 0;
        end
        truth = truth && isequal(E.events.(keys(j)), refRuns(x) / r.Fs);
    end
    check(isequal(E, Eref) && truth && numel(keys) == numel(r.DigInNames) && nProg == max(1, r.NumFiles * (k <= 2)), ...
        cases{k, 1} + ": the events readData gives, and the lines as written");
end
    function progress()
        nProg = nProg + 1;
    end

%% ---- 5. the run helpers ------------------------------------------------------------------
fprintf('\n== 5. run helpers ==\n');
x = rand(1, 20000) > 0.97;
x(1:3) = true; x(end) = true;
x(5000:5100) = true;                                         % a run the block cuts go through
cuts = unique([0, sort(randi(19999, 1, 30)), 5000, 5050, 5101, 20000]);
parts = cell(1, numel(cuts) - 1);
for k = 1:numel(cuts) - 1
    parts{k} = EphysReader.highRuns(x(cuts(k) + 1 : cuts(k + 1)), cuts(k));
end
ref = refRuns(x);
check(isequal(EphysReader.highRuns(x), ref) && isequal(EphysReader.joinRuns(parts), ref) ...
    && isequal(EphysReader.highSegments(x, 1000), ref / 1000), ...
    'highRuns of blocks joined == highRuns of the whole == a diff-based reference');
check(isequal(EphysReader.highRuns(false(0, 1)), zeros(0, 2)) && isequal(EphysReader.highRuns(true(5, 1)), [1 5]) ...
    && isequal(EphysReader.joinRuns({}), zeros(0, 2)) && isequal(EphysReader.highSegments(zeros(4, 1), 10), zeros(0, 2)) ...
    && isequal(EphysReader.highRuns([0 2 0 1], 10), [12 12; 14 14]), 'edge cases: empty, all high, offsets, numeric input');
if license('test', 'Image_Toolbox') && exist('bwlabel', 'file')
    lab = bwlabel(x(:));
    u = unique(lab(lab > 0));
    old = [arrayfun(@(a) find(lab == a, 1, 'first'), u), arrayfun(@(a) find(lab == a, 1, 'last'), u)];
    check(isequal(old, ref), 'the same runs as the bwlabel code the readers used before');
end
w = uint16([0 1 2 32768 65535]);
check(isequal(EphysReader.wordBit(w, 0), logical([0 1 0 0 1])) && isequal(EphysReader.wordBit(w, 15), logical([0 0 0 1 1])) ...
    && ~any(EphysReader.wordBit(w, 16)), 'wordBit: bits 0..15; a bit a 16-bit word has not is never set');
[o1, l1] = EphysReader.planWindows(100, 30, 5);
[o2, l2] = EphysReader.planWindows(100, 30, 20);
[o3, l3] = EphysReader.planWindows(90, 30, 20);
[o4, l4] = EphysReader.planWindows(0, 30, 20);
[o5, l5] = EphysReader.planWindows(10, 30, 20);
[o6, l6] = EphysReader.planWindows(90, 30, 100);
check(isequal([o1; l1], [0 30 60 90; 30 30 30 10]) && isequal([o2; l2], [0 30 60; 30 30 40]) ...
    && isequal([o3; l3], [0 30 60; 30 30 30]) && isequal([o4; l4], [0; 0]) && isequal([o5; l5], [0; 10]) ...
    && isequal([o6; l6], [0 30 60; 30 30 30]), ...
    'planWindows: a leftover shorter than the minimum joins the window before it; full windows stay');

%% ---- 6. one-file-per-channel digital files ------------------------------------------------
fprintf('\n== 6. one-file-per-channel digital file names ==\n');
fo = fullfile(root, 'channel_din');                          % RHD2000 Interface names, by native_order
copyfile(fc, fo);
movefile(fullfile(fo, 'board-DIGITAL-IN-01.dat'), fullfile(fo, 'board-DIN-00.dat'));
movefile(fullfile(fo, 'board-DIGITAL-IN-04.dat'), fullfile(fo, 'board-DIN-03.dat'));
Ec = IntanReader(fc).readDigitalEvents();
Eo = IntanReader(fo).readDigitalEvents();
check(isequal(Eo, Ec) && isequal(Ec.digInNativeNames, ["DIGITAL-IN-01" "DIGITAL-IN-04"]), ...
    'board-<native name>.dat (RHX) and board-DIN-<order>.dat (RHD2000 Interface) read alike');
fm = fullfile(root, 'channel_missing');
copyfile(fc, fm);
delete(fullfile(fm, 'board-DIGITAL-IN-04.dat'));
rm = IntanReader(fm);
Em = [];                                                    % set by evalc (it cannot add a variable here)
lastwarn('');
evalc('Em = rm.readDigitalEvents();');                      % the warning text is captured, not shown
[~, id] = lastwarn();
check(strcmp(id, 'IntanReader:splitDigitalEvents:NoDigitalFile') && isequal(Em.digInNativeNames, "DIGITAL-IN-01") ...
    && isequal(string(fieldnames(Em.events)), "DIGITAL_IN_01") && isequal(Em.events.DIGITAL_IN_01, Ec.events.DIGITAL_IN_01), ...
    'a line without its file is left out, with a warning; the others are read');
ws = warning('off', 'IntanReader:splitDigitalEvents:NoDigitalFile');
dm = rm.readData(KeepChannels=1);
warning(ws);
check(isequal(dm.digInNativeNames, "DIGITAL-IN-01") && isfield(dm.events, 'DIGITAL_IN_01'), 'readData leaves it out too');
fn = fullfile(root, 'signal_nodig');
copyfile(fs, fn);
delete(fullfile(fn, 'digitalin.dat'));
rn = IntanReader(fn); %#ok<NASGU> read by evalc
En = [];
lastwarn('');
evalc('En = rn.readDigitalEvents();');
[~, id] = lastwarn();
check(strcmp(id, 'IntanReader:splitDigitalEvents:NoDigitalFile') && isempty(En.digInNames) && isempty(fieldnames(En.events)), ...
    'one-file-per-signal without digitalin.dat: no lines, with a warning');

%% ---- 7. the recording start (AcqDate) -----------------------------------------------------
fprintf('\n== 7. recording start ==\n');
check(IntanReader.nameTime("rat01_260922_100000") == datetime(2026, 9, 22, 10, 0, 0) ...
    && IntanReader.nameTime("subjA_260101T120000_260101_120004") == datetime(2026, 1, 1, 12, 0, 4) ...
    && isnat(IntanReader.nameTime("rec_001")) && isnat(IntanReader.nameTime("x_261399_250000")), ...
    'nameTime reads the trailing _yyMMdd_HHmmss RHX adds (NaT without a valid one)');
t0 = datetime(2026, 9, 22, 10, 0, 0);
f1 = fullfile(root, 'acq_rhx');
writeTraditional(f1, ["m1_260922_100000.rhd" "m1_260922_100001.rhd"], [2 2], 128, Fs, zeros(1, 512, 'uint16'));
setFileModifiedTime(fullfile(f1, "m1_260922_100000.rhd"), t0 + minutes(1));   % closed later than the name says
setFileModifiedTime(fullfile(f1, "m1_260922_100001.rhd"), t0 + minutes(2));
d1 = EphysDataset(f1);
check(d1.AcqDate == t0 && EphysReader.forFolder(string(f1)).AcqDate == t0, ...
    'traditional: the time in the first file''s RHX name (after a refresh and from discovery alone)');
f2 = fullfile(root, 'acq_plain');                             % dir gives file times to the second:
tA = datetime(2026, 9, 22, 9, 30, 0);                         % a start from them is good to 1 s
writeTraditional(f2, ["a.rhd" "b.rhd"], [100 50], 128, Fs, zeros(1, 150 * 128, 'uint16'));
setFileModifiedTime(fullfile(f2, "a.rhd"), tA + seconds(100 * 128 / Fs));            % RHX: stamped when closed
setFileModifiedTime(fullfile(f2, "b.rhd"), tA + seconds(150 * 128 / Fs));
d2 = EphysDataset(f2);
check(abs(seconds(d2.AcqDate - tA)) < 1 && abs(seconds(EphysReader.forFolder(string(f2)).AcqDate - tA)) < 1, ...
    'traditional without RHX names: the first file''s modification time less its duration');
f3 = fullfile(root, 'm2_260922_110000');
mkdir(f3);
writeInfoRHD(fullfile(f3, 'info.rhd'), 1, Fs);
writeDat(fullfile(f3, 'amplifier.dat'), int16(zeros(1, 2000)), 'int16');
setFileModifiedTime(fullfile(f3, 'amplifier.dat'), datetime(2026, 9, 22, 12, 0, 0));
check(EphysDataset(f3).AcqDate == datetime(2026, 9, 22, 11, 0, 0), 'split layout: the time in the folder''s RHX name');
% a one-hour split recording whose folder has no RHX name: amplifier.dat was
% closed at 11:00, so the recording started at 10:00 - its own Epsych2 session
% (09:59) matches, not the next animal's (11:05)
f4 = fullfile(root, 'splitrec');
mkdir(f4);
Fs4 = 100;
writeInfoRHD(fullfile(f4, 'info.rhd'), 1, Fs4);
writeDat(fullfile(f4, 'amplifier.dat'), int16(zeros(1, 3600 * Fs4)), 'int16');
t1 = datetime(2026, 9, 22, 10, 0, 0);
setFileModifiedTime(fullfile(f4, 'amplifier.dat'), t1 + hours(1));
d4 = EphysDataset(f4);
T = table(["own.mat"; "next.mat"], ["own"; "next"], [t1 - minutes(1); t1 + minutes(65)], ...
    'VariableNames', {'File', 'Stem', 'StartTime'});
m = matchEpsychSession(T, d4);
check(abs(seconds(d4.AcqDate - t1)) < 1 && m.file == "own.mat" && m.method == "time", ...
    'split layout without an RHX name: amplifier.dat''s time less the duration; the recording''s own session matches');

%% ---- 8. streamPlan: no short last chunk ---------------------------------------------------
fprintf('\n== 8. streamPlan chunks ==\n');
f5 = fullfile(root, 'plan_rec');
mkdir(f5);
writeInfoRHD(fullfile(f5, 'info.rhd'), 2, Fs);
A5 = int16(round(randn(2, 3 * Fs + 12) * 200));
writeDat(fullfile(f5, 'amplifier.dat'), A5, 'int16');
writeDat(fullfile(f5, 'digitalin.dat'), zeros(1, 3 * Fs + 12, 'uint16'), 'uint16');
d5 = EphysDataset(f5);
p5 = d5.streamPlan(MaxChunkSamples=Fs);
check(isequal([p5.sampleOffset], [0 Fs 2 * Fs]) && isequal([p5.nSamples], [Fs Fs Fs + 12]), ...
    'a 12-sample leftover joins the last chunk');
p6 = d5.streamPlan(MaxChunkSamples=Fs / 4);
check(numel(p6) == 12 && p6(end).nSamples == Fs / 4 + 12 && sum([p6.nSamples]) == 3 * Fs + 12, ...
    'chunk boundaries are otherwise unchanged');
if license('test', 'Signal_Toolbox')
    nl = [];
    id = '';
    try
        nl = d5.noiseLevels(Filter=true, MaxChunkSamples=Fs);
    catch ME
        id = ME.identifier;
    end
    check(isempty(id) && nl.nChunks == 3 && nl.nSamples == 3 * Fs + 12, ...
        'a filtered streaming pass (noiseLevels) runs where a 12-sample chunk made filtfilt fail');
end

%% ---- 9. readData: KeepChannels and Precision -----------------------------------------------
fprintf('\n== 9. readData KeepChannels / Precision ==\n');
ws = warning('off', 'IntanReader:readData:NoData');
k1 = ra.readData(KeepChannels=[3 1], Precision="single");
warning(ws);
check(isa(k1.amplifier, 'single') && isequal(k1.amplifier, single(X(:, [3 1]))) && isequal(k1.channelOrder, [3 1]) ...
    && isequal(k1.nativeNames, ["A-002" "A-000"]), 'traditional: the kept channels, in single');
rs = IntanReader(fs);
k2 = rs.readData(KeepChannels=[2 3], Precision="single");
k3 = rs.readData();
check(isequal(k2.amplifier, single(0.195 * double(As([2 3], :).'))) && isequal(k3.amplifier, 0.195 * double(As.')) ...
    && isequal(k2.events, k3.events), 'split: the kept channels, in single; the whole recording in double');

%% ---- 10. synthetic recordings are stamped as RHX leaves them -------------------------------
fprintf('\n== 10. synthetic recordings ==\n');
ws = warning('off', 'all');
g1 = fullfile(root, 'synth_trad');
S1 = makeSyntheticRecording(g1, Fs=5000, NumChannels=2, NumTrials=4, FileSeconds=4, SortedOutput=false, ...
    WriteManifest=false, Artifacts=false);
g2 = fullfile(root, 'synth_signal');
S2 = makeSyntheticRecording(g2, Format="one-file-per-signal", Fs=5000, NumChannels=2, NumTrials=4, ...
    SortedOutput=false, WriteManifest=false, Artifacts=false);
warning(ws);
if S1.fileTimesSet && S2.fileTimesSet
    mtime = @(p) datetime(getfield(dir(p), 'datenum'), 'ConvertFrom', 'datenum');
    ds1 = EphysDataset(g1);
    ends = arrayfun(@(f) mtime(fullfile(g1, f)), S1.files);
    starts = arrayfun(@(f) IntanReader.nameTime(extractBefore(f, ".rhd")), S1.files);
    dur = [ds1.PerFile.recordTime];
    check(all(abs(seconds(ends - starts - seconds(dur))) < 1.01) && ds1.AcqDate == S1.acqTime, ...
        'traditional: each file stamped at its end (its name has its start); AcqDate is the start');
    ds2 = EphysDataset(g2);
    tAmp = mtime(fullfile(g2, 'amplifier.dat'));
    check(abs(seconds(tAmp - S2.acqTime - seconds(S2.duration))) < 1 && abs(seconds(ds2.AcqDate - S2.acqTime)) < 1, ...
        'one-file-per-signal: amplifier.dat stamped at the end; AcqDate is the start');
else
    fprintf('  (stamping checks skipped: file times could not be set)\n');
end

%% ---- 11. the software notch filter (files before version 3.0) -----------------------------
fprintf('\n== 11. software notch filter ==\n');
% notchFilter against Intan's per-sample loop (intanNotchLoop, below): hum,
% noise and an offset on 4 channels, 3 s each
ok = true; firstTwo = true; hum = true;
for c = [30000 60; 20000 50; 1000 60].'
    FsN = c(1); f0 = c(2);
    tN = (0:3 * FsN - 1).' / FsN;
    x = 0.195 * round((200 * sin(2 * pi * f0 * tN + 2 * pi * rand(1, 4)) + 30 * randn(3 * FsN, 4) + 25) / 0.195);
    y = IntanReader.notchFilter(x, FsN, f0);
    ok = ok && near(y, intanLoopRows(x.', FsN, f0), 1e-9 * max(abs(x), [], 'all'));
    firstTwo = firstTwo && isequal(y(1:2, :), x(1:2, :));
    last = 2 * FsN + 1 : 3 * FsN;                            % the last second: whole cycles
    hum = hum && all(2 * abs(mean(y(last, :) .* exp(-2i * pi * f0 * tN(last)))) < 2);
end
check(ok && firstTwo, ['notchFilter: Intan''s loop to rounding (1e-9 of the signal) at 30 / 20 / 1 kHz, ' ...
    '60 and 50 Hz; the first two samples exactly']);
check(hum, 'notchFilter takes the hum out (200 uV to under 2 uV once the start has rung out)');

% the speed-up: the loop as read_Intan ran it (row by row of [nChan x nSamples])
% against notchFilter on the [nSamples x nChan] rows the readers hold
Xs = 0.195 * (double(randi([0 65535], 16, 2^18)) - 32768);
Xc = Xs.';
tLoop = inf; tFilt = inf;
for rep = 1:3
    Ys = Xs;
    tic; for k = 1:16; Ys(k, :) = intanNotchLoop(Ys(k, :), 30000, 60, 10); end; tLoop = min(tLoop, toc);
    tic; Yc = IntanReader.notchFilter(Xc, 30000, 60); tFilt = min(tFilt, toc);
end
check(near(Yc, Ys.', 1e-9 * max(abs(Xs), [], 'all')), ...
    'notchFilter on the readers'' [nSamples x nChan] rows equals the loop, 16 channels x 2^18 samples');
% faster only: the ratio depends on the machine (1.9x on a 4-core CI runner)
check(tLoop > tFilt, sprintf('notchFilter is faster than the loop: %.1fx (%.3f s against %.3f s, 16 channels x 2^18 samples)', ...
    tLoop / tFilt, tFilt, tLoop));

% two files: the state carried on joins them as one stream; the loop restarted
% at the second file (as read_Intan reads a file on its own) makes a step
x = 0.195 * round((150 * sin(2 * pi * 60 * (0:59999).' / 20000 + [0 1 2]) + 40 * randn(60000, 3)) / 0.195);
whole = IntanReader.notchFilter(x, 20000, 60);
[y1, z] = IntanReader.notchFilter(x(1:25000, :), 20000, 60);
y2 = IntanReader.notchFilter(x(25001:end, :), 20000, 60, z);
restart = intanLoopRows(x(25001:end, :).', 20000, 60);
check(near([y1; y2], whole) && near([y1; y2], intanLoopRows(x.', 20000, 60)) && isequal(size(z), [2 3]) ...
    && max(abs(restart(1:2000, :) - whole(25001:27000, :)), [], 'all') > 10, ...
    'two files with the final state carried on equal the loop over both as one; restarted, the second file steps');

% the lead-in: notchLeadIn rows on, any start gives the stream's rows
L = IntanReader.notchLeadIn(20000);
s = 5001;
fromS = IntanReader.notchFilter(x(s:end, :), 20000, 60);
check(abs(L / 20000 - 1.76) < 0.01 && near(fromS(L + 1:end, :), whole(s + L:end, :)) ...
    && ~near(fromS(round(L / 10), :), whole(s + round(L / 10) - 1, :)), ...
    sprintf('started %d rows (%.2f s) before them, rows equal the stream''s to rounding (a tenth of that is not enough)', ...
    L, L / 20000));

% a recording longer than the lead-in (1 kHz: 1760 rows; three files of 2400)
FsL = 1000;
fl = fullfile(root, 'notch_long');
nL = 3 * 40 * 60;
ampL = uint16(32768 + round((300 * sin(2 * pi * 60 * (0:nL - 1) / FsL + [0; 1; 2]) + 60 * randn(3, nL)) / 0.195));
writeRecording(fl, ["l_a.rhd" "l_b.rhd" "l_c.rhd"], ampL, [2400 2400 2400], FsL, [2 2 2]);
rl = IntanReader(fl);
rl.refreshMetadata();
XL = intanLoopRows(0.195 * (double(ampL) - 32768), FsL, 60);
plan = rl.streamPlan();
okChunks = numel(plan) == 3;
for k = 1:numel(plan)
    okChunks = okChunks && near(rl.readChunkUV(plan(k)), XL(plan(k).sampleOffset + (1:plan(k).nSamples), :));
end
wins = [0 10; 0 nL; 2395 10; 4790 30; 7000 200; 3000 1; 6000 1200; randi([0 nL - 1], 15, 1), randi([1 3000], 15, 1)];
okWins = true;
for k = 1:size(wins, 1)
    a = wins(k, 1); m = wins(k, 2);
    okWins = okWins && near(rl.readWindowUV(a, m), XL(a + 1 : min(a + m, nL), :));
end
check(okChunks && okWins, sprintf(['a recording longer than the lead-in: the file chunks and %d windows ' ...
    '(across files, far from the start) equal the loop over the recording as one file'], size(wins, 1)));
dAll = rl.readData();
dSub = rl.readData(Files=["l_c.rhd" "l_a.rhd"], KeepChannels=[3 1]);
check(near(dAll.amplifier, XL) && near(dSub.amplifier, XL([4801:7200, 1:2400], [3 1])), ...
    ['readData: every file goes on from the state the one before ended in; a file read without it ' ...
    '(Files) from the rows before it; KeepChannels']);
ds = EphysDataset(fl);
info = ds.toBin(ArtifactIntervals=zeros(0, 2), WriteMeta=false);
fid = fopen(info.filename, 'r');
B = fread(fid, [3, Inf], 'int16=>double');
fclose(fid);
check(isequal(size(B), [3 nL]) && max(abs(B - XL.' / 0.195), [], 'all') <= 0.5 + 1e-6, ...
    'toBin writes the stream, each sample to the nearest 0.195 uV step');

% a notch that changes between files starts again where it does
fm = fullfile(root, 'notch_mixed');
writeRecording(fm, ["m_a.rhd" "m_b.rhd" "m_c.rhd"], ampL, [2400 2400 2400], FsL, [2 0 2]);
rm = IntanReader(fm);
rm.refreshMetadata();
rawL = 0.195 * (double(ampL) - 32768);
XM = [intanLoopRows(rawL(:, 1:2400), FsL, 60); rawL(:, 2401:4800).'; intanLoopRows(rawL(:, 4801:end), FsL, 60)];
check(near(rm.readWindowUV(0, nL), XM) && near(rm.readWindowUV(4000, 3000), XM(4001:7000, :)) ...
    && near(rm.readData().amplifier, XM), ...
    'a file without the notch between two with it: unfiltered, and the next file starts the filter again');

%% ---- 12. the acquisition clock: a pause, dropped samples ---------------------------------
fprintf('\n== 12. timestamp gaps ==\n');
% three files, the second starting 9e6 samples (7.5 min) after the first ended
Fg = 20000; spbG = 128;
fg = fullfile(root, 'clock');
mkdir(fg);
nbG = [4 5 3]; nG = nbG * spbG;
startG = [0, nG(1) + 9e6, nG(1) + 9e6 + nG(2)];
ampG = uint16(randi([0 65535], 2, sum(nG)));
for k = 1:3
    idx = sum(nG(1:k-1)) + (1:nG(k));
    nm = sprintf('clock_%d.rhd', k);
    writeSyntheticRHD(fullfile(fg, nm), ampG(:, idx), zeros(1, nG(k)), Fg, spbG, 'FirstTimestamp', startG(k));
    setFileModifiedTime(fullfile(fg, nm), datetime(2026, 1, 1, 10, 0, k));
end
rg = IntanReader(fg);
lastwarn('');
evalc('rg.refreshMetadata();');                             % the warning text is captured, not shown
[msg, id] = lastwarn();
check(strcmp(id, 'IntanReader:TimestampGap') && contains(msg, '9000000') && contains(msg, 'clock_2.rhd'), ...
    'a file starting 9e6 samples after the one before ended warns IntanReader:TimestampGap, with the samples');
check(isscalar(rg.Gaps) && rg.Gaps.file == "clock_2.rhd" && rg.Gaps.row == nG(1) + 1 && rg.Gaps.samples == 9e6 ...
    && isnan(rg.PerFile(1).gapBefore) && rg.PerFile(2).gapBefore == 9e6 && rg.PerFile(3).gapBefore == 0 ...
    && all([rg.PerFile.numGaps] == 0) && rg.PerFile(2).firstTimestamp == startG(2) ...
    && rg.PerFile(2).endTimestamp == startG(2) + nG(2) && isequal(rg.metadataStruct().Gaps, rg.Gaps), ...
    'the jump is in Gaps (file, row, samples) and PerFile (firstTimestamp, endTimestamp, gapBefore)');
XG = 0.195 * (double(ampG.') - 32768);
check(isequal(rg.readWindowUV(nG(1) - 4, 8), XG(nG(1) - 3 : nG(1) + 4, :)) && rg.Duration == sum(nG) / Fg, ...
    'the rows stay the stored samples: read as contiguous across the pause');
lastwarn('');
ra.refreshMetadata();
[~, id] = lastwarn();
check(isempty(id) && isempty(ra.Gaps) && ra.PerFile(3).gapBefore == 0 && isnan(ra.PerFile(2).firstTimestamp) ...
    && all([ra.PerFile.numGaps] == 0), ...
    'files that continue the count (an empty file between them too) give no warning and no gap');

% jumps between the data blocks of one file: 200 samples missing at block 2, the clock back 50 at block 4
fd = fullfile(root, 'clock_drop');
mkdir(fd);
nD = 6 * spbG;
writeSyntheticRHD(fullfile(fd, 'drop.rhd'), uint16(randi([0 65535], 2, nD)), zeros(1, nD), Fg, spbG);
shiftStamps(fullfile(fd, 'drop.rhd'), 2, 200);
shiftStamps(fullfile(fd, 'drop.rhd'), 4, -50);
rd = IntanReader(fd);
lastwarn('');
evalc('rd.refreshMetadata();');
[~, id] = lastwarn();
check(strcmp(id, 'IntanReader:TimestampGap') && rd.PerFile.numGaps == 2 && isequal([rd.Gaps.row], [2 * spbG + 1, 4 * spbG + 1]) ...
    && isequal([rd.Gaps.samples], [200 -50]) && all([rd.Gaps.file] == "drop.rhd") && isnan(rd.PerFile.gapBefore), ...
    'a strided check of the block starts finds each jump inside a file (rows, samples; backwards too)');
lastwarn('');
evalc('read_Intan_RHD2000_file_modified(fullfile(fd, ''drop.rhd''));');
[~, id] = lastwarn();
lastwarn('');
read_Intan_RHD2000_file_modified(fullfile(fd, 'drop.rhd'), Verbosity="silent");
[~, idSilent] = lastwarn();
check(strcmp(id, 'read_Intan_RHD2000_file_modified:TimestampGap') && isempty(idSilent), ...
    'the whole-file reader warns about the gaps unless it is silent (the reader has already)');

% a split recording: time.dat is checked once, from its first and last stamp
fsig = fullfile(root, 'signal_rec');
nT = 9000;
ft = fullfile(root, 'signal_time');
copyfile(fsig, ft);
writeDat(fullfile(ft, 'time.dat'), int32(0:nT-1), 'int32');
rt1 = IntanReader(ft);
lastwarn('');
rt1.refreshMetadata();
[~, id] = lastwarn();
check(isempty(id) && isempty(rt1.Gaps) && rt1.PerFile.firstTimestamp == 0 && rt1.PerFile.endTimestamp == nT ...
    && rt1.PerFile.numGaps == 0, 'split: a contiguous time.dat gives no warning');
writeDat(fullfile(ft, 'time.dat'), int32([0:3999, 4300:nT + 299]), 'int32');   % 300 samples missing at row 4001
rt2 = IntanReader(ft);
lastwarn('');
evalc('rt2.refreshMetadata();');
[~, id] = lastwarn();
check(strcmp(id, 'IntanReader:TimestampGap') && isscalar(rt2.Gaps) && rt2.Gaps.row == 4001 && rt2.Gaps.samples == 300 ...
    && rt2.Gaps.file == "time.dat" && rt2.PerFile.numGaps == 1, 'split: a jump in time.dat is found and placed');

%% ---- 13. traditional streamPlan: bounded windows --------------------------------------------
fprintf('\n== 13. streamPlan windows of traditional files ==\n');
fw = fullfile(root, 'windows');
mkdir(fw);
nbW = [30 20]; FsW = 1000; nW = nbW * 128;
ampW = uint16(randi([0 65535], 3, sum(nW)));
for k = 1:2
    idx = sum(nW(1:k-1)) + (1:nW(k));
    writeSyntheticRHD(fullfile(fw, sprintf('w_%d.rhd', k)), ampW(:, idx), zeros(1, nW(k)), FsW, 128, ...
        'FirstTimestamp', sum(nW(1:k-1)));
    setFileModifiedTime(fullfile(fw, sprintf('w_%d.rhd', k)), datetime(2026, 1, 1, 10, 0, k));
end
rw = IntanReader(fw);
rw.refreshMetadata();
p0 = rw.streamPlan();
pw = rw.streamPlan(MaxChunkSamples=1000);
XW = 0.195 * (double(ampW.') - 32768);
okW = true;
for k = 1:numel(pw)
    okW = okW && isequal(rw.readChunkUV(pw(k)), XW(pw(k).sampleOffset + (1:pw(k).nSamples), :));
end
check(numel(p0) == 2 && isequal([p0.nSamples], nW) && p0(1).name == "w_1.rhd", ...
    'a file smaller than the chunk size is one chunk, named by the file');
check(isequal([pw.sampleOffset], [0 1000 2000 3840 4840]) && isequal([pw.nSamples], [1000 1000 1840 1000 1560]) ...
    && all([pw.kind] == "rhd") && okW, ...
    'MaxChunkSamples cuts a file into windows (a leftover under a second joins the last); each reads its own rows');
check(pw(3).name == "w_1.rhd samples 2001-3840" && pw(4).file == string(fullfile(fw, 'w_2.rhd')), ...
    'a window of a cut file is named by its samples in the file');
ps = rw.streamPlan(Files="w_2.rhd", MaxChunkSamples=1000);
check(isequal([ps.sampleOffset], [3840 4840]) && isequal([ps.nSamples], [1000 1560]), ...
    'a Files subset keeps the recording offsets of its windows');
pl2 = rl.streamPlan(MaxChunkSamples=1000);                   % the pre-3.0 notch files of section 11
okN = numel(pl2) == 6;
for k = 1:numel(pl2)
    okN = okN && near(rl.readChunkUV(pl2(k)), XL(pl2(k).sampleOffset + (1:pl2(k).nSamples), :));
end
check(okN, 'windows of notch-filtered files equal the loop over the recording (each starts the filter in the stream)');

%% ---- 14. digital events: the strided read, and the cache fingerprint -----------------------
fprintf('\n== 14. digital events: strided read, cache ==\n');
r5 = IntanReader(fileparts(layoutFiles(5)));                % aux, supply, temperature, ADC, 16 inputs, outputs
r5.refreshMetadata();
E5 = r5.readDigitalEvents();
dEv5 = r5.readData(KeepChannels=1, Precision="single");
check(numel(fieldnames(E5.events)) == 16 && isequal(E5.events, dEv5.events), ...
    'the digital words read alone (a strided fread past every other signal of the block) give the events readData gives');
fsC = fullfile(root, 'signal_cache');
copyfile(fsig, fsC);
dC = EphysDataset(fsC);
dC.OutputDir = fullfile(root, 'cache_out');
EC1 = dC.digitalEvents();
EC2 = dC.digitalEvents();
check(EC1.source == "read" && EC2.source == "cache" && isequal(EC2.events, EC1.events), ...
    'split recording: the events are cached while the files are unchanged');
fpC = dC.Reader.eventFingerprint();
check(contains(fpC, "digitalin.dat") && contains(fpC, EphysReader.EventsVersion), ...
    'the reader''s fingerprint names the decoding version and the digital file');
Ws2 = Ws; Ws2(100:120) = bitor(Ws2(100:120), 1);
writeDat(fullfile(fsC, 'digitalin.dat'), Ws2, 'uint16');   % replaced, same size
stamped = setFileModifiedTime(fullfile(fsC, 'digitalin.dat'), datetime('now') + minutes(7));
if stamped
    EC3 = dC.digitalEvents();
    check(EC3.source == "read" && ~isequal(EC3.events, EC1.events), ...
        'a replaced digitalin.dat (same size, later time) is read again, not served from the cache');
else
    fprintf('  (replaced-file check skipped: file times could not be set)\n');
end
writeDat(fullfile(fsC, 'digitalin.dat'), Ws2(1:8000), 'uint16');   % cut short
EC4 = dC.digitalEvents();
check(EC4.source == "read", 'a digitalin.dat of another size is read again');

% digital lines that differ between traditional files: matched by native name.
% File 1 holds IN-01 and IN-02, file 2 only IN-02, file 3 IN-03 (extra) and IN-01.
fz = fullfile(root, 'lines_change');
mkdir(fz);
FsZ = 1000; nZ = 256;                                        % 2 blocks a file
digZ = zeros(3, nZ);
digZ(1, 10:20) = 1; digZ(1, 31:40) = 2;                      % IN-01 (bit 0), then IN-02 (bit 1)
digZ(2, 51:60) = 2;                                          % IN-02: rows 307..316 of the recording
digZ(3, 5:6) = 1; digZ(3, 100:110) = 4;                      % IN-01: rows 517..518; IN-03 (bit 2) is ignored
ordersZ = {[0 1], 1, [2 0]};
for k = 1:3
    nm = fullfile(fz, sprintf('z_%d.rhd', k));
    writeSyntheticRHD(nm, uint16(32768 + [0:nZ-1; 0:nZ-1]), digZ(k, :), FsZ, 128, ...
        'DigInNames', "line" + (ordersZ{k} + 1), 'DigInOrders', ordersZ{k}, ...
        'DigInNative', "DIGITAL-IN-0" + (ordersZ{k} + 1), 'FirstTimestamp', (k - 1) * nZ);
    setFileModifiedTime(nm, datetime(2026, 1, 1, 10, 0, k));
end
rz = IntanReader(fz);
lastwarn('');
evalc('rz.refreshMetadata();');                             % the warning text is captured, not shown
[msgZ, idZ] = lastwarn();
check(strcmp(idZ, 'IntanReader:refreshMetadata:DigitalLinesChange') && contains(msgZ, '2 file(s), from z_2.rhd on') ...
    && contains(msgZ, 'low where missing: DIGITAL-IN-01, DIGITAL-IN-02') && contains(msgZ, 'left out: DIGITAL-IN-03'), ...
    'files whose digital lines differ from the first file''s warn, naming the lines');
Ez = rz.readDigitalEvents();
check(isequal(Ez.digInNativeNames, ["DIGITAL-IN-01" "DIGITAL-IN-02"]) && numel(fieldnames(Ez.events)) == 2 ...
    && isequal(Ez.events.DIGITAL_IN_01, [10 20; 517 518] / FsZ) && isequal(Ez.events.DIGITAL_IN_02, [31 40; 307 316] / FsZ), ...
    'readDigitalEvents takes each later file''s lines by native name; a line a file lacks is low');
dZ = rz.readData();
check(isequal(dZ.events, Ez.events) && isequal(dZ.digInNames, ["line1" "line2"]) && isequal(dZ.fileSampleCounts, [nZ nZ nZ]), ...
    'readData gives the same events');

% a first file that holds only a header: the rate and the lines are its header's
fe = fullfile(root, 'empty_first');
We = zeros(1, 384, 'uint16'); We(5:9) = 1; We(300:384) = 8;
writeTraditional(fe, ["e_1.rhd" "e_2.rhd"], [0 3], 128, 1000, We, 'DigInNames', ["p" "q"], 'DigInOrders', [0 3], 'AuxRaw', 2);
re = IntanReader(fe);
Ee = re.readDigitalEvents();
ws = warning('off', 'IntanReader:readData:NoData');
de = re.readData(IncludeAux=true);
warning(ws);
check(re.Files(1) == "e_1.rhd" && de.Fs == 1000 && isequal(de.t, (0:383).' / 1000) && isequal(de.digInNames, ["p" "q"]) ...
    && isequal(de.digInNativeNames, ["DIN-00" "DIN-03"]) && isequal(de.events.DIN_00, [5 9] / 1000) ...
    && isequal(de.events.DIN_03, [300 384] / 1000) && isequal(de.events, Ee.events), ...
    'readData after a first file without data: the sample rate, times, line names and events');
check(isequal(size(de.aux), [96 2]) && de.auxFs == 250 && isequal(de.auxNames, ["accel1" "accel2"]), ...
    'and the aux names and rate, from the first file that has aux data');

%% ---- 15. channels switched off (or on) during a recording ----------------------------------
fprintf('\n== 15. channels switched off during a recording ==\n');
% Four channels A-000..A-003; the second file lacks A-001 (switched off in
% RHX), the third lacks A-001 and A-003: the recording holds A-000 and A-002.
fx = fullfile(root, 'switched_off');
mkdir(fx);
FsX = 1000; nbX = [6 5 4]; nX = nbX * 128;
ampX = uint16(randi([0 65535], 4, sum(nX)));
holds = {1:4, [1 3 4], [1 3]};
for k = 1:3
    idx = sum(nX(1:k-1)) + (1:nX(k));
    writeSyntheticRHD(fullfile(fx, sprintf('x_%d.rhd', k)), ampX(holds{k}, idx), double(mod(idx, 50) < 10), FsX, 128, ...
        'AmpNative', "A-" + string(compose('%03d', (holds{k} - 1).')).', 'AmpNames', "amp" + string(holds{k} - 1), ...
        'FirstTimestamp', sum(nX(1:k-1)));
    setFileModifiedTime(fullfile(fx, sprintf('x_%d.rhd', k)), datetime(2026, 1, 1, 10, 0, k));
end
rx = IntanReader(fx);
lastwarn('');
rx.refreshMetadata();
[msgX, idX] = lastwarn();
check(strcmp(idX, 'IntanReader:refreshMetadata:ChannelsDropped') && contains(msgX, 'A-001 from x_2.rhd') ...
    && contains(msgX, 'A-003 from x_3.rhd') && contains(msgX, 'the 2 that every file holds'), ...
    'the scan warns once, naming the channels left out and the files they change at');
check(rx.NumChannels == 2 && isequal(rx.NativeNames, ["A-000" "A-002"]) && isequal(rx.ChannelNames, ["amp0" "amp2"]) ...
    && isequal(rx.ChannelNumbers, [0 2]) && isequal([rx.PerFile.numAmplifierChannels], [4 3 2]), ...
    'the recording''s channels are those every file holds, in the first file''s order; PerFile keeps each file''s count');
check(numel(rx.DroppedChannels) == 2 && isequal([rx.DroppedChannels.native], ["A-001" "A-003"]) ...
    && isequal([rx.DroppedChannels.name], ["amp1" "amp3"]) && isequal([rx.DroppedChannels.file], ["x_2.rhd" "x_3.rhd"]) ...
    && isequal([rx.DroppedChannels.row], [nX(1) + 1, nX(1) + nX(2) + 1]) && isempty(ra.DroppedChannels), ...
    'DroppedChannels lists each with the file and row it changes at (none when the files agree)');
XX = 0.195 * (double(ampX([1 3], :).') - 32768);
dX = rx.readData();
check(isequal(dX.amplifier, XX) && isequal(dX.nativeNames, ["A-000" "A-002"]) && isequal(dX.channelNames, ["amp0" "amp2"]) ...
    && isequal(dX.fileSampleCounts, nX), 'readData returns the recording''s channels from every file');
kX = rx.readData(KeepChannels=2, Files=["x_3.rhd" "x_1.rhd"]);
check(isequal(kX.amplifier, XX([nX(1) + nX(2) + 1 : end, 1 : nX(1)], 2)) && isequal(kX.nativeNames, "A-002"), ...
    'KeepChannels and Files index the recording''s channels');
winsX = [0 nX(1) + 10; nX(1) - 5 20; nX(1) + nX(2) - 5 20; sum(nX) - 7 10; 0 sum(nX)];
okX = true;
for k = 1:size(winsX, 1)
    a = winsX(k, 1); m = winsX(k, 2);
    okX = okX && isequal(rx.readWindowUV(a, m), XX(a + 1 : min(a + m, sum(nX)), :));
end
pX = rx.streamPlan(MaxChunkSamples=300);
for k = 1:numel(pX)
    okX = okX && isequal(rx.readChunkUV(pX(k)), XX(pX(k).sampleOffset + (1:pX(k).nSamples), :));
end
check(okX, 'window reads and chunks across the files where a channel goes off equal the whole read');
EX = rx.readDigitalEvents();
check(isequal(EX.events, dX.events) && size(dX.events.DIN_00, 1) == ceil(sum(nX) / 50), ...
    'the digital events are unchanged by the channels left out');
dsX = EphysDataset(fx);
dsX.OutputDir = fullfile(root, 'switched_out');
infoX = dsX.toBin();
mX = dsX.manifestStruct();
check(infoX.nChan == 2 && infoX.nSamples == sum(nX) && dsX.NumChannels == 2 && numel(dsX.DroppedChannels) == 2 ...
    && numel(mX.metadata.dropped_channels) == 2 && mX.metadata.dropped_channels{2}.native == "A-003" ...
    && mX.metadata.dropped_channels{2}.row == nX(1) + nX(2) + 1 && mX.metadata.num_channels == 2, ...
    'the dataset writes a .bin of the channels every file holds and records the others in the manifest');
% A channel switched ON after the first file is left out the same way.
fy = fullfile(root, 'switched_on');
mkdir(fy);
holdsY = {[1 3], 1:3};
for k = 1:2
    idx = sum(nX(1:k-1)) + (1:nX(k));
    writeSyntheticRHD(fullfile(fy, sprintf('y_%d.rhd', k)), ampX(holdsY{k}, idx), zeros(1, nX(k)), FsX, 128, ...
        'AmpNative', "A-" + string(compose('%03d', (holdsY{k} - 1).')).', 'AmpNames', "amp" + string(holdsY{k} - 1), ...
        'FirstTimestamp', sum(nX(1:k-1)));
    setFileModifiedTime(fullfile(fy, sprintf('y_%d.rhd', k)), datetime(2026, 1, 1, 10, 0, k));
end
ry = IntanReader(fy);
ws = warning('off', 'IntanReader:refreshMetadata:ChannelsDropped');
ry.refreshMetadata();
dY = ry.readData();
warning(ws);
check(isequal(ry.NativeNames, ["A-000" "A-002"]) && isscalar(ry.DroppedChannels) && ry.DroppedChannels.native == "A-001" ...
    && ry.DroppedChannels.file == "y_2.rhd" && ry.DroppedChannels.row == nX(1) + 1 ...
    && isequal(dY.amplifier, XX(1 : nX(1) + nX(2), :)), ...
    'a channel switched on after the first file is left out, listed with the file it starts in');

%% ---- 16. the index of recording files: an unchanged file is not opened again --------------
fprintf('\n== 16. RecordingFileIndex ==\n');
restoreIndex = RecordingFileIndex.useTemporary(); %#ok<NASGU> an empty index of this section's own
fi = fullfile(root, 'indexed');
mkdir(fi);
FsI = 2000; nbI = [4 3]; nI = nbI * 128;
ampI = uint16(randi([0 65535], 2, sum(nI)));
tI = datetime(2026, 1, 1, 10, 0, 1:3);
    function writeIndexed(k, cols)
        writeSyntheticRHD(fullfile(fi, sprintf('i_%d.rhd', k)), ampI(:, cols), zeros(1, numel(cols)), FsI, 128, ...
            'FirstTimestamp', sum(nI(1:k-1)));
        setFileModifiedTime(fullfile(fi, sprintf('i_%d.rhd', k)), tI(k));
    end
writeIndexed(1, 1:nI(1));
writeIndexed(2, nI(1) + (1:nI(2)));
r1 = IntanReader(fi);
r1.refreshMetadata();
M1 = r1.metadataStruct();
f2 = fullfile(fi, 'i_2.rhd');
d2 = dir(f2);
h2 = RecordingFileIndex.lookup(f2, d2.bytes, d2.datenum, IntanReader.HeaderFacts);
c2 = RecordingFileIndex.lookup(f2, d2.bytes, d2.datenum, IntanReader.ClockFacts);
check(isstruct(h2) && h2.numDataBlocks == nbI(2) && h2.firstTimestamp == nI(1) && isstruct(c2) && c2.first == nI(1) ...
    && isempty(RecordingFileIndex.lookup(f2, d2.bytes + 1, d2.datenum, IntanReader.HeaderFacts)) ...
    && isempty(RecordingFileIndex.lookup(f2, d2.bytes, d2.datenum + 1, IntanReader.ClockFacts)), ...
    'each file''s header and clock are kept under its size and modification time');
RecordingFileIndex.save();
FileFactIndex.close(RecordingFileIndex.file());     % as a new MATLAB: the index is read from its file
check(isfile(RecordingFileIndex.file()) ...
    && isequaln(RecordingFileIndex.lookup(f2, d2.bytes, d2.datenum, IntanReader.HeaderFacts), h2), ...
    'save writes the index, and a new session reads the same header from it');
fid = fopen(f2, 'r+'); fwrite(fid, zeros(1, 8, 'uint8')); fclose(fid);   % no RHD header any more, at the same size
setFileModifiedTime(f2, tI(2));                                          % ... and the same time
r2 = IntanReader(fi);
r2.refreshMetadata();
check(isequaln(r2.metadataStruct(), M1) && isequal(r2.Files, r1.Files), ...
    'a file with the size and time it was read at is not opened again');
fresh = RecordingFileIndex.bypass();
r3 = IntanReader(fi);
check(strcmp(errorId(@() r3.refreshMetadata()), 'IntanReader:parseIntanHeader:BadMagic'), ...
    'bypass() has every file opened again');
fresh = []; %#ok<NASGU> the bypass ends
r3.refreshMetadata();
check(isequaln(r3.metadataStruct(), M1), 'and the index is used again once bypass''s object is cleared');
setFileModifiedTime(f2, tI(3));
r4 = IntanReader(fi);
check(strcmp(errorId(@() r4.refreshMetadata()), 'IntanReader:parseIntanHeader:BadMagic'), ...
    'a file with another modification time is opened again');
writeIndexed(2, nI(1) + (1:nI(2) - 128));           % written again one block shorter, at the time it had
r5 = IntanReader(fi);
r5.refreshMetadata();
check(r5.PerFile(2).numDataBlocks == nbI(2) - 1 && r5.Duration == (sum(nI) - 128) / FsI, ...
    'a file of another size is opened again');
XI = 0.195 * (double(ampI(:, 1:sum(nI) - 128).') - 32768);
check(isequal(r5.readWindowUV(nI(1) - 4, 8), XI(nI(1) - 3 : nI(1) + 4, :)), ...
    'a reader whose headers come from the index reads the rows as stored');
restoreIndex = []; %#ok<NASGU> the index in use before

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_IntanReader:Failed', '%d checks failed.', nFail);
end
end


function shiftStamps(file, fromBlock, delta)
%shiftStamps  Move the timestamps of the data blocks FROMBLOCK.. (0-based) of an RHD file by DELTA samples.
hdr = IntanReader.parseIntanHeader(file);
fid = fopen(file, 'r+', 'ieee-le');
closer = onCleanup(@() fclose(fid));
for b = fromBlock : hdr.numDataBlocks - 1
    at = hdr.headerBytes + b * hdr.bytesPerBlock;
    fseek(fid, at, 'bof');
    t = fread(fid, hdr.numSamplesPerDataBlock, 'int32');
    fseek(fid, at, 'bof');
    fwrite(fid, t + delta, 'int32');
end
end


function F = writeLayout(file, s)
%writeLayout  Write one RHD2000 file with random codes in every signal S asks for; F = S + the codes.
n = s.nBlocks * s.spb;
F = s;
F.amp    = uint16(randi([0 65535], s.nAmp, n));
F.aux    = uint16(randi([0 65535], s.nAux, n / 4));
F.supply = uint16(randi([0 65535], s.nSupply, s.nBlocks));
F.temp   = int16(randi([-5000 5000], s.nTemp, s.nBlocks));
F.adc    = uint16(randi([0 65535], s.nAdc, n));
F.dig    = uint16(randi([0 65535], 1, n));
F.dout   = uint16(randi([0 65535], 1, n));
args = {'Version', s.version, 'FirstTimestamp', s.firstTs, 'BoardMode', s.boardMode, 'NotchMode', s.notch, ...
    'AuxRaw', F.aux, 'SupplyRaw', F.supply, 'TempRaw', F.temp, 'AdcRaw', F.adc, 'DisabledAmp', s.disabled};
if isempty(s.digOrders)
    args = [args, {'DigInNames', string.empty(1, 0)}];
else
    args = [args, {'DigInNames', "d" + (1:numel(s.digOrders)), 'DigInOrders', s.digOrders}];
end
if ~isempty(s.doutOrders)
    args = [args, {'DigOutRaw', F.dout, 'DigOutOrders', s.doutOrders}];
end
writeSyntheticRHD(file, F.amp, F.dig, s.Fs, s.spb, args{:});
end


function bad = decodedAsWritten(D, F)
%decodedAsWritten  The read_Intan fields that do not hold what writeLayout wrote.
bad = strings(1, 0);
n = F.nBlocks * F.spb;
v = F.version;
if (v(1) == 1 && v(2) >= 2) || v(1) > 1
    ts = double(int32(F.firstTs + (0:n-1)));
else
    ts = double(uint32(F.firstTs + (0:n-1)));
end
if ~isequal(D.t_amplifier, ts / F.Fs); bad(end+1) = "t_amplifier"; end
amp = 0.195 * (double(F.amp) - 32768);
if F.notch == 0 || v(1) >= 3
    if ~isequal(D.amplifier_data, amp); bad(end+1) = "amplifier_data"; end
elseif ~isequal(size(D.amplifier_data), size(amp)) || isequal(D.amplifier_data, amp)
    bad(end+1) = "amplifier_data (notch not applied)";
end
if F.nAux > 0 && ~isequal(D.aux_input_data, 37.4e-6 * double(F.aux)); bad(end+1) = "aux_input_data"; end
if F.nSupply > 0 && ~isequal(D.supply_voltage_data, 74.8e-6 * double(F.supply)); bad(end+1) = "supply_voltage_data"; end
if F.nTemp > 0 && ~isequal(D.temp_sensor_data, double(F.temp) / 100); bad(end+1) = "temp_sensor_data"; end
if F.nAdc > 0
    switch F.boardMode
        case 1,    adc = 152.59e-6 * (double(F.adc) - 32768);
        case 13,   adc = 312.5e-6 * (double(F.adc) - 32768);
        otherwise, adc = 50.354e-6 * double(F.adc);
    end
    if ~isequal(D.board_adc_data, adc); bad(end+1) = "board_adc_data"; end
end
if ~isempty(F.digOrders)
    ref = double(cell2mat(arrayfun(@(o) bitget(F.dig, o + 1), F.digOrders(:), 'UniformOutput', false)));
    if ~isequal(D.board_dig_in_data, ref); bad(end+1) = "board_dig_in_data"; end
elseif isfield(D, 'board_dig_in_data') && ~isempty(D.board_dig_in_data)
    bad(end+1) = "board_dig_in_data (none written)";
end
if ~isempty(F.doutOrders)
    ref = double(cell2mat(arrayfun(@(o) bitget(F.dout, o + 1), F.doutOrders(:), 'UniformOutput', false)));
    if ~isequal(D.board_dig_out_data, ref); bad(end+1) = "board_dig_out_data"; end
end
if numel(D.amplifier_channels) ~= F.nAmp; bad(end+1) = "amplifier_channels"; end
end


function s = failed(bad)
s = "";
if ~isempty(bad); s = " (wrong: " + strjoin(bad, ", ") + ")"; end
end


function R = writeTraditional(folder, names, nBlocks, spb, Fs, W, varargin)
%writeTraditional  Files NAMES of NBLOCKS(k) blocks each holding one continuous recording.
%   W: [1 x total] digital words; VARARGIN: writeSyntheticRHD options for every
%   file ('AuxRaw', nAux asks for random aux codes). Files are stamped as RHX
%   leaves them: at the end of their data.
if ~isfolder(folder); mkdir(folder); end
n = nBlocks * spb; total = sum(n);
R.amp = uint16(randi([0 65535], 3, total));
opts = varargin;
nAux = 0;
k = find(strcmp(opts(1:2:end), 'AuxRaw'), 1);
if ~isempty(k); nAux = opts{2 * k}; opts(2 * k - 1:2 * k) = []; end
aux = uint16(randi([0 65535], nAux, total / 4));
t0 = datetime(2026, 1, 1, 10, 0, 0);
s = 0;
for k = 1:numel(names)
    idx = s + (1:n(k));
    writeSyntheticRHD(fullfile(folder, names(k)), R.amp(:, idx), W(idx), Fs, spb, opts{:}, ...
        'AuxRaw', aux(:, s / 4 + (1:n(k) / 4)), 'FirstTimestamp', s);
    setFileModifiedTime(fullfile(folder, names(k)), t0 + seconds((s + n(k)) / Fs + k));
    s = s + n(k);
end
end


function writeRecording(folder, names, amp, n, Fs, notchModes)
%writeRecording  Version 1.0 files NAMES holding the codes AMP, N(k) samples each, notch NOTCHMODES(k).
%   Stamped one second apart, in order, so the reader takes them in order.
if ~isfolder(folder); mkdir(folder); end
s = 0;
for k = 1:numel(names)
    idx = s + (1:n(k));
    writeSyntheticRHD(fullfile(folder, names(k)), amp(:, idx), zeros(1, n(k)), Fs, 60, ...
        'Version', [1 0], 'NotchMode', notchModes(k), 'FirstTimestamp', s);
    setFileModifiedTime(fullfile(folder, names(k)), datetime(2026, 1, 1, 10, 0, k));
    s = s + n(k);
end
end


function Y = intanLoopRows(X, Fs, f0)
%intanLoopRows  Intan's loop down each row of X ([nChan x nSamples] microvolts), as [nSamples x nChan].
Y = zeros(fliplr(size(X)));
for k = 1:size(X, 1)
    Y(:, k) = intanNotchLoop(X(k, :), Fs, f0, 10).';
end
end


function out = intanNotchLoop(in, fSample, fNotch, Bandwidth)
% The software notch exactly as Intan's read_Intan_RHD2000_file applies it
% (and READ_INTAN_RHD2000_FILE_MODIFIED did, before IntanReader.notchFilter):
% the reference notchFilter is held to.
%
% out = notch_filter(in, fSample, fNotch, Bandwidth)
%
% Implements a notch filter (e.g., for 50 or 60 Hz) on vector 'in'.
% fSample = sample rate of data (in Hz or Samples/sec)
% fNotch = filter notch frequency (in Hz)
% Bandwidth = notch 3-dB bandwidth (in Hz).  A bandwidth of 10 Hz is
%   recommended for 50 or 60 Hz notch filters; narrower bandwidths lead to
%   poor time-domain properties with an extended ringing response to
%   transient disturbances.

tstep = 1/fSample;
Fc = fNotch*tstep;

L = length(in);

% Calculate IIR filter parameters
d = exp(-2*pi*(Bandwidth/2)*tstep);
b = (1 + d*d)*cos(2*pi*Fc);
a0 = 1;
a1 = -b;
a2 = d*d;
a = (1 + d*d)/2;
b0 = 1;
b1 = -2*cos(2*pi*Fc);
b2 = 1;

out = zeros(size(in));
out(1) = in(1);
out(2) = in(2);
% (If filtering a continuous data stream, change out(1) and out(2) to the
%  previous final two values of out.)

% Run filter
for i=3:L
    out(i) = (a*b2*in(i-2) + a*b1*in(i-1) + a*b0*in(i) - a2*out(i-2) - a1*out(i-1))/a0;
end
end


function tf = near(A, B, tol)
%near  Same size, and equal to TOL (default 1e-6 uV: rounding, against the 0.195 uV step).
if nargin < 3; tol = 1e-6; end
tf = isequal(size(A), size(B)) && max(abs(double(A) - double(B)), [], 'all') <= tol;
end


function R = refRuns(x)
%refRuns  [first last] rows of the high runs of x (the diff-based reference).
x = double(x(:) > 0);
d = diff([0; x; 0]);
R = [find(d == 1), find(d == -1) - 1];
end


function rmdirQuiet(p)
try
    if isfolder(p); rmdir(p, 's'); end
catch
end
end
