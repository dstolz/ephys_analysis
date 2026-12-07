function test_ICAComponentsDialog()
%test_ICAComponentsDialog  The ICA components window (ICAComponentsDialog), built hidden and driven through its methods.
%   No fit: a state made by hand (known U, A, mean and measures; 6 of the
%   8 recording channels fitted, 4 components) and a ReadFcn over a
%   synthetic mixture (20 s at 1 kHz). Checks:
%     1. without a probe: nothing read until a component is picked (then
%        one stretch, kept for the next component); the table equals the
%        measures and the rules' suggestion; the summary (components,
%        channels, rank, how the choice came about); the weights as stems
%     2. with a probe: the sites colored by the signed weight (red
%        positive, blue negative), the channels not fitted white
%     3. tick / clear / suggest change remove(); the summary's variance
%        share is the sum of varShare over the ticked components
%     4. the time course is (X(:, channels) - mean) * U(k, :)' at the
%        stretch's times; the spectrum is pwelch of it, on log axes;
%        Before / after are X and X(:, channels) * P' (P = I - A(:,R) U(R,:))
%        on the channels with the largest |weight| (read back through
%        LaneOffset); Channels; nothing ticked: after = before; a new stretch
%     5. a stretch past the end or before the start, a bad time, a ReadFcn
%        that errors, a read of the wrong size: a message, never an error
%     6. Save calls OnSave with the sorted ticks and closes; an OnSave
%        that errors keeps the window open; Cancel and closing call nothing
%     7. Fit again replaces the model and clears the ticks; the same model
%        (same key) keeps them; a failed fit keeps the model; a FitFcn of
%        one argument gets the (hidden: empty) progress dialog
%     8. a Remove naming a component the model lacks, a model with no
%        components: in red, Save off until fixed; a state that is not one
%   Every window is built hidden (Visible=false), modal but never waiting
%   on a person (no uiwait, no alert), and deleted when its section ends.
%   Needs the Signal Processing Toolbox (pwelch) and icaSuggest /
%   icaProjection.
%
%   Usage:  test_ICAComponentsDialog

here = fileparts(mfilename('fullpath'));
addpath(here);
addpath(fileparts(here));
addpath(fullfile(fileparts(here), 'analysis'));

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

% --- the state, the recording, the probe
rng(7);
Fs = 1000; N = 20000; nRec = 8;
ch = [1 2 3 5 6 8];            % the recording channels fitted (4 and 7 left out)
nG = numel(ch); nC = 4;
U = randn(nC, nG);
A = pinv(U);
mu = 5 * randn(1, nG);
M = struct('varShare', [0.5; 0.2; 0.2; 0.1], 'breadth', [0.95; 0.3; 0.2; 0.9], ...
    'kurtosis', [3; 12; 3.1; 2.9], 'lineRatio', [1.2; 0.9; 1.1; 40], 'carCorr', [0.92; 0.1; -0.05; 0.2], ...
    'artifactRatio', NaN(nC, 1));
st = struct('schema', 1, 'method', "picard", 'Fs', Fs, 'nSamples', 4096, 'nChannels', nG, ...
    'nComponents', nC, 'rank', nC, 'mean', mu, 'U', U, 'A', A, 'converged', true, 'iterations', 12, ...
    'measures', M, 'key', "modelA", 'channels', ch);
rules = struct('Breadth', 0.8, 'CarCorr', 0.8, 'LineRatio', 10, 'Kurtosis', NaN, 'ArtifactRatio', NaN);
tt = (0:N - 1).' / Fs;
S = 20 * [sin(2 * pi * 7 * tt), randn(N, 1), sign(sin(2 * pi * 1.3 * tt)), sin(2 * pi * 60 * tt)];
Xall = 3 * randn(N, nRec);
Xall(:, ch) = Xall(:, ch) + S * A.' + mu;
scale = max(abs(Xall), [], 'all');
probe = struct('chanMap', 0:7, 'xc', [0 0 0 0 20 20 20 20], 'yc', [0 20 40 60 10 30 50 70], ...
    'kcoords', ones(1, 8));

nReads = 0;
saved = {};
gotPd = {};
windows = {};    % an onCleanup per window: emptied at the end of each section, which deletes them

fprintf('\n== 1. without a probe: the table, the summary, no read until a component is picked ==\n');
nReads = 0;
dlg = openDlg(st, Remove=2, Source="manual", ReadFcn=@readX, Rules=rules);
check(isempty(dlg.Picker), 'no probe: no ProbePicker');
check(nReads == 0, 'nothing read while no component is picked');
check(string(dlg.Fig.WindowStyle) == "modal" && string(dlg.Fig.Visible) == "off", 'modal, built hidden');
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(isequal(D.Component, (1:nC).'), 'one row per component');
check(isequal(D.Remove, [false; true; false; false]), 'Remove ticked as given');
check(isequal(D.Variance, 100 * M.varShare) && isequal(D.Breadth, M.breadth) && isequal(D.Kurtosis, M.kurtosis) ...
    && isequal(D.LineRatio, M.lineRatio) && isequal(D.CARCorr, M.carCorr) ...
    && isequaln(D.ArtifactRatio, M.artifactRatio), 'the table''s columns are the model''s measures');
[rs, why] = icaSuggest(st, rules);
rs = reshape(double(rs), 1, []);
sug = strings(nC, 1);
sug(rs) = reshape(string(why), [], 1);
check(isequal(D.Suggested, sug), 'Suggested: the rules each suggested component meets (icaSuggest)');
t = string(dlg.Ctl.Summary.Text);
check(contains(t, "4 component(s) fitted on 6 channel(s)") && contains(t, "rank 4"), ...
    'summary: the components, the channels, the rank below the channel count');
check(contains(t, "set by hand"), 'summary: Source "manual" is a choice set by hand');
check(isequal(dlg.remove(), 2), 'remove(): the ticked numbers');
check(string(dlg.Ctl.Save.Enable) == "on" && isempty(dlg.Problems), 'nothing wrong: Save on');
check(string(dlg.Ctl.FitAgain.Visible) == "off", 'no FitFcn: no Fit again');
dlg.select(3);
check(nReads == 1, 'picking a component reads one stretch');
check(~isempty(dlg.Plots.Weights) && isequal(dlg.Plots.Weights.YData(:), A(:, 3)) ...
    && isequal(dlg.Plots.Weights.XData(:), ch(:)), 'no probe: the mixing weights as stems by channel');
check(contains(string(dlg.Ctl.WeightsTitle.Text), "Component 3"), 'the weights are titled with the component');
dlg.select(1);
check(nReads == 1, 'another component on the same stretch: not read again');
dlg.select(7);
check(dlg.Selected == 1 && contains(string(dlg.Ctl.Message.Text), "1 to 4"), 'a component the model lacks: a message');
windows = {};

fprintf('\n== 2. with a probe: the sites colored by the signed weight ==\n');
dlg = openDlg(st, Probe=probe, ReadFcn=@readX);
check(~isempty(dlg.Picker) && height(dlg.Picker.Sites) == 8, 'the probe drawn, 8 sites');
check(isequal(dlg.Picker.siteColors(), ones(8, 3)), 'nothing picked: every site white');
k2 = find(any(A > 0, 1) & any(A < 0, 1), 1);   % a component with weights of both signs
dlg.select(k2);
C = dlg.Picker.siteColors();
Sx = dlg.Picker.Sites;
w = A(:, k2);
[~, ip] = max(w);
[~, in] = min(w);
cp = C(Sx.channel == ch(ip), :);
cn = C(Sx.channel == ch(in), :);
check(w(ip) > 0 && w(in) < 0 && cp(1) > cp(3) && cn(3) > cn(1), 'the largest weight red, the most negative blue');
check(isequal(C(ismember(Sx.channel, [4 7]), :), ones(2, 3)), 'the channels not fitted stay white');
check(all(any(C(ismember(Sx.channel, ch), :) ~= 1, 2)), 'every fitted channel colored');
windows = {};

fprintf('\n== 3. tick, clear, suggest; the variance share ==\n');
dlg = openDlg(st, ReadFcn=@readX, Rules=rules);
check(isempty(dlg.remove()) && contains(string(dlg.Ctl.Summary.Text), "not reviewed"), ...
    'opened with nothing: not reviewed');
dlg.tick(3);
check(isequal(dlg.remove(), 3), 'tick(3)');
dlg.tick([4 1], true);
check(isequal(dlg.remove(), [1 3 4]), 'tick([4 1]): sorted');
share = sum(M.varShare([1 3 4]));
check(abs(dlg.RemovedShare - share) <= 1e-15, 'RemovedShare: the sum of varShare over the ticked components');
t = string(dlg.Ctl.Summary.Text);
check(contains(t, sprintf("%.1f%%", 100 * share)) && contains(t, "3 ticked"), ...
    sprintf('the summary says %.1f%% for 3 ticked', 100 * share));
check(contains(t, "set by hand") && contains(t, "Not saved yet"), 'ticks set by hand, not saved yet');
D = dlg.Ctl.Table.Data;
check(isequal(reshape(sort(D.Component(D.Remove)), 1, []), [1 3 4]), 'the table shows the ticks');
dlg.tick(3, false);
check(isequal(dlg.remove(), [1 4]), 'tick(3, false) unticks');
dlg.clear();
check(isempty(dlg.remove()) && contains(string(dlg.Ctl.Summary.Text), "0.0%"), 'Clear unticks all');
dlg.suggest();
check(isequal(dlg.remove(), rs) && contains(string(dlg.Ctl.Summary.Text), "as the rules suggest"), ...
    'Suggest ticks what icaSuggest gives');
dlg.tick(9);
check(isequal(dlg.remove(), rs) && contains(string(dlg.Ctl.Message.Text), "1 to 4"), ...
    'tick(9) on a 4-component model ticks nothing and says why');
dlg2 = openDlg(st, ReadFcn=@readX);
check(string(dlg2.Ctl.Suggest.Enable) == "off", 'no rules: Suggest off');
windows = {};

fprintf('\n== 4. the time course, the spectrum, Before / after ==\n');
nReads = 0;
dlg = openDlg(st, ReadFcn=@readX);
dlg.tick(1);
check(nReads == 0, 'ticking reads nothing');
dlg.select(2);
off = 9000; n = 2000;                 % the middle of the recording (10 s), 2 s
X = Xall(off + (1:n), :);
s = (X(:, ch) - mu) * U(2, :)';
L = dlg.Plots.TimeLine;
check(max(abs(L.YData(:) - s)) <= 1e-12 * max(abs(s)), 'the time course is (X(:, channels) - mean) * U(k, :)''');
check(max(abs(L.XData(:) - (off + (0:n - 1).') / Fs)) <= 1e-12, 'at the stretch''s times: 9 to 11 s');
[pxx, f] = pwelch(s, [], [], [], Fs);
keep = f > 0 & pxx > 0;
SL = dlg.Plots.SpectrumLine;
check(~isempty(SL) && max(abs(SL.YData(:) - pxx(keep))) <= 1e-9 * max(pxx) ...
    && string(dlg.Ctl.SpectrumAxes.XScale) == "log" && string(dlg.Ctl.SpectrumAxes.YScale) == "log", ...
    'the spectrum is pwelch of the time course, on log axes');
P = eye(nG) - A(:, 1) * U(1, :);
Xa = X(:, ch) * P.';
[~, order] = sort(abs(A(:, 2)), 'descend');
check(isequal(dlg.LaneChannels, ch(order(1:6))), 'six lanes: the channels with the largest |weight|, largest first');
okB = numel(dlg.Plots.Before) == 6;
okA = numel(dlg.Plots.After) == 6;
for j = 1:min(6, numel(dlg.Plots.Before))
    yb = dlg.Plots.Before(j).YData(:) - dlg.LaneOffset(j);
    ya = dlg.Plots.After(j).YData(:) - dlg.LaneOffset(j);
    okB = okB && max(abs(yb - X(:, ch(order(j))))) <= 1e-9 * scale;
    okA = okA && max(abs(ya - Xa(:, order(j)))) <= 1e-9 * scale;
end
check(okB, 'before: each lane is the channel as stored');
check(okA, 'after: each lane is X(:, channels) * P'' with P = I - A(:,R) * U(R,:)');
dlg.setLanes(3);
check(isequal(dlg.LaneChannels, ch(order(1:3))) && numel(dlg.Plots.After) == 3, 'Channels 3: three lanes');
dlg.tick(1, false);
okE = true;
for j = 1:3
    okE = okE && isequal(dlg.Plots.After(j).YData, dlg.Plots.Before(j).YData);
end
check(okE, 'nothing ticked: after = before');
check(nReads == 1, 'ticks and lanes redraw from the stretch read, without reading again');
dlg.setStretch(4, 1);
check(nReads == 2 && max(abs(dlg.Plots.TimeLine.XData(:) - (3500 + (0:999).') / Fs)) <= 1e-12, ...
    'a new time and window: one read, 3.5 to 4.5 s');
check(dlg.TimeSec == 4 && dlg.WindowSec == 1 && dlg.Ctl.Time.Value == 4 && dlg.Ctl.Window.Value == 1, ...
    'the fields show the stretch');

fprintf('\n== 5. what cannot be read: a message, never an error ==\n');
dlg.setStretch(19.5, 2);
check(contains(dlg.ReadMessage, "past the end") && isempty(dlg.Plots.TimeLine) && isempty(dlg.Plots.Before), ...
    'a stretch past the end of the recording: a message, nothing drawn');
dlg.setStretch(0.5, 2);
check(contains(dlg.ReadMessage, "before the recording"), 'a stretch before the start: a message');
dlg.setStretch(-1, 2);
check(dlg.TimeSec == 0.5 && contains(string(dlg.Ctl.Message.Text), "0 s or later"), 'a negative time changes nothing');
dlgE = openDlg(st, ReadFcn=@readFails);
threw = false;
try
    dlgE.select(1);
catch
    threw = true;
end
check(~threw && contains(dlgE.ReadMessage, "the disk is gone"), 'a ReadFcn that errors: its message shown, no error');
check(~isempty(dlgE.Plots.Weights), '... the weights still drawn');
dlgB = openDlg(st, ReadFcn=@(o, k) zeros(k, 3));
dlgB.select(1);
check(contains(dlgB.ReadMessage, "not 2000 x 8"), 'a read of the wrong size: a message');
windows = {};

fprintf('\n== 6. Save, Cancel, closing ==\n');
saved = {};
dlg = openDlg(st, ReadFcn=@readX, OnSave=@onSave);
dlg.tick([4 2]);
dlg.save();
check(numel(saved) == 1 && isequal(saved{1}, [2 4]), 'Save: OnSave with the ticked numbers, sorted');
check(~dlg.isOpen() && ~isvalid(dlg.Fig), 'Save closes the window');
saved = {};
dlg = openDlg(st, ReadFcn=@readX, OnSave=@onSave);
dlg.save();
check(numel(saved) == 1 && isempty(saved{1}) && size(saved{1}, 1) == 1, 'nothing ticked: OnSave with an empty row');
saved = {};
dlg = openDlg(st, ReadFcn=@readX, OnSave=@onSave);
dlg.tick(1);
dlg.cancel();
check(isempty(saved) && ~dlg.isOpen(), 'Cancel saves nothing and closes');
dlg = openDlg(st, ReadFcn=@readX, OnSave=@onSave);
dlg.tick(1);
close(dlg.Fig);
check(isempty(saved) && ~dlg.isOpen(), 'closing the window saves nothing');
dlg = openDlg(st, ReadFcn=@readX, OnSave=@(r) error('test:Full', 'the disk is full'));
dlg.save();
check(dlg.isOpen() && contains(string(dlg.Ctl.Message.Text), "the disk is full"), ...
    'an OnSave that errors: the window stays open and says why');
windows = {};

fprintf('\n== 7. Fit again ==\n');
st2 = st;
st2.key = "modelB";
st2.U = U(1:3, :);
st2.A = pinv(st2.U);
st2.nComponents = 3;
st2.rank = 3;
st2.measures = structfun(@(v) v(1:3), M, 'UniformOutput', false);
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@() st2);
check(string(dlg.Ctl.FitAgain.Visible) == "on", 'a FitFcn: Fit again shown');
dlg.tick([1 2]);
dlg.select(1);
dlg.fitAgain();
t = string(dlg.Ctl.Summary.Text);
check(height(dlg.Ctl.Table.Data) == 3 && dlg.State.key == "modelB", 'Fit again: the new model in the table');
check(isempty(dlg.remove()) && isempty(dlg.Selected) && isempty(dlg.Plots.TimeLine), ...
    'the ticks and the component shown cleared');
check(contains(t, "3 component(s)") && contains(t, "Fitted again") && contains(t, "do not carry over"), ...
    'the summary says why the ticks were cleared');
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@() st);
dlg.tick(2);
dlg.fitAgain();
check(isequal(dlg.remove(), 2) && contains(string(dlg.Ctl.Summary.Text), "same model"), ...
    'the same model (same key): the ticks kept');
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@fitFails);   % not @() error(...): asked for an output, that is "Too many output arguments"
dlg.tick(2);
dlg.fitAgain();
check(dlg.State.key == "modelA" && isequal(dlg.remove(), 2) ...
    && contains(string(dlg.Ctl.Message.Text), "did not converge"), 'a failed fit: the model and ticks kept, the reason shown');
gotPd = {};
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@(pd) fitWith(pd));
dlg.fitAgain();
check(numel(gotPd) == 1 && isempty(gotPd{1}) && dlg.State.key == "modelB", ...
    'a FitFcn of one argument gets the progress dialog (none while hidden)');
windows = {};

fprintf('\n== 8. what keeps Save off ==\n');
saved = {};
dlg = openDlg(st, Remove=[2 7], ReadFcn=@readX, OnSave=@onSave);
check(isequal(dlg.remove(), 2) && isequal(dlg.Missing, 7) && ~isempty(dlg.Problems) ...
    && contains(string(dlg.Ctl.Problems.Text), "7") && string(dlg.Ctl.Save.Enable) == "off", ...
    'Remove names component 7 of a 4-component model: in red, Save off');
dlg.save();
check(isempty(saved) && dlg.isOpen(), 'save() does nothing then');
dlg.tick(7, false);
check(isempty(dlg.Problems) && string(dlg.Ctl.Save.Enable) == "on" && isequal(dlg.remove(), 2) ...
    && string(dlg.Ctl.Problems.Text) == "", 'unticking 7 fixes it');
st0 = st;
st0.U = zeros(0, nG);
st0.A = zeros(nG, 0);
st0.nComponents = 0;
st0.rank = 0;
st0.measures = structfun(@(v) zeros(0, 1), M, 'UniformOutput', false);
dlg = openDlg(st0, ReadFcn=@readX, Rules=rules, OnSave=@onSave);
check(height(dlg.Ctl.Table.Data) == 0 && contains(string(dlg.Ctl.Problems.Text), "no components") ...
    && string(dlg.Ctl.Save.Enable) == "off", 'no components: in red, Save off');
threw = false;
try
    dlg.select(1);
    dlg.suggest();
    dlg.clear();
catch
    threw = true;
end
check(~threw && isempty(saved), 'no components: pick, Suggest and Clear do not error');
id = '';
try
    bad = ICAComponentsDialog(struct('U', 1), Visible=false);
    delete(bad);
catch ME
    id = ME.identifier;
end
check(strcmp(id, 'ICAComponentsDialog:BadState'), 'a state that is not one: ICAComponentsDialog:BadState');
windows = {};

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_ICAComponentsDialog:Failures', '%d checks failed.', nFail);
end


    function dlg = openDlg(state, varargin)
        %openDlg  The window on STATE, hidden, in an 8-channel recording of 20 s; deleted when WINDOWS is emptied.
        dlg = ICAComponentsDialog(state, varargin{:}, NumChannels=nRec, NumSamples=N, Dataset="rec1", Visible=false);
        windows{end + 1} = onCleanup(@() delete(dlg));
    end

    function X = readX(o, k)
        nReads = nReads + 1;
        X = Xall(o + (1:k), :);
    end

    function X = readFails(~, ~) %#ok<STOUT>
        error('test:ReadFails', 'the disk is gone');
    end

    function s = fitFails() %#ok<STOUT>
        error('test:Fit', 'the fit did not converge');
    end

    function onSave(r)
        saved{end + 1} = r;
    end

    function s = fitWith(pd)
        gotPd{end + 1} = pd;
        s = st2;
    end
end
