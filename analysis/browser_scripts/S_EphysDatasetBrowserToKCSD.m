%% EphysDatasetBrowser to kCSD
% A post-processing script of the EphysDatasetBrowser (or run by hand with B in the
% workspace): it estimates the current source density (CSD) of the browser's
% signal along each shank of the probe with kCSD-python (kernel CSD:
% Potworowski, Jakuczun, Łęski & Wójcik 2012, Neural Comput 24:541;
% https://github.com/Neuroinflab/kCSD-python), in either of two ways:
%
%   1. Epochs: "Keep single trials" ticked, Compute, with a signal (LFP as a
%      rule) as the data. Each dataset's epochs are averaged per group and
%      arranged along the probe (epochMatrixCSD: a laminar profile per
%      shank, or per column of a shank; depths in mm below the top channel),
%      and the kCSD of every group's evoked potential is estimated at once
%      (kcsdEstimate). -> csdEpochs, one element per profile, with
%        pots [nChan x nTime x nGroups] V, the evoked potentials
%        csd  [nX x nTime x nGroups] uA/mm^3 on the grid (positive = source);
%             [nX x nY x nTime x nGroups] for a 2-D layout (opts.columns = "2d")
%        grid x (mm below the top channel); in 2-D, x (mm from the leftmost
%             channel) and y (mm below the top channel)
%        info lambd and R used, the cross-validation errors, potEst (the
%             potentials the estimate reproduces at the channels)
%   2. Whole sessions: "Load whole sessions" with a signal. Each session's
%      kept trials are cut in the browser's window around TrialOnset
%      (artifact-touching trials dropped), averaged per group and treated
%      the same (sessionDataCSD). -> csdSessions. A stretch of the whole
%      signal can be estimated too: kcsdEstimate(p.pos_mm, p.signal(:, i)).
%
% Either part runs when its data is there; the CSD the pipeline's Signals step saved
% (Data CSD) is left out, a current source density already (B.Results.CSD, B.Sessions
% with data "CSD": use it as it is). kCSD fits the potentials with a
% field of basis sources of width R and a ridge lambda, both picked here by
% leave-one-electrode-out cross-validation over `opts.rsPerSpacing` x the channel
% spacing and `opts.lambdas` (kCSD's cross_validate); the estimate is read off
% kCSD's grid, finer than the channels. A Python with numpy, scipy and kcsd
% is needed. kcsdEstimate finds one: this machine's preference (AppPrefs
% group "CSD", key KCSDPython: the pipeline app's CSD settings set it),
% then KCSD_PYTHON, MATLAB's pyenv, a miniconda3 / anaconda3 base install
% (yours, then all users' in %ProgramData%), then python on the PATH: the
% first that imports numpy, scipy and kcsd. kcsd itself comes from the
% preference KCSDFolder (a kCSD-python checkout), else a kCSD-python
% checkout beside this repository's folder, else the kcsd installed in that
% Python. opts.kcsdPython / opts.kcsdSource name them by hand instead.
% Units are kCSD's: mm, mV (converted here) and S/m.

if ~exist('B', 'var') || ~isa(B, 'EphysDatasetBrowser')
    error('B is not a EphysDatasetBrowser: run this from the browser (Post-processing script), or set B = EphysDatasetBrowser.open(root) first.');
end
opts = struct();                    % the settings, noted whole in each dataset's manifest
opts.kcsdPython = "";                    % python.exe with kcsd ("" = found: the KCSDPython preference, KCSD_PYTHON, pyenv, conda, PATH)
opts.kcsdSource = "";                    % a kCSD-python checkout to import kcsd from ("" = the KCSDFolder preference, a
                                         % kCSD-python beside the repository, else the kcsd installed in that Python)
opts.outDir = "";                        % a folder to save <dataset>_kcsd_*.mat in; "" keeps them in the workspace only
opts.columns = "auto";                   % laminarColumns: "auto" (one 1-D profile per shank when its depths are distinct,
                                         % else per x column) | "separate" | "merged" | "2d" (KCSD2D over a shank's x and depth)
opts.shanks = [];                        % the shanks to use ([] = all)
opts.sessionAlign = "TrialOnset";        % whole sessions: the trial column the kept trials are cut around (digital clock)
opts.sigma = 0.3;                        % S/m, the tissue's conductivity
opts.rsPerSpacing = [1 2 3 4];           % basis widths R cross-validated, in channel spacings ([] = kCSD's R_init, 0.23 mm)
opts.lambdas = [0 logspace(-8, -1, 15)]; % ridges cross-validated ([] = kCSD's own 1e-2 .. 1e-25 and 0)
opts.crossValidate = true;               % false: R = rsPerSpacing(1) spacings, lambda = 0, no search
opts.gdx = [];                           % mm, the grid step ([] = 1% of the span)
opts.extMm = 0;                          % mm, how far the estimate extends past the end channels
opts.plotGroup = [];                     % the group drawn in the detail figure ([] = the first with epochs)

%% 1. Epochs (R.epochs): the evoked potential of each group, per shank profile
R = B.Result;
csdEpochs = struct([]);
if ~isempty(R) && isfield(R, 'epochs') && ~isempty(R.epochs) && R.rowKind == "channel" && ~ismember("CSD", string(R.settings.data))   % (a CSD result is one already)
    csdEpochs = epochMatrixCSD(R, Columns=opts.columns, Shanks=opts.shanks);
end

%% 2. Whole sessions (B.Sessions): the kept trials in the browser's window
S = B.Sessions;
csdSessions = struct([]);
win = B.Settings.window;
if ~isempty(S)
    S = S(arrayfun(@(D) ~isempty(D.signal) && D.data ~= "CSD", S));   % spikes or "Trials Only" bring no signal; the saved CSD is one already
end
if ~isempty(S)
    csdSessions = sessionDataCSD(S, Window=[win.pre win.post], Align=opts.sessionAlign, Columns=opts.columns, Shanks=opts.shanks, ...
        Statistic=B.Settings.signal.statistic);
end

if isempty(csdEpochs) && isempty(csdSessions)
    error(['Nothing to estimate: Compute a signal (LFP) with "Keep single trials" ticked (B.Result.epochs), ' ...
        'or "Load whole sessions" of a signal (B.Sessions). The CSD the Signals step saved (Data CSD) is ' ...
        'a current source density already: this script estimates one from potentials, so it leaves that out.']);
end

%% The kCSD of every profile, in one Python run
% (Python starts and imports kcsd once, not once per shank)
kcsdAll = kcsdOf({csdEpochs, csdSessions}, opts);
csdEpochs = kcsdAll{1};
csdSessions = kcsdAll{2};
if ~isempty(csdEpochs)
    fprintf('csdEpochs: %d profile(s) of %d dataset(s), %s\n', numel(csdEpochs), numel(unique([csdEpochs.key])), R.labels.description);
end
if ~isempty(csdSessions)
    fprintf('csdSessions: %d profile(s) of %d session(s), %d trial(s) in [%g %g] s around %s\n', numel(csdSessions), ...
        numel(S), sum(arrayfun(@(p) numel(p.trial), csdSessions)), win.pre, win.post, opts.sessionAlign);
end

profiles = [num2cell(csdEpochs(:)); num2cell(csdSessions(:))];   % every profile, the epochs' first
for c = profiles.'
    p = c{1};
    fprintf('  %s shank %d: %d channels, %.3g mm apart, %d-D; R = %.3g mm, lambda = %.3g, %d sources, %.1f s; groups: %s\n', ...
        p.name, p.shank, numel(p.rows), p.h_mm, p.dim, p.info.R, p.info.lambd, p.info.nSources, p.info.seconds, ...
        strjoin(string(p.groupLabels(:).') + " (n = " + string(p.nEpochs(:).') + ")", ", "));
end

if opts.outDir ~= ""
    saveProfiles(csdEpochs, opts.outDir, "_kcsd_epochs.mat");
    saveProfiles(csdSessions, opts.outDir, "_kcsd_session.mat");
end

% note it in each dataset's manifest (custom.browser_kcsd)
holds = @(P, key) ~isempty(P) && any([P.key] == key);   % (an empty part has no key field)
for key = unique(cellfun(@(c) string(c.key), profiles)).'
    B.noteInManifest(key, "kcsd", opts, epochs=holds(csdEpochs, key), sessions=holds(csdSessions, key));
end

%% Plots
% The first profile: the LFP of one group, its kCSD, the fit at the channels
% (measured against reproduced potentials) and the cross-validation error
% over lambda for each R; then the kCSD of every group of every profile of
% the first dataset, with the potentials overlaid. A 2-D layout is drawn
% averaged over x, with a map of the layout at the time of the largest |CSD|.
p = profiles{1};
g = opts.plotGroup;
if isempty(g); g = find(p.nEpochs > 0, 1); end
hasCV = ~isempty(p.info.cv);
fig = figure('Name', sprintf('%s shank %d: kCSD (%s)', p.name, p.shank, string(p.groupLabels(g))), ...
    'Color', 'w', 'Position', [80 80 1250 420]);
tl = tiledlayout(fig, 1, 3 + hasCV + (p.dim == 2), 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(tl);
drawDepthImage(ax, p.t, p.depth_mm, p.pots(:, :, g) * 1e6, 'LFP', '\muV', parula(256));
ax = nexttile(tl);
drawDepthImage(ax, p.t, gridDepths(p), laminar(p.csd, p.dim, g), sprintf('kCSD (R = %.3g mm, lambda = %.2g)', p.info.R, p.info.lambd), ...
    '\muA/mm^3', blueWhiteRed(256));
overlayTraces(ax, p.t, p.depth_mm, p.pots(:, :, g), p.h_mm);
ax = nexttile(tl);
meas = p.pots(:, :, g) * 1e6; fit = p.info.potEst(:, :, g) * 1e6;
scale = 0.45 * p.h_mm / max(abs(meas(:)), [], 'omitnan');
hM = plot(ax, p.t, (p.depth_mm - scale * meas).', 'k'); hold(ax, 'on');
hF = plot(ax, p.t, (p.depth_mm - scale * fit).', 'r:', 'LineWidth', 1); hold(ax, 'off');
set(ax, 'YDir', 'reverse'); ylim(ax, [min(p.depth_mm) - p.h_mm, max(p.depth_mm) + p.h_mm]);
xlabel(ax, 'Time from the event (s)'); ylabel(ax, 'Depth below the top channel (mm)');
rFit = corrcoef(meas(:), fit(:), 'Rows', 'complete');
title(ax, sprintf('Fit at the channels (r = %.3f)', rFit(1, 2)));
legend(ax, [hM(1) hF(1)], {'measured', 'reproduced'}, 'Location', 'southoutside', 'Orientation', 'horizontal');
if hasCV
    ax = nexttile(tl);
    cv = p.info.cv;
    l = cv.lambdas; l(l == 0) = min(l(l > 0)) / 10;      % lambda 0 drawn a decade below the smallest
    semilogx(ax, l, cv.errors.', '-o');
    legend(ax, "R = " + string(round(cv.Rs, 3)) + " mm", 'Location', 'best');
    xline(ax, max(p.info.lambd, min(l)), ':', 'HandleVisibility', 'off');
    grid(ax, 'on');
    xlabel(ax, '\lambda'); ylabel(ax, cv.criterion); title(ax, 'Cross-validation');
end
if p.dim == 2
    ax = nexttile(tl);
    X = p.csd(:, :, :, g);
    [~, iPeak] = max(max(abs(reshape(X, [], size(X, 3))), [], 1));
    imagesc(ax, p.grid.x, p.grid.y, squeeze(X(:, :, iPeak)).');
    set(ax, 'YDir', 'reverse'); axis(ax, 'equal'); axis(ax, 'tight');
    cl = max(abs(X(:))); if cl > 0; clim(ax, [-cl cl]); end
    colormap(ax, blueWhiteRed(256)); colorbar(ax);
    hold(ax, 'on'); plot(ax, p.pos_mm(:, 1), p.pos_mm(:, 2), 'k.'); hold(ax, 'off');
    xlabel(ax, 'x (mm)'); ylabel(ax, 'Depth (mm)'); title(ax, sprintf('Layout at t = %.3f s', p.t(iPeak)));
end
title(tl, sprintf('%s, shank %d, %s (n = %d): %s', p.name, p.shank, string(p.groupLabels(g)), p.nEpochs(g), p.cfg.data), ...
    'Interpreter', 'none');

own = profiles(cellfun(@(q) q.key == p.key, profiles));
nG = max(cellfun(@(q) numel(q.groupLabels), own));   % a session's groups are its own, a result's the union
fig = figure('Name', sprintf('%s: kCSD per group', p.name), 'Color', 'w', ...
    'Position', [120 120 300 * nG 360 * numel(own)]);
tl = tiledlayout(fig, numel(own), nG, 'TileSpacing', 'compact', 'Padding', 'compact');
for i = 1:numel(own)
    q = own{i};
    for g = 1:nG
        ax = nexttile(tl);
        if g > numel(q.groupLabels); axis(ax, 'off'); continue; end
        if q.nEpochs(g) == 0
            title(ax, string(q.groupLabels(g)) + ": no epochs"); axis(ax, 'off'); continue
        end
        drawDepthImage(ax, q.t, gridDepths(q), laminar(q.csd, q.dim, g), ...
            sprintf('shank %d, %s (n = %d)', q.shank, string(q.groupLabels(g)), q.nEpochs(g)), '\muA/mm^3', blueWhiteRed(256));
        overlayTraces(ax, q.t, q.depth_mm, q.pots(:, :, g), q.h_mm);
    end
end
title(tl, sprintf('%s: kCSD of the %s, traces = the potentials', p.name, p.cfg.data), 'Interpreter', 'none');

%% Local functions
function Ps = kcsdOf(Ps, opts)
% Add csd, grid and info (kcsdEstimate) to every laminar profile of the struct arrays in the cell Ps,
% all of them in one kcsdEstimate call: one Python start, whatever the number of shanks
pos = cell(0, 1); pots = cell(0, 1);
per = struct('Rs', {}, 'RInit', {});                    % what differs from profile to profile: the basis width
where = zeros(0, 2);                                    % each profile's place in Ps
for s = 1:numel(Ps)
    for i = 1:numel(Ps{s})
        p = Ps{s}(i);
        % pos_mm: depths for a 1-D profile; x from the leftmost channel and depth for a 2-D layout
        pos{end + 1, 1} = p.pos_mm; pots{end + 1, 1} = p.pots; where(end + 1, :) = [s i]; %#ok<AGROW>
        Rs = opts.rsPerSpacing * p.h_mm;                % basis widths in channel spacings
        if opts.crossValidate
            per(end + 1, 1) = struct('Rs', Rs, 'RInit', []); %#ok<AGROW>
        else
            per(end + 1, 1) = struct('Rs', [], 'RInit', Rs(1:min(1, end))); %#ok<AGROW>
        end
    end
end
if isempty(pos); return; end
args = {'Sigma', opts.sigma, 'Python', opts.kcsdPython, 'Source', opts.kcsdSource, 'PerProfile', per};
if ~isempty(opts.gdx); args = [args {'Gdx', opts.gdx, 'Gdy', opts.gdx}]; end   % Gdy is ignored for a 1-D profile
if opts.extMm > 0; args = [args {'ExtX', opts.extMm, 'ExtY', opts.extMm}]; end
if opts.crossValidate
    if ~isempty(opts.lambdas); args = [args {'Lambdas', opts.lambdas}]; end
    args = [args {'CrossValidate', true}];
end
[csd, grid, info] = kcsdEstimate(pos, pots, args{:});
for j = 1:size(where, 1)
    Ps{where(j, 1)}(where(j, 2)).csd = csd{j};
    Ps{where(j, 1)}(where(j, 2)).grid = grid{j};
    Ps{where(j, 1)}(where(j, 2)).info = info{j};
end
end

function X = laminar(csd, dim, g)
% The depth x time image of group g: a 2-D estimate averaged over x
if dim == 2
    X = squeeze(mean(csd(:, :, :, g), 1));     % [nY x nTime]
else
    X = csd(:, :, g);
end
end

function z = gridDepths(p)
% The depths of laminar's rows, mm below the top channel: the grid's y in 2-D (its x runs across the shank)
if p.dim == 2; z = p.grid.y; else; z = p.grid.x; end
end

function saveProfiles(P, outDir, suffix)
% One file per dataset holding its profiles, without the whole session's signal
if isempty(P); return; end
for key = unique([P.key])
    profiles = P([P.key] == key);
    if isfield(profiles, 'signal'); profiles = rmfield(profiles, 'signal'); end
    save(fullfile(outDir, profiles(1).name + suffix), 'profiles', '-v7.3');
end
end

function drawDepthImage(ax, t, z, X, name, unitText, cmap)
imagesc(ax, t, z, X);
set(ax, 'YDir', 'reverse');
cl = max(abs(X(:)), [], 'omitnan');
if isfinite(cl) && cl > 0; clim(ax, [-cl cl]); end
colormap(ax, cmap);
cb = colorbar(ax); cb.Label.String = unitText;
xline(ax, 0, 'k--');
xlabel(ax, 'Time from the event (s)'); ylabel(ax, 'Depth below the top channel (mm)');
title(ax, name, 'Interpreter', 'none');
end

function overlayTraces(ax, t, depth, pots, h)
% The channels' potentials as lines at their depths, 0.45 spacings tall at most
scale = 0.45 * h / max(abs(pots(:)), [], 'omitnan');
if ~isfinite(scale); return; end
hold(ax, 'on');
plot(ax, t, (depth - scale * pots).', 'k', 'LineWidth', 0.5);
hold(ax, 'off');
ylim(ax, [min(depth) - h, max(depth) + h]);
end
