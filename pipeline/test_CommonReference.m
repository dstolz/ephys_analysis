function test_CommonReference()
%test_CommonReference  Common average / median reference (EphysDataset.applyReference).
%   Builds a universal-binary recording (recording.json + float32 .bin) with
%   a large noise common to every channel, one broken (10x noisier) and one
%   dead (flat) channel, then checks:
%     1. Reference "none" reads the recording as stored
%     2. suggestReferenceExclude flags the broken and the dead channel
%        (Ludwig et al. 2009: noise floor outside 0.3-2x the median)
%     3. prepareReference takes the suggestion once, saves it in the
%        manifest, and never replaces a list set by hand
%     4. CAR / CMR subtract the mean / median of the good channels, sample
%        by sample (chunk and window reads agree), and remove the common noise
%     5. ExcludeChannels stay out of the reference too; too few channels warn,
%        none is an error
%     6. toBin records the reference in its info, its sidecar and the
%        manifest's processing block, which applyManifest restores; an
%        older record's weighted CAR still reads in words
%     7. the Reference config section carries and validates the settings;
%        a dataset still set to the removed weighted CAR ("wcar") stops
%        before anything is suggested, saying so
%     8. a few floating channels do not get every channel suggested, and a
%        suggestion that would leave too few channels is not applied
%     9. the common-mode detector still finds artifacts under a common
%        reference, and ExcludeChannels take no part in artifact detection
%    10. deriveSignals subtracts the reference (CAR / CMR over every good
%        channel, keepAmpChannels picked after it) from the signals
%        referenceSignals names only (not the LFP by default), erases the
%        artifact periods after it, and derives a referenced and an
%        unreferenced signal from one read exactly as each alone; toMat and
%        spikesToMat record the reference they applied
%    11. bad channels: found by the noise-floor rule on the first read
%        while ArtifactConfig.ExcludeBadChannels is on, whatever the
%        reference, saved in and restored from the manifest, and left out
%        of the reference, spike detection, the signals and the artifact
%        cache's fingerprint whatever ExcludeBadChannels says (the switch
%        is in that fingerprint too, as it always was)
%    12. artifact detection does not depend on the chunking (recording-wide
%        baselines, context beside each chunk, one stitch and pad over the
%        whole list); under a reference the unreferenced common-mode test also
%        finds a broad artifact the reference cancels; stitching and padding
%        by runs equal the sample-by-sample rule; a reference over one channel,
%        or beyond the data's columns, is refused (section 5)
%    13. the local reference (ArtifactConfig.LocalReference): each group's
%        reference channel, as recorded, from its channels, before the
%        common reference (CAR / CMR over the locally
%        referenced channels), in chunk and window reads and in
%        deriveSignals; a reference on its own shank zeroed and left out of
%        every step; the problems that stop a run (no map, a shank without
%        a reference, an excluded reference, another probe); the manifest
%        round trip; the records and texts; configHash and the artifact
%        cache's fingerprint unchanged while it is off, and configHash
%        unchanged by the adaptive weighted CAR's removal; a channel in no
%        group out of the common average; the unreferenced common-mode test
%        under the local reference alone
%    14. a probe's default local reference (Reference.LocalDefaultProbes /
%        LocalDefaultMaps, LocalAutoAssign): the map's text form, the
%        config's checks, configHash unchanged by it, the default moved
%        onto a dataset's channels (matched by probe file name, and by
%        hardware number when channels were disabled at acquisition),
%        assignLocalReferenceDefaults (a dry run, the manifest, a dataset's
%        own map kept, a reference the dataset did not record)
%   No Intan files or Python are needed (the derived signals need the Signal
%   Processing Toolbox).
%
%   Usage:  test_CommonReference

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));

root = fullfile(tempdir, sprintf('CommonRef_test_%s', char(datetime('now', 'Format', 'yyyyMMdd_HHmmssSSS'))));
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

% --- fixture ----------------------------------------------------------------
Fs = 20000;
nSamp = 4 * Fs;
nChan = 8;
t = (0:nSamp-1).' / Fs;
rng(11);
common = 200 * sin(2*pi*60*t) + 20 * randn(nSamp, 1);   % line noise + broadband common noise
indep = 5 * randn(nSamp, nChan);
indep(:, 3) = 50 * randn(nSamp, 1);                     % broken site: 10x the independent noise
X = common + indep;
X(:, 6) = 0;                                            % dead site: flat
X = double(single(X));                                  % what the float32 file holds

recDir = fullfile(root, 'refrec');
mkdir(recDir);
fid = fopen(fullfile(recDir, 'refrec.bin'), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
BinaryReader.writeDescriptor(recDir, struct('data_file', "refrec.bin", 'dtype', "float32", ...
    'n_chan', nChan, 'fs', Fs, 'gain_to_uV', 1, 'offset', 0));

ds = EphysDataset(recDir);
plan = ds.streamPlan();
readAll = @(varargin) cell2mat(arrayfun(@(c) ds.readChunkUV(c, varargin{:}), plan(:), 'UniformOutput', false));

fprintf('\n== 1. no reference ==\n');
check(ds.ArtifactConfig.Reference == "none" && ds.ReferenceExcludeSource == "", 'the default is no reference, no list');
R0 = readAll();
check(isequal(size(R0), [nSamp nChan]) && max(abs(R0(:) - X(:))) < 1e-9, 'Reference "none" reads the recording as stored');
check(~ds.prepareReference() && ds.ReferenceExcludeSource == "", 'prepareReference does nothing without a reference');

fprintf('\n== 2. suggested channels ==\n');
[bad, info] = ds.suggestReferenceExclude();
check(isequal(bad, [3 6]), sprintf('the broken and the dead channel are suggested (got [%s])', num2str(bad)));
good = setdiff(1:nChan, [3 6]);
check(info.ratio(3) > 2 && info.ratio(6) < 0.3 && all(info.ratio(good) > 0.3 & info.ratio(good) < 2), ...
    'ratios: broken above 2x, dead below 0.3x, the rest inside');
check(info.low == 0.3 && info.high == 2 && info.cutoffHz == 300 && contains(info.summary, "2 of 8"), ...
    'bounds and cut-off from the ArtifactConfig defaults; a one-line summary');
b2 = ds.suggestReferenceExclude(High=3);
check(isequal(b2, 6), 'a wider band keeps the broken channel in');
errId = '';
try
    ds.suggestReferenceExclude(Low=2, High=1);
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:suggestReferenceExclude:Bounds'), 'Low >= High is refused');

fprintf('\n== 3. prepareReference and the manifest ==\n');
acfg = ds.ArtifactConfig;
acfg.Reference = "car";
ds.ArtifactConfig = acfg;
check(ds.prepareReference() && isequal(ds.ReferenceExclude, [3 6]) && ds.ReferenceExcludeSource == "suggested", ...
    'the first referenced read takes the suggestion');
m = readJsonFile(ds.manifestFile());
check(isfield(m, 'reference_exclude') && strcmp(m.reference_exclude.channels, '3,6') ...
    && strcmp(m.reference_exclude.source, 'suggested'), 'the suggestion is saved in the manifest');
check(~ds.prepareReference(), 'a list once set is not suggested again');
ds2 = EphysDataset(recDir);
ds2.applyManifest();
check(isequal(ds2.ReferenceExclude, [3 6]) && ds2.ReferenceExcludeSource == "suggested", 'the manifest restores the list');
ds2.ArtifactConfig = acfg;
ds2.ReferenceExclude = 3;
ds2.ReferenceExcludeSource = "manual";
check(~ds2.prepareReference() && isequal(ds2.ReferenceExclude, 3), 'a list set by hand is kept');

fprintf('\n== 4. CAR and CMR ==\n');
check(isequal(ds.referenceChannels(), good), 'the reference is taken over the good channels');
Rc = readAll();
expCar = X - mean(X(:, good), 2);
check(max(abs(Rc(:) - expCar(:))) < 1e-9, 'CAR subtracts the mean of the good channels from every channel');
check(max(abs(Rc(:, 6) + mean(X(:, good), 2))) < 1e-9, 'a channel left out is still referenced');
check(all(std(Rc(:, good)) < 0.35 * std(X(:, good))), 'CAR removes the common noise from the good channels');
check(max(abs(readAll(Reference=false) - X), [], 'all') < 1e-9, 'Reference=false reads the recording as stored');
if ds.supportsRandomAccess()
    W = ds.readWindowUV(1000, 500);
    check(max(abs(W - Rc(1001:1500, :)), [], 'all') < 1e-9, 'a window read is referenced like the chunk (sample by sample)');
end
acfg.Reference = "cmr";
ds.ArtifactConfig = acfg;
Rm = readAll();
expCmr = X - median(X(:, good), 2);
check(max(abs(Rm(:) - expCmr(:))) < 1e-9, 'CMR subtracts the median of the good channels');

fprintf('\n== 5. exclusions and channel counts ==\n');
ds.ExcludeChannels = 1;
check(isequal(ds.referenceChannels(), [2 4 5 7 8]), 'channels excluded from sorting stay out of the reference too');
[~, infoX] = ds.suggestReferenceExclude();
check(isnan(infoX.sigma(1)) && isequal(infoX.excluded, 1) && isequal(infoX.bad, [3 6]), ...
    'an excluded channel is neither counted in the mean nor suggested');
ds.ExcludeChannels = [1 2];
lastwarn('');
ws = warning('off', 'EphysDataset:prepareReference:FewChannels');
ds.prepareReference();
warning(ws);
[~, wid] = lastwarn();
check(strcmp(wid, 'EphysDataset:prepareReference:FewChannels'), 'a reference over fewer than 5 channels warns');
ds.ExcludeChannels = [1 2 4 5 7 8];
errId = '';
try
    ds.readChunkUV(plan(1));
catch ME
    errId = ME.identifier;
end
check(strcmp(errId, 'EphysDataset:applyReference:NoChannels'), 'a reference over no channel is an error');
ds.ExcludeChannels = [1 2 4 5 7];       % channel 8 alone is left (3 and 6 are out of the reference)
check(strcmp(errorId(@() ds.prepareReference()), 'EphysDataset:applyReference:TooFewChannels') ...
    && strcmp(errorId(@() ds.readChunkUV(plan(1))), 'EphysDataset:applyReference:TooFewChannels'), ...
    'a reference over one channel is an error (it would be zeros, and mirror that channel onto the rest)');
ds.ExcludeChannels = [1 2 4 5];         % two channels: allowed, with the warning
ws = warning('off', 'EphysDataset:prepareReference:FewChannels');
ds.prepareReference();
Rtwo = ds.readChunkUV(plan(1));
warning(ws);
check(isequal(ds.referenceChannels(), [7 8]) && max(abs(Rtwo(:, 7) + Rtwo(:, 8))) < 1e-9, ...
    'over two channels the reference works (the two mirror each other)');
ds.ExcludeChannels = double.empty(1, 0);
check(strcmp(errorId(@() ds.referenceTrace(X(:, 1:6))), 'EphysDataset:applyReference:BadChannels'), ...
    'a reference channel beyond the columns of X is an error, not dropped from the average');
check(isequal(ds.referenceChannels(Exclude=[1 8]), [2 4 5 7]) ...
    && max(abs(ds.referenceTrace(X, Exclude=[1 8]) - median(X(:, [2 4 5 7]), 2))) < 1e-9, ...   % CMR here
    'referenceChannels / referenceTrace take Exclude: more channels left out of the average');

fprintf('\n== 6. toBin ==\n');
acfg.Reference = "car";
ds.ArtifactConfig = acfg;
ds.OutputDir = fullfile(root, 'out');
binInfo = ds.toBin();
check(strcmp(binInfo.reference.mode, 'car') && isequal(binInfo.reference.channels, good), 'toBin reports the reference');
side = readJsonFile(binInfo.metaFile);
check(isfield(side, 'reference') && strcmp(side.reference.mode, 'car') ...
    && isequal(side.reference.channels(:).', good), 'the .bin sidecar records the reference');
fid = fopen(binInfo.filename, 'r', 'ieee-le');
B = fread(fid, [nChan Inf], 'int16').';
fclose(fid);
check(max(abs(B(:) - round(expCar(:) * binInfo.scale))) <= 1, 'the .bin holds the common-average-referenced signal');
pb = ds.Processing.bin;
check(isstruct(pb) && pb.reference.mode == "car" && pb.reference.channels == "1-2,4-5,7-8" && pb.filter == "none" ...
    && pb.file == string(binInfo.filename) && pb.run_id == "" && pb.artifacts.erased_s == 0 ...
    && pb.options.Dtype == "int16" && pb.options.Filter == false && pb.options.Scale == binInfo.scale ...
    && pb.options.ArtifactFill == "noise" && ~isfield(pb.options, 'Provenance'), ...
    'toBin records how the .bin was made (Processing.bin): every option as resolved, the CAR, its channels, nothing erased');
ds.writeManifest();
m = readJsonFile(ds.manifestFile());
check(isfield(m, 'processing') && strcmp(m.processing.bin.reference.mode, 'car') && m.processing.bin.exists ...
    && strcmp(m.processing.bin.options.ArtifactRmsWindowMs, 'NaN') && m.processing.bin.options.ArtifactThreshold == 9 ...
    && isempty(m.processing.signals) && isempty(m.processing.spikes), ...
    'the manifest''s processing block carries it ("NaN" for an automatic setting); outputs not written are null');
ds3 = EphysDataset(recDir);
ds3.applyManifest();
check(isstruct(ds3.Processing.bin) && string(ds3.Processing.bin.reference.mode) == "car" ...
    && ~isfield(ds3.Processing.bin, 'exists') && isempty(ds3.Processing.spikes), 'applyManifest restores the records');
rr = EphysDataset.referenceRecord(struct('mode', 'cmr', 'channels', [1 2 3 5], 'signals', "SPIKE"));
check(rr.mode == "cmr" && rr.channels == "1-3,5" && isequal(rr.signals, {'SPIKE'}) ...
    && isequal(string(fieldnames(rr)).', ["mode" "channels" "signals"]), ...
    'referenceRecord: a compact channel list, the signals as a list');
old = struct('mode', "wcar", 'channels', "1-3,5", 'wcar', struct('Order', 2, 'Q', 12.5, 'QAuto', true));
check(ManifestText.reference(old) == "weighted CAR over channels 1-3,5 (Order 2, Q 12.5 µV², automatic)", ...
    'a record made before the adaptive weighted CAR was removed still reads in words');

fprintf('\n== 7. config ==\n');
r = EphysPipelineConfig.defaults("Reference");
a = EphysPipelineConfig.defaults("Artifacts");
check(isequal(string(fieldnames(r)).', ["Mode" "BadLow" "BadHigh" ...
    "Local" "LocalAutoAssign" "LocalDefaultProbes" "LocalDefaultMaps"]) ...
    && r.Mode == "none" && r.BadLow == 0.3 && r.BadHigh == 2 ...
    && r.Local == false ...
    && ~any(isfield(a, {'Reference', 'ReferenceBadLow', 'ReferenceBadHigh'})), ...
    'the Reference section holds the reference (defaults none, 0.3, 2); the Artifacts section does not');
r.Mode = "cmr"; r.BadLow = 0.2; r.BadHigh = 3;
c = EphysPipelineConfig.artifactConfig(a, r);
check(c.Reference == "cmr" && c.ReferenceBadLow == 0.2 && c.ReferenceBadHigh == 3 && ~c.Enabled ...
    && ~c.LocalReference, ...
    'artifactConfig carries the Reference section into the dataset''s ArtifactConfig');
r.Local = true;
check(EphysPipelineConfig.artifactConfig(a, r).LocalReference, 'Reference.Local becomes ArtifactConfig.LocalReference');
r.Local = false;
cfg = EphysPipelineConfig();
cfg.Project.Root = root;
cfg.Reference.Mode = "average";
iss = cfg.validate();
check(any(iss.Step == "reference" & iss.Field == "Mode" & iss.Severity == "error") && ~cfg.Artifacts.Enabled, ...
    'an unknown Reference.Mode is an error, with every step off');
dsW = EphysDataset(recDir);   % a dataset still set to the removed weighted CAR
dsW.OutputDir = fullfile(root, 'wcarout');
setArtifactRef(dsW, "wcar", false);
try
    dsW.prepareReference();
    meW = [];
catch meW
end
check(~isempty(meW) && strcmp(meW.identifier, 'EphysDataset:applyReference:BadMode') && contains(meW.message, "removed") ...
    && dsW.ReferenceExcludeSource == "" && isempty(dsW.ReferenceExclude) ...
    && strcmp(errorId(@() dsW.readWindowUV(0, 10)), 'EphysDataset:applyReference:BadMode'), ...
    'Reference "wcar" (the removed weighted CAR) stops before anything is suggested or written, saying it was removed');
cfg.Reference.Mode = "car";
cfg.Reference.BadLow = 2;
iss = cfg.validate();
check(any(iss.Step == "reference" & iss.Field == "BadLow" & iss.Severity == "error"), 'BadLow >= BadHigh is an error');
cfg.Reference.BadLow = 0.3;
iss = cfg.validate();
check(~any(iss.Step == "reference") && ~any(iss.Step == "artifacts" & iss.Severity == "error"), 'a valid reference passes');
% A microvolt threshold that is really a robust-SD multiplier flags everything.
cfg.Artifacts.Enabled = true;
cfg.Artifacts.Method = "microvolts";
cfg.Artifacts.Threshold = 9;
iss = cfg.validate();
check(any(iss.Step == "artifacts" & iss.Field == "Threshold" & iss.Severity == "warning") ...
    && ~any(iss.Step == "artifacts" & iss.Severity == "error"), 'a 9 uV microvolts threshold warns');
cfg.Artifacts.Method = "commonmode";
iss = cfg.validate();
check(any(iss.Step == "artifacts" & iss.Field == "Threshold" & iss.Severity == "warning"), ...
    'so does a 9 uV common-mode threshold');
cfg.Artifacts.Threshold = 1500;
iss1 = cfg.validate();
cfg.Artifacts.Method = "rms";
cfg.Artifacts.Threshold = 9;
iss2 = cfg.validate();
check(~any(iss1.Field == "Threshold") && ~any(iss2.Field == "Threshold"), ...
    'a 1500 uV common-mode threshold and a 9 SD rms threshold do not');

fprintf('\n== 8. floating channels and the suggestion ==\n');
% 13 good channels at 8 uV and 3 floating ones at 200 uV: the mean noise
% (~44 uV) would put every good channel below 0.3x; the median does not.
rng(12);
Xf = 8 * randn(2 * Fs, 16);
Xf(:, [4 9 15]) = 200 * randn(2 * Fs, 3);
dsF = EphysDataset(writeRecording(root, 'floatrec', Xf, Fs));
[badF, infoF] = dsF.suggestReferenceExclude();
check(isequal(badF, [4 9 15]) && abs(infoF.medianSigma - 8) < 0.5, ...
    sprintf('only the floating channels are suggested (got [%s])', num2str(badF)));
dsF.ArtifactConfig.Reference = "car";
dsF.prepareReference();
check(isequal(dsF.referenceChannels(), setdiff(1:16, [4 9 15])), 'the reference is taken over the 13 good channels');
% Six channels whose suggestion (the quietest and the loudest) would leave
% four: it is not applied, and not worked out again.
X6 = randn(2 * Fs, 6) .* [2 5 8 8 11 40];
ds6 = EphysDataset(writeRecording(root, 'sixrec', X6, Fs));
check(isequal(ds6.suggestReferenceExclude(), [1 6]), 'the six-channel fixture suggests channels 1 and 6');
ds6.ArtifactConfig.Reference = "car";
lastwarn('');
ws = warning('off', 'EphysDataset:prepareReference:SuggestionNotApplied');
ds6.prepareReference();
warning(ws);
[~, wid] = lastwarn();
check(strcmp(wid, 'EphysDataset:prepareReference:SuggestionNotApplied') && isempty(ds6.ReferenceExclude) ...
    && ds6.ReferenceExcludeSource == "suggested" && isequal(ds6.referenceChannels(), 1:6), ...
    'a suggestion leaving fewer than 5 channels warns and leaves no channel out');
check(~ds6.prepareReference(), 'and is not suggested again');

fprintf('\n== 9. artifact detection, reference and exclusions ==\n');
% Five 3 mV artifacts common to 16 channels with per-channel gains 0.6-1.4:
% under a common reference the referenced channels' mean is ~0, so the
% common-mode detector has to measure the recording as stored.
rng(13);
Xc = 8 * randn(3 * Fs, 16);
at = round([0.4 0.9 1.4 1.9 2.4] * Fs);
for s = at
    Xc(s:s+39, :) = Xc(s:s+39, :) + 3000 * (0.6 + 0.8 * (0:15) / 15);
end
dsC = EphysDataset(writeRecording(root, 'cmrec', Xc, Fs));
dsC.ReferenceExcludeSource = "manual";            % every channel in the reference
dsC.ArtifactConfig.Enabled = true;
dsC.ArtifactConfig.Method = "commonmode";
dsC.ArtifactConfig.Threshold = 1500;
flagged = @(iv) arrayfun(@(s) any(iv(:, 1) <= (s + 19) / Fs & iv(:, 2) > (s + 19) / Fs), at);
for ref = ["none" "car" "cmr"]
    dsC.ArtifactConfig.Reference = ref;
    ivC = dsC.artifactIntervals();
    smC = dsC.analyzeArtifacts();
    check(all(flagged(ivC)) && size(ivC, 1) == 5 && smC.nIntervals == 5, ...
        sprintf('reference "%s": the common-mode detector flags all 5 artifacts', ref));
end
pa = dsC.Processing.artifacts;
check(pa.detected == 5 && pa.options.Method == "commonmode" && pa.options.Threshold == 1500 ...
    && pa.reference.mode == "cmr" && ~isfield(pa, 'file') && ~isfield(pa.options, 'Fill'), ...
    'the detection is recorded (Processing.artifacts): its settings as run, the reference, what it found');
dsC.OutputDir = fullfile(root, 'cm_out');
iC = dsC.toBin(Blank=true, WriteMeta=false);       % reference "cmr" from the loop
check(iC.autoArtifact.nIntervals == 5 && iC.nAutoBlanked == smC.nBlanked, ...
    'toBin''s own common-mode detection flags them under the reference too');
% Ten pops on channels 1 and 2 only, both excluded from sorting: they satisfy
% MinChannels = 2 by themselves, but excluded channels take no part.
rng(14);
Xe = 8 * randn(3 * Fs, 16);
pops = round((0.2:0.25:2.45) * Fs);
for s = pops
    Xe(s:s+19, 1:2) = Xe(s:s+19, 1:2) + 2000;
end
dsE = EphysDataset(writeRecording(root, 'exrec', Xe, Fs));
dsE.ArtifactConfig.Enabled = true;                 % rms, 9 robust SDs, MinChannels 2
check(size(dsE.artifactIntervals(), 1) == numel(pops), 'the pops are flagged while channels 1-2 take part');
dsE.ExcludeChannels = [1 2];
smE = dsE.analyzeArtifacts();
check(isempty(dsE.artifactIntervals()) && smE.nBlanked == 0 && numel(smE.channelCounts) == 16 ...
    && all(smE.channelCounts(1:2) == 0), 'excluded channels flag nothing and count 0 in the summary');
smO = dsE.analyzeArtifacts(ChannelOrder=[2 5 1]);
check(numel(smO.channelCounts) == 3 && smO.channelCounts(1) == 0 && smO.channelCounts(3) == 0, ...
    'with a ChannelOrder the excluded channels are found by their recording number');
dsE.OutputDir = fullfile(root, 'ex_out');
iE = dsE.toBin(Blank=true, WriteMeta=false);
check(iE.nAutoBlanked == 0 && numel(iE.autoArtifact.channelCounts) == 16, ...
    'toBin''s own detection leaves the excluded channels out too');
dsE.ArtifactConfig.Reference = "car";
dsE.ReferenceExcludeSource = "manual";
check(isempty(dsE.artifactIntervals()), 'also under a common reference');

fprintf('\n== 10. the derived signals that take the reference ==\n');
if license('test', 'Signal_Toolbox')
    dsS = EphysDataset(writeRecording(root, 'sigref', X, Fs));
    aS = dsS.ArtifactConfig; aS.Reference = "car"; dsS.ArtifactConfig = aS;
    dsS.ReferenceExclude = [3 6]; dsS.ReferenceExcludeSource = "manual";
    lfp = {'dataTypeOut', "LFP", 'LFP_Fs', Fs};   % at the recording rate, unfiltered: the amplifier data itself
    xs = single(X);
    near = @(A, B) max(abs(double(A(:)) - double(B(:)))) < 1e-2;   % single precision, ~200 uV signals
    [Yd, ~, Id] = dsS.deriveSignals(lfp{:});
    check(isequal(Yd.LFP, xs) && Id.reference.mode == "none" && isempty(Id.reference.signals) ...
        && Id.LFP.reference == "none", ...
        'by default the LFP is taken as recorded (referenceSignals: MUA and SPIKE)');
    refLFP = {'referenceSignals', "LFP"};
    [Yr, ~, Ir] = dsS.deriveSignals(lfp{:}, refLFP{:});
    carS = xs - mean(xs(:, good), 2);
    check(near(Yr.LFP, carS) && Ir.reference.mode == "car" && isequal(Ir.reference.channels, good) ...
        && Ir.reference.signals == "LFP" && Ir.LFP.reference == "car", ...
        'CAR on the LFP: the recording minus the mean of the good channels; info.reference and info.LFP say so');
    [Yk, ~, Ik] = dsS.deriveSignals(lfp{:}, refLFP{:}, keepAmpChannels=[6 2]);
    check(near(Yk.LFP, carS(:, [6 2])) && isequal(string(Ik.labels(:)).', ["ch6" "ch2"]), ...
        'keepAmpChannels picks from the referenced recording: the reference is still over every good channel');
    [Yn, ~, In] = dsS.deriveSignals(lfp{:}, referenceSignals=strings(1, 0));
    check(isequal(Yn.LFP, xs) && In.reference.mode == "none" && isempty(In.reference.channels), ...
        'referenceSignals=[]: the recording as stored');
    art = [1.0 1.02];
    [Ya, ~, ~] = dsS.deriveSignals(lfp{:}, refLFP{:}, artifactIntervals=art);
    rows = (round(art(1) * Fs) + 1):round(art(2) * Fs);
    w = round(1e-3 * Fs);
    lvB = mean(carS(rows(1)-2*w:rows(1)-1-w, :), 1);   % the 1 ms means 1 ms beyond the period (the guard of an unpadded detection)
    lvA = mean(carS(rows(end)+1+w:rows(end)+2*w, :), 1);
    fillRef = lvB + (lvA - lvB) .* ((1:numel(rows)).' / (numel(rows) + 1));
    check(near(Ya.LFP(rows, :), fillRef), 'the artifact periods are erased after the reference, between the referenced levels');
    % Mixed: the LFP as recorded and the SPIKE band referenced, from one read.
    % Each is exactly what it is derived alone, the artifact periods included:
    % the referenced pass erases them again, between the referenced levels.
    spk = {'SPIKE_Fs', Inf, 'artifactIntervals', art};
    [Ymx, ~, Imx] = dsS.deriveSignals('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, spk{:});
    [Ylo, ~, ~] = dsS.deriveSignals(lfp{:}, 'artifactIntervals', art);
    [Yso, ~, Iso] = dsS.deriveSignals('dataTypeOut', "SPIKE", spk{:});
    check(isequal(Ymx.LFP, Ylo.LFP) && isequal(Ymx.SPIKE, Yso.SPIKE) && Iso.SPIKE.reference == "car" ...
        && Imx.reference.signals == "SPIKE" && Imx.LFP.reference == "none" && Imx.SPIKE.reference == "car", ...
        'LFP as recorded + SPIKE referenced in one call: each exactly as derived alone, periods erased in both');
    [Ymy, ~, Imy] = dsS.deriveSignals('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, spk{:}, refLFP{:});
    [Yr2, ~, ~] = dsS.deriveSignals(lfp{:}, refLFP{:}, 'artifactIntervals', art);
    [Ys2, ~, ~] = dsS.deriveSignals('dataTypeOut', "SPIKE", spk{:}, 'referenceSignals', strings(1, 0));
    check(isequal(Ymy.LFP, Yr2.LFP) && isequal(Ymy.SPIKE, Ys2.SPIKE) && Imy.SPIKE.reference == "none", ...
        'and the other way round: the SPIKE band as recorded (a copy) next to a referenced LFP');
    errId = '';
    try
        dsS.deriveSignals(lfp{:}, referenceSignals="AUX");
    catch ME
        errId = ME.identifier;
    end
    check(strcmp(errId, 'EphysDataset:deriveSignals:referenceSignals'), 'referenceSignals takes LFP / MUA / SPIKE only');
    ws = warning('off', 'EphysDataset:deriveSignals:BadChannelGeometry');
    [Yb2, ~, Ib2] = dsS.deriveSignals(lfp{:}, refLFP{:}, badChannels=2);   % column 2 listed bad: interpolated, no probe here
    warning(ws);
    good2 = setdiff(good, 2);
    carB = xs - mean(xs(:, good2), 2);
    check(isequal(Ib2.reference.channels, good2) && near(Yb2.LFP(:, [1 4 5 7 8]), carB(:, [1 4 5 7 8])), ...
        'a channel the Signals step lists bad is out of the reference too (the others: minus the mean without it)');
    tm = dsS.toMat(File=fullfile(root, 'sig_out', 'sigref_extract.mat'), ...
        SignalOptions=struct('dataTypeOut', ["LFP" "MUA"], 'LFP_Fs', 1000), Overwrite=true);
    ps = dsS.Processing.signals;
    check(ps.reference.mode == "car" && isequal(ps.reference.signals, {'MUA'}) && ps.reference.channels == "1-2,4-5,7-8" ...
        && ps.options.LFP_Fs == 1000 && isequal(ps.options.MUA_bpLoHi, [300 5000]) ...
        && isequal(ps.options.LFP_bpLoHi, {0, "Inf"}) && isequal(ps.types, {'LFP', 'MUA'}) ...
        && ps.options.MatVersion == "-v7.3" && isequal(string(ps.files), tm.file), ...
        'toMat records how the signals were made (Processing.signals): every option as run, the CAR and the signals it was subtracted from');
    sp = dsS.spikesToMat(File=fullfile(root, 'sig_out', 'sigref_spikes.mat'), Channels=1:2, ...
        DetectOptions=struct('ThresholdMethod', "mad", 'UseParallel', false));
    D = load(sp.file, 'detected');
    pk = dsS.Processing.spikes;
    check(D.detected.reference.mode == "car" && isequal(D.detected.reference.channels, good) ...
        && pk.reference.channels == "1-2,4-5,7-8" && pk.channels == "1-2" && pk.options.ThresholdMethod == "mad" ...
        && isequal(pk.options.ChannelOrder, [1 2]) && pk.options.Fs == Fs && isequal(pk.options.Band, [500 5000]) ...
        && pk.options.ArtifactMode == "erase" && isfinite(pk.threshold_input), ...
        'spikesToMat records the reference in the file (detected.reference) and every option it detected with (Processing.spikes)');
    aS.Reference = "cmr"; dsS.ArtifactConfig = aS;
    [Ym, ~, Im] = dsS.deriveSignals(lfp{:}, refLFP{:});
    check(near(Ym.LFP, xs - median(xs(:, good), 2)) && Im.reference.mode == "cmr", ...
        'CMR: minus the median of the good channels');
else
    fprintf('  (skipped: no Signal Processing Toolbox)\n');
end

fprintf('\n== 11. bad channels ==\n');
dsB = EphysDataset(writeRecording(root, 'badrec', X, Fs));
check(~dsB.prepareBadChannels() && isempty(dsB.excludedChannels()) && dsB.BadChannelsSource == "", ...
    'off by default: nothing is suggested or left out');
aB = dsB.ArtifactConfig;
aB.ExcludeBadChannels = true;
dsB.ArtifactConfig = aB;
check(dsB.prepareReference() == false && isequal(dsB.BadChannels, [3 6]) && dsB.BadChannelsSource == "suggested", ...
    'on: the first read suggests the broken and the dead channel, even without a reference');
[ex, bd] = dsB.excludedChannels();
check(isequal(ex, [3 6]) && isequal(bd, [3 6]), 'excludedChannels holds them');
m = readJsonFile(dsB.manifestFile());
check(isfield(m, 'bad_channels') && m.bad_channels.enabled && strcmp(m.bad_channels.channels, '3,6') ...
    && strcmp(m.bad_channels.source, 'suggested') && strcmp(m.bad_channels.excluded, '3,6') ...
    && m.bad_channels.low == 0.3 && m.bad_channels.high == 2, 'the manifest records them, the switch and the band');
dsB2 = EphysDataset(dsB.Folder);
dsB2.applyManifest();
check(isequal(dsB2.BadChannels, [3 6]) && dsB2.BadChannelsSource == "suggested", 'the manifest restores them');
dsB.ExcludeChannels = 1;
[ex, bd] = dsB.excludedChannels();
check(isequal(ex, [1 3 6]) && isequal(bd, [3 6]), 'with the Probe tab exclusions: both are left out');
aB.Reference = "car";
dsB.ArtifactConfig = aB;
dsB.prepareReference();
check(~any(ismember([1 3 6], dsB.referenceChannels())) && ~any(ismember([3 6], dsB.ReferenceExclude)), ...
    'the reference leaves them out, and its own suggestion neither counts nor suggests them');
sp = EphysPipelineConfig.defaults("Spikes");
sp.Channels = "all";
check(isequal(EphysPipelineConfig.spikeChannels(sp, dsB), [1 2 4 5 7 8]), 'spike detection skips them on "all"');
sp.Channels = "list"; sp.ChannelList = "1-4";
check(isequal(EphysPipelineConfig.spikeChannels(sp, dsB), [1 2 4]), '... and on a list');
sp.Channels = "excludeManifest";
check(isequal(EphysPipelineConfig.spikeChannels(sp, dsB), [2 4 5 7 8]), '... and with the manifest exclusions');
G = EphysPipelineConfig.defaults("Signals");
G.LFP = true;
so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=1, BadChannels=bd, NumChannels=nChan);
check(isequal(so.keepAmpChannels, [1 2 4 5 7 8]), 'Signals drops them whatever ExcludeHandling says ("none")');
G.ExcludeHandling = "interpolate";
so = EphysPipelineConfig.signalOptions(G, ExcludeChannels=[1 3], BadChannels=bd, NumChannels=nChan);
check(isequal(so.keepAmpChannels, [1 2 4 5 7 8]) && isequal(so.badChannels, 1), ...
    '... and does not interpolate a bad channel the Probe tab excludes too');
fpOn = EphysPipeline.artifactFingerprint(aB, dsB);
aOff = aB; aOff.ExcludeBadChannels = false;
dsB.ArtifactConfig = aOff;
[ex, bd] = dsB.excludedChannels();
check(isequal(ex, [1 3 6]) && isequal(bd, [3 6]) && fpOn ~= EphysPipeline.artifactFingerprint(aOff, dsB), ...
    ['off again: the bad channels found are still left out (as if not recorded); the box is a detector ' ...
     'setting the artifact cache''s fingerprint keeps, as it always did, so the cache is detected again']);
dsB.ArtifactConfig = aB;
dsB.BadChannels = 2;
dsB.BadChannelsSource = "manual";
check(~dsB.prepareBadChannels() && isequal(dsB.BadChannels, 2), 'a list set by hand is kept');
dsB.BadChannelsSource = "";
dsB.ExcludeChannels = [1 2 4];   % 3 and 6 bad would leave 3 channels
dsB.BadChannels = [];
lastwarn('');
warning('off', 'EphysDataset:prepareBadChannels:SuggestionNotApplied');
dsB.prepareBadChannels();
warning('on', 'EphysDataset:prepareBadChannels:SuggestionNotApplied');
[~, wid] = lastwarn();
check(isempty(dsB.BadChannels) && dsB.BadChannelsSource == "suggested" ...
    && strcmp(wid, 'EphysDataset:prepareBadChannels:SuggestionNotApplied'), ...
    'a suggestion that leaves too few channels is not applied');

fprintf('\n== 12. artifact detection does not depend on how the recording is cut ==\n');
% Four 5 ms pulses (the second straddles the 4.0 s chunk boundary), 0.96 s of
% stimulation noise that is 48% of the chunk (4, 6) -- its own median and MAD
% would be those of a mixture -- and a 20 ms, 70 uV burst after it.
rng(21);
Xk = 8 * randn(12 * Fs, 8);
pulses = [1.003 3.9985 7.4 9.1];
for s = pulses
    rr = round(s * Fs) + (1:100);
    Xk(rr, :) = Xk(rr, :) + 3000 * (0.6 + 0.8 * (0:7) / 7);
end
stim = round(4.1 * Fs):round(5.06 * Fs);
Xk(stim, :) = Xk(stim, :) + 25 * randn(numel(stim), 8);
burst = round(5.5 * Fs) + (1:400);
Xk(burst, :) = Xk(burst, :) + 70 * randn(numel(burst), 8);
dsK = EphysDataset(writeRecording(root, 'cutrec', Xk, Fs));
dsK.ArtifactConfig.Enabled = true;                 % rms, 9 robust SDs, MinChannels 2
dsK.ArtifactConfig.MergeGapMs = 2;
dsK.ArtifactConfig.PadMs = 3;
cuts = [2 * Fs, round(2.7 * Fs), round(1.3 * Fs)];
iv0 = dsK.artifactIntervals();
sm0 = dsK.analyzeArtifacts();
same = true; sameSm = true;
for c = cuts
    ivC = dsK.artifactIntervals(MaxChunkSamples=c);
    smC = dsK.analyzeArtifacts(MaxChunkSamples=c);
    same = same && isequal(size(ivC), size(iv0)) && max(abs(ivC - iv0), [], 'all') < 0.5 / Fs;
    sameSm = sameSm && isequal(smC.intervals, ivC) && smC.nBlanked == sm0.nBlanked && smC.nIntervals == sm0.nIntervals ...
        && isequal(smC.channelCounts, sm0.channelCounts) && smC.nSamples == sm0.nSamples;
end
inIv = @(a, b) any(iv0(:, 1) <= a & iv0(:, 2) >= b);
check(~isempty(iv0) && same, ...
    sprintf('artifactIntervals: the same %d periods whatever MaxChunkSamples is (one chunk, 2 s, 2.7 s and 1.3 s chunks)', size(iv0, 1)));
check(sameSm && isequal(sm0.intervals, iv0) && sm0.nBlanked == sum(round(diff(iv0, 1, 2) * Fs)), ...
    'analyzeArtifacts: the same summary and intervals (stitched and padded once) whatever the chunks');
check(nnz(iv0(:, 1) < 4.0035 & iv0(:, 2) > 3.9985) == 1 && inIv(3.9985, 4.0035) && inIv(1.003, 1.008) && inIv(7.4, 7.405), ...
    'a pulse across a chunk boundary is one period; the others are found');
check(inIv(4.1, 5.06) && inIv(5.5, 5.52), ...
    'the stimulation and the burst after it are found: the baselines are the recording''s, not the chunk''s that is half stimulation');
% The chunk's own baselines (the old behavior, detectArtifacts on the chunk) miss them.
Xc4 = Xk(4 * Fs + 1:6 * Fs, :);
[~, ivOwn] = dsK.detectArtifacts(Xc4, Method="rms", Threshold=9, MinChannels=2, Fs=Fs);
check(~any(ivOwn(:, 1) <= 1.5 + 0.005 & ivOwn(:, 2) >= 1.5 + 0.01), ...
    'for comparison, the chunk''s own baselines miss the burst');
dsK.ArtifactConfig.Filter = true;                  % 300 Hz high-pass, 4th order
ivF0 = dsK.artifactIntervals();
ivF1 = dsK.artifactIntervals(MaxChunkSamples=round(2.3 * Fs));
check(~isempty(ivF0) && isequal(size(ivF0), size(ivF1)) && max(abs(ivF0 - ivF1), [], 'all') < 0.5 / Fs, ...
    'on a filtered view too: the chunks are read with context, so the filter has no edge at their ends');
dsK.ArtifactConfig.Filter = false;
% detectArtifacts: stitching and padding by runs equal the sample-by-sample rule.
rng(8);
Xr = 8 * randn(40000, 3);
for s = sort(randi(39000, 1, 25))
    Xr(s + (0:randi(6)), randi(3)) = 100;
end
okRuns = true; nSeen = 0;
for gapMs = [0 1 3]
    for padMs = [0 0.5 4]
        [mk, ivR] = dsK.detectArtifacts(Xr, Method="microvolts", Threshold=50, MinChannels=1, Fs=Fs, ...
            MergeGapMs=gapMs, PadMs=padMs);
        [mkRef, ivRef] = naiveStitchPad(any(abs(Xr) > 50, 2), round(gapMs * 1e-3 * Fs), round(padMs * 1e-3 * Fs), Fs);
        okRuns = okRuns && isequal(mk, mkRef) && isequal(ivR, ivRef);
        nSeen = nSeen + size(ivR, 1);
    end
end
check(okRuns && nSeen > 0, ...
    'detectArtifacts: runs stitched and padded O(runs) equal the sample-by-sample rule (gap and pad, clipped at the ends)');
% Rows: a block with context scores only its own rows.
[mkR, ivRows] = dsK.detectArtifacts(Xr, Method="microvolts", Threshold=50, MinChannels=1, Fs=Fs, Rows=[10001 20000]);
[~, ivAll] = dsK.detectArtifacts(Xr, Method="microvolts", Threshold=50, MinChannels=1, Fs=Fs);
clip = [max(ivAll(:, 1), 10000 / Fs), min(ivAll(:, 2), 20000 / Fs)];
clip = clip(clip(:, 2) > clip(:, 1), :) - 10000 / Fs;
check(numel(mkR) == 10000 && isequal(size(ivRows), size(clip)) && max(abs(ivRows - clip), [], 'all') < 1e-9, ...
    'Rows: only those rows are scored and returned, the intervals counted from the first');

% A broad artifact the common reference cancels is still found for the signals derived without it.
rng(22);
Xm = 8 * randn(4 * Fs, 8);
Xm(2 * Fs + (1:2000), :) = Xm(2 * Fs + (1:2000), :) + 3000;   % the same on every channel
dsM = EphysDataset(writeRecording(root, 'commonart', Xm, Fs));
dsM.ReferenceExcludeSource = "manual";
dsM.ArtifactConfig.Enabled = true;
dsM.ArtifactConfig.Reference = "car";
ivNo = dsM.artifactIntervals(CommonModeUnreferenced=false);
ivYes = dsM.artifactIntervals();
smYes = dsM.analyzeArtifacts();
check(isempty(ivNo) && size(ivYes, 1) == 1 && abs(ivYes(1) - 2) < 1e-3 && abs(ivYes(2) - 2.1) < 1e-3 ...
    && isequal(smYes.intervals, ivYes), ...
    'under CAR the referenced signal has no artifact, but the unreferenced common-mode test finds it (the LFP is derived without the reference)');
check(dsM.Processing.artifacts.options.CommonModeUnreferenced && dsM.Processing.artifacts.options.CommonModeThreshold == 1500, ...
    'the detection record says the extra test ran');
% A direct call takes the two from the ArtifactConfig, like every other detection setting.
dsM.ArtifactConfig.CommonModeUnreferenced = false;
smOff = dsM.analyzeArtifacts();
check(isempty(dsM.artifactIntervals()) && smOff.nIntervals == 0 ...
    && ~dsM.Processing.artifacts.options.CommonModeUnreferenced, ...
    'ArtifactConfig.CommonModeUnreferenced=false: the detection and the preview leave the extra test out');
check(isequal(dsM.artifactIntervals(CommonModeUnreferenced=true), ivYes), 'the option overrides the config');
dsM.ArtifactConfig.CommonModeUnreferenced = true;
dsM.ArtifactConfig.CommonModeThreshold = 4000;
smHigh = dsM.analyzeArtifacts();
check(isempty(dsM.artifactIntervals()) && smHigh.nIntervals == 0 ...
    && dsM.Processing.artifacts.options.CommonModeThreshold == 4000, ...
    'ArtifactConfig.CommonModeThreshold above the artifact: not found, and recorded');
check(isequal(dsM.artifactIntervals(CommonModeThreshold=1500), ivYes), 'the threshold option overrides the config');
dsM.ArtifactConfig.CommonModeThreshold = 1500;
dsM.ArtifactConfig.Reference = "none";
check(size(dsM.artifactIntervals(), 1) == 1, 'with no reference the same artifact is found by the main test, once');

fprintf('\n== 13. local reference: a reference channel per shank ==\n');
% Two shanks of four sites (channels 1-4 and 5-8, kcoords 0 and 1), each with
% a large signal of its own that only a reference on that shank removes.
rng(15);
nL = 2 * Fs;
tl = (0:nL-1).' / Fs;
Xl = 5 * randn(nL, 8);
Xl(:, 1:4) = Xl(:, 1:4) + 300 * sin(2*pi*7*tl);
Xl(:, 5:8) = Xl(:, 5:8) + 300 * sin(2*pi*11*tl + 1);
Xl = double(single(Xl));
dsL = EphysDataset(writeRecording(root, 'localrec', Xl, Fs));
probeL = string(fullfile(root, 'local_probe.json'));
makeSyntheticProbe(8, SitesPerShank=4, File=probeL);
dsL.ProbeFile = probeL;
dsL.ReferenceExcludeSource = "manual";            % every channel in the common reference
planL = dsL.streamPlan();
readL = @() cell2mat(arrayfun(@(c) dsL.readChunkUV(c), planL(:), 'UniformOutput', false));
M2 = struct('reference', {2, 7}, 'channels', {1:4, 5:8});
check(~dsL.localReferenceOn() && isempty(dsL.LocalReferenceMap) && isempty(dsL.localReferenceZeroed()) ...
    && max(abs(readL() - Xl), [], 'all') < 1e-9, 'off by default: no map, nothing zeroed, the recording as stored');
dsL.LocalReferenceMap = M2;
check(max(abs(readL() - Xl), [], 'all') < 1e-9 && isempty(dsL.excludedChannels()), ...
    'a map while LocalReference is off changes nothing');

Mn = EphysDataset.normalizeLocalReferenceMap({struct('reference', 7, 'channels', "8,5-7"), ...
    struct('reference', 2, 'channels', [4 1 2 3 3])});
check(isequal([Mn.reference], [2 7]) && isequal(Mn(1).channels, 1:4) && isequal(Mn(2).channels, 5:8) ...
    && isequal(fieldnames(Mn), {'reference'; 'channels'}), ...
    'normalizeLocalReferenceMap: a list, channels as text or numbers, sorted, in one form');
ids = {errorId(@() EphysDataset.normalizeLocalReferenceMap(struct('reference', {1, 5}, 'channels', {1:4, 4:8}))), ...
    errorId(@() EphysDataset.normalizeLocalReferenceMap(struct('reference', {1, 1}, 'channels', {1:4, 5:8}))), ...
    errorId(@() EphysDataset.normalizeLocalReferenceMap(struct('reference', 0, 'channels', 1:4))), ...
    errorId(@() EphysDataset.normalizeLocalReferenceMap(struct('reference', 3, 'channels', [])))};
check(all(strcmp(ids, 'EphysDataset:LocalReference:Bad')), ...
    'refused: a channel in two groups, two groups with one reference, channel 0, a group without channels');

dsL.LocalReferenceMap = [];
setArtifactRef(dsL, "none", true);
check(strcmp(errorId(@() dsL.prepareReference()), 'EphysDataset:LocalReference:Problems') ...
    && strcmp(errorId(@() dsL.readChunkUV(planL(1))), 'EphysDataset:LocalReference:NotSet'), ...
    'on with no reference assigned: a run stops (prepareReference) and a read refuses');

dsL.LocalReferenceMap = M2;
L2 = Xl;
L2(:, 1:4) = Xl(:, 1:4) - Xl(:, 2);
L2(:, 5:8) = Xl(:, 5:8) - Xl(:, 7);
Yl = readL();
check(~dsL.prepareReference() && max(abs(Yl - L2), [], 'all') < 1e-9 && all(Yl(:, [2 7]) == 0, 'all') ...
    && max(std(Yl(:, [1 3 4 5 6 8]))) < 10, ...
    'one reference per shank: each shank minus its own reference, sample by sample; the shank''s signal is gone, the references are zeros');
[exL, badL] = dsL.excludedChannels();
check(isequal(dsL.localReferenceZeroed(), [2 7]) && isequal(exL, [2 7]) && isequal(badL, [2 7]) ...
    && isequal(dsL.referenceChannels(), [1 3 4 5 6 8]), ...
    'a reference on its own shank is left out of every step: excluded, a bad channel in force, out of the common reference');
check(max(abs(dsL.readWindowUV(1234, 500) - L2(1235:1734, :)), [], 'all') < 1e-9 ...
    && max(abs(dsL.readWindowUV(1234, 500, Reference=false) - Xl(1235:1734, :)), [], 'all') < 1e-9, ...
    'readWindowUV takes it too; Reference=false reads as recorded');
dsL.LocalReferenceMap = struct('reference', {5, 7}, 'channels', {1:4, 5:8});
Lx = Xl;
Lx(:, 1:4) = Xl(:, 1:4) - Xl(:, 5);
Lx(:, 5:8) = Xl(:, 5:8) - Xl(:, 7);
check(max(abs(readL() - Lx), [], 'all') < 1e-9 && isequal(dsL.localReferenceZeroed(), 7), ...
    'a reference on another shank is subtracted as recorded (not as its own shank leaves it) and is not zeroed');
dsL.LocalReferenceMap = M2;

chL = [1 3 4 5 6 8];
setArtifactRef(dsL, "car", true);
check(max(abs(readL() - (L2 - mean(L2(:, chL), 2))), [], 'all') < 1e-9, ...
    'local, then CAR: the common average is taken over the locally referenced channels, the zeros left out');
dsL.LocalReferenceMap = struct('reference', {2, 7}, 'channels', {1:4, 5:7});   % channel 8 in no group
L8 = L2;
L8(:, 8) = Xl(:, 8);
ch8 = [1 3 4 5 6];
check(isequal(dsL.referenceChannels(), ch8) && max(abs(readL() - (L8 - mean(L8(:, ch8), 2))), [], 'all') < 1e-9, ...
    'a channel in no group keeps the recording''s reference: out of the common average, still referenced');
dsL.LocalReferenceMap = M2;
setArtifactRef(dsL, "cmr", true);
check(max(abs(readL() - (L2 - median(L2(:, chL), 2))), [], 'all') < 1e-9, 'local, then CMR');
dsL.OutputDir = fullfile(root, 'localout');

setArtifactRef(dsL, "none", true);
dsL.LocalReferenceMap = struct('reference', 2, 'channels', 1:4);
pL = dsL.localReferenceProblems();
check(isscalar(pL) && contains(pL, "5-8 (shank 1)") && strcmp(errorId(@() dsL.prepareReference()), ...
    'EphysDataset:LocalReference:Problems'), 'a shank without a reference: named, with its channels, and a run stops');
dsL.LocalReferenceMap = M2;
dsL.ExcludeChannels = 7;
pL = dsL.localReferenceProblems();
check(isscalar(pL) && contains(pL, "Reference channel(s) 7 are excluded or bad"), 'an excluded reference is a problem');
dsL.ExcludeChannels = zeros(1, 0);
dsL.LocalReferenceProbe = string(fullfile(root, 'another_probe.json'));
pL = dsL.localReferenceProblems();
check(isscalar(pL) && contains(pL, "another_probe.json") && isempty(dsL.localReferenceProblems(Map=M2)), ...
    'a map drawn on another probe is a problem; a draft (Map=) is checked as drawn on the probe it is checked on');
dsL.LocalReferenceProbe = probeL;
check(isempty(dsL.localReferenceProblems()), 'its own probe, every shank with a reference: no problem');
pc = readJsonFile(probeL);
pc.connected = true(8, 1);
pc.connected(8) = false;
probeC = string(fullfile(root, 'local_probe_connected.json'));
writeJsonFile(probeC, pc);
check(isempty(dsL.localReferenceProblems(ProbeFile=probeC, Map=struct('reference', {2, 7}, 'channels', {1:4, 5:7}))), ...
    'a site that is not connected needs no reference');

% A large artifact that shank 1 shares: its own reference cancels it, so only
% the test of the recording as stored (CommonModeUnreferenced) finds it,
% with the local reference alone as under a common one.
Xa = Xl;
burst = round(0.8 * Fs) + (1:200);
Xa(burst, 1:4) = Xa(burst, 1:4) + 6000;
dsA = EphysDataset(writeRecording(root, 'localart', Xa, Fs));
dsA.ProbeFile = probeL;
dsA.LocalReferenceMap = M2;
dsA.LocalReferenceProbe = probeL;
dsA.ReferenceExcludeSource = "manual";
aA = dsA.ArtifactConfig;
aA.Reference = "none"; aA.LocalReference = true;
aA.Enabled = true; aA.Method = "rms"; aA.CommonModeUnreferenced = true;
dsA.ArtifactConfig = aA;
ivA = dsA.artifactIntervals();
aA.CommonModeUnreferenced = false;
dsA.ArtifactConfig = aA;
ivB = dsA.artifactIntervals();
tA = (burst(100) - 1) / Fs;
check(any(ivA(:, 1) <= tA & ivA(:, 2) > tA) && isempty(ivB), ...
    'the local reference alone: a shank-wide artifact it cancels is found by the test of the recording as stored, only');

dsL.writeManifest();
ml = readJsonFile(dsL.manifestFile());
check(isfield(ml, 'local_reference') && isequal(ml.local_reference.enabled, true) ...
    && numel(ml.local_reference.groups) == 2 && isequal(string({ml.local_reference.groups.channels}), ["1-4" "5-8"]) ...
    && isequal([ml.local_reference.groups.reference], [2 7]), ...
    'the manifest holds the map (compact channel lists), whether it is on, and the probe');
dsL2 = EphysDataset(dsL.Folder);
dsL2.applyManifest();
check(isequal(dsL2.LocalReferenceMap, dsL.LocalReferenceMap) && dsL2.LocalReferenceProbe == probeL, ...
    'applyManifest restores the map and its probe');

setArtifactRef(dsL, "car", true);
ri = dsL.referenceInfo();
rr = EphysDataset.referenceRecord(ri);
check(isequal(ri.local, dsL.LocalReferenceMap) && numel(rr.local) == 2 && rr.local{1}.reference == 2 ...
    && rr.local{2}.channels == "5-8" ...
    && ManifestText.reference(rr) == "local reference: 2 from 1-4; 7 from 5-8, then CAR over channels 1,3-6,8", ...
    'referenceInfo and its record carry the map; in words: local, then CAR');
setArtifactRef(dsL, "car", false);
check(~isfield(dsL.referenceInfo(), 'local') && ~isfield(EphysDataset.detectionSettings(dsL.ArtifactConfig), 'LocalReference') ...
    && isempty(dsL.excludedChannels()), 'off: no trace in the reference record, the detection settings or the exclusions');

cfgL = EphysPipelineConfig();
before = struct('Signals', cfgL.Signals, 'Reference', rmfield(cfgL.Reference, 'Local'), 'Artifacts', cfgL.Artifacts);
check(EphysPipeline.configHash(cfgL, "signals", dsL) == EphysPipeline.configHash(before, "signals", dsL), ...
    'configHash: a config with the local reference off hashes as one from before it existed (no output turns stale)');
% The Reference section as it was while the adaptive weighted CAR existed:
% its WCAR_* options, at their defaults, after BadHigh.
w = struct('WCAR_Order', 1, 'WCAR_Alpha1k', 1, 'WCAR_DriftPerSec', 1, 'WCAR_Q', NaN, ...
    'WCAR_HighpassHz', 0.5, 'WCAR_Estimate', "prior");
fR = fieldnames(cfgL.Reference);
vR = struct2cell(cfgL.Reference);
kR = find(strcmp(fR, 'BadHigh'));
withW = cell2struct([vR(1:kR); struct2cell(w); vR(kR+1:end)], [fR(1:kR); fieldnames(w); fR(kR+1:end)], 1);
oldShape = struct();
for sec = ["Signals" "Spikes" "Sorting" "Probe" "Artifacts" "ICA"]
    oldShape.(sec) = cfgL.(sec);
end
oldShape.Reference = withW;
same = true;
for st = ["signals" "sorting" "spikes"]
    same = same && EphysPipeline.configHash(cfgL, st, dsL) == EphysPipeline.configHash(oldShape, st, dsL);
end
oldShape.Reference.WCAR_Order = 2;
check(same && EphysPipeline.configHash(cfgL, "signals", dsL) ~= EphysPipeline.configHash(oldShape, "signals", dsL), ...
    ['configHash: a config hashes as it did while the weighted CAR''s options were in the Reference section ' ...
     '(at their defaults), so no output turns stale for its removal']);
cfgL.Reference.Local = true;
h1 = EphysPipeline.configHash(cfgL, "signals", dsL);
dsL.LocalReferenceMap = struct('reference', {5, 7}, 'channels', {1:4, 5:8});
h2 = EphysPipeline.configHash(cfgL, "signals", dsL);
dsL.LocalReferenceMap = M2;
check(h1 ~= EphysPipeline.configHash(before, "signals", dsL) && h1 ~= h2, ...
    'on: the hash holds the dataset''s map, so another map makes the outputs stale');
aOff = EphysPipelineConfig.artifactConfig(cfgL.Artifacts, setfield(cfgL.Reference, 'Local', false)); %#ok<SFLD>
aOn = aOff;
aOn.LocalReference = true;
fpOff = EphysPipeline.artifactFingerprint(aOff, dsL);
fpOn = EphysPipeline.artifactFingerprint(aOn, dsL);
dOff = jsondecode(char(fpOff));
check(~isfield(dOff(1).config, 'LocalReference') && fpOn ~= fpOff && contains(fpOn, '"local"'), ...
    'the artifact cache''s fingerprint: as before while off, the map in it while on');

if license('test', 'Signal_Toolbox')
    nearL = @(A, B) max(abs(double(A(:)) - double(B(:)))) < 1e-2;
    lfpL = {'dataTypeOut', "LFP", 'LFP_Fs', Fs};
    setArtifactRef(dsL, "none", true);
    [Yd, ~, Id] = dsL.deriveSignals(lfpL{:});
    check(isequal(Yd.LFP, single(Xl)) && Id.LFP.reference == "none", ...
        'deriveSignals: the LFP as recorded by default, local reference or not');
    [Yr, ~, Ir] = dsL.deriveSignals(lfpL{:}, referenceSignals="LFP");
    check(nearL(Yr.LFP, L2) && Ir.LFP.reference == "local" && Ir.reference.mode == "none" ...
        && isequal(Ir.reference.local, dsL.LocalReferenceMap), ...
        'referenceSignals LFP: each shank minus its reference; the file says "local"');
    setArtifactRef(dsL, "car", true);
    [Yc, ~, Ic] = dsL.deriveSignals(lfpL{:}, referenceSignals="LFP", keepAmpChannels=[6 1]);
    Lc = L2 - mean(L2(:, chL), 2);
    check(nearL(Yc.LFP, Lc(:, [6 1])) && Ic.LFP.reference == "local+car" && isequal(Ic.reference.channels, chL), ...
        'local, then CAR, over every channel before keepAmpChannels picks');
    [Ym, ~, Im] = dsL.deriveSignals('dataTypeOut', ["LFP" "SPIKE"], 'LFP_Fs', Fs, 'SPIKE_Fs', Inf);
    [Ys, ~, ~] = dsL.deriveSignals('dataTypeOut', "SPIKE", 'SPIKE_Fs', Inf);
    check(isequal(Ym.LFP, single(Xl)) && isequal(Ym.SPIKE, Ys.SPIKE) && Im.SPIKE.reference == "local+car" ...
        && Im.LFP.reference == "none", ...
        'the LFP as recorded and the SPIKE band referenced (local, then CAR) in one call: each as derived alone');
    check(strcmp(errorId(@() dsL.deriveSignals(lfpL{:}, referenceSignals="LFP", badChannels=7)), ...
        'EphysDataset:deriveSignals:LocalReferenceBad'), 'a reference the Signals step lists bad is refused');
end

fprintf('\n== 14. a probe''s default local reference ==\n');
txt = EphysDataset.localReferenceText(M2);
check(txt == "2: 1-4; 7: 5-8" && isequal(EphysDataset.parseLocalReferenceText(txt), M2) ...
    && isequal(EphysDataset.parseLocalReferenceText(" 7 : 8, 5-7 ;2:1 2 3 4; "), M2) ...
    && isempty(EphysDataset.parseLocalReferenceText("")) && EphysDataset.localReferenceText([]) == "", ...
    'localReferenceText / parseLocalReferenceText: one line, read back, spaces and order ignored, "" for none');
ids = {errorId(@() EphysDataset.parseLocalReferenceText("2 1-4")), ...
    errorId(@() EphysDataset.parseLocalReferenceText("2: x")), ...
    errorId(@() EphysDataset.parseLocalReferenceText("2: 1-4; 3: 4-8"))};
check(all(strcmp(ids, 'EphysDataset:LocalReference:Bad')), ...
    'refused: no colon, channels that are not numbers, a channel in two groups');

cfgD = EphysPipelineConfig();
check(~cfgD.Reference.LocalAutoAssign && isempty(cfgD.Reference.LocalDefaultProbes) && isempty(cfgD.Reference.LocalDefaultMaps), ...
    'off by default, and no probe has a default');
otherFolder = string(fullfile(root, 'elsewhere', 'local_probe.json'));   % the same name in another folder
cfgD.Reference.LocalDefaultProbes = otherFolder;
cfgD.Reference.LocalDefaultMaps = txt;
cfgD.Reference.LocalAutoAssign = true;
dsH0 = EphysDataset(writeRecording(root, 'localdef', Xl, Fs));
check(EphysPipeline.configHash(cfgD, "signals", dsH0) == EphysPipeline.configHash(EphysPipelineConfig(), "signals", dsH0), ...
    'configHash: the probes'' defaults and LocalAutoAssign leave the hash as it was (only a dataset''s own map counts)');
I = cfgD.validate(CheckPaths=false);
check(~any(I.Step == "reference"), 'a valid default passes validate');
bad = cfgD;
bad.Reference.LocalDefaultMaps = "2 1-4";
I1 = bad.validate(CheckPaths=false);
bad.Reference.LocalDefaultProbes = [otherFolder, otherFolder];
bad.Reference.LocalDefaultMaps = [txt, txt];
I2 = bad.validate(CheckPaths=false);
bad.Reference.LocalDefaultMaps = txt;
I3 = bad.validate(CheckPaths=false);
I4 = cfgD.validate(CheckPaths=true);
check(any(I1.Field == "LocalDefaultMaps" & I1.Severity == "error") ...
    && any(I2.Field == "LocalDefaultProbes" & I2.Severity == "error" & contains(I2.Message, "twice")) ...
    && any(I3.Field == "LocalDefaultMaps" & I3.Severity == "error" & contains(I3.Message, "one entry each")) ...
    && any(I4.Field == "LocalDefaultProbes" & I4.Severity == "warning" & contains(I4.Message, "not found")), ...
    'validate: a map that cannot be read, a probe given twice, lists of different lengths are errors; a missing probe file a warning');

dsH0.ProbeFile = probeL;
[Md, pfd, ~, hasD] = EphysPipeline.localReferenceDefault(dsH0, cfgD.Probe, cfgD.Reference);
check(hasD && isequal(Md, M2) && pfd == probeL, ...
    'localReferenceDefault: the default of the dataset''s probe, matched by file name, on its channels');
dsN = EphysDataset(writeRecording(root, 'localnone', Xl, Fs));
[Mn0, ~, whyN, hasN] = EphysPipeline.localReferenceDefault(dsN, cfgD.Probe, cfgD.Reference);
check(~hasN && isempty(Mn0) && whyN == "no probe", 'no probe: no default');

% Channel 6 (hardware 5) disabled at acquisition: the default lands on the rows recorded.
dsH = EphysDataset(writeRecording(root, 'localdef7', Xl(:, [1:5 7 8]), Fs, [0 1 2 3 4 6 7]));
dsH.ProbeFile = probeL;
Mh = EphysPipeline.localReferenceDefault(dsH, cfgD.Probe, cfgD.Reference);
check(isequal(Mh, struct('reference', {2, 6}, 'channels', {1:4, 5:7})), ...
    'a recording with a channel disabled at acquisition: the default matched by hardware number, on its rows');
% Reference 7 (hardware 6) not recorded.
dsR = EphysDataset(writeRecording(root, 'localdefnoref', Xl(:, [1:6 8]), Fs, [0 1 2 3 4 5 7]));
dsR.ProbeFile = probeL;
dsOwn = EphysDataset(writeRecording(root, 'localdefown', Xl, Fs));
dsOwn.ProbeFile = probeL;
own = struct('reference', {3, 8}, 'channels', {1:4, 5:8});
dsOwn.LocalReferenceMap = own;
dsAll = [dsH0, dsN, dsH, dsR, dsOwn];
Tdry = EphysPipeline.assignLocalReferenceDefaults(dsAll, cfgD.Probe, cfgD.Reference, DryRun=true);
check(isequal(Tdry.Dataset.', [dsH0.Name, dsH.Name, dsR.Name]) && all(Tdry.Status(1:2) == "would assign") ...
    && isempty(dsH0.LocalReferenceMap) && ~isfile(dsH0.manifestFile()), ...
    'a dry run: a row per dataset without a map whose probe has a default, nothing changed or written');
T = EphysPipeline.assignLocalReferenceDefaults(dsAll, cfgD.Probe, cfgD.Reference);
mH = EphysDataset.readManifest(dsH0.manifestFile());
check(isequal(T.Status(1:2).', ["assigned" "assigned"]) && all(T.Saved(1:2)) && T.Map(1) == txt ...
    && isequal(dsH0.LocalReferenceMap, M2) && dsH0.LocalReferenceProbe == probeL && isequal(dsH.LocalReferenceMap, Mh) ...
    && numel(mH.local_reference.groups) == 2, ...
    'assigned: the map and its probe on the dataset and in its manifest');
check(contains(T.Status(3), "did not record") && ~T.Saved(3) && isempty(dsR.LocalReferenceMap) ...
    && isequal(dsOwn.LocalReferenceMap, own) && isempty(dsN.LocalReferenceMap), ...
    'not given: a reference channel the dataset did not record (named); a dataset''s own map is kept; no probe, no row');
T2 = EphysPipeline.assignLocalReferenceDefaults(dsAll, cfgD.Probe, cfgD.Reference);
check(height(T2) == 1 && T2.Dataset == dsR.Name, 'a second pass: a dataset that has its map is left alone');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_CommonReference:Failures', '%d checks failed.', nFail);
end
end


function recDir = writeRecording(root, name, X, Fs, channelNumbers)
%writeRecording  A universal-binary recording (float32, microvolts) of X.
%   CHANNELNUMBERS (optional): the channels' 0-based hardware numbers, for a
%   recording with channels disabled at acquisition.
recDir = fullfile(root, name);
mkdir(recDir);
fid = fopen(fullfile(recDir, [name '.bin']), 'w', 'ieee-le');
fwrite(fid, single(X.'), 'single');
fclose(fid);
d = struct('data_file', string(name) + ".bin", 'dtype', "float32", ...
    'n_chan', size(X, 2), 'fs', Fs, 'gain_to_uV', 1, 'offset', 0);
if nargin > 4; d.channel_numbers = channelNumbers; end
BinaryReader.writeDescriptor(recDir, d);
end


function [m, iv] = naiveStitchPad(m, gap, pad, Fs)
%naiveStitchPad  The sample-by-sample rule detectArtifacts follows: fill the
%   clean gaps of at most GAP samples between flagged runs, then dilate by
%   PAD samples (clipped at the ends); the mask and its half-open intervals.
m = m(:);
if gap > 0
    d = diff([0; m; 0]);
    on = find(d == 1);
    off = find(d == -1) - 1;
    for k = 1:numel(on) - 1
        if on(k+1) - off(k) - 1 <= gap
            m(off(k)+1:on(k+1)-1) = true;
        end
    end
end
if pad > 0 && any(m)
    m = movsum(double(m), [pad pad]) > 0;
end
d = diff([0; m; 0]);
on = find(d == 1);
off = find(d == -1) - 1;
iv = zeros(0, 2);
if ~isempty(on)
    iv = [on - 1, off] ./ Fs;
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


function setArtifactRef(ds, mode, local)
%setArtifactRef  DS's common reference MODE and its local reference (on: LOCAL).
a = ds.ArtifactConfig;
a.Reference = mode;
a.LocalReference = local;
ds.ArtifactConfig = a;
end
