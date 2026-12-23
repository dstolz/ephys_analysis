function test_DeriveSignals()
%test_DeriveSignals  Derived signals (EphysDataset.deriveSignals) and their options.
%   Builds universal-binary recordings (recording.json + float32 .bin in
%   microvolts) on a two-shank synthetic probe, plus two makeSyntheticRecording
%   datasets, then checks:
%     1. EphysPipelineConfig.signalOptions maps the bad list and the
%        "interpolate" exclusions (recording channels) to columns of the kept
%        data; a channel that is not kept drops out
%     2. badChannels are columns: checked before the read (BadChannels
%        error), never widening the output; a bad column becomes the
%        inverse-distance mean of the nearest good sites on its own shank and
%        every other column is untouched; the channel remap (in place for a
%        permutation) equals plain indexing
%     3. without a usable probe layout: a BadChannelGeometry warning and the
%        fillmissing makima fallback; the probeFile option (the pipeline's
%        default probe) gives the geometry instead; automatic detection
%     4. MUA / SPIKE filtered in double (filterContinuous): finite for low
%        bands, no low-frequency leak, the interior as with second-order
%        sections, and equal (as LFP) to whole-matrix references, also in
%        the 8-column blocks of a 64-channel recording
%     5. non-integer sample rates resample; info.<type>.Fs and importOptions
%        report the rate produced; info.<type>.nSamples, no time vectors
%     6. digital-line naming and polarity default to the dataset's
%        TrialConfig, also through ChronuxDataset; explicit options win;
%        intan2matlab's ProbeFile
%     7. artifactIntervals: the periods' samples become a line between the
%        1 ms means on either side, bit for bit, before anything is derived,
%        and info.artifacts reports them; a 20 mV artifact then leaves the
%        1 Hz high-passed LFP 0.3 s away (and MUA / SPIKE 5 ms away) as
%        without it, where unerased it rings hundreds of uV into them; AUX
%        is not touched; the line's edge levels are the 1 ms means 1 ms
%        beyond an unpadded period (off the artifact's skirt)
%     8. a recording that cannot fit memoryLimit is refused before the read
%        (EphysDataset:deriveSignals:Memory); a NaN sample is an error; 16
%        channels run in 8-column blocks, as the whole-matrix references
%     9. a channel the Signals step lists bad, listed or found from the LFP
%        before the reference, is out of the common reference; a kept
%        channel the dataset excludes is no donor; prepareBadChannels runs
%        without a reference
%    10. lineNoise removes the mains line before the signals are derived
%    11. the CSD: alone and beside the LFP (the same potentials when derived
%        alike), its own rate and filters (the LFP unchanged), info.CSD (the
%        potentials' fields, reference, the estimator's), the CSD's
%        potentials take the reference on their own tick, the artifact
%        periods, the bad channels interpolated; the estimator's error on a
%        column with a gap passes intact; no probe, or no column of 3
%        channels: NoCSD, no info.CSD; option errors; without CSD,
%        importOptions are what they were (no CSD_ fields, icaSignals /
%        referenceSignals without "CSD"); kCSD only when it can run
%   Needs the Signal Processing Toolbox (and MAD for automatic detection);
%   section 11 needs csdEstimator (pipeline/csdEstimator.m) and iCSD.
%
%   Usage:  test_DeriveSignals

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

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

if ~license('test', 'Signal_Toolbox')
    fprintf('  (skipped: no Signal Processing Toolbox)\n');
    return
end

root = fullfile(tempdir, sprintf('DeriveSignals_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
mkdir(root);
cleanup = onCleanup(@() rmdir(root, 's'));

% --- fixture: 16 channels on two shanks of 8 sites (25 um pitch, 200 um apart) ---
Fs = 30000;
nSamp = 3 * Fs;
nChan = 16;
probe = makeSyntheticProbe(nChan);
probeFile = fullfile(root, 'probe16.json');
writeJsonFile(probeFile, probe);
t = (0:nSamp-1).' / Fs;
common = 200 * sin(2*pi*7*t) + 30 * sin(2*pi*60*t + 1) + 20 * sin(2*pi*1200*t);
perUm  = 1.5 * sin(2*pi*11*t + 0.5) + 0.2 * sin(2*pi*2200*t + 2);
perShank = 80 * sin(2*pi*3*t + 2) + 10 * sin(2*pi*800*t);
Xclean = common + perUm * probe.yc + perShank * probe.kcoords;   % linear in depth on each shank
rng(3);
Xdirty = Xclean;
Xdirty(:, 12) = 20000 * randn(nSamp, 1);                        % broken site: channel 12 (shank 2, y = 75 um)
cleanDir = writeRecording(root, "clean", Xclean, Fs);
dirtyDir = writeRecording(root, "dirty", Xdirty, Fs);
dsC = EphysDataset(cleanDir, ProbeFile=probeFile);
dsD = EphysDataset(dirtyDir, ProbeFile=probeFile);
two = ["LFP" "SPIKE"];

fprintf('\n== 1. signalOptions: bad channels are recording channels ==\n');
G = EphysPipelineConfig.defaults("Signals");
G.KeepChannels = "9-16";
G.ExcludeHandling = "interpolate";
so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=12);
check(isequal(so.keepAmpChannels, 9:16) && isequal(so.badChannels, 4), ...
    '"interpolate": excluded channel 12 of the kept 9-16 is column 4');
so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=3);
check(~isfield(so, 'badChannels'), 'an excluded channel that is not kept is left out (no column to overwrite)');
G.BadMode = "manual"; G.BadList = "12";
so = EphysPipelineConfig.signalOptions(G);
check(isequal(so.badChannels, 4), 'the manual bad list is recording channels: 12 -> column 4');
G.BadList = "12, 3";
so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=16);
check(isequal(so.badChannels, [4 8]), 'manual list and exclusions are unioned as columns; channel 3 is not kept');
G.KeepChannels = "9-16, 12";
so = EphysPipelineConfig.signalOptions(G);
check(isequal(so.badChannels, [4 9]), 'a channel kept twice is bad in both of its columns');
G.KeepChannels = "";
so = EphysPipelineConfig.signalOptions(G);
check(isequal(so.badChannels, [3 12]), 'without a keep list the columns are the channels');
G.KeepChannels = "1-8"; G.BadList = "12";
so = EphysPipelineConfig.signalOptions(G);
check(~isfield(so, 'badChannels'), 'a bad list with no kept channel sets no bad channels');

fprintf('\n== 2. badChannels are columns, interpolated from the probe ==\n');
msgs = strings(0, 1);
steps = zeros(0, 2);
    function logProgress(~, ~, m)
        msgs(end+1, 1) = string(m);
    end
    function logSteps(d, n, m)
        msgs(end+1, 1) = string(m);
        steps(end+1, :) = [d n];
    end
errId = '';
try
    dsD.deriveSignals(dataTypeOut="LFP", keepAmpChannels=9:16, badChannels=12, ProgressFcn=@logProgress);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:deriveSignals:BadChannels') && ~any(startsWith(msgs, "Reading")), ...
    'a bad column beyond the kept columns is an error, raised before the read (no widening)');
ids = strings(1, 0);
for b = {2.5, 0, [-1 2]}
    try
        dsD.deriveSignals(dataTypeOut="LFP", badChannels=b{1});
        ids(end+1) = ""; %#ok<AGROW>
    catch ME
        ids(end+1) = string(ME.identifier); %#ok<AGROW>
    end
end
check(all(ids == "EphysDataset:deriveSignals:BadChannels"), 'non-integer, zero and mixed-sign badChannels are refused');
check(strcmp(errorId(@() dsD.deriveSignals(dataTypeOut="LFP", keepAmpChannels=[3 4], badChannels=[1 2])), ...
    'EphysDataset:deriveSignals:BadChannels'), 'badChannels covering every column are refused');

Y0 = dsD.deriveSignals(dataTypeOut=two, keepAmpChannels=9:16);
Yc = dsC.deriveSignals(dataTypeOut=two, keepAmpChannels=9:16);
msgs = strings(0, 1);
[Y1, ~, I1] = dsD.deriveSignals(dataTypeOut=two, keepAmpChannels=9:16, badChannels=4, ProgressFcn=@logProgress);
check(isequal(size(Y1.LFP), size(Y0.LFP)) && size(Y1.LFP, 2) == 8 && size(Y1.SPIKE, 2) == 8 ...
    && numel(I1.labels) == 8 && strcmp(I1.labels{4}, 'ch12'), 'the output keeps the 8 kept columns and labels');
others = [1:3 5:8];
check(isequal(Y1.LFP(:, others), Y0.LFP(:, others)) && isequal(Y1.SPIKE(:, others), Y0.SPIKE(:, others)), ...
    'every other column is untouched');
relL = max(abs(Y1.LFP(:, 4) - Yc.LFP(:, 4))) / max(abs(Yc.LFP(:, 4)));
relS = max(abs(Y1.SPIKE(:, 4) - Yc.SPIKE(:, 4))) / max(abs(Yc.SPIKE(:, 4)));
check(relL < 1e-4 && relS < 1e-4, sprintf(['the broken site is rebuilt from its shank neighbors ' ...
    '(max error %.1g of the LFP peak, %.1g of the SPIKE peak)'], relL, relS));
B1 = I1.badChannels;
d1 = hypot(8, 25); d2 = 50;
w1 = (1/d1) / (2/d1 + 2/d2);
check(isequal(B1.columns, 4) && isequal(B1.channels, 12) && isequal(B1.method, "geometry") ...
    && isequal(find(B1.weights).', [2 3 5 6]) && abs(sum(B1.weights) - 1) < 1e-12 ...
    && abs(B1.weights(3) - w1) < 1e-12 && abs(B1.weights(2) - (1/d2) / (2/d1 + 2/d2)) < 1e-12, ...
    'info.badChannels: the 4 nearest sites (26 and 50 um), weights 1/distance summing to 1');
check(isequal(I1.importOptions.badChannels, 4) && any(msgs == "Interpolating bad channels (probe geometry)"), ...
    'importOptions.badChannels and the progress message');
[~, ~, I2] = dsD.deriveSignals(dataTypeOut="LFP", badChannels=[8 9]);
W2 = I2.badChannels.weights;
check(isequal(find(W2(:, 1)).', 4:7) && isequal(find(W2(:, 2)).', 10:13) && all(I2.badChannels.method == "geometry"), ...
    'the two shank-edge channels 8 | 9 each take only sites of their own shank');

% channel remap: a permutation (applied in place) and a subset with repeats
Yb = dsD.deriveSignals(dataTypeOut=two, badChannels=12);
perm = [5 1 2 3 4 16:-1:6];
[Yr, ~, Ir] = dsD.deriveSignals(dataTypeOut=two, badChannels=12, channelRemap=perm);
check(isequal(Yr.LFP, Yb.LFP(:, perm)) && isequal(Yr.SPIKE, Yb.SPIKE(:, perm)) ...
    && isequal(string(Ir.labels).', "ch" + perm), 'a permutation remap equals plain indexing (labels too)');
Yr2 = dsD.deriveSignals(dataTypeOut=two, badChannels=12, channelRemap=[3 3 1]);
check(isequal(Yr2.LFP, Yb.LFP(:, [3 3 1])) && isequal(Yr2.SPIKE, Yb.SPIKE(:, [3 3 1])), ...
    'a remap with repeats and omissions equals plain indexing');
% A remap past the kept channels stops before the read (the memory check, itself
% before the read, would raise its own error).
check(strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="LFP", channelRemap=17:-1:1, memoryLimit=1e4)), ...
    'EphysDataset:deriveSignals:ChannelRemap') ...
    && strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="LFP", keepAmpChannels=[3 4], channelRemap=[3 1], memoryLimit=1e4)), ...
    'EphysDataset:deriveSignals:ChannelRemap'), 'a remap past the kept channels is refused before the read');

% the pipeline path: config -> signalOptions -> deriveSignals
G = EphysPipelineConfig.defaults("Signals");
G.KeepChannels = "9-16"; G.ExcludeHandling = "interpolate";
args = namedargs2cell(EphysPipelineConfig.signalOptions(G, ExcludeChannels=12));
[Yp, ~, Ip] = dsD.deriveSignals(args{:});
check(size(Yp.LFP, 2) == 8 && isequal(Ip.badChannels.channels, 12) && isequal(Yp.LFP, Y1.LFP), ...
    'config KeepChannels 9-16 + interpolated exclusion 12 rebuilds column 4 only');

fprintf('\n== 3. fallback to neighboring columns; automatic detection ==\n');
dsN = EphysDataset(dirtyDir);   % no probe
Yn0 = dsN.deriveSignals(dataTypeOut="LFP");
lastwarn('');
ws = warning('off', 'EphysDataset:deriveSignals:BadChannelGeometry');
[Yn, ~, In] = dsN.deriveSignals(dataTypeOut="LFP", badChannels=12);
warning(ws);
[~, wid] = lastwarn();
ref = Yn0.LFP;
ref(:, 12) = NaN;
ref = fillmissing(ref, 'makima', 2);
check(strcmp(wid, 'EphysDataset:deriveSignals:BadChannelGeometry') && isequal(In.badChannels.method, "columns") ...
    && ~any(In.badChannels.weights) && isequal(Yn.LFP, ref), ...
    'no probe: a warning and fillmissing makima across the columns');
[Yg, ~, Ig] = dsN.deriveSignals(dataTypeOut="LFP", badChannels=12, probeFile=probeFile);
Yg0 = dsD.deriveSignals(dataTypeOut="LFP", badChannels=12);
check(isequal(Ig.badChannels.method, "geometry") && isequal(Yg.LFP, Yg0.LFP) && Ig.importOptions.probeFile == string(probeFile), ...
    'probeFile places the channels of a dataset without a probe (the pipeline''s default probe)');
probe12 = fullfile(root, 'probe12.json');
makeSyntheticProbe(12, File=probe12);                       % channels 13-16 are not on this probe
dsP = EphysDataset(dirtyDir, ProbeFile=probe12);
lastwarn('');
ws = warning('off', 'EphysDataset:deriveSignals:BadChannelGeometry');
[Ym, ~, Im] = dsP.deriveSignals(dataTypeOut="LFP", badChannels=[3 14]);
warning(ws);
[~, wid] = lastwarn();
ref = Yn0.LFP;
ref(:, [3 14]) = NaN;
ref = fillmissing(ref, 'makima', 2);
check(strcmp(wid, 'EphysDataset:deriveSignals:BadChannelGeometry') && isequal(Im.badChannels.method, ["geometry" "columns"]) ...
    && isequal(Ym.LFP(:, 14), ref(:, 14)) && ~isequal(Ym.LFP(:, 3), ref(:, 3)), ...
    'a channel off the probe falls back to the columns, the other still uses the geometry');
[~, ~, Io2] = dsP.deriveSignals(dataTypeOut="LFP", badChannels=[3 14], probeFile=probeFile);
check(isequal(Io2.badChannels.method, ["geometry" "geometry"]), 'probeFile wins over the dataset''s own probe');
if exist('mad', 'file')
    [Ya, ~, Ia] = dsD.deriveSignals(dataTypeOut="LFP", badChannels=-3);
    Yca = dsC.deriveSignals(dataTypeOut="LFP");
    relA = max(abs(Ya.LFP(:, 12) - Yca.LFP(:, 12))) / max(abs(Yca.LFP(:, 12)));
    check(isequal(Ia.importOptions.badChannels, 12) && isequal(Ia.badChannels.method, "geometry") && relA < 1e-4, ...
        'automatic detection flags the broken channel, which is then rebuilt from the probe');
else
    fprintf('  (automatic detection skipped: no mad)\n');
end

fprintf('\n== 4. MUA / SPIKE filters in double ==\n');
t4 = (0:4*Fs-1).' / Fs;
theta = 500 * sin(2*pi*8*t4);
rng(5);
thetaDir = writeRecording(root, "theta", [theta, theta + 20 * randn(numel(t4), 1)], Fs);
dsT = EphysDataset(thetaDir);
[Yt, ~, It] = dsT.deriveSignals(dataTypeOut=["MUA" "SPIKE"], SPIKE_bpLoHi=[150 5000], MUA_bpLoHi=[150 5000]);
inner = round(0.5*Fs):round(3.5*Fs);
leak = max(abs(double(Yt.SPIKE(inner, 1))));
check(leak < 1e-3, sprintf('SPIKE [150 5000] Hz: a 500 uV theta leaks %.2g uV (the single-precision filter: 0.4-2 uV)', leak));
Yl = dsT.deriveSignals(dataTypeOut=["MUA" "SPIKE"], SPIKE_bpLoHi=[100 3000], MUA_bpLoHi=[100 3000]);
check(all(isfinite(Yl.SPIKE), 'all') && all(isfinite(Yl.MUA), 'all') && any(Yl.SPIKE(:, 2)), ...
    'SPIKE / MUA [100 3000] Hz stay finite (single precision [b,a] gave NaN)');
X = dsT.readData(Precision="single").amplifier;
[Yd, ~, Id] = dsT.deriveSignals(dataTypeOut=["LFP" "MUA" "SPIKE"]);
band = @(x, fs) dsT.filterContinuous(x, 'Type', "bandpass", 'Cutoff', [300 5000], 'Order', 4, 'Fs', fs);
mua = @(x) single(resample(dsT.filterContinuous(abs(band(double(x), Fs)), 'Type', "lowpass", ...
    'Cutoff', 1000, 'Order', 4, 'Fs', Fs), 1, 15));   % Lakatos et al. 2005: rectify, integrate below 1 kHz, 2 kHz
check(isequal(Yd.SPIKE, band(X, Fs)) && isequal(Yd.MUA, mua(X)) ...
    && isequal(Yd.LFP, resample(X, 1, 30)), ...
    'SPIKE / MUA / LFP channel by channel equal the whole-matrix references (filterContinuous in double)');
fS = sosOf(4, [300 5000] / (Fs/2));
refSOS = filtfilt(fS.sos, fS.g, double(X));
dev = max(abs(double(Yd.SPIKE(inner, :)) - refSOS(inner, :)), [], 'all');
check(dev < 1e-3, sprintf('SPIKE interior matches double second-order sections within %.2g uV', dev));
Yd2 = dsT.deriveSignals(dataTypeOut="SPIKE", SPIKE_Fs=20000);
check(isequal(Yd2.SPIKE, single(band(resample(double(X), 2, 3), 20000))), ...
    'SPIKE_Fs = 20000: resampled then filtered in double');
check(It.SPIKE.Fs == Fs && Id.MUA.Fs == 2000 && Id.LFP.Fs == 1000, 'SPIKE_Fs = Inf keeps the recording rate');
rng(9);
wideDir = writeRecording(root, "wide", 50 * randn(Fs, 64), Fs);   % 64 channels: blocks of 8
dsW = EphysDataset(wideDir);
XW = dsW.readData(Precision="single").amplifier;
YW = dsW.deriveSignals(dataTypeOut=["LFP" "MUA" "SPIKE"]);
check(isequal(YW.SPIKE, band(XW, Fs)) && isequal(YW.MUA, mua(XW)) ...
    && isequal(YW.LFP, resample(XW, 1, 30)), '64 channels, 8-column blocks: the same as the whole-matrix references');
tb = (0:Fs-1).' / Fs;
gate = exp(-(tb - 0.5).^2 / (2 * 0.02^2));   % 20 ms Gaussian centerd at 0.5 s
dsB = EphysDataset(writeRecording(root, "burst", [100 * gate .* sin(2*pi*2000*tb), zeros(Fs, 1)], Fs));
[YB, ~, IB] = dsB.deriveSignals(dataTypeOut="MUA");
mB = double(YB.MUA(:, 1));
tM = (0:numel(mB)-1).' / IB.MUA.Fs;
lag = sum(tM .* mB) / sum(mB) - 0.5;
check(abs(lag) < 2e-5 && abs(max(mB) / (100 * 2/pi) - 1) < 0.02, ...
    sprintf('MUA of a gated 2 kHz tone: centerd on the burst (%.3g ms off), peak 2/pi of its amplitude', 1e3 * lag));
check(strcmp(errorId(@() dsB.deriveSignals(dataTypeOut="MUA", MUA_IntegrationHz=1500)), ...
    'EphysDataset:deriveSignals:MUA_IntegrationNyquist'), 'MUA_IntegrationHz above MUA_Fs/2 is an error');

fprintf('\n== 5. non-integer sample rates; nSamples ==\n');
fsT = 24414.0625;
nT = 48828;
tT = (0:nT-1).' / fsT;
tdtDir = writeRecording(root, "tdt", [100 * sin(2*pi*7*tT), 50 * cos(2*pi*13*tT), 20 * randn(nT, 1)], fsT);
dsR = EphysDataset(tdtDir);
[Yq, ~, Iq] = dsR.deriveSignals(dataTypeOut=["LFP" "MUA" "SPIKE"], SPIKE_Fs=20000);
check(Iq.LFP.Fs == 1000 && Iq.MUA.Fs == 2000 && Iq.SPIKE.Fs == 20000 && Iq.origFs == fsT ...
    && size(Yq.LFP, 1) == ceil(nT * 128 / 3125) && size(Yq.MUA, 1) == ceil(nT * 256 / 3125) ...
    && size(Yq.SPIKE, 1) == ceil(nT * 512 / 625), '24414.0625 Hz -> 1000 / 2000 / 20000 Hz exactly (128/3125, ...)');
check(Iq.importOptions.LFP_Fs == 1000 && Iq.importOptions.SPIKE_Fs == 20000 ...
    && all(isfinite(Yq.LFP), 'all') && all(isfinite(Yq.MUA), 'all') && all(isfinite(Yq.SPIKE), 'all'), ...
    'importOptions hold the rates produced; every sample finite');
k = (200:size(Yq.LFP, 1) - 200).';
errLFP = max(abs(double(Yq.LFP(k, 1)) - 100 * sin(2*pi*7*(k-1)/1000)));
check(errLFP < 0.5, sprintf('LFP row k is at (k-1)/Fs (7 Hz sine within %.2g uV)', errLFP));
check(Iq.LFP.nSamples == size(Yq.LFP, 1) && Iq.MUA.nSamples == size(Yq.MUA, 1) ...
    && Iq.SPIKE.nSamples == size(Yq.SPIKE, 1) && ~isfield(Iq.LFP, 'time') && ~isfield(Iq.MUA, 'time') ...
    && ~isfield(Iq.SPIKE, 'time'), 'info.<type>.nSamples replaces the time vectors');
odd = writeRecording(root, "odd", 10 * randn(3 * 30000, 2), 30000.0012345);
dsO = EphysDataset(odd);
[Yo, ~, Io] = dsO.deriveSignals(dataTypeOut="LFP");
check(Io.LFP.Fs == dsO.Fs / 30 && Io.LFP.Fs ~= 1000 && Io.importOptions.LFP_Fs == Io.LFP.Fs ...
    && size(Yo.LFP, 1) == ceil(3 * 30000 / 30), ...
    sprintf('a ratio beyond 2^18 is approximated and the rate produced reported (%.8f Hz)', Io.LFP.Fs));
dsH = EphysDataset(writeRecording(root, "half", 10 * randn(60001, 2), 30000.5));
[Yh, ~, Ih] = dsH.deriveSignals(dataTypeOut="LFP");
check(Ih.LFP.Fs == 1000 && size(Yh.LFP, 1) == 2000, '30000.5 Hz -> 1000 Hz (2000/60001)');
check(strcmp(errorId(@() dsT.deriveSignals(dataTypeOut="LFP", LFP_Fs=1e-3)), 'EphysDataset:deriveSignals:ResampleRatio'), ...
    'a ratio no factor up to 2^18 can reach is an error');

fprintf('\n== 6. line naming and polarity from TrialConfig ==\n');
T = makeSyntheticRecording(fullfile(root, 'SYN-01_260101_120000'), Format="binary", InvertedLines="InTrial", ...
    NumChannels=4, NumTrials=4, Fs=20000, SortedOutput=false, Artifacts=false, WriteManifest=false);
truth = T.events.InTrial;
dsL = EphysDataset(T.folder);
dsL.TrialConfig.InvertedLines = "InTrial";
[~, evL, IL] = dsL.deriveSignals();
check(sameIntervals(evL.InTrial, truth) && isequal(IL.invertedLines, "InTrial") ...
    && isequal(IL.importOptions.invertedLines, "InTrial"), ...
    'TrialConfig.InvertedLines applies by default: InTrial holds the trials, written active-low');
cx = ChronuxDataset(dsL, Signal="LFP");
cx.loadSignal();
check(sameIntervals(cx.Events.InTrial, truth), 'ChronuxDataset(ds, Signal="LFP") sees the trials too');
[~, evE, IE] = dsL.deriveSignals(invertedLines=string.empty(1, 0));
check(~sameIntervals(evE.InTrial, truth) && isempty(IE.invertedLines), ...
    'an explicit invertedLines (none) wins over TrialConfig');
dsL.TrialConfig.LineNames = "InTrial=Trial";
dsL.TrialConfig.InvertedLines = "Trial";
[~, evN, IN] = dsL.deriveSignals();
check(isfield(evN, 'Trial') && ~isfield(evN, 'InTrial') && sameIntervals(evN.Trial, truth) ...
    && isequal(IN.importOptions.lineNames, "InTrial=Trial"), 'TrialConfig.LineNames names the line');
dsC.TrialConfig.LabelField = "native";
[~, ~, Inat] = dsC.deriveSignals();
[~, ~, Icus] = dsC.deriveSignals(labelField="custom");
check(strcmp(Inat.labels{1}, 'A-000') && Inat.importOptions.labelField == "native" && strcmp(Icus.labels{1}, 'ch1'), ...
    'TrialConfig.LabelField labels the channels; an explicit labelField wins');
T2 = makeSyntheticRecording(fullfile(root, 'SYN-02_260101_120000'), Format="one-file-per-signal", ...
    NumChannels=4, NumTrials=4, Fs=20000, SortedOutput=false, Artifacts=false, WriteManifest=false);
probe4 = fullfile(root, 'probe4.json');
makeSyntheticProbe(4, File=probe4);
[Yi, ~, Ii] = intan2matlab(T2.folder, dataTypeOut=["LFP" "AUX"], badChannels=2, ProbeFile=probe4, ...
    ProgressFcn=@(varargin) []);
check(isequal(Ii.badChannels.method, "geometry") && ~isfield(Ii.importOptions, 'ProbeFile'), ...
    'intan2matlab ProbeFile: the bad channel is interpolated from the probe');
check(Ii.AUX.nSamples == size(Yi.AUX, 1) && ~isfield(Ii.AUX, 'time') && Ii.LFP.nSamples == size(Yi.LFP, 1), ...
    'info.AUX.nSamples too');
dsA = EphysDataset(T2.folder);   % no probe
lastwarn('');
[~, ~, Iaux] = dsA.deriveSignals(dataTypeOut="AUX", badChannels=2);
[~, wid] = lastwarn();
check(~strcmp(wid, 'EphysDataset:deriveSignals:BadChannelGeometry') && isempty(Iaux.badChannels.columns), ...
    'AUX alone: bad channels have nothing to interpolate (no geometry warning)');

fprintf('\n== 7. artifact periods are erased before any signal is derived ==\n');
Fa = 30000;
rng(7);
Xa0 = 10 * randn(3 * Fa, 4);                  % the recording without the artifact
art = [1.0 1.05];                              % on the sample grid: rows 30001..31500
artRows = (round(art(1) * Fa) + 1):round(art(2) * Fa);
Xa = Xa0;
Xa(artRows, :) = Xa(artRows, :) + 20000;      % a 20 mV step on every channel
ds0 = EphysDataset(writeRecording(root, "art0", Xa0, Fa));
dsArt = EphysDataset(writeRecording(root, "art", Xa, Fa));
% LFP at the recording's own rate and unfiltered is the amplifier data itself
[Yid, ~, Iid] = dsArt.deriveSignals(dataTypeOut="LFP", LFP_Fs=Fa, artifactIntervals=[art; 1.02 1.03]);
x = single(Xa);
w = round(1e-3 * Fa);
a = artRows(1); b = artRows(end); L = b - a + 1;
% Unpadded (ArtifactConfig.PadMs 0), the edge levels are the 1 ms means 1 ms
% beyond the period, off the artifact's skirt.
before = mean(x(a-2*w:a-1-w, :), 1);
after = mean(x(b+1+w:b+2*w, :), 1);
fillLine = before + (after - before) .* ((1:L).' / (L + 1));
clean = setdiff(1:size(x, 1), artRows);
check(isequal(Yid.LFP(artRows, :), fillLine) && isequal(Yid.LFP(clean, :), x(clean, :)), ...
    'the period''s samples become a line between the 1 ms means 1 ms beyond either side; every other sample is as recorded');
% A detection padded by 1 ms or more is clear of the skirt already: the means are next to the period.
dsArt.ArtifactConfig.PadMs = 1;
[Yp1, ~, ~] = dsArt.deriveSignals(dataTypeOut="LFP", LFP_Fs=Fa, artifactIntervals=art);
dsArt.ArtifactConfig.PadMs = 0;
before1 = mean(x(a-w:a-1, :), 1);
after1 = mean(x(b+1:b+w, :), 1);
check(isequal(Yp1.LFP(artRows, :), before1 + (after1 - before1) .* ((1:L).' / (L + 1))), ...
    'with a detection padded by 1 ms the levels are the 1 ms means next to the period');
% A skirt: the artifact's tail just outside the unpadded period must not set the level.
Xs = Xa0;
tail = 3000 * exp(-(0:w).' / 10);                              % decays over ~10 samples, 0.3 ms
Xs(artRows, :) = Xs(artRows, :) + 20000;
Xs(b+1:b+w+1, :) = Xs(b+1:b+w+1, :) + tail;
dsSk = EphysDataset(writeRecording(root, "skirt", Xs, Fa));
[Ysk, ~, ~] = dsSk.deriveSignals(dataTypeOut="LFP", LFP_Fs=Fa, artifactIntervals=art);
check(max(abs(Ysk.LFP(b, :))) < 100 && max(abs(mean(Xs(b+1:b+w, :), 1))) > 400, ...
    'the skirt of the artifact (a ~1000 uV mean just outside the period) does not set the fill level: the line ends at the noise level');
check(isequal(Iid.artifacts.intervals, art) && Iid.artifacts.nSamples == L && Iid.artifacts.fill == "line" ...
    && ~isfield(Iid.importOptions, 'artifactIntervals'), ...
    'info.artifacts holds the merged periods and the samples replaced (importOptions does not)');
hp = {'dataTypeOut', ["LFP" "MUA" "SPIKE"], 'LFP_bpLoHi', [1 Inf]};
[Y0, ~, I0] = ds0.deriveSignals(hp{:});
[Yn, ~, ~] = dsArt.deriveSignals(hp{:});
[Ye, ~, Ie] = dsArt.deriveSignals(hp{:}, artifactIntervals=art);
check(isequal(I0.artifacts.intervals, zeros(0, 2)) && I0.artifacts.nSamples == 0, ...
    'without periods info.artifacts says none were erased');
for sig = ["LFP" "MUA" "SPIKE"]
    margin = 0.005;
    if sig == "LFP"; margin = 0.3; end
    tt = ((1:size(Ye.(sig), 1)).' - 1) / Ie.(sig).Fs;
    away = tt < art(1) - margin | tt >= art(2) + margin;
    errE = max(abs(Ye.(sig)(away, :) - Y0.(sig)(away, :)), [], 'all');
    errN = max(abs(Yn.(sig)(away, :) - Y0.(sig)(away, :)), [], 'all');
    check(errE < 1 && errN > 50, sprintf(['%s %g ms and more from the period: erased, as without the artifact ' ...
        '(%.2g uV off); unerased, %.0f uV off'], sig, 1000 * margin, errE, errN));
end
dsX = EphysDataset(T2.folder);
[Yx0, ~, ~] = dsX.deriveSignals(dataTypeOut=["LFP" "AUX"]);
[Yx1, ~, ~] = intan2matlab(T2.folder, dataTypeOut=["LFP" "AUX"], artifactIntervals=[0.5 0.6], ...
    ProgressFcn=@(varargin) []);
check(isequal(Yx1.AUX, Yx0.AUX) && ~isequal(Yx1.LFP, Yx0.LFP), ...
    'AUX is not touched; intan2matlab passes artifactIntervals on');

fprintf('\n== 8. memory, non-finite samples, 16-channel blocks ==\n');
% The need is estimated from the header before the read.
errId = '';
errMsg = '';
try
    dsC.deriveSignals(dataTypeOut=["LFP" "SPIKE"], memoryLimit=1e4);
catch ME
    errId = ME.identifier;
    errMsg = ME.message;
end
check(strcmp(errId, 'EphysDataset:deriveSignals:Memory') && contains(errMsg, 'GB') && contains(errMsg, 'keepAmpChannels') ...
    && contains(errMsg, sprintf('%d samples', nSamp)) && contains(errMsg, '16 channel'), ...
    'a recording that cannot fit memoryLimit is refused before the read, with the numbers and the remedy');
msgs = strings(0, 1);
errId = errorId(@() dsC.deriveSignals(dataTypeOut="LFP", memoryLimit=1e4, ProgressFcn=@logProgress));
check(strcmp(errId, 'EphysDataset:deriveSignals:Memory') && isempty(msgs), 'and nothing was read');
Yok = dsC.deriveSignals(dataTypeOut=["LFP" "SPIKE"], memoryLimit=1e10);
check(size(Yok.LFP, 2) == 16, 'a limit that holds it changes nothing');
check(strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="LFP", memoryLimit=-1)), 'EphysDataset:deriveSignals:memoryLimit'), ...
    'a negative memoryLimit is an error');
Xnan = Xclean(:, 1:4);
Xnan(1000, 3) = NaN;
dsNaN = EphysDataset(writeRecording(root, "nanrec", Xnan, Fs));
check(strcmp(errorId(@() dsNaN.deriveSignals(dataTypeOut="LFP")), 'EphysDataset:deriveSignals:NonFinite'), ...
    'a NaN sample is a broken file: an error naming the channel, not a spread NaN');
XC = dsC.readData(Precision="single").amplifier;
Y16 = dsC.deriveSignals(dataTypeOut=["LFP" "MUA" "SPIKE"]);
check(isequal(Y16.SPIKE, band(XC, Fs)) && isequal(Y16.MUA, mua(XC)) && isequal(Y16.LFP, resample(XC, 1, 30)), ...
    '16 channels now run in 8-column blocks: the same as the whole-matrix references');

fprintf('\n== 9. bad channels and the reference ==\n');
% The broken channel 12 (not excluded by the dataset) must not feed the
% common reference once the Signals step lists it bad, however it is found.
dsR = EphysDataset(dirtyDir, ProbeFile=probeFile);
aR = dsR.ArtifactConfig; aR.Reference = "car"; dsR.ArtifactConfig = aR;
dsR.ReferenceExclude = double.empty(1, 0); dsR.ReferenceExcludeSource = "manual";
xs16 = single(Xdirty);
all16 = {'dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, 'referenceSignals', ["LFP" "SPIKE"], 'SPIKE_Fs', Inf};
[Yw, ~, Iw] = dsR.deriveSignals(all16{:});                         % no bad list: the broken channel is in the average
[Ym, ~, Im] = dsR.deriveSignals(all16{:}, badChannels=12);
good12 = setdiff(1:16, 12);
refExp = xs16 - mean(xs16(:, good12), 2);
check(isequal(Iw.reference.channels, 1:16) && isequal(Im.reference.channels, good12), ...
    'a channel listed bad is left out of the reference (info.reference.channels)');
c1 = [1:11 13:16];
check(max(abs(double(Ym.LFP(:, c1)) - double(refExp(:, c1))), [], 'all') < 1e-2 ...
    && max(abs(double(Yw.LFP(:, 1)) - double(xs16(:, 1) - mean(xs16, 2)))) < 1e-2 ...
    && max(abs(Yw.LFP(:, 1) - Ym.LFP(:, 1))) > 100, ...
    'the other channels are referenced to the average without it (with it, the broken site''s 20 mV noise is on every channel)');
if exist('mad', 'file')
    [Ya, ~, Ia] = dsR.deriveSignals(all16{:}, badChannels=-3);          % found from the LFP, before the reference
    check(isequal(Ia.reference.channels, good12) && isequal(Ia.importOptions.badChannels, 12) ...
        && isequal(Ya.LFP, Ym.LFP) && isequal(Ya.SPIKE, Ym.SPIKE), ...
        'found automatically (from the LFP as recorded) it is out of the reference too: the same as listing it');
    two = {'dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, 'SPIKE_Fs', Inf};   % LFP as recorded, SPIKE referenced
    msgs = strings(0, 1);
    [Yd, ~, Id] = dsR.deriveSignals(two{:}, badChannels=-3, ProgressFcn=@logProgress);
    [Yd2, ~, ~] = dsR.deriveSignals(two{:}, badChannels=12);
    check(isequal(Yd.LFP, Yd2.LFP) && isequal(Yd.SPIKE, Yd2.SPIKE) && isequal(Id.reference.channels, good12) ...
        && any(contains(msgs, "before the reference")) && msgs(end) == "Done", ...
        'LFP as recorded + SPIKE referenced: the LFP found bad is the LFP kept, the SPIKE reference is without it');
end
% A channel the dataset leaves out that the columns keep is no donor.
dsX = EphysDataset(dirtyDir, ProbeFile=probeFile);
[~, ~, Ix0] = dsX.deriveSignals(dataTypeOut="LFP", badChannels=12);
dsX.ExcludeChannels = 11;
[~, ~, Ix1] = dsX.deriveSignals(dataTypeOut="LFP", badChannels=12);
check(Ix0.badChannels.weights(11) > 0 && Ix1.badChannels.weights(11) == 0 && abs(sum(Ix1.badChannels.weights) - 1) < 1e-12 ...
    && all(Ix1.badChannels.method == "geometry"), ...
    'a kept channel the dataset excludes (ExcludeChannels) is not a donor of the interpolation');
% prepareBadChannels runs whatever the reference, as its header says.
dsP2 = EphysDataset(dirtyDir, ProbeFile=probeFile);
aP = dsP2.ArtifactConfig; aP.ExcludeBadChannels = true; dsP2.ArtifactConfig = aP;
dsP2.deriveSignals(dataTypeOut="LFP");
check(dsP2.BadChannelsSource == "suggested" && ismember(12, dsP2.BadChannels), ...
    'without a reference deriveSignals still settles the dataset''s bad channels first');

fprintf('\n== 10. line noise ==\n');
tl = (0:4*Fs-1).' / Fs;
rng(31);
Xl = 8 * randn(numel(tl), 4) + 100 * sin(2*pi*60*tl + [0 1 2 3]);
dsLn = EphysDataset(writeRecording(root, "mains", Xl, Fs));
amp60 = @(y) 2 * abs(mean(double(y) .* exp(-2i*pi*60*(0:size(y, 1)-1).' / 1000), 1));
[Yl0, ~, Il0] = dsLn.deriveSignals(dataTypeOut="LFP");
[Yl1, ~, Il1] = dsLn.deriveSignals(dataTypeOut="LFP", lineNoise=struct('Enabled', true), artifactIntervals=[1.0 1.02]);
check(all(amp60(Yl0.LFP) > 80) && all(amp60(Yl1.LFP(100:end-100, :)) < 4) && ~Il0.lineNoise.Enabled ...
    && Il1.lineNoise.Enabled && Il1.lineNoise.LineHz == 60 && abs(Il1.lineNoise.medianFrequencyHz - 60) < 0.3, ...
    'lineNoise removes the 60 Hz line (100 uV) before the signals are derived; off by default; info.lineNoise says so');
check(Il1.importOptions.lineNoise.Enabled && isequal(Il1.importOptions.lineNoise.Harmonics, 1:3), ...
    'importOptions.lineNoise holds the settings with their defaults');
check(strcmp(errorId(@() dsLn.deriveSignals(dataTypeOut="LFP", lineNoise=struct('Frequency', 50))), ...
    'EphysDataset:deriveSignals:lineNoise'), 'an unknown lineNoise field is an error');

fprintf('\n== 11. the CSD ==\n');
% Without the CSD asked for, the options and info are what they were before it existed.
[YL, ~, IL] = dsC.deriveSignals(dataTypeOut="LFP");
before = ["channelRemap" "badChannels" "keepAmpChannels" "dataTypeOut" "LFP_Fs" "LFP_bpLoHi" "LFP_NotchHz" ...
    "LFP_NotchBW" "MUA_Fs" "SPIKE_Fs" "MUA_IntegrationHz" "MUA_bpLoHi" "SPIKE_bpLoHi" "labelField" "lineNames" ...
    "invertedLines" "probeFile" "referenceSignals" "lineNoise"];
check(isequal(string(fieldnames(IL.importOptions)).', before) && isequal(IL.importOptions.referenceSignals, ["MUA" "SPIKE"]) ...
    && ~isfield(IL, 'CSD') && isequal(string(fieldnames(YL)).', ["LFP" "MUA" "SPIKE" "AUX" "CSD"]) && isempty(YL.CSD), ...
    'without the CSD: importOptions hold the fields they held before it (no CSD_*, no csd), info no CSD; Y.CSD is there, empty');
check(strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", CSD_bpLoHi=[1 600])), 'EphysDataset:deriveSignals:CSD_bpNyquist') ...
    && strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", CSD_bpLoHi=[10 5])), 'EphysDataset:deriveSignals:CSD_bpLoHiOrder') ...
    && strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", CSD_NotchHz=499)), 'EphysDataset:deriveSignals:CSD_Notch') ...
    && strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", badChannels=-3)), 'EphysDataset:deriveSignals:AutoBadChannelsNeedLFP') ...
    && strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="LFP", referenceSignals="AUX")), 'EphysDataset:deriveSignals:referenceSignals'), ...
    'the CSD''s filter edges are checked at CSD_Fs; the automatic bad channels still need the LFP; AUX takes no reference');
if exist('csdEstimator', 'file') ~= 2
    fprintf('  (CSD skipped: no csdEstimator)\n');
else
    sp = struct('Method', "standard");   % iCSD: no Python
    potFields = {'Fs', 'bpLoHi', 'NotchHz', 'NotchBW', 'filter', 'nSamples', 'reference', 'ica'};
    estOf = @(I) rmfield(I, intersect(fieldnames(I), potFields));   % the estimator's fields of info.CSD
    check(startsWith(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", csd=struct('Method', "nope"))), 'csdOptions:'), ...
        'a bad estimator option is csdOptions'' error, before the read');
    steps = zeros(0, 2); msgs = strings(0, 1);
    [Yc, ~, Ic] = dsC.deriveSignals(dataTypeOut="CSD", csd=sp, ProgressFcn=@logSteps);
    E = estOf(Ic.CSD);
    check(isa(Yc.CSD, 'single') && size(Yc.CSD, 1) == size(YL.LFP, 1) && size(Yc.CSD, 2) == numel(Ic.CSD.labels) ...
        && size(Yc.CSD, 2) > 0 && isempty(Yc.LFP) && ~isfield(Ic, 'LFP') && numel(Ic.labels) == nChan ...
        && isequal(Yc.CSD, csdApply(E, YL.LFP)), ...
        ['CSD alone: the estimator applied to potentials derived as the LFP is (1000 Hz, unfiltered); ' ...
         'info.labels stays the amplifier labels']);
    check(Ic.CSD.Fs == 1000 && Ic.CSD.nSamples == size(Yc.CSD, 1) && Ic.CSD.filter == IL.LFP.filter ...
        && Ic.CSD.reference == "none" && ~isfield(Ic.CSD, 'ica') && string(Ic.CSD.method) == "standard" ...
        && string(Ic.CSD.units) == "uA/mm^3" && numel(Ic.CSD.columns) == 2 ...
        && isequaln(Ic.importOptions.csd, csdOptions(sp)) && Ic.importOptions.CSD_Fs == 1000, ...
        ['info.CSD: the potentials'' Fs, filter, nSamples and reference, then the estimator''s fields (two shanks: ' ...
         'two columns); importOptions.csd as csdOptions fills it']);
    check(any(startsWith(msgs, "CSD:")) && msgs(end) == "Done" && steps(end, 1) == steps(end, 2) ...
        && all(steps(:, 2) == steps(1, 2)), 'the progress names the CSD''s steps and ends at its total');
    Lc = dsC.channelLayout();
    chanT = table((1:nChan).', string(Ic.labels(:)), Lc.x(:), Lc.y(:), Lc.shank(:), ...
        'VariableNames', {'channel', 'label', 'x', 'y', 'shank'});
    E2 = csdEstimator(chanT, csdOptions(sp));
    check(isequal(E2.labels, Ic.CSD.labels) && isequal(csdApply(E2, YL.LFP), Yc.CSD), ...
        'the estimator''s table: each kept column''s recording channel, label and place on the probe');
    [Y2, ~, I2] = dsC.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sp);
    check(isequal(Y2.LFP, YL.LFP) && isequal(Y2.CSD, Yc.CSD) && isfield(I2, 'LFP') && isfield(I2, 'CSD') ...
        && isequal(I2.importOptions.dataTypeOut, ["LFP" "CSD"]) && isequal(I2.LFP, IL.LFP), ...
        'beside the LFP (derived alike): the same LFP, the same CSD');
    own = {'CSD_Fs', 500, 'CSD_bpLoHi', [1 100], 'CSD_NotchHz', 60, 'CSD_NotchBW', 4};
    [Y3, ~, I3] = dsC.deriveSignals('dataTypeOut', ["LFP" "CSD"], 'csd', sp, own{:});
    Ypot = dsC.deriveSignals(dataTypeOut="LFP", LFP_Fs=500, LFP_bpLoHi=[1 100], LFP_NotchHz=60, LFP_NotchBW=4);
    check(isequal(Y3.LFP, YL.LFP) && isequal(I3.LFP, IL.LFP) && I3.CSD.Fs == 500 && size(Y3.CSD, 1) == size(Ypot.LFP, 1) ...
        && isequal(Y3.CSD, csdApply(estOf(I3.CSD), Ypot.LFP)) && contains(I3.CSD.filter, "at 500 Hz") ...
        && contains(I3.CSD.filter, "notch 60 Hz, width 4 Hz") && isequal(I3.CSD.bpLoHi, [1 100]) ...
        && I3.importOptions.CSD_Fs == 500 && isequal(I3.importOptions.CSD_NotchHz, 60), ...
        'its own rate and filters: the potentials an LFP with them would be; the LFP keeps its own');
    % its own reference tick: CAR over the clean recording
    dsRc = EphysDataset(cleanDir, ProbeFile=probeFile);
    aRc = dsRc.ArtifactConfig; aRc.Reference = "car"; dsRc.ArtifactConfig = aRc;
    dsRc.ReferenceExclude = double.empty(1, 0); dsRc.ReferenceExcludeSource = "manual";
    [Yr, ~, Ir] = dsRc.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sp, referenceSignals="CSD");
    Yrl = dsRc.deriveSignals(dataTypeOut="LFP", referenceSignals="LFP");
    Yr0 = dsRc.deriveSignals(dataTypeOut="LFP", referenceSignals=strings(1, 0));
    check(Ir.CSD.reference == "car" && Ir.LFP.reference == "none" && isequal(Ir.reference.signals, "CSD") ...
        && isequal(Yr.LFP, Yr0.LFP) && isequal(Yr.CSD, csdApply(estOf(Ir.CSD), Yrl.LFP)), ...
        'CSD_Reference on its own: its potentials referenced (CAR), the LFP beside it as recorded');
    [Yr2, ~, Ir2] = dsRc.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sp, referenceSignals="LFP");
    check(Ir2.CSD.reference == "none" && Ir2.LFP.reference == "car" && isequal(Yr2.LFP, Yrl.LFP) ...
        && isequal(Yr2.CSD, csdApply(estOf(Ir2.CSD), Yr0.LFP)), 'and the other way: the LFP referenced, the CSD''s potentials not');
    artC = [1.0 1.05];
    [Ya, ~, Ia] = dsC.deriveSignals(dataTypeOut="CSD", csd=sp, artifactIntervals=artC);
    Yal = dsC.deriveSignals(dataTypeOut="LFP", artifactIntervals=artC);
    check(isequal(Ya.CSD, csdApply(estOf(Ia.CSD), Yal.LFP)) && ~isequal(Yal.LFP, YL.LFP) ...
        && isequal(Ia.artifacts.intervals, artC), 'the artifact periods are erased from the CSD''s potentials as from the LFP');
    % the bad channel 12 (interpolated in the other signals) is left out of the CSD's inputs
    sps = struct('Method', "spline");
    [Yb, ~, Ib] = dsD.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sps, badChannels=12);
    Yb2 = dsC.deriveSignals(dataTypeOut="CSD", csd=sps, badChannels=12);
    Yb0 = dsD.deriveSignals(dataTypeOut="CSD", csd=sps);
    c2 = Ib.CSD.columns([Ib.CSD.columns.shank] == 1);   % the second shank (kcoords 1), channels 9-16
    w12 = c2.W(:, c2.channels == 12);
    check(isequal(Ib.badChannels.channels, 12) && isequal(Yb.CSD, Yb2.CSD) && isequal(c2.bad(:).', 12) && ~any(w12(:)) ...
        && any(Ib.CSD.points.channel == 12) && ~isequal(Yb0.CSD, Yb.CSD) && ~isempty(Yb.LFP), ...
        ['a bad channel''s potentials never enter the CSD: its W column is zero, so the broken site''s data change ' ...
         'nothing (the clean recording gives the same CSD); its site is still a point']);
    [Ye, ~, Ie, errE] = dsD.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sp, badChannels=12);
    check(strcmp(errorId(@() dsD.deriveSignals(dataTypeOut="CSD", csd=sp, badChannels=12)), 'csdEstimator:BadChannel') ...
        && isa(errE, 'MException') && strcmp(errE.identifier, 'csdEstimator:BadChannel') && ~isempty(Ye.LFP) ...
        && isempty(Ye.CSD) && ~isfield(Ie, 'CSD'), ...
        ['the standard iCSD with a bad channel: csdEstimator:BadChannel; asked for a fourth output, deriveSignals ' ...
         'returns it there and the other signals as usual']);
    % a permuted channel map on two shanks: each point's channel, depth, shank and label from the
    % probe, and a known profile (quadratic in depth: a constant CSD) recovered
    rng(11);
    perm = randperm(nChan);                       % site s holds recording channel perm(s)
    pP = probe; pP.chanMap = perm - 1;
    probePerm = fullfile(root, 'probe16perm.json');
    writeJsonFile(probePerm, pP);
    A3 = 1e4 * sin(2*pi*3*t);                     % uV/mm^2: phi = A3 * (y/1000)^2 on each shank
    Xs = common + A3 .* (probe.yc / 1000).^2 + perShank * probe.kcoords;   % per site
    Xperm = zeros(size(Xs));
    Xperm(:, perm) = Xs;                          % channel perm(s) records site s
    dsPm = EphysDataset(writeRecording(root, "permuted", Xperm, Fs), ProbeFile=probePerm);
    dsSt = EphysDataset(writeRecording(root, "sited", Xs, Fs), ProbeFile=probeFile);
    [Yq, ~, Iq] = dsPm.deriveSignals(dataTypeOut="CSD", csd=sp);
    [Ys, ~, Is] = dsSt.deriveSignals(dataTypeOut="CSD", csd=sp);
    Pq = Iq.CSD.points; Ps = Is.CSD.points;
    site = Ps.channel(:);                         % the identity map: channel = site
    check(isequal(Yq.CSD, Ys.CSD) && isequal(Pq.channel(:), reshape(perm(site), [], 1)) ...
        && isequal(Pq.depth_mm, Ps.depth_mm) && isequal(Pq.shank(:), reshape(probe.kcoords(site), [], 1)) ...
        && isequal(Pq.y_um(:), reshape(probe.yc(site), [], 1)) ...
        && isequal(string(Iq.CSD.labels(:)), "ch" + reshape(perm(site), [], 1)), ...
        ['a permuted channel map: each point is at its channel''s site (channel, depth, shank, y, label), and the CSD ' ...
         'is that of the same potentials on the identity map']);
    rows = (200:size(Yq.CSD, 1) - 200).';
    aRow = 1e4 * sin(2*pi*3*(rows - 1) / 1000);
    want = -Iq.CSD.options.Cond * 2 * aRow * 1e-3;   % -sigma * d2phi/dz2, uV/mm^2 x S/m -> uA/mm^3
    inner = false(size(Pq.channel));
    for cc = reshape(Iq.CSD.columns, 1, [])
        inner(cc.points(3:end-2)) = true;         % away from the ends (Vaknin, the 3-point smoothing)
    end
    errQ = max(abs(double(Yq.CSD(rows, inner)) - want), [], 'all') / max(abs(want));
    check(errQ < 0.02, sprintf('a known profile (quadratic in depth) gives its CSD, -sigma phi'''' (%.2g off)', errQ));
    % a site dropped from a column: the estimator's outcome, its error (if any) intact
    keepGap = setdiff(1:nChan, 4);
    chanG = chanT(keepGap, :);
    [idDirect, msgDirect] = errorOf(@() csdEstimator(chanG, csdOptions(sp)));
    [idRun, msgRun] = errorOf(@() dsC.deriveSignals(dataTypeOut="CSD", csd=sp, keepAmpChannels=keepGap));
    check(strcmp(idRun, idDirect) && strcmp(msgRun, msgDirect), sprintf(['a column with a gap (channel 4 dropped): ' ...
        'the run gives the estimator''s own outcome, its error message intact ("%s")'], msgDirect));
    % no probe; no column of 3 or more
    steps = zeros(0, 2); msgs = strings(0, 1);
    lastwarn('');
    ws = warning('off', 'EphysDataset:deriveSignals:NoCSD');
    [Yn, ~, In] = dsN.deriveSignals(dataTypeOut=["LFP" "CSD"], csd=sp, ProgressFcn=@logSteps);
    warning(ws);
    [wmsg, wid] = lastwarn();
    check(strcmp(wid, 'EphysDataset:deriveSignals:NoCSD') && contains(wmsg, "no probe") && isempty(Yn.CSD) ...
        && ~isfield(In, 'CSD') && ~isempty(Yn.LFP) && isequal(In.importOptions.dataTypeOut, ["LFP" "CSD"]) ...
        && ~any(startsWith(msgs, "CSD")) && msgs(end) == "Done" && steps(end, 1) == steps(end, 2), ...
        'no probe: NoCSD before the read, nothing derived for it, no info.CSD; the LFP as asked; the progress ends at its total');
    lastwarn('');
    ws = warning('off', 'EphysDataset:deriveSignals:NoCSD');
    [Yk, ~, Ik] = dsC.deriveSignals(dataTypeOut="CSD", csd=sp, keepAmpChannels=[1 2 9 10]);
    warning(ws);
    [wmsg, wid] = lastwarn();
    check(strcmp(wid, 'EphysDataset:deriveSignals:NoCSD') && contains(wmsg, "3 or more") && isempty(Yk.CSD) && ~isfield(Ik, 'CSD'), ...
        'two kept channels per shank: no column of 3, NoCSD, no CSD');
    check(strcmp(errorId(@() dsC.deriveSignals(dataTypeOut="CSD", csd=sp, memoryLimit=1e4)), 'EphysDataset:deriveSignals:Memory'), ...
        'the CSD alone is estimated in the memory check too');
    % kCSD (kCSD-python): only where it can run; R and lambda chosen on a sample
    [idK, msgK] = errorOf(@() dsC.deriveSignals(dataTypeOut="CSD", keepAmpChannels=1:8, ...
        csd=struct('Method', "kcsd", 'KSelect', "cv", 'KSampleN', 200)));
    if idK == "" || ~any(contains(lower(string(msgK)), ["kcsd" "python"]))
        check(idK == "", sprintf('kCSD, R and lambda cross-validated on a sample of the session, runs through the same path (%s)', msgK));
    else
        fprintf('  (kCSD skipped: %s)\n', msgK);
    end
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_DeriveSignals:Failures', '%d checks failed.', nFail);
end
end


function folder = writeRecording(root, name, X, Fs)
%writeRecording  A universal-binary recording: float32 microvolts, gain 1,
%   custom names ch1.., native names A-000...
folder = fullfile(root, name);
mkdir(folder);
fid = fopen(fullfile(folder, name + ".bin"), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
nCh = size(X, 2);
spec = struct('data_file', name + ".bin", 'dtype', "float32", 'n_chan', nCh, 'fs', Fs, ...
    'gain_to_uV', 1, 'offset', 0);
spec.channel_names = cellstr("ch" + (1:nCh));
spec.native_names = cellstr("A-" + compose("%03d", 0:nCh-1));
BinaryReader.writeDescriptor(folder, spec);
end


function f = sosOf(n, Wn)
%sosOf  A BUTTER bandpass as second-order sections, as deriveSignals designs it.
[z, p, k] = butter(n, Wn, 'bandpass');
[f.sos, f.g] = zp2sos(z, p, k);
end


function tf = sameIntervals(a, b)
tf = isequal(size(a), size(b)) && (isempty(a) || max(abs(a(:) - b(:))) < 1e-9);
end


function id = errorId(fcn)
id = '';
try
    fcn();
catch ME
    id = ME.identifier;
end
end


function [id, msg] = errorOf(fcn)
%errorOf  The identifier and message of FCN's error ("" for none).
id = "";
msg = "";
try
    fcn();
catch ME
    id = string(ME.identifier);
    msg = string(ME.message);
end
end
