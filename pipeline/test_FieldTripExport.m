function test_FieldTripExport()
%test_FieldTripExport  Verification suite for the FieldTrip packaging.
%   Checks the shapes FieldTripExport builds against the FieldTrip datatype
%   conventions (raw: trial{1} [nChan x N], time = (k-1)/Fs, sampleinfo,
%   hdr; spike: label/timestamp in samples; event: 1-based sample, duration
%   in samples, on the recording's event clock at a derived rate; artifact:
%   [begsample endsample] on a raw structure). No FieldTrip installation is
%   needed; when FieldTrip is already on the path, ft_datatype_raw /
%   ft_datatype_spike are run too.
%
%   Usage:  test_FieldTripExport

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

fprintf('\n== 1. continuous structure on the recording clock ==\n');
N = 1000; nCh = 3; Fs = 1000; origFs = 30000;
X = single(reshape(1:N*nCh, N, nCh));
S = struct('events', struct('din0', [0.1 0.2; 0.5 0.55], 'din1', zeros(0, 2)));

data = FieldTripExport.continuous(X, Fs, Label=["a" "b" "c"], OrigFs=origFs);
check(iscell(data.trial) && isequal(size(data.trial{1}), [nCh N]) && isa(data.trial{1}, 'double') ...
    && isequal(data.trial{1}, double(X).'), 'trial{1} is [nChan x N] double = X transposed');
check(isequal(size(data.time{1}), [1 N]) && data.time{1}(1) == 0 && abs(data.time{1}(2) - 1/Fs) < 1e-12, ...
    'time{1} = (k-1)/Fs');
check(iscellstr(data.label) && isequal(size(data.label), [nCh 1]) && strcmp(data.label{2}, 'b'), ...
    'label is an nChan x 1 cellstr');
check(data.fsample == Fs && isequal(data.sampleinfo, [1 N]), 'fsample + sampleinfo');
h = data.hdr;
check(h.Fs == Fs && h.nChans == nCh && h.nSamples == N && h.nSamplesPre == 0 && h.nTrials == 1 ...
    && h.FirstTimeStamp == 0 && h.TimeStampPerSample == origFs / Fs, 'hdr fields');
check(isequal(h.chantype, repmat({'lfp'}, nCh, 1)) && isequal(h.chanunit, repmat({'uV'}, nCh, 1)), ...
    'hdr.chantype / chanunit');
dataS = FieldTripExport.continuous(X, Fs, Class="single");
check(isa(dataS.trial{1}, 'single'), 'Class="single" keeps the data single');

fprintf('\n== 2. events ==\n');
ev = FieldTripExport.event(S.events, Fs);
check(numel(ev) == 2 && strcmp(ev(1).type, 'din0') && ev(1).sample == 100 && ev(2).sample == 500, ...
    'one event per pulse, sample = round(t_on * Fs), 1-based');
check(ev(1).duration == 101 && ev(2).duration == 51 && ev(1).value == 1 && ev(1).offset == 0, ...
    'duration is the pulse length in samples (inclusive)');
evR = FieldTripExport.event(S.events, origFs);
check(evR(1).sample == 3000 && evR(1).duration == 3001, 'events at the recording rate');
evL = FieldTripExport.event(S.events, Fs, EventFs=origFs);
check(evL(1).sample == 101 && evL(2).sample == 501 && evL(1).duration == 101, ...
    'at a derived rate: row 3000 of 30 kHz (continuous 0.09997 s) is 1 kHz sample 101 (0.100 s)');
evX = FieldTripExport.event(struct('InTrial', [180001 240000] / 30000), 1000, EventFs=30000);
check(evX.sample == 6001 && evX.duration == 2001, ...
    'an onset at recording row 180001 (30 kHz) is LFP sample 6001 at 1 kHz (t = 6.000 s), not 6000');
ev0 = FieldTripExport.event(struct(), Fs);
check(isstruct(ev0) && isempty(ev0) && all(isfield(ev0, {'type', 'sample', 'value', 'offset', 'duration'})), ...
    'no lines -> empty event struct with the FieldTrip fields');
evU = FieldTripExport.event(struct('b', [0.9 1.0], 'a', [0.1 0.2]), Fs);
check(strcmp(evU(1).type, 'a') && strcmp(evU(2).type, 'b'), 'events are sorted by sample');
evT = FieldTripExport.event(struct('x', [0.2 0.21; 0.1 0.11], 'e', zeros(0, 2), 'y', [0.1 0.15; 0.3 0.31]), Fs);
check(isequal(size(evT), [1 4]) && isequal({evT.type}, {'x', 'y', 'x', 'y'}) && isequal([evT.sample], [100 100 200 300]) ...
    && isequal([evT.duration], [11 51 11 11]) && all([evT.value] == 1) && all([evT.offset] == 0), ...
    'several lines, built at once: a 1 x n array sorted by sample, a tie in the order of the lines, an empty line skipped');
evV = FieldTripExport.event(struct('a', [0.5 0.6]), Fs);
check(isequal(size(evV), [1 1]) && strcmp(evV.type, 'a') && evV.sample == 500, 'one pulse: a 1 x 1 struct');
nPulse = 20000;
tic;
evM = FieldTripExport.event(struct('p', [(1:nPulse).' / 100, (1:nPulse).' / 100 + 0.005]), Fs);
check(numel(evM) == nPulse && issorted([evM.sample]) && toc < 5, 'twenty thousand pulses: sorted, and not grown one at a time');

fprintf('\n== 3. artifact periods on a raw structure ==\n');
dl = FieldTripExport.continuous(zeros(7000, nCh), Fs);   % 7 s of LFP at 1 kHz
% [2 2.5) s is LFP rows 2001..2500 (t = 2.000 .. 2.499 s); [3.0101 3.0104) s is
% shorter than one 1 kHz sample and still marks the row it falls in (t = 3.010 s)
check(isequal(FieldTripExport.artifact([2 2.5; 3.0101 3.0104], dl), [2001 2500; 3011 3011]), ...
    'the periods as [begsample endsample] at the LFP rate, a sub-sample one included');
check(isequal(FieldTripExport.artifact([0 1e-3], struct('fsample', 30000, 'trial', {{zeros(1, 90)}}, ...
    'sampleinfo', [1 90])), [1 30]) && isempty(FieldTripExport.artifact(zeros(0, 2), dl)), ...
    'at the recording rate a period covers exactly its own samples; none gives []');

fprintf('\n== 4. general builders: continuous, epochs, trl ==\n');
dc = FieldTripExport.continuous(X, Fs, Positions=[0 0; 0 20; 0 40], ChanType="mua");
check(isequal(dc.trial{1}, double(X).') && isequal(dc.label, {'ch1'; 'ch2'; 'ch3'}) ...
    && isequal(dc.sampleinfo, [1 N]) && dc.hdr.TimeStampPerSample == 1 && strcmp(dc.hdr.chantype{1}, 'mua'), ...
    'continuous: [N x nChan] -> trial{1} [nChan x N], default labels, own clock');
check(isequal(dc.elec.elecpos(:, 1:2), [0 -20; 0 0; 0 20]) && isequal(dc.elec.chanpos, dc.elec.elecpos) ...
    && strcmp(dc.elec.unit, 'um') && isequal(dc.elec.label, dc.label), ...
    'continuous: Positions [x y] um -> elec, x and y centered on the probe');
[az, el] = cart2sph(dc.elec.chanpos(:, 1), dc.elec.chanpos(:, 2), dc.elec.chanpos(:, 3));
[px, py] = pol2cart(az, pi/2 - el);         % FieldTrip's default (polar) layout projection
check(max(abs([px py] / py(3) * 20 - [0 -20; 0 0; 0 20]), [], 'all') < 1e-9, ...
    'the polar projection of elec keeps the probe''s spacing');
dn = FieldTripExport.continuous(X, Fs, Positions=[0 0; NaN 20; 0 40]);
check(~isfield(dn, 'elec'), 'a position not known: no elec');
te = (-2:5).' / Fs;                         % 8 samples, 2 before the event
E = reshape(1:3*8*2, 3, 8, 2);              % 3 channels x 8 times x 2 epochs
de = FieldTripExport.epochs(E, te, Onsets=[0.1; 0.25], TrialInfo=[1 7; 2 9], Label=["a" "b" "c"]);
check(numel(de.trial) == 2 && isequal(de.trial{2}, E(:, :, 2)) && isequal(de.time{1}, te.') ...
    && abs(de.fsample - Fs) < 1e-9, 'epochs: a trial per epoch, time = t, rate from t');
check(isequal(de.sampleinfo, [99 106; 249 256]) && isequal(de.trialinfo, [1 7; 2 9]) ...
    && de.hdr.nSamplesPre == 2 && de.hdr.nTrials == 2, ...
    'epochs: an onset at 0.1 s is sample 101, so the epoch starts 2 samples before');
dc0 = FieldTripExport.epochs(E, te);
check(~isfield(dc0, 'sampleinfo') && ~isfield(dc0, 'trialinfo'), 'epochs: no onsets, no sampleinfo');
[T, keep] = FieldTripExport.trl([0.1; NaN; 0.0005; 0.998], [-0.002 0.005], Fs, Info=[1 1; 2 2; 1 3; 2 4], NSamples=N);
check(isequal(T, [99 106 -2 1 1]) && isequal(keep, [true; false; false; false]), ...
    'trl: [begsample endsample offset info], the same samples as epochs; NaN and off-signal trials dropped');
st = FieldTripExport.spikeTimes({[0.01; 0.02; 1], 0.03}, 30000, Label=["u1" "u2"], DurationSec=2);
check(isequal(st.timestamp{1}, [300 600 30000]) && isequal(st.timestamp{2}, 900) ...
    && isequal(st.label, {'u1', 'u2'}) && st.hdr.Fs == 30000 && st.hdr.nSamples == 60001, ...
    'spikeTimes: t s -> 0-based samples');
st0 = FieldTripExport.spikeTimes({[], 1}, 1000);
check(isequal(st0.label, {'unit1', 'unit2'}) && isempty(st0.timestamp{1}), 'spikeTimes: default labels, a silent unit');
sk = FieldTripExport.spikeTrials({[-0.1 0.2 0.05], 0.3}, {[1 1 3], 2}, [-0.5 1], ...
    Onsets=[10; 20; 30], Fs=1000, TrialInfo=[1 4; 2 5; 1 6], Label=["u1" "u2"]);
check(isequal(sk.time{1}, [-0.1 0.2 0.05]) && isequal(sk.trial{1}, [1 1 3]) && isequal(sk.trialtime, repmat([-0.5 1], 3, 1)) ...
    && isequal(sk.trialinfo, [1 4; 2 5; 1 6]), 'spikeTrials: time, trial, trialtime and trialinfo as given');
check(isequal(sk.timestamp{1}, [9900 10200 30050]) && isequal(sk.timestamp{2}, 20300) && sk.hdr.Fs == 1000, ...
    'spikeTrials: timestamp = the spike''s sample on the recording, (onset + t)*Fs');
sk1 = FieldTripExport.spikeTrials({[-0.1 0.2], []}, {[1 1], []}, [-0.5 1], Onsets=10, Fs=1000);
check(isequal(sk1.timestamp{1}, [9900 10200]) && isequal(size(sk1.timestamp{1}), size(sk1.time{1})) ...
    && isequal(size(sk1.timestamp{2}), [1 0]), 'spikeTrials: one trial, one timestamp per spike (a row, as time and trial)');
sk0 = FieldTripExport.spikeTrials({0.25}, {2}, [0 1]);
check(height(sk0.trialtime) == 2 && sk0.timestamp{1} == 250000 && sk0.hdr.Fs == 1e6, ...
    'spikeTrials: without onsets, trials up to the last one a spike is in, microsecond timestamps');
errId = '';
try FieldTripExport.spikeTrials({0.1}, {4}, [0 1], NTrials=3); catch e, errId = e.identifier; end
check(strcmp(errId, 'FieldTripExport:BadSpikeTrials'), 'spikeTrials: a spike outside the trials errors');

fprintf('\n== 5. validation ==\n');
hasFT = FieldTripExport.hasFieldTrip();
[ok, msg] = FieldTripExport.validate(data, "raw");
if hasFT
    check(ok && msg == "", 'ft_datatype_raw accepts the raw structure');
    [ok2, msg2] = FieldTripExport.validate(st, "spike");
    check(ok2 && msg2 == "", 'ft_datatype_spike accepts the spike structure');
    [ok3, msg3] = FieldTripExport.validate(sk, "spike");
    check(ok3 && msg3 == "", 'ft_datatype_spike accepts the spike trials');
else
    check(ok && contains(msg, "not on the path"), 'validate is a no-op without FieldTrip');
    fprintf('  (FieldTrip not on the path; datatype checks skipped)\n');
end

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_FieldTripExport:Failures', '%d checks failed.', nFail);
end
end
