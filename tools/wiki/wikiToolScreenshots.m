function files = wikiToolScreenshots(outFolder, opts)
%wikiToolScreenshots  Take the wiki's screenshots of the other windows headlessly.
%   FILES = wikiToolScreenshots(OUTFOLDER, Project=P) takes the shots of
%   the windows besides EphysPipelineApp's tabs, over P, a synthetic
%   project wikiScreenshots has run (its Project= folder) or a copy of a
%   real one (its folder, or its folder of outputs), and saves each
%   with exportapp (the example figures: as the analysis run wrote them)
%   into OUTFOLDER under the name the wiki's images/ folder uses:
%     probe-designer.png    ProbeDesignerApp: a generated 2 x 8
%                           multi-column probe, Build pressed (needs a
%                           Python with probeinterface: Python)
%     channel-mapper.png    ChannelMapperApp on the bank's saved mapping
%                           H64LP_A4x16-Poly2_RHD2164, site 1 selected
%     manifest-viewer.png   ManifestViewerApp on the first dataset's
%                           manifest, Summary tab
%     impedance-viewer.png  ImpedanceViewer on the first Intan impedance
%                           file under P's recordings, on Probe (left out
%                           when there is none: a synthetic project)
%     analysis-data-tab.png       EphysFigGenApp at 1240x800 on P:
%                           Data tab, first dataset active
%     analysis-alignment-tab.png  Alignment tab: Stim onset, grouped by Depth
%     analysis-figures-tab.png    Figures tab: the unit card (a raster
%                           over a PSTH) and its preview of the first unit,
%                           the Panels section (each panel's Position and
%                           Size) in view and Arrange on, a box over each
%                           panel (without the Image Processing Toolbox,
%                           the preview as it is)
%     analysis-export-tab.png     Export tab after Plan and a run of every
%                           figure on the first dataset
%     analysis-example-unit-card.png  the PNGs that run wrote: the first
%     analysis-example-heatmap.png    unit's card, and the dataset's heat
%     analysis-example-corrmap.png    map and unit correlation
%     dataset-browser.png   EphysDatasetBrowser on P, every dataset ticked:
%                           sorted units around Stim onset, grouped by
%                           Depth, after Compute
%     dataset-browser-details.png  its Details window after that Compute
%   The analysis config is "Synthetic quick look": the default event (the
%   first Stim onset of each trial, -0.2 to 0.8 s), grouped by Depth, the
%   figures unit_card (raster over PSTH), tuning, heatmap, probemap,
%   corrmap (over every epoch) and lfp (a continuous panel), the per-unit
%   figures (unit_card, tuning) on at most six units, PNG figures at 100
%   dpi. The run writes its figures and report into P (the analysis
%   folders next to the recording). On a real project the config is "Quick
%   look", the event window is Window, and the dataset and the unit shown
%   are Dataset and Unit.
%   Run it with MATLAB R2025a under -batch (see README.md here):
%     matlab -batch "addpath('C:\src\ephys_analysis\tools\wiki'); wikiToolScreenshots('C:\temp\shots', Source='C:\temp\src', Project='C:\temp\wiki_shots\synthetic_ephys')"
%
%   Options
%     Project  (required) the synthetic project folder, run by
%              wikiScreenshots, or a copy of a real project's folder (never
%              the project itself: figures, a report and the browser's
%              result file are written into it). It needs the behavior files
%     Dataset  name of the dataset to show (default: the first)
%     Unit     id of the sorted unit to show and to draw the example unit
%              card of (default: the first)
%     Window   [pre post] seconds around the event (default: the config's)
%     Filter   trial filter of the analysis app and the browser, for a
%              parameter with many levels: "Depth <= -12 | Depth == 0"
%              (default: every trial)
%     Probe    probe .json for impedance-viewer.png (default: none)
%     Impedance  folder to look for impedance files in (default: Project)
%     Python   python.exe the probe designer runs (default: the "kilosort"
%              conda environment the pipeline app finds by itself)
%     Source   source tree to run (default: this repository); only its
%              pipeline, analysis, vendor and toolboxes folders go on the path
%     Shots    names of the shots to take (default: all, as listed above)
%     Wait     seconds to let a window render before each shot (default 2)
%
%   Every shot is in the light theme (wikiLightTheme).
%
%   The apps keep their preferences in a temporary file for the run
%   (AppPrefs.useTemporary), so they start from the defaults and your own
%   preferences are never read or changed. SOURCE must be a commit that
%   has AppPrefs.
%
%   See also wikiScreenshots, AppPrefs, EphysFigGenApp, exportapp.

arguments
    outFolder (1,1) string
    opts.Project (1,1) string {mustBeFolder}
    opts.Source (1,1) string = string(fileparts(fileparts(fileparts(mfilename('fullpath')))))
    opts.Dataset (1,1) string = ""
    opts.Unit (1,1) double = NaN
    opts.Window (1,:) double = []
    opts.Filter (1,1) string = ""
    opts.Probe (1,1) string = ""
    opts.Impedance (1,1) string = ""
    opts.Python (1,1) string = ""
    opts.Shots (1,:) string = ["probe-designer.png" "channel-mapper.png" "manifest-viewer.png" "impedance-viewer.png" ...
        "analysis-data-tab.png" "analysis-alignment-tab.png" "analysis-figures-tab.png" "analysis-export-tab.png" ...
        "analysis-example-unit-card.png" "analysis-example-heatmap.png" "analysis-example-corrmap.png" ...
        "dataset-browser.png" "dataset-browser-details.png"]
    opts.Wait (1,1) double {mustBeNonnegative} = 2
end

src = opts.Source;
addpath(src);   % addpath_nogit and the root-level functions
for d = ["pipeline" "analysis" "vendor" "toolboxes"]
    if isfolder(fullfile(src, d)); addpath_nogit(fullfile(src, d)); end
end
fprintf('app: %s\n', which('EphysFigGenApp'));
if ~isfolder(outFolder); mkdir(outFolder); end
proj = opts.Project;
realData = ~isfile(fullfile(proj, "synthetic_pipeline.json"));   % a copy of a real project, not the synthetic one
files = strings(1, 0);
wikiLightTheme();   % the wiki's pictures are light, whatever this computer's theme

restorePrefs = AppPrefs.useTemporary(); %#ok<NASGU> the apps start from no preferences; yours are untouched

% The designer and the mapper open from the pipeline app (its Python
% runs probeinterface, its probe folder takes what they save).
if want("probe-designer.png") || want("channel-mapper.png")
    app = EphysPipelineApp;
    closeApp = onCleanup(@() delete(app.Fig));
    if opts.Python ~= ""
        app.PythonExeField.Value = char(opts.Python);
    elseif string(app.PythonExeField.Value) == ""
        app.PythonExeField.Value = char(app.defaultPythonExe());
    end
    if want("probe-designer.png")
        pd = ProbeDesignerApp(app, 16);
        pd.SourceDrop.Value = 'generate';
        pd.SourceDrop.ValueChangedFcn(pd.SourceDrop, []);
        pd.GenTypeDrop.Value = 'Multi-column';
        pd.GenTypeDrop.ValueChangedFcn(pd.GenTypeDrop, []);
        pd.LabelChk.Value = true;
        pd.BuildButton.ButtonPushedFcn(pd.BuildButton, []);
        shot(pd.Fig, "probe-designer.png");
        delete(pd.Fig);
    end
    if want("channel-mapper.png")
        bank = fullfile(src, "pipeline", "hardware");
        m = ChannelMapperApp(app, BankFolder=bank, Mapping=fullfile(bank, "mappings", "H64LP_A4x16-Poly2_RHD2164.json"));
        m.select("site", 1);
        shot(m.Fig, "channel-mapper.png");
        delete(m);
    end
    clear closeApp
end

if want("manifest-viewer.png")
    M = dir(fullfile(proj, '**', '*_manifest.json'));
    [~, f] = fileparts(string({M.folder}));
    M = M(string({M.name}) == f + "_manifest.json");   % the datasets' (not the Copy tab's session_manifest.json)
    m = 1;
    if opts.Dataset ~= ""; m = find(string({M.name}) == opts.Dataset + "_manifest.json", 1); end
    v = ManifestViewerApp(fullfile(M(m).folder, M(m).name));
    shot(v.Fig, "manifest-viewer.png");
    delete(v);
end

if want("impedance-viewer.png")
    d = opts.Impedance;
    if d == ""; d = proj; end
    I = dir(fullfile(d, '**', '*_impedance.csv'));
    if isempty(I)
        fprintf('no impedance file under %s: no impedance-viewer.png\n', d);
    else
        v = ImpedanceViewer(fullfile(I(1).folder, I(1).name), Probe=opts.Probe);
        shot(v.Fig, "impedance-viewer.png");
        delete(v);
    end
end

analysisShots = ["analysis-data-tab.png" "analysis-alignment-tab.png" "analysis-figures-tab.png" "analysis-export-tab.png" ...
    "analysis-example-unit-card.png" "analysis-example-heatmap.png" "analysis-example-corrmap.png"];
if any(ismember(analysisShots, opts.Shots))
    a = EphysFigGenApp(proj);    % a new config over the project, scanned
    closeAnalysis = onCleanup(@() delete(a.Fig));
    a.Fig.Position = [40 40 1240 800];
    cfg = a.gatherConfig();
    cfg.Name = "Synthetic quick look";
    if realData; cfg.Name = "Quick look"; end
    if ~isempty(opts.Window)
        cfg.Defaults.Window.pre = opts.Window(1);
        cfg.Defaults.Window.post = opts.Window(2);
    end
    cfg.Defaults.Selection.groupBy = "Depth";
    cfg.Defaults.Selection.filter = opts.Filter;
    cfg.Export.Formats = "png";
    cfg.Export.Dpi = 100;
    T = EphysAnalysisConfig.figureTemplates();
    ids = struct('rasterPsth', "unit_card", 'tuning', "tuning", 'heatmap', "heatmap", 'probemap', "probemap", ...
        'corrmap', "corrmap", 'continuous', "lfp");
    for t = string(fieldnames(ids)).'
        f = T.Figure{T.Template == t};
        f.id = ids.(t);
        if t == "corrmap"
            f.selection = trialSelection(filter=opts.Filter);   % over all epochs: a Depth group of two epochs has no correlation
        end
        cfg = cfg.addFigure(f);
        if ismember(t, ["rasterPsth" "tuning"]) && isnan(opts.Unit)   % drawn per unit (the heat map, probe map and corrmap: once for the dataset)
            cfg.Figures(end).observe.units.maxUnits = 6;   % a few units' pages
        end
    end
    a.applyConfig(cfg);
    ds = 1;
    if opts.Dataset ~= ""; ds = find(a.Runner.Names == opts.Dataset, 1); end
    a.selectDataset(ds);

    a.selectTab(a.TabData);
    shot(a.Fig, "analysis-data-tab.png");
    a.selectTab(a.TabAlign);
    shot(a.Fig, "analysis-alignment-tab.png");
    a.selectTab(a.TabFigures);
    a.onFigureSelected(1);
    a.refreshFigureObservations();
    if ~isnan(opts.Unit)   % the unit to show, picked over the preview
        a.FigureObservationDropDown.Value = find(a.FigureObservations.unitId == opts.Unit, 1);
        a.onFigureObservationChanged();
    end
    a.refreshFigurePreview(Force=true);
    a.gotoFigureSection("arrangement");   % the Layout section: New panel..., the Page (size, Boxes mean, Padding), the app preferences
    if toolboxAvailable("images", "Image_Toolbox")   % Arrange needs it (installed and licensed, as onArrangeToggled asks)
        a.FigureArrangeButton.Value = true;
        a.onArrangeToggled();             % a box over each panel
    end
    drawnow;
    shot(a.Fig, "analysis-figures-tab.png");
    if a.FigureArrange
        a.FigureArrangeButton.Value = false;
        a.onArrangeToggled();
    end
    if any(ismember(analysisShots(4:end), opts.Shots))
        if ~isnan(opts.Unit)   % the per-unit figures of that unit alone
            cfg = a.gatherConfig();
            for k = 1:numel(cfg.Figures)
                if ismember(string(cfg.Figures(k).id), ["unit_card" "tuning"]); cfg.Figures(k).observe.units.ids = opts.Unit; end
            end
            a.applyConfig(cfg);
            a.selectDataset(ds);
        end
        a.selectTab(a.TabExport);
        a.onPlan();
        a.onRunExport(Datasets=ds);
        shot(a.Fig, "analysis-export-tab.png");
        for k = ["unit_card" "heatmap" "corrmap"]
            name = "analysis-example-" + replace(k, "_", "-") + ".png";
            if ~want(name); continue; end
            F = dir(fullfile(a.LastExportFolder, "*_" + k + "*.png"));
            copyfile(fullfile(F(1).folder, F(1).name), fullfile(outFolder, name));
            files(end+1) = fullfile(outFolder, name); %#ok<AGROW>
            fprintf('wrote %s (from %s)\n', files(end), F(1).name);
        end
    end
end

if want("dataset-browser.png") || want("dataset-browser-details.png")
    B = EphysDatasetBrowser(proj, Splash=false, Workers=0);   % no saved state: the scan ticks every dataset
    closeBrowser = onCleanup(@() delete(B));
    S = B.Settings;
    S.ref = eventRef(line="Stim");
    S.selection.groupBy = "Depth";
    S.selection.filter = opts.Filter;
    if ~isempty(opts.Window); S.window = epochWindow(S.window, pre=opts.Window(1), post=opts.Window(2)); end
    B.Settings = S;
    B.compute();
    shot(B.Fig, "dataset-browser.png");
    if want("dataset-browser-details.png")
        w = B.showDetails();
        if ~isempty(w); shot(w, "dataset-browser-details.png"); end
    end
    clear closeBrowser
end


    function tf = want(name)
        tf = any(opts.Shots == name);
    end

    function shot(fig, name)
        if ~want(name); return; end
        drawnow; pause(opts.Wait); drawnow;
        f = fullfile(outFolder, name);
        exportapp(fig, f);
        files(end+1) = f;
        fprintf('wrote %s\n', f);
    end
end
