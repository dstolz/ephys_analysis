function test_EphysAnalysisEpochs()
%test_EphysAnalysisEpochs  Verification suite for sources, event references and epochs.
%   Runs a small synthetic project (clean + late-start scenarios, trial
%   pairings approved with the scenario's cuts) through the pipeline and
%   checks loadAnalysisSource against the generator's truth (and, without a
%   manifest, the extract's rate and row count), then resolveEvents /
%   epochTable: trial-scope alignment to the first Stim of each trial, the
%   events on the continuous clock, "Trial" alignment to the trial onsets,
%   recording scope, grouping by Depth, response selection and filters,
%   intervals belonging to the trial that holds their edge (lines that span
%   trials, touching trials, both scopes alike), RespWindow onset -> offset
%   ("between") epochs, event sequences (Trial offset then the first poke
%   after it: gaps, n, lengths, notFollowedBy, alignStep, which after the
%   sequence, stop events and raster marks of sequences, the counts and
%   errors), eventLatency (a stop event's latency, Platform offset after
%   each Stim onset, its label and errors), selectUnits for sorted units (from the spikes file
%   and, cached, from the sorting folder) and detections, a spike in the
%   event's own sample at 0, epochSpikes (the raster's times, each
%   epoch's own window), the error identifiers and the fallback to
%   recording scope without behavior.
%
%   Usage:  test_EphysAnalysisEpochs

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'pipeline'));
addpath(repo);
addpath(genpath(fullfile(repo, 'vendor')));

root = fullfile(tempdir, sprintf('AnaEpochs_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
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

fprintf('\n== 0. fixture ==\n');
F = makeAnalysisFixture(root, Scenarios=["clean" "late-start"], NumTrials=12);
T1 = F.truth(1);
check(numel(F.outputs) == 2 && all(F.outputs(1).has("behavior") & F.outputs(1).has("spikes") & F.outputs(1).has("LFP")), ...
    'the pipeline wrote behavior, signals and spikes for the fixture');

fprintf('\n== 1. loadAnalysisSource ==\n');
src = loadAnalysisSource(F.outputs(1), Key=F.keys(1));
check(src.name == T1.name && src.key == F.keys(1) && abs(src.durationSec - T1.duration) < 1e-9 && src.fs == T1.Fs, ...
    'name, key, rate and duration come from the manifest');
ok = height(src.lines) == numel(T1.digInNames);
for ln = T1.digInNames
    r = src.lines.Line == ln;
    ok = ok && any(r) && src.lines.Count(r) == size(T1.events.(ln), 1) ...
        && isequal(round(src.events.(ln) * T1.Fs), round(T1.events.(ln) * T1.Fs));
end
check(ok, 'every digital line is there with the written intervals');
check(src.hasBehavior && src.hasTrials && src.nTrials == 12 && src.trialLine == "InTrial" && src.respField == "RespCode" ...
    && all(ismember(["Depth" "TrialType" "StimDelay" "RespCode"], src.paramNames)) && isstring(src.trials.PairingFlag) ...
    && ~any(ismember(["TrialOnset" "TrialEvents"], src.paramNames)) ...
    && isequal(src.paramNames, sortCaseless(src.paramNames)), ...
    'paired trials, the trial line, RespCode and every trial parameter (RespCode too, no pairing times), alphabetical');
check(src.signals.LFP && src.signals.MUA && src.signals.AUX && ~src.signals.SPIKE && src.signalFs.LFP == 1000 ...
    && src.signalFs.MUA == 2000 && numel(src.labels) == numel(T1.channelNames), 'signals, their rates and the channel labels');
check(src.hasUnits && src.hasDetected && isstruct(src.probe) && numel(src.probe.xc) == numel(T1.channelNames) ...
    && src.probeSource == "manifest", 'units from the sorting folder, detections from the spikes file and the probe map');
pf = src.probeFile;                               % a dataset sorted with the default probe: no probe file
movefile(pf, pf + ".off");
try
    sNo = loadAnalysisSource(F.outputs(1), Key=F.keys(1));
catch ME
    movefile(pf + ".off", pf);
    rethrow(ME);
end
movefile(pf + ".off", pf);
[~, mdP] = selectUnits(src, struct('source', "detected"));
[~, mdS] = selectUnits(sNo, struct('source', "detected"));
[~, muP] = selectUnits(src, struct('source', "units"));
[~, muS] = selectUnits(sNo, struct('source', "units"));
check(sNo.probeFile == "" && sNo.probeSource == "sorting" && isstruct(sNo.probe) && all(isfinite(mdS.y)) ...
    && isequal(mdS(:, ["shank" "x" "y"]), mdP(:, ["shank" "x" "y"])) && isequaln(muS, muP), ...
    'without a probe file the probe map is the sort''s: detections get the same sites, sorted units are unchanged');
[~, folderName] = fileparts(char(src.folder));    % the pipeline's outputs without the recording (as on a backup share)
outOnlyDir = fullfile(root, 'outputs_only', folderName);
copyfile(char(src.folder), outOnlyDir);
delete(fullfile(outOnlyDir, '*.rhd'));
dsOut = EphysDataset(outOnlyDir);
outOnly = dsOut.outputs();
srcOut = loadAnalysisSource(outOnly, Key=F.keys(1));
qOut = EphysAnalysisConfig.defaults("UnitSelection").quality;
qOut.enabled = true;
qOut.snrMin = 1;
[~, mq] = selectUnits(srcOut, struct('source', "units", 'classes', string.empty(1,0), 'quality', qOut));
check(~dsOut.hasRecording() && srcOut.hasUnits, 'the output folder alone is a dataset with no recording');
check(height(mq) >= 1 && all(ismember(["firingRate" "snr" "qualityPass"], mq.Properties.VariableNames)), ...
    'quality on a dataset with no recording: the length is the source''s (fs x durationSec), no error');
check(all(isnan(mq.snr)), 'and no SNR (the noise needs the recording)');
bare = fullfile(root, 'X-1');                     % an extract alone: no manifest, no behavior
mkdir(bare);
Y = struct('LFP', zeros(250, 2, 'single'));
info = struct('origFs', 20000, 'labels', {{'a'; 'b'}}, 'LFP', struct('Fs', 1000, 'nSamples', 250), ...
    'artifacts', struct('intervals', [0.1 0.12], 'fill', "line", 'nSamples', 400));
events = struct('Stim', [0.01 0.02]);
save(fullfile(bare, 'X-1_extract_LFP.mat'), 'Y', 'info', 'events');
sb = loadAnalysisSource(string(bare));
check(sb.fs == 20000 && sb.durationSec == 0.25 && sb.signalFs.LFP == 1000 && isequal(sb.events.Stim, [0.01 0.02]) && ~sb.hasBehavior, ...
    'without a manifest: fs is the extract''s origFs and durationSec its row count over the rate (info.LFP.nSamples / Fs)');
check(isequal(sb.artifacts, [0.1 0.12]) && isequal(src.artifacts, zeros(0, 2)), ...
    'artifacts: the periods the Signals step erased (info.artifacts), none for the fixture (detection off, no manual periods)');

% The pairing and the extract must describe the same digital lines: warn when they do not.
idMis = 'loadAnalysisSource:PairingMismatch';
ws = warning('error', idMis);
idOk = errorId(@() loadAnalysisSource(outOnly, Key=F.keys(1)));
warning(ws);
check(isempty(idOk), 'the pipeline''s own pairing and extract agree: no PairingMismatch warning');
mmDir = fullfile(root, 'mismatch', folderName);
copyfile(char(src.folder), mmDir);
delete(fullfile(mmDir, '*.rhd'));
outM = EphysDataset(mmDir).outputs();
bf = outM.BehaviorFile;
S0 = load(bf);
idsMis = strings(1, 3);
msgsMis = strings(1, 3);
for v = 1:3
    S = S0;
    switch v
        case 1, S.behavior.pairing.invertedLines = "InTrial";                 % polarity applied to the pairing only
        case 2, S.behavior.pairing.Fs = 2 * S.behavior.pairing.Fs;
        case 3, S.behavior.pairing.nSamples = 2 * S.behavior.pairing.nSamples;
    end
    S.pairing = S.behavior.pairing;
    save(bf, '-struct', 'S');
    ws = warning('error', idMis);
    try
        loadAnalysisSource(EphysDataset(mmDir).outputs(), Key=F.keys(1));
    catch ME
        idsMis(v) = string(ME.identifier);
        msgsMis(v) = string(ME.message);
    end
    warning(ws);
end
check(all(idsMis == idMis) && contains(msgsMis(1), "inverted lines") && contains(msgsMis(2), "sample rate") ...
    && contains(msgsMis(3), "length"), ...
    'a pairing made with other inverted lines, another rate or another length than the extract warns (PairingMismatch)');

% A behavior file made from another session than the dataset names now: its trials are kept, with a warning.
idOther = 'loadAnalysisSource:OtherSession';
save(bf, '-struct', 'S0');
ws = warning('error', idOther);
idSame = errorId(@() loadAnalysisSource(EphysDataset(mmDir).outputs(), Key=F.keys(1)));
warning(ws);
S = S0;
S.behavior.file = fullfile(root, 'sessions', 'Other_session.mat');
save(bf, '-struct', 'S');
ws = warning('error', idOther);
idDiff = errorId(@() loadAnalysisSource(EphysDataset(mmDir).outputs(), Key=F.keys(1)));
warning(ws);
ws = warning('off', idOther);
sOther = loadAnalysisSource(EphysDataset(mmDir).outputs(), Key=F.keys(1));
warning(ws);
check(isempty(idSame) && strcmp(idDiff, idOther) && sOther.hasTrials && sOther.nTrials == height(S0.behavior.trials), ...
    'a behavior file of another session than the dataset''s warns (OtherSession) and keeps its trials; the dataset''s own does not');

fprintf('\n== 2. trial scope: first Stim of each trial ==\n');
[E, G] = epochTable(src, eventRef(line="Stim", scope="trial"), Window=epochWindow(pre=-0.2, post=0.5));
firstStim = arrayfun(@(i) src.trials.TrialEvents(i).Stim(1, 1), (1:src.nTrials).');
check(height(E) == 12 && isequal(E.trial, (1:12).') && max(abs(E.t0 - firstStim)) == 0, ...
    'one epoch per trial at TrialEvents(i).Stim(1,1)');
check(max(abs(E.t0 - T1.events.Stim(:, 1))) < 1e-9 && all(E.complete) && all(abs(E.duration - 0.7) < 1e-12) ...
    && height(G) == 1 && G.label == "all" && G.n == 12, 'the onsets are the written Stim onsets; one group "all"');
U = E.Properties.UserData;
check(U.scope == "trial" && U.nEvents == 12 && U.nTrialsSelected == 12 && U.ref.line == "Stim", 'UserData records the alignment');
check(isequal(E.t0Continuous, (round(E.t0 * src.fs) - 1) / src.fs) && max(abs(E.t0Continuous - (E.t0 - 1 / src.fs))) < 1e-12, ...
    't0Continuous is each event''s sample on the continuous clock: (row-1)/Fs = t0 - 1/Fs');

fprintf('\n== 2a. epochs that touch an artifact period ==\n');
stim = {src, eventRef(line="Stim", scope="trial"), 'Window', epochWindow(pre=-0.2, post=0.5)};
E0 = epochTable(stim{:});
winStart = E0.tStart - (E0.t0 - E0.t0Continuous);    % each window's start on the continuous clock
sArt = src;
sArt.artifacts = [winStart(3) - 0.01, winStart(3) + 0.001; winStart(5) - 0.01, winStart(5)];
stimA = stim; stimA{1} = sArt;
[Ea, Ga] = epochTable(stimA{:});
check(height(Ea) == 11 && ~ismember(3, Ea.trial) && ismember(5, Ea.trial) && ~any(Ea.artifact) ...
    && Ea.Properties.UserData.nDroppedArtifact == 1 && Ga.n == 11, ...
    ['Artifacts="drop" (default): the epoch whose window touches a period is left out; ' ...
     'a period ending exactly at a window''s start (half-open) does not touch it']);
Eb = epochTable(stimA{:}, Baseline=[-0.3 0]);
check(height(Eb) == 10 && ~any(ismember([3 5], Eb.trial)) && Eb.Properties.UserData.nDroppedArtifact == 2, ...
    'Baseline reaching before the window: a period that touches only the baseline drops the epoch too');
Ek = epochTable(stimA{:}, Artifacts="keep");
check(height(Ek) == 12 && isequal(find(Ek.artifact), 3) && Ek.Properties.UserData.nDroppedArtifact == 0 ...
    && isequal(Ek.t0, E0.t0), 'Artifacts="keep": every epoch, the one that touches a period flagged');
Es = epochTable(stimA{:}, Selection=trialSelection(excludeArtifacts=false));
check(height(Es) == 12 && isequal(find(Es.artifact), 3) && Es.Properties.UserData.nDroppedArtifact == 0, ...
    'excludeArtifacts=false in the selection: every epoch kept, the one that touches a period flagged');
Em = epochTable(stimA{:}, Baseline=[-0.3 0], Selection=trialSelection(minArtifactSec=0.0105));
check(height(Em) == 11 && ~ismember(3, Em.trial) && ismember(5, Em.trial) && Em.Properties.UserData.nDroppedArtifact == 1, ...
    'minArtifactSec: the 10 ms period under the minimum no longer drops epoch 5; the 11 ms one still drops 3');
Em2 = epochTable(stimA{:}, Selection=trialSelection(minArtifactSec=0.02), Artifacts="keep");
check(height(Em2) == 12 && ~any(Em2.artifact), 'minArtifactSec above every period: no epoch is flagged');
check(strcmp(errorId(@() trialSelection(minArtifactSec=-1)), 'trialSelection:BadValue'), 'a negative minArtifactSec is refused');

fprintf('\n== 3. "Trial" = the trial onsets; recording scope ==\n');
E = epochTable(src, eventRef(line="Trial"), Window=epochWindow(pre=-0.5, post=1));
check(height(E) == 12 && max(abs(E.t0 - src.trials.TrialOnset)) == 0 && max(abs(E.t0 - T1.trials.Onset)) < 1e-9, ...
    '"Trial" aligns to TrialOnset (= the written trial onsets)');
E = epochTable(src, eventRef(line="Trial", edge="offset"));
check(max(abs(E.t0 - src.trials.TrialOffset)) == 0, '"Trial" offset aligns to TrialOffset');
E = epochTable(src, eventRef(line="Stim", scope="recording", which="all"), Window=epochWindow(pre=-0.1, post=0.3));
check(height(E) == size(T1.events.Stim, 1) && all(E.groupIndex == 1) && isequal(E.trial, (1:12).'), ...
    'recording scope: every Stim interval, each assigned its trial');
E = epochTable(src, eventRef(line="Stim", scope="recording", which="first"));
check(height(E) == 1, 'recording scope "first" is the first Stim of the recording');
E = epochTable(src, eventRef(line="Stim", scope="trial", offsetSec=0.25));
check(max(abs(E.t0 - (firstStim + 0.25))) < 1e-12 && max(abs(E.t0Continuous - (firstStim - 1 / src.fs + 0.25))) < 1e-12, ...
    'offsetSec shifts every event, on both clocks');

fprintf('\n== 4. selection and groups ==\n');
[trials, ~] = readEpsychSession(T1.behaviorFile);
[E, G] = epochTable(src, eventRef(line="Stim"), Selection=trialSelection(groupBy="Depth"));
u = unique(trials.Depth);
cnt = arrayfun(@(v) nnz(trials.Depth == v), u);
check(height(G) == numel(u) && isequal(G.Depth, u) && isequal(G.n, cnt) && isequal(G.nTrials, cnt) ...
    && all(startsWith(G.label, "Depth = ")) && isequal(E.Depth, trials.Depth) ...
    && isequal(E.groupIndex, arrayfun(@(v) find(u == v), trials.Depth)), ...
    sprintf('groupBy Depth: %d groups with the session''s counts, ascending', numel(u)));
Gd = selectTrialsGroups(src, trialSelection(groupBy="Depth", groupOrder="descending"));
check(isequal(Gd.Depth, flipud(u)), 'descending order reverses the groups');
check(size(G.color, 2) == 3 && (numel(u) <= 2 || ~isequal(G.color(1, :), G.color(end, :))), 'each group has a color');
[mask, ~, gi] = selectTrials(src, trialSelection(response="Hit"));
check(isequal(mask, bitand(trials.RespCode, 1) > 0) && isequal(gi, double(mask)), 'response "Hit" keeps the trials with bit 1');
m1 = selectTrials(src, trialSelection(filter="Hit | Miss"));
m2 = selectTrials(src, trialSelection(response=["Hit" "Miss"]));
check(isequal(m1, m2) && isequal(m1, trials.TrialType == 0), 'filter "Hit | Miss" = response Hit or Miss = the non-catch trials');
m3 = selectTrials(src, trialSelection(filter="Depth >= 0.5 & ~FA"));
check(isequal(m3, trials.Depth >= 0.5 & bitand(trials.RespCode, 8) == 0), 'a filter mixing a parameter and a negated response word');
m4 = selectTrials(src, trialSelection(filter="Depth = 0.25", trials=[1 2 3]));
check(isequal(find(m4), find(trials.Depth(1:3) == 0.25)), 'a single "=" compares; trials limits to rows');
[E, G] = epochTable(src, eventRef(line="Stim", scope="recording", which="all"), Selection=trialSelection(groupBy="TrialType"));
check(height(E) == 12 && height(G) == numel(unique(trials.TrialType)) && isequal(E.TrialType, trials.TrialType), ...
    'recording scope with groups: each event takes its trial''s group');

fprintf('\n== 5. an interval belongs to the trial holding its edge; between windows ==\n');
rw = src.events.RespWindow;
ref = eventRef(line="RespWindow", edge="onset", which="first", scope="trial");
stop = eventRef(line="RespWindow", edge="offset", which="first", scope="trial");
E = epochTable(src, ref, Window=epochWindow(mode="between", pre=0, post=0, stop=stop));
check(height(E) == 12 && isequal(E.trial, (1:12).') && max(abs(E.t0 - rw(:, 1))) == 0 && max(abs(E.t1 - rw(:, 2))) == 0 ...
    && max(abs(E.duration - (rw(:, 2) - rw(:, 1)))) < 1e-12, 'RespWindow onset -> offset: each epoch spans its trial''s interval');
on = src.trials.TrialOnset; off = src.trials.TrialOffset;
pl = src.events.Platform;
nOverlap = sum(arrayfun(@(i) size(src.trials.TrialEvents(i).Platform, 1), 1:12));
check(~any(arrayfun(@(x) any(on <= x & off >= x), pl(:))) && nOverlap > size(pl, 1) ...
    && strcmp(errorId(@() epochTable(src, eventRef(line="Platform", which="all", scope="trial"))), 'resolveEvents:NoEvents'), ...
    sprintf('Platform: its %d intervals overlap trials %d times but no edge lies in a trial, so trial scope has no event', size(pl, 1), nOverlap));
E = epochTable(src, eventRef(line="Platform", which="all", scope="recording"), ...
    Window=epochWindow(mode="between", pre=0, post=0, stop=eventRef(line="Platform", edge="offset", scope="recording")));
check(height(E) == size(pl, 1) && isequal([E.t0 E.t1], pl) && all(isnan(E.trial)), ...
    'Platform in recording scope: one epoch per interval, each outside the trials');
ok = true;
for ln = ["Stim" "RespWindow" "Trough"]
    for ed = ["onset" "offset"]
        [ta, ra] = resolveEvents(src, eventRef(line=ln, edge=ed, which="all", scope="trial"));
        [tb, rb] = resolveEvents(src, eventRef(line=ln, edge=ed, which="all", scope="recording"));
        ok = ok && isequal([ta ra], [tb(isfinite(rb)) rb(isfinite(rb))]);
    end
end
check(ok, 'Stim, RespWindow, Trough: trial scope "all" is recording scope "all" less the events between trials');
iv = [on(2) + 0.1, on(5) + 0.1                    % starts in trial 2, runs into trial 5
      on(7) - 1, off(7) - 0.1                     % starts before trial 7, ends in it
      off(9), on(10)                              % from trial 9's last sample to trial 10's first
      on(11) + 0.2, on(11) + 0.3];                % inside trial 11
sl = withLine(src, "Long", iv);
[t, tr] = resolveEvents(sl, eventRef(line="Long", which="all", scope="trial"));
[t2, tr2] = resolveEvents(sl, eventRef(line="Long", edge="offset", which="all", scope="trial"));
[t3, tr3] = resolveEvents(sl, eventRef(line="Long", which="all", scope="recording"));
check(isequal([t tr], [iv([1 3 4], 1) [2; 9; 11]]) && isequal([t2 tr2], [iv(:, 2) [5; 7; 10; 11]]) ...
    && isequaln([t3 tr3], [iv(:, 1) [2; NaN; 9; 11]]), ...
    'an interval spanning trials counts once, for the trial holding its onset (or offset), in both scopes');
E = epochTable(sl, eventRef(line="Long", scope="trial"), ...
    Window=epochWindow(mode="between", pre=0, post=0, stop=eventRef(line="Long", edge="offset", scope="trial")));
spk = {sort([iv(1, 1) + (iv(1, 2) - iv(1, 1)) * (0:99).' / 100; iv(4, 1) + 0.1 * (0:39).' / 40])};
Fl = firingRate(spk, E);
check(isequal(E.trial, [2; 9; 11]) && isequal(E.t1, iv([1 3 4], 2)) && sum(Fl.count) == 140, ...
    'between its onset and offset: one epoch per interval (its stop found past the trial''s end); 140 spikes counted once');
st2 = src;
st2.trials.TrialOffset(3) = st2.trials.TrialOnset(4);         % trials 3 and 4 touch
b34 = st2.trials.TrialOnset(4);
st2 = withLine(st2, "Edge", [b34, b34 + 0.2]);
[t, tr] = resolveEvents(st2, eventRef(line="Edge", which="all", scope="trial"));
[t2, tr2] = resolveEvents(st2, eventRef(line="Edge", which="all", scope="recording"));
check(isequal([t tr], [b34 3]) && isequal([t2 tr2], [b34 3]) && size(st2.trials.TrialEvents(4).Edge, 1) == 1, ...
    'an edge on the boundary of two touching trials counts once, for the earlier trial, in both scopes');
% TrialOffset is the last high row: an event on the first low row after it is the trial's own
b6 = src.trials.TrialOffset(6);
sl6 = withLine(src, "Low", [b6 + 1 / src.fs, b6 + 0.2; b6 + 2 / src.fs, b6 + 0.3]);   % the first low row; one row later
[t, tr] = resolveEvents(sl6, eventRef(line="Low", which="all", scope="trial"));
[t2, tr2] = resolveEvents(sl6, eventRef(line="Low", which="all", scope="recording"));
check(isequal([t tr], [b6 + 1 / src.fs, 6]) && isequaln([t2 tr2], [sl6.events.Low(:, 1) [6; NaN]]) ...
    && size(sl6.trials.TrialEvents(6).Low, 1) == 1, ...
    'an event on the first low row after a trial (TrialOffset + 1/Fs) is the trial''s, one row later nobody''s, in both scopes');
% pairing flags always apply in recording scope; an event between trials has no flag
sp = src;
sp.trials.PairingFlag(5) = "partial";
[~, trAll] = resolveEvents(sp, eventRef(line="Stim", which="all", scope="recording"));
nIn5 = nnz(trAll == 5);
Ep = epochTable(sp, eventRef(line="Stim", which="all", scope="recording"), Incomplete="keep");
Ek = epochTable(sp, eventRef(line="Stim", which="all", scope="recording"), Incomplete="keep", Selection=trialSelection(pairingFlags=string.empty(1, 0)));
check(nIn5 > 0 && height(Ek) == numel(trAll) && height(Ep) == numel(trAll) - nIn5 && ~any(Ep.trial == 5), ...
    'recording scope: the pairing flags drop the events of a partial trial; every flag kept keeps them');
Epl = epochTable(sp, eventRef(line="Platform", which="all", scope="recording"), Incomplete="keep");
check(height(Epl) == size(src.events.Platform, 1) && all(isnan(Epl.trial)) ...
    && strcmp(errorId(@() epochTable(sp, eventRef(line="Platform", which="all", scope="recording"), ...
        Incomplete="keep", Selection=trialSelection(groupBy="TrialType"))), 'resolveEvents:NoEvents'), ...
    'events between trials stay with the default flags; a grouping (a trial value) leaves only those in kept trials');
E = epochTable(src, eventRef(line="Stim"), Window=epochWindow(pre=-0.2, post=1, stop=eventRef(line="Stim", edge="offset")));
check(all(abs(E.t1 - E.t0 - 0.5) < 2e-3) && all(E.complete), 'a fixed window with a stop fills t1 (Stim offset, 0.5 s later)');
E = epochTable(src, eventRef(line="Trial"), Window=epochWindow(mode="between", pre=-0.1, post=0.1, stop=eventRef(line="Trial", edge="offset")));
check(max(abs(E.tStop - (src.trials.TrialOffset + 0.1))) < 1e-12, 'between Trial onset and offset');

fprintf('\n== 5a. events shifted by a trial parameter (offsetParam) ==\n');
lat = src.trials.RespLatency;            % ms; NaN on the trials without a response
resp = isfinite(lat);
rw = src.events.RespWindow;
E = epochTable(src, eventRef(line="RespWindow", scope="trial", offsetParam="RespLatency"), Window=epochWindow(pre=-0.5, post=0.5));
U = E.Properties.UserData;
check(any(resp) && isequal(E.trial, find(resp)) && max(abs(E.t0 - (rw(resp, 1) + lat(resp) / 1000))) < 1e-12 ...
    && U.nDroppedNoValue == nnz(~resp) && U.nEvents == nnz(resp), ...
    'RespWindow onset + RespLatency (ms): one epoch per response, at it; the trials without one left out and counted');
check(max(abs(E.t0Continuous - (E.t0 - 1 / src.fs))) < 1e-9, 'a shifted event is on the continuous clock 1/Fs before it, as any event');
trough = arrayfun(@(i) src.trials.TrialEvents(i).Trough(1, 1), find(resp));
check(max(abs(E.t0 - trough)) < 1.5 / src.fs, 'the shifted events are the response troughs the generator wrote (within a sample)');
Es = epochTable(src, eventRef(line="RespWindow", scope="trial", offsetParam="RespLatency", offsetParamUnit="s"), ...
    Window=epochWindow(pre=0, post=0), Incomplete="keep");
check(height(Es) == nnz(resp) && max(abs(Es.t0 - (rw(Es.trial, 1) + lat(Es.trial)))) < 1e-9 && issorted(Es.t0), ...
    'offsetParamUnit "s": the value is taken as seconds; the events are in time order after the shift');
Ew = epochTable(src, eventRef(line="Stim", scope="trial"), ...
    Window=epochWindow(pre=-0.2, post=2, stop=eventRef(line="RespWindow", offsetParam="RespLatency")));
hasR = resp(Ew.trial);
check(height(Ew) == 12 && isequal(isfinite(Ew.t1), hasR) ...
    && max(abs(Ew.t1(hasR) - Ew.t0(hasR) - (0.6 + lat(Ew.trial(hasR)) / 1000))) < 1.5 / src.fs, ...
    'a stop event shifted by RespLatency is each response, after the Stim onset; a trial without one has no stop');

fprintf('\n== 5a2. eventLatency: each epoch''s latency to an event, found as a stop event ==\n');
[lt, lbl] = eventLatency(src, Ew, eventRef(line="RespWindow", offsetParam="RespLatency"));
check(isequaln(lt, Ew.t1 - Ew.t0) && lbl == "RespWindow onset + RespLatency (ms)", ...
    'eventLatency of the stop event is the stop latency, NaN where the trial has no response; the label names the shift');
Es = epochTable(src, eventRef(line="Stim", scope="trial"), Window=epochWindow(pre=-0.2, post=1));
[lt, lbl] = eventLatency(src, Es, eventRef(line="Platform", edge="offset"));
want = NaN(height(Es), 1);
for e = 1:height(Es)
    iv = double(src.trials.TrialEvents(Es.trial(e)).Platform);   % the intervals overlapping the epoch's trial
    if isempty(iv); continue; end
    x = sort(iv(:, 2));
    x = x(x >= Es.t0(e));
    if ~isempty(x); want(e) = x(1) - Es.t0(e); end
end
check(any(isfinite(want)) && isequaln(lt, want) && all(isnan(Es.t1)) && lbl == "Platform offset", ...
    'eventLatency Platform offset: the first offset at or after each Stim onset among the Platform intervals overlapping its trial (past the trial''s end too); the epochs'' own stop untouched');
[~, lbl] = eventLatency(src, Es, eventRef(line="Platform", edge="offset", which="last", offsetSec=0.05));
check(lbl == "last Platform offset +0.05 s" && isequaln(eventLatency(src, Es, "Stim"), eventLatency(src, Es, eventRef(line="Stim"))) ...
    && strcmp(errorId(@() eventLatency(src, Es, "Nope")), 'resolveEvents:NoLine'), ...
    'its label names which and an offset; a line name is short for its onset; a line the recording lacks: resolveEvents:NoLine');

fprintf('\n== 5b. epochEvents: every event of a line in each epoch (raster marks) ==\n');
iv = [on(2) + [0.1; 0.3; 0.5], on(2) + [0.15; 0.35; 0.55]     % three crossings in trial 2
      on(5) + [0.2; 0.4; 0.6], on(5) + [0.25; 0.45; 0.65]     % three in trial 5
      off(5) + 0.05, off(5) + 0.1];                            % one just after trial 5
sb = withLine(src, "Beam", iv);
Eb = epochTable(sb, eventRef(line="Trial"), Window=epochWindow(pre=0, post=4));
M = epochEvents(sb, Eb, Lines="Beam", Edge="both");
ok = numel(M) == 2 && M(1).label == "Beam onset" && M(2).label == "Beam offset" && M(2).edge == "offset";
for e = 1:height(Eb)
    for j = 1:2
        x = iv(:, j);
        want = sort(x(x >= Eb.tStart(e) & x <= Eb.tStop(e))) - Eb.t0(e);
        ok = ok && isequal(M(j).t(M(j).epoch == e), want);
    end
end
k2 = find(Eb.trial == 2); k5 = find(Eb.trial == 5);
late = off(5) + 0.05 - Eb.t0(k5);
check(ok && nnz(M(1).epoch == k2) == 3 && any(abs(M(1).t(M(1).epoch == k5) - late) < 1e-9), ...
    'every onset and offset in each epoch''s window, from its event: three crossings in trial 2, and one after trial 5 in its window');
Mt = epochEvents(sb, Eb, Lines="Beam", Scope="trial");
check(numel(Mt) == 1 && nnz(Mt.epoch == k5) == 3 && ~any(abs(Mt.t(Mt.epoch == k5) - late) < 1e-9), ...
    'scope "trial": only the events inside the epoch''s own trial');
check(isempty(epochEvents(sb, Eb)) && strcmp(errorId(@() epochEvents(sb, Eb, Lines="Nope")), 'epochEvents:NoLine'), ...
    'no lines: no marks; an unknown line: epochEvents:NoLine');

fprintf('\n== 5c. event sequences ==\n');
P = [off(2) + 0.3, 0.2         % two pokes after trial 2's end
     off(2) + 0.6, 0.2
     off(4) + 0.4, 0.05        % a short one after trial 4's
     on(6) + 0.5,  0.1         % one inside trial 6 (before its end)
     on(9) + 0.1,  0.1         % one inside trial 9 (after trial 8's end, but past trial 9's onset)
     off(10) + 0.2, 0.2];      % one after trial 10's
sp = withLine(src, "Poke", [P(:, 1) P(:, 1) + P(:, 2)]);
after = struct('line', "Poke");                 % followedBy, onset, n 1, no gap limit
ref = eventRef(line="Trial", edge="offset", sequence=after);
E = epochTable(sp, ref);
U = E.Properties.UserData;
check(isequal(E.trial, [2; 4; 10]) && isequal(E.t0, P([1 3 6], 1)) && U.nEvents == 3 && U.nDroppedNoSequence == 9 ...
    && max(abs(E.t0Continuous - (E.t0 - 1 / sp.fs))) < 1e-9, ...
    ['Trial offset then Poke onset: the first poke after each trial''s end, never past the next trial''s onset ' ...
     '(trial 8''s next poke is in trial 9); the trial is the one that ended; the 9 others counted']);
E = epochTable(sp, ref, Selection=trialSelection(trials=[2 4 6]));
check(isequal(E.trial, [2; 4]) && E.Properties.UserData.nDroppedNoSequence == 1, ...
    'a trial selection picks the trials whose end starts the sequence (trial 6 has no poke after it: counted)');
E = epochTable(sp, eventRef(ref, sequence=struct('line', "Poke", 'maxGapSec', 0.35)));
check(isequal(E.trial, [2; 10]), 'maxGapSec 0.35: the poke 0.4 s after trial 4''s end is too late');
E = epochTable(sp, eventRef(ref, sequence=struct('line', "Poke", 'n', 2)));
check(isequal(E.trial, 2) && E.t0 == P(2, 1), 'n 2: the second poke after the trial''s end');
E = epochTable(sp, eventRef(ref, sequence=struct('line', "Poke", 'minDurationSec', 0.1)));
check(isequal(E.trial, [2; 10]), 'a step''s minDurationSec skips the 0.05 s poke');
E = epochTable(sp, eventRef(ref, alignStep=0));
check(isequal(E.trial, [2; 4; 10]) && isequal(E.t0, off([2 4 10])), ...
    'alignStep 0: aligned to the trial''s end, kept only where a poke follows');
E = epochTable(sp, eventRef(ref, sequence=struct('relation', "notFollowedBy", 'line', "Poke")), Window=epochWindow(pre=-0.1, post=0.1));
check(isequal(E.trial, [1 3 5 6 7 8 9 11 12].') && isequal(E.t0, off(E.trial)), ...
    'notFollowedBy: the trials with no poke between their end and the next trial (trial 6''s poke came before its end)');
two = {after, struct('line', "Poke", 'edge', "offset")};   % a cell: the steps' fields differ
E = epochTable(sp, eventRef(ref, sequence=two));
check(isequal(E.trial, [2; 4; 10]) && max(abs(E.t0 - sum(P([1 3 6], :), 2))) < 1e-12, ...
    'Trial offset then Poke onset then Poke offset: aligned to the poke''s end');
E = epochTable(sp, eventRef(ref, sequence=two, alignStep=1));
check(isequal(E.t0, P([1 3 6], 1)), 'alignStep 1: the first step''s event');
[t, tr, ~, ~, ~, nS] = resolveEvents(sp, eventRef(line="Poke", which="all", scope="recording", ...
    sequence=struct('line', "Poke", 'maxGapSec', 0.5)));
check(isequal(t, P(2, 1)) && all(isnan(tr)) && nS == 5, ...
    'a step on the same line and edge starts after the event: only the first poke has another within 0.5 s (aligned to that one)');
E = epochTable(sp, eventRef(line="Trial", edge="offset", scope="recording", which="first", sequence=after));
check(height(E) == 1 && E.trial == 2 && E.t0 == P(1, 1) && E.Properties.UserData.nDroppedNoSequence == 0, ...
    'which "first" picks after the sequence: the first trial end that a poke follows (trial 1''s does not; no pick is lost)');
E = epochTable(sp, eventRef(line="Stim", scope="trial"), ...
    Window=epochWindow(pre=-0.2, post=8, stop=eventRef(line="Trial", edge="offset", sequence=after)), Incomplete="keep");
has = ismember(E.trial, [2 4 10]);
check(height(E) == 12 && isequal(isfinite(E.t1), has) && isequal(E.t1(has), P([1 3 6], 1)), ...
    'a stop event with a sequence: the first poke after the trial''s end (none where no poke follows)');
Eb = epochTable(sp, eventRef(line="Trial"), Window=epochWindow(pre=0, post=10), Incomplete="keep");
M = epochEvents(sp, Eb, Sequences=ref, Scope="trial");
ok = numel(M) == 1 && M.label == "Trial offset then Poke onset" && M.line == "Poke" && M.edge == "onset" ...
    && isequal(sort(Eb.trial(M.epoch)), [2; 4; 10]);
k2 = find(Eb.trial == 2); k4 = find(Eb.trial == 4); k10 = find(Eb.trial == 10);
ok = ok && abs(M.t(M.epoch == k2) - (P(1, 1) - on(2))) < 1e-12 && abs(M.t(M.epoch == k4) - (P(3, 1) - on(4))) < 1e-12 ...
    && abs(M.t(M.epoch == k10) - (P(6, 1) - on(10))) < 1e-12;
check(ok, 'epochEvents Sequences: one mark per sequence event, labeled by eventRefLabel, on its own trial''s row (scope "trial")');
Mw = epochEvents(sp, Eb, Lines="Stim", Sequences=[ref eventRef(line="Stim", sequence=struct('line', "Poke", 'minDurationSec', 5), alignStep=0)]);
check(numel(Mw) == 3 && Mw(1).label == "Stim onset" && Mw(3).label == "Stim onset then Poke onset (aligned to Stim onset)" ...
    && isempty(Mw(3).t) && nnz(Mw(2).epoch == k2) >= 1, ...
    'lines first, then sequences; a sequence that never completes is an empty mark, not an error');
check(eventRefLabel(eventRef(ref, sequence=[two {struct('relation', "notFollowedBy", 'line', "Stim", 'maxGapSec', 2)}])) ...
    == "Trial offset then Poke onset then Poke offset with no Stim onset within 2 s" ...
    && eventRefLabel(eventRef(ref, sequence=struct('line', "Poke", 'n', 2))) == "Trial offset then 2nd Poke onset", ...
    'eventRefLabel names each step');
check(strcmp(errorId(@() eventRef(ref, sequence=struct('relation', "before", 'line', "Poke"))), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(ref, sequence=struct('line', ""))), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(ref, sequence=struct('line', "Poke", 'maxGapSec', 0))), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(ref, alignStep=2)), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(ref, sequence=struct('relation', "notFollowedBy", 'line', "Poke"), alignStep=1)), 'eventRef:BadValue') ...
    && strcmp(errorId(@() epochTable(sp, eventRef(ref, sequence=struct('line', "Nope")))), 'resolveEvents:NoLine') ...
    && strcmp(errorId(@() epochTable(sp, eventRef(ref, sequence=struct('line', "Poke", 'n', 9)))), 'resolveEvents:NoEvents'), ...
    'a bad relation, no line, a gap of 0, an alignStep past the steps or on a notFollowedBy step: eventRef:BadValue; an unknown step line: NoLine; none left: NoEvents');

fprintf('\n== 5d. stitching and the refractory period ==\n');
V = [on(3) - 0.30, on(3) + 0.10     % A: a visit that began before trial 3 and ends in it
     on(3) + 0.14, on(3) + 0.16     % a blip 0.04 s after A
     on(3) + 0.20, on(3) + 0.22     % another, 0.04 s after the first
     on(3) + 0.50, on(3) + 0.55     % C: 0.28 s after the blips
     on(7) + 0.10, on(7) + 0.20];   % D: alone in trial 7
[c0, m0] = cleanIntervals(V, 0, 0);
[cr, mr] = cleanIntervals(V, 0, 0.1);
[cs, ms] = cleanIntervals(V([4 2 5 1 3], :), 0.05, 0);   % any order in
[cb, mb] = cleanIntervals(V, 0.05, 0.3);
check(isequal(c0, V) && isequal(m0, (1:5).') && isequal(cr, V([1 4 5], :)) && isequal(mr, [1 0 0 2 3].') ...
    && isequal(cs, [V(1, 1) V(3, 2); V(4:5, :)]) && isequal(ms, [2 1 3 1 1].') ...
    && isequal(cb, [V(1, 1) V(3, 2); V(5, :)]) && isequal(mb, [1 1 1 0 2].') && isempty(cleanIntervals(zeros(0, 2), 1, 1)), ...
    ['cleanIntervals: refractory drops an interval starting sooner after the one before (a run of blips whole); ' ...
     'stitch joins intervals at most the gap apart (first onset to last offset); stitch first, then refractory; 0 0 leaves the list']);
sv = withLine(src, "Vis", V);
vis = eventRef(line="Vis", edge="offset", which="all", scope="trial");
[t0v, trv] = resolveEvents(sv, vis);
[tr1, trr] = resolveEvents(sv, eventRef(vis, refractorySec=0.1));
ts1 = resolveEvents(sv, eventRef(vis, stitchGapSec=0.05));
tq = resolveEvents(sv, eventRef(vis, scope="recording", refractorySec=0.1));
check(isequal(t0v, V(:, 2)) && isequal(trv, [3 3 3 3 7].') && isequal(tr1, V([1 4 5], 2)) && isequal(trr, [3 3 7].') ...
    && isequal(ts1, V([3 4 5], 2)) && isequal(tq, tr1), ...
    'an event reference''s refractorySec / stitchGapSec clean its line in trial and recording scope (the blips'' offsets go; a stitched visit ends at its last offset)');
E = epochTable(sv, eventRef(line="Trial", sequence=struct('line', "Vis", 'edge', "offset", 'n', 2, 'refractorySec', 0.1)));
E1 = epochTable(sv, eventRef(line="Trial", sequence=struct('line', "Vis", 'edge', "offset", 'n', 2)));
Es = epochTable(sv, eventRef(line="Trial", sequence=struct('line', "Vis", 'edge', "offset", 'stitchGapSec', 0.05)));
check(isequal(E.trial, 3) && E.t0 == V(4, 2) && isequal(E1.trial, 3) && E1.t0 == V(2, 2) ...
    && isequal(Es.trial, [3; 7]) && isequal(Es.t0, V([3 5], 2)), ...
    'a sequence step''s refractorySec / stitchGapSec clean the step''s line: the 2nd offset is C''s, not a blip''s; stitched, the first is the visit''s last');
E = epochTable(sv, eventRef(line="Trial"), Window=epochWindow(pre=-0.2, post=8, ...
    stop=eventRef(line="Vis", refractorySec=0.1)), Incomplete="keep");
E1 = epochTable(sv, eventRef(line="Trial"), Window=epochWindow(pre=-0.2, post=8, stop=eventRef(line="Vis")), Incomplete="keep");
check(E.t1(E.trial == 3) == V(4, 1) && E1.t1(E1.trial == 3) == V(2, 1) && E.t1(E.trial == 7) == V(5, 1), ...
    'a stop event''s refractorySec: the first Vis onset after the trial''s start that is a new visit');
Eb = epochTable(sv, eventRef(line="Trial"), Window=epochWindow(pre=-0.5, post=1), Incomplete="keep");
k3 = find(Eb.trial == 3);
Iv = epochIntervals(sv, Eb, eventRef(line="Vis", which="all", scope="recording", stitchGapSec=0.05));
in3 = Iv.epoch == k3;
check(nnz(in3) == 2 && max(abs(sort(Iv.on(in3)) - [-0.30; 0.50])) < 1e-9 && max(abs(sort(Iv.off(in3)) - [0.22; 0.55])) < 1e-9, ...
    'epochIntervals draws the stitched intervals (eventIntervals matches the events to the cleaned line)');
Eseq = epochTable(sv, eventRef(line="Trial", sequence=struct('line', "Vis", 'edge', "offset", 'refractorySec', 0.1)));
row = eventRef(line="Vis", which="all", scope="recording");
r1 = lineCleanupFrom(row, Eseq, []);
r2 = lineCleanupFrom(eventRef(row, stitchGapSec=0.02), Eseq, []);
r3 = lineCleanupFrom(eventRef(row, line="Stim"), Eseq, []);
r4 = lineCleanupFrom(row, [], eventRef(line="Vis", stitchGapSec=0.05));
Ir = epochIntervals(sv, Eb, r1);
check(r1.refractorySec == 0.1 && r1.stitchGapSec == 0 && r2.refractorySec == 0 && r2.stitchGapSec == 0.02 ...
    && r3.refractorySec == 0 && r4.stitchGapSec == 0.05 && nnz(Ir.epoch == k3) == 2, ...
    'an events layer takes the alignment''s cleanup for its line (its own, or its step''s), keeps its own when set, and another line is left');
check(strcmp(errorId(@() eventRef(vis, refractorySec=-1)), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(vis, stitchGapSec=Inf)), 'eventRef:BadValue') ...
    && strcmp(errorId(@() eventRef(line="Trial", sequence=struct('line', "Vis", 'refractorySec', -0.1))), 'eventRef:BadValue'), ...
    'stitchGapSec and refractorySec are 0 or a finite time above it, on the reference and on a step');

fprintf('\n== 6. late-start: cut trials are not used ==\n');
src2 = loadAnalysisSource(F.outputs(2));
T2 = F.truth(2);
E = epochTable(src2, eventRef(line="Trial"));
ok = isfinite(T2.trials.Onset) & T2.trials.Interval > 1;   % intervals 2.. are whole; interval 1 is partial and cut
check(height(E) == 12 - T2.expectedCuts.trials(1) && all(src2.trials.PairingFlag(1:3) == "cut") ...
    && max(abs(E.t0 - T2.trials.Onset(ok))) < 1e-9, ...
    'the approved cuts leave 9 trials, aligned to the written onsets');
E = epochTable(src2, eventRef(line="Trial"), Selection=trialSelection(pairingFlags=string.empty(1,0)));
check(height(E) == 9, 'pairingFlags [] still skips trials without an interval');

fprintf('\n== 7. units and detections ==\n');
[st, meta] = selectUnits(src, struct('source', "units", 'classes', string.empty(1,0)));
check(numel(st) == numel(T1.units) && isequal(meta.nSpikes, cellfun(@numel, st)) ...
    && isequal(meta.channel, [T1.units.peakChannel].') && all(ismember(meta.class, ["su" "mua"])), ...
    'every sorted unit, with its peak channel and spike count');
tr = T1.units(1).samples;
check(max(abs(st{1} - (tr - 1) / T1.Fs)) < 1e-9, 'unit spike times are (sample-1)/Fs');
sa = withLine(src, "AtSpike", [tr(1:5) tr(1:5) + 10] / T1.Fs);   % an event in the sample of each of five spikes
E = epochTable(sa, eventRef(line="AtSpike", which="all", scope="recording"), Window=epochWindow(pre=-0.01, post=0.01));
Rs = spikePSTH(st(1), E, Window=[-0.01 0.01], BinSec=0.01);
check(height(E) == 5 && nnz(Rs.raster(1).times == 0) == 5 && isequal(sort(Rs.raster(1).epoch(Rs.raster(1).times == 0)), (1:5).'), ...
    'a spike in the event''s own sample is at exactly 0 (epochTable''s t0Continuous, spikePSTH)');
Se = epochSpikes(st(1:2), E);
Rs2 = spikePSTH(st(1:2), E, Window=[-0.01 0.02], BinSec=0.01);   % past the window's end: its spikes kept, then cut at 0.01
sameAsRaster = true;
for u = 1:2
    for e = 1:height(E)
        r = Rs2.raster(u).times(Rs2.raster(u).epoch == e);
        sameAsRaster = sameAsRaster && isequal(Se{e, u}, reshape(r(r <= 0.01 + 1e-9), [], 1));   % (a raster without a spike is [])
    end
end
check(isequal(size(Se), [5 2]) && sameAsRaster && all(cellfun(@(x) any(x == 0), Se(:, 1))), ...
    'epochSpikes: each unit''s spikes in each epoch''s window, s from t0Continuous, the raster''s times (a spike in the event''s sample at 0)');
Eg = E;
Eg.tStop(2) = Eg.t0(2);   % a window ending at its event (as "between" epochs differ in length): no spike after 0
Eg.tStart(3) = NaN;       % a window that is not finite: none
Sg = epochSpikes(st{1}, Eg);
check(size(Sg, 2) == 1 && all(Sg{2} <= 0) && any(Sg{2} == 0) && isempty(Sg{3}) && isequal(Sg{1}, Se{1, 1}), ...
    'epochSpikes: each epoch''s own window (both ends in), one vector as one unit, nothing in a window that is not finite');
srcS = src;
out = src.outputs;
U0 = out.readUnits();
[stS, metaS] = selectUnits(srcS, struct('source', "units", 'classes', string.empty(1,0)));
check(isequal(metaS.unitId, double(U0.unitId(:))) && isequal(stS, cellfun(@(x) double(x(:)), U0.times(:), 'UniformOutput', false)), ...
    'units from the sorting folder are DatasetOutputs.readUnits''s');
sortCopy = fullfile(root, 'sorting_copy');
copyfile(out.SortingDir, sortCopy);
out.SortingDir = sortCopy;
selectUnits(srcS, struct('source', "units"));
rmdir(sortCopy, 's');
id = errorId(@() selectUnits(srcS, struct('source', "units")));
out.SortingDir = "";
check(isempty(id), 'the sorting folder is read once: a second selectUnits uses the outputs'' cache (the folder is gone by then)');
[st, meta] = selectUnits(src, struct('source', "units", 'classes', "su"));
check(all(meta.class == "su") && numel(st) == nnz([T1.units.label] == "good"), 'classes "su" keeps the good units');
[st, meta] = selectUnits(src, struct('source', "detected"));
check(numel(st) == numel(T1.channelNames) && isequal(meta.channel, (1:numel(T1.channelNames)).') && all(meta.class == "det") ...
    && all(isfinite(meta.y)) && isequal(meta.label, T1.channelNames(:)), 'detections: one "unit" per channel with its site');
[~, meta] = selectUnits(src, struct('source', "detected", 'shanks', 0, 'maxUnits', 3));
check(height(meta) == 3 && all(meta.shank == 0), 'shanks and maxUnits limit the detections');
src3 = src; src3.probe.kcoords(:) = 3;
[~, mu] = selectUnits(src3, struct('source', "units"));
[~, md] = selectUnits(src3, struct('source', "detected"));
check(all(mu.shank == 3) && all(md.shank == 3), 'sorted units and detections both number shanks by the probe map''s kcoords');
try
    selectUnits(src, struct('source', "detected", 'shanks', 1));
    msg = "";
catch ME
    msg = string(ME.message);
end
check(contains(msg, "no detection channel is left") && contains(msg, "shanks are numbered 0"), ...
    'a shank selection that leaves nothing names the shanks there are');
[Y, fs, cm] = selectChannels(src, "LFP", Channels=[2 4]);
check(fs == 1000 && size(Y, 2) == 2 && isequal(cm.channel, [2; 4]) && isequal(cm.recordingChannel, [2; 4]) ...
    && all(cm.units == "uV") && abs(size(Y, 1) / fs - T1.duration) < 0.01, 'selectChannels: LFP columns with their sites');
Yall = selectChannels(src, "LFP");
check(isequal(Yall(:, [2 4]), Y) && isequal(Yall, src.outputs.load("LFP").Y.LFP), 'selectChannels with every channel gives the cached signal as it is');

fprintf('\n== 7a. the response test of selectUnits ==\n');
ref = eventRef(line="Stim");
rsel = struct('source', "units", 'classes', string.empty(1,0), ...
    'response', struct('enabled', true, 'baseline', [-0.1 0], 'window', [0 0.1], 'alpha', 1));
if license('test', 'Statistics_Toolbox') && exist('signrank', 'file')
    [stA, metaA] = selectUnits(src, struct('source', "units", 'classes', string.empty(1,0)));
    Er = epochTable(src, ref, Window=epochWindow(pre=-0.1, post=0.1));
    Tr = responseStats(stA, Er, Baseline=[-0.1 0], Window=[0 0.1], Meta=metaA);
    [stR, metaR] = selectUnits(src, rsel, Ref=ref);
    tested = isfinite(Tr.pEvoked);
    check(isequal(stR, stA(tested)) && isequal(metaR.unitId, metaA.unitId(tested)) ...
        && isequaln(metaR.pEvoked, Tr.pEvoked(tested)) && isequaln(metaR.qEvoked, Tr.qEvoked(tested)) ...
        && isequal(metaR.direction, Tr.direction(tested)) && all(metaR.responsive), ...
        'the response test is responseStats over one window holding both test windows (alpha 1 keeps every unit tested)');
    rsel.response.direction = "excited";
    want = tested & Tr.direction == "excited";
    if any(want)
        [~, metaX] = selectUnits(src, rsel, Ref=ref);
        check(isequal(metaX.unitId, metaA.unitId(want)), 'direction "excited" keeps the units the one-sided tests call excited');
    else
        check(strcmp(errorId(@() selectUnits(src, rsel, Ref=ref)), 'selectUnits:NoneLeft'), ...
            'direction "excited" with no excited unit leaves none (selectUnits:NoneLeft)');
    end
    rsel.response.direction = "any";
    rsel.response.alpha = min(Tr.qEvoked) / 2;
    check(strcmp(errorId(@() selectUnits(src, rsel, Ref=ref)), 'selectUnits:NoneLeft'), ...
        'alpha below every adjusted p leaves no unit (selectUnits:NoneLeft)');
    rsel.response.test = "tuning";
    check(strcmp(errorId(@() selectUnits(src, rsel, Ref=ref)), 'selectUnits:BadResponse'), ...
        'the tuning test without a param: selectUnits:BadResponse');
else
    check(strcmp(errorId(@() selectUnits(src, rsel, Ref=ref)), 'responseStats:NoToolbox'), ...
        'without the Statistics and Machine Learning Toolbox the response test raises responseStats:NoToolbox');
end

fprintf('\n== 7b. the auROC response test of selectUnits ==\n');
if license('test', 'Statistics_Toolbox') && exist('tiedrank', 'file')
    [stA, metaA] = selectUnits(src, struct('source', "units", 'classes', string.empty(1,0)));
    Ea = responseEpochs(src, ref, [], Baseline=[-0.1 0], Window=[0 0.1]);
    Ea.groupIndex(:) = 1;
    G1 = table(1, "all epochs", [0.15 0.15 0.15], height(Ea), 'VariableNames', ["index" "label" "color" "n"]);
    A = aurocCurves(stA, Ea, Window=[-0.1 0.1], Baseline=[-0.1 0], ModulationWindow=[0 0.1], Cutoff="fixed", ...
        Threshold=0, Groups=G1);
    asel = struct('source', "units", 'classes', string.empty(1,0), 'response', struct('enabled', true, 'test', "auroc", ...
        'baseline', [-0.1 0], 'window', [0 0.1], 'auroc', struct('cutoff', "fixed", 'threshold', 0)));
    if any(A.modulated)
        [stU, metaU] = selectUnits(src, asel, Ref=ref);
        check(isequal(stU, stA(A.modulated)) && isequal(metaU.unitId, metaA.unitId(A.modulated)) ...
            && isequaln(metaU.aurocMean, A.mean(A.modulated)) && all(metaU.aurocModulated) ...
            && isequal(metaU.aurocDirection, A.direction(A.modulated)), ...
            'the auROC test keeps the units aurocCurves calls modulated, every epoch as one group; META gains its columns');
    else
        check(strcmp(errorId(@() selectUnits(src, asel, Ref=ref)), 'selectUnits:NoneLeft'), ...
            'the auROC test with no modulated unit leaves none (selectUnits:NoneLeft)');
    end
    asel.response.auroc.cutoff = "none";
    check(strcmp(errorId(@() selectUnits(src, asel, Ref=ref)), 'selectUnits:BadResponse'), ...
        'the auROC test without a cutoff: selectUnits:BadResponse');
end

fprintf('\n== 8. errors and the no-behavior fallback ==\n');
check(strcmp(errorId(@() epochTable(src, eventRef(line="Nope"))), 'resolveEvents:NoLine'), 'an unknown line: resolveEvents:NoLine');
check(strcmp(errorId(@() epochTable(src, eventRef(line="Stim", scope="recording"), Selection=trialSelection(groupBy="Nope"))), 'selectTrials:NoParam'), ...
    'an unknown groupBy parameter: selectTrials:NoParam');
check(strcmp(errorId(@() selectTrials(src, trialSelection(filter="system('dir')"))), 'trialSelection:BadFilter'), ...
    'a filter calling system(): trialSelection:BadFilter');
check(strcmp(errorId(@() trialSelection(filter="Depth > 0; x")), 'trialSelection:BadFilter') ...
    && strcmp(errorId(@() selectTrials(src, trialSelection(filter="Nope > 1"))), 'trialSelection:BadFilter'), ...
    'a filter with ";" or an unknown name: trialSelection:BadFilter');
check(strcmp(errorId(@() trialSelection(response="Win")), 'trialSelection:BadValue'), 'an unknown response word: trialSelection:BadValue');
check(strcmp(errorId(@() epochWindow(mode="between")), 'epochWindow:NoStop'), 'between without a stop: epochWindow:NoStop');
check(strcmp(errorId(@() eventRef(edge="middle")), 'eventRef:BadValue'), 'a bad edge: eventRef:BadValue');
check(strcmp(errorId(@() eventRef(offsetParam="RespLatency", offsetParamUnit="min")), 'eventRef:BadValue') ...
    && strcmp(errorId(@() epochTable(src, eventRef(line="Stim", offsetParam="Nope"))), 'resolveEvents:NoParam') ...
    && strcmp(errorId(@() epochTable(src, eventRef(line="Stim", offsetParam="PairingFlag"))), 'resolveEvents:BadParam') ...
    && strcmp(errorId(@() epochTable(src, eventRef(line="Stim", offsetParam="RespLatency"), ...
        Selection=trialSelection(filter="isnan(RespLatency)"))), 'resolveEvents:NoEvents'), ...
    'offsetParam: a unit other than ms / s, an unknown or text parameter, only trials without a value: their errors');
check(strcmp(errorId(@() epochTable(src, eventRef(line="Stim"), Window=epochWindow(pre=-100, post=0))), 'epochTable:NoEpochs'), ...
    'windows outside the recording: epochTable:NoEpochs');
Ew = epochTable(src, eventRef(line="Stim", scope="trial"), Window=epochWindow(pre=0, post=0.1), Artifacts="keep");
bEarly = -(min(Ew.t0) + 0.05);   % the first event's baseline starts 0.05 s before the recording
Ebl = epochTable(src, eventRef(line="Stim", scope="trial"), Window=epochWindow(pre=0, post=0.1), Artifacts="keep", Baseline=[bEarly 0]);
check(height(Ebl) == height(Ew) - 1 && ~ismember(min(Ew.t0), Ebl.t0) && Ebl.Properties.UserData.nDroppedEdge == 1, ...
    'a baseline that starts before the recording drops the epoch (counted at the edge), whatever its window');
check(strcmp(errorId(@() epochTable(src, eventRef(line="Stim"), Selection=trialSelection(filter="Depth > 5"))), 'resolveEvents:NoEvents'), ...
    'a filter that keeps nothing: resolveEvents:NoEvents');
nb = src;
nb.hasBehavior = false; nb.hasTrials = false; nb.trials = table(); nb.nTrials = 0; nb.trialLine = "";
[E, G] = epochTable(nb, eventRef(line="Stim", which="all"));
check(height(E) == size(T1.events.Stim, 1) && all(isnan(E.trial)) && G.label == "all" && E.Properties.UserData.scope == "recording", ...
    'without behavior "auto" falls back to recording scope');
check(strcmp(errorId(@() epochTable(nb, eventRef(line="Stim"), Selection=trialSelection(groupBy="Depth"))), 'selectTrials:NoTrials') ...
    && strcmp(errorId(@() epochTable(nb, eventRef(line="Stim", scope="trial"))), 'resolveEvents:NoTrials') ...
    && strcmp(errorId(@() epochTable(nb, eventRef(line="Trial"))), 'resolveEvents:NoLine') ...
    && strcmp(errorId(@() epochTable(nb, eventRef(line="Stim", which="all", offsetParam="RespLatency"))), 'resolveEvents:NoTrials'), ...
    'without behavior, grouping / trial scope / "Trial" / a parameter shift raise NoTrials / NoTrials / NoLine / NoTrials');

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysAnalysisEpochs:Failures', '%d checks failed.', nFail);
end
end


function G = selectTrialsGroups(src, sel)
[~, G] = selectTrials(src, sel);
end


function s = sortCaseless(s)
[~, ord] = sort(lower(s));
s = s(ord);
end


function src = withLine(src, name, iv)
%withLine  SRC with one more digital line: its intervals in events and, by the
%   pairing's overlap rule (pairEpsychTrials), in every trial's TrialEvents.
src.events.(name) = iv;
TE = src.trials.TrialEvents;
for i = 1:numel(TE)
    TE(i).(name) = iv(iv(:, 1) <= src.trials.TrialOffset(i) + 1 / src.fs & iv(:, 2) >= src.trials.TrialOnset(i), :);
end
src.trials.TrialEvents = TE;
end


function rmdirQuiet(root)
if isfolder(root)
    try
        rmdir(root, 's');
    catch
    end
end
end
