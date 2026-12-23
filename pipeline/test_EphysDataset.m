function test_EphysDataset()
%test_EphysDataset  Verification suite for the Intan -> Kilosort4 backend.
%   Builds synthetic *.rhd fixtures (valid magic + header + known data blocks),
%   then exercises parseIntanHeader, refreshMetadata, readData, toBin,
%   matrixToBin, filterContinuous, detectArtifacts, detectSpikes,
%   EphysProject discovery and runKilosort(DryRun=true). Section 10 builds split-format
%   fixtures (info.rhd + flat .dat files) for the one-file-per-signal and
%   one-file-per-channel layouts and checks metadata, readData and a byte-correct
%   toBin for both; section 8c checks that toBin never writes over the
%   recording and that its noise fill follows the signal across periods and
%   chunk boundaries; section 14 streams detectSpikes over a whole (split) recording
%   and requires it to match the single-block result exactly. Sections 15-16
%   cover the JSON helpers, the v2 manifest (manual artifacts, sorting and
%   behavior associations), EphysProject.refresh / relative keys, and the
%   ArtifactConfig pre-detection filter. No real Intan files or Kilosort4
%   install are required.
%
%   Usage:  test_EphysDataset
%
%   The fixtures live in a temp folder which is deleted on completion.

here = fileparts(mfilename('fullpath'));
addpath(here);                          % @EphysDataset / @EphysProject

root = fullfile(tempdir, sprintf('IntanDS_test_%s', datestr(now,'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's'));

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

nProg = 0;
    function progTick(~, ~, ~)
        nProg = nProg + 1;
    end
    function id = errorIdOf(fcn)
        id = '';
        try
            fcn();
        catch ME
            id = ME.identifier;
        end
    end
    function cancelAfterTwo(~, ~, ~)
        nProg = nProg + 1;
        if nProg >= 2
            error('test:Cancel', 'canceled by the test');
        end
    end

rng(42);

% ---- Build a dataset folder with two chronological files ----------------
dsFolder = fullfile(root, 'A1_260101_120000');   % <SubjectID>_<yyMMdd>_<HHmmss>: labels sorted units
mkdir(dsFolder);
numAmp = 4; blocksPerFile = 2; spb = 128;
samplesPerFile = blocksPerFile * spb;
Fs = 30000;

% Known raw amplifier values [numAmp x totalSamples] across both files
totalSamples = 2 * samplesPerFile;
ampRaw = uint16(randi([0 65535], numAmp, totalSamples));

% Digital line: high during samples 50..70 of file 1
digRaw = zeros(1, totalSamples);
digRaw(50:70) = 1;   % native_order 0 -> bit 0

f1 = fullfile(dsFolder, 'rec_001.rhd');
f2 = fullfile(dsFolder, 'rec_002.rhd');
writeSyntheticRHD(f1, ampRaw(:,1:samplesPerFile),            digRaw(1:samplesPerFile),            Fs, spb);
writeSyntheticRHD(f2, ampRaw(:,samplesPerFile+1:end),        digRaw(samplesPerFile+1:end),        Fs, spb);
% Force chronological datenum order (f1 older than f2)
java.io.File(f1).setLastModified(int64(1.0e12));
java.io.File(f2).setLastModified(int64(1.0e12 + 60000));

fprintf('\n== 1-2. refreshMetadata + header-only parse (via PerFile) ==\n');
ds = EphysDataset(dsFolder);   % AutoMetadata=true -> parseIntanHeader per file
check(ds.NumFiles == 2, 'discovered 2 files');
check(ds.Files(1) == "rec_001.rhd", 'chronological sort (file 1)');
check(ds.NumChannels == numAmp, 'NumChannels');
check(ds.Fs == Fs, 'Fs');
check(abs(ds.Duration - totalSamples/Fs) < 1e-9, 'Duration = sum of recordTime');
check(ds.NumSamples == totalSamples, 'NumSamples (dependent)');
% Header-only parse output surfaced through PerFile
pf = ds.PerFile(1);
check(pf.numAmplifierChannels == numAmp, 'PerFile amplifier channel count');
check(pf.numDataBlocks == blocksPerFile, 'PerFile whole data block count');
check(pf.numAmplifierSamples == samplesPerFile, 'PerFile amplifier sample count');
check(~pf.partialBlock, 'no partial block flagged');
% headerBytes must equal filesize - nBlocks*bytesPerBlock (parser stopped at data offset)
s = dir(f1);
check(pf.headerBytes == s.bytes - pf.numDataBlocks*pf.bytesPerBlock, ...
    'headerBytes at data offset (no amplifier matrix read)');

fprintf('\n== 3. readData (concat + events) ==\n');
data = ds.readData();
check(isequal(size(data.amplifier), [totalSamples numAmp]), 'amplifier [nSamples x nChan]');
expectedUV = 0.195 * (double(ampRaw) - 32768);   % [numAmp x totalSamples]
check(all(abs(data.amplifier - expectedUV.') < 1e-6, 'all'), 'amplifier microvolts match');
check(numel(fieldnames(data.events)) == 1, 'one dig-in event field');
evName = fieldnames(data.events); ev = data.events.(evName{1});
check(size(ev,1) == 1, 'one event interval detected');
check(abs(ev(1,1) - 50/Fs) < 1e-9, 'event onset (1-based sample 50, intan2matlab convention)');

fprintf('\n== 4. toBin streaming vs matrix2kilosort byte-identical ==\n');
ds.OutputDir = fullfile(root, 'out_stream');
info = ds.toBin();
check(info.nChan == numAmp && info.nSamples == totalSamples, 'toBin nChan/nSamples');
check(info.nBytes == numAmp * totalSamples * 2, 'byte invariant nBytes = nChan*nSamples*2');

% In-memory write of the same data via matrixToBin
ds2 = EphysDataset(dsFolder);
ds2.OutputDir = fullfile(root, 'out_mem');
info2 = ds2.matrixToBin(data.amplifier);   % Intan: binScale = 1/0.195 (its own resolution), Dtype int16
b1 = readBin(info.filename);
b2 = readBin(info2.filename);
check(isequal(b1, b2), 'streaming toBin == matrix2kilosort (byte-identical)');

fprintf('\n== 5. round-trip bin -> microvolts ==\n');
raw = reshape(typecast(b1, 'int16'), numAmp, totalSamples);  % [nChan x nSamples]
backUV = 0.195 * double(raw);                                % undo scale (offset 0)
check(all(abs(backUV.' - expectedUV.') < 0.2, 'all'), 'round-trip within rounding (<0.2 uV)');

fprintf('\n== 6. filterContinuous + detectArtifacts ==\n');
t = (0:totalSamples-1).'/Fs;
sig = 100*sin(2*pi*10*t) + 500;          % 10 Hz + big DC offset, single chan
hp = ds.filterContinuous(sig, Type="highpass", Cutoff=300, Fs=Fs);
check(abs(mean(hp)) < 1, 'highpass removes DC offset');
% Low cut-offs at a high rate: second-order sections stay finite and exact
% where the transfer-function form gave NaN ([1 300] Hz) or a 1% error (1 Hz).
t20 = (0:10*20000-1).' / 20000;
x20 = 100 * sin(2*pi*50*t20) + 100 * sin(2*pi*2000*t20);
mid = 60001:140000;                       % 3-7 s: clear of the edge transients
y20 = ds.filterContinuous(x20, Type="bandpass", Cutoff=[1 300], Fs=20000);
check(all(isfinite(y20)) && max(abs(y20(mid) - 100 * sin(2*pi*50*t20(mid)))) < 0.5, ...
    'a [1 300] Hz band-pass at 20 kHz is finite, keeps 50 Hz and removes 2 kHz');
y1 = ds.filterContinuous(x20, Type="highpass", Cutoff=1, Fs=20000);
check(max(abs(y1(mid) - x20(mid))) < 0.1, 'a 1 Hz high-pass at 20 kHz leaves 50 Hz and 2 kHz as they are');
% The spike band keeps the (3x faster) transfer-function form: it matches the
% sections to far below a microvolt, and a 2nd-order high-pass (one section,
% which FILTFILT could mistake for a transfer function) filters as it should.
[zb, pb, kb] = butter(4, [500 5000] / 10000, 'bandpass');
[sb, gb] = zp2sos(zb, pb, kb);
ySpk = ds.filterContinuous(x20, Type="bandpass", Cutoff=[500 5000], Fs=20000);
refSpk = filtfilt(sb, gb, x20);
check(max(abs(ySpk(mid) - refSpk(mid))) < 1e-6, 'a [500 5000] Hz band-pass matches its second-order sections');
[zh, ph, kh] = butter(2, 300 / 10000, 'high');
[sh, gh] = zp2sos(zh, ph, kh);
lastwarn('');
y2 = ds.filterContinuous(x20, Type="highpass", Cutoff=300, Order=2, Fs=20000);
ref2 = filtfilt(sh(1:3) * gh, sh(4:6), x20);
check(max(abs(y2(mid) - ref2(mid))) < 1e-6 && isempty(lastwarn), ...
    'a 2nd-order 300 Hz high-pass filters as one section, without an ambiguity warning');

X = 5*randn(totalSamples, numAmp);
X(100:105, :) = X(100:105, :) + 2000;    % multi-channel transient
[mask, intervals] = ds.detectArtifacts(X, Method="microvolts", Threshold=1500, MinChannels=2);
check(all(mask(100:105)), 'artifact mask covers transient');
check(size(intervals,1) >= 1 && intervals(1,1) <= 100/Fs, 'artifact interval onset');
% Intervals are half-open on the 0-based sample clock: rows a..b -> [a-1, b)/Fs.
Xs = zeros(1000, 2); Xs(101, :) = 5000; Xs(301:310, :) = 5000;
[m1, iv1] = ds.detectArtifacts(Xs, Method="microvolts", Threshold=1500, MinChannels=2, Fs=Fs);
check(isequal(iv1, [100 101; 300 310] / Fs) && isequal(ds.manualArtifactMask(1000, 0, Fs, iv1), m1), ...
    'intervals are [first, last+1)/Fs (a one-sample artifact is one sample long) and mask back to the flagged samples');
check(isequal(find(ds.manualArtifactMask(1000, 200, Fs, iv1 + 200 / Fs)).', [101 301:310]), ...
    'the mask of a later block (sample offset) finds the same rows');
% Channels: the columns left out never flag a sample, never count toward
% MinChannels and report 0 exceedances; none at all flags nothing.
Xch = 5 * randn(2000, 4); Xch(500:510, 1:2) = 3000;
mAll = ds.detectArtifacts(Xch, Method="microvolts", Threshold=1500, MinChannels=2, Fs=Fs);
[mSub, ~, stSub] = ds.detectArtifacts(Xch, Method="microvolts", Threshold=1500, MinChannels=2, ...
    Fs=Fs, Channels=[2 3 4]);
mNone = ds.detectArtifacts(Xch, Method="microvolts", Threshold=1500, MinChannels=1, Fs=Fs, Channels=[]);
[mCm, ~, stCm] = ds.detectArtifacts(Xch, Method="commonmode", Threshold=1000, Fs=Fs, Channels=[1 2]);
check(nnz(mAll) == 11 && ~any(mSub) && isequal(stSub.channelExceedCounts, [0 11 0 0]) && ~any(mNone) ...
    && nnz(mCm) == 11 && isequal(stCm.channelExceedCounts, [11 11 0 0]), ...
    'detectArtifacts(Channels=...) leaves the other columns out (0 exceedances); [] flags nothing');
% measureArtifacts: a stretch scored by every method, as detection scores it.
Xm = 5 * randn(RandStream('twister', 'Seed', 3), 3000, 4);   % its own stream: the global one is left alone
Xm(1001:1060, 1:3) = Xm(1001:1060, 1:3) + 2400;   % a burst on three channels
selM = false(3000, 1); selM(990:1070) = true;
M = ds.measureArtifacts(Xm, selM, Fs=Fs, Channels=[1 2 3 4]);
fl = @(meth) M.methods([M.methods.method] == meth);
agree = true;
for meth = ["rms", "mad", "microvolts", "commonmode"]
    mk = ds.detectArtifacts(Xm, Method=meth, MinChannels=2, Fs=Fs);
    e = fl(meth);
    agree = agree && abs(e.fraction - mean(mk(selM))) < 1e-12 && e.flags == any(mk(selM));
end
check(agree && all([M.methods.flags]) && fl("microvolts").channelsOver == 3 ...
    && isequal([M.methods.threshold], [9 8 1500 1500]) && M.nSamples == 81 && abs(M.durationSec - 81 / Fs) < 1e-15 ...
    && all(M.peakUV(1:3) > 1900) && M.peakUV(4) < 100 && fl("mad").channelPeak(4) < 8, ...
    'measureArtifacts scores a stretch as each detector would flag it (default thresholds, MinChannels)');
quiet = false(3000, 1); quiet(2001:2100) = true;
Mq = ds.measureArtifacts(Xm, quiet, Fs=Fs, Thresholds=[NaN NaN 50 NaN]);
check(~any([Mq.methods.flags]) && Mq.methods(3).threshold == 50 && all(Mq.rmsUV < 10), ...
    'a quiet stretch flags with no method; a threshold given replaces its default');
Mx = ds.measureArtifacts(Xm, 1001:1060, Fs=Fs, Channels=[1 4], CommonMode=false);
check(isnan(Mx.methods(4).peak) && ~Mx.methods(4).flags && all(isnan(Mx.methods(1).channelPeak([2 3]))) ...
    && Mx.methods(3).channelsOver == 1 && ~Mx.methods(3).flags, ...
    'channels left out report NaN and count toward nothing; CommonMode=false leaves common mode out');
Mc = ds.measureArtifacts(Xm, 1001:1060, Fs=Fs, CommonModeX=zeros(size(Xm)));
check(Mc.methods(4).peak == 0 && Mc.methods(3).flags, 'common mode is scored on CommonModeX when given');
check(strcmp(errorIdOf(@() ds.measureArtifacts(Xm, false(10, 1), Fs=Fs)), 'EphysDataset:measureArtifacts:BadRows'), ...
    'ROWS must match X');
Xb = ds.blankArtifacts(X, mask, Fill="zero");
check(all(all(Xb(mask,:) == 0)), 'blankArtifacts zeroes flagged rows');
% Fill="noise": the flagged rows become Gaussian noise at the level given, the
% rest of the block is untouched, and a seeded stream repeats exactly.
seeded = @() RandStream('threefry', 'Seed', 7);
Xn = ds.blankArtifacts(X, mask, Fill="noise", NoiseSigma=5, NoiseCenter=0, Stream=seeded());
check(isequal(Xn(~mask,:), X(~mask,:)) && ~isequal(Xn(mask,:), X(mask,:)) && ...
    abs(std(Xn(mask,:), 0, 'all') - 5) < 3 && abs(mean(Xn(mask,:), 'all')) < 5, ...
    'blankArtifacts fills the flagged rows with noise at the level given, keeping the rest');
check(isequal(Xn, ds.blankArtifacts(X, mask, Fill="noise", NoiseSigma=5, NoiseCenter=0, Stream=seeded())), ...
    'the same seed fills identically');
check(strcmp(errorIdOf(@() ds.blankArtifacts(X, mask, Fill="noise", NoiseSigma=[1 2])), ...
    'EphysDataset:blankArtifacts:BadNoiseLevels'), 'a noise level per channel must cover every channel');
% Inside a slow wave the fill is a line from the level before the run (the
% mean of its last 1 ms, 30 samples) to the level after it, plus the noise,
% so its edges leave no step.
tw6 = (0:5999).' / Fs;
W6 = 300 * sin(2*pi*6*tw6 + [0 1]) + 5 * randn(6000, 2);
m6 = false(6000, 1); m6(2001:3500) = true;
Wn = ds.blankArtifacts(W6, m6, Fill="noise", NoiseSigma=5, Stream=seeded());
a6 = mean(W6(1971:2000, :)); b6 = mean(W6(3501:3530, :));
res6 = Wn(2001:3500, :) - (a6 + (b6 - a6) .* ((1:1500).' / 1501));
check(max(abs([Wn(2001, :) - Wn(2000, :), Wn(3501, :) - Wn(3500, :)])) < 30 ...
    && abs(std(res6(:)) - 5) < 0.5 && abs(mean(res6(:))) < 0.5 && isequal(Wn(~m6, :), W6(~m6, :)), ...
    'the noise fill bridges the levels on either side of a run: noise around a line, no step');
% A run at the top of a block starts from Context (the end of the previous
% chunk); without it, it is held at the level after it.
m6b = false(6000, 1); m6b(1:500) = true;
ctx6 = W6(1:40, :) + 100;
a6b = mean(ctx6(end-29:end, :)); b6b = mean(W6(501:530, :));
Wc = ds.blankArtifacts(W6, m6b, Fill="noise", NoiseSigma=0, Context=ctx6);
Wh = ds.blankArtifacts(W6, m6b, Fill="noise", NoiseSigma=0);
check(max(abs(Wc(1:500, :) - (a6b + (b6b - a6b) .* ((1:500).' / 501))), [], 'all') < 1e-9 ...
    && max(abs(Wh(1:500, :) - b6b), [], 'all') < 1e-9, ...
    'a run at the top of a block bridges from Context''s last 1 ms, else holds the level after it');
% Whole-recording levels: one robust SD and center per channel, every chunk of
% the recording counted (the fill toBin draws from).
nl = ds.noiseLevels();
check(numel(nl.sigma) == numAmp && numel(nl.center) == numAmp && all(nl.sigma > 0) && ...
    nl.nSamples == totalSamples && nl.nChunks == 2, ...
    'noiseLevels measures every channel over the whole recording');
check(numel(ds.noiseLevels(ChannelOrder=[2 1]).sigma) == 2, 'noiseLevels follows ChannelOrder');

fprintf('\n== 7. EphysProject discovery ==\n');
% nested tree: 2 real dataset folders + 1 empty decoy
mkdir(fullfile(root, 'proj', 'mouse1', 'sess1'));
mkdir(fullfile(root, 'proj', 'mouse2', 'sess1'));
mkdir(fullfile(root, 'proj', 'empty_decoy'));
writeSyntheticRHD(fullfile(root,'proj','mouse1','sess1','a.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
writeSyntheticRHD(fullfile(root,'proj','mouse2','sess1','b.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
P = EphysProject(fullfile(root,'proj'));
check(P.NumDatasets == 2 && P.Recursive, 'discover finds exactly 2 dataset folders (decoy ignored)');
T = P.gatherMetadata();
check(height(T) == 2 && all(T.NumChannels == numAmp), 'gatherMetadata table');
% Recursive=false: the root and the folders directly in it, nothing deeper
flat = fullfile(root, 'flat');
mkdir(fullfile(flat, 'sessA', 'old'));
mkdir(fullfile(flat, 'grp', 'sessB'));
writeSyntheticRHD(fullfile(flat,'top.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
writeSyntheticRHD(fullfile(flat,'sessA','a.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
writeSyntheticRHD(fullfile(flat,'sessA','old','a.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
writeSyntheticRHD(fullfile(flat,'grp','sessB','b.rhd'), ampRaw(:,1:spb), digRaw(1:spb), Fs, spb);
Pdeep = EphysProject(flat);
check(isequal(sort(Pdeep.datasetKeys()), ["." "grp/sessB" "sessA" "sessA/old"]), ...
    'a recursive scan finds the root and every nested recording');
Pflat = EphysProject(flat, Recursive=false);
check(~Pflat.Recursive && isequal(sort(Pflat.datasetKeys()), ["." "sessA"]), ...
    'Recursive=false finds only the root and the folders directly in it');
ws = warning('off', 'EphysProject:NoData');
Pnone = EphysProject(fullfile(root, 'proj'), Recursive=false);
warning(ws);
check(Pnone.NumDatasets == 0, 'Recursive=false does not reach recordings two levels down');
% What a scan reads from the recording files is kept (RecordingFileIndex): the
% next scan gives the same without opening a file that has not changed.
restoreIndex = RecordingFileIndex.useTemporary(); %#ok<NASGU> an empty index for these checks
fa = fullfile(root, 'proj', 'mouse1', 'sess1', 'a.rhd');
tA = datetime(2026, 1, 1, 10, 0, 0);
setFileModifiedTime(fa, tA);
Pa = EphysProject(fullfile(root, 'proj'));
Ra = Pa.refresh(WriteManifest=false);
da = dir(fa);
check(isfile(RecordingFileIndex.file()) ...
    && isstruct(RecordingFileIndex.lookup(fa, da.bytes, da.datenum, IntanReader.HeaderFacts)) ...
    && isstruct(RecordingFileIndex.lookup(fa, da.bytes, da.datenum, IntanReader.ClockFacts)), ...
    'refresh keeps each file''s header and clock in the RecordingFileIndex and saves it');
fid = fopen(fa, 'r'); bytesA = fread(fid, inf, '*uint8'); fclose(fid);
fid = fopen(fa, 'r+'); fwrite(fid, zeros(1, 8, 'uint8')); fclose(fid);   % no RHD header any more, at the same size
setFileModifiedTime(fa, tA);                                             % ... and the same time
FileFactIndex.close(RecordingFileIndex.file());                          % as a new MATLAB: the index is read from its file
Pb = EphysProject(fullfile(root, 'proj'));
Rb = Pb.refresh(WriteManifest=false);
check(isequaln(Ra, Rb) && all(Rb.Metadata) && isequaln(Pa.gatherMetadata(), Pb.gatherMetadata()), ...
    'a second scan gives the same report and metadata from the index: an unchanged file is not opened');
ws = warning('off', 'EphysProject:refresh:Metadata');
Rf = Pb.refresh(WriteManifest=false, Force=true);
warning(ws);
check(nnz(~Rf.Metadata) == 1 && contains(Rf.Message(~Rf.Metadata), "metadata"), ...
    'refresh(Force=true) opens every file again');
fid = fopen(fa, 'w'); fwrite(fid, bytesA); fclose(fid);
setFileModifiedTime(fa, tA);
restoreIndex = []; %#ok<NASGU> the index in use before

fprintf('\n== 8. runKilosort(DryRun=true) ==\n');
% Minimal valid probe json
probeFile = fullfile(root, 'probe.json');
probe = struct('chanMap', 0:numAmp-1, 'xc', zeros(1,numAmp), 'yc', (0:numAmp-1)*20, ...
    'kcoords', zeros(1,numAmp), 'n_chan', numAmp);
fid = fopen(probeFile,'w'); fwrite(fid, jsonencode(probe), 'char'); fclose(fid);

% A probe Kilosort4 could not read (no kcoords: it has no default) is refused
% before any run file is written.
noShank = fullfile(root, 'probe_noshank.json');
writeJsonFile(noShank, rmfield(probe, 'kcoords'));
errId = ''; errMsg = '';
try
    ds.runKilosort(DryRun=true, ProbeFile=noShank, PythonExe="C:\miniconda3\python.exe");
catch ME
    errId = ME.identifier; errMsg = ME.message;
end
check(strcmp(errId, 'EphysDataset:runKilosort:BadProbe') && contains(errMsg, 'kcoords'), ...
    'a probe without kcoords is refused (BadProbe) with the reason');

ds.ProbeFile = probeFile;
ds.PythonExe = "C:\miniconda3\python.exe";
res = ds.runKilosort(DryRun=true);
check(isfile(res.settingsPath), 'settings.json written');
check(isfile(res.scriptPath), 'run_ks4.py written');
sett = jsondecode(fileread(res.settingsPath));
check(sett.n_chan_bin == numAmp, 'settings n_chan_bin');
check(sett.fs == Fs, 'settings fs');
check(~isfield(sett, 'do_CAR'), 'no common reference in the .bin: Kilosort4''s own do_CAR is left as it is');
acfg0 = ds.ArtifactConfig;
acfgR = acfg0; acfgR.Reference = "cmr"; ds.ArtifactConfig = acfgR;
resR = ds.runKilosort(DryRun=true, ExtraSettings=struct('do_CAR', true));
settR = jsondecode(fileread(resR.settingsPath));
ds.ArtifactConfig = acfg0;
check(isfield(settR, 'do_CAR') && isequal(settR.do_CAR, false), ...
    'a .bin that carries the common reference is not referenced again: do_CAR = false, over ExtraSettings');
check(contains(res.command, '"C:\miniconda3\python.exe"'), 'command quotes python path');
check(contains(res.command, '"'+string(res.scriptPath)+'"') || contains(res.command, res.scriptPath), ...
    'command references script');
resC = ds.runKilosort(DryRun=true, CondaEnv="ksenv");
check(startsWith(string(resC.command), 'conda run --no-capture-output -n ksenv "C:\miniconda3\python.exe"'), ...
    'with a conda env the command runs through conda run, its output not held back (the log fills while it sorts)');

fprintf('\n== 8b. explicit artifact intervals in the .bin ==\n');
ds.ManualArtifacts = [0.001 0.002];
binX = fullfile(root, 'blank_test.bin');
% The synthetic amplifier data is full-scale uniform, so a fill at its own
% measured level saturates int16 - never so on a real recording.
wsClip = warning('off', 'EphysDataset:toBin:Clipping');
infoB = ds.toBin(BinFile=binX, ArtifactIntervals=[0 0.001], WriteMeta=false);
fid = fopen(binX, 'r'); B = fread(fid, [infoB.nChan Inf], 'int16=>double'); fclose(fid);
nZ = round(0.001 * Fs);       % samples 0 .. round(t1*Fs)-1: half-open
% Default fill: Gaussian noise, not zeros, so Kilosort4 never sees a flat block.
binX2 = fullfile(root, 'blank_test2.bin');
ds.toBin(BinFile=binX2, ArtifactIntervals=[0 0.001], WriteMeta=false);
binZ = fullfile(root, 'blank_zero.bin');
infoZ = ds.toBin(BinFile=binZ, ArtifactIntervals=[0 0.001], WriteMeta=false, ArtifactFill="zero");
warning(wsClip);
fid = fopen(binZ, 'r'); Bz = fread(fid, [infoZ.nChan Inf], 'int16=>double'); fclose(fid);
check(strcmp(infoB.artifactFill, 'noise') && ~any(all(B(:, 1:nZ) == 0, 1)) && ...
    numel(infoB.noiseFill.sigma) == infoB.nChan && infoB.nManualBlanked == nZ, ...
    'toBin fills the listed intervals with noise by default');
check(isequal(readBin(binX), readBin(binX2)), 'the noise fill repeats with the config''s seed');
check(all(Bz(:, 1:nZ) == 0, 'all') && any(Bz(:, nZ+1:end) ~= 0, 'all') && ...
    isequal(B(:, nZ+1:end), Bz(:, nZ+1:end)) && infoZ.nManualBlanked == nZ, ...
    'toBin(ArtifactFill="zero") zeroes exactly the listed intervals, not the manual periods');
check(strcmp(errorIdOf(@() ds.runKilosort(ArtifactIntervals=[0 ds.NumSamples / ds.Fs])), ...
    'EphysDataset:runKilosort:MostlySilenced'), 'runKilosort refuses to blank most of the recording');
[share, covered] = EphysDataset.silencedFraction([0 1; 0.5 2; 3 10], 4);
check(abs(covered - 3) < 1e-12 && abs(share - 0.75) < 1e-12, 'silencedFraction clips and unions the intervals');
ds.ManualArtifacts = zeros(0, 2);

fprintf('\n== 8d. toBin: written whole, a Files subset, the overlap look-ahead, Reuse ==\n');
wsClip = warning('off', 'EphysDataset:toBin:Clipping');
binA = fullfile(root, 'atomic.bin');
metaAFile = fullfile(root, 'atomic.json');
iA = ds.toBin(BinFile=binA, ArtifactIntervals=[]);
metaA = readJsonFile(metaAFile);
check(~isfile(binA + ".partial") && isfile(binA) && iA.nBytes == numAmp * totalSamples * 2 && ~iA.reused ...
    && strlength(string(metaA.fingerprint)) == 16, ...
    'toBin writes under .partial and renames: no partial file is left, the sidecar carries a fingerprint');
bytesA = readBin(binA);
idA = errorIdOf(@() ds.toBin(BinFile=binA, ArtifactIntervals=[], ChannelOrder=9));
check(strcmp(idA, 'EphysDataset:toBin:BadChannelOrder') && ~isfile(binA + ".partial") && isequal(readBin(binA), bytesA) ...
    && ~isfile(metaAFile), ...
    'a write that fails removes its partial file, leaves the .bin that was there and no sidecar (it described that one)');
iA2 = ds.toBin(BinFile=binA, ArtifactIntervals=[]);
check(isfile(metaAFile) && isequal(readBin(binA), bytesA) && iA2.nSamples == totalSamples, 'the next write replaces it and writes the sidecar again');

ivSub = [266 276] / Fs;     % rows 11 to 20 of the second file
binS = fullfile(root, 'subset.bin');
iS = ds.toBin(BinFile=binS, Files=ds.Files(2), ArtifactIntervals=ivSub, ArtifactFill="zero", WriteMeta=false);
BS = reshape(typecast(readBin(binS), 'int16'), numAmp, []);
check(iS.nSamples == samplesPerFile && all(BS(:, 11:20) == 0, 'all') && ~any(all(BS(:, [1:10 21:end]) == 0, 1)), ...
    'a Files subset erases a period where it is in the recording (the chunk''s sampleOffset), not from the start of the .bin');

dataW = ds.readData();
refW = ds.filterContinuous(dataW.amplifier, Type="highpass", Cutoff=300, Order=4, Fs=Fs);
refC = max(min(round(refW / 0.195), 32767), -32768);
binO = fullfile(root, 'overlap.bin');
binI = fullfile(root, 'independent.bin');
iO = ds.toBin(BinFile=binO, Filter=true, FilterEdgeMode="overlap", OverlapSamples=100, ArtifactIntervals=[], WriteMeta=false);
ds.toBin(BinFile=binI, Filter=true, ArtifactIntervals=[], WriteMeta=false);
BO = double(reshape(typecast(readBin(binO), 'int16'), numAmp, [])).';
BI = double(reshape(typecast(readBin(binI), 'int16'), numAmp, [])).';
near = 190:322;             % either side of the chunk boundary at row 256
eO = max(abs(BO(near, :) - refC(near, :)), [], 'all');
eI = max(abs(BI(near, :) - refC(near, :)), [], 'all');
check(iO.nSamples == totalSamples && size(BO, 1) == totalSamples && eO < eI / 5, ...
    sprintf('overlap look-ahead: around the chunk boundary the .bin is within %g counts of filtering the whole recording (independent chunks: %g)', eO, eI));

% The sorting .bin (writeSortBin): band-passed by default, as the whole
% recording filtered at once (no step at the chunk boundary, though the
% filter settles over more samples than a chunk holds); a high-pass alone
% with BinLowpassHz 0; the broadband recording with BinFilter off. A fresh
% dataset with a bin folder of its own, so ds's .bin and records stay as they are.
dW = EphysDataset(dsFolder);
dW.BinDir = fullfile(root, 'sortbin');
check(dW.BinFilter && dW.BinHighpassHz == 300 && dW.BinLowpassHz == 6000, ...
    'a dataset writes its sorting .bin band-passed, 300-6000 Hz, by default');
refB = ds.filterContinuous(dataW.amplifier, Type="bandpass", Cutoff=[300 6000], Order=4, Fs=Fs);
refB = max(min(round(refB / 0.195), 32767), -32768);
[bdW, bnW] = fileparts(dW.BinFile);
metaWFile = fullfile(bdW, bnW + ".json");
binAsRows = @(f) double(reshape(typecast(readBin(f), 'int16'), numAmp, [])).';
dW.writeSortBin(ArtifactIntervals=zeros(0, 2));
BW = binAsRows(dW.BinFile);
metaW = readJsonFile(metaWFile);
check(size(BW, 1) == totalSamples && max(abs(BW - refB), [], 'all') <= 2 && startsWith(string(metaW.filter), "bandpass 300-6000 Hz") ...
    && contains(string(dW.Processing.bin.filter), "bandpass 300-6000 Hz"), ...
    'writeSortBin: the .bin is the whole recording band-passed; the sidecar and Processing.bin name the filter');
dW.BinLowpassHz = 0;
dW.writeSortBin(ArtifactIntervals=zeros(0, 2));
metaW = readJsonFile(metaWFile);
check(max(abs(binAsRows(dW.BinFile) - refC), [], 'all') <= 2 && startsWith(string(metaW.filter), "highpass 300 Hz"), ...
    'BinLowpassHz 0: the .bin is high-passed only (the fingerprint differs, so it is written again)');
dW.BinFilter = false;
dW.writeSortBin(ArtifactIntervals=zeros(0, 2));
plainW = fullfile(root, 'plainW.bin');
dW.toBin(BinFile=plainW, ArtifactIntervals=[], WriteMeta=false);
metaW = readJsonFile(metaWFile);
check(isequal(readBin(dW.BinFile), readBin(plainW)) && string(metaW.filter) == "none", ...
    'BinFilter off: the sorting .bin is the broadband recording, as toBin writes it unfiltered');
dW.BinFilter = true; dW.BinLowpassHz = 20000;
check(strcmp(errorIdOf(@() dW.writeSortBin(ArtifactIntervals=zeros(0, 2))), 'EphysDataset:writeSortBin:LowpassAboveNyquist'), ...
    'a low-pass at or above half the sample rate is refused');
dW.BinLowpassHz = 200;
check(strcmp(errorIdOf(@() dW.writeSortBin(ArtifactIntervals=zeros(0, 2))), 'EphysDataset:writeSortBin:BadBand'), ...
    'a low-pass at or below the high-pass is refused');
warning(wsClip);

binR = fullfile(root, 'reuse.bin');
metaRFile = fullfile(root, 'reuse.json');
wsClip = warning('off', 'EphysDataset:toBin:Clipping');
r1 = ds.toBin(BinFile=binR, ArtifactIntervals=[], Reuse=true);
dR1 = dir(binR);
r2 = ds.toBin(BinFile=binR, ArtifactIntervals=[], Reuse=true);
dR2 = dir(binR);
check(~r1.reused && r2.reused && dR1.datenum == dR2.datenum && r2.nSamples == r1.nSamples && r2.nChan == r1.nChan ...
    && r2.scale == r1.scale && r2.nBytes == r1.nBytes, 'Reuse keeps a .bin whose sidecar has the fingerprint of the call: nothing is written');
r3 = ds.toBin(BinFile=binR, ArtifactIntervals=[], Reuse=true, Scale=2 / 0.195);
check(~r3.reused && r3.scale == 2 / 0.195, 'another scale: the .bin is written again');
r4 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.001], Reuse=true);
r5 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.001], Reuse=true);
r6 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.002], Reuse=true);
check(~r4.reused && r5.reused && ~r6.reused, 'another list of periods to erase writes it again; the same one (a seeded fill) is reused');
r7 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.002], Reuse=false);
check(~r7.reused, 'Reuse=false always writes');
acfgSave = ds.ArtifactConfig;
ds.ArtifactConfig.NoiseSeed = NaN;
r8 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.002], Reuse=true);
r9 = ds.toBin(BinFile=binR, ArtifactIntervals=[0 0.002], Reuse=true);
ds.ArtifactConfig = acfgSave;
check(~r8.reused && ~r9.reused, 'a fill with a new random draw each time is never reused');
r10 = ds.toBin(BinFile=binR, ArtifactIntervals=[], Reuse=true);
delete(metaRFile);
r11 = ds.toBin(BinFile=binR, ArtifactIntervals=[], Reuse=true);
check(~r10.reused && ~r11.reused, 'without its sidecar a .bin is not reused');
warning(wsClip);

pr1 = EphysDataset.processingRecord("file", "x", struct('runId', ""), struct('a', 1));
pr2 = EphysDataset.processingRecord("file", "x", struct('runId', "", 'optionsHash', "cfg-1"), struct('a', 1));
check(pr1.options_hash == EphysDataset.optionsHash(struct('a', 1)) && strlength(pr1.options_hash) == 16 ...
    && pr1.options_hash ~= EphysDataset.optionsHash(struct('a', 2)) && pr2.options_hash == "cfg-1" ...
    && EphysDataset.optionsHash(struct('a', NaN, 'b', "x")) == EphysDataset.optionsHash(struct('a', NaN, 'b', "x")), ...
    'processingRecord records options_hash: of the writer''s own options, else the one the pipeline gives');
ds.toBin(ArtifactIntervals=[]);
check(strlength(ds.Processing.bin.options_hash) == 16, 'toBin''s processing record carries options_hash');

fprintf('\n== 8c. toBin: the recording is never overwritten; the fill follows the signal ==\n');
% A universal-format recording whose data file is named after its folder -
% where toBin writes <Name>.bin when no output folder is set. A slow wave
% (6 Hz common, 3 Hz per channel) under 8 uV of noise.
rng(21);
FsB = 30000; nB = 2 * FsB; tB = (0:nB-1).' / FsB;
XB = 250 * sin(2*pi*6*tB) + 80 * sin(2*pi*3*tB + (0:7)) + 8 * randn(nB, 8);
brDir = fullfile(root, 'binrec');
mkdir(brDir);
dataB = fullfile(brDir, 'binrec.bin');
fid = fopen(dataB, 'w', 'ieee-le'); fwrite(fid, single(XB.'), 'single'); fclose(fid);
BinaryReader.writeDescriptor(brDir, struct('data_file', "binrec.bin", 'dtype', "float32", ...
    'n_chan', 8, 'fs', FsB, 'gain_to_uV', 1, 'offset', 0));
rawB = readBin(dataB);
dsB = EphysDataset(brDir);
over = 'EphysDataset:toBin:WouldOverwriteRecording';
check(strcmp(errorIdOf(@() dsB.toBin(BinFile=dataB)), over) ...
    && strcmp(errorIdOf(@() dsB.toBin(BinFile="binrec.bin")), over), ...
    'toBin refuses to write over the recording''s data file (full path, or a bare name in the output folder)');
if ispc
    check(strcmp(errorIdOf(@() dsB.toBin(BinFile=upper(dataB))), over), ...
        'the paths are compared ignoring case on Windows');
end
check(strcmp(errorIdOf(@() dsB.toBin(BinFile=fullfile(brDir, 'recording.bin'))), over), ...
    'nor over its recording.json with the .bin''s JSON sidecar');
overM = 'EphysDataset:matrixToBin:WouldOverwriteRecording';
check(strcmp(errorIdOf(@() dsB.matrixToBin(XB, BinFile=dataB)), overM) ...
    && strcmp(errorIdOf(@() dsB.matrixToBin(XB, BinFile=fullfile(brDir, 'binrec'))), overM), ...
    'matrixToBin refuses it too (".bin" added as matrix2kilosort adds it)');
check(isequal(readBin(dataB), rawB), 'the recording is untouched');

% A 50 ms period inside the slow wave: the fill runs from the level before it
% to the level after it, so the .bin has no step at its edges (a fill at ~0 uV
% jumped 100-300 uV there).
dsB.OutputDir = fullfile(root, 'binrec_out');
t0B = 0.7237; t1B = t0B + 0.05;
iBr = dsB.toBin(ArtifactIntervals=[t0B t1B], WriteMeta=false);
BB = reshape(double(typecast(readBin(iBr.filename), 'int16')), 8, []).' / iBr.scale;
onB = round(t0B * FsB) + 1; offB = round(t1B * FsB);
jB = [BB(onB, :) - BB(onB-1, :), BB(offB+1, :) - BB(offB, :)];
aB = mean(BB(onB-30:onB-1, :)); bB = mean(BB(offB+1:offB+30, :));
resB = BB(onB:offB, :) - (aB + (bB - aB) .* ((1:offB-onB+1).' / (offB - onB + 2)));
check(max(abs(jB)) < 6 * 8 && abs(std(resB(:)) / 8 - 1) < 0.15 && iBr.nManualBlanked == offB - onB + 1, ...
    sprintf('no step at the period''s edges (max %.0f uV, noise 8 uV); the fill is noise around a line', max(abs(jB))));

% BinDir: the .bin and its sidecar go to a folder of their own (the .bin is as
% large as the recording); the output folder keeps everything else.
out0 = dsB.OutputDir;
dsB.OutputDir = fullfile(root, 'binrec_out_b');
binDirB = fullfile(root, 'binrec_bins');
check(dsB.BinDir == "" && dsB.binFolder() == dsB.outputFolder() ...
    && string(fileparts(dsB.BinFile)) == string(dsB.outputFolder()), ...
    'without a BinDir the .bin is in the output folder');
dsB.BinDir = binDirB;
iBd = dsB.toBin(ArtifactIntervals=[]);
iBn = dsB.toBin(BinFile="named.bin", ArtifactIntervals=[], WriteMeta=false);
check(string(iBd.filename) == string(fullfile(binDirB, 'binrec.bin')) && isfile(iBd.filename) ...
    && string(iBd.metaFile) == string(fullfile(binDirB, 'binrec.json')) && isfile(iBd.metaFile) ...
    && ~isfile(fullfile(dsB.outputFolder(), 'binrec.bin')) && ~isfile(fullfile(dsB.outputFolder(), 'binrec.json')), ...
    'with a BinDir toBin writes the .bin and its sidecar there, not in the output folder');
check(string(iBn.filename) == string(fullfile(binDirB, 'named.bin')) && isfile(iBn.filename), ...
    'a bare BinFile name goes in the BinDir');
dsB.BinDir = brDir;
check(endsWith(string(dsB.BinFile), "binrec_ks4.bin") && strcmp(errorIdOf(@() dsB.toBin(BinFile="binrec.bin")), over), ...
    'a BinDir that is the recording''s own folder still keeps off its data file (<Name>_ks4.bin; a bare name is refused)');
dsB.BinDir = "";
dsB.OutputDir = out0;

% Three *.rhd files are three chunks. A period across the file 1|2 boundary
% (rows 2401-2700) is held at the level before it to the end of file 1, and
% continues from there in file 2; a period that begins on file 3's first row
% (5121) starts from file 2's last clean samples. Without that carry the fill
% would jump 60-110 uV at the chunk boundary: the wave goes from 38 to -74 uV
% across the first period and from 45 to 111 uV across the second.
trDir = fullfile(root, 'fill_rhd');
mkdir(trDir);
nPer = 20 * spb;                                   % 2560 samples per file
XT = 300 * sin(2*pi*6*(0:3*nPer-1) / Fs) + 5 * randn(numAmp, 3*nPer);
codes = uint16(round(XT / 0.195) + 32768);
for f = 1:3
    ft = fullfile(trDir, sprintf('fill_%03d.rhd', f));
    writeSyntheticRHD(ft, codes(:, (f-1)*nPer+1:f*nPer), zeros(1, nPer), Fs, spb);
    java.io.File(ft).setLastModified(int64(1.0e12 + 60000 * f));
end
dsT = EphysDataset(trDir);
dsT.OutputDir = fullfile(root, 'fill_rhd_out');
iT = dsT.toBin(ArtifactIntervals=[2400 2700; 5120 5300] / Fs, WriteMeta=false);
BT = reshape(double(typecast(readBin(iT.filename), 'int16')), numAmp, []).' * 0.195;
edgesT = [2400 2700 2560 5120 5300];               % row r vs r+1: edges, and the chunk boundaries
jT = BT(edgesT + 1, :) - BT(edgesT, :);
check(iT.nManualBlanked == 480 && max(abs(jT(:))) < 50, ...
    sprintf('a fill cut by a chunk boundary carries on across it (max step %.0f uV, noise 5 uV)', max(abs(jT(:)))));

% The fill level comes from up to 16 chunks spread over the recording, not a
% full pass: 18 one-file chunks here.
mcDir = fullfile(root, 'many_chunks');
mkdir(mcDir);
for f = 1:18
    fm = fullfile(mcDir, sprintf('mc_%03d.rhd', f));
    writeSyntheticRHD(fm, uint16(32768 + round(20 * randn(numAmp, 2*spb))), zeros(1, 2*spb), Fs, spb);
    java.io.File(fm).setLastModified(int64(1.0e12 + 60000 * f));
end
dsM = EphysDataset(mcDir);
dsM.OutputDir = fullfile(root, 'many_chunks_out');
iM = dsM.toBin(ArtifactIntervals=[0.001 0.002], WriteMeta=false);
nlArgs = {'Filter', true, 'FilterType', "highpass", 'FilterCutoff', 300, 'FilterOrder', 4};
nl16 = dsM.noiseLevels(nlArgs{:}, MaxChunks=16);
nlAll = dsM.noiseLevels(nlArgs{:});
check(nl16.nChunks == 16 && nlAll.nChunks == 18 && isequal(iM.noiseFill.sigma, nl16.sigma) ...
    && ~isequal(nl16.sigma, nlAll.sigma), 'toBin measures the fill level on 16 chunks spread over the recording');

fprintf('\n== 8e. toBin''s own detection is artifactIntervals'' ==\n');
% One broad pulse across the file 1|2 boundary and a stretch of stimulation that
% fills most of file 3: a detection chunk by chunk would cut the first and take
% file 3's baseline from the stimulation. A .bin erases exactly the recording's
% periods, also for a subset of the files, a subset of the channels and under a
% write filter.
daDir = fullfile(root, 'detect_rhd');
mkdir(daDir);
nPer = 20 * spb;
rngBefore = rng(83);
XD = 5 * randn(numAmp, 3*nPer);
rng(rngBefore);
XD(:, nPer-40:nPer+39) = XD(:, nPer-40:nPer+39) + 800;
XD(:, 2*nPer+100:3*nPer-100) = XD(:, 2*nPer+100:3*nPer-100) + 600;
codes = uint16(round(XD / 0.195) + 32768);
for f = 1:3
    fd = fullfile(daDir, sprintf('det_%03d.rhd', f));
    writeSyntheticRHD(fd, codes(:, (f-1)*nPer+1:f*nPer), zeros(1, nPer), Fs, spb);
    java.io.File(fd).setLastModified(int64(1.0e12 + 60000 * f));
end
dsD = EphysDataset(daDir);
dsD.OutputDir = fullfile(root, 'detect_rhd_out');
dsD.ArtifactConfig.Enabled = true;
dsD.ArtifactConfig.Method = "microvolts";
dsD.ArtifactConfig.Threshold = 300;
dsD.ArtifactConfig.MinChannels = 1;
dsD.ArtifactConfig.Fill = "zero";
ivD = dsD.artifactIntervals();
samplesD = sum(round(ivD(:, 2) * Fs) - round(ivD(:, 1) * Fs));
check(size(ivD, 1) >= 2 && any(ivD(:, 1) < nPer / Fs & ivD(:, 2) > nPer / Fs), ...
    'the fixture has a period across the file 1|2 boundary');
binAuto = fullfile(root, 'det_auto.bin');
binList = fullfile(root, 'det_list.bin');
iDa = dsD.toBin(BinFile=binAuto, WriteMeta=false);
iDl = dsD.toBin(BinFile=binList, ArtifactIntervals=ivD, WriteMeta=false);
check(isequal(readBin(binAuto), readBin(binList)) && iDa.nAutoBlanked == samplesD && iDa.nManualBlanked == 0 ...
    && iDa.autoArtifact.nIntervals == size(ivD, 1) && numel(iDa.autoArtifact.channelCounts) == numAmp, ...
    'toBin without a list writes what toBin with artifactIntervals'' list writes, and reports it as automatic');
binSub = fullfile(root, 'det_sub.bin');
iDs = dsD.toBin(BinFile=binSub, Files=dsD.Files(2), ChannelOrder=[3 1], WriteMeta=false);
BD = reshape(typecast(readBin(binAuto), 'int16'), numAmp, []);
BS = reshape(typecast(readBin(binSub), 'int16'), 2, []);
check(isequal(BS, BD([3 1], nPer+1:2*nPer)) && numel(iDs.autoArtifact.channelCounts) == 2 ...
    && iDs.nAutoBlanked == nnz(all(BD(:, nPer+1:2*nPer) == 0, 1)), ...
    'a Files and ChannelOrder subset erases the recording''s periods (seen in the part written)');
% The detection over some of the files: its times are the recording's.
ivF2 = dsD.artifactIntervals(Files=dsD.Files(2));
smF2 = dsD.analyzeArtifacts(Files=dsD.Files(2));
iF2 = dsD.toBin(BinFile=fullfile(root, 'det_sub2.bin'), Files=dsD.Files(2), ArtifactIntervals=ivF2, WriteMeta=false);
check(isequal(ivF2, [nPer, nPer + 39] / Fs) && isequal(smF2.intervals, ivF2) && smF2.nSamples == nPer ...
    && iF2.nManualBlanked == 39, ...
    'artifactIntervals and analyzeArtifacts with a Files subset give the times in the recording, and toBin erases those samples');
ivF31 = dsD.artifactIntervals(Files=dsD.Files([3 1]), MergeGapMs=1000, PadMs=1e3 * 10 / Fs);
check(isequal(ivF31, [nPer - 51, nPer; 2*nPer + 89, 3*nPer - 90] / Fs), ...
    'files that do not touch, in any order: sorted, never stitched across the file left out, padding clipped at the file''s end');
dsD.setArtifactAdjustment(ivD(1, :), ivD(1, :) + [-5 5] / Fs);
binAdj = fullfile(root, 'det_adj.bin');
lastwarn('');
iDj = dsD.toBin(BinFile=binAdj, WriteMeta=false);
check(iDj.nAutoBlanked == samplesD + 10 && isempty(lastwarn), 'bounds moved by hand are erased as moved');
dsD.ArtifactAdjustments = zeros(0, 4);
dsD.ArtifactConfig.Method = "commonmode";
dsD.ArtifactConfig.Threshold = 300;
ivC = dsD.artifactIntervals();
iDc = dsD.toBin(BinFile=fullfile(root, 'det_cm.bin'), Filter=true, WriteMeta=false);
check(iDc.autoArtifact.nIntervals == size(ivC, 1) ...
    && iDc.nAutoBlanked == sum(round(ivC(:, 2) * Fs) - round(ivC(:, 1) * Fs)), ...
    'the common-mode method and a write filter give the same periods');

fprintf('\n== 9. DatasetTracker integration (ds / project) ==\n');
% ds.OutputDir = out_stream (section 4); section 8 wrote a dry-run kilosort4/
% there (settings + script, but no spike output yet).
dt = ds.tracker();
check(isa(dt, 'DatasetTracker'), 'ds.tracker() returns a DatasetTracker');
check(dt.NumBinFiles == 1, 'tracker sees the streamed .bin');
check(dt.BinFiles(1).NChanBin == numAmp, 'tracker reads .bin sidecar (n_chan_bin)');
check(dt.NumKilosortRuns >= 1, 'tracker sees the kilosort4 run folder');
check(~dt.hasKilosort, 'no results yet (dry run wrote no spike_clusters.npy)');

% Simulate a completed sort (existence is all the tracker checks), re-snapshot.
ksDir = fullfile(char(ds.outputFolder()), 'kilosort4');
fclose(fopen(fullfile(ksDir, 'spike_clusters.npy'), 'w'));
fid = fopen(fullfile(ksDir, 'cluster_KSLabel.tsv'), 'w');
fprintf(fid, 'cluster_id\tKSLabel\n0\tgood\n1\tmua\n'); fclose(fid);
dt2 = ds.tracker();
check(dt2.hasKilosort, 'hasKilosort true after results appear');
run = dt2.latestKilosortRun();
check(~isempty(run) && run.HasResults && run.NumUnits == 2, ...
    'latestKilosortRun reports results + cluster count');

% Project-level wrappers + the new gatherMetadata column.
dtp = P.tracker(1);
check(isa(dtp, 'DatasetTracker'), 'P.tracker(idx) returns a DatasetTracker');
T2 = P.gatherMetadata();
check(any(strcmp('HasKilosort', T2.Properties.VariableNames)), ...
    'gatherMetadata exposes a HasKilosort column');
check(islogical(T2.HasKilosort) && ~any(T2.HasKilosort), ...
    'project datasets (no sorts) -> HasKilosort all false');
check(isstring(T2.Tags) && all(T2.Tags == "") && find(strcmp('Tags', T2.Properties.VariableNames)) ...
    == find(strcmp('AcqDate', T2.Properties.VariableNames)) + 1, ...
    'gatherMetadata: a Tags string column after AcqDate, "" for untagged datasets');
P.Datasets(1).Tags = {'Pilot', 'draft'};
T2 = P.gatherMetadata();
check(T2.Tags(1) == "draft;pilot" && T2.Tags(2) == "" && isequal(TagSet.fromText(T2.Tags(1), TagSet.ExportDelimiter), {'draft', 'pilot'}), ...
    'gatherMetadata: Tags is the set joined with ";", and TagSet.fromText reads it back');
P.Datasets(1).Tags = {};
P.Datasets(1).setVariables(DatasetVariables.require(struct('probeDepth', DatasetVariables.entry("Probe Depth", 1200, Units="um"))));
T2 = P.gatherMetadata();
vn = T2.Properties.VariableNames;
check(strcmp(vn{find(strcmp(vn, 'Tags')) + 1}, 'var_probeDepth') && isequaln(T2.var_probeDepth, [1200; NaN]) ...
    && strcmp(T2.Properties.VariableUnits{find(strcmp(vn, 'var_probeDepth'))}, 'um'), ...
    'gatherMetadata: a var_<name> column per dataset variable after Tags, NaN for a dataset without it');
P.Datasets(1).setVariables(struct());
check(~any(startsWith(P.gatherMetadata().Properties.VariableNames, 'var_')), 'gatherMetadata: no var_ column without variables');

fprintf('\n== 10. split formats (one-file-per-signal / one-file-per-channel) ==\n');
% Known int16 amplifier codes; microvolts = 0.195 * int16 (no 32768 offset).
nSampSplit = 300;
ampI16   = int16(randi([-30000 30000], numAmp, nSampSplit));
expSigUV = 0.195 * double(ampI16).';            % [nSampSplit x numAmp]
digSplit = zeros(1, nSampSplit); digSplit(50:70) = 1;   % bit-0 line high 50..70

% --- one-file-per-signal: info.rhd + amplifier.dat (+ time/digitalin) --------
sigFolder = fullfile(root, 'split_signal');
mkdir(sigFolder);
writeInfoRHD(fullfile(sigFolder, 'info.rhd'), numAmp, Fs);
writeDat(fullfile(sigFolder, 'amplifier.dat'), ampI16, 'int16');      % channel-major/sample
writeDat(fullfile(sigFolder, 'time.dat'), int32(0:nSampSplit-1), 'int32');
writeDat(fullfile(sigFolder, 'digitalin.dat'), uint16(digSplit), 'uint16');

dsig = EphysDataset(sigFolder);
check(dsig.RecordingFormat == "one-file-per-signal", 'detect one-file-per-signal');
check(dsig.NumChannels == numAmp, 'signal: NumChannels from info.rhd');
check(dsig.Fs == Fs, 'signal: Fs from info.rhd');
check(dsig.NumSamples == nSampSplit, 'signal: NumSamples from amplifier.dat size');
check(abs(dsig.Duration - nSampSplit/Fs) < 1e-9, 'signal: Duration');
dats = dsig.readData();
check(isequal(size(dats.amplifier), [nSampSplit numAmp]), 'signal: amplifier [nSamples x nChan]');
check(all(abs(dats.amplifier - expSigUV) < 1e-9, 'all'), 'signal: amplifier microvolts (0.195*int16)');
check(numel(fieldnames(dats.events)) == 1, 'signal: one dig-in event field');
evN = fieldnames(dats.events); evSig = dats.events.(evN{1});
check(size(evSig,1) == 1 && abs(evSig(1,1) - 50/Fs) < 1e-9, 'signal: event onset (sample 50)');
dsig.OutputDir = fullfile(root, 'out_split_signal');
isig = dsig.toBin();
check(isig.nChan == numAmp && isig.nSamples == nSampSplit, 'signal: toBin nChan/nSamples');
rawSig = reshape(typecast(readBin(isig.filename), 'int16'), numAmp, nSampSplit);
check(max(abs(double(rawSig) - double(ampI16)), [], 'all') <= 1, 'signal: .bin int16 == source int16');

% --- aux (accelerometer) inputs: one-file-per-signal + auxiliary.dat ---------
numAux = 3;
auxU16 = uint16(randi([0 65535], numAux, nSampSplit));   % RHX: full rate
expAuxV = 37.4e-6 * double(auxU16).';                    % [nSampSplit x numAux]
auxFolder = fullfile(root, 'split_signal_aux');
mkdir(auxFolder);
writeInfoRHD(fullfile(auxFolder, 'info.rhd'), numAmp, Fs, numAux);
writeDat(fullfile(auxFolder, 'amplifier.dat'), ampI16, 'int16');
writeDat(fullfile(auxFolder, 'time.dat'), int32(0:nSampSplit-1), 'int32');
writeDat(fullfile(auxFolder, 'digitalin.dat'), uint16(digSplit), 'uint16');
writeDat(fullfile(auxFolder, 'auxiliary.dat'), auxU16, 'uint16');
daux = EphysDataset(auxFolder);
check(daux.NumChannels == numAmp, 'aux: aux channels are not amplifier channels');
dataux = daux.readData(IncludeAux=true);
check(isequal(size(dataux.aux), [nSampSplit numAux]) && max(abs(dataux.aux - expAuxV), [], 'all') < 1e-9 ...
    && dataux.auxFs == Fs, 'aux: auxiliary.dat read as volts at the rate its size implies');
check(isequal(dataux.auxNames, ["accel1" "accel2" "accel3"]) && dataux.auxNativeNames(1) == "A-AUX1", ...
    'aux: aux channel names from info.rhd');
[Ya, ~, ia] = daux.deriveSignals(dataTypeOut="AUX");
check(isa(Ya.AUX, 'single') && max(abs(double(Ya.AUX) - expAuxV), [], 'all') < 1e-6 && isempty(Ya.LFP) ...
    && ia.AUX.Fs == Fs && ia.AUX.units == "volts" && isequal(ia.AUX.labels, {'accel1'; 'accel2'; 'accel3'}) ...
    && numel(ia.labels) == numAmp, 'deriveSignals "AUX": Y.AUX volts + info.AUX (Fs, labels, units)');
lastwarn('');
[Yn, ~, in_] = dsig.deriveSignals(dataTypeOut="AUX");
[~, wid] = lastwarn();
check(isempty(Yn.AUX) && ~isfield(in_, 'AUX') && strcmp(wid, 'EphysDataset:deriveSignals:NoAux'), ...
    'deriveSignals "AUX" without aux inputs: empty, no info.AUX, NoAux warning');
if license('test', 'Signal_Toolbox')
    daux.OutputDir = fullfile(root, 'out_split_aux');
    oa = daux.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', ["LFP" "AUX"], 'LFP_Fs', 1000));
    check(numel(oa.file) == 2 && endsWith(oa.file(2), "_AUX.mat") && isequal(oa.types, ["LFP" "AUX"]), ...
        'toMat SeparateFiles writes an _AUX file');
    dsig.OutputDir = fullfile(root, 'out_split_noaux');
    on = dsig.toMat(SeparateFiles=true, SignalOptions=struct('dataTypeOut', ["LFP" "AUX"], 'LFP_Fs', 1000));
    check(isscalar(on.file) && endsWith(on.file, "_LFP.mat") && on.types == "LFP" ...
        && ~isfile(EphysDataset.signalFiles(fullfile(dsig.OutputDir, dsig.Name + "_extract.mat"), "AUX")), ...
        'toMat SeparateFiles: no _AUX file for a recording without aux');
    check(isequal(EphysDataset.recordedSignalFiles([on.file, replace(on.file, "_LFP.mat", "_AUX.mat")]), on.file), ...
        'recordedSignalFiles drops the unwritten _AUX file');
    dsig.OutputDir = "";
else
    fprintf('  (aux toMat / export checks skipped: no Signal Processing Toolbox)\n');
end

% --- one-file-per-channel: info.rhd + amp-A-00x.dat (+ time/board-DIN) -------
chanFolder = fullfile(root, 'split_channel');
mkdir(chanFolder);
writeInfoRHD(fullfile(chanFolder, 'info.rhd'), numAmp, Fs);
for c = 1:numAmp
    writeDat(fullfile(chanFolder, sprintf('amp-A-%03d.dat', c-1)), ampI16(c,:), 'int16');
end
writeDat(fullfile(chanFolder, 'time.dat'), int32(0:nSampSplit-1), 'int32');
writeDat(fullfile(chanFolder, 'board-DIN-00.dat'), uint16(digSplit), 'uint16');

dchan = EphysDataset(chanFolder);
check(dchan.RecordingFormat == "one-file-per-channel", 'detect one-file-per-channel');
check(dchan.NumChannels == numAmp, 'channel: NumChannels');
check(dchan.NumSamples == nSampSplit, 'channel: NumSamples from amp-A-000.dat size');
datc = dchan.readData();
check(all(abs(datc.amplifier - expSigUV) < 1e-9, 'all'), 'channel: amplifier microvolts');
check(numel(fieldnames(datc.events)) == 1, 'channel: one dig-in event field');
evcN = fieldnames(datc.events); evChan = datc.events.(evcN{1});
check(size(evChan,1) == 1 && abs(evChan(1,1) - 50/Fs) < 1e-9, 'channel: event onset (sample 50)');
dchan.OutputDir = fullfile(root, 'out_split_channel');
ic = dchan.toBin();
rawChan = reshape(typecast(readBin(ic.filename), 'int16'), numAmp, nSampSplit);
check(max(abs(double(rawChan) - double(ampI16)), [], 'all') <= 1, 'channel: .bin int16 == source int16');

% Split toBin must match the in-memory matrixToBin on the same microvolts.
dsig2 = EphysDataset(sigFolder); dsig2.OutputDir = fullfile(root, 'out_split_mem');
imem = dsig2.matrixToBin(expSigUV);
check(isequal(readBin(isig.filename), readBin(imem.filename)), ...
    'signal: streaming toBin == matrix2kilosort (byte-identical)');

fprintf('\n== 11. artifactIntervals (manual merge + auto streaming) ==\n');
dsi = EphysDataset(dsFolder);
% Manual-only: two overlapping periods merge into one; auto disabled by default.
dsi.ManualArtifacts = [0.001 0.003; 0.0025 0.004];
ivm = dsi.artifactIntervals();
check(size(ivm,1) == 1, 'artifactIntervals merges overlapping manual periods');
check(abs(ivm(1,1) - 0.001) < 1e-9 && abs(ivm(1,2) - 0.004) < 1e-9, ...
    'merged manual interval spans the union');
% IncludeAuto=false ignores ArtifactConfig even when Enabled.
dsi.ArtifactConfig.Enabled = true;
ivf = dsi.artifactIntervals(IncludeAuto=false);
check(size(ivf,1) == 1, 'IncludeAuto=false returns manual periods only');
% Auto detection streams the recording; a low microvolts threshold flags the
% random fixture broadly, exercising the offset accumulation + merge path.
dsi.ArtifactConfig.Method = "microvolts";
dsi.ArtifactConfig.Threshold = 3000;
dsi.ArtifactConfig.MinChannels = 1;
iva = dsi.artifactIntervals();
check(size(iva,2) == 2 && ~isempty(iva), 'artifactIntervals (auto) returns intervals');
check(all(iva(:,2) >= iva(:,1)), 'auto intervals are well-formed');
check(max(iva(:,2)) <= dsi.Duration + 1e-6, 'auto intervals lie within the recording');
% The same intervals come back from the process pool (or from the serial
% fall-back when no pool can be used); MaxWorkers=1 is serial and says so.
% The pool's start is tagged Slow: run_all_tests' ExcludeTag="Slow" skips
% every UseParallel check of this suite (CI runs them).
slowPool = LegacySuiteTest.isExcluded("Slow");
if slowPool
    fprintf('  (skipped: the process pool is tagged Slow and left out)\n');
else
    ivaP = dsi.artifactIntervals(UseParallel=true);
    check(isequal(ivaP, iva), 'artifactIntervals(UseParallel=true) == serial (traditional files)');
    lastwarn('');
    ivaS = dsi.artifactIntervals(UseParallel=true, MaxWorkers=1);
    [~, wid] = lastwarn;
    check(isequal(ivaS, iva) && strcmp(wid, 'EphysDataset:artifactIntervals:SerialFallback'), ...
        'MaxWorkers=1 falls back to serial with a warning');
end
% Bounds moved by hand (ArtifactAdjustments): the detection alone stays as
% found; with the manual part a moved detection takes its new bounds.
auto = dsi.artifactIntervals(IncludeManual=false);
Fsi = dsi.Fs;
ka = find(auto(:, 1) >= 5 / Fsi & diff(auto, 1, 2) >= 3 / Fsi, 1);
a1 = auto(ka, :);
dsi.setArtifactAdjustment(a1, a1 + [-3.2 4.1] / Fsi);   % put on the sample grid
check(size(dsi.ArtifactAdjustments, 1) == 1 && isequal(dsi.ArtifactAdjustments(1:2), a1) ...
    && max(abs(dsi.ArtifactAdjustments(3:4) - (a1 + [-3 4] / Fsi))) < 1e-12, ...
    'setArtifactAdjustment records the detected bounds and the moved ones, on the sample grid');
[adjA, movedA, rowA] = dsi.adjustArtifacts(auto);
check(isequal(find(movedA), ka) && rowA(ka) == 1 && isequal(adjA(ka, :), dsi.ArtifactAdjustments(3:4)) ...
    && isequal(adjA(~movedA, :), auto(~movedA, :)), 'adjustArtifacts moves the matching detection only, row for row');
check(isequal(dsi.artifactIntervals(IncludeManual=false), auto) ...
    && isequal(dsi.artifactIntervals(), EphysDataset.mergeIntervals([dsi.ManualArtifacts; adjA])), ...
    'artifactIntervals: IncludeManual=false is the detection as found; the default applies the moved bounds');
dsi.setArtifactAdjustment(a1, a1 + [1 -1] / Fsi);
check(size(dsi.ArtifactAdjustments, 1) == 1 && max(abs(dsi.ArtifactAdjustments(3:4) - (a1 + [1 -1] / Fsi))) < 1e-12, ...
    'moving it again replaces the adjustment (here shrinking it)');
try
    dsi.setArtifactAdjustment(a1, [a1(1) a1(1)]);
    emptyErr = "";
catch e
    emptyErr = string(e.identifier);
end
check(emptyErr == "EphysDataset:setArtifactAdjustment:Empty" && size(dsi.ArtifactAdjustments, 1) == 1, ...
    'bounds that keep no sample are refused, the adjustment kept');
dsi.setArtifactAdjustment(a1, a1);
check(isempty(dsi.ArtifactAdjustments), 'bounds on the detected samples put it back as detected');
dsi.ArtifactAdjustments = [a1 + 1, a1 + [0.5 2]];   % a detection no longer found
check(isequal(dsi.artifactIntervals(), iva), 'an adjustment whose detection is not found changes nothing');
dsi.ArtifactAdjustments = zeros(0, 4);

fprintf('\n== 12. runKilosort(DryRun=true) with excluded channels ==\n');
dsr = EphysDataset(dsFolder);
dsr.OutputDir = fullfile(root, 'out_ks');
dsr.ProbeFile = probeFile;                 % from section 8
dsr.PythonExe = "C:\envs\kilosort\python.exe";
dsr.ExcludeChannels = 2;                    % 1-based .bin row -> chanMap value 1
resX = dsr.runKilosort(DryRun=true);
setX = jsondecode(fileread(resX.settingsPath));
prX = jsondecode(fileread(resX.probeFile));
check(resX.nExcludedChannels == 1 && endsWith(string(resX.probeFile), "_excluded.json"), ...
    'excluded channels go to a derived probe in the run folder');
check(isequal(prX.chanMap(:).', [0 2:numAmp-1]) && prX.n_chan == numAmp && setX.n_chan_bin == numAmp, ...
    'the derived probe drops chanMap 1 and keeps n_chan == n_chan_bin');
check(strcmpi(strrep(setX.probe, '/', filesep), resX.probeFile), 'settings.json points at the derived probe');
check(endsWith(char(resX.resultsDir), 'kilosort4'), 'results dir is the kilosort4 run folder');
% All but one channel excluded: the derived probe still holds JSON lists
% (jsonencode alone would write bare numbers, which Kilosort4 rejects);
% excluding every channel is refused.
resOne = dsr.runKilosort(DryRun=true, ExcludeChannels=2:numAmp);
txtOne = fileread(resOne.probeFile);
check(resOne.nExcludedChannels == numAmp - 1 && ~isempty(regexp(txtOne, '"chanMap":\s*\[\s*0\s*\]', 'once')) ...
    && ~isempty(regexp(txtOne, '"kcoords":\s*\[\s*0\s*\]', 'once')), ...
    'a derived probe with one site left writes its site arrays as lists, as Kilosort4 needs');
errId = '';
try
    dsr.runKilosort(DryRun=true, ExcludeChannels=1:numAmp);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:runKilosort:AllExcluded'), 'excluding every channel is refused');

fprintf('\n== 12b. runKilosort(DryRun=true) with shank_spacing ==\n');
% Two shanks of two sites, 200 um apart. Kilosort4 sorts a copy with the
% shanks further apart; the probe map stays as it is.
probe2File = fullfile(root, 'probe_2shank.json');
p2 = makeSyntheticProbe(numAmp, SitesPerShank=2, File=probe2File);
px2 = p2.xc(:); py2 = p2.yc(:);
txt2 = fileread(probe2File);
dsr.ExcludeChannels = [];
resS = dsr.runKilosort(DryRun=true, ProbeFile=probe2File, ExtraSettings=struct('shank_spacing', 300, 'nblocks', 0));
setS = jsondecode(fileread(resS.settingsPath));
prS = jsondecode(fileread(resS.probeFile));
check(endsWith(string(resS.probeFile), "probe_2shank_spaced.json") && startsWith(string(resS.probeFile), string(resS.runDir)) ...
    && resS.shankSpacing == 300 && strcmpi(resS.trueProbeFile, probe2File), ...
    'shank_spacing: Kilosort4 sorts a derived <probe>_spaced.json in the run folder');
check(max(abs(prS.xc(:) - (px2 + 300 * p2.kcoords(:)))) < 1e-9 && isequal(prS.yc(:), py2) ...
    && isequal(prS.chanMap(:), p2.chanMap(:)) && isequal(prS.kcoords(:), p2.kcoords(:)), ...
    'the second shank moves 300 um along x; y, chanMap and kcoords stay');
check(strcmp(fileread(probe2File), txt2), 'the probe map itself is not changed');
check(strcmpi(strrep(setS.probe, '/', filesep), resS.probeFile) && setS.shank_spacing == 300 ...
    && strcmpi(strrep(setS.true_probe, '/', filesep), probe2File) && setS.nblocks == 0, ...
    'settings.json: the spaced probe for Kilosort4, shank_spacing and the true probe for run_ks4.py');
dsr.ExcludeChannels = 2;
resSX = dsr.runKilosort(DryRun=true, ProbeFile=probe2File, ExtraSettings=struct('shank_spacing', 300));
prSX = jsondecode(fileread(resSX.probeFile));
check(endsWith(string(resSX.probeFile), "probe_2shank_excluded_spaced.json") ...
    && endsWith(string(resSX.trueProbeFile), "probe_2shank_excluded.json") ...
    && isequal(prSX.chanMap(:).', [0 2 3]) && isequal(prSX.xc(:), px2([1 3 4]) + [0; 300; 300]), ...
    'with excluded channels: the excluded probe is spaced, and is the true probe');
dsr.ExcludeChannels = [];
res1 = dsr.runKilosort(DryRun=true, ExtraSettings=struct('shank_spacing', 300));   % section 8's one-shank probe
set1 = jsondecode(fileread(res1.settingsPath));
check(res1.shankSpacing == 0 && strcmpi(res1.probeFile, probeFile) && ~isfield(set1, 'true_probe') ...
    && ~isfield(set1, 'shank_spacing'), 'a one-shank probe is sorted as it is');
res0 = dsr.runKilosort(DryRun=true, ProbeFile=probe2File, ExtraSettings=struct('shank_spacing', 0));
set0 = jsondecode(fileread(res0.settingsPath));
check(res0.shankSpacing == 0 && strcmpi(res0.probeFile, probe2File) && ~isfield(set0, 'shank_spacing'), ...
    'shank_spacing 0 leaves the probe alone and is not passed to Kilosort4');
check(strcmp(errorIdOf(@() dsr.runKilosort(DryRun=true, ProbeFile=probe2File, ...
    ExtraSettings=struct('shank_spacing', -5))), 'EphysDataset:runKilosort:BadShankSpacing'), ...
    'a negative shank_spacing is refused');

% run_ks4.py puts the true positions back in Kilosort4's output: channel
% positions by chanMap (here in another order, one site dropped), spike
% positions by the shift of the nearest site in the spaced layout.
py = findNumpyPython();
if py == ""
    fprintf('  (restore_positions check skipped: no Python with NumPy)\n');
else
    ksOut = fullfile(root, 'ks_spaced_out'); mkdir(ksOut);
    rows = [3 0 1];                                    % chanMap values Kilosort4 kept
    writeNPY(fullfile(ksOut, 'channel_map.npy'), int32(rows));
    writeNPY(fullfile(ksOut, 'channel_positions.npy'), single([prS.xc(rows + 1) prS.yc(rows + 1)]));
    near = [3 3 0 1 1];                                % site each spike sits by
    jit = [2 -4; -3 6; 1 1; -2 -7; 4 3];
    writeNPY(fullfile(ksOut, 'spike_positions.npy'), single([prS.xc(near + 1) prS.yc(near + 1)] + jit));
    pyScript = fullfile(root, 'restore_check.py');
    fid = fopen(pyScript, 'w');
    fprintf(fid, '%s\n', "import sys", "sys.path.insert(0, sys.argv[1])", "import run_ks4", ...
        "run_ks4.restore_positions(sys.argv[2], sys.argv[3], sys.argv[4])");
    fclose(fid);
    [st, out] = system(sprintf('"%s" "%s" "%s" "%s" "%s" "%s"', py, pyScript, fileparts(resS.scriptPath), ...
        ksOut, probe2File, resS.probeFile));
    if st ~= 0; fprintf(2, '%s\n', out); end
    cp = readNPY(fullfile(ksOut, 'channel_positions.npy'));
    sp = readNPY(fullfile(ksOut, 'spike_positions.npy'));
    check(st == 0 && isa(cp, 'single') && max(abs(double(cp) - [px2(rows + 1) py2(rows + 1)]), [], 'all') < 1e-4, ...
        'restore_positions: channel_positions.npy has the true positions, matched by chanMap');
    check(isa(sp, 'single') && max(abs(double(sp) - ([px2(near + 1) py2(near + 1)] + jit)), [], 'all') < 1e-4, ...
        'restore_positions: each spike moves back by the shift of its nearest site');
end

fprintf('\n== 13. detectSpikes (voltage thresholding) ==\n');
FsSpk = ds.Fs;                      % 30000
rng(7);
noiseSD = 5;                                    % uV white noise
Xs = noiseSD * randn(2*FsSpk, 2);               % 2 s, 2 channels
% Spike template: sharp negative trough (sigma 1.5 samples) + slower positive
% lobe. Element 11 (tw == 0) is the trough, 291.9 uV deep.
tw   = (-10:20).';
tmpl = -300*exp(-0.5*(tw/1.5).^2) + 60*exp(-0.5*((tw-8)/4).^2);
spkIdx = round((0.1:0.05:1.9).' * FsSpk);       % 37 troughs, 50 ms apart
Xs = injectSpikes(Xs, spkIdx,      1, tmpl, 11);
Xs = injectSpikes(Xs, spkIdx(1:10), 2, tmpl, 11);

% Threshold=8 robust SDs keeps false crossings of the 5 uV noise out of the
% exact-index checks (4 SDs over 60000 samples would let a couple through).
[tsS, wfS, infoS] = ds.detectSpikes(Xs, Filter=false, Threshold=8);
check(iscell(tsS) && numel(tsS) == 2, 'detectSpikes returns {1 x nChan} timestamps');
check(isequal(infoS.count, [numel(spkIdx) 10]), 'per-channel spike counts');
check(isequal(infoS.index{1}, spkIdx), 'trough-aligned sample indices exact (ch 1)');
check(max(abs(tsS{1} - (spkIdx-1)/FsSpk)) < 1e-12, 'timestamps = (row-1)/Fs');
check(abs(infoS.threshold(1) - 8*noiseSD) < 0.05*8*noiseSD, 'MAD threshold ~ 8 robust SDs');
check(all(infoS.amplitude{1} < -250), 'amplitudes are the signed trough values');

% Waveforms (requested by asking for a second output)
check(isequal(size(wfS{1}), [numel(spkIdx) 61]), 'waveform matrix [nSpikes x nWin]');
check(abs(infoS.waveformTimeMs(1) + 0.5) < 1e-12 && ...
      abs(infoS.waveformTimeMs(end) - 1.5) < 1e-12, 'default window spans -0.5 to 1.5 ms');
zc = find(infoS.waveformTimeMs == 0);
check(isscalar(zc) && max(abs(wfS{1}(:,zc) - infoS.amplitude{1})) < 1e-12, ...
    'waveforms centered on the aligned sample');
[~, wmin] = min(wfS{1}, [], 2);
check(all(wmin == zc), 'every waveform troughs at the center column');

% Default threshold (4 robust SDs) still finds every injected trough
[~, ~, info4] = ds.detectSpikes(Xs, Filter=false);
check(all(arrayfun(@(k) min(abs(info4.index{1} - k)), spkIdx) == 0), ...
    'default 4-SD MAD threshold finds every injected trough');

% Default band-pass path
[~, ~, infoF] = ds.detectSpikes(Xs, Threshold=8);
check(infoF.filterApplied && isequal(infoF.band, [500 5000]), 'default band 500-5000 Hz');
check(all(arrayfun(@(k) min(abs(infoF.index{1} - k)), spkIdx) <= 3), ...
    'band-pass detection within 3 samples of each true trough');
% NaN samples (blankArtifacts(Fill="nan")): the band-pass runs across them
% on a straight line, they stay NaN, and nothing is detected in or around them.
Xnan = Xs; Xnan(30501:32500, :) = NaN;          % the trough at 31500 inside
[~, ~, iNan] = ds.detectSpikes(Xnan, Threshold=8);
keptIdx = spkIdx(spkIdx <= 30500 | spkIdx > 32500);
check(isequal(iNan.count, [numel(keptIdx) 10]) && all(abs(iNan.index{1} - keptIdx) <= 3), ...
    'detectSpikes filters around NaN samples: every trough outside them, nothing in or next to them');

% Polarity / alignment
[~, ~, infoP] = ds.detectSpikes(-Xs, Filter=false, Threshold=8, ...
    Polarity="positive", Align="peak");
check(isequal(infoP.index{1}, spkIdx), 'positive polarity + peak alignment (inverted signal)');
[~, ~, infoB] = ds.detectSpikes(Xs, Filter=false, Threshold=8, ...
    Polarity="both", Align="extremum");
check(isequal(infoB.index{1}, spkIdx), 'polarity "both" + extremum alignment');
[~, ~, infoN] = ds.detectSpikes(Xs, Filter=false, Threshold=8, Align="none");
check(isequal(infoN.count, infoS.count) && ...
      all(infoN.index{1} <= spkIdx & infoN.index{1} >= spkIdx-3), ...
    'Align="none" timestamps the first threshold crossing');

% Minimum detection period: two troughs 0.5 ms (15 samples) apart
twP   = (-6:6).';
tmplP = -300*exp(-0.5*(twP/1.5).^2);
Xp = injectSpikes(noiseSD*randn(3000,1), [1000; 1015], 1, tmplP, 7);
[~, ~, iMin1] = ds.detectSpikes(Xp, Filter=false, Threshold=8, ...
    AlignWindowMs=0.2, MinPeriodMs=1);
check(isequal(iMin1.index{1}, 1000), 'MinPeriodMs=1 keeps only the first of two troughs 0.5 ms apart');
check(abs(iMin1.minPeriodMs - 1) < 1e-12 && iMin1.minPeriodSamples == 30, ...
    'min period reported in ms and samples');
[~, ~, iMin2] = ds.detectSpikes(Xp, Filter=false, Threshold=8, ...
    AlignWindowMs=0.2, MinPeriodMs=0.2);
check(isequal(iMin2.index{1}, [1000; 1015]), 'MinPeriodMs=0.2 keeps both troughs');

% Edge handling: an extra trough at sample 5, whose window runs off the start
Xe = injectSpikes(Xs, 5, 1, tmplP, 7);
tsE1          = ds.detectSpikes(Xe, Filter=false, Threshold=8, EdgeHandling="drop");
[tsE2, wfE2]  = ds.detectSpikes(Xe, Filter=false, Threshold=8, EdgeHandling="drop");
[tsE3, wfE3]  = ds.detectSpikes(Xe, Filter=false, Threshold=8, EdgeHandling="nan");
check(numel(tsE1{1}) == numel(spkIdx)+1, 'timestamps-only call keeps the edge spike');
check(numel(tsE2{1}) == numel(spkIdx) && size(wfE2{1},1) == numel(tsE2{1}), ...
    'EdgeHandling="drop" drops the edge spike from ts and wf together');
check(numel(tsE3{1}) == numel(spkIdx)+1 && all(isnan(wfE3{1}(1,1:10))), ...
    'EdgeHandling="nan" keeps the spike and pads the truncated window');

% TimeOffset
tsO = ds.detectSpikes(Xs, Filter=false, Threshold=8, TimeOffset=10);
check(max(abs(tsO{1} - (tsS{1} + 10))) < 1e-12, 'TimeOffset shifts every timestamp');

% Other threshold methods
[~, ~, iAbs] = ds.detectSpikes(Xs, Filter=false, ThresholdMethod="absolute", Threshold=100);
check(iAbs.threshold(1) == 100 && isnan(iAbs.noise(1)), 'absolute threshold in microvolts');
check(isequal(iAbs.index{1}, spkIdx), 'absolute threshold detects the injected troughs');
[~, ~, iStd] = ds.detectSpikes(Xs, Filter=false, ThresholdMethod="std");
check(iStd.noise(1) > infoS.noise(1), 'STD noise estimate inflated by spikes (MAD is robust)');
[~, ~, iPct] = ds.detectSpikes(Xs, Filter=false, ThresholdMethod="percentile", Threshold=99.9);
check(iPct.threshold(1) > 0 && iPct.count(1) > 0, 'percentile threshold detects spikes');

% Input / option guards
errId = '';
try
    ds.detectSpikes(randn(1,64), Filter=false);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:RowVector'), 'row-vector input rejected');

errId = '';
try
    ds.detectSpikes(Xs, Filter=false, ThresholdMethod="absolute");
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:NoThreshold'), 'absolute method requires a Threshold');

errId = '';
try
    ds.detectSpikes(Xs, Band=[500 FsSpk]);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:BandAboveNyquist'), 'band above Nyquist rejected');
check(strcmp(errorIdOf(@() ds.detectSpikes(Xs, GroupChannels=1.5)), 'EphysDataset:detectSpikes:BadGroupChannels') ...
    && strcmp(errorIdOf(@() ds.detectSpikes(Xs, GroupChannels=0)), 'EphysDataset:detectSpikes:BadGroupChannels'), ...
    'GroupChannels must be a positive whole number');

fprintf('\n== 13b. detectSpikes: channel groups and the fast paths == the plain loops ==\n');
% The detector filters and detects a group of channels at a time and cuts its
% alignment, dead-time and waveform steps without per-event loops. Its answer
% must be what the definition gives written out as plain loops (refDetect, a
% copy of the loops it replaced) - bit for bit - and must not depend on the
% group size.
rng(61);
nBk = 45000; nCk = 7;
Xk = 5 * randn(nBk, nCk);
Xk(:, 4) = 12 * randn(nBk, 1);
for c = 1:nCk
    Xk = injectSpikes(Xk, sort(randperm(nBk - 200, 40).' + 100), c, tmpl, 11);
end
Xk = injectSpikes(Xk, [3000; 3012; 3030; 3047], 1, tmpl, 11);     % bursts inside the 1 ms dead time
Xk = injectSpikes(Xk, [4; nBk - 3], 3, tmpl, 11);                 % windows past both ends
Xk(20000:20060, 2) = Xk(20000:20060, 2) - 250;                    % a run longer than the alignment window
Xn = Xk; Xn(10001:10500, 5) = NaN;                                % a NaN gap
refCases = {
    'band-passed, MAD, trough',      Xk, struct('Filter', true,  'Mult', 4, 'Polarity', "negative", 'Align', "trough",   'AlignWindowMs', 1,   'MinPeriodMs', 1,   'WindowMs', [-0.5 1.5])
    'unfiltered, both, extremum',    Xn, struct('Filter', false, 'Mult', 4, 'Polarity', "both",     'Align', "extremum", 'AlignWindowMs', 0.5, 'MinPeriodMs', 0.3, 'WindowMs', [-0.5 1.5])
    'positive, peak, no dead time',  Xk, struct('Filter', true,  'Mult', 3, 'Polarity', "positive", 'Align', "peak",     'AlignWindowMs', 0,   'MinPeriodMs', 0,   'WindowMs', [-1 2])
    'crossing sample (Align none)',  Xk, struct('Filter', false, 'Mult', 5, 'Polarity', "negative", 'Align', "none",     'AlignWindowMs', 1,   'MinPeriodMs', 1,   'WindowMs', [-0.5 1.5])
    };
for r = 1:size(refCases, 1)
    o = refCases{r, 3};
    a = {'Filter', o.Filter, 'Threshold', o.Mult, 'Polarity', o.Polarity, 'Align', o.Align, ...
        'AlignWindowMs', o.AlignWindowMs, 'MinPeriodMs', o.MinPeriodMs, 'WindowMs', o.WindowMs, 'Fs', Fs};
    [tsD, wfD, iD] = ds.detectSpikes(refCases{r, 2}, a{:});
    Ref = refDetect(ds, refCases{r, 2}, Fs, o);
    check(isequal(iD.index, Ref.idx) && isequal(iD.amplitude, Ref.amp) && isequaln(wfD, Ref.wf) ...
        && isequal(iD.threshold, Ref.thr) && isequal(tsD, cellfun(@(i) (i - 1) / Fs, Ref.idx, 'UniformOutput', false)) ...
        && sum(iD.count) > 100, ...
        sprintf('%s: indices, amplitudes, waveforms and thresholds equal the plain loops (%d events)', refCases{r, 1}, sum(iD.count)));
    sameAll = true;
    for gc = [2 3 4 7]
        [tsG, wfG, iG] = ds.detectSpikes(refCases{r, 2}, a{:}, 'GroupChannels', gc);
        sameAll = sameAll && sameDetection(tsD, wfD, iD, tsG, wfG, iG);
    end
    check(sameAll, sprintf('%s: any group size (2, 3, 4, 7 channels) gives the identical result', refCases{r, 1}));
end
% A recording of 7 channels streamed in chunks, so the groups split it: the
% group size changes nothing, with per-chunk and with recording-wide thresholds,
% artifacts erased and the events of a period rejected, coincident copies removed.
gFolder = fullfile(root, 'G7_260101_130000');
mkdir(gFolder);
nRg = 24000;
rng(62);
Yg = 5 * randn(nRg, nCk);
for c = 1:nCk
    Yg = injectSpikes(Yg, sort(randperm(nRg - 200, 30).' + 100), c, tmpl, 11);
end
Yg = injectSpikes(Yg, [5999; 6000; 6001; 12000; 18000], 1, tmpl, 11);        % around the joins
Yg = injectSpikes(Yg, [6003; 12004], 2, 0.6 * tmpl, 11);
writeInfoRHD(fullfile(gFolder, 'info.rhd'), nCk, Fs);
writeDat(fullfile(gFolder, 'amplifier.dat'), int16(round(Yg.' / 0.195)), 'int16');
writeDat(fullfile(gFolder, 'time.dat'), int32(0:nRg-1), 'int32');
writeDat(fullfile(gFolder, 'digitalin.dat'), uint16(zeros(1, nRg)), 'uint16');
dsG = EphysDataset(gFolder);
gArgs = {{'MaxChunkSamples', 6000, 'Waveforms', true, 'ArtifactIntervals', [0.05 0.07; 0.3 0.31]}
         {'MaxChunkSamples', 6000, 'Waveforms', true, 'ThresholdScope', "recording"}
         {'MaxChunkSamples', 6000, 'Waveforms', true, 'ThresholdScope', "recording", 'ThresholdMethod', "std", ...
          'RejectIntervals', [0.2 0.21], 'Coincidence', "remove", 'SitePositions', [0 0; 0 20; 0 40; 0 60; NaN NaN; 0 100; 0 120]}
         {'MaxChunkSamples', 9000, 'Filter', false, 'ThresholdMethod', "percentile", 'Threshold', 99.5, 'Waveforms', true}};
for r = 1:numel(gArgs)
    [tsD, wfD, iD] = dsG.detectSpikes(gArgs{r}{:});
    sameAll = sum(iD.count) > 50;
    for gc = [2 3]
        [tsG, wfG, iG] = dsG.detectSpikes(gArgs{r}{:}, 'GroupChannels', gc);
        sameAll = sameAll && sameDetection(tsD, wfD, iD, tsG, wfG, iG);
    end
    check(sameAll, sprintf('whole recording, 7 channels, case %d: groups of 2 and 3 channels give the identical result', r));
end
% What each chunk was detected against and found (chunkThreshold).
[~, ~, iC] = dsG.detectSpikes(MaxChunkSamples=6000);
cT = iC.chunkThreshold;
check(isequal(size(cT.threshold), [4 nCk]) && isequal(cT.threshold, iC.threshold) && isequal(cT.noise, iC.noise) ...
    && isequal(cT.startSec, ([iC.chunks.sampleOffset].' / Fs)) && isequal([iC.chunks.startSec].', cT.startSec) ...
    && isequal(cT.durationSec, 6000 / Fs * ones(4, 1)) && isequal(sum(cT.count, 1), iC.count) ...
    && max(abs(cT.rate .* cT.durationSec - cT.count), [], 'all') < 1e-9 && isequal(cT.degenerate, iC.degenerate), ...
    'chunkThreshold: per chunk and channel the threshold, noise, event count and rate; chunk start times');

fprintf('\n== 14. detectSpikes over a whole recording (streaming) ==\n');
% One-file-per-signal fixture with known troughs, detected chunk by chunk. The
% streamed result must match detecting on the whole recording in one block.
spkFolder = fullfile(root, 'A2_260101_130000');
mkdir(spkFolder);
nChanSpk = 2;
nSampRec = 12000;                                % 0.4 s at 30 kHz
rng(11);
XuV  = 5 * randn(nSampRec, nChanSpk);            % microvolts
twR   = (-10:20).';
tmplR = -300*exp(-0.5*(twR/1.5).^2) + 60*exp(-0.5*((twR-8)/4).^2);
% Troughs: near the very start, straddling the 2000-sample chunk boundaries
% (1990 / 4010 / 7999), and running past the end of the recording (11960).
recIdx = [6; 500; 1990; 2060; 4010; 6000; 7999; 9000; 10000; 11960];
XuV = injectSpikes(XuV, recIdx,      1, tmplR, 11);
XuV = injectSpikes(XuV, recIdx(1:4), 2, tmplR, 11);
ampI16spk = int16(round(XuV.' / 0.195));         % [nChan x nSamp] stored codes
writeInfoRHD(fullfile(spkFolder, 'info.rhd'), nChanSpk, Fs);
writeDat(fullfile(spkFolder, 'amplifier.dat'), ampI16spk, 'int16');
writeDat(fullfile(spkFolder, 'time.dat'), int32(0:nSampRec-1), 'int32');
writeDat(fullfile(spkFolder, 'digitalin.dat'), uint16(zeros(1,nSampRec)), 'uint16');

dsSpk = EphysDataset(spkFolder);
datRec = dsSpk.readData();
Xrec   = datRec.amplifier;                       % the same microvolts, in one block

% Reference: the whole recording detected as a single block.
absArgs = {'Filter', false, 'ThresholdMethod', "absolute", 'Threshold', 100};
[tsBlk, wfBlk, iBlk] = dsSpk.detectSpikes(Xrec, absArgs{:});
check(isequal(iBlk.index{1}, recIdx), 'block reference finds every injected trough');

% Streamed over 6 chunks of 2000 samples.
[tsStr, wfStr, iStr] = dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:});
check(numel(iStr.chunks) == 6 && isequal([iStr.chunks.sampleOffset], 0:2000:10000), ...
    'recording streamed in 6 chunks with contiguous sample offsets');
check(iStr.source == "recording" && iStr.thresholdScope == "chunk", ...
    'info flags whole-recording mode and per-chunk thresholds');
check(isequal(size(iStr.threshold), [6 nChanSpk]), 'threshold reported per chunk x channel');
check(iStr.nSamples == nSampRec && abs(iStr.durationSec - nSampRec/Fs) < 1e-12, ...
    'nSamples / durationSec cover the whole recording');
check(isequal(iStr.index{1}, recIdx) && isequal(iStr.index{2}, recIdx(1:4)), ...
    'streamed indices are recording-global and exact, across chunk boundaries');
check(isequal(iStr.index, iBlk.index) && isequal(iStr.count, iBlk.count), ...
    'streamed detection == single-block detection (indices and counts)');
check(max(abs(tsStr{1} - (recIdx-1)/Fs)) < 1e-12, 'timestamps = (index-1)/Fs');
check(isequal(tsStr, tsBlk), 'streamed timestamps == single-block timestamps');
check(isequaln(wfStr{1}, wfBlk{1}) && isequaln(wfStr{2}, wfBlk{2}), ...
    'streamed waveforms == single-block waveforms (NaN padding included)');
% Chunk boundaries must not truncate a waveform; only the recording edges do.
bnd = find(recIdx == 1990);
check(all(isfinite(wfStr{1}(bnd,:))), 'waveform straddling a chunk boundary is complete');
check(any(isnan(wfStr{1}(1,:))) && any(isnan(wfStr{1}(end,:))), ...
    'waveforms past the start/end of the recording are NaN-padded');
check(isequal(iStr.nEdgeWindows, iBlk.nEdgeWindows), ...
    'edge-window count matches the single-block result');

% A subset/reorder of channels applies to every chunk.
[~, ~, iCh] = dsSpk.detectSpikes('MaxChunkSamples', 2000, 'ChannelOrder', 2, absArgs{:});
check(iCh.nChan == 1 && isequal(iCh.index{1}, recIdx(1:4)), ...
    'ChannelOrder subsets the channels detected on');

% Default (band-pass + MAD) path over the recording.
[~, ~, iDef] = dsSpk.detectSpikes(MaxChunkSamples=2000, Threshold=8);
check(all(arrayfun(@(k) min(abs(iDef.index{1} - k)), recIdx) <= 3), ...
    'band-pass streaming detects every injected trough within 3 samples');
check(iDef.edgePadSamples >= round(0.010*Fs), 'edge padding at least EdgePadMs');
% A low band edge rings for longer than 10 ms: the context grows to 4 periods
% of it, and the streamed band-pass matches the single block at the joins
% (the trough at 9000 sits one pad from a block that ends on another spike).
loArgs = {'Band', [100 5000], 'ThresholdMethod', "absolute", 'Threshold', 12, 'MinPeriodMs', 0.2};
[~, ~, iLoB] = dsSpk.detectSpikes(Xrec, loArgs{:});
[~, ~, iLoS] = dsSpk.detectSpikes(loArgs{:}, 'MaxChunkSamples', 2000);
check(iLoS.edgePadSamples == 4 * Fs / 100 && isequal(iLoS.index, iLoB.index) ...
    && max(abs(iLoS.amplitude{1} - iLoB.amplitude{1})) < 0.02, ...
    'a [100 5000] Hz band streams with 4 periods of 100 Hz of context and matches the single block');

% Progress reporting runs once per chunk.
nProg = 0;
dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'ProgressFcn', @progTick);
check(nProg == 6, 'ProgressFcn called once per chunk');

% UseParallel must give exactly the serial result (or fall back to serial with
% a warning where no pool is available). info.options records the call
% itself (UseParallel, MaxWorkers), so it is left out of the comparison.
noOpts = @(i) rmfield(i, 'options');
if slowPool
    fprintf('  (skipped: the process pool is tagged Slow and left out)\n');
else
[tsPar, wfPar, iPar] = dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, ...
    'UseParallel', true);
check(isequal(tsPar, tsStr) && isequaln(wfPar, wfStr), ...
    'UseParallel timestamps and waveforms == serial (split format)');
check(isequaln(noOpts(iPar), noOpts(iStr)) && iPar.options.UseParallel && ~iStr.options.UseParallel, ...
    'UseParallel info == serial (split format); info.options records the call');
[~, ~, iParDef] = dsSpk.detectSpikes(MaxChunkSamples=2000, Threshold=8, UseParallel=true);
check(isequaln(noOpts(iParDef), noOpts(iDef)), 'UseParallel == serial with band-pass + MAD thresholds');
[~, wfSerT, iSerT] = ds.detectSpikes(Filter=false, ThresholdMethod="percentile", ...
    Threshold=99, Waveforms=true);
[~, wfParT, iParT] = ds.detectSpikes(Filter=false, ThresholdMethod="percentile", ...
    Threshold=99, Waveforms=true, UseParallel=true);
check(isequaln(noOpts(iParT), noOpts(iSerT)) && isequaln(wfParT, wfSerT) && numel(iParT.chunks) == 2, ...
    'UseParallel == serial across traditional *.rhd files');

% MaxWorkers caps the chunks in flight without changing the result; 1 means
% serial (with the fall-back warning), whether or not a pool is available.
[~, ~, iPar2] = dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'UseParallel', true, 'MaxWorkers', 2);
check(isequaln(noOpts(iPar2), noOpts(iStr)), 'MaxWorkers=2 gives the serial result');
lastwarn('');
[~, ~, iOne] = dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'UseParallel', true, 'MaxWorkers', 1);
[~, wid] = lastwarn;
check(strcmp(wid, 'EphysDataset:detectSpikes:SerialFallback') && isequaln(noOpts(iOne), noOpts(iStr)), ...
    'MaxWorkers=1 falls back to serial with a warning and the same result');
nProg = 0;
dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'ProgressFcn', @progTick, 'UseParallel', true);
check(nProg == 6, 'ProgressFcn is called once per chunk in parallel mode too');
% A worker error surfaces with the identifier the serial path raises, and a
% ProgressFcn that throws (the pipeline's cancel) stops the loop and leaves no
% future queued or running on the pool.
check(strcmp(errorIdOf(@() dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'ChannelOrder', 99, 'UseParallel', true)), ...
    errorIdOf(@() dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'ChannelOrder', 99))), ...
    'a worker error carries the serial error identifier');
nProg = 0;
check(strcmp(errorIdOf(@() dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'UseParallel', true, ...
    'ProgressFcn', @cancelAfterTwo)), 'test:Cancel'), 'a throwing ProgressFcn aborts a parallel run');
pl = gcp('nocreate');
if ~isempty(pl)
    tq = tic;
    while toc(tq) < 10 && (~isempty(pl.FevalQueue.QueuedFutures) || ~isempty(pl.FevalQueue.RunningFutures))
        pause(0.1);
    end
    check(isempty(pl.FevalQueue.QueuedFutures) && isempty(pl.FevalQueue.RunningFutures), ...
        'canceling leaves no future queued or running on the pool');
end
end
% artifactIntervals / analyzeArtifacts over the same six split chunks give the
% same intervals and summary from the pool.
dsSpk.ArtifactConfig.Enabled = true;
dsSpk.ArtifactConfig.Method = "microvolts";
dsSpk.ArtifactConfig.Threshold = 100;
dsSpk.ArtifactConfig.MinChannels = 1;
ivSer = dsSpk.artifactIntervals(MaxChunkSamples=2000);
smSer = dsSpk.analyzeArtifacts(MaxChunkSamples=2000);
if ~slowPool
    ivPar = dsSpk.artifactIntervals(MaxChunkSamples=2000, UseParallel=true);
    check(~isempty(ivSer) && isequal(ivSer, ivPar), 'artifactIntervals over 6 split chunks: parallel == serial');
    smPar = dsSpk.analyzeArtifacts(MaxChunkSamples=2000, UseParallel=true);
    check(isequaln(smSer, smPar) && smSer.nSamples == nSampRec && numel(smSer.files) == 6, ...
        'analyzeArtifacts over 6 split chunks: parallel == serial, MaxChunkSamples honored');
end
check(size(smSer.intervals, 1) == smSer.nIntervals && all(smSer.intervals(:, 2) > smSer.intervals(:, 1)) ...
    && isequal(mergeTouching(smSer.intervals), ivSer), ...
    'analyzeArtifacts returns every detected interval, recording-relative; artifactIntervals joins those that touch across chunks');
dsSpk.ArtifactConfig.Enabled = false;

% Guards
errId = '';
try
    ds.detectSpikes(Xs, Filter=false, ChannelOrder=1);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:BlockOption'), ...
    'streaming-only options rejected for a data block');

errId = '';
try
    dsSpk.detectSpikes(Fs=30000);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:FsNotAllowed'), ...
    'Fs cannot be overridden over a whole recording');

errId = '';
try
    EphysDataset().detectSpikes();
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:NoData'), ...
    'no data block and no recording folder is an error');

fprintf('\n== 15. JSON helpers, manifest v2, sorting/behavior association ==\n');
% writeJsonFile / readJsonFile
jf = fullfile(root, 'json_test.json');
js = struct('a', Inf, 'b', NaN, 'c', [1 -Inf 3], 'd', "x", 'e', struct('f', 2));
writeJsonFile(jf, js, NonFinite="string");
jr = readJsonFile(jf);
check(strcmp(jr.a, 'Inf') && strcmp(jr.b, 'NaN') && iscell(jr.c) && strcmp(jr.c{2}, '-Inf') ...
    && jr.c{1} == 1 && strcmp(jr.d, 'x') && jr.e.f == 2, ...
    'writeJsonFile(NonFinite="string") writes Inf/-Inf/NaN as strings');
check(isempty(dir(fullfile(root, '~*.partial'))), 'writeJsonFile leaves no partial file behind');
writeJsonFile(jf, struct('m', [1 NaN; Inf 4; 5 6], 'n', [1 2; 3 4], 'v', [1 NaN 3]), NonFinite="string");
tm = fileread(jf);
jm = readJsonFile(jf);
check(isequal(size(jm.n), [2 2]) && jm.n(1, 2) == 2 && jm.n(2, 1) == 3 && iscell(jm.m) && numel(jm.m) == 3 ...
    && isequal(jm.m{1}, {1; 'NaN'}) && isequal(jm.m{2}, {'Inf'; 4}) && isequal(jm.m{3}, [5; 6]) && iscell(jm.v) && strcmp(jm.v{2}, 'NaN'), ...
    'a matrix with a non-finite number is written row by row: a list of its rows, not column by column');
check(strcmp(jsonencode(stringifyNonFinite([1 NaN; 3 4])), '[[1,"NaN"],[3,4]]') ...
    && strcmp(jsonencode(stringifyNonFinite([1 2; 3 4])), '[[1,2],[3,4]]') && contains(tm, '"NaN"'), ...
    'stringifyNonFinite: a [2x2] stays [[..],[..]]');
writeJsonFile(jf, struct('a', NaN, 'b', 3));
jr = readJsonFile(jf);
check(isempty(jr.a) && jr.b == 3, 'default NonFinite="null" writes NaN as null');
check(isempty(readJsonFile(fullfile(root, 'nope.json'), ErrorOnFail=false)), ...
    'readJsonFile(ErrorOnFail=false) returns [] for a missing file');
errId = '';
try
    readJsonFile(fullfile(root, 'nope.json'));
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'readJsonFile:NotFound'), 'readJsonFile errors on a missing file by default');

% probeMapProblems / writeProbeMap: what Kilosort 4.1.7 reads from a probe .json.
good = struct('chanMap', [0 1], 'xc', [0 0], 'yc', [0 20], 'kcoords', [0 0], 'n_chan', 2, 'notes', "two");
check(isempty(probeMapProblems(good)), 'a complete probe map has no problems');
pr = probeMapProblems(rmfield(good, 'kcoords'));
check(isscalar(pr) && startsWith(pr, "no kcoords"), 'kcoords is required: Kilosort4 has no default for it');
ex = good; ex.siteNames = {'a', 'b'};
pr = probeMapProblems(ex);
check(isscalar(pr) && contains(pr, "'siteNames' is a list"), 'any other list in the file stops Kilosort4 loading it');
ex = good; ex.version = 2; ex.source = struct('vendor', "x");
check(isempty(probeMapProblems(ex)), 'a number or a nested object beside the site arrays is fine');
bad = good; bad.yc = [0 20 40]; bad.chanMap = [0 1.5]; bad.n_chan = 0;
pr = probeMapProblems(bad);
check(numel(pr) == 3 && any(contains(pr, "differ in length")) && any(contains(pr, "0-based integer")) ...
    && any(contains(pr, "n_chan")), 'mismatched lengths, a fractional chanMap and a bad n_chan are each named');
from1 = good; from1.chanMap = [1 2];
pr = probeMapProblems(from1);
check(isscalar(pr) && contains(pr, "subtract 1"), 'a chanMap counted from 1 is a problem');
short = good; short.n_chan = 1;                       % n_chan written from the 0-based map's largest value
part = good; part.chanMap = [1 3]; part.n_chan = 4;   % two of four rows, row 0 not on the probe
high = good; high.chanMap = [64 65];                  % rows past n_chan, but not past a larger recording's .bin
check(isempty(probeMapProblems(short)) && isempty(probeMapProblems(part)) && isempty(probeMapProblems(high)), ...
    'an n_chan one short, a map without row 0 and a map of higher rows are not taken for one counted from 1');
prNone = probeMapProblems(fullfile(root, 'nope.json'));
noProbe = fullfile(root, 'noprobe.json');   % a JSON file, but no probe: every field is missing
writeJsonFile(noProbe, struct('b', 3));
prJson = probeMapProblems(noProbe);
check(numel(probeMapProblems(struct('extra', [1 2]))) == 6 ...
    && isscalar(prNone) && startsWith(prNone, "file not found") ...
    && numel(prJson) == 5 && startsWith(prJson(1), "no chanMap"), ...
    'every missing field is named; a missing file and a JSON file that is no probe are reported');
% A null decodes like an empty list, which Kilosort4 would reject as one, so it is flagged too.
check(any(startsWith(probeMapProblems(jf), "'a' is a list")), 'a null field is flagged as a list');
pm = fullfile(root, 'probe_one.json');
writeProbeMap(pm, struct('chanMap', 3, 'xc', 0, 'yc', 0, 'kcoords', 0, 'n_chan', 4));
txt = fileread(pm);
check(~isempty(regexp(txt, '"chanMap":\s*\[\s*3\s*\]', 'once')) && ~isempty(regexp(txt, '"kcoords":\s*\[\s*0\s*\]', 'once')) ...
    && ~isempty(regexp(txt, '"n_chan":\s*4', 'once')), ...
    'writeProbeMap writes a one-site map with every site array as a JSON list and n_chan bare');
pj = readJsonFile(pm);
check(pj.chanMap == 3 && pj.n_chan == 4 && isempty(probeMapProblems(pm)), 'and it reads back as a probe without problems');
errId = '';
try
    writeProbeMap(pm, rmfield(good, 'xc'));
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'writeProbeMap:BadProbe') && readJsonFile(pm).chanMap == 3, ...
    'writeProbeMap refuses a probe Kilosort4 could not read and leaves the file alone');

% Manifest v2 round trip on a copy of the two-file dataset.
mdsDir = fullfile(root, 'mds');
mkdir(mdsDir);
copyfile(fullfile(dsFolder, '*.rhd'), mdsDir);
sortDir = fullfile(root, 'phy_manual');
mkdir(sortDir);
fidp = fopen(fullfile(sortDir, 'params.py'), 'w'); fprintf(fidp, 'sample_rate = %g\n', Fs); fclose(fidp);
fidp = fopen(fullfile(sortDir, 'spike_clusters.npy'), 'w'); fwrite(fidp, 0); fclose(fidp);
fidp = fopen(fullfile(sortDir, 'cluster_group.tsv'), 'w');
fprintf(fidp, 'cluster_id\tgroup\n0\tgood\n1\tmua\n'); fclose(fidp);
behFile = fullfile(root, 'beh_session.mat');
Data = struct('TrialIndex', {1, 2}); Info = struct('Subject', 'subjA'); %#ok<NASGU>
save(behFile, 'Data', 'Info');

dsm = EphysDataset(mdsDir);
dsm.ProbeFile = probeFile;
dsm.ExcludeChannels = [2 3];
dsm.ManualArtifacts = [0.001 0.002; 0.005 0.006];
dsm.SortingDir = sortDir;
dsm.BehaviorFile = behFile;
dsm.writeManifest();
m = readJsonFile(dsm.manifestFile());
check(strcmp(m.schema, 'intan-dataset-manifest/2'), 'manifest schema is v2');
% The fixture's two files both start at timestamp 0: the second begins 256 samples before the first ended.
check(numel(m.metadata.per_file) == 2 && m.metadata.per_file(1).samples == samplesPerFile ...
    && m.metadata.per_file(2).name == string(dsm.PerFile(2).name) && all([m.metadata.per_file.num_gaps] == 0) ...
    && isempty(m.metadata.per_file(1).gap_before) && m.metadata.per_file(2).gap_before == -samplesPerFile ...
    && isscalar(m.metadata.gaps) && m.metadata.gaps.file == "rec_002.rhd" && m.metadata.gaps.row == samplesPerFile + 1 ...
    && m.metadata.gaps.samples == -samplesPerFile && contains(fileread(dsm.manifestFile()), '"gaps": ['), ...
    'manifest metadata: a per-file list (samples, gaps inside, samples missing before) and the list of gaps, a list also of one');
check(isscalar(dsm.Gaps) && isequal(fieldnames(dsm.Gaps), {'file'; 'row'; 'samples'}) && dsm.Gaps.samples == -samplesPerFile, ...
    'Gaps: the reader''s jump, with its fields');
check(isequal(size(m.manual_artifacts), [2 2]), 'manifest stores manual_artifacts');
check(strcmp(m.sorting.source, 'manual') && m.sorting.curated && m.sorting.num_units == 2 ...
    && strcmp(m.sorting.results_dir, sortDir), 'manifest sorting block (manual, curated, 2 units)');
check(strcmp(m.behavior.file, behFile), 'manifest behavior file');

ds2 = EphysDataset(mdsDir);
tf2 = ds2.applyManifest();
check(tf2 && isequal(ds2.ExcludeChannels, [2 3]) && ds2.ProbeFile == string(probeFile), ...
    'applyManifest restores probe + exclusions');
check(isequal(ds2.ManualArtifacts, [0.001 0.002; 0.005 0.006]), 'applyManifest restores manual artifacts');
check(ds2.SortingDir == string(sortDir) && strcmp(ds2.sortingResultsDir(), sortDir) ...
    && ds2.hasKilosortResults() && ds2.hasPhyOutput(), ...
    'applyManifest restores a manual sorting dir; accessors follow it');
check(ds2.BehaviorFile == string(behFile), 'applyManifest restores the behavior file');

dsm.ManualArtifacts = [0.003 0.004];
dsm.ArtifactAdjustments = [0.01 0.011 0.0095 0.0112];
dsm.writeManifest();
ds3 = EphysDataset(mdsDir);
ds3.applyManifest();
check(isequal(ds3.ManualArtifacts, [0.003 0.004]), 'a single manual period survives the jsondecode collapse');
check(isequal(ds3.ArtifactAdjustments, [0.01 0.011 0.0095 0.0112]), ...
    'a moved detected artifact is saved in the manifest and restored (one row survives the collapse)');
dsm.ArtifactAdjustments = [0.01 0.011 0.0095 0.0112; 0.02 0.021 0.02 0.0215];
dsm.writeManifest();
ds3b = EphysDataset(mdsDir);
ds3b.applyManifest();
check(isequal(ds3b.ArtifactAdjustments, dsm.ArtifactAdjustments), 'several moved artifacts round-trip');
m = readJsonFile(dsm.manifestFile());
check(~m.artifacts.exists && isempty(m.artifacts.detected) && m.artifacts.manual == 1 && m.artifacts.adjusted == 2 ...
    && isempty(m.artifacts.handling) && string(m.artifacts.file) == dsm.artifactsFile(), ...
    'artifacts block without an interval file or a config: names the file, counts manual / moved, detected null, handling empty');
writeJsonFile(dsm.artifactsFile(), struct('schema', "ephys-artifacts/3", 'dataset', dsm.Name, 'fingerprint', "x", ...
    'intervals', [0.1 0.3; 1 1.5; 2 2.1], 'nIntervals', 3, 'created', "2026-10-02 00:30:00"));
dsm.ArtifactHandling = struct('auto_detection', true, ...
    'sorting', struct('periods', "manual + automatic", 'treatment', "noise fill"), 'noise_band_hz', 0, 'noise_seed', NaN);
dsm.writeManifest();
m = readJsonFile(dsm.manifestFile());
check(m.artifacts.exists && m.artifacts.detected == 3 && abs(m.artifacts.detected_s - 0.8) < 1e-9 ...
    && string(m.artifacts.created) == "2026-10-02 00:30:00" ...
    && string(m.artifacts.handling.sorting.treatment) == "noise fill", ...
    'artifacts block counts the detected artifacts in the interval file and records the handling');
delete(dsm.artifactsFile());
dsm.ArtifactAdjustments = zeros(0, 4);
dsm.writeManifest();
ds3.SortingDir = "";
check(strcmp(ds3.sortingResultsDir(), ds3.kilosortResultsDir()) && ~ds3.hasKilosortResults(), ...
    'sortingResultsDir falls back to kilosortResultsDir when SortingDir is empty');
s3 = ds3.sortingStruct();
check(strcmp(s3.source, 'auto') && s3.results_dir == "" && isnan(s3.num_units), ...
    'sortingStruct reports auto / no results when nothing is sorted');

% Auto-discovered sorting is reported without pinning it.
autoDir = ds3.kilosortDir();
mkdir(autoDir);
copyfile(fullfile(sortDir, 'params.py'), autoDir);
copyfile(fullfile(sortDir, 'spike_clusters.npy'), autoDir);
fidp = fopen(fullfile(autoDir, 'cluster_KSLabel.tsv'), 'w');
fprintf(fidp, 'cluster_id\tKSLabel\n0\tgood\n'); fclose(fidp);
s3 = ds3.sortingStruct();
check(strcmp(s3.source, 'auto') && strcmp(s3.results_dir, autoDir) && ~s3.curated && s3.num_units == 1, ...
    'sortingStruct reports an auto-discovered, uncurated run');
ds3.writeManifest();
ds3b = EphysDataset(mdsDir);
ds3b.applyManifest();
check(ds3b.SortingDir == "", 'an auto sorting association is not pinned on restore');

% Tags: the property keeps exactly what TagSet.require returns, the manifest carries them.
dtg = EphysDataset(mdsDir, AutoMetadata=false);
check(isequal(dtg.Tags, {}) && isequal(dtg.Tags, TagSet.require(dtg.Tags)), 'Tags: an untagged dataset holds {} (0x0), as TagSet gives it');
dtg.Tags = {'B', 'a', ' b '};
check(isequal(dtg.Tags, {'a', 'b'}), 'Tags: set sorted, lowercase, unique');
dtg.Tags = {};
check(isequal(dtg.Tags, {}) && isequal(dtg.Tags, TagSet.require(dtg.Tags)), 'Tags: assigning {} keeps the 0x0 empty set');
dtg.Tags = "Pilot";
check(isequal(dtg.Tags, {'pilot'}), 'Tags: a string is one tag');
tgId = @(v) errorIdOf(@() assignTags(dtg, v));
check(strcmp(tgId({'ok', 'bad tag!'}), 'TagSet:Invalid') && strcmp(tgId(num2cell(string(1:13))), 'TagSet:TooMany') ...
    && isequal(dtg.Tags, {'pilot'}), 'Tags: an invalid or too long set errors and leaves the tags as they were');
dsm.Tags = {'pilot', 'Draft'};
dsm.writeManifest();
m = readJsonFile(dsm.manifestFile());
check(isequal(m.tags, {'draft'; 'pilot'}), 'manifest: tags is a sorted array of strings');
dtg = EphysDataset(mdsDir, AutoMetadata=false);
dtg.applyManifest();
check(isequal(dtg.Tags, {'draft', 'pilot'}), 'applyManifest restores the tags exactly');
dsm.Tags = {'solo'};
dsm.writeManifest();
dtg = EphysDataset(mdsDir, AutoMetadata=false);
dtg.applyManifest();
check(isequal(dtg.Tags, {'solo'}), 'one tag survives the jsondecode collapse (a 1x1 cell)');
dsm.Tags = {};
dsm.writeManifest();
m = readJsonFile(dsm.manifestFile());
dtg = EphysDataset(mdsDir, AutoMetadata=false);
dtg.Tags = {'stale'};
dtg.applyManifest();
check(isfield(m, 'tags') && isempty(m.tags) && isequal(dtg.Tags, {}), 'no tags: written as [], restored as {} (the file wins)');
mt = struct('schema', "intan-dataset-manifest/2", 'exclude_channels', "4");
writeJsonFile(dsm.manifestFile(), mt);
dtg = EphysDataset(mdsDir, AutoMetadata=false);
lastwarn('');
dtg.applyManifest();
[~, wid] = lastwarn();
check(isequal(dtg.Tags, {}) && ~strcmp(wid, 'EphysDataset:applyManifest:Tags'), 'a manifest without a tags key loads {} without a warning');
mt.tags = {'Pilot'; 'pilot'; 'bad tag!'; 'ok'};
writeJsonFile(dsm.manifestFile(), mt);
dtg = EphysDataset(mdsDir, AutoMetadata=false);
lastwarn('');
dtg.applyManifest();
[wmsg, wid] = lastwarn();
check(isequal(dtg.Tags, {'ok', 'pilot'}) && strcmp(wid, 'EphysDataset:applyManifest:Tags') ...
    && contains(wmsg, 'bad tag!') && contains(wmsg, '1 tag(s) dropped'), ...
    'applyManifest lowercases and de-duplicates silently, drops an invalid tag and warns, naming it');
mt.tags = cellstr("t" + string(1:14));
writeJsonFile(dsm.manifestFile(), mt);
dtg = EphysDataset(mdsDir, AutoMetadata=false);
lastwarn('');
dtg.applyManifest();
[wmsg, wid] = lastwarn();
check(numel(dtg.Tags) == TagSet.MaxTags && strcmp(wid, 'EphysDataset:applyManifest:Tags') && contains(wmsg, '2 tag(s) dropped') ...
    && dtg.ExcludeChannels == 4, 'a hand-edited manifest over the limit keeps the first 12, warns, and the rest of it is still read');
mt.tags = {'ok'; []};
mt.manual_artifacts = [1 2; 5 6];
writeJsonFile(dsm.manifestFile(), mt);
dtg = EphysDataset(mdsDir, AutoMetadata=false);
lastwarn('');
dtg.applyManifest();
[~, wid] = lastwarn();
check(isequal(dtg.Tags, {'ok'}) && strcmp(wid, 'EphysDataset:applyManifest:Tags') ...
    && isequal(dtg.ManualArtifacts, [1 2; 5 6]), ...
    'applyManifest: a null among the tags is dropped with a warning, and the fields after tags are still restored');
mt = rmfield(mt, 'manual_artifacts');
mt.tags = [];
writeJsonFile(dsm.manifestFile(), mt);
dtg = EphysDataset(mdsDir, AutoMetadata=false);
dtg.applyManifest();
check(isequal(dtg.Tags, {}), 'applyManifest: tags [] loads {}');
dsm.Tags = {};
dsm.writeManifest();

% No migration: a schema /1 manifest is refused like any other schema but the current one.
m1 = struct('schema', "intan-dataset-manifest/1", 'probe', struct('file', probeFile), ...
    'exclude_channels', "4");
writeJsonFile(dsm.manifestFile(), m1);
ds4 = EphysDataset(mdsDir);
ws = warning('off', 'EphysDataset:applyManifest:Schema');
[tf4, why4] = ds4.applyManifest();
warning(ws);
check(~tf4 && contains(why4, "unknown schema") && isempty(ds4.ExcludeChannels) && ds4.ProbeFile == "" ...
    && isequal(EphysDataset.ManifestSchemasAccepted, "intan-dataset-manifest/2"), ...
    'a schema /1 manifest is refused: nothing is restored, and only the current schema is accepted');
ws = warning('off', 'EphysDataset:writeManifest:Kept');
check(~dsm.writeManifest() && isequal(readJsonFile(dsm.manifestFile()).schema, 'intan-dataset-manifest/1'), ...
    'writeManifest leaves a manifest of another schema as it is');
warning(ws);
writeJsonFile(dsm.manifestFile(), struct('schema', "something/9", 'exclude_channels', "5"));
ds5 = EphysDataset(mdsDir);
ws = warning('off', 'EphysDataset:applyManifest:Schema');
tf5 = ds5.applyManifest();
warning(ws);
check(~tf5 && isempty(ds5.ExcludeChannels), 'a manifest with an unknown schema is ignored');

fprintf('\n== 16a. the manifest is not reverted by a session that was open meanwhile ==\n');
lostDir = fullfile(root, 'lost');
mkdir(lostDir);
lostName = "lost_260101_120000";
dA = EphysDataset(lostDir, AutoMetadata=false, Name=lostName);
dA.Tags = {'one'};
dA.ManualArtifacts = [1 2];
dA.writeManifest();
dB = EphysDataset(lostDir, AutoMetadata=false, Name=lostName);   % a second session
dB.applyManifest();
dB.Tags = {'one', 'fromb'};
dB.ManualArtifacts = [1 2; 5 6];
dB.ExcludeChannels = 3;
dB.Processing.spikes = struct('file', "s.mat", 'created', "2026-10-31 00:00:00", 'run_id', "", 'options', struct('a', 1), 'options_hash', "cfg-b");
dB.writeManifest();
dA.ReferenceExclude = 2;                 % A read the file before B saved, and now saves its own change
dA.ReferenceExcludeSource = "manual";
dA.Processing.bin = struct('file', "b.bin", 'created', "2026-10-31 00:00:00", 'run_id', "", 'options', struct('a', 1), 'options_hash', "cfg-a");
dA.writeManifest();
dC = EphysDataset(lostDir, AutoMetadata=false, Name=lostName);
dC.applyManifest();
check(isequal(dC.Tags, {'fromb', 'one'}) && isequal(dC.ManualArtifacts, [1 2; 5 6]) && isequal(dC.ExcludeChannels, 3) ...
    && isequal(dC.ReferenceExclude, 2) && dC.ReferenceExcludeSource == "manual", ...
    'what another session saved (tags, manual periods, exclusions) is not reverted by this object''s write, which saves its own change');
check(isstruct(dC.Processing.spikes) && dC.Processing.spikes.options_hash == "cfg-b" ...
    && isstruct(dC.Processing.bin) && dC.Processing.bin.options_hash == "cfg-a", ...
    'the records of how outputs were made merge record by record');
check(isequal(dA.Tags, {'fromb', 'one'}) && isequal(dA.ExcludeChannels, 3), 'the object that wrote has taken the other session''s edits');
dA.Tags = {'froma'};                     % both change the tags: the one that writes last wins, and the rest still merges
dB.Tags = {'fromb2'};
dB.ExcludeChannels = [3 4];
dB.writeManifest();
dA.writeManifest();
dC.applyManifest();
check(isequal(dC.Tags, {'froma'}) && isequal(dC.ExcludeChannels, [3 4]), ...
    'a property both sessions changed takes the value of the one that writes last; the others merge');
dB.Tags = {'fromb3'};                    % B changes the tags again and saves: its own change is the one kept
dB.writeManifest();
dC.applyManifest();
check(isequal(dC.Tags, {'fromb3'}), 'what the object changed since it last read or wrote the file is saved over the file''s');
dN = EphysDataset(lostDir, AutoMetadata=false, Name=lostName);   % never read the file
dN.Tags = {'fresh'};
addToManifest(lostDir, surgeon="DS");
dN.writeManifest();
dC.applyManifest();
check(isequal(dC.Tags, {'fresh'}) && isempty(dC.ManualArtifacts) && isequal(dC.Custom, struct('surgeon', 'DS')), ...
    'an object that never read the file overwrites it, but for the custom block');
check(isequal(readJsonFile(dN.manifestFile()).custom, struct('surgeon', 'DS')) && isequal(dN.Custom, struct('surgeon', 'DS')), ...
    'the custom block is the object''s Custom and stays in the file');
addToManifest(lostDir, depth=1200);      % a script adds while dN is open
dN.Tags = {'fresh2'};
dN.writeManifest();
check(isequal(readJsonFile(dN.manifestFile()).custom, struct('surgeon', 'DS', 'depth', 1200)) && dN.Custom.depth == 1200, ...
    'a block added behind the object''s back survives its write');
clearDir = fullfile(root, 'cleared');
mkdir(clearDir);
clearName = "cleared_260101_120000";
kA = EphysDataset(clearDir, AutoMetadata=false, Name=clearName);
kA.ProbeFile = "S:\p\probe1.json";
kA.SortingDir = "S:\p\sort1";
kA.BehaviorFile = "S:\p\session1.mat";
kA.writeManifest();
kB = EphysDataset(clearDir, AutoMetadata=false, Name=clearName);   % another session clears the three links
kB.applyManifest();
tookLinks = kB.ProbeFile == kA.ProbeFile && kB.SortingDir == kA.SortingDir && kB.BehaviorFile == kA.BehaviorFile;
kB.ProbeFile = "";
kB.SortingDir = "";
kB.BehaviorFile = "";
kB.writeManifest();
kA.Tags = {'run'};                       % the run that held the dataset all along writes
kA.writeManifest();
mk = readJsonFile(kA.manifestFile());
check(tookLinks && kA.ProbeFile == "" && kA.SortingDir == "" && kA.BehaviorFile == "" ...
    && isempty(mk.probe.file) && string(mk.sorting.source) == "auto" && isempty(mk.behavior.file) && isequal(kA.Tags, {'run'}), ...
    'a probe, sorting folder and behavior file another session cleared are not put back by this object''s write');
kA.BehaviorFile = "S:\p\session2.mat";
kA.writeManifest();
kB.applyManifest();
kB.BehaviorFile = "";
kB.Tags = {'run', 'clearedagain'};
kB.writeManifest();
kA.BehaviorFile = "S:\p\session3.mat";
kA.writeManifest();
check(string(readJsonFile(kA.manifestFile()).behavior.file) == "S:\p\session3.mat", ...
    'a session this object associated since is saved, though the other session had cleared the old one');
kP = EphysDataset(clearDir, AutoMetadata=false, Name=clearName, ProbeFile="S:\p\given.json");
kP.applyManifest();                      % the file has no probe: the one given stays
kB.applyManifest();
kB.Tags = {};
kB.writeManifest();
kP.writeManifest();
check(kP.ProbeFile == "S:\p\given.json" && string(readJsonFile(kP.manifestFile()).probe.file) == "S:\p\given.json" ...
    && isequal(kP.Tags, {}), ...
    'a probe the constructor was given, which the file never held, is not taken for a cleared one');

fprintf('\n== 16b. a sort record is taken into Processing.sorting once the run is done ==\n');
delete(dsm.manifestFile());               % the unknown-schema one above
runD = dsm.kilosortDir();
statusS = fullfile(runD, 'ks4_status.json');
recordS = fullfile(runD, EphysDataset.SortRecordFile);
recS = struct('status_file', string(statusS), 'sorter', "kilosort4", 'record', struct('results_dir', string(runD), ...
    'created', "2026-10-31 00:00:00", 'run_id', "", 'options', struct('x', 1), 'options_hash', "cfg-test", 'sorter', "kilosort4"));
dsm.Processing.sorting = [];
writeJsonFile(recordS, recS);
dsm.writeManifest();
check(isempty(dsm.Processing.sorting) && isfile(recordS), 'a run still going: the record waits');
writeJsonFile(statusS, struct('state', "done", 'num_units', 3));
dsm.writeManifest();
check(isstruct(dsm.Processing.sorting) && dsm.Processing.sorting.options_hash == "cfg-test" && ~isfile(recordS) ...
    && readJsonFile(dsm.manifestFile()).processing.sorting.options_hash == "cfg-test", ...
    'a run that is done: its record goes into Processing.sorting and the manifest, and the file goes');
dsm.Processing.sorting = [];
writeJsonFile(recordS, recS);
writeJsonFile(statusS, struct('state', "error", 'message', "boom"));
dsm.writeManifest();
check(isempty(dsm.Processing.sorting) && ~isfile(recordS), 'a run that failed records nothing, and its record goes');
delete(statusS);
dsm.writeManifest();

% EphysProject.refresh + relative keys (tree from section 7).
Pm = EphysProject(fullfile(root, 'proj'));
i1 = Pm.findByKey("mouse1/sess1");
check(i1 > 0 && Pm.findByKey("mouse2/sess1") > 0 && Pm.findByKey("nope") == 0, 'findByKey');
check(isequal(sort(Pm.datasetKeys()), ["mouse1/sess1" "mouse2/sess1"]), ...
    'datasetKeys are root-relative with forward slashes');
check(Pm.findByKey("mouse1\sess1\") == i1, 'findByKey normalizes backslashes / trailing slash');
Pm.Datasets(i1).ManualArtifacts = [0.001 0.002];
Pm.Datasets(i1).writeManifest();
Pr = EphysProject(fullfile(root, 'proj'));
rep = Pr.refresh();
check(height(rep) == 2 && all(rep.Metadata) && all(rep.Manifest), 'EphysProject.refresh report');
j1 = Pr.findByKey("mouse1/sess1");
check(isequal(Pr.Datasets(j1).ManualArtifacts, [0.001 0.002]) && ~isnan(Pr.Datasets(j1).Fs), ...
    'refresh parses headers and restores manifest state');
rep2 = Pr.refresh(CancelFcn=@() true);
check(all(rep2.Message == "canceled"), 'refresh honours CancelFcn');

% Tags survive a Scan; tags dropped as invalid are reported with the row, not as a failure.
Pr.Datasets(j1).Tags = {'pilot', 'draft'};
Pr.Datasets(j1).writeManifest();
Pq = EphysProject(fullfile(root, 'proj'));
repq = Pq.refresh();
q1 = Pq.findByKey("mouse1/sess1");
mq = readJsonFile(Pq.Datasets(q1).manifestFile());
check(isequal(Pq.Datasets(q1).Tags, {'draft', 'pilot'}) && isequal(mq.tags, {'draft'; 'pilot'}) ...
    && all(repq.Message == "") && all(repq.Manifest), 'a Scan keeps the tags, and rewrites them to the manifest');
mq.tags = {'Draft'; 'bad tag!'};
writeJsonFile(Pq.Datasets(q1).manifestFile(), mq);
Pq2 = EphysProject(fullfile(root, 'proj'));
repq2 = Pq2.refresh();
q1 = Pq2.findByKey("mouse1/sess1");
rowq = repq2(repq2.Key == "mouse1/sess1", :);
mq = readJsonFile(Pq2.Datasets(q1).manifestFile());
check(isequal(Pq2.Datasets(q1).Tags, {'draft'}) && contains(rowq.Message, "bad tag!") && rowq.Manifest ...
    && isequal(mq.tags, {'draft'}) && all(repq2.Metadata), ...
    'a Scan reports a dropped tag in the row''s Message, keeps the row''s Manifest flag true and rewrites the file without it');
Pq2.Datasets(q1).Tags = {};
Pq2.Datasets(q1).writeManifest();

% Tags for new datasets (Project.AutoTag): only a dataset with no manifest yet takes them, once.
delete(Pq2.Datasets(Pq2.findByKey("mouse2/sess1")).manifestFile());
Pn = EphysProject(fullfile(root, 'proj'));
repn = Pn.refresh(NewTags=["Cohort-3" "pilot"]);
n1 = Pn.Datasets(Pn.findByKey("mouse1/sess1"));
n2 = Pn.Datasets(Pn.findByKey("mouse2/sess1"));
mn = readJsonFile(n2.manifestFile());
check(repn.New(repn.Key == "mouse2/sess1") && ~repn.New(repn.Key == "mouse1/sess1") ...
    && isequal(n2.Tags, {'cohort-3', 'pilot'}) && isequal(mn.tags, {'cohort-3'; 'pilot'}) && isequal(n1.Tags, {}), ...
    'NewTags: the dataset without a manifest is New and takes them (saved); the one scanned before does not');
n2.Tags = {};
n2.writeManifest();
Pn2 = EphysProject(fullfile(root, 'proj'));
repn2 = Pn2.refresh(NewTags="pilot");
check(~any(repn2.New) && isequal(Pn2.Datasets(Pn2.findByKey("mouse2/sess1")).Tags, {}), ...
    'NewTags are given once: tags taken off a dataset do not come back at the next refresh');
lastwarn('');
Pn2.refresh(Datasets=zeros(1, 0), NewTags=["ok" "bad tag!"]);
[wmsg, wid] = lastwarn();
check(strcmp(wid, 'EphysProject:refresh:NewTags') && contains(wmsg, 'bad tag!'), ...
    'NewTags: an entry that is no tag is left out with a warning naming it');

% refresh associates the one Epsych2 file in a recording folder (the Copy tab puts it there).
k1 = Pr.findByKey("mouse1/sess1");
k2 = Pr.findByKey("mouse2/sess1");
f1 = Pr.Datasets(k1).Folder;
f2 = Pr.Datasets(k2).Folder;
check(Pr.Datasets(k1).BehaviorFile == "" && Pr.Datasets(k2).BehaviorFile == "", ...
    'no behavior file before one is put in the recording folders');
Data = struct('TrialIndex', {1, 2}); Info = struct('Subject', 'subjA');
save(fullfile(f1, 'subjA_260101T100000.mat'), 'Data', 'Info');
save(fullfile(f2, 'subjA_260102T100000.mat'), 'Data', 'Info');
save(fullfile(f2, 'subjA_260102T110000.mat'), 'Data', 'Info');
behavior = struct('nTrials', 2);
save(fullfile(f1, 'sess1_behavior.mat'), 'behavior');   % an output, not an Epsych2 session
Pb = EphysProject(fullfile(root, 'proj'));
Pb.refresh();
b1 = Pb.Datasets(Pb.findByKey("mouse1/sess1"));
b2 = Pb.Datasets(Pb.findByKey("mouse2/sess1"));
check(b1.BehaviorFile == string(fullfile(f1, 'subjA_260101T100000.mat')), ...
    'refresh associates the one Epsych2 file in the recording folder');
mb = readJsonFile(b1.manifestFile());
check(strcmp(mb.behavior.file, fullfile(f1, 'subjA_260101T100000.mat')), 'that association is written to the manifest');
check(b2.BehaviorFile == "", 'two Epsych2 files in the folder: nothing is associated');
b2.BehaviorFile = string(behFile);
b2.writeManifest();
Pc = EphysProject(fullfile(root, 'proj'));
Pc.refresh();
check(Pc.Datasets(Pc.findByKey("mouse2/sess1")).BehaviorFile == string(behFile), ...
    'an existing association is kept');
Pd = EphysProject(fullfile(root, 'proj'));
Pd.refresh(ApplyManifest=false, WriteManifest=false);
check(Pd.Datasets(Pd.findByKey("mouse1/sess1")).BehaviorFile == "", ...
    'ApplyManifest=false leaves behavior unassociated');
delete(fullfile(f1, '*.mat'));
delete(fullfile(f2, '*.mat'));

fprintf('\n== 16. ArtifactConfig pre-detection filter ==\n');
% A slow 5 Hz, 4000 uV oscillation trips the absolute-microvolts detector
% on broadband data but vanishes after the configured 300 Hz high-pass.
fdir = fullfile(root, 'filt_ds');
mkdir(fdir);
Fsf = 20000; nf = 128 * 200;          % v2 files use 128 samples per block
tt = (0:nf-1) / Fsf;
sig = 4000 * sin(2 * pi * 5 * tt);
rawf = uint16(round(repmat(sig, 4, 1) / 0.195) + 32768);
writeSyntheticRHD(fullfile(fdir, 'f.rhd'), rawf, zeros(1, nf), Fsf, 128);
dsf = EphysDataset(fdir);
dsf.ArtifactConfig.Enabled = true;
dsf.ArtifactConfig.Method = "microvolts";
dsf.ArtifactConfig.Threshold = 3000;
dsf.ArtifactConfig.MinChannels = 1;
ivB = dsf.artifactIntervals();
check(~isempty(ivB), 'broadband: the slow oscillation trips the microvolts detector');
dsf.ArtifactConfig.Filter = true;
dsf.ArtifactConfig.FilterCutoff = 300;
ivH = dsf.artifactIntervals();
check(isempty(ivH), 'ArtifactConfig.Filter=true is honoured by artifactIntervals');
ivO = dsf.artifactIntervals(Filter=false);
check(~isempty(ivO), 'a per-call Filter=false overrides the config');
sumH = dsf.analyzeArtifacts();
check(sumH.nBlanked == 0, 'analyzeArtifacts honours the config filter');
sumB = dsf.analyzeArtifacts(Filter=false);
check(sumB.nBlanked > 0, 'analyzeArtifacts per-call override');
lastwarn('');
check(isequal(dsf.artifactIntervals(UseParallel=true), ivH) && isempty(lastwarn), ...
    'UseParallel on a single-chunk recording runs serially without a warning');
cfgN = EphysDataset.normalizeArtifactConfig(struct('Threshold', 5));
check(cfgN.Filter == false && cfgN.FilterType == "highpass" && cfgN.FilterCutoff == 300 ...
    && cfgN.FilterOrder == 4 && cfgN.Threshold == 5, 'normalizeArtifactConfig fills the filter fields');

fprintf('\n== 17. readPhyUnits / readSortedUnits (sorted units loader) ==\n');
% runKilosort layout: phy files directly in kilosort4/, channel_map.npy
% reversed so sorted channel k is recording channel 5-k.
phyFs = 30000;
legDir = fullfile(root, 'phy_legacy', 'kilosort4');
makePhyFixture(legDir, phyFs, ChannelMap=[3 2 1 0], SettingsJson=true);
[U, ui] = EphysDataset.readPhyUnits(legDir);
check(isequal(U.unitId, [0; 1]) && isequal(U.group, ["good"; "mua"]) && U.groupSource == "phy" && U.curated, ...
    'noise cluster dropped by default; phy labels win over KSLabel');
check(isequal(U.times{1}, double(int64([300; 600; 30000])) / phyFs) && isequal(U.samples{1}, int64([300; 600; 30000])), ...
    'times are samples / params.py sample_rate');
check(U.fs == phyFs && U.nSpikes(1) == 3 && U.nSpikes(2) == 2, 'fs and per-unit counts');
check(isequal(U.ksChannel, [2; 4]) && isequal(U.channel, [3; 1]), ...
    'peak channel from templates; recording channel via channel_map.npy');
check(U.channelMapSource == "channel_map.npy", 'channel map read from channel_map.npy');
check(numel(U.templateWaveform{1}) == 8 && isempty(U.templateFull) && numel(U.templateTimeMs) == 8, ...
    'peak-channel template waveform, no full templates by default');
check(U.templateWaveform{1}(3) == -50 && U.templateUnits == "whitened", ...
    'the template as Kilosort4 stores it (no whitening_mat_inv.npy), not scaled by the amplitude');
check(isequal(U.amplitude, [1.5; 2]) && isnan(U.contamPct(1)), 'amplitude from amplitudes.npy; contam NaN when absent');
check(numel(ui.spikeSamples) == 6 && isequal(ui.spikeUnitIdx(:).', [1 1 2 2 1 0]), ...
    'info carries per-spike arrays; dropped clusters map to 0');
Ua = EphysDataset.readPhyUnits(legDir, IncludeNoise=true, FullTemplates=true);
check(isequal(Ua.unitId, [0; 1; 2]) && isequal(size(Ua.templateFull), [8 4 3]), 'IncludeNoise + FullTemplates');
Ug = EphysDataset.readPhyUnits(legDir, Groups="mua");
check(isequal(Ug.unitId, 1), 'Groups filter');
Um = EphysDataset.readPhyUnits(legDir, ChannelMap=[10 20 30 40]);
check(isequal(Um.channel, [20; 40]) && Um.channelMapSource == "manual", 'ChannelMap override');
check(strcmp(EphysDataset.resolvePhyDir(fullfile(root, 'phy_legacy')), legDir), 'resolvePhyDir finds kilosort4/ below a dataset folder');
Ur = EphysDataset.readPhyUnits(fullfile(root, 'phy_legacy'));
check(isequal(Ur.unitId, U.unitId), 'readPhyUnits accepts the folder above the results');
errId = '';
try
    EphysDataset.readPhyUnits(legDir, Groups="nothing");
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:readPhyUnits:NoGroupMatch'), 'unmatched Groups errors');
errId = '';
try
    EphysDataset.readPhyUnits(fullfile(root, 'proj'));
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:readPhyUnits:NoOutput'), 'a folder without phy output errors');

% No params.py: fallback rate with a warning, error without one.
noFsDir = fullfile(root, 'phy_nofs');
makePhyFixture(noFsDir, phyFs, ChannelMap=[0 1 2 3], SettingsJson=true);
delete(fullfile(noFsDir, 'params.py'));
errId = '';
try
    EphysDataset.readPhyUnits(noFsDir);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:readPhyUnits:NoSampleRate'), 'no params.py and no fallback is an error');
lastwarn('');
ws = warning('off', 'EphysDataset:readPhyUnits:FsFallback');
Uf = EphysDataset.readPhyUnits(noFsDir, FsFallback=20000);
warning(ws);
check(Uf.fs == 20000 && abs(Uf.times{1}(1) - 300 / 20000) < 1e-12, 'FsFallback is used when params.py is missing');

% Instance wrapper: dataset defaults + SortingDir association.
dsu = EphysDataset(dsFolder);
dsu.SortingDir = legDir;
[Ud, ~] = dsu.readSortedUnits(Groups=["good" "mua"]);
check(isequal(Ud.unitId, [0; 1]) && Ud.resultsDir == string(legDir), 'readSortedUnits reads from SortingDir');
dsu.SortingDir = "";
errId = '';
try
    dsu.readSortedUnits();
catch ME
    errId = ME.identifier;
end
check(startsWith(errId, 'EphysDataset:readPhyUnits:No'), 'readSortedUnits errors when nothing is sorted');
dsu.SortingDir = noFsDir;
ws = warning('off', 'EphysDataset:readPhyUnits:FsFallback');
Un = dsu.readSortedUnits();
warning(ws);
check(Un.fs == dsu.Fs, 'readSortedUnits falls back to the recording rate');

% writeNPY round trips N-D arrays in C order.
npyF = fullfile(root, 'nd.npy');
A = reshape(single(1:24), [2 3 4]);
writeNPY(npyF, A);
[B, shp] = readNPY(npyF);
check(isequal(B, A) && isa(B, 'single') && isequal(shp, [2 3 4]), 'writeNPY/readNPY N-D round trip');
writeNPY(npyF, int64([5 6 7]));
check(isequal(readNPY(npyF), int64([5; 6; 7])), 'writeNPY 1-D round trip');

fprintf('\n== 18. spikesToMat (detected + sorted, artifact rejection) ==\n');
% detectSpikes' ArtifactIntervals erase the periods before detection: every
% chunk and the context carried into it has the covered samples NaN, which
% is the whole recording detected in one block with those rows NaN.
ivE = [3000 5000] / Fs;                          % recording samples 3000..4999: rows 3001..5000
[~, ~, iE] = dsSpk.detectSpikes('MaxChunkSamples', 2000, absArgs{:}, 'ArtifactIntervals', ivE);
XrecE = Xrec; XrecE(3001:5000, :) = NaN;
[~, ~, iEb] = dsSpk.detectSpikes(XrecE, absArgs{:});
check(isequal(iE.index, iEb.index) && isequal(iE.index{1}, recIdx(recIdx < 3001 | recIdx > 5000)) ...
    && isequal(iE.artifacts.intervals, ivE) && iE.artifacts.nSamples == 2000, ...
    'ArtifactIntervals: the streamed detection erases the periods in every chunk, as one block with those rows NaN');
[~, ~, iEf] = dsSpk.detectSpikes('MaxChunkSamples', 2000, 'ArtifactIntervals', ivE);
check(~any(iEf.index{1} >= 3001 & iEf.index{1} <= 5000) && any(iEf.index{1} == 6000), ...
    'filtered, the erased period has no event and the ones beyond it are still found');
errId = '';
try
    dsSpk.detectSpikes(Xrec, absArgs{:}, 'ArtifactIntervals', ivE);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:detectSpikes:BlockOption'), 'ArtifactIntervals is refused for a data block (erase it yourself)');

spkOut = fullfile(root, 'spikes_out');
dsSpk.OutputDir = spkOut;
dopt = struct('Filter', false, 'ThresholdMethod', "absolute", 'Threshold', 100);
o1 = dsSpk.spikesToMat(DetectOptions=dopt);
check(isfile(o1.file) && endsWith(o1.file, '_spikes.mat') && startsWith(o1.file, spkOut), ...
    'spikesToMat default file <outputFolder>/<Name>_spikes.mat');
M = load(o1.file);
check(isequal(sort(fieldnames(M)), {'conversion'; 'detected'}), ...
    'file holds detected / conversion only (sorted units stay in the sorting folder, behavior has its own file)');
check(isequal(M.conversion.tags, {}), 'spikesToMat: conversion.tags is {} for an untagged dataset');
check(isequal(M.detected.info.index{1}, recIdx) && isempty(M.detected.wf), ...
    'detected indices match detectSpikes; no waveforms by default');
check(isequal(M.detected.channels, [1 2]) && isequal(M.detected.channelNames, ["amp0" "amp1"]), ...
    'detected channels + names');
check(isequal(o1.nDetected, [10 4]) && isequal(o1.nRejectedArtifact, [0 0]), 'out counts');
[~, wfN, ~] = dsSpk.detectSpikes(absArgs{:}, 'Waveforms', false);
check(isempty(wfN) || all(cellfun(@isempty, wfN)), 'Waveforms=false suppresses extraction even with three outputs');

% Events inside a manual artifact period are rejected (indices 4010, 6000):
% ArtifactMode "reject" (the default is "erase", checked below).
dsSpk.ManualArtifacts = [4000 6100] / Fs;
dsSpk.Tags = {'Pilot', 'draft'};
dsSpk.setVariables(DatasetVariables.require(struct('probeDepth', DatasetVariables.entry("Probe Depth", 1200, Units="um"))));
o2 = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true, Channels=1, ArtifactMode="reject");
M2 = load(o2.file);
check(isequal(M2.conversion.tags, {'draft', 'pilot'}), 'spikesToMat: the dataset''s tags are in conversion.tags');
check(M2.conversion.variables.probeDepth == 1200 && M2.conversion.variableInfo.Units == "um" && M2.conversion.variableInfo.Label == "Probe Depth", ...
    'spikesToMat: the dataset''s variables are in conversion.variables and conversion.variableInfo');
check(isequal(M.conversion.variables, struct()) && height(M.conversion.variableInfo) == 0, 'spikesToMat: no variables: struct() and an empty table');
check(isequal(o2.nRejectedArtifact, 2) && numel(M2.detected.ts{1}) == 8 ...
    && ~any(M2.detected.ts{1} >= 4000/Fs & M2.detected.ts{1} <= 6100/Fs), ...
    'events inside a manual artifact period are rejected');
check(numel(M2.detected.info.index{1}) == 8 && M2.detected.info.count(1) == 8, ...
    'info arrays are filtered consistently');
check(isequal(size(M2.detected.detection.artifactIntervals), [1 2]), 'artifact intervals are recorded');
dsSpk.ManualArtifacts = [4009 5999] / Fs;   % the two events' samples: start inside, end outside
o2b = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true, Channels=1, ArtifactMode="reject");
check(isequal(o2b.nRejectedArtifact, 1), 'a period rejects the event on its first sample but not the one on its end (half-open)');
dsSpk.ManualArtifacts = [4000 6100] / Fs;
o3 = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true, Channels=1, ArtifactMode="none");
check(isequal(o3.nDetected, 10), 'ArtifactMode "none" keeps every event');
o5 = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true, Channels=1);   % the default mode: "erase"
M5 = load(o5.file);
check(isequal(o5.nDetected, 8) && isequal(o5.nRejectedArtifact, 0) && isequal(M5.detected.ts{1}, M2.detected.ts{1}) ...
    && M5.detected.detection.artifactMode == "erase" && M5.detected.info.artifacts.nSamples == 2100, ...
    'ArtifactMode "erase" (the default): the period is erased before detection, so its events are never found and none is left to reject');
errId = '';
try
    dsSpk.spikesToMat(DetectOptions=setfield(dopt, 'ArtifactIntervals', [0 1]), Overwrite=true); %#ok<SFLD>
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:spikesToMat:DetectOption'), 'the periods go through ArtifactMode / ArtifactIntervals, not DetectOptions');
o3b = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true, Channels=1, ArtifactIntervals=[0 0.0001]);
check(isequal(o3b.nRejectedArtifact, 0) && isequal(o3b.nDetected, 10), 'explicit ArtifactIntervals override the manual periods');
% Many periods - overlapping, touching, reversed, empty - reject exactly the
% events the one-period-at-a-time rule [round(t0*Fs), round(t1*Fs)) does.
rng(31);
ivR = sort(rand(200, 1)) * nSampRec / Fs;
ivR = [ivR, ivR + rand(200, 1) * 0.002];
ivR(1:10:end, :) = ivR(1:10:end, [2 1]);          % reversed: empty
ivR(2:10:end, 2) = ivR(2:10:end, 1);              % empty
ivR(3:10:end, 2) = ivR(4:10:end, 1);              % touching the next
doptR = struct('Filter', false, 'ThresholdMethod', "absolute", 'Threshold', 12, 'MinPeriodMs', 0.2);
oAll = dsSpk.spikesToMat(DetectOptions=doptR, Overwrite=true, ArtifactMode="none");
MAll = load(oAll.file);
tsAll = MAll.detected.ts;
oRej = dsSpk.spikesToMat(DetectOptions=doptR, Overwrite=true, ArtifactIntervals=ivR, ArtifactMode="reject");
expRej = zeros(1, 2);
for c = 1:2
    g = round(tsAll{c} * Fs);
    hit = false(size(g));
    for k = 1:size(ivR, 1)
        hit = hit | (g >= round(ivR(k, 1) * Fs) & g < round(ivR(k, 2) * Fs));
    end
    expRej(c) = nnz(hit);
end
check(isequal(oRej.nRejectedArtifact, expRej) && all(expRej > 0) && isequal(oRej.nDetected, oAll.nDetected - expRej), ...
    sprintf('200 overlapping / touching / reversed periods reject exactly the per-period rule''s %d + %d events', expRej));
dopt2 = dopt; dopt2.Waveforms = true;
o4 = dsSpk.spikesToMat(DetectOptions=dopt2, Overwrite=true, Channels=1);
M4 = load(o4.file);
check(iscell(M4.detected.wf) && size(M4.detected.wf{1}, 1) == 8, 'waveforms saved on request, rows filtered too');
% The file keeps its big arrays small: waveforms single, sample indices int32, times
% and amplitudes double - the values detectSpikes returns, in those types.
[tsMem, wfMem, iMem] = dsSpk.detectSpikes('Filter', false, 'ThresholdMethod', "absolute", 'Threshold', 100, ...
    'Waveforms', true, 'ChannelOrder', 1, 'ArtifactIntervals', dsSpk.artifactIntervals());
check(isa(M4.detected.wf{1}, 'single') && isa(M4.detected.info.index{1}, 'int32') ...
    && isa(M4.detected.ts{1}, 'double') && isa(M4.detected.info.amplitude{1}, 'double'), ...
    'spikes file: wf single, info.index int32, ts and info.amplitude double');
check(isequaln(M4.detected.wf{1}, single(wfMem{1})) && isequal(M4.detected.info.index{1}, int32(iMem.index{1})) ...
    && isequal(M4.detected.ts{1}, tsMem{1}) && isequal(M4.detected.info.amplitude{1}, iMem.amplitude{1}) ...
    && isequal(double(M4.detected.info.index{1}), round(M4.detected.ts{1} * Fs) + 1), ...
    'spikes file: the same values detectSpikes returns, to single precision for the waveforms, indices exact');
check(isfield(M4.detected.info, 'chunkThreshold') && size(M4.detected.info.chunkThreshold.threshold, 2) == 1, ...
    'spikes file: info.chunkThreshold is kept');
errId = '';
try
    dsSpk.spikesToMat(DetectOptions=dopt);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:spikesToMat:Exists'), 'an existing file is not overwritten by default');
errId = '';
try
    dsSpk.spikesToMat(DetectOptions=struct('ChannelOrder', 1), Overwrite=true);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:spikesToMat:DetectOption'), 'ChannelOrder inside DetectOptions is rejected');

% A sorted dataset: its spikes file still holds the detections only.
dsSpk.SortingDir = legDir;
o5 = dsSpk.spikesToMat(DetectOptions=dopt, Overwrite=true);
M5 = load(o5.file);
check(~isempty(M5.detected) && isequal(sort(fieldnames(M5)), {'conversion'; 'detected'}), ...
    'the sorted units are not copied into the spikes file');
U5 = dsSpk.readSortedUnits();
check(isequal(U5.unitId, [0; 1]) && isequal(U5.label, ["su000_A2_260101T1300"; "mua001_A2_260101T1300"]) ...
    && isequal(U5.class, ["su"; "mua"]) && all(U5.subject == "A2") && isdatetime(U5.recordingStart) ...
    && all(U5.recordingStart == datetime(2026, 1, 1, 13, 0, 0)) && all(U5.datasetKey == EphysProject.normalizeKey(spkFolder)), ...
    'sorted units carry their labels and the recording they came from');
check(isempty(dir(fullfile(spkOut, '~*.partial.mat'))), 'no partial file is left behind');
dsSpk.ManualArtifacts = zeros(0, 2);

% toMat leaves behavior to its own file (needs the Signal Processing Toolbox).
if license('test', 'Signal_Toolbox')
    oM = dsSpk.toMat(File=fullfile(spkOut, 'x_extract.mat'), ...
        SignalOptions=struct('dataTypeOut', "LFP", 'LFP_Fs', 1000));
    MM = load(oM.file);
    check(~isfield(MM, 'behavior') && isfield(MM, 'Y') && isfield(MM, 'events') && isfield(MM, 'info'), ...
        'toMat saves Y / events / info and no behavior variable');
else
    fprintf('  (toMat variables check skipped: no Signal Processing Toolbox)\n');
end

fprintf('\n== 19. acquisition readers: registry, BinaryReader, discovery ==\n');
check(isa(ds.Reader, 'IntanReader') && ds.Reader.Kind == "intan" && ds.RecordingFormat == "traditional", ...
    'EphysDataset picks IntanReader for a *.rhd folder');
check(isa(dsig.Reader, 'IntanReader') && dsig.supportsRandomAccess() && ds.supportsRandomAccess(), ...
    'random access for every Intan layout (traditional files block by block)');
check(isequal(sort(EphysReader.readerClasses()), sort(["IntanReader" "BinaryReader" "OpenEphysReader" "TDTReader"])), 'built-in reader registry');
check(isempty(EphysReader.forFolder(fullfile(root, 'proj', 'empty_decoy'))), 'no reader claims an empty folder');
check(strcmp(DatasetTracker.classifyJson(struct('schema', "ephys-recording/1")), 'recording-descriptor'), ...
    'classifyJson recognizes a recording descriptor');

% A universal recording built from the traditional dataset: toBin + descriptor.
binDir = fullfile(root, 'universal_rec');
mkdir(binDir);
dsb = EphysDataset(dsFolder);
dsb.OutputDir = binDir;
infoB = dsb.toBin();                        % int16 = round(uV / 0.195), no offset
src = ds.readData();
Xsrc = src.amplifier;
BinaryReader.writeDescriptor(binDir, struct( ...
    'name', "universal", 'data_file', string([char(dsb.Name) '.bin']), 'dtype', "int16", ...
    'n_chan', numAmp, 'fs', Fs, 'gain_to_uV', 0.195, 'offset', 0, ...
    'channel_names', {cellstr(ds.ChannelNames)}, 'native_names', {cellstr(ds.NativeNames)}, ...
    'dig_in_names', {{'din0'}}, 'events', src.events, 'acq_date', "2026-01-02 03:04:05"));
check(isfile(fullfile(binDir, 'recording.json')) && isfile(infoB.filename), 'descriptor + binary written');

dsu = EphysDataset(binDir);
check(isa(dsu.Reader, 'BinaryReader') && dsu.RecordingFormat == "binary" && dsu.Name == "universal_rec" ...
    && dsu.Reader.Name == "universal", 'BinaryReader claims a recording.json folder (dataset name = folder leaf)');
check(dsu.Fs == Fs && dsu.NumChannels == numAmp && dsu.NumSamples == totalSamples ...
    && isequal(dsu.ChannelNames, ds.ChannelNames) && isequal(dsu.NativeNames, ds.NativeNames), ...
    'binary metadata from the descriptor + file size');
check(dsu.AcqDate == datetime(2026, 1, 2, 3, 4, 5), 'acq_date parsed');
du = dsu.readData();
check(isequal(size(du.amplifier), size(Xsrc)) && max(abs(du.amplifier(:) - Xsrc(:))) < 1e-9, ...
    'readData microvolts round-trip through the universal binary');
check(isequal(du.events.din0, src.events.din0) && isequal(du.channelNames, ds.ChannelNames) ...
    && abs(du.t(2) - 1/Fs) < 1e-12, 'events, names and t from the descriptor');
du1 = dsu.readData(KeepChannels=[3 1], Precision="single");
check(isa(du1.amplifier, 'single') && isequal(du1.channelOrder, [3 1]) ...
    && isequal(du1.channelNames, ds.ChannelNames([3 1])), 'KeepChannels / Precision honoured');
planU = dsu.streamPlan(MaxChunkSamples=100);
% 512 samples in windows of 100: the 12 left over (under a second) join the last
% window rather than make a chunk too short for the streaming filters.
check(numel(planU) == floor(totalSamples / 100) && planU(end).nSamples == 100 + mod(totalSamples, 100) ...
    && planU(1).kind == "window" && planU(2).sampleOffset == 100, ...
    'binary streamPlan windows (a short leftover joins the last one)');
Xw = dsu.readChunkUV(planU(2));
check(isequal(size(Xw), [100 numAmp]) && max(abs(Xw(:) - reshape(Xsrc(101:200, :), [], 1))) < 1e-9, 'readChunkUV window');
check(dsu.supportsRandomAccess() && max(abs(reshape(dsu.readWindowUV(5, 3) - Xsrc(6:8, :), [], 1))) < 1e-9, 'readWindowUV');
check(isequal(size(dsu.readWindowUV(totalSamples, 10)), [0 numAmp]), 'readWindowUV past the end is empty');
check(EphysDataset.detectFormat(binDir) == "binary" && EphysDataset.detectFormat(dsFolder) == "traditional" ...
    && EphysDataset.detectFormat(fullfile(root, 'proj', 'empty_decoy')) == "unknown", 'detectFormat via the registry');

% Discovery through the registry.
fAll = EphysReader.findAllRecordingFolders(root, true);
check(any(fAll == string(binDir)) && any(fAll == string(dsFolder)), 'findAllRecordingFolders finds both kinds');
dtU = DatasetTracker(binDir);
check(dtU.NumRecordings == 1 && dtU.Recordings(1).Format == "binary" && dtU.Recordings(1).Reader == "binary" ...
    && dtU.Recordings(1).NumFiles == 1, 'DatasetTracker inventories a binary recording');
Pu = EphysProject(binDir);
check(Pu.NumDatasets == 1 && Pu.Datasets(1).RecordingFormat == "binary", 'EphysProject discovers a binary recording');

% Processing on the universal format gives the same answers as on the source.
dsu.ArtifactConfig.Enabled = true;
dsu.ArtifactConfig.Method = "microvolts";
dsu.ArtifactConfig.Threshold = 3000;
dsu.ArtifactConfig.MinChannels = 1;
dsu.ManualArtifacts = dsi.ManualArtifacts;   % section 11's manual periods are part of iva
ivU = dsu.artifactIntervals();
% The chunking differs (two *.rhd files vs one window), so runs that touch a
% file boundary may split differently; compare the flagged duration instead.
check(abs(sum(diff(ivU, 1, 2)) - sum(diff(iva, 1, 2))) <= 4 / Fs && abs(size(ivU, 1) - size(iva, 1)) <= 2, ...
    'artifactIntervals flag the same span on the universal format');
tsS = ds.detectSpikes(absArgs{:});
tsU = dsu.detectSpikes(absArgs{:});
check(isequal(tsS, tsU), 'detectSpikes identical on the universal format');
dsu.writeManifest();
mU = readJsonFile(dsu.manifestFile());
check(strcmp(mU.reader, 'binary') && strcmp(mU.recording_format, 'binary'), 'manifest records the reader');
dsu.ProbeFile = probeFile;
dsu.PythonExe = "C:\envs\kilosort\python.exe";
rU = dsu.runKilosort(DryRun=true);
cU = readJsonFile(rU.settingsPath);
check(cU.n_chan_bin == numAmp && cU.fs == Fs && strcmp(cU.data_dtype, 'int16'), ...
    'runKilosort sorts the universal format through a .bin');

% Digital input from a per-sample uint16 file instead of the events map.
writeDat(fullfile(binDir, 'digitalin.dat'), uint16(digRaw), 'uint16');
BinaryReader.writeDescriptor(binDir, struct('data_file', string([char(dsb.Name) '.bin']), 'dtype', "int16", ...
    'n_chan', numAmp, 'fs', Fs, 'gain_to_uV', 0.195, 'dig_in_names', {{'din0'}}, 'dig_in_file', "digitalin.dat"));
dsu2 = EphysDataset(binDir);
du2 = dsu2.readData();
check(isequal(du2.events.din0, src.events.din0) && dsu2.Name == "universal_rec", ...
    'events from dig_in_file; name defaults to the folder leaf');
errId = '';
try
    BinaryReader.writeDescriptor(binDir, struct('data_file', "nope.bin", 'dtype', "int16", 'n_chan', 1, 'fs', 1));
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'BinaryReader:NoDataFile'), 'writeDescriptor refuses a missing data file');
writeJsonFile(fullfile(root, 'bad_rec', 'recording.json'), struct('schema', "ephys-recording/1", 'dtype', "int16"));
ws = warning('off', 'EphysReader:ReaderFailed');
check(isempty(EphysReader.forFolder(fullfile(root, 'bad_rec'))), 'an invalid descriptor is reported, not claimed');
warning(ws);

fprintf('\n== 20. behavior ==\n');
expOut = fullfile(root, 'export_out');
dsx = EphysDataset(dsFolder);
dsx.OutputDir = expOut;
dsx.SortingDir = legDir;
dsx.BehaviorFile = behFile;
check(dsx.hasKilosortResults(), 'fixture dataset has sorted units');

% behavior helpers on the minimal section-15 session file
[bt, bi, bm] = dsx.readBehavior();
check(height(bt) == 2 && strcmp(bi.Subject, 'subjA') && bm.subject == "subjA" && isnat(bm.startTime), ...
    'readBehavior loads the associated Epsych2 file');
bs = dsx.behaviorStruct();
check(isstruct(bs) && bs.nTrials == 2 && bs.file == string(behFile), 'behaviorStruct packs trials + info + meta');
dsx.writeManifest();
mx = readJsonFile(dsx.manifestFile());
check(strcmp(mx.behavior.subject, 'subjA') && mx.behavior.n_trials == 2, 'manifest behavior block carries subject / n_trials');
dsx.Tags = {'pilot', 'Draft'};
dsx.setVariables(DatasetVariables.require(struct('probeDepth', DatasetVariables.entry("Probe Depth", 1200, Units="um"))));
oB = dsx.behaviorToMat();
B = load(oB.file);
check(isequal(B.conversion.tags, {'draft', 'pilot'}), 'behaviorToMat: the dataset''s tags are in conversion.tags');
check(B.conversion.variables.probeDepth == 1200 && B.conversion.variableInfo.Name == "probeDepth", 'behaviorToMat: the dataset''s variables are in conversion');
check(oB.file == string(fullfile(expOut, dsx.Name + "_behavior.mat")) && B.behavior.nTrials == 2 ...
    && B.conversion.behaviorFile == string(behFile) && isequal(sort(string(fieldnames(B))), ["behavior"; "conversion"; "pairing"]), ...
    'behaviorToMat writes <Name>_behavior.mat with behavior + conversion (+ the small pairing copy)');
errId = '';
try
    dsx.behaviorToMat();
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:behaviorToMat:Exists'), 'behaviorToMat does not overwrite by default');
dsx.BehaviorFile = "";
check(isempty(dsx.behaviorStruct()), 'behaviorStruct is [] without an associated file');
errId = '';
try
    dsx.behaviorToMat(Overwrite=true);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:behaviorToMat:NoFile'), 'behaviorToMat errors without an associated session');
errId = '';
try
    dsx.readBehavior();
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:readBehavior:NoFile'), 'readBehavior errors without a file');
dsx.BehaviorFile = behFile;

% toMat records the tags too (needs the Signal Processing Toolbox).
if license('test', 'Signal_Toolbox')
    oM = dsx.toMat(SignalOptions=struct('dataTypeOut', ["LFP" "MUA"], 'LFP_Fs', 1000, 'MUA_Fs', 2000));
    Mx = load(oM.file, 'conversion');
    check(isfile(oM.file) && isequal(Mx.conversion.tags, {'draft', 'pilot'}), 'toMat: the dataset''s tags are in conversion.tags');
check(Mx.conversion.variables.probeDepth == 1200 && Mx.conversion.variableInfo.Value{1} == 1200, 'toMat: the dataset''s variables are in conversion');
else
    fprintf('  (toMat tags check skipped: no Signal Processing Toolbox)\n');
end

fprintf('\n== 21. channelLayout (the recording channels on the probe) ==\n');
lay = fullfile(root, 'layout'); mkdir(lay);
rng(7);
writeSyntheticRHD(fullfile(lay, 'lay.rhd'), uint16(randi([0 65535], 5, spb)), zeros(1, spb), Fs, spb, ...
    AmpNames=["c5" "c2" "c7" "c0" "c9"], AmpNative=["A-005" "A-002" "A-007" "A-000" "A-009"]);
dl = EphysDataset(lay);
L0 = dl.channelLayout();
check(isequal(dl.ChannelNumbers, [5 2 7 0 9]) && ~L0.hasProbe && isequal(L0.order, 1:5) && all(isnan(L0.shank)), ...
    'without a probe no channel is placed and the order is the recording''s');
layProbe = fullfile(lay, 'probe.json');
writeJsonFile(layProbe, struct('chanMap', [0; 2; 5; 7], 'xc', zeros(4, 1), 'yc', [0; 10; 20; 30], 'kcoords', [1; 1; 2; 2]));
dl.ProbeFile = layProbe;
L = dl.channelLayout();
% chanMap values are .bin rows (channel c <-> value c - 1), as for sorting,
% whatever the hardware numbers [5 2 7 0 9]: only channels 1 and 3 (values
% 0 and 2) are on this probe.
check(L.hasProbe && isequaln(L.shank, [1 NaN 1 NaN NaN]) && isequaln(L.y, [0 NaN 10 NaN NaN]) ...
    && isequal(L.order, [3 1 2 4 5]) && isequal(L.shanks, 1), ...
    'chanMap values are .bin rows, whatever the hardware numbers: top down, the channels off the probe last');
writeJsonFile(layProbe, struct('chanMap', [0; 2; 5; 7], 'xc', [0; 10; 0; 10], 'yc', zeros(4, 1)));
L = dl.channelLayout();
check(isequaln(L.shank, [1 NaN 1 NaN NaN]) && isequal(L.order, [1 3 2 4 5]), ...
    'without kcoords every site is on shank 1; a row runs left to right');
otherProbe = fullfile(lay, 'other.json');
writeJsonFile(otherProbe, struct('chanMap', (0:4).', 'xc', zeros(5, 1), 'yc', (0:4).' * 10));
dl.ProbeFile = "";
Lo = dl.channelLayout(ProbeFile=otherProbe);
check(Lo.hasProbe && isequal(Lo.order, 5:-1:1) && ~dl.channelLayout().hasProbe, ...
    'ProbeFile= places the channels of a dataset without a probe (the default probe)');
dl.ProbeFile = layProbe;
Lo = dl.channelLayout(ProbeFile=otherProbe);
check(isequal(Lo.order, 5:-1:1) && all(isfinite(Lo.y)), 'ProbeFile= wins over the dataset''s own probe');
[Pf, info0] = dl.recordedProbe(otherProbe);
check(~info0.remapped && isequal(info0.probeChannel, 0:4) && isequal(Pf.chanMap(:).', 0:4), ...
    'recordedProbe: hardware numbers the probe does not have ([5 2 7 0 9]) leave it as it is');

fprintf('\n== 22. Channels disabled at acquisition (recordedProbe) ==\n');
gap = fullfile(root, 'gapped'); mkdir(gap);
writeSyntheticRHD(fullfile(gap, 'gap.rhd'), uint16(randi([0 65535], 4, spb)), zeros(1, spb), Fs, spb, ...
    AmpNames=["a0" "a1" "a3" "a5"], AmpNative=["A-000" "A-001" "A-003" "A-005"]);
dg = EphysDataset(gap);
gapProbe = fullfile(gap, 'probe6.json');
writeProbeMap(gapProbe, struct('chanMap', (0:5).', 'xc', zeros(6, 1), 'yc', (0:5).' * 10, ...
    'kcoords', [1; 1; 1; 2; 2; 2], 'n_chan', 6));
[Pg, ig] = dg.recordedProbe(gapProbe);
check(ig.remapped && isequal(ig.missing, [2 4]) && isequal(ig.probeChannel, [0 1 3 5]) ...
    && isequal(Pg.chanMap(:).', 0:3) && isequal(Pg.yc(:).', [0 10 30 50]) && isequal(Pg.kcoords(:).', [1 1 2 2]) ...
    && Pg.n_chan == 4, 'recordedProbe: the sites not recorded (hardware 2, 4) left out, the others at their rows');
dg.ProbeFile = gapProbe;
Lg = dg.channelLayout();
check(Lg.hasProbe && isequal(Lg.y, [0 10 30 50]) && isequal(Lg.shank, [1 1 2 2]), ...
    'channelLayout places each channel at the site of its hardware number');
[Pa, ia] = EphysDataset.probeOnChannels(gapProbe, 0:5);
check(~ia.remapped && isequal(Pa.chanMap(:).', 0:5), 'probeOnChannels: a full recording gets the probe as it is');
% A probe with fewer sites than the headstage has channels (n_chan 6: written for the full recording).
small = struct('chanMap', [1; 2; 5], 'xc', zeros(3, 1), 'yc', [10; 20; 50], 'kcoords', [1; 1; 1], 'n_chan', 6);
[Ps, is] = EphysDataset.probeOnChannels(small, [0 1 3 5]);   % hardware 2 and 4 off: 0 and 3 are recorded and not on the probe
check(is.remapped && isequal(is.missing, 2) && isequal(Ps.chanMap(:).', [1 3]) && isequal(Ps.yc(:).', [10 50]) && Ps.n_chan == 4, ...
    'probeOnChannels: a probe smaller than the headstage is matched by hardware number (hardware 5 is row 4, not row 6)');
[Ps, is] = EphysDataset.probeOnChannels(small, [0 1 2 3 5]);   % only hardware 4 off, which has no site
check(is.remapped && isempty(is.missing) && isequal(Ps.chanMap(:).', [1 2 4]) && Ps.n_chan == 5, ...
    'a disabled channel without a site still moves the rows of the sites after it');
rowsProbe = small; rowsProbe.chanMap = [1; 2; 3]; rowsProbe.n_chan = 4;   % written in this recording's rows
[Pr, ir] = EphysDataset.probeOnChannels(rowsProbe, [0 1 3 5]);
check(~ir.remapped && isequal(Pr.chanMap(:).', [1 2 3]), 'a probe whose n_chan is the recording''s channel count keeps its rows');
[Pr, ir] = EphysDataset.probeOnChannels(small, [0 1 3 9]);
check(~ir.remapped && isequal(Pr.chanMap(:).', [1 2 5]), 'a recorded number at or above n_chan leaves the probe as it is');
dg.OutputDir = fullfile(root, 'out_gap');
dg.PythonExe = "C:\envs\kilosort\python.exe";
resG = dg.runKilosort(DryRun=true);
prG = jsondecode(fileread(resG.probeFile));
setG = jsondecode(fileread(resG.settingsPath));
check(endsWith(string(resG.probeFile), "probe6_recorded.json") && isequal(prG.chanMap(:).', 0:3) && prG.n_chan == 4 ...
    && isequal(prG.yc(:).', [0 10 30 50]) && setG.n_chan_bin == 4, ...
    'runKilosort sorts a recording with disabled channels with a derived probe matched by hardware number');
mg = dg.manifestStruct();
check(isequal(cell2mat(mg.metadata.channel_numbers), [0 1 3 5]), 'the manifest records the hardware numbers');
[stG, noteG] = EphysPipeline.probeStatus(string(gapProbe), dg);
check(stG == "ok" && contains(noteG, "2 channel(s) disabled at acquisition"), ...
    'probeStatus: 6 sites on a 4-channel recording with 2 channels disabled is no mismatch, and the note says why');
[stL, noteL] = EphysPipeline.probeStatus(string(gapProbe), dl);
check(stL == "probe-channel mismatch" && contains(noteL, "6 sites") && contains(noteL, "5 channels"), ...
    'probeStatus: hardware numbers the probe does not have ([5 2 7 0 9]) are still a mismatch');
% A local reference map drawn on the full recording (6 channels), moved to this one.
Mfull = struct('reference', {2, 6}, 'channels', {[1 2 3], [4 5 6]});
[Mg, lostG] = EphysDataset.translateLocalReferenceMap(Mfull, 0:5, ig.probeChannel);
check(isempty(lostG) && isequal(Mg, struct('reference', {2, 4}, 'channels', {[1 2], [3 4]})), ...
    'translateLocalReferenceMap: each channel at its row here, the channels not recorded left out');
[Mx, lostX] = EphysDataset.translateLocalReferenceMap(struct('reference', 3, 'channels', [1 2 3]), 0:5, ig.probeChannel);
check(isempty(Mx) && isequal(lostX, 3), 'a group whose reference was not recorded is dropped and named');
check(isequal(EphysDataset.translateLocalReferenceMap(Mfull, 0:5, 0:5), EphysDataset.normalizeLocalReferenceMap(Mfull)), ...
    'onto a recording with the same channels the map is unchanged');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysDataset:Failures', '%d checks failed.', nFail);
end
end


% =========================================================================
function py = findNumpyPython()
%findNumpyPython  A Python with NumPy: the kilosort env, else the miniconda base ("" for none).
py = "";
for base = [string(getenv('LOCALAPPDATA')), string(getenv('USERPROFILE'))]
    for c = [fullfile(base, 'miniconda3', 'envs', 'kilosort', 'python.exe'), fullfile(base, 'miniconda3', 'python.exe')]
        if ~isfile(c); continue; end
        [st, ~] = system(sprintf('"%s" -c "import numpy"', c));
        if st == 0; py = c; return; end
    end
end
end


function assignTags(d, v)
% d.Tags = v as a function, so an error can be caught in an anonymous function.
d.Tags = v;
end


function out = mergeTouching(iv)
% Sorted half-open intervals joined where they overlap or touch (artifactIntervals' rule).
out = zeros(0, 2);
for r = 1:size(iv, 1)
    if ~isempty(out) && iv(r, 1) <= out(end, 2)
        out(end, 2) = max(out(end, 2), iv(r, 2));
    else
        out(end+1, :) = iv(r, :); %#ok<AGROW>
    end
end
end


function R = refDetect(ds, X, Fs, o)
% detectSpikes' definition for a block, written out as the plain per-channel, per-event
% loops the fast paths replaced: threshold = o.Mult robust SDs of the (filtered) trace
% about its baseline, a run of samples past it aligned to its extremum in the search
% window (the whole run, at least o.AlignWindowMs), a greedy dead time, and
% waveforms cut with a mask. The whole block is filtered at once, as it was.
[n, nC] = size(X);
Xf = X;
if o.Filter
    Xf = ds.filterContinuous(X, Type="bandpass", Cutoff=[500 5000], Order=4, Fs=Fs);
end
w0 = round(o.WindowMs(1) * 1e-3 * Fs);
w1 = round(o.WindowMs(2) * 1e-3 * Fs);
offs = w0:w1;
alignSamp = max(0, round(o.AlignWindowMs * 1e-3 * Fs));
minPer = max(1, round(o.MinPeriodMs * 1e-3 * Fs));
[R.idx, R.amp, R.wf] = deal(cell(1, nC));
R.thr = zeros(1, nC);
for c = 1:nC
    xf = Xf(:, c);
    ctr = 0;
    if ~o.Filter
        xv = xf(isfinite(xf));
        ctr = median(xv);
    end
    x = xf - ctr;
    xv = x(isfinite(x));
    thr = o.Mult * (median(abs(xv - median(xv))) / 0.6745);
    R.thr(c) = thr;
    switch o.Polarity
        case "negative", over = x < -thr;
        case "positive", over = x >  thr;
        case "both",     over = abs(x) > thr;
    end
    d = diff([0; double(over); 0]);
    on = find(d == 1);
    off = find(d == -1) - 1;
    idx = zeros(numel(on), 1);
    for k = 1:numel(on)
        s = on(k);
        e = min(n, max(off(k), s + alignSamp));
        switch o.Align
            case "trough",   [~, jx] = min(xf(s:e));
            case "peak",     [~, jx] = max(xf(s:e));
            case "extremum", [~, jx] = max(abs(xf(s:e)));
            otherwise,       jx = 1;
        end
        idx(k) = s + jx - 1;
    end
    if ~isempty(idx)
        idx = sort(idx);
        keep = true(numel(idx), 1);
        last = -Inf;
        for k = 1:numel(idx)
            if idx(k) - last >= minPer
                last = idx(k);
            else
                keep(k) = false;
            end
        end
        idx = idx(keep);
    end
    I = idx + offs;
    inRng = I >= 1 & I <= n;
    W = nan(size(I));
    W(inRng) = xf(I(inRng));
    R.idx{c} = idx;
    R.amp{c} = xf(idx);
    R.wf{c} = W;
end
end


function tf = sameDetection(ts1, wf1, i1, ts2, wf2, i2)
% Two detectSpikes results equal in everything but the options they were run with.
% (whole-recording mode records the call in info.options, where GroupChannels differs by design)
if isfield(i1, 'options'); i1 = rmfield(i1, 'options'); end
if isfield(i2, 'options'); i2 = rmfield(i2, 'options'); end
tf = isequaln(ts1, ts2) && isequaln(wf1, wf2) && isequaln(i1, i2);
end


function bytes = readBin(ffn)
fid = fopen(ffn, 'r', 'ieee-le');
bytes = fread(fid, inf, '*uint8');
fclose(fid);
end
