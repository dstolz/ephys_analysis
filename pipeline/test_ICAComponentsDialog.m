function test_ICAComponentsDialog()
%test_ICAComponentsDialog  The ICA components window (ICAComponentsDialog), built hidden and driven through its methods.
%   No fit: a state made by hand (known U, A, mean and measures; 6 of the
%   8 recording channels fitted, 4 components) and a ReadFcn over a
%   synthetic mixture (20 s at 1 kHz). Checks:
%     1. without a probe: nothing read until a component is picked (then
%        one stretch, kept for the next component); the table equals the
%        measures and the rules' suggestion; the summary (components,
%        channels, rank, how the choice came about, a fit kept though it
%        did not converge); the weights as stems
%     2. with a probe: the sites colored by the signed weight (red
%        positive, blue negative), the channels not fitted white
%     3. tick / clear / suggest change remove(); the summary's variance
%        share is the sum of varShare over the ticked components
%     4. the time course is (X(:, channels) - mean) * U(k, :)' at the
%        stretch's times; the spectrum is pwelch of it, on log axes; a
%        stretch given at open (Time, Window) and a new one (setStretch)
%     4b. OnChange is called after a tick, Suggest, Clear, a pick, Fit
%        again and once at close (Save, Cancel), with remove(), Selected
%        and isOpen() as they are then; an OnChange that errors is shown;
%        the window opens at Position, and OnClose gets where it was left,
%        once (Cancel, deleted); a Position that is not one, an OnClose
%        that errors: no error
%     5. a stretch past the end or before the start, a bad time, a ReadFcn
%        that errors, a read of the wrong size: a message, never an error
%     6. Save calls OnSave with the sorted ticks and closes; an OnSave
%        that errors keeps the window open; Cancel and closing call nothing
%     7. Fit again replaces the model and clears the ticks; the same model
%        (same key) keeps them; the choice the dataset then holds
%        (ChoiceFcn) is ticked; a failed fit keeps the model; a FitFcn of
%        one argument gets the (hidden: empty) progress dialog; the window
%        deleted or closed during the fit (then a model, or an error): no
%        error, the window left alone
%     8. a Remove naming a component the model lacks, a model with no
%        components: in red, Save off until fixed; a state that is not one
%     9. the weights panel's second view, the variance the ticked components
%        remove from each channel (channelShare): the title, the colors on
%        the probe, the stems without one, following every tick; a model
%        without channelShare says so; the spike band's share of the
%        component's power (SpikeBandShare) and the spectrum's title
%    9c. the Filter (the option, setFilter, setStretch's Filter): the time
%        course filtered over the stretch read with a margin (10 periods of
%        the lowest cut-off, none before the start or past the end), its
%        title; the spectrum filtered over the unfiltered one, the share
%        the unfiltered one's; a margin kept serves a narrower one, a wider
%        one reads again, the same filter draws nothing; [] unfiltered
%        again; a bad filter said (setFilter, setStretch) or an error (at
%        open)
%    10. Go to peak: the button with and without OnGoTo, on only while a
%        component is picked; goToPeak calls OnGoTo, shows its error
%   10b. Spectrum...: the button with and without OnSpectrum; openSpectrum
%        gives it the channel with the component's largest weight
%    11. the time panel's second view, the average around artifact onsets
%        (ArtifactsFcn): the mean against a recomputation, one read per
%        usable onset, kept across components, dropped by Fit again, at most
%        50 onsets, the notes when there is nothing to draw
%    12. the Spike band (%) column before Suggested; a neuron-like component
%        (icaSpikeLike) ticked: a warning, its cell amber, Save still on
%    13. a model fitted shank by shank (groups, group): the Shank column
%        after #, the summary and the weights' title name the shank (or the
%        channels off the probe), the amber cell follows its column; one
%        group, no column. Taper: the removed share per channel is
%        channelShare times the taper squared (colors, title),
%        RemovedShare each ticked varShare times what its taper leaves,
%        the summary names it; um 0 is no taper; setTaper on an open
%        window: all of these follow, the ticks and the component shown
%        kept, and [] takes the taper away
%    14. a model fitted over two or three shanks together: the Main shank (%)
%        column after #, each component's shank and share of the squared
%        weights, the channels off the probe "off", its sort order (shank,
%        then the largest share), kept by a tick; none for one shank
%   Every window is built hidden (Visible=false), never waiting on a person
%   (no uiwait, no alert), and deleted when its section ends.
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
lastRead = [];   % the offset and length readX was last asked for
saved = {};
gotPd = {};
asked = {};      % the channels OnSpectrum got (noteSpectrum)
seen = struct('remove', {}, 'selected', {}, 'open', {});   % what OnChange saw (noteChange)
closeSeen = {};                                              % what OnClose got (noteClose)
victim = [];                                                 % the window fitWhileGone deletes or closes
nChange = 0;                                                 % OnChange calls (countChange)
windows = {};    % an onCleanup per window: emptied at the end of each section, which deletes them

fprintf('\n== 1. without a probe: the table, the summary, no read until a component is picked ==\n');
nReads = 0;
dlg = openDlg(st, Remove=2, Source="manual", ReadFcn=@readX, Rules=rules);
check(isempty(dlg.Picker), 'no probe: no ProbePicker');
check(nReads == 0, 'nothing read while no component is picked');
check(string(dlg.Fig.WindowStyle) == "alwaysontop" && ~isfield(dlg.Ctl, 'Modal') ...
    && string(dlg.Fig.Visible) == "off", 'kept on top of the app, not modal (the app usable beside it), built hidden');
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
check(~contains(t, "did not converge"), 'summary: a fit that converged says nothing of it');
stU = st;
stU.converged = false;
dlgU = openDlg(stU, Remove=2, Source="manual", ReadFcn=@readX, Rules=rules);
tU = string(dlgU.Ctl.Summary.Text);
check(contains(tU, "kept though the fit did not converge") && contains(tU, "4 component(s) fitted on 6 channel(s)") ...
    && string(dlgU.Ctl.Save.Enable) == "on" && isempty(dlgU.Problems) && isequal(dlgU.remove(), 2), ...
    'a model kept though its fit did not converge (KeepUnconverged): the summary says so; it is reviewed and saved as any other');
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

% the R key flips Remove on the selected row, through the window's own key callback
press = @(d, key, mods) d.Fig.WindowKeyPressFcn(d.Fig, struct('Key', key, 'Modifier', {mods}));
press(dlg2, 'r', {});
check(isempty(dlg2.remove()) && contains(string(dlg2.Ctl.Message.Text), "Click a row first"), ...
    'R with no row selected: nothing ticked, the window says to click a row');
dlg2.select(2);
press(dlg2, 'r', {});
D = dlg2.Ctl.Table.Data;
check(isequal(dlg2.remove(), 2) && D.Remove(D.Component == 2) && contains(string(dlg2.Ctl.Summary.Text), "set by hand"), ...
    'R on the selected row ticks Remove, shown in the table, as set by hand');
press(dlg2, 'r', {'control'});
press(dlg2, 'x', {});
check(isequal(dlg2.remove(), 2), 'Ctrl+R and other keys leave the ticks alone');
press(dlg2, 'r', {});
check(isempty(dlg2.remove()) && dlg2.Selected == 2, 'R again unticks it; the row stays selected');
windows = {};

fprintf('\n== 4. the time course, the spectrum, the stretch ==\n');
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
check(~isfield(dlg.Ctl, 'LanesAxes') && ~isfield(dlg.Ctl, 'Time') && ~isfield(dlg.Ctl, 'Lanes') ...
    && ~isfield(dlg.Plots, 'Before'), 'no Before / after of its own: the caller draws what the ticks take out');
dlg.tick(1, false);
check(nReads == 1, 'ticks redraw nothing that reads');
dlg.setStretch(4, 1);
check(nReads == 2 && max(abs(dlg.Plots.TimeLine.XData(:) - (3500 + (0:999).') / Fs)) <= 1e-12, ...
    'a new time and window: one read, 3.5 to 4.5 s');
check(dlg.TimeSec == 4 && dlg.WindowSec == 1, 'TimeSec and WindowSec are the stretch');
nReads = 0;
dlgT = openDlg(st, ReadFcn=@readX, Time=4, Window=1);
dlgT.select(2);
check(nReads == 1 && dlgT.TimeSec == 4 && dlgT.WindowSec == 1 ...
    && max(abs(dlgT.Plots.TimeLine.XData(:) - (3500 + (0:999).') / Fs)) <= 1e-12, ...
    'Time and Window at open: the stretch the caller shows (3.5 to 4.5 s)');

fprintf('\n== 4b. OnChange, Position, OnClose ==\n');
seen = struct('remove', {}, 'selected', {}, 'open', {});
dlg = openDlg(st, ReadFcn=@readX, Rules=rules, OnSave=@onSave, FitFcn=@() st);
dlg.OnChange = @() noteChange(dlg);
dlg.tick(3);
check(numel(seen) == 1 && isequal(seen(1).remove, 3) && seen(1).open, 'a tick: OnChange, remove() already the new ticks');
dlg.select(2);
check(numel(seen) == 2 && isequal(seen(2).selected, 2), 'a pick: OnChange, Selected already the component');
dlg.suggest();
check(numel(seen) == 3 && isequal(seen(3).remove, rs), 'Suggest: OnChange');
dlg.clear();
check(numel(seen) == 4 && isempty(seen(4).remove), 'Clear: OnChange');
dlg.fitAgain();
check(numel(seen) == 5, 'Fit again: OnChange');
dlg.tick(1);
saved = {};
dlg.save();
check(numel(seen) == 7 && ~seen(7).open && isequal(saved{1}, 1), 'Save: OnSave, then OnChange once closed (isOpen false)');
seen = struct('remove', {}, 'selected', {}, 'open', {});
dlg = openDlg(st, ReadFcn=@readX);
dlg.OnChange = @() noteChange(dlg);
dlg.cancel();
check(numel(seen) == 1 && ~seen(1).open, 'Cancel: OnChange once closed');
dlg = openDlg(st, ReadFcn=@readX, OnChange=@() error('test:Draw', 'the plot is gone'));
threw = false;
try
    dlg.tick(2);
catch
    threw = true;
end
check(~threw && isequal(dlg.remove(), 2) && contains(string(dlg.Ctl.Message.Text), "the plot is gone"), ...
    'an OnChange that errors: the tick kept, the error shown, never thrown');
closeSeen = {};
p = fitToScreen([120 90 900 520]);
dlg = openDlg(st, ReadFcn=@readX, Position=p, OnClose=@(pos) noteClose(pos));
check(isequal(dlg.Fig.Position, p), 'Position: the window opens there');
q = fitToScreen([150 110 860 500]);
dlg.Fig.Position = q;   % as if moved and resized
dlg.cancel();
delete(dlg);
check(numel(closeSeen) == 1 && isequal(closeSeen{1}, q), ...
    'Cancel: OnClose once, with where the window was left (deleting it then calls nothing)');
closeSeen = {};
dlg = openDlg(st, ReadFcn=@readX, Position=p, OnClose=@(pos) noteClose(pos));
delete(dlg);
check(numel(closeSeen) == 1 && isequal(closeSeen{1}, p), 'the window deleted (as the app does): OnClose too');
dlgD = openDlg(st, ReadFcn=@readX);
dlg = openDlg(st, ReadFcn=@readX, Position=[1 2 3], OnClose=@(q) error('test:Close', 'the preferences are gone'));
check(isequal(dlg.Fig.Position, dlgD.Fig.Position), 'a Position that is not one: where it opens without one');
threw = false;
try
    dlg.cancel();
catch
    threw = true;
end
check(~threw && ~dlg.isOpen(), 'an OnClose that errors: the window closes all the same, no error');
windows = {};
dlg = openDlg(st, ReadFcn=@readX);

fprintf('\n== 5. what cannot be read: a message, never an error ==\n');
dlg.select(2);
dlg.setStretch(19.5, 2);
check(contains(dlg.ReadMessage, "past the end") && isempty(dlg.Plots.TimeLine), ...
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
% the choice the dataset holds after the fit (ChoiceFcn: under Selection "auto" a new model comes with new suggestions)
dlg = openDlg(st, Remove=2, Source="suggested", ReadFcn=@readX, FitFcn=@() st2, ChoiceFcn=@() deal([1 3], "suggested"));
dlg.fitAgain();
t = string(dlg.Ctl.Summary.Text);
check(dlg.State.key == "modelB" && isequal(dlg.remove(), [1 3]) && dlg.How == "suggested" ...
    && contains(t, "the choice the dataset holds for this model") && ~contains(t, "Not saved yet"), ...
    'a new model with new suggestions stored on the dataset: the window ticks them, and says every step removes them');
dlg.tick(3, false);
t = string(dlg.Ctl.Summary.Text);
check(isequal(dlg.remove(), 1) && dlg.How == "manual" && contains(t, "Not saved yet") ...
    && ~contains(t, "the choice the dataset holds"), 'a tick changed after that: a choice by hand, not saved yet');
dlg = openDlg(st, Remove=2, Source="manual", ReadFcn=@readX, FitFcn=@() st2, ChoiceFcn=@() deal([], ""));
dlg.fitAgain();
t = string(dlg.Ctl.Summary.Text);
check(isempty(dlg.remove()) && dlg.How == "none" && contains(t, "not reviewed yet") && ~contains(t, "the choice the dataset holds"), ...
    'a new model that voided a choice by hand (the dataset holds none): nothing ticked, not reviewed');
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@() st, ChoiceFcn=@() deal([1 4], "suggested"));
dlg.fitAgain();
t = string(dlg.Ctl.Summary.Text);
check(isequal(dlg.remove(), [1 4]) && dlg.How == "suggested" && contains(t, "same model.") && ~contains(t, "ticks are kept"), ...
    'the same model, suggestions stored since the window opened: ticked too');
dlg = openDlg(st, ReadFcn=@readX, FitFcn=@() st, ChoiceFcn=@() deal([1 4], "suggested"));
dlg.tick(2);
dlg.fitAgain();
t = string(dlg.Ctl.Summary.Text);
check(isequal(dlg.remove(), 2) && dlg.How == "manual" && contains(t, "ticks are kept") && contains(t, "Not saved yet"), ...
    'the same model, ticks changed by hand and not saved: kept');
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
% the window deleted or closed while FitFcn runs (the app switches dataset, loads a config, opens it again)
for how = ["delete", "cancel", "deleteThenFail"]
    nChange = 0;
    victim = openDlg(st, ReadFcn=@readX, FitFcn=@() fitWhileGone(how), OnChange=@() countChange());
    victim.tick(2);
    nChange = 0;
    threw = "";
    try
        victim.fitAgain();
    catch ME
        threw = string(ME.message);
    end
    switch how
        case "delete"
            check(threw == "" && ~isvalid(victim) && nChange == 0, ...
                'the window deleted during Fit again: fitAgain leaves it alone, no error, no OnChange');
        case "cancel"
            check(threw == "" && isvalid(victim) && ~victim.isOpen() && victim.State.key == "modelA" ...
                && isequal(victim.remove(), 2) && nChange == 1, ...
                'the window closed during Fit again: the new model not taken, no error, OnChange only for the close');
        otherwise
            check(threw == "" && ~isvalid(victim), ...
                'the window deleted during a Fit again that then fails: no error, no message on the deleted window');
    end
end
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

fprintf('\n== 9. the weights panel: variance removed per channel (ticked) ==\n');
dlg = openDlg(st, Probe=probe, ReadFcn=@readX);
check(dlg.WeightsMode == "weights" && string(dlg.Ctl.WeightsMode.Value) == "weights", ...
    'opens on the weights of the selected component');
dlg.showWeights("removed");
check(dlg.WeightsMode == "removed" && string(dlg.Ctl.WeightsMode.Value) == "removed" ...
    && contains(string(dlg.Ctl.WeightsTitle.Text), "does not hold"), ...
    'a model without channelShare: the removed view says it does not hold the shares');
dlg.showWeights("bogus");
check(dlg.WeightsMode == "removed" && string(dlg.Ctl.WeightsMode.Value) == "removed" ...
    && string(dlg.Ctl.Message.Text) ~= "", 'a mode that is not one: unchanged, a message');
dlg.showWeights("weights");
check(dlg.WeightsMode == "weights" && string(dlg.Ctl.WeightsMode.Value) == "weights" ...
    && contains(string(dlg.Ctl.WeightsTitle.Text), "Mixing weights"), 'back to the weights title');
windows = {};

cs = rand(nG, nC);
cs = cs ./ sum(cs, 2);                       % each channel's variance shared out over the components
stS = st;
stS.channelShare = cs;
v = sum(cs(:, [1 3]), 2);
[vmax, imax] = max(v);
dlg = openDlg(stS, Probe=probe, ReadFcn=@readX);
dlg.showWeights("removed");
check(contains(string(dlg.Ctl.WeightsTitle.Text), "No component ticked"), 'nothing ticked: nothing is removed');
dlg.tick([1 3]);
t = string(dlg.Ctl.WeightsTitle.Text);
check(contains(t, "Variance the 2 ticked") && contains(t, sprintf("largest %.0f%% on ch %d", 100 * vmax, ch(imax))), ...
    'a tick updates the panel at once: the title gives the largest share and its channel');
Sx = dlg.Picker.Sites;
C = dlg.Picker.siteColors();
cmap = blueWhiteRed(256);
want = cmap(round((v + 1) / 2 * 255) + 1, :);   % white 0 to red 1
[~, j] = ismember(ch, Sx.channel);
check(max(abs(C(j, :) - want), [], 'all') <= 1e-12 && isequal(C(ismember(Sx.channel, [4 7]), :), ones(2, 3)), ...
    'on the probe: the fitted channels colored by the removed share (white 0, red 1), the others white');
dlg.select(2);
check(dlg.WeightsMode == "removed" && contains(string(dlg.Ctl.WeightsTitle.Text), "Variance the 2 ticked") ...
    && isempty(dlg.Plots.Weights), 'picking a component keeps the removed view');
dlg.clear();
check(contains(string(dlg.Ctl.WeightsTitle.Text), "No component ticked"), 'Clear: back to nothing removed');
windows = {};

dlg = openDlg(stS, ReadFcn=@readX);
dlg.showWeights("removed");
dlg.tick([1 3]);
check(~isempty(dlg.Plots.Weights) && max(abs(dlg.Plots.Weights.YData(:) - 100 * v)) <= 1e-12 ...
    && isequal(dlg.Plots.Weights.XData(:), ch(:)) && isequal(dlg.Ctl.WeightAxes.YLim, [0 100]), ...
    'no probe: stems of the removed share (%) by fitted channel, 0 to 100');
dlg.select(2);
check(dlg.WeightsMode == "removed" && ~isempty(dlg.Plots.Weights) ...
    && max(abs(dlg.Plots.Weights.YData(:) - 100 * v)) <= 1e-12, 'picking a component keeps the stems');
dlg.clear();
check(contains(string(dlg.Ctl.WeightsTitle.Text), "No component ticked") ...
    && all(dlg.Plots.Weights.YData == 0), 'Clear: nothing removed, stems at 0');
dlg.showWeights("weights");
check(isequal(dlg.Plots.Weights.YData(:), A(:, 2)), 'back to the weights of the selected component');
windows = {};

fprintf('\n== 9b. the spike band''s share of the component''s power ==\n');
dlg = openDlg(st, ReadFcn=@readX);
check(isnan(dlg.SpikeBandShare), 'nothing selected: NaN');
dlg.select(2);
off = 9000; n = 2000;
s = (Xall(off + (1:n), ch) - mu) * U(2, :)';
[pxx, f] = pwelch(s, [], [], [], Fs);
want = bandpower(pxx, f, [300 500], "psd") / bandpower(pxx, f, [f(2) f(end)], "psd");
check(dlg.SpikeBandShare >= 0 && dlg.SpikeBandShare <= 1 && abs(dlg.SpikeBandShare - want) <= 1e-12, ...
    'SpikeBandShare: bandpower over 300-500 Hz (Fs / 2) of pwelch, over the whole without the DC bin');
check(contains(string(dlg.Ctl.SpectrumAxes.Title.String), "of its power at 300-500 Hz") ...
    && contains(string(dlg.Ctl.SpectrumAxes.Title.String), sprintf("%.0f%%", 100 * want)), ...
    'the spectrum''s title gives it');
dlg.setStretch(19.5, 2);
check(isnan(dlg.SpikeBandShare), 'a stretch that cannot be read: NaN again');
windows = {};

fprintf('\n== 9c. the Filter: the time course filtered, the spectrum over the unfiltered one ==\n');
lp = @(c) struct('Type', "lowpass", 'Cutoff', c);
comp2 = @(a, z) (Xall(a + 1:z, ch) - mu) * U(2, :)';   % component 2 over samples [a, z)
filt = @(y, type, c) EphysDataset().filterContinuous(y, Type=type, Cutoff=c, Order=4, Fs=Fs);
nReads = 0;
dlg = openDlg(st, ReadFcn=@readX, Filter=lp(50));
check(isequal(dlg.Filter, struct('Type', "lowpass", 'Cutoff', 50, 'Order', 4)), 'the option Filter, its Order filled in (4)');
dlg.select(2);
off = 9000; n = 2000; pad = 200;        % 10 periods of 50 Hz each side
y = comp2(off - pad, off + n + pad);
sF = filt(y, "lowpass", 50);
sF = sF(pad + (1:n));
sRaw = y(pad + (1:n));
L = dlg.Plots.TimeLine;
check(nReads == 1 && isequal(lastRead, [off - pad, n + 2 * pad]) && max(abs(L.YData(:) - sF)) <= 1e-9 * max(abs(sF)) ...
    && max(abs(L.XData(:) - (off + (0:n - 1).') / Fs)) <= 1e-12, ...
    'the time course: the component over the stretch and 200 samples each side (10 periods of 50 Hz), low-passed, cut to the stretch');
check(string(dlg.Ctl.TimeAxes.Title.String) == "Component 2: time course, low-passed at 50 Hz", 'its title names the filter');
[pxx, f] = pwelch(sRaw, [], [], [], Fs);
keep = f > 0 & pxx > 0;
[pf, ff] = pwelch(sF, [], [], [], Fs);
keepF = ff > 0 & pf > 0;
want = bandpower(pxx, f, [300 500], "psd") / bandpower(pxx, f, [f(2) f(end)], "psd");
check(max(abs(dlg.Plots.SpectrumLine.YData(:) - pf(keepF))) <= 1e-9 * max(pf) ...
    && max(abs(dlg.Plots.SpectrumUnfiltered.YData(:) - pxx(keep))) <= 1e-9 * max(pxx) ...
    && isequal(dlg.Plots.SpectrumUnfiltered.Color, [0.72 0.72 0.72]) && ~isempty(dlg.Ctl.SpectrumAxes.Legend) ...
    && abs(dlg.SpikeBandShare - want) <= 1e-12 ...
    && contains(string(dlg.Ctl.SpectrumAxes.Title.String), "of its unfiltered power at 300-500 Hz"), ...
    'the spectrum: the filtered one over the unfiltered one (light gray, a legend); the spike band share is the unfiltered one''s');
L = dlg.Plots.TimeLine;
dlg.setFilter(struct('Type', 'lowpass', 'Cutoff', 50, 'Order', 4));
check(isvalid(L) && dlg.Plots.TimeLine == L && nReads == 1, 'the same filter again: nothing drawn again');
dlg.setFilter(struct('Type', "highpass", 'Cutoff', 2));
pad = 5000;                             % 10 periods of 2 Hz
yW = comp2(off - pad, off + n + pad);
sH = filt(yW, "highpass", 2);
check(nReads == 2 && isequal(lastRead, [off - pad, n + 2 * pad]) ...
    && max(abs(dlg.Plots.TimeLine.YData(:) - sH(pad + (1:n)))) <= 1e-9 * max(abs(sH)) ...
    && string(dlg.Ctl.TimeAxes.Title.String) == "Component 2: time course, high-passed at 2 Hz", ...
    'setFilter: a filter that needs a wider margin reads again (5 s each side)');
dlg.setFilter(lp(50));
sL = filt(yW, "lowpass", 50);
check(nReads == 2 && max(abs(dlg.Plots.TimeLine.YData(:) - sL(pad + (1:n)))) <= 1e-9 * max(abs(sL)), ...
    'one that needs a narrower margin: the read kept serves (filtered over all of it)');
dlg.setFilter([]);
check(isempty(dlg.Filter) && nReads == 2 && max(abs(dlg.Plots.TimeLine.YData(:) - sRaw)) <= 1e-12 * max(abs(sRaw)) ...
    && string(dlg.Ctl.TimeAxes.Title.String) == "Component 2: time course" && isempty(dlg.Plots.SpectrumUnfiltered) ...
    && isempty(dlg.Ctl.SpectrumAxes.Legend) && contains(string(dlg.Ctl.SpectrumAxes.Title.String), "of its power at"), ...
    'setFilter([]): unfiltered again, from the read kept; one spectrum, no legend');
dlg.setFilter(lp(500));
check(isempty(dlg.Filter) && contains(dlg.Ctl.Message.Text, "below half the sample rate (500 Hz)"), ...
    'a cut-off at half the sample rate: said in the window, no filter taken');
dlg.setFilter(struct('Type', "bandpass", 'Cutoff', [50 10]));
check(isempty(dlg.Filter) && contains(dlg.Ctl.Message.Text, "[low high] for a band-pass"), 'a band the wrong way round: said');
nReads = 0;
dlg.setStretch(1, 2, Filter=struct('Type', "highpass", 'Cutoff', 2));
check(nReads == 1 && isequal(lastRead, [0, 2000 + 5000]) && dlg.TimeSec == 1 && dlg.Filter.Type == "highpass" ...
    && dlg.Ctl.Message.Text == "", ...
    'setStretch(T, W, Filter=F): the stretch and the filter in one read; no margin before the recording''s start');
dlg.setStretch(19, 2);
check(nReads == 2 && isequal(lastRead, [13000, 7000]) && dlg.Filter.Type == "highpass", ...
    'none past its end; setStretch without Filter keeps the filter');
dlg.setStretch(10, 2, Filter=lp(600));
check(dlg.TimeSec == 19 && dlg.Filter.Type == "highpass" && contains(dlg.Ctl.Message.Text, "below half"), ...
    'setStretch with a bad filter: said, nothing changes');
threw = "";
try
    openDlg(st, ReadFcn=@readX, Filter=struct('Type', "notch", 'Cutoff', 60));
catch ME
    threw = string(ME.identifier);
end
check(threw == "ICAComponentsDialog:BadFilter", 'a Filter that is not one at open: the error ICAComponentsDialog:BadFilter');
windows = {};

fprintf('\n== 10. Go to peak ==\n');
wentTo = [];
dlg = openDlg(st, ReadFcn=@readX);
check(string(dlg.Ctl.GoToPeak.Visible) == "off" && string(dlg.Ctl.GoToPeak.Text) == "Go to peak", ...
    'no OnGoTo: no Go to peak button');
dlg.select(2);
dlg.goToPeak();
check(isempty(wentTo) && string(dlg.Ctl.Message.Text) == "", 'no OnGoTo: goToPeak does nothing');
dlg = openDlg(st, ReadFcn=@readX, OnGoTo=@(k) noteGoTo(k));
check(string(dlg.Ctl.GoToPeak.Visible) == "on" && string(dlg.Ctl.GoToPeak.Enable) == "off", ...
    'an OnGoTo: the button shown, off until a component is picked');
dlg.goToPeak();
check(isempty(wentTo) && string(dlg.Ctl.Message.Text) == "Click a component in the table first.", ...
    'nothing selected: OnGoTo not called, the message says to pick one');
dlg.select(3);
check(string(dlg.Ctl.GoToPeak.Enable) == "on", 'a component picked: the button on');
dlg.goToPeak();
check(isequal(wentTo, 3) && string(dlg.Ctl.Message.Text) == "", 'goToPeak calls OnGoTo with the selected number, the message cleared');
dlg2 = openDlg(st, ReadFcn=@readX, FitFcn=@() st2, OnGoTo=@(k) noteGoTo(k));
dlg2.select(1);
dlg2.fitAgain();
check(string(dlg2.Ctl.GoToPeak.Enable) == "off", 'Fit again (a new model) leaves nothing selected: the button off again');
dlg = openDlg(st, ReadFcn=@readX, OnGoTo=@(k) error('test:Go', 'the recording is still being read'));
dlg.select(2);
threw = false;
try
    dlg.goToPeak();
catch
    threw = true;
end
check(~threw && string(dlg.Ctl.Message.Text) == "Go to peak: the recording is still being read", ...
    'an OnGoTo that throws: its message after "Go to peak: ", nothing thrown');
dlg = openDlg(st, ReadFcn=@readX);
dlg.OnGoTo = @(k) noteGoTo(k);
check(string(dlg.Ctl.GoToPeak.Visible) == "on", 'OnGoTo set after opening: the button appears');
windows = {};

fprintf('\n== 10b. Spectrum...: the channel carrying most of the component shown ==\n');
asked = {};
dlg = openDlg(st, ReadFcn=@readX, Rules=rules);
check(string(dlg.Ctl.Spectrum.Visible) == "off", 'no OnSpectrum: no button');
dlg = openDlg(st, ReadFcn=@readX, Rules=rules, OnSpectrum=@noteSpectrum);
dlg.openSpectrum();
dlg.select(3);
dlg.openSpectrum();
[~, iMost] = max(abs(A(:, 3)));
check(string(dlg.Ctl.Spectrum.Visible) == "on" && isequal(asked, {ch(1), ch(iMost)}), ...
    'the first channel fitted with no component shown, else the one with the largest weight');
windows = {};

fprintf('\n== 11. the average around artifact onsets ==\n');
iv = [0.01 0.2; 3 3.5; 6.2 6.4; 9 9.1; 12.5 13; 16 17];   % the first is too close to the start: skipped
dlg = openDlg(st, ReadFcn=@readX, ArtifactsFcn=@() iv);
check(dlg.TimeMode == "stretch" && string(dlg.Ctl.TimeMode.Value) == "stretch" && isempty(dlg.ArtifactAverage), ...
    'opens on the stretch''s time course');
dlg.select(2);
nReads = 0;
dlg.showTime("artifacts");
check(dlg.TimeMode == "artifacts" && string(dlg.Ctl.TimeMode.Value) == "artifacts", 'showTime: the mode and the list follow');
check(nReads == 5, 'one read per usable artifact (the one at the start skipped)');
want = avgAround(2, iv(2:end, 1));
AA = dlg.ArtifactAverage;
check(max(abs(AA.mean - want)) <= 1e-9 * max(abs(want)) && numel(AA.mean) == 150 ...
    && AA.n == 5 && AA.total == 6, 'the mean is the baseline-subtracted average of the component around the onsets');
check(abs(AA.t(1) + 0.05) < 1e-12 && AA.t(end) < 0.1 && AA.t(end) >= 0.099 - 1e-9 && all(AA.sem >= 0), ...
    'from -50 ms to just under 100 ms; the standard error is not negative');
check(contains(string(dlg.Ctl.TimeAxes.Title.String), "Component 2: average around 5 of 6 artifact onsets"), ...
    'the title says 5 of 6 when one was skipped');
L = dlg.Plots.TimeLine;
check(~isempty(L) && abs(L.XData(1) + 50) < 1e-9 && L.XData(end) < 100 && L.XData(end) >= 99 - 1e-9 ...
    && max(abs(L.YData(:) - AA.mean)) <= 1e-12 && string(dlg.Ctl.TimeAxes.XLabel.String) == "Time from artifact onset (ms)", ...
    'the line: the mean against milliseconds from the onset');
check(~isempty(dlg.Plots.SpectrumLine), 'the spectrum is still the stretch''s');
dlg.select(3);
want = avgAround(3, iv(2:end, 1));
check(nReads == 5 && max(abs(dlg.ArtifactAverage.mean - want)) <= 1e-9 * max(abs(want)) ...
    && contains(string(dlg.Ctl.TimeAxes.Title.String), "Component 3"), ...
    'another component: nothing read again, its own average');
before = nReads;
dlg.setStretch(5, 1);
check(nReads == before + 1 && dlg.TimeMode == "artifacts" && ~isempty(dlg.ArtifactAverage), ...
    'a new stretch: the stretch is read (for the spectrum), the average kept');
dlg.ArtifactsFcn = @() iv(2:3, :);
before = nReads;
dlg.setStretch(6, 1);
check(nReads == before + 3 && dlg.ArtifactAverage.n == 2 && dlg.ArtifactAverage.total == 2 ...
    && contains(string(dlg.Ctl.TimeAxes.Title.String), "average around 2 artifact onset(s)"), ...
    'a changed list: the average is worked out again (2 onsets and the stretch read), the title drops the "of"');
dlg.showTime("bogus");
check(dlg.TimeMode == "artifacts" && string(dlg.Ctl.TimeMode.Value) == "artifacts" && string(dlg.Ctl.Message.Text) ~= "", ...
    'a mode that is not one: unchanged, a message');
dlg.showTime("stretch");
check(dlg.TimeMode == "stretch" && string(dlg.Ctl.TimeMode.Value) == "stretch" && isempty(dlg.ArtifactAverage) ...
    && contains(string(dlg.Ctl.TimeAxes.Title.String), "time course") && max(dlg.Plots.TimeLine.XData) < 7.1, ...
    'back to the stretch''s time course');
windows = {};

dlg = openDlg(st, ReadFcn=@readX, FitFcn=@() st, ArtifactsFcn=@() iv);
dlg.select(2);
dlg.showTime("artifacts");
nReads = 0;
dlg.fitAgain();
check(nReads == 6 && ~isempty(dlg.ArtifactAverage), 'Fit again drops what was kept: the stretch and the 5 onsets are read again');
windows = {};

dlg = openDlg(st, ReadFcn=@readX);
dlg.select(2);
dlg.showTime("artifacts");
check(contains(axText(dlg.Ctl.TimeAxes), "No artifact periods yet") && isempty(dlg.ArtifactAverage), ...
    'no ArtifactsFcn: the note');
dlg.ArtifactsFcn = @() zeros(0, 2);
dlg.setStretch(10, 2);
check(contains(axText(dlg.Ctl.TimeAxes), "No artifact periods yet"), 'an empty list: the note');
dlg.ArtifactsFcn = @() [0.01 0.02; 19.99 20];
dlg.setStretch(10, 2);
check(contains(axText(dlg.Ctl.TimeAxes), "No artifact onset has 50 ms before it and 100 ms after it inside the recording."), ...
    'all at the recording''s edges: the note');
dlg.ArtifactsFcn = @ivFails;   % not @() error(...): asked for an output, that is "Too many output arguments"
dlg.setStretch(10, 2);
check(contains(axText(dlg.Ctl.TimeAxes), "the periods are gone"), 'an ArtifactsFcn that throws: its message in the plot, no error');
windows = {};

dlgE = openDlg(st, ReadFcn=@readFails, ArtifactsFcn=@() iv);
threw = false;
try
    dlgE.select(2);
    dlgE.showTime("artifacts");
catch
    threw = true;
end
check(~threw && contains(axText(dlgE.Ctl.TimeAxes), "the disk is gone") && contains(axText(dlgE.Ctl.TimeAxes), "Could not read"), ...
    'a ReadFcn that errors: the note says so, no error');
dlgB = openDlg(st, ReadFcn=@(o, k) zeros(k, 3), ArtifactsFcn=@() iv);
dlgB.select(2);
dlgB.showTime("artifacts");
check(contains(axText(dlgB.Ctl.TimeAxes), "The read gave 150 x 3"), 'a read of the wrong size: the note');
windows = {};

on80 = linspace(1, 18, 80).';
dlg = openDlg(st, ReadFcn=@readX, ArtifactsFcn=@() [on80, on80 + 0.01]);
dlg.select(1);
nReads = 0;
dlg.showTime("artifacts");
check(nReads == 50 && dlg.ArtifactAverage.n == 50 && dlg.ArtifactAverage.total == 80 ...
    && contains(string(dlg.Ctl.TimeAxes.Title.String), "average around 50 of 80 artifact onsets"), ...
    'more than 50 onsets: 50 spread over the list used, the "of" title');
windows = {};

fprintf('\n== 12. the Spike band (%%) column and the neuron warning ==\n');
dlg = openDlg(st, ReadFcn=@readX);
names = string(dlg.Ctl.Table.ColumnName);
vars = string(dlg.Ctl.Table.Data.Properties.VariableNames);
check(names(9) == "Spike band (%)" && names(10) == "Suggested" && vars(9) == "SpikeBand" && vars(10) == "Suggested", ...
    'the column sits just before Suggested');
check(all(isnan(dlg.Ctl.Table.Data.SpikeBand)) && isempty(dlg.SpikeLike) && isempty(dlg.Warnings), ...
    'a model without the measure: NaN, no neuron-like component, no warning');
dlg.tick(2);
check(isempty(dlg.Warnings) && string(dlg.Ctl.Warnings.Text) == "", 'ticking raises no warning then');
windows = {};

saved = {};
stB = st;
stB.measures.breadth = [0.9; 0.05; 0.9; 0.9];
stB.measures.spikeBand = [0.05; 0.9; 0.05; 0.05];
dlg = openDlg(stB, ReadFcn=@readX, OnSave=@onSave);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(max(abs(D.SpikeBand - [5; 90; 5; 5])) <= 1e-12, 'the column is 100 x measures.spikeBand');
check(isequal(dlg.SpikeLike, 2), 'SpikeLike: the component on few channels with most of its power in the spike band');
check(isempty(dlg.Warnings) && string(dlg.Ctl.Warnings.Text) == "", 'not ticked: no warning');
dlg.tick(1);
check(isempty(dlg.Warnings), 'a component that is not neuron-like ticked: no warning');
dlg.tick(2);
check(numel(dlg.Warnings) == 1 && contains(dlg.Warnings, "Component(s) 2 look like a neuron") ...
    && contains(string(dlg.Ctl.Warnings.Text), "Component(s) 2 look like a neuron rather than noise") ...
    && contains(string(dlg.Ctl.Warnings.Text), "Check What ICA removes"), 'ticked: the warning names it, the label shows it');
check(string(dlg.Ctl.Save.Enable) == "on" && isempty(dlg.Problems), 'a warning never turns Save off');
Dt = dlg.Ctl.Table.Data;
r = find(Dt.Component == 2);
SC = dlg.Ctl.Table.StyleConfigurations;
amber = false;
for i = 1:height(SC)
    if string(SC.Target(i)) == "cell" && any(ismember(SC.TargetIndex{i}, [r 9], 'rows'))
        amber = true;
    end
end
check(amber, 'its Spike band cell is amber');
dlg.tick(2, false);
check(isempty(dlg.Warnings) && string(dlg.Ctl.Warnings.Text) == "", 'unticked: the warning goes');
dlg.save();
check(numel(saved) == 1, 'Save works with a warning shown or not');
windows = {};

fprintf('\n== 13. a model fitted shank by shank; the distance taper ==\n');
stG = stB;                                     % components 1 and 3 on shank 1, 2 and 4 on shank 2
stG.groups = [1 2];
stG.group = [1; 2; 1; 2];
stG.channelGroup = [1 1 1 2 2 2];
dlg = openDlg(stG, ReadFcn=@readX, Rules=rules);
names = string(dlg.Ctl.Table.ColumnName);
vars = string(dlg.Ctl.Table.Data.Properties.VariableNames);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(numel(names) == 11 && names(3) == "Shank" && vars(3) == "Shank" && isequal(D.Shank, [1; 2; 1; 2]) ...
    && names(10) == "Spike band (%)" && names(11) == "Suggested" && numel(dlg.Ctl.Table.ColumnWidth) == 11, ...
    'a Shank column after #, each component''s shank; the other columns after it');
check(contains(string(dlg.Ctl.Summary.Text), "4 component(s) fitted on 6 channel(s), each of 2 shank(s) on its own"), ...
    'the summary: each shank fitted on its own');
dlg.select(2);
check(contains(string(dlg.Ctl.WeightsTitle.Text), "Component 2 (shank 2): mixing weight"), 'the weights'' title names the shank');
dlg.tick(2);
Dt = dlg.Ctl.Table.Data;
r = find(Dt.Component == 2);
SC = dlg.Ctl.Table.StyleConfigurations;
amber = false;
for i = 1:height(SC)
    if string(SC.Target(i)) == "cell" && any(ismember(SC.TargetIndex{i}, [r 10], 'rows'))
        amber = true;
    end
end
check(amber, 'the amber Spike band cell moves with its column (10th, after Shank)');
windows = {};
stG.groups = [1 NaN];
dlg = openDlg(stG, ReadFcn=@readX);
dlg.select(2);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(isequaln(D.Shank, [1; NaN; 1; NaN]) && contains(string(dlg.Ctl.Summary.Text), "(and the channels off the probe together)") ...
    && contains(string(dlg.Ctl.WeightsTitle.Text), "Component 2 (the channels off the probe)"), ...
    'the channels off the probe: Shank NaN, the summary and the title say so');
windows = {};
stG.groups = 1;
stG.group = ones(nC, 1);
dlg = openDlg(stG, ReadFcn=@readX);
check(~ismember("Shank", string(dlg.Ctl.Table.Data.Properties.VariableNames)) && numel(dlg.Ctl.Table.ColumnName) == 10, ...
    'one group: no Shank column');
windows = {};

tk = struct('um', 30, 'x', probe.xc, 'y', probe.yc);   % EphysDataset.icaTaperKey: every recording channel's site
[~, ~, ~, Tk] = icaProjection(stS, 1:nC, TaperUm=30, Positions=[probe.xc(ch).', probe.yc(ch).']);
vT = sum(cs(:, [1 3]) .* Tk(:, [1 3]).^2, 2);
[vmax, imax] = max(vT);
f = sum(A.^2 .* Tk.^2, 1) ./ sum(A.^2, 1);
dlg = openDlg(stS, Probe=probe, ReadFcn=@readX, Taper=tk);
dlg.tick([1 3]);
dlg.showWeights("removed");
t = string(dlg.Ctl.WeightsTitle.Text);
Sx = dlg.Picker.Sites;
C = dlg.Picker.siteColors();
want = cmap(round((vT + 1) / 2 * 255) + 1, :);
[~, j] = ismember(ch, Sx.channel);
check(isequal(dlg.Taper, tk) && any(Tk(:, [1 3]) < 0.5, 'all') && max(abs(C(j, :) - want), [], 'all') <= 1e-12 ...
    && contains(t, sprintf("largest %.0f%% on ch %d", 100 * vmax, ch(imax))) && contains(t, "with the 30 ") && contains(t, "m taper"), ...
    'Taper: the removed share per channel is channelShare times the taper squared (icaProjection), the title says so');
check(abs(dlg.RemovedShare - sum(M.varShare([1 3]) .* f([1 3]).')) <= 1e-15 && dlg.RemovedShare < sum(M.varShare([1 3])) ...
    && contains(string(dlg.Ctl.Summary.Text), "m distance taper: in full at a component's peak site"), ...
    'RemovedShare: each ticked component''s varShare times the share its taper leaves; the summary names the taper');
windows = {};
dlg = openDlg(stS, Probe=probe, ReadFcn=@readX, Taper=struct('um', 0, 'x', probe.xc, 'y', probe.yc));
dlg.tick([1 3]);
check(isempty(dlg.Taper) && abs(dlg.RemovedShare - sum(M.varShare([1 3]))) <= 1e-15 ...
    && ~contains(string(dlg.Ctl.Summary.Text), "taper"), 'Taper with um 0: no taper');
dlg.showWeights("removed");
dlg.select(2);
dlg.setTaper(tk);   % the app's Distance taper changed while the window is open
t = string(dlg.Ctl.WeightsTitle.Text);
C = dlg.Picker.siteColors();
check(isequal(dlg.Taper, tk) && abs(dlg.RemovedShare - sum(M.varShare([1 3]) .* f([1 3]).')) <= 1e-15 ...
    && contains(string(dlg.Ctl.Summary.Text), "m distance taper") && contains(t, "with the 30 ") ...
    && max(abs(C(j, :) - want), [], 'all') <= 1e-12 && isequal(dlg.remove(), [1 3]) && isequal(dlg.Selected, 2), ...
    'setTaper: the removed share, the summary and the removed view follow the new taper; the ticks and the component shown are kept');
dlg.setTaper([]);
check(isempty(dlg.Taper) && abs(dlg.RemovedShare - sum(M.varShare([1 3]))) <= 1e-15 ...
    && ~contains(string(dlg.Ctl.Summary.Text), "taper") && ~contains(string(dlg.Ctl.WeightsTitle.Text), "taper"), ...
    'setTaper([]): no taper again');
windows = {};

fprintf('\n== 14. the Main shank (%%) column ==\n');
two = probe;
two.kcoords = [1 1 1 1 2 2 2 2];   % fitted channels [1 2 3] on shank 1, [5 6 8] on shank 2
stM = st;
stM.A = [1 1 1 0 0 0; 0 0 0 1 1 1; 3 0 0 1 0 0; 1 1 1 1 1 1].';   % shares: 1: 100, 2: 100, 1: 90, 1: 50 (a tie: the first)
dlg = openDlg(stM, Probe=two, ReadFcn=@readX);
names = string(dlg.Ctl.Table.ColumnName);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(numel(names) == 11 && names(3) == "Main shank (%)" && numel(dlg.Ctl.Table.ColumnWidth) == 11 ...
    && isequal(string(D.MainShank), ["1: 100"; "2: 100"; "1: 90"; "1: 50"]), ...
    'two shanks fitted together: after #, each component''s main shank and its share of the squared weights');
S14 = sortrows(dlg.Ctl.Table.Data, 'MainShank');
check(isequal(S14.Component, [1; 3; 4; 2]), 'sorted by it: shank by shank, the largest share first within each');
dlg.tick(3);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(isequal(dlg.remove(), 3) && D.Remove(3) && string(D.MainShank(3)) == "1: 90", 'a tick keeps the column');
windows = {};
three = probe;
three.kcoords = [1 1 2 2 2 2 2 2];
three.connected = true(1, 8);
three.connected(8) = false;   % channel 8 off the probe
dlg = openDlg(stM, Probe=three, ReadFcn=@readX);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
check(string(D.MainShank(2)) == "2: 67" && string(D.MainShank(3)) == "1: 90", 'channels off the probe count in the total');
windows = {};
stO = stM;
stO.A(:, 2) = [0 0 0 0 0 1].';
dlg = openDlg(stO, Probe=three, ReadFcn=@readX);
D = sortrows(dlg.Ctl.Table.Data, 'Component');
S14 = sortrows(dlg.Ctl.Table.Data, 'MainShank');
check(string(D.MainShank(2)) == "off: 100" && S14.Component(end) == 2, 'mostly off the probe: "off", sorted last');
windows = {};
dlg = openDlg(st, Probe=probe, ReadFcn=@readX);
check(~ismember("MainShank", string(dlg.Ctl.Table.Data.Properties.VariableNames)) && numel(dlg.Ctl.Table.ColumnName) == 10, ...
    'one shank: no Main shank column');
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
        lastRead = [o, k];
        X = Xall(o + (1:k), :);
    end

    function noteSpectrum(c)
        asked{end + 1} = c;
    end

    function noteGoTo(k)
        wentTo = k;
    end

    function m = avgAround(k, onsets)
        %avgAround  Component K's mean around ONSETS (s), recomputed from the recording: 50 ms before to 100 ms after, baseline off.
        acc = 0;
        for o = reshape(onsets, 1, [])
            i0 = round((o - 0.05) * Fs);
            Sg = (Xall(i0 + (1:150), ch) - mu) * U(k, :).';
            acc = acc + (Sg - mean(Sg(1:50)));
        end
        m = acc / numel(onsets);
    end

    function t = axText(ax)
        %axText  The note drawn in axes AX, on one line.
        tx = findobj(ax.Children, 'Type', 'Text');
        t = "";
        if ~isempty(tx)
            t = replace(strjoin(strtrim(string(tx(1).String)), " "), newline, " ");
        end
    end

    function iv = ivFails() %#ok<STOUT>
        error('test:Iv', 'the periods are gone');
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

    function noteChange(d)
        %noteChange  An OnChange that keeps what the caller would read: remove(), Selected, isOpen().
        seen(end + 1) = struct('remove', d.remove(), 'selected', d.Selected, 'open', d.isOpen());
    end

    function noteClose(pos)
        closeSeen{end + 1} = pos;
    end

    function s = fitWith(pd)
        gotPd{end + 1} = pd;
        s = st2;
    end

    function s = fitWhileGone(mode)
        %fitWhileGone  A FitFcn during which the window goes: deleted, closed (Cancel) or deleted before an error.
        switch mode
            case "cancel"
                victim.cancel();
            otherwise
                delete(victim);
        end
        if mode == "deleteThenFail"
            error('test:Fit', 'the fit was stopped');
        end
        s = st2;
    end

    function countChange()
        nChange = nChange + 1;
    end
end
