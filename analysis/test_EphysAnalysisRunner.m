function test_EphysAnalysisRunner()
%test_EphysAnalysisRunner  Verification suite for the runner, exports, reports and scripts.
%   Over a small synthetic project run through the pipeline, a config of
%   figures (a raster + PSTH card per unit, an LFP trace per channel, a
%   probe map and a heat map of the dataset, two that every dataset skips
%   -- an SPIKE extract none has, a line none has -- and a disabled one):
%   plan() and its skip reasons, from cheap facts only; run() writing PNG
%   + SVG files, one per observation, named by the pattern, an HTML report
%   with embedded PNGs and a multi-page PDF (title, summary and figure
%   pages in order), both made from the pages as they were drawn so each
%   page is drawn once, leaving no figure open, with percent-encoded
%   links; the run record (schema ephys-analysis-run/2: figures and
%   sessionFigures); Overwrite off; run(Figures=) alone; cancel() between
%   observations, from the progress and from inside a compute (PollFcn:
%   computeFigure's checkpoints); driven synthetic units firing more in
%   the stimulus window; script equivalence -- the compact and the
%   standalone script, run into separate roots, pass checkcode and write
%   the same figures (pixel for pixel), the same HTML report (timestamps,
%   image bytes and the config aside) and the same PDF pages; a failing
%   export closing its page in the runner and the standalone script; unit
%   waveforms (templates without the sorted .bin, spikes cut from a
%   planted one and cached, detections' saved waveforms); one figure per
%   trial group (perGroup); a report per dataset (PerDataset); one
%   observation (run(Observation=): the unit on its own figure, its
%   channel on the LFP one, the dataset's figures drawn for the dataset, a
%   figure across sessions skipped and said so; figureObservations' match
%   of a channel, of every trial group and of the dataset); Report.Order
%   (validated; by unit: the entries' observation keys, reportGroups, the
%   HTML's headings and contents and the PDF's page order and listing,
%   against the order by figure); Report.FiguresPerPage (validated;
%   reportPageLayout's arrangements, reportSheets' grouping, the PDF's
%   pages tiled on letter sheets with their text, the HTML's tiles); and a
%   session figure (the card across both datasets): one plan row, a page
%   per matched site in the sessions folder, the "Across sessions" report
%   entry with its caption (and its own <FileName>_sessions report with
%   PerDataset), the run record, the data file with Export.Data.Enabled,
%   Overwrite off, a cancel between observations, and the standalone
%   script (figureSessionCompute) writing the same pixels; a trial
%   figure (trialDist): its caption's statistics (trialStatsText) and, as
%   a session figure, its data file with both sessions' merged values; a
%   run that keeps the config it started with while Config is set from its
%   ProgressFcn (a figure renamed, other folders: both datasets, the report
%   and the run record are the started config's); Overwrite off with a
%   report (the file on disk kept, the report embedding this run's drawing,
%   the kept file said so in the row, the entry and the HTML); a
%   folders-mode selection (the folders it names; a project's keys saved
%   before folders mode had ticks, which run every folder, warned and
%   listed by validate); a run that
%   throws while it writes its PDF report (the error reaching the caller,
%   the HTML written before it in ReportFiles, the run record written with
%   outcome "failed" and the error); a plot design chosen and a look
%   remembered while a run goes (its pages drawn in the looks it started
%   with); a figure that fails or is canceled after its first page was
%   written (its row listing that page's file; a failed figure's report
%   entry that cannot be added said in its row, not thrown; a LogFcn that
%   throws, a warning, also on the run's "Canceled." line; a page whose
%   PDF page fails after its file was written, that file in the error
%   row, and in a session figure's canceled row); two datasets' pages with
%   one file name (the first written, the second neither "kept" nor
%   written over, with Export.Overwrite off and on, by the run and by the
%   standalone script); a dataset that cannot be read ("error" rows, the
%   run going on, left out of a "batch" y range); two datasets of one name
%   with a report each (the second's "_2").
%
%   Usage:  test_EphysAnalysisRunner

here = fileparts(mfilename('fullpath'));
repo = fileparts(here);
addpath(here);
addpath(fullfile(repo, 'pipeline'));
addpath(repo);
addpath(genpath(fullfile(repo, 'vendor')));

root = fullfile(tempdir, sprintf('AnaRunner_test_%s', datestr(now, 'yyyymmdd_HHMMSSFFF'))); %#ok<TNOW1,DATST>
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
isErr = @(m) arrayfun(@(x) startsWith(x.id, 'SYNER') || contains(x.message, 'Parse error'), m);

fprintf('\n== 0. fixture ==\n');
F = makeAnalysisFixture(string(root), Scenarios=["clean" "late-start"], NumTrials=12);
names = F.names;
check(numel(names) == 2, 'two datasets run through the pipeline');

cfg = EphysAnalysisConfig();
cfg.Name = "runner test";
cfg.Source.Root = F.proj;
cfg.Defaults.EventRef.line = "Stim";
cfg.Defaults.Window = struct('mode', "fixed", 'pre', -0.2, 'post', 0.8, 'stop', []);
cfg.Defaults.Selection.groupBy = "Depth";
cfg = cfg.addFigure("rasterPsth", Id="card");
cfg.Figures(1).observe.units.maxUnits = 2;
cfg.Figures(1).panels(2).options.bins = struct('BinSec', 0.02, 'SmoothSec', 0.02);
cfg = cfg.addFigure("continuous", Id="lfp");
cfg.Figures(2).observe.channels = [1 2];
cfg.Figures(2).window = struct('mode', "fixed", 'pre', -0.1, 'post', 0.4, 'stop', []);
cfg = cfg.addFigure("probemap", Id="map");
cfg.Figures(3).panels(1).layers(1).source = "detected";
cfg = cfg.addFigure("heatmap", Id="heat");
cfg.Figures(4).panels(1).layers(1).source = "detected";
cfg = cfg.addFigure("continuous", Id="spike_band");
cfg.Figures(5).observe.data = "SPIKE";
cfg.Figures(5).panels(1).layers(1).source = "SPIKE";
cfg = cfg.addFigure("rasterPsth", Id="no_line");
cfg.Figures(6).ref = EphysAnalysisConfig.normalizeSection("EventRef", struct('line', "Nope"));
cfg = cfg.addFigure("waveforms", Id="off");
cfg.Figures(7).enabled = false;
nOn = numel(cfg.enabledFigures());
outMain = fullfile(root, 'outMain');
cfg.Export.Formats = ["png" "svg"];
cfg.Export.Folder = fullfile(outMain, "{Name}");
cfg.Export.Dpi = 50;
cfg.Export.FigureSizeCm = [12 8];
cfg.Report.Format = "both";
cfg.Report.Folder = outMain;
cfg.Report.Dpi = 40;
I = cfg.validate();
check(~any(I.Severity == "error") && nOn == 6, 'the test config (six enabled figures, one disabled) validates');

fprintf('\n== 1. plan ==\n');
r = EphysAnalysisRunner(cfg, LogFcn=[]);
check(isequal(r.Names, names) && numel(r.Outputs) == 2 && all(r.Keys == F.keys), 'the runner finds both datasets by key');
T = r.plan();
check(height(T) == 2 * numel(cfg.Figures) && all(T.Kind == "figure") ...
    && all(T.Source(T.Plot == "card") == "unit") && all(T.Source(T.Plot == "lfp") == "channel") ...
    && all(T.Source(T.Plot == "map") == "dataset"), ...
    'plan: one row per dataset and figure, Kind "figure", Source the observe kind');
check(all(T.Reason(T.Plot == "spike_band") == "no SPIKE extract") && all(T.Reason(T.Plot == "no_line") == "no line Nope") ...
    && all(T.Reason(T.Plot == "off") == "disabled") && all(T.Enabled(~ismember(T.Plot, ["spike_band" "no_line" "off"]))), ...
    'plan: a missing SPIKE extract, a missing line and a disabled figure are the only skips');
TFp = r.plan(Figures=string.empty(1, 0));
TFf = r.plan(Figures="map");
check(height(TFp) == 0 && height(TFf) == 2 && all(TFf.Plot == "map"), 'plan: Figures=string.empty(1, 0) lists none; Figures="map" only that figure');
src = r.source(1);
check(isstruct(src) && src.name == names(1) && r.Sources.isKey(char(F.keys(1))), 'source() loads and caches a dataset');
% plan loads no bulk data: with the LFP file moved away after the source is read, a channel figure still plans
rL = EphysAnalysisRunner(cfg, LogFcn=[]);
srcL = rL.source(1);
rL.Outputs(1).clearCache();
lfpFile = srcL.outputs.signalFile("LFP");
movefile(lfpFile, lfpFile + ".away");
restoreLfp = onCleanup(@() movefile(lfpFile + ".away", lfpFile));
TL = rL.plan(Datasets=1, Figures=["lfp" "card" "map"]);
clear restoreLfp
check(isfile(lfpFile) && height(TL) == 3 && all(TL.Reason == "") && all(TL.Enabled), ...
    sprintf('plan decides a figure from cheap facts: no extract or spikes are loaded (the LFP file was away; reasons: %s)', strjoin("""" + TL.Reason + """", ", ")));
obsCard = cell(1, 2);
nObs = zeros(1, 2);
for k = 1:2
    obsCard{k} = figureObservations(r.source(k), cfg.figureFor("card"));
    nObs(k) = height(obsCard{k});
end
check(all(nObs == 2), sprintf('the card observes maxUnits = 2 units per dataset (%s)', mat2str(nObs)));

fprintf('\n== 2. run: figure files, HTML and PDF reports, the run record ==\n');
nFig = numel(findall(groot, 'Type', 'figure'));
made = 0;   % the figures the run creates
    function countFigure(~, ~)
        made = made + 1;
    end
oldCreate = get(groot, 'DefaultFigureCreateFcn');
set(groot, 'DefaultFigureCreateFcn', @countFigure);
heardF = zeros(0, 1); heardM = strings(0, 1);   % what ProgressFcn hears
    function onRunProgress(f, m)
        heardF(end+1, 1) = f; heardM(end+1, 1) = m;
    end
r.ProgressFcn = @onRunProgress;
R = r.run();
r.ProgressFcn = [];
set(groot, 'DefaultFigureCreateFcn', oldCreate);
check(numel(findall(groot, 'Type', 'figure')) == nFig, 'the run leaves no figure open');
isRep = startsWith(heardM, "Writing the report: ");
check(any(heardM == "Writing the report: section 2/2") && any(heardM == "Writing the report: page 3/3") ...
    && any(startsWith(heardM, "Writing the report: joining")) && all(heardF(isRep) >= 2/3 - 1e-12) ...
    && all(diff(heardF) >= -1e-12) && heardF(end) == 1 && heardM(end) == "Done", ...
    sprintf(['ProgressFcn hears the report''s sections and pages in its own last third of the run (two datasets, ' ...
    'one report), the fraction never going back (%d calls, %d while writing the report)'], numel(heardF), nnz(isRep)));
done = R(R.Status == "done", :);
check(height(R) == 2 * nOn && height(done) == 2 * (nOn - 2) && all(R.Kind == "figure") ...
    && all(R.Status(ismember(R.Plot, ["spike_band" "no_line"])) == "skipped") && ~any(R.Plot == "off") ...
    && all(R.Message(R.Plot == "card") == "2 observation(s)") && all(R.Message(R.Plot == "lfp") == "2 observation(s)"), ...
    sprintf('run: %d done, the 4 unsupported figure runs skipped (%s)', height(done), ...
    strjoin(unique(R.Status(R.Status == "error") + ": " + R.Message(R.Status == "error")), "; ")));
namesOk = true;
for k = 1:2
    d = fullfile(outMain, names(k));
    T1 = obsCard{k};
    want = arrayfun(@(i) string(fullfile(d, names(k) + "_card_" + shortUnitLabels(T1.meta{i}.label) + ".png")), 1:height(T1));
    got = split(R.Files(R.Dataset == names(k) & R.Plot == "card"), "; ").';
    namesOk = namesOk && all(isfile(want)) && all(isfile(replace(want, ".png", ".svg"))) && numel(got) == 2 * numel(want) ...
        && all(ismember(want, got)) && isfile(fullfile(d, names(k) + "_map.png")) && isfile(fullfile(d, names(k) + "_heat.svg")) ...
        && numel(dir(fullfile(d, names(k) + "_lfp_*.png"))) == 2 && isempty(dir(fullfile(d, names(k) + "_spike_band*")));
end
check(namesOk, 'png + svg per observation: <Name>_card_<unit>, <Name>_lfp_<channel>, <Name>_map; none for a skipped figure');
html = fullfile(outMain, "analysis_report.html");
pdf = fullfile(outMain, "analysis_report.pdf");
check(isfile(html) && isfile(pdf) && isequal(sort(r.ReportFiles), sort([string(html) string(pdf)])), 'both reports written');
rr = r.RunRecordFile;
rec = jsondecode(fileread(rr));
check(isfile(rr) && startsWith(rr, string(fullfile(outMain, "analysis_runs")) + filesep) && rec.schema == "ephys-analysis-run/2" ...
    && rec.outcome == "finished" && numel(rec.datasets) == numel(names) && numel(rec.results) == height(R) ...
    && isequal(string(rec.figures(:)).', cfg.enabledFigures()) && isempty(rec.sessionFigures) ...
    && ~isfield(rec, 'plots') && ~isfield(rec, 'sessionPlots') ...
    && numel(rec.reportFiles) == 2 && isfield(rec, 'config') && isfield(rec, 'provenance') && rec.config.version == 2, ...
    'the run record: analysis_runs/<runId>_<name>.json, schema ephys-analysis-run/2 with figures and sessionFigures (no plots), the results, reports, config (version 2) and provenance');
H = string(fileread(html));
E1 = [r.Report.datasets.entries];
E1 = E1([E1.status] == "done");
nDrawn = sum(arrayfun(@(e) numel(e.pages), E1));
check(contains(H, "data:image/png;base64,") && contains(H, "card") && contains(H, "no SPIKE extract") ...
    && contains(H, "Digital lines") && contains(H, "<pre class=""config"">") && count(H, "<img ") >= nDrawn ...
    && contains(H, "<span class=""kind"">figure</span>") && contains(H, "2 dataset(s), " + 2 * nOn + " figure(s)"), ...
    'the HTML embeds every page, the skips, the summaries and the config, and counts figures');
check(contains(H, "_card_" + shortUnitLabels(obsCard{1}.meta{1}.label) + ".png") && contains(H, "href=""" + names(1) + "/"), ...
    'the HTML links the exported files relatively');
check(relativePath("C:\out\rep", "C:\out\Rat#3\a b.png") == "../Rat%233/a%20b.png" ...
    && relativePath("C:\out\rep", "C:\out\rep\x 100%.png") == "x%20100%25.png" ...
    && relativePath("C:\out\rep", "D:\data\Rat#3\a.png") == "file:///D:/data/Rat%233/a.png" ...
    && relativePath("C:\out\rep", "\\srv\share\a b.png") == "file://srv/share/a%20b.png" ...
    && relativePath(pwd, "sub\x#1.png") == "sub/x%231.png", ...
    'report links: each segment percent-encoded ("#", "%", spaces), relative paths from pwd, file:// on another drive or share');
check(~isempty(E1) && all(arrayfun(@(e) numel(e.images) == numel(e.files) / numel(cfg.Export.Formats) ...
    && numel(e.pages) == numel(e.images) && e.images{1}.format == "png" && all(isfile(e.pages)), E1)) && ~isfield(E1, 'R') ...
    && all([E1.kind] == "figure"), ...
    'a "both" report holds the image and the PDF page of every exported page (a page per observation), and no result');
eC = E1([E1.plot] == "card");
png1 = eC(1).files(endsWith(eC(1).files, ".png"));
fid = fopen(png1(1), 'r'); pngBytes = fread(fid, Inf, '*uint8'); fclose(fid);
check(eC(1).images{1}.data == string(matlab.net.base64encode(pngBytes)), ...
    'the HTML embeds the exported PNG of a page (Export png ticked) rather than write the page again at the report''s dpi');
check(numel(eC) == 2 && all(startsWith([eC.caption], "card: 2 observations")), 'each figure''s report entry carries figureCaption''s caption');
check(made == nDrawn + 1 + numel(names), sprintf(['each page is drawn once: %d figures for %d exported pages, ' ...
    'the PDF''s title page and its %d summary pages'], made, nDrawn, numel(names)));
texts = pdfPageTexts(pdf);
inOrder = contains(texts(1), "Generated") && contains(texts(1), sprintf("1. %s (%d figure(s))", names(1), nOn));
at = 1;
nSum = zeros(1, numel(r.Report.datasets));   % each dataset's summary pages: those before its first figure page
goesOn = true;
for k = 1:numel(r.Report.datasets)
    D = r.Report.datasets(k);
    drawn = D.entries([D.entries.status] == "done");
    firstFigure = pdfPageTexts(drawn(1).pages(1));
    summaryText = "";
    while at < numel(texts) && texts(at + 1) ~= firstFigure
        at = at + 1;
        nSum(k) = nSum(k) + 1;
        summaryText = summaryText + " " + texts(at);
    end
    inOrder = inOrder && contains(summaryText, D.name) && contains(summaryText, "spike_band: skipped");
    goesOn = goesOn && contains(summaryText, "spike_band: skipped") && contains(summaryText, "no_line: skipped") ...
        && all(arrayfun(@(s) contains(erase(summaryText, " "), erase(s, " ")), D.summary.recording.Field));
    for e = drawn
        for f = e.pages
            at = at + 1;
            inOrder = inOrder && at <= numel(texts) && texts(at) == pdfPageTexts(f);
        end
    end
end
inOrder = inOrder && at == numel(texts) && numel(texts) == 1 + sum(nSum) + nDrawn;
check(inOrder, sprintf('the PDF: a title page, then per dataset its summary pages and its figures'' pages in order (%d pages)', numel(texts)));
check(goesOn && all(nSum > 1), sprintf(['a summary too long for its 12 x 8 cm page goes on over further pages, ' ...
    'the failed figures and every recording row on them (%s summary pages)'], mat2str(nSum)));
ro = cfg; ro.Export.Overwrite = false; ro.Report.Enabled = false;
before = dir(fullfile(outMain, names(1), names(1) + "_card_*.*"));
RO = EphysAnalysisRunner(ro, LogFcn=[]).run(Datasets=1, Figures="card");
after = dir(fullfile(outMain, names(1), names(1) + "_card_*.*"));
check(height(RO) == 1 && RO.Plot == "card" && RO.Status == "done" && numel(split(RO.Files, "; ")) == numel(before) ...
    && isequal([before.datenum], [after.datenum]), ...
    'run(Figures="card") runs that figure alone; Overwrite off keeps (and lists) every observation''s files');
hadPool = license('test', 'Distrib_Computing_Toolbox') && ~isempty(ver('parallel')) && ~isempty(gcp('nocreate'));
rw = EphysAnalysisRunner(ro, LogFcn=[]);
rw.Workers = 2;
RW = rw.run(Datasets=1, Figures="card");
check(RW.Status == "done" && (hadPool || ~license('test', 'Distrib_Computing_Toolbox') || isempty(ver('parallel')) || isempty(gcp('nocreate'))), ...
    'Workers = 2 on a run of fewer than MinPoolPages pages starts no pool: the pages are drawn here');
% a vector PDF page is the figure's size, also for a figure whose paper is not set up (exportFigure prints on its size)
fpdf = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [1 1 10 6]);
plot(axes(fpdf), 1:3);
paper = get(fpdf, {'PaperUnits', 'PaperSize', 'PaperPosition', 'PaperPositionMode'});
pdfFile = exportFigure(fpdf, fullfile(root, "paper_check"), Format="pdf");
paperAfter = get(fpdf, {'PaperUnits', 'PaperSize', 'PaperPosition', 'PaperPositionMode'});
close(fpdf);
sz = pdfPageSizeCm(pdfFile);
check(all(abs(sz - [10 6]) < 0.05) && isequal(paper, paperAfter), ...
    sprintf('exportFigure PDF: one page the figure''s size (%.2f x %.2f cm, 10 x 6 wanted), the figure''s paper put back', sz));

fprintf('\n== 3. cancel ==\n');
calls = 0;
r2 = EphysAnalysisRunner(cfg, LogFcn=[]);
    function onProgress(~, ~)
        calls = calls + 1;
        if calls == 3; r2.cancel(); end
    end
r2.ProgressFcn = @onProgress;
R2 = r2.run(Export=false, Report=false);
check(any(R2.Status == "canceled") && height(R2) == 2 * nOn && isempty(r2.ReportFiles) && all(R2.Kind == "figure"), ...
    sprintf('cancel stops the run; the rest are "canceled" (%d of %d)', nnz(R2.Status == "canceled"), height(R2)));
outCx = fullfile(root, 'outCancel');
cfgC = cfg; cfgC.Export.Folder = fullfile(outCx, "{Name}"); cfgC.Report.Enabled = false; cfgC.Export.Formats = "png";
rC = EphysAnalysisRunner(cfgC, LogFcn=[]);
    function onFigProgress(~, msg)
        if contains(msg, ": card (2/"); rC.cancel(); end
    end
rC.ProgressFcn = @onFigProgress;
nFig = numel(findall(groot, 'Type', 'figure'));
RC = rC.run();
check(height(RC) == 2 * nOn && RC.Status(RC.Dataset == names(1) & RC.Plot == "card") == "canceled" ...
    && all(RC.Status(RC.Dataset == names(2)) == "canceled") && all(RC.Status(RC.Dataset == names(1) & RC.Plot ~= "card") == "canceled") ...
    && isscalar(dir(fullfile(outCx, names(1), names(1) + "_card_*.png"))) && numel(findall(groot, 'Type', 'figure')) == nFig, ...
    'cancel() between a figure''s observations: the first page is written, the figure and the rest are "canceled"');
polls = 0;
cancelAt = 0;
    function onPoll()
        polls = polls + 1;
        if polls == cancelAt; r.cancel(); end
    end
specC = cfg.figureFor("card");
r.PollFcn = @onPoll;
r.clearCancel();
F0 = r.computeFigure(src, specC, Observation=obsCard{1}(1, :));
nPolls = polls;
check(nPolls >= 2 && F0.kind == "figure", sprintf('with PollFcn set, computeFigure reaches %d checkpoints and still returns the figure', nPolls));
polls = 0; cancelAt = 2;
r.clearCancel();
cid = "";
try
    r.computeFigure(src, specC, Observation=obsCard{1}(1, :));
catch ME
    cid = string(ME.identifier);
end
check(cid == "EphysAnalysisRunner:Canceled" && polls == 2, 'cancel() at the second checkpoint stops computeFigure there (Canceled)');
r.PollFcn = [];
polls = 0;
F1 = r.computeFigure(src, specC, Observation=obsCard{1}(1, :));
check(polls == 0 && isequaln(F1.panels(2).layers(1).R.rate, F0.panels(2).layers(1).R.rate), ...
    'with PollFcn empty (a run) there are no checkpoints: a cancel() already asked for does not stop computeFigure');
r.clearCancel();
rP = EphysAnalysisRunner(cfgC, LogFcn=[]);
rP.PollFcn = @() rP.cancel();   % the first checkpoint inside computeFigure cancels
RP = rP.run(Export=false, Report=false);
check(height(RP) == 2 * nOn && all(RP.Status == "canceled"), ...
    sprintf('a Canceled thrown inside a figure''s compute is rethrown: every row "canceled", none "error" (%s)', strjoin(unique(RP.Status), ", ")));

fprintf('\n== 4. driven units fire more in the stimulus window ==\n');
E = epochTable(src, eventRef(line="Stim"), Window=epochWindow(pre=0, post=0.5), Selection=trialSelection());
[st, meta] = selectUnits(src, struct('classes', string.empty(1, 0)));
Fr = firingRate(st, E, Baseline=[-1 -0.5]);
mod = [F.truth(1).units.modulation].';
drv = mod == "driven";
stimRate = Fr.meanRate; baseRate = mean(Fr.baseline, 1).';
check(any(drv) && all(stimRate(drv) > 1.3 * baseRate(drv)) && numel(meta.label) == numel(mod), ...
    sprintf('driven units: stimulus %s Hz vs baseline %s Hz', mat2str(round(stimRate(drv).', 1)), mat2str(round(baseRate(drv).', 1))));

fprintf('\n== 5. scripts: compact vs standalone ==\n');
outA = fullfile(root, 'outA'); outB = fullfile(root, 'outB');
cfgA = cfg; cfgA.Export.Folder = fullfile(outA, "{Name}"); cfgA.Report.Folder = outA;
cfgA.Export.Formats = "png"; cfgA.Report.Format = "both";
cfgB = cfgA; cfgB.Export.Folder = fullfile(outB, "{Name}"); cfgB.Report.Folder = outB;
cfgFile = fullfile(root, 'analysis.json');
cfgA = cfgA.save(cfgFile);
compactFile = fullfile(root, 'scripts', 'run_compact.m');
standaloneFile = fullfile(root, 'scripts', 'run_standalone.m');
txtC = EphysAnalysisScript.compact(cfgA, File=compactFile);
txtS = EphysAnalysisScript.standalone(cfgB, File=standaloneFile);
check(isfile(compactFile) && isfile(standaloneFile) && contains(txtC, "EphysAnalysisConfig.load(") ...
    && contains(txtC, "EphysAnalysisRunner(cfg)"), 'both scripts written; the compact one loads the config and runs the runner');
check(~contains(txtS, "EphysAnalysisRunner") && ~contains(txtS, "EphysAnalysisConfig.load(") && contains(txtS, "fspec1 = struct();") ...
    && ~contains(txtS, "fspec7") && contains(txtS, "fres = figureCompute(src, fspec, Observation=obsT(i, :));") ...
    && contains(txtS, "renderFigure(fres, fspec, fig)") && contains(txtS, "Caption=figureCaption(fspec, obsT, Dataset=name, Auroc=acalls, Results={fres})") ...
    && contains(txtS, "ac = figureAurocCalls(fres);") ...
    && contains(txtS, "fspec1.ref.line = ""Stim"";") && contains(txtS, '"schema": "ephys-analysis-config"') ...
    && ~contains(txtS, ["plotFor" "renderPlot" "computePlot"]) && ~any(startsWith(splitlines(txtS), "spec1 = struct();")), ...
    'the standalone script writes each enabled figure''s spec and computes it with figureCompute, never the runner');
mC = checkcode(compactFile, '-id'); mS = checkcode(standaloneFile, '-id');
check((isempty(mC) || ~any(isErr(mC))) && (isempty(mS) || ~any(isErr(mS))), 'checkcode finds no syntax error in either script');
if ~isempty(mS) && any(isErr(mS)); disp(mS(isErr(mS))); end
outC = runScript(compactFile); %#ok<NASGU>
outS = runScript(standaloneFile);
check(~contains(outS, "FAILED") && contains(outS, "card done"), 'the standalone script reported no failure');
if contains(outS, "FAILED"); disp(outS); end
[samePix, na] = samePngs(outA, outB);
check(samePix && numel(na) == sum(contains(na, "_card_")) + sum(contains(na, "_lfp_")) + 4 && any(contains(na, "_card_")), ...
    sprintf('the same %d figure files from both scripts, pixel-identical (a few antialiased label pixels tolerated)', numel(na)));
ha = normalizeHtml(fileread(fullfile(outA, 'analysis_report.html')));
hb = normalizeHtml(fileread(fullfile(outB, 'analysis_report.html')));
check(strlength(ha) > 1000 && ha == hb, 'the HTML reports are equal once timestamps, image bytes and the config are set aside');
if ha ~= hb; showHtmlDiff(ha, hb); end
ta = pdfPageTexts(fullfile(outA, 'analysis_report.pdf'));
tb = pdfPageTexts(fullfile(outB, 'analysis_report.pdf'));
check(numel(ta) == numel(texts) && isequal(erase(ta(2:end), " "), erase(tb(2:end), " ")) ...   % spaces: where the text extraction puts them varies
    && contains(txtS, "pages(end+1) = reportPdfPage(fig, report, Files=written);") ...
    && contains(txtS, "Files=files, Images=images, Pages=pages, Observations=obsT, ..."), ...
    sprintf('both scripts write the same %d PDF pages (the title page''s time aside), made from the drawn pages', numel(ta)));

fprintf('\n== 6. a failing export closes its page ==\n');
bad = cfg;
bad.Figures = bad.Figures(bad.figureIndex("map"));
bad.Source.Selection = "list"; bad.Source.Datasets = F.keys(1);
bad.Export.Folder = fullfile(root, "bad|folder", "{Name}");   % cannot be created
bad.Report.Enabled = false;
nFig = numel(findall(groot, 'Type', 'figure'));
Tb = EphysAnalysisRunner(bad, LogFcn=[]).run();
check(height(Tb) == 1 && Tb.Status == "error" && numel(findall(groot, 'Type', 'figure')) == nFig, ...
    'runner: the page whose export fails is closed; the figure is an error row');
badFile = fullfile(root, 'scripts', 'run_bad.m');
EphysAnalysisScript.standalone(bad, File=badFile);
outBad = runScript(badFile);
check(contains(outBad, "FAILED") && numel(findall(groot, 'Type', 'figure')) == nFig, ...
    'standalone script: the page whose export fails is closed too');

fprintf('\n== 7. unit waveforms ==\n');
[~, metaW] = selectUnits(src, struct('classes', ["su" "mua"]));
lastwarn('');
W = unitWaveforms(src, metaW, Source="units", MaxSpikes=5);
[~, wid] = lastwarn();
U = src.outputs.load("sorting");
row = find(double(U.unitId) == metaW.unitId(1), 1);
check(numel(W.mean) == height(metaW) && all(W.from == "template") && isequal(W.mean{1}, double(U.templateWaveform{row}(:))) ...
    && all(cellfun(@isempty, W.spikes)) && W.note ~= "" && string(wid) == "unitWaveforms:Templates", ...
    'without the sorted .bin each unit''s template is its mean, with no spikes, and a warning says why');
sortDir = string(src.outputs.SortingDir);
P = fileread(fullfile(sortDir, 'params.py'));
nCh = str2double(regexp(P, 'n_channels_dat = (\d+)', 'tokens', 'once'));
fsS = str2double(regexp(P, 'sample_rate = ([\d.eE+]+)', 'tokens', 'once'));
nS = round(5 * fsS);                                      % 5 s: later spikes leave the file
datFile = fullfile(sortDir, 'temp_wh.dat');
fid = fopen(datFile, 'w');
fwrite(fid, repmat(int16(10 * (1:nCh).'), 1, nS), 'int16');   % row r holds 10 r: read back (/200) as r / 20
fclose(fid);
src.outputs.clearCache();
W2 = unitWaveforms(src, metaW, Source="units", MaxSpikes=5);
isS = W2.from == "spikes";
vals = true;
for u = find(isS).'
    row = find(double(U.unitId) == metaW.unitId(u), 1);
    vals = vals && size(W2.spikes{u}, 2) <= 5 && all(abs(W2.spikes{u} - U.ksChannel(row) / 20) < 1e-9, 'all') ...
        && max(abs(W2.mean{u} - U.ksChannel(row) / 20)) < 1e-9 && isequal(W2.timeMs{u}, W.timeMs{u});
end
check(any(isS) && vals && any(cellfun(@(w) size(w, 2), W2.spikes(isS)) == 5) && W2.units(find(isS, 1)) == "whitened" && W2.note == "", ...
    'with the sorted .bin the spikes are cut on each unit''s peak channel, at most maxSpikes of them, and averaged');
k1 = find(isS, 1);
check(max(abs(W2.sd{k1} - std(W2.spikes{k1}, 0, 2))) < 1e-12 && W2.nMean(k1) == size(W2.spikes{k1}, 2), ...
    'W.sd and W.nMean: the SD of the spikes the mean is over, and how many');
lastwarn('');
Wt = unitWaveforms(src, metaW, Source="units", MaxSpikes=5, Template=true);
[~, widT] = lastwarn();
check(all(Wt.from == "template") && isequal(Wt.mean{1}, W.mean{1}) && all(cellfun(@isempty, Wt.spikes)) ...
    && all(Wt.nMean == 0) && Wt.note == "" && string(widT) == "", ...
    'Template=true: the templates even with the sorted .bin there, no spikes read, no warning');
delete(datFile);
W3 = unitWaveforms(src, metaW, Source="units", MaxSpikes=5);
check(all(W3.total(W3.from == "spikes") >= cellfun(@(s) size(s, 2), W3.spikes(W3.from == "spikes"))) ...
    && all(W3.total(W3.from == "spikes") > 0), 'W.total is the unit''s spike count in the recording, not the number drawn');
check(isequal(W3.from, W2.from) && isequal(W3.spikes, W2.spikes), 'the spikes read are kept (CacheData): a redraw does not read the .bin again');
[~, metaD] = selectUnits(src, struct('source', "detected", 'classes', string.empty(1, 0)));
Wd = unitWaveforms(src, metaD, Source="detected", MaxSpikes=5);
Dd = src.outputs.load("spikes", "detected").detected;          % the synthetic project keeps detection waveforms
u1 = find(Wd.from == "spikes", 1);
wf1 = double(Dd.wf{double(Dd.channels) == metaD.unitId(u1)}).';
check(~isempty(u1) && max(abs(Wd.mean{u1} - mean(wf1, 2))) < 1e-9 && size(Wd.spikes{u1}, 2) == min(5, size(wf1, 2)) ...
    && Wd.units(u1) == "uV" && isequal(Wd.timeMs{u1}, double(Dd.info.waveformTimeMs(:))) && Wd.note == "", ...
    'detections: the spikes file''s waveforms, maxSpikes of them drawn, the mean over all of them');
check(max(abs(Wd.sd{u1} - std(wf1, 0, 2))) < 1e-9 && Wd.nMean(u1) == size(wf1, 2), 'detections: W.sd over all of them, as the mean is');
WdT = unitWaveforms(src, metaD, Source="detected", Template=true);
check(all(WdT.from == "none") && contains(WdT.note, "no template"), 'detections have no template: none, and W.note says so');
src.outputs.clearCache();

fprintf('\n== 8. one figure per trial group, a report per dataset ==\n');
outPg = fullfile(root, 'outFigGroup');
cfgPg = cfg;
cfgPg.Figures(1).observe.perGroup = true;
cfgPg.Export.Folder = fullfile(outPg, "{Name}");
cfgPg.Export.Formats = "png";
cfgPg.Report.Enabled = false;
Tpg = figureObservations(EphysAnalysisRunner(cfgPg, LogFcn=[]).source(1), cfgPg.figureFor("card"));
nGpg = numel(unique(Tpg.group));
RPg = EphysAnalysisRunner(cfgPg, LogFcn=[]).run(Datasets=1, Figures="card");
filesPg = split(RPg.Files, "; ");
wantPg = strings(height(Tpg), 1);
for i = 1:height(Tpg)
    wantPg(i) = string(fullfile(outPg, names(1), names(1) + "_card_" + shortUnitLabels(Tpg.meta{i}.label) + "_" ...
        + regexprep(Tpg.groupLabel(i), '[^\w\-\.]', '_') + ".png"));
end
check(height(RPg) == 1 && RPg.Status == "done" && nGpg >= 2 && height(Tpg) == nObs(1) * nGpg && numel(filesPg) == height(Tpg) ...
    && isequal(sort(filesPg), sort(wantPg)) && all(isfile(wantPg)) && RPg.Message == compose("%d observation(s)", height(Tpg)), ...
    sprintf('perGroup: one file per unit and trial group (%d x %d), <Name>_card_<unit>_<group>.png', nObs(1), nGpg));
outPd = fullfile(root, 'outPerDataset');
cfgPd = cfg;
cfgPd.Figures = cfgPd.Figures(cfgPd.figureIndex("map"));
cfgPd.Export.Folder = fullfile(outPd, "{Name}");
cfgPd.Export.Formats = "png";
cfgPd.Report.PerDataset = true;
cfgPd.Report.Format = "html";
cfgPd.Report.Folder = fullfile(outPd, "{Name}");
rPd = EphysAnalysisRunner(cfgPd, LogFcn=[]);
RPd = rPd.run();
wantPd = arrayfun(@(n) string(fullfile(outPd, n, "analysis_report_" + regexprep(n, '[^\w\-\.]', '_') + ".html")), names);
check(height(RPd) == 2 && all(RPd.Status == "done") && isequal(sort(rPd.ReportFiles), sort(wantPd)) && all(isfile(wantPd)), ...
    'Report.PerDataset: one report per dataset, <Folder>/<FileName>_<Name>.html');

fprintf('\n== 8b. one observation: run(Observation=), figureObservations(Observation=) ==\n');
u = obsCard{1}(1, :);   % the first unit of dataset 1
obU = struct('kind', "unit", 'data', "units", 'unitId', u.unitId, 'channel', u.channel, 'label', u.label);
cfgOb = cfg;
cfgOb.Report.Format = "html";
cfgOb.Report.Folder = fullfile(root, 'outObs');
sesOb = cfgOb.Figures(cfgOb.figureIndex("card"));
sesOb.id = "card_sessions";
sesOb.sessions.enabled = true;   % a figure across sessions: left out of a one-observation run
cfgOb.Figures(end+1) = sesOb;
rOb = EphysAnalysisRunner(cfgOb, LogFcn=[]);
ROb = rOb.run(Datasets=1, Export=false, Report=true, Observation=obU);
rowOf = @(id) ROb(ROb.Plot == id, :);
lfpR = rowOf("lfp");
if ismember(u.channel, cfg.Figures(2).observe.channels)
    lfpOk = lfpR.Status == "done" && lfpR.Message == "1 observation(s)";
else
    lfpOk = lfpR.Status == "skipped" && startsWith(lfpR.Message, "no LFP channel on channel " + u.channel);
end
html = fileread(rOb.ReportFiles(1));
sesR = rowOf("card_sessions");
dsR = ROb(ROb.Dataset == names(1), :);
check(height(ROb) == nOn + 1 && height(dsR) == nOn && rowOf("card").Status == "done" && rowOf("card").Message == "1 observation(s)" ...
    && lfpOk && rowOf("map").Status == "done" && rowOf("map").Message == "1 observation(s)" ...
    && rowOf("heat").Status == "done" && rowOf("heat").Message == "1 observation(s)" ...
    && isscalar(sesR.Status) && sesR.Status == "skipped" && sesR.Dataset == "sessions: all" ...
    && sesR.Message == "it is drawn across the sessions, not for one dataset's observation" ...
    && isscalar(rOb.ReportFiles) && endsWith(rOb.ReportFiles, ".html") && startsWith(rOb.ReportFiles, cfgOb.Report.Folder) ...
    && contains(html, "Across sessions") && contains(html, "it is drawn across the sessions, not for one dataset&#39;s observation") ...
    && startsWith(rOb.RunRecordFile, cfgOb.Report.Folder), ...
    sprintf(['run(Observation=<a unit>): the unit alone on its figure, its channel on the LFP figure (%s), the figures of ' ...
    'the dataset drawn for the dataset, the figure across sessions skipped and said so under "Across sessions"'], lfpR.Message));
[Tm, whyM] = figureObservations(r.source(1), cfg.figureFor("map"), Observation=obU);
obD = struct('kind', "dataset", 'data', "units", 'unitId', NaN, 'channel', NaN, 'label', names(1));
[Td, whyD] = figureObservations(r.source(1), cfg.figureFor("card"), Observation=obD);
[Tdm, whyDm] = figureObservations(r.source(1), cfg.figureFor("map"), Observation=obD);
check(height(Tm) == 1 && Tm.kind == "dataset" && whyM == "" && height(Td) == 0 && whyD ~= "" ...
    && height(Tdm) == 1 && whyDm == "", ...
    'a figure of the dataset keeps the dataset for any observation picked; the dataset picked keeps no unit (and says why)');
Tg = figureObservations(r.source(1), cfgPg.figureFor("card"), Observation=obU);
check(height(Tg) == nGpg && all(Tg.unitId == u.unitId), 'a figure per trial group keeps every group of the unit matched');
Tl = figureObservations(r.source(1), cfg.figureFor("lfp"));
obC = struct('kind', "channel", 'data', "LFP", 'unitId', NaN, 'channel', Tl.channel(1), 'label', Tl.label(1));
[Tu, why] = figureObservations(r.source(1), cfg.figureFor("card"), Observation=obC);
[Tc, whyC] = figureObservations(r.source(1), cfg.figureFor("lfp"), Observation=obC);
check(all(Tu.channel == obC.channel) && (height(Tu) > 0 || startsWith(why, "no unit on channel " + obC.channel)) ...
    && height(Tc) == 1 && Tc.channel == obC.channel && whyC == "", ...
    'a channel picked: the units on that channel (or why none), the channel itself on a channel figure');
specSt = cfg.figureFor("card");
specSt.observe.starred = true;   % Starred only, and no star in the fixture
Tst = figureObservations(r.source(1), specSt);
[Tso, whySo] = figureObservations(r.source(1), specSt, Observation=obU);
check(height(Tst) == 0 && height(Tso) == 1 && Tso.unitId == u.unitId && ~Tso.starred && whySo == "", ...
    'Starred only keeps no unstarred unit, but the one observation picked (Observation=) is drawn, starred or not');

fprintf('\n== 8c. report order: by figure, by unit ==\n');
cfgOr = cfg;
cfgOr.Report.Format = "both";
cfgOr.Report.IncludeParameters = true;
bad = cfgOr; bad.Report.Order = "shank";
IOr = bad.validate();
check(cfgOr.Report.Order == "figure" && any(IOr.Section == "Report" & IOr.Field == "Order" & IOr.Severity == "error"), ...
    'Report.Order is "figure" by default; another value is a validation error');
orderRun = @(order, folder) runOrder(cfgOr, order, fullfile(root, folder));
[rF, HF] = orderRun("figure", 'outOrderFigure');
[rU, HU] = orderRun("unit", 'outOrderUnit');
DU = rU.Report.datasets(1);
[G, rest] = reportGroups(DU);
eCard = DU.entries([DU.entries.plot] == "card");
eLfp = DU.entries([DU.entries.plot] == "lfp");
check(numel(eCard.obsKeys) == numel(eCard.images) && all(startsWith(eCard.obsKeys, "unit|units|")) ...
    && all(startsWith(eLfp.obsKeys, "channel|LFP|")) && isequal(DU.entries([DU.entries.plot] == "map").obsKeys, "dataset") ...
    && isequal(eCard.obsLabels, obsCard{1}.label.'), ...
    'each report entry keeps its pages'' observations: unit|<data>|<id>, channel|<data>|<channel>, dataset; the picker''s labels');
nGroups = numel(unique([DU.entries.obsKeys]));
check(numel(G) == nGroups && isequal([G(1:2).label], obsCard{1}.label.') && all(arrayfun(@(g) g.entry(1), G(1:2)) == find([DU.entries.plot] == "card")) ...
    && any([G.key] == "dataset") && isequal(sort([DU.entries(rest).plot]), sort(["no_line" "spike_band"])), ...
    sprintf('by unit: a group per observation (%d), the card''s units first in its order, the dataset one group; the skipped figures after them', nGroups));
iFirst = @(H, s) strfind(H, s);
headPos = arrayfun(@(g) min([iFirst(HU, "<h3 class=""obs"">" + htmlEscape(g.label) + "</h3>") Inf]), G);
cardPos = cell2mat(arrayfun(@(k) iFirst(HU, "<article id=""ds1-o" + k + "-" + G(k).entry(1) + """>"), 1:numel(G), 'UniformOutput', false));
check(~contains(HF, "class=""obs""") && count(HU, "<h3 class=""obs"">") == numel(G) ...
    && all(isfinite(headPos)) && issorted(headPos) && numel(cardPos) == numel(G) && all(cardPos > headPos) ...
    && count(HU, "<img ") == count(HF, "<img ") && count(HU, "<summary>Parameters</summary>") == count(HF, "<summary>Parameters</summary>") ...
    && contains(HU, "href=""#ds1-o1"">" + htmlEscape(G(1).label) + "</a>"), ...
    'the HTML by figure has no observation headings; by unit a heading per observation in order, each figure under it, the same pages, the parameters once per figure, the contents listing the observations');
want = strings(0, 1);
for g = 1:numel(G)
    for q = 1:numel(G(g).entry)
        e = DU.entries(G(g).entry(q));
        want = [want; reshape(e.pages(G(g).pages{q}), [], 1)]; %#ok<AGROW>
    end
end
TU = pdfPageTexts(rU.ReportFiles(endsWith(rU.ReportFiles, ".pdf")));
TF = pdfPageTexts(rF.ReportFiles(endsWith(rF.ReportFiles, ".pdf")));
nSumU = numel(TU) - 1 - numel(want);   % the summary's pages, between the title page and the figures'
nSumF = numel(TF) - 1 - numel(want);
sameOrder = nSumU >= 1 && nSumF >= 1;
sumU = "";
sumF = "";
if sameOrder
    sumU = join(TU(1 + (1:nSumU)), " ");
    sumF = join(TF(1 + (1:nSumF)), " ");
    for p = 1:numel(want)
        sameOrder = sameOrder && TU(1 + nSumU + p) == pdfPageTexts(want(p));
    end
end
% the first figure page follows the title page and the summary's pages, and the summary counts them
check(sameOrder && contains(sumU, "Pages by observation:") && contains(sumU, "page " + (2 + nSumU)) && ~contains(sumF, "Pages by observation"), ...
    sprintf('the PDF by unit: every observation''s pages together in group order, the summary page listing them (%d pages)', numel(TU)));

fprintf('\n== 8d. figures per page: the layout, the sheets, the PDF and the HTML tiled ==\n');
isRepErr = @(I, f) any(I.Section == "Report" & I.Field == f & I.Severity == "error");
bad = cfgOr; bad.Report.FiguresPerPage = 0;
I0 = bad.validate();
bad.Report.FiguresPerPage = 2.5;
I1 = bad.validate();
bad = cfgOr; bad.Report.PageSize = "legal"; bad.Report.PageOrientation = "sideways";
I2 = bad.validate();
check(cfgOr.Report.FiguresPerPage == 1 && cfgOr.Report.PageSize == "letter" && cfgOr.Report.PageOrientation == "auto" ...
    && isRepErr(I0, "FiguresPerPage") && isRepErr(I1, "FiguresPerPage") && isRepErr(I2, "PageSize") && isRepErr(I2, "PageOrientation") ...
    && ~isRepErr(IOr, "FiguresPerPage"), ...
    'Report.FiguresPerPage is 1, PageSize letter and PageOrientation auto by default; 0, 2.5, "legal" and "sideways" are validation errors');
L4 = reportPageLayout(repmat([18 12], 4, 1));
check(L4.orientation == "landscape" && isequal(L4.sheetCm, [27.94 21.59]) && L4.cols == 2 && L4.rows == 2 ...
    && abs(L4.scale - (25.94 - 0.5) / 36) < 1e-9 && isequal(L4.row.', [1 1 2 2]) && onSheet(L4) ...
    && abs((21.59 - 1) - (L4.pos(1, 2) + L4.pos(1, 4)) - (L4.pos(3, 2) - 1)) < 1e-9 && L4.pos(1, 1) < L4.pos(2, 1) && L4.pos(1, 2) > L4.pos(3, 2), ...
    sprintf(['four 18 x 12 cm pages: two by two on landscape letter (it draws them larger than portrait), at %.3f, ' ...
    'the rows centred down the sheet, in reading order, inside the margins, none overlapping'], L4.scale));
LP = reportPageLayout(repmat([18 12], 4, 1), Orientation="portrait", PageSize="a4");
check(LP.orientation == "portrait" && isequal(LP.sheetCm, [21 29.7]) && LP.cols == 1 && LP.rows == 4 ...
    && abs(LP.scale - (27.7 - 1.5) / 48) < 1e-9 && onSheet(LP), ...
    'Orientation portrait and PageSize a4 are kept: on portrait A4 the four pages draw largest one under the other');
LS = reportPageLayout([8 6; 8 6]);
check(LS.orientation == "portrait" && LS.cols == 2 && LS.rows == 1 && LS.scale == 1 && isequal(LS.pos(:, 3:4), [8 6; 8 6]) ...
    && LS.pos(1, 2) == LS.pos(2, 2) && abs(LS.pos(1, 1) - (21.59 - 16.5) / 2) < 1e-9 && onSheet(LS), ...
    'two small pages: side by side, centred, never enlarged (scale 1)');
LM = reportPageLayout([18 12; 18 20]);
check(LM.cols == 1 && LM.orientation == "portrait" && abs(LM.scale - (25.94 - 0.5) / 32) < 1e-9 && onSheet(LM) ...
    && abs(LM.pos(1, 4) / LM.pos(2, 4) - 12 / 20) < 1e-9, ...
    'pages of two sizes: one scale for both (their proportions kept), one under the other on portrait letter');
check(isequal(reportSheets([3 1], 4), {1:4}) && isequal(reportSheets([6 1 1], 4), {1:3, 4:6, 7:8}) ...
    && isequal(reportSheets([2 3], 4), {1:2, 3:5}) && isequal(reportSheets([5 2], 4), {1:3, 4:5, 6:7}) ...
    && isequal(reportSheets([2 0 1], 1), {1, 2, 3}) && isequal(reportSheets(9, 4), {1:3, 4:6, 7:9}), ...
    ['reportSheets: a block that fits what is left of a sheet joins it, else starts the next; ' ...
    'a block larger than a sheet spread evenly over sheets of its own']);
cfgPp = cfgOr;
cfgPp.Report.FiguresPerPage = 4;
[rPp, HP] = runOrder(cfgPp, "unit", fullfile(root, 'outPerPage'));
DP = rPp.Report.datasets(1);
[GP, restP] = reportGroups(DP);
restP = restP([DP.entries(restP).status] == "done");
wantP = strings(0, 1);
counts = zeros(1, 0);
for g = 1:numel(GP)
    for q = 1:numel(GP(g).entry)
        e = DP.entries(GP(g).entry(q));
        wantP = [wantP; reshape(e.pages(GP(g).pages{q}), [], 1)]; %#ok<AGROW>
    end
    counts(end+1) = sum(cellfun(@numel, GP(g).pages)); %#ok<AGROW>
end
for k = restP
    wantP = [wantP; reshape(DP.entries(k).pages, [], 1)]; %#ok<AGROW>
    counts(end+1) = numel(DP.entries(k).pages); %#ok<AGROW>
end
sheetsP = reportSheets(counts, 4);
pdfP = rPp.ReportFiles(endsWith(rPp.ReportFiles, ".pdf"));
TP = pdfPageTexts(pdfP);
SP = pdfPageSizesCm(pdfP);
nSumP = numel(TP) - 1 - numel(sheetsP);   % the summary's pages, between the title page and the sheets
tiled = nSumP >= 1 && numel(sheetsP) < numel(wantP) && all(cellfun(@numel, sheetsP) <= 4) ...
    && isequal([sheetsP{:}], 1:numel(wantP));
sumP = "";
if nSumP >= 1; sumP = join(TP(1 + (1:nSumP)), " "); end
for j = 1:numel(sheetsP)
    if nSumP < 1; break; end
    sheetText = erase(TP(1 + nSumP + j), " ");
    seenAt = 0;
    for i = sheetsP{j}   % each page's text on its sheet, in order
        pageText = erase(pdfPageTexts(wantP(i)), " ");
        if pageText == ""; continue; end
        hit = strfind(sheetText, pageText);
        hit = hit(hit > seenAt);
        tiled = tiled && ~isempty(hit);
        if ~isempty(hit); seenAt = hit(1); end
    end
    tiled = tiled && any(all(abs(SP(1 + nSumP + j, :) - [21.59 27.94; 27.94 21.59]) < 0.05, 2));
end
check(tiled && contains(sumP, "Pages by observation:") && contains(sumP, "page " + (2 + nSumP)), ...
    sprintf(['FiguresPerPage 4: the PDF''s %d figure pages on %d letter sheets, each holding its pages'' text (vector) ' ...
    'in order; the summary page counts sheets'], numel(wantP), numel(sheetsP)));
widths = str2double(extractBetween(HP, "class=""tile"" style=""width:", "%"""));
check(contains(HP, "<div class=""sheet"">") && contains(HP, "<div class=""tilerow""") && ~isempty(widths) ...
    && all(widths > 0 & widths <= 100) && count(HP, "<img ") == count(HU, "<img ") ...
    && count(HP, "<h3 class=""obs"">") == count(HU, "<h3 class=""obs"">") && ~contains(HU, "class=""sheet"""), ...
    ['FiguresPerPage 4: the HTML sets an observation''s figures side by side, in sheets of tiles each as wide as its ' ...
    'page on the sheet; the same images and headings as at one a page']);

fprintf('\n== 9. session figures: plan, run, export, report, data file, run record, cancel, standalone script ==\n');
outG = fullfile(root, 'outSesFig');
cfgG = cfg;
cfgG.Name = "session figures test";
cfgG.Figures = cfgG.Figures(cfgG.figureIndex("card"));
cfgG.Figures(1).sessions.enabled = true;   % "card" across the two datasets
cfgG.Export.Folder = fullfile(outG, "{Name}");
cfgG.Export.SessionsFolder = fullfile(outG, "sessions");
cfgG.Export.Formats = "png";
cfgG.Export.Data.Enabled = true;
cfgG.Export.Data.Folder = fullfile(outG, "data");
cfgG.Report.Folder = outG;
cfgG.Report.Format = "html";
IG = cfgG.validate();
check(~any(IG.Severity == "error") && isempty(cfgG.enabledFigures()) && isequal(cfgG.enabledSessionFigures(), "card"), ...
    'a config of one session figure validates; it is not a per-dataset figure');
rG = EphysAnalysisRunner(cfgG, LogFcn=[]);
TGo = rG.sessionFigureObservations("card");
nG = height(TGo);
PG = rG.plan();
check(height(PG) == 1 && PG.Dataset == "sessions: all" && PG.Kind == "figure" && PG.Source == "unit" && PG.Enabled, ...
    'plan: the session figure is one row "sessions: all" (Kind "figure"), not a row per dataset');
nFig = numel(findall(groot, 'Type', 'figure'));
RG = rG.run();
check(numel(findall(groot, 'Type', 'figure')) == nFig, 'the run with a session figure leaves no figure open');
wantG = arrayfun(@(i) string(fullfile(outG, "sessions", "all_card_site_ch" + TGo.channel(i) + ".png")), 1:nG);
dfile = string(fullfile(outG, "data", "all_card.mat"));
gFiles = split(RG.Files, "; ").';
check(nG >= 1 && height(RG) == 1 && RG.Dataset == "sessions: all" && RG.Kind == "figure" && RG.Status == "done" ...
    && startsWith(RG.Message, compose("%d observation(s)", nG)) && isequal(sort(gFiles(gFiles ~= dfile)), sort(wantG)) && all(isfile(wantG)), ...
    sprintf('run: the session figure is drawn once per matched site into the sessions folder, <facet>_card_site_ch<N>.png (%d pages)', nG));
Ld = load(dfile);
check(isfile(dfile) && any(gFiles == dfile) && Ld.schema == "ephys-analysis-session-figure/1" && Ld.figure == "card" ...
    && height(Ld.sessions) == 2 && height(Ld.observations) == nG && size(Ld.perSession, 1) == nG && size(Ld.perSession, 2) == 2 ...
    && ~isempty(Ld.results), ...
    'Export.Data.Enabled: <Data.Folder>/all_card.mat holds the sessions, the observations, each one''s merged figure and every dataset''s own');
DG = rG.Report.datasets(end);
eG = DG.entries([DG.entries.plot] == "card");
check(DG.kind == "section" && DG.name == "Across sessions" && isscalar(eG) && eG.kind == "figure" && numel(eG.images) == nG ...
    && startsWith(eG.caption, "card: ") && contains(eG.caption, "across 2 sessions"), ...
    sprintf('the report: an entry in the "Across sessions" section, a page per observation, captioned "%s"', eG.caption));
recG = jsondecode(fileread(rG.RunRecordFile));
check(recG.schema == "ephys-analysis-run/2" && isequal(string(recG.sessionFigures), "card") && isempty(recG.figures), ...
    'the run record lists the session figure apart from the figures');
roG = cfgG; roG.Export.Overwrite = false; roG.Report.Enabled = false; roG.Export.Data.Enabled = false;
beforeG = dir(fullfile(outG, "sessions", "all_card_*.png"));
ROG = EphysAnalysisRunner(roG, LogFcn=[]).run(SessionFigures="card", Figures=string.empty(1, 0));
afterG = dir(fullfile(outG, "sessions", "all_card_*.png"));
check(height(ROG) == 1 && ROG.Status == "done" && numel(split(ROG.Files, "; ")) == nG && isequal([beforeG.datenum], [afterG.datenum]), ...
    'run(SessionFigures="card") alone; Overwrite off keeps (and lists) every observation''s files');
% two session figures whose data files get one name: the first figure's is written and stays, the second's row says so
outGD = fullfile(root, 'outSesFigOneData');
cfgGD = cfgG;
twoG = cfgG.Figures([1 1]);
twoG(2).id = "card2";
twoG(2).autoId = false;
cfgGD.Figures = twoG;
cfgGD.Export.Data.Folder = outGD;
cfgGD.Export.Data.FilenamePattern = "{Name}_{Kind}";   % no {Plot}
cfgGD.Report.Folder = outGD;
rGD = EphysAnalysisRunner(cfgGD, LogFcn=[]);
RGD = rGD.run(Export=false, Report=false);   % the data files alone
dOne = string(fullfile(outGD, "all_figure.mat"));
LdGD = load(dOne, 'figure');
check(height(RGD) == 2 && isequal(RGD.Plot.', ["card" "card2"]) && all(RGD.Status == "done") && RGD.Files(1) == dOne && RGD.Files(2) == "" ...
    && LdGD.figure == "card" && contains(RGD.Message(2), "data file not written") && ~contains(RGD.Message(1), "data file"), ...
    ['two session figures with one data file name (Data.FilenamePattern without {Plot}), Overwrite on: the file holds the first ' ...
    'figure''s data, as its row says; the second is not written over it, and its row says so']);
cfgGS = cfgGD;
cfgGS.Export.Data.Folder = fullfile(root, 'outSesFigOneDataScript');
cfgGS.Export.Enabled = false;   % the data files alone
cfgGS.Report.Enabled = false;
gsFile = fullfile(root, 'scripts', 'run_session_one_data.m');
EphysAnalysisScript.standalone(cfgGS, File=gsFile);
outGS = runScript(gsFile);
LdGS = load(fullfile(cfgGS.Export.Data.Folder, "all_figure.mat"), 'figure');
check(LdGS.figure == "card" && contains(outGS, "card2 data file not written"), ...
    'the standalone script follows the run: the data file holds the first session figure''s data, the second is said not written');
outGP = fullfile(root, 'outSesFigPerDataset');
cfgGP = cfgG; cfgGP.Export.Data.Enabled = false; cfgGP.Export.SessionsFolder = fullfile(outGP, "sessions");
cfgGP.Report.PerDataset = true; cfgGP.Report.Folder = outGP;
rGP = EphysAnalysisRunner(cfgGP, LogFcn=[]);
rGP.run();
sesRep = string(fullfile(outGP, "analysis_report_sessions.html"));
check(any(rGP.ReportFiles == sesRep) && isfile(sesRep) && contains(fileread(sesRep), "Across sessions"), ...
    'with Report.PerDataset the session figures get a report of their own, <FileName>_sessions');
outGC = fullfile(root, 'outSesFigCancel');
cfgGC = roG; cfgGC.Export.Overwrite = true; cfgGC.Export.SessionsFolder = fullfile(outGC, "sessions");
rGC = EphysAnalysisRunner(cfgGC, LogFcn=[]);
    function onSesProgress(~, msg)
        if contains(msg, "sessions: card (2/"); rGC.cancel(); end
    end
check(nG >= 2, sprintf('the session figure has several observations to cancel between (%d sites)', nG));
if nG >= 2
    rGC.ProgressFcn = @onSesProgress;
    RGC = rGC.run();
    check(height(RGC) == 1 && RGC.Status == "canceled" && RGC.Dataset == "sessions: all" ...
        && isscalar(dir(fullfile(outGC, "sessions", "all_card_*.png"))), ...
        'cancel() between a session figure''s observations: the first page is written, the figure "canceled"');
end
% the first page's PDF page fails after its PNG was written, then a cancel: the canceled row lists that PNG
outGS = fullfile(root, 'outSesFigStray');
cfgGS = cfgGC;
cfgGS.Export.SessionsFolder = fullfile(outGS, "sessions");
cfgGS.Report.Enabled = true;
cfgGS.Report.Format = "pdf";   % each page also goes to the PDF report's page folder
cfgGS.Report.Folder = outGS;
rGS = EphysAnalysisRunner(cfgGS, LogFcn=[]);
    function onSesStrayProgress(~, msg)
        pfS = rGS.Report.pageFolder;
        if contains(msg, "sessions: card (1/") && ~isfolder(pfS) && ~isfile(pfS)
            fid = fopen(pfS, 'w'); fclose(fid);   % a file where the page folder goes: the first page's PDF page cannot be written
        elseif contains(msg, "sessions: card (2/")
            rGS.cancel();
        end
    end
if nG >= 2
    rGS.ProgressFcn = @onSesStrayProgress;
    RGS = rGS.run();
    rGS.ProgressFcn = [];
    if isfile(rGS.Report.pageFolder); delete(rGS.Report.pageFolder); end
    fGS = splitFiles(RGS.Files(RGS.Plot == "card"));
    check(height(RGS) == 1 && RGS.Status == "canceled" && isscalar(fGS) && isfile(fGS) && endsWith(fGS, ".png") ...
        && startsWith(fGS, string(fullfile(outGS, "sessions"))) && any(rGS.WrittenFiles == fGS), ...
        ['a session figure whose first page''s PDF page fails after its PNG was written, then canceled: its canceled row ' ...
        'lists that PNG (in no row before, though written)']);
end
% the standalone script: figureSessionCompute, runner-free, the same pages
outSG = fullfile(root, 'outSesFigScript');
cfgSG = cfgG; cfgSG.Export.Folder = fullfile(outSG, "{Name}"); cfgSG.Export.SessionsFolder = fullfile(outSG, "sessions");
cfgSG.Export.Data.Folder = fullfile(outSG, "data");
cfgSG.Report.Folder = outSG;
sgFile = fullfile(root, 'scripts', 'run_session_figures.m');
txtSG = EphysAnalysisScript.standalone(cfgSG, File=sgFile);
check(~contains(txtSG, "EphysAnalysisRunner") && contains(txtSG, "sfspec1 = struct();") && contains(txtSG, "figureSessionObservations(sources, fspec)") ...
    && contains(txtSG, "figureSessionCompute(sources, sessions, fspec, Observation=obsT(i, :))") ...
    && contains(txtSG, "Caption=figureCaption(fspec, obsT(E(q).rows, :), Sessions=E(q).F.sessions, Results={E(q).F})") ...
    && contains(txtSG, "%% Session figures") && contains(txtSG, "writeAnalysisData(dfile, S,"), ...
    'the standalone script writes the session figure''s spec, merges it with figureSessionCompute and writes its data file, never the runner');
mSG = checkcode(sgFile, '-id');
check(isempty(mSG) || ~any(isErr(mSG)), 'checkcode finds no syntax error in the session figures script');
outSGt = runScript(sgFile);
check(~contains(outSGt, "FAILED") && contains(outSGt, "card done") && isfile(fullfile(outSG, "data", "all_card.mat")), ...
    'the session figures script ran without a failure and wrote the data file');
if contains(outSGt, "FAILED"); disp(outSGt); end
[samePixG, nga] = samePngs(fullfile(outG, 'sessions'), fullfile(outSG, 'sessions'));
check(samePixG, sprintf('the script''s %d session figure PNGs are pixel-identical to the runner''s (the same tolerance)', numel(nga)));

fprintf('\n== 10. a trial figure: its caption''s statistics, and across sessions its data file ==\n');
outT = fullfile(root, 'outTrial');
cfgT = EphysAnalysisConfig();
cfgT.Name = "trial figure test";
cfgT.Source.Root = F.proj;
cfgT.Defaults.EventRef.line = "Stim";
cfgT.Defaults.Selection.groupBy = "Depth";
tmT = EphysAnalysisConfig.defaults("TrialMeasure");
tmT.from = eventRef(line="Stim");
tmT.to = eventRef(line="Platform", edge="offset");
cfgT = cfgT.addFigure("trialDist", Id="tdist");
cfgT.Figures(1).observe.data = "dataset";
cfgT.Figures(1).panels(1).layers(1).measure = tmT;
cfgT.Figures(1).panels(1).options.categories = "groups";
cfgT.Export.Folder = fullfile(outT, "{Name}");
cfgT.Export.SessionsFolder = fullfile(outT, "sessions");
cfgT.Export.Formats = "png";
cfgT.Export.Dpi = 50;
cfgT.Report.Folder = outT;
cfgT.Report.Format = "html";
rT = EphysAnalysisRunner(cfgT, LogFcn=[]);
RT = rT.run(Datasets=1);
eT = [rT.Report.datasets.entries];
eT = eT([eT.plot] == "tdist");
check(height(RT) == 1 && RT.Status == "done" && isscalar(eT) && contains(eT.caption, "trial measure: " + trialMeasureLabel(tmT)) ...
    && contains(eT.caption, "categories by Depth") ...
    && contains(eT.caption, "trialDist_1: ") && contains(eT.caption, " p = ") && contains(eT.caption, "(n = "), ...
    "a trial figure's caption names its measure, grouping and test, and appends its statistics (trialStatsText): " + eT.caption);
cfgTS = cfgT;
cfgTS.Figures(1).sessions.enabled = true;
cfgTS.Figures(1).title = "Merged {Sessions}: {Name}";
cfgTS.Figures(1).panels(1).options.categories = "session";
cfgTS.Export.Data.Enabled = true;
cfgTS.Export.Data.Folder = fullfile(outT, "data");
cfgTS.Report.Folder = fullfile(outT, "sessionsReport");
rTS = EphysAnalysisRunner(cfgTS, LogFcn=[]);
RTS = rTS.run();
dT = string(fullfile(outT, "data", "all_tdist.mat"));
LdT = load(dT);
RdT = LdT.results(1).F.panels(1).layers(1).R;
eTS = rTS.Report.datasets(end).entries;
eTS = eTS([eTS.plot] == "tdist");
check(height(RTS) == 1 && RTS.Status == "done" && isfile(dT) && LdT.schema == "ephys-analysis-session-figure/1" && LdT.figure == "tdist" ...
    && height(LdT.sessions) == 2 && RdT.kind == "trialDist" && isequal(unique(RdT.values.session).', [1 2]) && height(RdT.categories) == 2 ...
    && isscalar(eTS) && contains(eTS.caption, "across 2 sessions") && contains(eTS.caption, " p = "), ...
    "a session run of a trial figure: its data file holds the merged values of both sessions; the caption its statistics: " + eTS.caption);
nameTS = LdT.results(1).F.dataset;
check(nameTS ~= "" && startsWith(eTS.title, "Merged 2: ") && contains(eTS.title, nameTS), ...
    "a session figure's title in the report: {Sessions} the sessions merged, {Name} the sessions in words: " + eTS.title);

fprintf('\n== 11. a run keeps the config it started with: an edit while it goes (a figure renamed, other folders) is the next run''s ==\n');
outK = fullfile(root, 'outKeep');
outKE = fullfile(root, 'outKeepEdited');
cfgK = cfg;
cfgK.Name = "kept config";
cfgK.Figures = cfgK.Figures(cfgK.figureIndex("map"));   % one page per dataset
cfgK.Export.Folder = fullfile(outK, "{Name}");
cfgK.Export.Formats = "png";
cfgK.Report.Format = "html";
cfgK.Report.Folder = outK;
edited = cfgK;
edited.Name = "edited while it runs";
edited.Figures(1).id = "map_renamed";   % an automatic id that followed an edit: the old id names no figure of it
edited.Export.Folder = fullfile(outKE, "{Name}");
edited.Export.Formats = "svg";
edited.Report.Folder = outKE;
rK = EphysAnalysisRunner(cfgK, LogFcn=[]);
nEdits = 0;
    function onKeepProgress(~, ~)
        rK.Config = edited;   % what the app's edits do while a run goes (onConfigChanged, through setStatus's drawnow)
        nEdits = nEdits + 1;
    end
rK.ProgressFcn = @onKeepProgress;
whyK = "";
try
    RK = rK.run();
catch ME
    RK = rK.Results;
    whyK = string(ME.message);
end
rK.ProgressFcn = [];
recK = struct('name', "", 'config', struct('Figures', struct('id', ""), 'Export', struct('Formats', "")));
if rK.RunRecordFile ~= "" && isfile(rK.RunRecordFile); recK = jsondecode(fileread(rK.RunRecordFile)); end
wantK = arrayfun(@(n) string(fullfile(outK, n, n + "_map.png")), names);
check(whyK == "" && nEdits > 2 && height(RK) == 2 && all(RK.Status == "done") && all(RK.Plot == "map") && all(isfile(wantK)) ...
    && ~isfolder(outKE), ...
    sprintf(['a config set while the run goes (its figure renamed, other folders and formats; %d times) does not reach ' ...
    'it: both datasets drawn, as png into the folder it started with, none into the edited one (%s)'], nEdits, whyK));
check(isequal(rK.ReportFiles, string(fullfile(outK, "analysis_report.html"))) && startsWith(rK.RunRecordFile, string(fullfile(outK, "analysis_runs"))) ...
    && string(recK.name) == "kept config" && string(recK.config.Figures(1).id) == "map" && all(string(recK.config.Export.Formats) == "png") ...
    && rK.Config.Name == "edited while it runs", ...
    'the report and the run record are the started config''s (its folder, its name, its figure and formats); Config keeps the edit for the next run');
% run(Config=): the config given, not Config (the analysis app passes the one it gathered when Run was pressed)
outKC = fullfile(root, 'outKeepGiven');
cfgKC = cfgK;
cfgKC.Export.Folder = fullfile(outKC, "{Name}");
cfgKC.Report.Folder = outKC;
rK.Config = edited;   % what an edit that reached Config before the run started leaves there
RKC = rK.run(Config=cfgKC);
wantKC = arrayfun(@(n) string(fullfile(outKC, n, n + "_map.png")), names);
check(height(RKC) == 2 && all(RKC.Status == "done") && all(RKC.Plot == "map") && all(isfile(wantKC)) && ~isfolder(outKE) ...
    && startsWith(rK.RunRecordFile, string(fullfile(outKC, "analysis_runs"))) && rK.Config.Name == "edited while it runs", ...
    ['run(Config=) runs the config given, not Config (an edit that reached it before the run started): its figure, folders, ' ...
    'formats and run record; Config is left as it was']);

fprintf('\n== 12. Overwrite off with a report: the report holds the page as this run draws it, its kept files said so ==\n');
outW = fullfile(root, 'outKeptReport');
cfgW = cfg;
cfgW.Figures = cfgW.Figures(cfgW.figureIndex("map"));   % one page per dataset
cfgW.Export.Folder = fullfile(outW, "{Name}");
cfgW.Export.Formats = "png";
cfgW.Report.Enabled = false;
EphysAnalysisRunner(cfgW, LogFcn=[]).run(Datasets=1);   % its file on disk
pngW = string(fullfile(outW, names(1), names(1) + "_map.png"));
imwrite(cat(3, 255 * ones(20, 30, 'uint8'), zeros(20, 30, 'uint8'), zeros(20, 30, 'uint8')), char(pngW));   % an earlier run's file: a red square
fid = fopen(pngW, 'r'); markBytes = fread(fid, Inf, '*uint8'); fclose(fid);
cfgW.Export.Overwrite = false;
cfgW.Report.Enabled = true;
cfgW.Report.Format = "html";
cfgW.Report.EmbedFormat = "png";
cfgW.Report.Folder = outW;
rW = EphysAnalysisRunner(cfgW, LogFcn=[]);
RW = rW.run(Datasets=1);
fid = fopen(pngW, 'r'); nowBytes = fread(fid, Inf, '*uint8'); fclose(fid);
eW = [rW.Report.datasets.entries];
eW = eW([eW.plot] == "map");
HW = string(fileread(rW.ReportFiles(1)));
check(isfile(pngW) && isequal(nowBytes, markBytes) && height(RW) == 1 && RW.Status == "done" && RW.Files == pngW ...
    && contains(RW.Message, "1 kept") && contains(RW.Message, "not overwritten"), ...
    sprintf('Overwrite off: the file on disk is kept as it was, listed in Files, and the row says it was kept ("%s")', RW.Message));
check(isscalar(eW) && numel(eW.images) == 1 && eW.images{1}.data ~= string(matlab.net.base64encode(markBytes)) ...
    && isfield(eW, 'kept') && isequal(eW.kept, pngW) && contains(HW, "Kept from an earlier run") && contains(HW, names(1) + "_map.png"), ...
    ['the report embeds the page this run drew (under this run''s caption and config), not the earlier run''s file; ' ...
    'its entry and the HTML name that file as kept']);
check(isequal(rW.KeptFiles, pngW), ...
    'KeptFiles lists the kept file (the lab database''s record of the run leaves it out of its outputs: LabCapture.analysisRun)');

fprintf('\n== 13. folders mode: Selection "list" runs the folders it names (the app''s Run ticks); a project''s keys saved before, every folder ==\n');
cfgF = cfg;
cfgF.Source.Mode = "folders";
cfgF.Source.Folders = F.folders;
cfgF.Source.Selection = "list";
cfgF.Source.Datasets = [F.folders(2) + filesep, string(fullfile(root, 'not_a_folder'))];   % a trailing separator is the same folder
lastwarn('');
rF = EphysAnalysisRunner(cfgF, LogFcn=[]);
[~, widF] = lastwarn();
[selF, missF] = EphysAnalysisRunner.selectedFolders(cfgF.Source);
txtF = EphysAnalysisScript.standalone(cfgF);
cfgF.Source.Selection = "all";
rFa = EphysAnalysisRunner(cfgF, LogFcn=[]);
check(isequal(rF.Keys, F.folders(2)) && string(widF) == "EphysAnalysisRunner:UnknownDataset" && isequal(selF, F.folders(2)) ...
    && isequal(missF, string(fullfile(root, 'not_a_folder'))) && isequal(rFa.Keys, F.folders) ...
    && contains(txtF, "folders = " + EphysPipelineScript.literal(F.folders(2)) + ";"), ...
    ['folders mode with Selection "list": the runner (and so the compact script) and the standalone script take only the ' ...
    'folders Datasets names, a name that is no folder of Folders warned about; "all" takes every folder']);
% a "list" saved before folders mode had a selection of its own: a project's keys (root-relative), which the app carried
% into folders mode and folders mode ignored; they name no folder, and every folder runs, as it did then
cfgF.Source.Selection = "list";
cfgF.Source.Datasets = reshape(string(F.keys), 1, []);
lastwarn('');
rFl = EphysAnalysisRunner(cfgF, LogFcn=[]);
[~, widFl] = lastwarn();
[selFl, missFl, legacyFl] = EphysAnalysisRunner.selectedFolders(cfgF.Source);
txtFl = EphysAnalysisScript.standalone(cfgF);
IFl = cfgF.validate();
check(isequal(rFl.Keys, F.folders) && string(widFl) == "EphysAnalysisRunner:LegacySelection" && legacyFl ...
    && isequal(selFl, F.folders) && isempty(missFl) && contains(txtFl, "folders = " + EphysPipelineScript.literal(F.folders) + ";") ...
    && any(IFl.Section == "Source" & IFl.Field == "Datasets" & IFl.Severity == "warning" & contains(IFl.Message, "Every folder runs")), ...
    ['folders mode with Selection "list" of a project''s keys (saved before folders mode had ticks of its own): every folder ' ...
    'runs, as it did then (the runner, with the warning EphysAnalysisRunner:LegacySelection; the standalone script), ' ...
    'and validate lists it as a warning']);
cfgF.Source.Datasets = string(fullfile(root, 'not_a_folder'));   % absolute: a folder ticked, then taken off Folders
[selFa, missFa, legacyFa] = EphysAnalysisRunner.selectedFolders(cfgF.Source);
cfgF.Source.Datasets = "nosuch/dataset";   % relative and no folder: a project's key
[selFr, ~, legacyFr] = EphysAnalysisRunner.selectedFolders(cfgF.Source);
cfgF.Source.Datasets = string.empty(1, 0);
[selFe, ~, legacyFe] = EphysAnalysisRunner.selectedFolders(cfgF.Source);
SR = cfgF.Source;
SR.Folders = ["recA" "recB"];   % a script's relative folders
SR.Datasets = "recC";           % a folder taken off them since
[selFrel, missFrel, legacyFrel] = EphysAnalysisRunner.selectedFolders(SR);
check(~legacyFa && isempty(selFa) && isequal(missFa, string(fullfile(root, 'not_a_folder'))) ...
    && legacyFr && isequal(selFr, F.folders) && ~legacyFe && isempty(selFe) ...
    && ~legacyFrel && isempty(selFrel) && isequal(missFrel, "recC"), ...
    ['a list holding an absolute path that is no folder of Folders runs nothing and names it missing (a folder ticked, ' ...
    'then taken off); a list of relative names only, none a folder, is a project''s keys (every folder); an empty list runs nothing; ' ...
    'with relative Folders (a script''s) a relative name that is no folder of them is missing, not a project''s key']);
% a folder listed twice is one dataset: twice, a figure across sessions would average one recording twice
cfgD = cfgF;
cfgD.Source.Folders = [F.folders(1), F.folders(2), F.folders(1) + "/"];
cfgD.Source.Selection = "all";
cfgD.Source.Datasets = string.empty(1, 0);
dupLog = strings(1, 0);
    function onDupLog(m)
        dupLog(end+1) = string(m);
    end
rD = EphysAnalysisRunner(cfgD, LogFcn=@onDupLog);
nDupLog = nnz(contains(dupLog, "more than once") & contains(dupLog, F.folders(1) + "/"));
cfgD.Source.Selection = "list";
cfgD.Source.Datasets = F.folders(2);
[selD, missD, ~, againD] = EphysAnalysisRunner.selectedFolders(cfgD.Source);
cfgD.Source.Datasets = F.folders(1) + "/";
rDl = EphysAnalysisRunner(cfgD, LogFcn=[]);
check(isequal(rD.Keys, F.folders([1 2])) && numel(rD.Outputs) == 2 && height(rD.sessionTable()) == 2 && nDupLog == 1 ...
    && isequal(selD, F.folders(2)) && isempty(missD) && isempty(againD) && isequal(rDl.Keys, F.folders(1)), ...
    ['a folder Source.Folders lists twice (with and without a closing separator) is one dataset, all or ticked, and the Log ' ...
    'says once which entry was left out']);

fprintf('\n== 14. a run that throws: its run record says so, the files written before the error listed; the error goes on ==\n');
outX = fullfile(root, 'outFails');
cfgX = cfg;
cfgX.Name = "fails at the report";
cfgX.Figures = cfgX.Figures(cfgX.figureIndex("map"));   % one page per dataset
cfgX.Export.Folder = fullfile(outX, "{Name}");
cfgX.Export.Formats = "png";
cfgX.Report.Format = "both";   % the HTML first, then the PDF, which fails
cfgX.Report.Folder = outX;
rX = EphysAnalysisRunner(cfgX, LogFcn=[]);
    function onFailProgress(~, msg)
        if startsWith(msg, "Writing the report: joining")   % the PDF's last step: the HTML is written
            error('test_EphysAnalysisRunner:Stopped', 'the disk is full');
        end
    end
rX.ProgressFcn = @onFailProgress;
idX = "";
try
    rX.run();
catch ME
    idX = string(ME.identifier);
end
rX.ProgressFcn = [];
recX = struct('outcome', "", 'error', "", 'reportFiles', {{}}, 'results', {{}});
if rX.RunRecordFile ~= "" && isfile(rX.RunRecordFile); recX = jsondecode(fileread(rX.RunRecordFile)); end
htmlX = string(fullfile(outX, "analysis_report.html"));
pngX = arrayfun(@(n) string(fullfile(outX, n, n + "_map.png")), names);
check(idX == "test_EphysAnalysisRunner:Stopped" && isequal(rX.ReportFiles, htmlX) && isfile(htmlX) && all(isfile(pngX)) ...
    && height(rX.Results) == 2 && all(rX.Results.Status == "done") && all(ismember(pngX, rX.Results.Files)), ...
    sprintf(['a run that throws while it writes the PDF report: the error reaches the caller (%s); the HTML written ' ...
    'before it is in ReportFiles, both datasets'' figure files in Results'], idX));
check(startsWith(rX.RunRecordFile, string(fullfile(outX, "analysis_runs"))) && string(recX.outcome) == "failed" ...
    && string(recX.error) == "test_EphysAnalysisRunner:Stopped: the disk is full" && isequal(string(recX.reportFiles), htmlX) ...
    && numel(recX.results) == 2, ...
    'its run record is written all the same: outcome "failed", the error, the HTML report and both rows');

fprintf('\n== 15. a run draws in the plot design and remembered looks it started with: a change while it goes is the next run''s ==\n');
prefsLooks = AppPrefs.useTemporary();   % the design and the remembered looks are preferences: a store of the test's own
outLR = fullfile(root, 'outLooksRef');
outLE = fullfile(root, 'outLooksEdited');
cfgLk = cfg;
cfgLk.Figures = cfgLk.Figures(cfgLk.figureIndex("map"));   % one page per dataset
cfgLk.Export.Formats = "png";
cfgLk.Report.Enabled = false;
cfgLk.Export.Folder = fullfile(outLR, "{Name}");
EphysAnalysisRunner(cfgLk, LogFcn=[]).run();   % both pages in the Default design, no look remembered
cfgLk.Export.Folder = fullfile(outLE, "{Name}");
rLk = EphysAnalysisRunner(cfgLk, LogFcn=[]);   % its pages drawn here (Workers 0)
nLooks = 0;
    function onLooksProgress(~, msg)
        if nLooks == 0 && startsWith(msg, "Dataset " + names(2))   % between the two datasets' pages
            PlotDesign.use("Night");   % what the app's Design list does while a run goes
            PlotAesthetics.setUserRules("figure", struct('role', "plotTitle", 'group', "", 'property', "FontSize", 'value', 17));
            nLooks = 1;
        end
    end
rLk.ProgressFcn = @onLooksProgress;
RLk = rLk.run();
rLk.ProgressFcn = [];
designLk = PlotDesign.currentName();
rulesLk = PlotAesthetics.userRules("figure");
clear prefsLooks
[sameLk, pngsLk] = samePngs(outLR, outLE);
check(nLooks == 1 && designLk == "Night" && isscalar(rulesLk) && height(RLk) == 2 && all(RLk.Status == "done") ...
    && sameLk && numel(pngsLk) == 2 && isempty(rLk.PageLooks), ...
    ['a design chosen and a look remembered while the run goes (from its ProgressFcn, before the second dataset) do not ' ...
    'reach its pages: both drawn as in a run with neither, pixel for pixel; the run forgets its looks when it ends']);

fprintf('\n== 16. a figure that fails or is canceled part way: its row lists the files its finished pages wrote ==\n');
cfgP = cfg;
cfgP.Figures = cfgP.Figures(cfgP.figureIndex("card"));   % two units per dataset: a page each
cfgP.Export.Formats = "png";
cfgP.Report.Format = "html";
outP = fullfile(root, 'outPartFailed');
cfgP.Export.Folder = fullfile(outP, "{Name}");
cfgP.Report.Folder = outP;
rP = EphysAnalysisRunner(cfgP, LogFcn=[]);   % its pages drawn here (Workers 0): page 1 is written before page 2 is computed
    function onPartFailedProgress(~, msg)
        if msg == names(1) + ": card (2/2)"
            error('test_EphysAnalysisRunner:SecondUnit', 'the second unit cannot be read');
        end
    end
rP.ProgressFcn = @onPartFailedProgress;
RP = rP.run();
rP.ProgressFcn = [];
rowP = RP(RP.Dataset == names(1) & RP.Plot == "card", :);
fP = splitFiles(rowP.Files);
check(height(rowP) == 1 && rowP.Status == "error" && contains(rowP.Message, "the second unit cannot be read") ...
    && isscalar(fP) && isfile(fP) && startsWith(fP, string(fullfile(outP, names(1)))) && endsWith(fP, ".png") ...
    && all(RP.Status(RP.Dataset == names(2)) == "done") && ~isempty(rP.ReportFiles) && any(rP.WrittenFiles == fP), ...
    ['a figure that fails after its first page was written: its error row lists that page''s file (so the run record ' ...
    'and the lab database''s record name it); the other dataset runs and the report is written']);
outPC = fullfile(root, 'outPartCanceled');
cfgP.Export.Folder = fullfile(outPC, "{Name}");
cfgP.Report.Folder = outPC;
rPC = EphysAnalysisRunner(cfgP, LogFcn=[]);
    function onPartCanceledProgress(~, msg)
        if msg == names(1) + ": card (2/2)"; rPC.cancel(); end
    end
rPC.ProgressFcn = @onPartCanceledProgress;
RPC = rPC.run();
rPC.ProgressFcn = [];
rowPC = RPC(RPC.Dataset == names(1) & RPC.Plot == "card", :);
fPC = splitFiles(rowPC.Files);
check(height(rowPC) == 1 && rowPC.Status == "canceled" && isscalar(fPC) && isfile(fPC) ...
    && startsWith(fPC, string(fullfile(outPC, names(1)))) && all(RPC.Status(RPC.Dataset == names(2)) == "canceled") ...
    && all(RPC.Files(RPC.Dataset == names(2)) == ""), ...
    'a figure canceled after its first page was written: its canceled row lists that file; the figures not reached list none');
rPQ = EphysAnalysisRunner(cfgP, LogFcn=@throwOnCanceledLine);   % a LogFcn that throws on the run's "Canceled." line
    function onQuietCancelProgress(~, msg)
        if msg == names(1) + ": card (2/2)"; rPQ.cancel(); end
    end
rPQ.ProgressFcn = @onQuietCancelProgress;
whyPQ = "";
try
    rPQ.run(Export=false, Report=false);
catch ME
    whyPQ = string(ME.message);
end
rPQ.ProgressFcn = [];
recPQ = struct('outcome', "");
if rPQ.RunRecordFile ~= "" && isfile(rPQ.RunRecordFile); recPQ = jsondecode(fileread(rPQ.RunRecordFile)); end
check(whyPQ == "" && string(recPQ.outcome) == "canceled", ...
    sprintf(['a LogFcn that throws on the run''s "Canceled." line is a warning: the run is recorded canceled, not ' ...
    'failed, and returns (%s)'], whyPQ));
rPE = EphysAnalysisRunner(cfgP, LogFcn=@throwOnDoneLine);   % a LogFcn that throws on a figure's "done" line
lastwarn('');
RPE = rPE.run(Datasets=1, Export=false, Report=false);   % rows, and no report to add an entry to
[~, widPE] = lastwarn();
heardPE = "";
try
    rPE.LogFcn = @(m) error('test_EphysAnalysisRunner:LogClosed', 'the Log is closed');   % every line now
    rPE.addFailureEntry(cfgP.Figures(1), "error", "the second unit cannot be read", names(1), "card");
catch ME
    heardPE = string(ME.message);
end
rPE.LogFcn = [];
check(height(RPE) == 1 && RPE.Status == "done" && string(widPE) == "EphysAnalysisRunner:LogFcn", ...
    sprintf(['a LogFcn that throws on a figure''s "done" line is a warning: the figure stays one "done" row, with no ' ...
    'second "error" row (%d row(s): %s)'], height(RPE), strjoin(RPE.Status, ", ")));
check(heardPE == "" && contains(rPE.Results.Message(end), "its report entry could not be added"), ...
    ['a failed figure''s report entry that cannot be added (here: no report) is no error, even with a LogFcn that ' ...
    'throws: the row says so, so its own error stays and the run goes on']);
% a page whose PDF page cannot be written after its figure file was: that file is in the figure's error row
outPS = fullfile(root, 'outPageFails');
cfgPS = cfgP;
cfgPS.Export.Folder = fullfile(outPS, "{Name}");
cfgPS.Report.Folder = outPS;
cfgPS.Report.Format = "pdf";   % each page also goes to the PDF report's page folder
rPS = EphysAnalysisRunner(cfgPS, LogFcn=[]);
    function onPageFailsProgress(~, msg)
        pf = rPS.Report.pageFolder;
        if msg == names(1) + ": card (1/2)" && ~isfolder(pf) && ~isfile(pf)
            fid = fopen(pf, 'w'); fclose(fid);   % a file where the page folder goes: the first page's PDF page cannot be written
        elseif msg == "Dataset " + names(2) && isfile(pf)
            delete(pf);   % the second dataset's pages, and the report, as usual
        end
    end
rPS.ProgressFcn = @onPageFailsProgress;
whyPS = "";
try
    RPS = rPS.run();
catch ME
    RPS = rPS.Results;
    whyPS = string(ME.message);
end
rPS.ProgressFcn = [];
rowPS = RPS(RPS.Dataset == names(1) & RPS.Plot == "card", :);
fPS = splitFiles(rowPS.Files);
check(height(rowPS) == 1 && rowPS.Status == "error" && isscalar(fPS) && isfile(fPS) && endsWith(fPS, ".png") ...
    && startsWith(fPS, string(fullfile(outPS, names(1)))) && any(rPS.WrittenFiles == fPS) && isempty(rPS.StrayFiles), ...
    sprintf(['a page whose PDF page fails after its figure file was written: the figure''s error row lists that file ' ...
    '(and the run counts it as its own) (%s; %s)'], strjoin(RPS.Status, ", "), whyPS));

fprintf('\n== 17. two datasets'' pages with one file name: the first is written, the second neither "kept" nor written over ==\n');
cfgO = cfg;
cfgO.Figures = cfgO.Figures(cfgO.figureIndex("map"));   % one page per dataset
cfgO.Export.Formats = "png";
cfgO.Export.FilenamePattern = "{Plot}";   % no {Name} here ...
outO = fullfile(root, 'outOneName');
cfgO.Export.Folder = outO;                % ... nor here: both datasets' pages have one file (validate warns of it)
cfgO.Report.Enabled = false;
cfgO.Export.Overwrite = false;
rO = EphysAnalysisRunner(cfgO, LogFcn=[]);
RO = rO.run();
fO1 = splitFiles(RO.Files(RO.Dataset == names(1)));
fO2 = splitFiles(RO.Files(RO.Dataset == names(2)));
mO2 = RO.Message(RO.Dataset == names(2));
check(isscalar(fO1) && isfile(fO1) && isempty(fO2) && height(RO) == 2 && all(RO.Status == "done") ...
    && contains(mO2, "1 not written: this run already wrote a file at that path") && ~contains(mO2, "kept") ...
    && isempty(rO.KeptFiles) && isequal(rO.WrittenFiles, fO1), ...
    ['Export.Overwrite off, two datasets'' pages with one file name: the first is written and in its row; the second is ' ...
    'not written, nor "kept from an earlier run" (KeptFiles empty: the lab database records the file once, the first''s ' ...
    'output), and its row says so']);
pxO1 = imread(fO1);   % the first dataset's page
cfgO.Export.Overwrite = true;
rO2 = EphysAnalysisRunner(cfgO, LogFcn=[]);
RO2 = rO2.run();
pxO2 = imread(fO1);
check(isequal(splitFiles(RO2.Files(RO2.Dataset == names(1))), fO1) && isempty(splitFiles(RO2.Files(RO2.Dataset == names(2)))) ...
    && contains(RO2.Message(RO2.Dataset == names(2)), "1 not written") && isequal(size(pxO1), size(pxO2)) ...
    && nnz(any(pxO1 ~= pxO2, 3)) <= 16, ...
    ['Export.Overwrite on: the second dataset''s page is not written over the first''s within the run (the file holds the ' ...
    'first dataset''s page, as its row says), and its row says so']);
outOS = fullfile(root, 'outOneNameScript');
cfgOS = cfgO;   % Overwrite on
cfgOS.Export.Folder = outOS;
scriptO = fullfile(root, 'scripts', 'one_name_standalone.m');
txtO = EphysAnalysisScript.standalone(cfgOS, File=scriptO);
outSO = runScript(scriptO);
[sameO, pngsO] = samePngs(outO, outOS);
check(sameO && isscalar(pngsO) && contains(outSO, "not written: this script already wrote a file at that path") ...
    && contains(txtO, "runFiles = [runFiles written];"), ...
    ['the standalone script follows the run''s rule: one file, the first dataset''s page, pixel for pixel the run''s; ' ...
    'the second dataset''s said not written']);

fprintf('\n== 18. a dataset that cannot be read: its figures are "error" rows and the run goes on ==\n');
outU = fullfile(root, 'outUnreadable');
cfgU = cfg;
cfgU.Figures = cfgU.Figures(cfgU.figureIndex("map"));   % one page per dataset
cfgU.Export.Folder = fullfile(outU, "{Name}");
cfgU.Export.Formats = "png";
cfgU.Report.Format = "html";
cfgU.Report.Folder = outU;
rU = EphysAnalysisRunner(cfgU, LogFcn=[]);   % no source read yet
badFile = rU.Outputs(1).signalFile("LFP");
movefile(badFile, badFile + ".away");
restoreBad = onCleanup(@() movefile(badFile + ".away", badFile, 'f'));
writelines("not a MAT-file", badFile);
whyU = "";
BU = [];
try
    RU = rU.run();
    specU = cfg.figureFor("card");
    specU.panels(2).options.yLimMode = "batch";
    BU = rU.batchYLimits([1 2], specU);
catch ME
    RU = rU.Results;
    whyU = string(ME.message);
end
clear restoreBad
htmlU = "";
if ~isempty(rU.ReportFiles) && isfile(rU.ReportFiles(1)); htmlU = string(fileread(rU.ReportFiles(1))); end
check(whyU == "" && height(RU) == 2 && RU.Status(1) == "error" && startsWith(RU.Message(1), "cannot read the dataset: ") ...
    && RU.Status(2) == "done" && contains(htmlU, "cannot read the dataset") && contains(htmlU, names(1)), ...
    sprintf(['a dataset with a damaged extract: an "error" row "cannot read the dataset: ...", listed in the report; the ' ...
    'other dataset runs and the report is written (%s)'], whyU));
check(isscalar(BU) && BU.n == nObs(2), 'batchYLimits leaves the unreadable dataset out of the shared range and measures the other');

fprintf('\n== 19. two datasets of one name, a report per dataset: the second does not replace the first ==\n');
[~, leaf, leafExt] = fileparts(F.folders(1));
twins = [string(fullfile(root, 'twinA', leaf + leafExt)); string(fullfile(root, 'twinB', leaf + leafExt))].';
for q = 1:2
    mkdir(twins(q));
    copyfile(F.folders(1), twins(q));   % the folder's contents
end
outT = fullfile(root, 'outTwins');
cfgT = cfg;
cfgT.Source.Mode = "folders";
cfgT.Source.Folders = twins;
cfgT.Figures = cfgT.Figures(cfgT.figureIndex("map"));
cfgT.Report.PerDataset = true;
cfgT.Report.Format = "html";
cfgT.Report.Folder = outT;
rT = EphysAnalysisRunner(cfgT, LogFcn=[]);
RT = rT.run(Export=false, Report=true);
stemT = "analysis_report_" + regexprep(rT.Names(1), '[^\w\-\.]', '_');
wantT = [string(fullfile(outT, stemT + ".html")), string(fullfile(outT, stemT + "_2.html"))];
check(rT.Names(1) == rT.Names(2) && height(RT) == 2 && all(RT.Status == "done") && isequal(rT.ReportFiles, wantT) ...
    && all(isfile(wantT)), 'two datasets of one name: <FileName>_<Name>.html, then <FileName>_<Name>_2.html');
cfgTS = cfgT;
cfgTS.Export.Enabled = false;   % the reports alone
cfgTS.Report.Enabled = true;
cfgTS.Report.Folder = fullfile(root, 'outTwinsScript');
tsFile = fullfile(root, 'scripts', 'run_twins.m');
EphysAnalysisScript.standalone(cfgTS, File=tsFile);
outTS = runScript(tsFile);
check(all(isfile(fullfile(cfgTS.Report.Folder, stemT + [".html" "_2.html"]))), ...
    "the standalone script's reports of two datasets of one name do not replace each other either: " + outTS);

fprintf('\n================  %d passed, %d failed  ================\n', nPass, nFail);
if nFail > 0
    error('test_EphysAnalysisRunner:Failures', '%d checks failed.', nFail);
end
end


function throwOnCanceledLine(msg)
%throwOnCanceledLine  A LogFcn that throws on the run's "Canceled." line.
if string(msg) == "Canceled."
    error('test_EphysAnalysisRunner:LogClosed', 'the Log is closed');
end
end


function throwOnDoneLine(msg)
%throwOnDoneLine  A LogFcn that throws on a figure's "done" line.
if contains(string(msg), " done (")
    error('test_EphysAnalysisRunner:LogClosed', 'the Log is closed');
end
end


function f = splitFiles(s)
%splitFiles  A Results row's Files ("a; b") as a string row; none for "".
f = reshape(strtrim(split(string(s), ";")), 1, []);
f = f(f ~= "");
end


function [r, H] = runOrder(cfg, order, folder)
%runOrder  Dataset 1's report (no figure files) in Report.Order ORDER, into FOLDER: the runner and the HTML text.
cfg.Report.Order = order;
cfg.Report.Folder = folder;
r = EphysAnalysisRunner(cfg, LogFcn=[]);
r.run(Datasets=1, Export=false, Report=true);
H = string(fileread(r.ReportFiles(endsWith(r.ReportFiles, ".html"))));
end


function [same, na] = samePngs(dirA, dirB)
%samePngs  Whether two folders hold the same PNGs (by relative path), pixel for pixel.
%   Seen intermittently: a handful of antialiased pixels of one text label
%   (the x label's box) in the first figure page of a run; tolerated, any
%   wider difference is a failure. NA: the relative names in DIRA.
pa = dir(fullfile(dirA, '**', '*.png')); pb = dir(fullfile(dirB, '**', '*.png'));
na = sort(string(erase(fullfile({pa.folder}, {pa.name}), string(dirA))));
nb = sort(string(erase(fullfile({pb.folder}, {pb.name}), string(dirB))));
same = ~isempty(na) && isequal(na, nb);
if ~isequal(na, nb); fprintf(2, '    A: %s\n    B: %s\n', strjoin(na, ", "), strjoin(nb, ", ")); end
for k = 1:min(numel(na), numel(nb))
    ia = imread(fullfile(dirA, na(k))); ib = imread(fullfile(dirB, nb(k)));
    ok = isequal(ia, ib);
    if ~ok
        if isequal(size(ia), size(ib))
            nDiff = nnz(any(ia ~= ib, 3));
            [rr, cc] = find(any(ia ~= ib, 3));
            fprintf(2, '    %s differs: %d pixels, rows %d-%d, cols %d-%d of %s\n', na(k), nDiff, ...
                min(rr), max(rr), min(cc), max(cc), mat2str(size(ia)));
            ok = nDiff <= 16 && max(rr) - min(rr) < 20 && max(cc) - min(cc) < 60;
        else
            fprintf(2, '    %s differs in size: %s vs %s\n', na(k), mat2str(size(ia)), mat2str(size(ib)));
        end
    end
    same = same && ok;
end
end


function out = runScript(file) %#ok<INUSD> used inside evalc
%runScript  Run a script in its own workspace and capture what it prints.
out = evalc('run(file)');
end


function sz = pdfPageSizeCm(file)
%pdfPageSizeCm  The first page's width and height, cm (PDFBox).
doc = org.apache.pdfbox.pdmodel.PDDocument.load(java.io.File(char(file)));
closer = onCleanup(@() doc.close());
box = doc.getPage(0).getMediaBox();
sz = [box.getWidth() box.getHeight()] / 72 * 2.54;
end


function S = pdfPageSizesCm(file)
%pdfPageSizesCm  Every page's width and height, cm (PDFBox): a row a page.
doc = org.apache.pdfbox.pdmodel.PDDocument.load(java.io.File(char(file)));
closer = onCleanup(@() doc.close());
n = doc.getNumberOfPages();
S = zeros(n, 2);
for p = 1:n
    box = doc.getPage(p - 1).getMediaBox();
    S(p, :) = [box.getWidth() box.getHeight()] / 72 * 2.54;
end
end


function ok = onSheet(L)
%onSheet  Whether reportPageLayout's pages lie inside the 1 cm margins, none overlapping another.
P = L.pos;
tol = 1e-9;
ok = all(P(:, 1) >= 1 - tol & P(:, 2) >= 1 - tol & P(:, 1) + P(:, 3) <= L.sheetCm(1) - 1 + tol ...
    & P(:, 2) + P(:, 4) <= L.sheetCm(2) - 1 + tol);
for a = 1:size(P, 1)
    for b = a + 1:size(P, 1)
        apart = P(a, 1) + P(a, 3) <= P(b, 1) + tol || P(b, 1) + P(b, 3) <= P(a, 1) + tol ...
            || P(a, 2) + P(a, 4) <= P(b, 2) + tol || P(b, 2) + P(b, 4) <= P(a, 2) + tol;
        ok = ok && apart;
    end
end
end


function T = pdfPageTexts(file)
%pdfPageTexts  Each page's text, whitespace collapsed (PDFBox, as writePdfReport joins the pages).
doc = org.apache.pdfbox.pdmodel.PDDocument.load(java.io.File(char(file)));
closer = onCleanup(@() doc.close());
strip = org.apache.pdfbox.text.PDFTextStripper();
n = doc.getNumberOfPages();
T = strings(n, 1);
for p = 1:n
    strip.setStartPage(p);
    strip.setEndPage(p);
    T(p) = strtrim(regexprep(string(strip.getText(doc)), '\s+', ' '));
end
end


function showHtmlDiff(a, b)
%showHtmlDiff  Print the first lines where two HTML reports differ.
la = splitlines(a); lb = splitlines(b);
n = 0;
for k = 1:max(numel(la), numel(lb))
    x = ""; y = "";
    if k <= numel(la); x = la(k); end
    if k <= numel(lb); y = lb(k); end
    if x ~= y
        fprintf(2, '    line %d\n      A: %s\n      B: %s\n', k, extractBefore(x + blanks(300), 301), extractBefore(y + blanks(300), 301));
        n = n + 1;
        if n >= 4; return; end
    end
end
end


function h = normalizeHtml(h)
h = string(h);
h = regexprep(h, '<span class="created">[^<]*</span>', '<span class="created"></span>');
h = regexprep(h, 'data:image/png;base64,[^"]+', 'data:image/png;base64,');
h = regexprep(h, '<pre class="config">.*?</pre>', '<pre class="config"></pre>');
end


function rmdirQuiet(root)
if isfolder(root)
    try
        rmdir(root, 's');
    catch
    end
end
end
