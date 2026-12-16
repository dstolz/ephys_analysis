classdef ImpedanceViewer < handle
    %ImpedanceViewer  An Intan impedance file in a window: a sortable table, the probe colored by impedance, and a histogram.
    %   The window reads one impedance file (readImpedance: the .csv Intan
    %   RHX writes when its impedances are saved) and shows it three ways:
    %
    %     the table      one row per channel, sorted by a click on a column
    %                    header; Color the table rows paints each row in the
    %                    color of its magnitude
    %     the probe      the probe map at its true site positions
    %                    (ProbePicker), each site in the color of its
    %                    channel's magnitude, with a color bar; a site whose
    %                    channel the file lacks is white, and a channel
    %                    switched off in RHX is crossed out
    %     the histogram  the magnitudes of every channel in the file, or one
    %                    histogram per shank, drawn over each other (the
    %                    shanks' channels only; needs a probe)
    %
    %   A site is matched to the file's channel by hardware number: the
    %   probe's chanMap value is the channel's (readImpedance's
    %   HardwareNumber), as for a recording of every channel. So the probe is
    %   drawn as its file has it: channels switched off at acquisition keep
    %   their sites. The Ch column is that number + 1, the number the probe
    %   map writes beside a site.
    %
    %   Clicking a row (or several) marks its sites on the probe with
    %   diamonds and says its values under the options; clicking a site
    %   selects its row, and clicking a shank selects the rows of its sites.
    %   Log scale (on by default) spreads the colors and the histogram's
    %   bins over the magnitude's logarithm: impedances span decades, and an
    %   open site (MOhm) or a short (a few kOhm) stands apart from the rest.
    %   The color scale runs from the lowest magnitude to the 95th
    %   percentile (TopPercentile), so one open channel does not paint the
    %   rest alike: channels above it take the top color, the color bar's
    %   top reads ">= <value>" and the summary counts them.
    %
    %     v = ImpedanceViewer()                       % empty: Open... picks a file
    %     v = ImpedanceViewer(file)                   % an impedance .csv
    %     v = ImpedanceViewer(folder)                 % a recording or session folder (fileFor)
    %     v = ImpedanceViewer(ds)                     % an EphysDataset: its folder, on its probe
    %     v = ImpedanceViewer(file, Probe="probe.json", Histogram="shank")
    %
    %   Options:
    %     Probe        the probe map: a Kilosort .json file, or the decoded
    %                  JSON (chanMap, xc, yc, kcoords, connected); [] = none
    %                  (for an EphysDataset: its ProbeFile, else its
    %                  DefaultProbeFile)
    %     ProbeName    the probe's name in the window ("" = the file's name)
    %     Time         the recording's start (datetime): a folder's
    %                  impedance file is the one nearest it (fileFor);
    %                  an EphysDataset gives its AcqDate
    %     Dataset      a name for the title (an EphysDataset gives its Name)
    %     Histogram    "probe" (every channel, the default) | "shank"
    %     LogScale     true (default) | false
    %     ColorRows    false (default) | true
    %     Parent       a uifigure to center on ([] = none)
    %     Visible      false builds the window hidden (tests)
    %
    %   A file that is not an impedance file errors (readImpedance), as does
    %   one that is not there (ImpedanceViewer:NotFound). A folder without
    %   an impedance file opens the window empty, saying so.
    %
    %   Properties (read-only): Fig, Ctl (the controls: Open, File,
    %   ProbeButton, ProbeLabel, HistMode, LogScale, ColorRows, Detail,
    %   Table, HistAxes, ScaleAxes, ColorBar, Summary), Picker (the
    %   ProbePicker), File, Data (readImpedance's table and Shank: the
    %   physical shank its site is on, named as under the probe drawn; NaN
    %   off the probe), Info (readImpedance's INFO),
    %   Probe, ProbeName, Histogram, LogScale, ColorRows, Selected (rows of
    %   Data selected), RowColors (each row's color, NaN rows: none),
    %   Histograms (the histograms drawn).
    %   Methods, the paths the controls take: load(SOURCE, T), open (asks
    %   for a file), setProbe(PROBE, NAME), browseProbe (asks for one),
    %   setHistogram(MODE), setLogScale(TF), setColorRows(TF),
    %   selectRows(K), clickSite(CH), clickShank(B), siteColors (each drawn
    %   site's fill, as ProbePicker.siteColors), isOpen.
    %   ImpedanceViewer.fileFor(FOLDER, T): the impedance file of the
    %   recording in FOLDER, no window.
    %
    %   See also readImpedance, impedanceFiles, ProbePicker, findCopySessions,
    %   EphysPipelineApp.

    properties (SetAccess = private)
        Fig = []                                   % the uifigure
        Ctl = struct()                             % the controls
        Picker = []                                % the ProbePicker drawing the probe
        File (1,1) string = ""                     % the impedance file shown ("" = none)
        Data table = table()                       % readImpedance's table and Shank
        Info struct = struct()                     % readImpedance's INFO
        Probe = []                                 % the probe map drawn ([] = none)
        ProbeName (1,1) string = ""
        Histogram (1,1) string = "probe"           % "probe" | "shank"
        LogScale (1,1) logical = true
        ColorRows (1,1) logical = false
        Selected (1,:) double = []                 % rows of Data selected
        RowColors double = zeros(0, 3)             % each row's color (NaN: none)
        Histograms = gobjects(0)                   % the histograms drawn
    end

    properties (Access = private)
        Dataset (1,1) string = ""
        Note (1,1) string = ""                     % why there is no file
    end

    properties (Constant)
        Colormap = parula(256)                     % the magnitude's colors, low to high
        TopPercentile = 95                         % the color scale's top: this percentile of the magnitudes
    end

    methods
        function obj = ImpedanceViewer(source, opts)
            arguments
                source = ""
                opts.Probe = []
                opts.ProbeName (1,1) string = ""
                opts.Time datetime = NaT
                opts.Dataset (1,1) string = ""
                opts.Histogram (1,1) string {mustBeMember(opts.Histogram, ["probe" "shank"])} = "probe"
                opts.LogScale (1,1) logical = true
                opts.ColorRows (1,1) logical = false
                opts.Parent = []
                opts.Visible (1,1) logical = true
            end
            t = opts.Time;
            probe = opts.Probe;
            obj.Dataset = opts.Dataset;
            if isa(source, 'EphysDataset')
                if obj.Dataset == ""; obj.Dataset = source.Name; end
                if isnat(t) && ~isempty(source.AcqDate); t = source.AcqDate; end
                if isempty(probe)
                    probe = source.ProbeFile;
                    if probe == ""; probe = source.DefaultProbeFile; end
                    if probe == ""; probe = []; end
                end
                source = source.Folder;
            end
            file = obj.resolve(source, t);   % errors before any window opens
            T = table();
            info = struct();
            if file ~= ""
                [T, info] = readImpedance(file);
            end
            obj.Histogram = opts.Histogram;
            obj.LogScale = opts.LogScale;
            obj.ColorRows = opts.ColorRows;
            obj.build(opts);
            obj.show(file, T, info);
            obj.setProbe(probe, opts.ProbeName);
            if opts.Visible; obj.Fig.Visible = "on"; end
        end

        function delete(obj)
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
        end

        function tf = isOpen(obj)
            tf = isvalid(obj) && ~isempty(obj.Fig) && isvalid(obj.Fig);
        end

        function load(obj, source, t)
            %load  Show another impedance file: a .csv, or a folder's (fileFor, nearest T).
            if nargin < 3; t = NaT; end
            file = obj.resolve(source, t);
            T = table();
            info = struct();
            if file ~= ""
                [T, info] = readImpedance(file);
            end
            obj.show(file, T, info);
            obj.drawAll();
        end

        function open(obj)
            %open  Ask for an impedance file and show it; an error says why in an alert.
            start = pwd;
            if obj.File ~= ""; start = fileparts(obj.File); end
            [f, p] = uigetfile({'*_impedance.csv;*.csv', 'Impedance files (*.csv)'}, ...
                'Open an Intan impedance file', char(start));
            if isequal(f, 0); return; end
            try
                obj.load(fullfile(p, f));
            catch ME
                uialert(obj.Fig, string(ME.message), "Open impedance file");
            end
        end

        function setProbe(obj, probe, name)
            %setProbe  Draw the impedances on PROBE (a .json file or its decoded JSON; [] = none), named NAME.
            if nargin < 3; name = ""; end
            name = string(name);
            note = "No probe. Press Probe... to choose its map (a Kilosort .json).";
            if (isstring(probe) || ischar(probe)) && strlength(string(probe)) > 0
                f = string(probe);
                if name == ""
                    [~, n, x] = fileparts(f);
                    name = n + x;
                end
                probe = readJsonFile(f, ErrorOnFail=false);
                if ~(isstruct(probe) && isscalar(probe) && all(isfield(probe, {'chanMap', 'xc', 'yc'})))
                    probe = [];
                    note = "The probe " + f + " cannot be read.";
                end
            elseif ~(isstruct(probe) && isscalar(probe) && all(isfield(probe, {'chanMap', 'xc', 'yc'})))
                probe = [];
            end
            if isempty(probe); name = ""; end
            obj.Probe = probe;
            obj.ProbeName = name;
            obj.Picker.setProbe(probe, note);
            obj.Selected = [];
            obj.drawAll();
        end

        function browseProbe(obj)
            %browseProbe  Ask for a probe map (.json) and draw the impedances on it.
            [f, p] = uigetfile({'*.json', 'Probe maps (*.json)'}, 'Choose the probe map');
            if isequal(f, 0); return; end
            obj.setProbe(string(fullfile(p, f)));
        end

        function setHistogram(obj, mode)
            %setHistogram  "probe": one histogram of every channel; "shank": one per shank, over each other.
            mode = string(mode);
            if ~ismember(mode, ["probe" "shank"])
                error('ImpedanceViewer:BadMode', 'The histogram is "probe" or "shank".');
            end
            obj.Histogram = mode;
            obj.Ctl.HistMode.Value = char(mode);
            obj.drawHistogram();
        end

        function setLogScale(obj, tf)
            %setLogScale  Colors and histogram bins over the magnitude's logarithm (true) or the magnitude itself.
            obj.LogScale = logical(tf);
            obj.Ctl.LogScale.Value = obj.LogScale;
            obj.drawAll();
        end

        function setColorRows(obj, tf)
            %setColorRows  Paint each table row in the color of its magnitude (true), or not.
            obj.ColorRows = logical(tf);
            obj.Ctl.ColorRows.Value = obj.ColorRows;
            obj.paintRows();
        end

        function selectRows(obj, k)
            %selectRows  Select rows K of Data: the table's selection, their sites marked, their values said.
            k = reshape(double(k), 1, []);
            k = unique(k(k >= 1 & k <= height(obj.Data) & k == round(k)), 'stable');
            obj.Selected = k;
            tbl = obj.Ctl.Table;
            if isempty(k)
                tbl.Selection = [];
            else
                tbl.Selection = k;
                scroll(tbl, "row", k(1));
            end
            obj.paintProbe();
            obj.sayDetail();
        end

        function clickSite(obj, ch)
            %clickSite  A click on the site of channel CH (chanMap + 1): its row selected.
            k = find(obj.Data.HardwareNumber + 1 == ch);
            if isempty(k)
                obj.selectRows([]);
                obj.Ctl.Detail.Text = sprintf("Site %d: its channel is not in the impedance file.", ch);
                return
            end
            obj.selectRows(k);
        end

        function clickShank(obj, b)
            %clickShank  A click on shank (body) B: the rows of its sites selected.
            P = obj.Picker;
            if b < 1 || b > numel(P.BodyChannels); return; end
            obj.selectRows(find(ismember(obj.Data.HardwareNumber + 1, P.BodyChannels{b})).');
        end

        function C = siteColors(obj)
            %siteColors  Each drawn site's fill (ProbePicker.Sites order): its magnitude's color, white without one.
            C = obj.Picker.siteColors();
        end
    end

    methods (Static)
        function f = fileFor(folder, t)
            %fileFor  The impedance file of the recording in FOLDER, started at T.
            %   One in FOLDER itself (a copied session folder holds its own:
            %   the one nearest T, else the newest), else, beside FOLDER, the
            %   one measured on T's day nearest T (impedanceFiles Near: the
            %   source's layout). "" when there is none.
            arguments
                folder (1,1) string
                t datetime = NaT
            end
            f = "";
            if isempty(t); t = NaT; end
            t = t(1);
            t.TimeZone = '';
            [files, times] = impedanceFiles(folder);
            if ~isempty(files)
                if isnat(t)
                    f = files(end);
                else
                    [~, j] = min(abs(times - t));
                    f = files(j);
                end
                return
            end
            parent = string(fileparts(folder));
            if parent ~= "" && parent ~= folder
                f = impedanceFiles(parent, Near=t);
            end
        end

        function s = ohmText(v)
            %ohmText  An impedance in words: "312 kOhm", "2.1 MOhm", "850 Ohm" (Ohm written as the symbol).
            s = strings(size(v));
            for k = 1:numel(v)
                x = v(k);
                if ~isfinite(x)
                    s(k) = "";
                elseif abs(x) >= 1e6
                    s(k) = sprintf("%.3g M%s", x / 1e6, char(937));
                elseif abs(x) >= 1e3
                    s(k) = sprintf("%.3g k%s", x / 1e3, char(937));
                else
                    s(k) = sprintf("%.3g %s", x, char(937));
                end
            end
        end
    end

    methods (Access = private)
        function file = resolve(obj, source, t)
            %resolve  The impedance file SOURCE names: itself (a file), or a folder's (fileFor); "" with Note set when a folder has none.
            obj.Note = "";
            file = "";
            if isempty(source) || (isstring(source) && isscalar(source) && source == "") || isequal(source, '')
                obj.Note = "Press Open... to choose an impedance file (*_impedance.csv).";
                return
            end
            source = string(source);
            if isfile(source)
                file = source;
            elseif isfolder(source)
                file = ImpedanceViewer.fileFor(source, t);
                if file == ""
                    obj.Note = "No impedance file (*_impedance.csv) in " + source + ", nor one of its day beside it. " + ...
                        "Press Open... to choose one.";
                end
            else
                error('ImpedanceViewer:NotFound', 'Not a file or folder: %s', source);
            end
        end

        function build(obj, opts)
            fig = uifigure("Name", "Impedance", "Visible", "off", "Position", [100 100 1300 740], ...
                "Tag", "ImpedanceViewer");
            parent = opts.Parent;
            if ~isempty(parent) && isvalid(parent)
                p = parent.Position;
                fig.Position(1:2) = p(1:2) + max(0, (p(3:4) - fig.Position(3:4)) / 2);
            end
            fig.CloseRequestFcn = @(~, ~) delete(obj);
            obj.Fig = fig;
            gray = [0.38 0.38 0.38];

            g = uigridlayout(fig, [4 1], "RowHeight", {30, 26, '1x', 'fit'}, "RowSpacing", 6);
            c = struct();
            fb = uigridlayout(g, [1 4], "ColumnWidth", {'fit', '1x', 'fit', 'fit'}, "RowHeight", {30}, ...
                "Padding", [0 0 0 0], "ColumnSpacing", 8);
            c.Open = uibutton(fb, "Text", "Open...", "ButtonPushedFcn", @(~, ~) obj.open(), ...
                "Tooltip", "Open another Intan impedance file (*_impedance.csv).");
            c.File = uilabel(fb, "Text", "", "FontWeight", "bold");
            c.ProbeButton = uibutton(fb, "Text", "Probe...", "ButtonPushedFcn", @(~, ~) obj.browseProbe(), ...
                "Tooltip", "Choose the probe map (a Kilosort .json) to draw the impedances on.");
            c.ProbeLabel = uilabel(fb, "Text", "", "FontColor", gray);
            styleButton([c.Open, c.ProbeButton]);

            ob = uigridlayout(g, [1 6], "ColumnWidth", {'fit', 130, 'fit', 'fit', 12, '1x'}, "RowHeight", {26}, ...
                "Padding", [0 0 0 0], "ColumnSpacing", 8);
            uilabel(ob, "Text", "Histogram:");
            c.HistMode = uidropdown(ob, "Items", {'All channels', 'Each shank'}, "ItemsData", {'probe', 'shank'}, ...
                "Value", char(obj.Histogram), ...
                "Tooltip", "All channels: one histogram of every channel in the file. Each shank: one per shank of the probe, drawn over each other.", ...
                "ValueChangedFcn", @(src, ~) obj.setHistogram(src.Value));
            c.LogScale = uicheckbox(ob, "Text", "Log scale", "Value", obj.LogScale, ...
                "Tooltip", "Spread the colors and the histogram's bins over the logarithm of the magnitude.", ...
                "ValueChangedFcn", @(src, ~) obj.setLogScale(src.Value));
            c.ColorRows = uicheckbox(ob, "Text", "Color the table rows", "Value", obj.ColorRows, ...
                "Tooltip", "Paint each row of the table in the color of its magnitude, as on the probe.", ...
                "ValueChangedFcn", @(src, ~) obj.setColorRows(src.Value));
            c.Detail = uilabel(ob, "Text", "", "FontColor", gray);
            c.Detail.Layout.Column = 6;

            m = uigridlayout(g, [1 2], "ColumnWidth", {'1x', 420}, "Padding", [0 0 0 0], "ColumnSpacing", 10);
            c.Table = uitable(m, "RowName", {}, "ColumnSortable", true, "SelectionType", "row", ...
                "Multiselect", "on", "SelectionChangedFcn", @(~, e) obj.onTableSelection(e));
            side = uigridlayout(m, [2 1], "RowHeight", {'1x', 200}, "Padding", [0 0 0 0], "RowSpacing", 6);
            pg = uigridlayout(side, [1 2], "ColumnWidth", {'1x', 115}, "Padding", [0 0 0 0], "ColumnSpacing", 0);
            P = ProbePicker(pg);
            P.Axes.Layout.Column = 1;
            P.OnClick = @(kind, v) obj.onProbeClick(kind, v);
            obj.Picker = P;
            % the color bar on an axes of its own: ProbePicker's axes are hidden, so MATLAB leaves no room for labels beside them
            c.ScaleAxes = uiaxes(pg, "Visible", "off");
            c.ScaleAxes.Layout.Column = 2;
            c.ScaleAxes.Toolbar.Visible = "off";
            disableDefaultInteractivity(c.ScaleAxes);
            colormap(c.ScaleAxes, ImpedanceViewer.Colormap);
            c.ColorBar = colorbar(c.ScaleAxes, "Location", "west");
            c.HistAxes = uiaxes(side);
            c.HistAxes.Layout.Row = 2;
            c.HistAxes.Toolbar.Visible = "off";
            disableDefaultInteractivity(c.HistAxes);

            c.Summary = uilabel(g, "Text", "", "WordWrap", "on", "FontColor", gray);
            obj.Ctl = c;
        end

        function show(obj, file, T, info)
            %show  Keep FILE's table and INFO, and fill the title and the file's line.
            obj.File = file;
            obj.Info = info;
            if ~isempty(T)
                T.Shank = NaN(height(T), 1);
            end
            obj.Data = T;
            obj.Selected = [];
            name = "Impedance";
            if file ~= ""
                [~, n, x] = fileparts(file);
                name = name + ": " + n + x;
                when = "";
                if isfield(info, 'Time') && ~isnat(info.Time)
                    when = ", measured " + string(info.Time, 'yyyy-MM-dd HH:mm:ss');
                end
                obj.Ctl.File.Text = n + x + when;
                obj.Ctl.File.Tooltip = file;
            else
                obj.Ctl.File.Text = obj.Note;
                obj.Ctl.File.Tooltip = "";
            end
            if obj.Dataset ~= ""; name = name + " (" + obj.Dataset + ")"; end
            obj.Fig.Name = name;
        end

        function drawAll(obj)
            %drawAll  Shanks from the probe, then the table, the probe's colors, the histogram and the summary.
            if isempty(obj.Ctl) || ~isfield(obj.Ctl, 'Table'); return; end
            T = obj.Data;
            if ~isempty(T)
                % the physical shank (the body drawn, named "Shank k" under it), not the kcoords group:
                % a probe map may give some sites of a shank a group of their own
                P = obj.Picker;
                T.Shank(:) = NaN;
                for b = 1:numel(P.BodyChannels)
                    T.Shank(ismember(T.HardwareNumber + 1, P.BodyChannels{b})) = P.BodyShank(b);
                end
                obj.Data = T;
            end
            obj.RowColors = obj.colorsOf(obj.Data);
            obj.fillTable();
            obj.paintProbe();
            obj.drawHistogram();
            obj.sayProbe();
            obj.saySummary();
            obj.sayDetail();
            hasProbe = height(obj.Picker.Sites) > 0;
            obj.Ctl.HistMode.Enable = matlab.lang.OnOffSwitchState(hasProbe);
        end

        function C = colorsOf(obj, T)
            %colorsOf  One RGB row per row of T: its magnitude's color on the scale (NaN rows: no value).
            C = NaN(height(T), 3);
            if isempty(T); return; end
            [lo, hi] = obj.limits();
            x = obj.scaled(T.Magnitude);
            ok = isfinite(x);
            if ~any(ok); return; end
            cmap = ImpedanceViewer.Colormap;
            n = size(cmap, 1);
            i = round(1 + (x(ok) - lo) / (hi - lo) * (n - 1));
            C(ok, :) = cmap(min(max(i, 1), n), :);
        end

        function x = scaled(obj, v)
            %scaled  A magnitude on the color scale: its log10 with Log scale (NaN at 0 or below), else itself.
            x = double(v);
            if obj.LogScale
                x(~(x > 0)) = NaN;
                x = log10(x);
            end
            x(~isfinite(x)) = NaN;
        end

        function v = unscaled(obj, x)
            %unscaled  A point of the color scale as a magnitude (Ohm): scaled undone.
            v = x;
            if obj.LogScale; v = 10.^x; end
        end

        function [lo, hi, nAbove] = limits(obj)
            %limits  The color scale's ends, on the scale: the smallest magnitude in the file and its
            %   TopPercentile-th percentile (the largest when that is no higher than the smallest).
            %   NABOVE: the channels above the top, drawn in its color.
            m = [];
            if ~isempty(obj.Data); m = obj.Data.Magnitude; end
            x = obj.scaled(m);
            ok = isfinite(x);
            m = m(ok);
            x = x(ok);
            nAbove = 0;
            if isempty(x)
                lo = 0; hi = 1;
                return
            end
            lo = min(x);
            hi = obj.scaled(prctile(m, ImpedanceViewer.TopPercentile));
            if ~(hi > lo); hi = max(x); end
            nAbove = nnz(x > hi + 1e-9 * max(1, abs(hi)));
            if hi <= lo
                d = max(abs(lo) * 0.05, 0.05);
                lo = lo - d; hi = hi + d;
            end
        end

        function fillTable(obj)
            %fillTable  The table: one row per channel, in the file's order (a header click sorts its display).
            T = obj.Data;
            tbl = obj.Ctl.Table;
            if isempty(T)
                tbl.Data = table();
                removeStyle(tbl);
                return
            end
            shank = strings(height(T), 1);
            shank(~isnan(T.Shank)) = string(T.Shank(~isnan(T.Shank)));
            D = table(T.HardwareNumber + 1, T.Channel, T.Name, T.Port, T.Enabled, shank, ...
                round(T.Magnitude / 1e3, 1), round(T.Phase), round(T.SeriesR / 1e3, 1), round(T.SeriesC * 1e12), ...
                'VariableNames', {'Ch', 'Channel', 'Name', 'Port', 'Enabled', 'Shank', ...
                ['Magnitude (k' char(937) ')'], ['Phase (' char(176) ')'], ['Series R (k' char(937) ')'], 'Series C (pF)'});
            tbl.Data = D;
            tbl.ColumnWidth = {45, 75, 70, 65, 80, 65, 128, 80, 105, 100};
            obj.paintRows();
        end

        function paintRows(obj)
            %paintRows  Row styles: each row in its magnitude's color (Color the table rows), else the switched-off channels gray.
            tbl = obj.Ctl.Table;
            removeStyle(tbl);
            T = obj.Data;
            if isempty(T); return; end
            if obj.ColorRows
                C = obj.RowColors;
                for k = find(~any(isnan(C), 2)).'
                    lum = [0.299 0.587 0.114] * C(k, :).';
                    font = [0 0 0];
                    if lum < 0.5; font = [1 1 1]; end
                    addStyle(tbl, uistyle("BackgroundColor", C(k, :), "FontColor", font), "row", k);
                end
            end
            off = find(~T.Enabled).';
            if ~isempty(off)
                addStyle(tbl, uistyle("FontAngle", "italic"), "row", off);
                if ~obj.ColorRows
                    addStyle(tbl, uistyle("FontColor", [0.5 0.5 0.5]), "row", off);
                end
            end
        end

        function paintProbe(obj)
            %paintProbe  Each site in its channel's color, the switched-off channels crossed, the selected rows' sites as diamonds; the color bar.
            P = obj.Picker;
            S = P.Sites;
            cb = obj.Ctl.ColorBar;
            if height(S) == 0
                cb.Visible = "off";
                return
            end
            T = obj.Data;
            siteColor = NaN(height(S), 3);
            marked = struct('channel', {}, 'color', {});
            off = [];
            if ~isempty(T)
                [on, j] = ismember(S.channel, T.HardwareNumber + 1);
                siteColor(on, :) = obj.RowColors(j(on), :);
                off = T.HardwareNumber(~T.Enabled) + 1;
                for k = obj.Selected
                    c = obj.RowColors(k, :);
                    if any(isnan(c)); c = [1 1 1]; end
                    marked(end+1) = struct('channel', T.HardwareNumber(k) + 1, 'color', c); %#ok<AGROW>
                end
            end
            P.paintGroups(siteColor, NaN(numel(P.BodyChannels), 3), marked);
            P.crossOut(off);
            % the color bar: the scale's ends, ticks at round values of the magnitude
            [lo, hi, nAbove] = obj.limits();
            clim(obj.Ctl.ScaleAxes, [lo hi]);
            cb.Visible = matlab.lang.OnOffSwitchState(~isempty(T));
            [ticks, labels] = obj.scaleTicks(lo, hi);
            if nAbove > 0   % the top is a cap: its value, marked ">=", in place of a round tick too near it
                near = ticks > hi - 0.06 * (hi - lo);
                ticks = [ticks(~near), hi];
                labels = [labels(~near), {char(char(8805) + " " + ImpedanceViewer.ohmText(obj.unscaled(hi)))}];
            end
            cb.Ticks = ticks;
            cb.TickLabels = labels;
            f = "";
            if isfield(obj.Info, 'Frequency') && isfinite(obj.Info.Frequency)
                f = " at " + ImpedanceViewer.hzText(obj.Info.Frequency);
            end
            cb.Label.String = "Impedance" + f;
        end

        function [ticks, labels] = scaleTicks(obj, lo, hi)
            %scaleTicks  Color bar ticks at 1, 2 and 5 times a power of ten (log), or at MATLAB's own (linear), with their values in words.
            if obj.LogScale   % 1, 2 and 5 times a power of ten; every digit when that gives fewer than three
                for mant = {[1 2 5], 1:9}
                    v = [];
                    for e = floor(lo):ceil(hi)
                        v = [v, mant{1} * 10^e]; %#ok<AGROW>
                    end
                    x = log10(v);
                    keep = x >= lo - 1e-9 & x <= hi + 1e-9;
                    if nnz(keep) >= 3; break; end
                end
                if nnz(keep) < 2   % a narrow range: its ends
                    x = [lo hi];
                    v = 10.^x;
                else
                    x = x(keep);
                    v = v(keep);
                end
            else
                x = unique([lo, hi]);
                t = ticksOf(lo, hi);
                if numel(t) >= 2; x = t; end
                v = x;
            end
            ticks = x;
            labels = cellstr(ImpedanceViewer.ohmText(v));
            function t = ticksOf(a, b)
                step = 10^floor(log10((b - a) / 4));
                for m = [1 2 5 10]
                    if (b - a) / (m * step) <= 6; step = m * step; break; end
                end
                t = (ceil(a / step):floor(b / step)) * step;
            end
        end

        function drawHistogram(obj)
            %drawHistogram  The magnitudes (kOhm) of every channel, or of each shank's channels drawn over each other.
            ax = obj.Ctl.HistAxes;
            cla(ax);
            legend(ax, "off");
            obj.Histograms = gobjects(0);
            T = obj.Data;
            v = [];
            if ~isempty(T); v = T.Magnitude(isfinite(T.Magnitude) & (~obj.LogScale | T.Magnitude > 0)); end
            if isempty(v)
                title(ax, "");
                ax.XScale = "linear";
                ax.XTickMode = "auto";
                ax.XTickLabelMode = "auto";
                return
            end
            if obj.LogScale
                [~, e] = histcounts(log10(v));
                edges = 10.^e / 1e3;
            else
                [~, edges] = histcounts(v / 1e3);
            end
            hold(ax, "on");
            shanks = unique(T.Shank(~isnan(T.Shank))).';
            if obj.Histogram == "shank" && ~isempty(shanks)
                colors = lines(numel(shanks));
                for k = 1:numel(shanks)
                    in = T.Shank == shanks(k) & isfinite(T.Magnitude);
                    obj.Histograms(k) = histogram(ax, T.Magnitude(in) / 1e3, edges, "FaceColor", colors(k, :), ...
                        "FaceAlpha", 0.45, "EdgeColor", colors(k, :), "DisplayName", sprintf("Shank %g (%d)", shanks(k), nnz(in)));
                end
                legend(ax, "Location", "best", "Box", "off", "FontSize", 8);
                title(ax, "Each shank", "FontWeight", "normal", "FontSize", 10);
            else
                obj.Histograms = histogram(ax, v / 1e3, edges, "FaceColor", [0.30 0.45 0.70], "EdgeColor", [0.2 0.3 0.5], ...
                    "DisplayName", sprintf("All channels (%d)", numel(v)));
                title(ax, sprintf("All channels (%d)", numel(v)), "FontWeight", "normal", "FontSize", 10);
            end
            hold(ax, "off");
            ax.XScale = "linear";
            if obj.LogScale; ax.XScale = "log"; end
            xlim(ax, [edges(1) edges(end)]);
            % the ticks in words (100 kOhm, 1 MOhm): at powers of ten on the log scale, else where MATLAB puts them
            ax.XTickMode = "auto";
            t = ax.XTick;
            if obj.LogScale
                p = 10.^(ceil(log10(edges(1))):floor(log10(edges(end))));
                if numel(p) >= 2; t = p; end
            end
            ax.XTick = t;
            ax.XTickLabel = cellstr(ImpedanceViewer.ohmText(t * 1e3));
            xlabel(ax, "Magnitude");
            ylabel(ax, "Channels");
        end

        function sayProbe(obj)
            %sayProbe  The probe's line: its name and how its sites meet the file's channels.
            S = obj.Picker.Sites;
            if height(S) == 0
                obj.Ctl.ProbeLabel.Text = "No probe";
                return
            end
            name = obj.ProbeName;
            if name == ""; name = "Probe"; end
            T = obj.Data;
            if isempty(T)
                obj.Ctl.ProbeLabel.Text = sprintf("%s: %d sites", name, height(S));
                return
            end
            n = nnz(ismember(S.channel, T.HardwareNumber + 1));
            obj.Ctl.ProbeLabel.Text = sprintf("%s: %d of %d sites have an impedance", name, n, height(S));
        end

        function saySummary(obj)
            %saySummary  How many channels, how many switched off, the median and range of the magnitude, the channels off the probe.
            T = obj.Data;
            if isempty(T)
                obj.Ctl.Summary.Text = "";
                return
            end
            v = T.Magnitude(isfinite(T.Magnitude));
            f = "";
            if isfinite(obj.Info.Frequency); f = " at " + ImpedanceViewer.hzText(obj.Info.Frequency); end
            s = sprintf("%d channel(s), %d switched on in RHX.", height(T), nnz(T.Enabled));
            if ~isempty(v)
                s = s + sprintf(" Magnitude%s: median %s, from %s to %s.", f, ImpedanceViewer.ohmText(median(v)), ...
                    ImpedanceViewer.ohmText(min(v)), ImpedanceViewer.ohmText(max(v)));
                on = T.Magnitude(T.Enabled & isfinite(T.Magnitude));
                if numel(on) < numel(v) && ~isempty(on)
                    s = s + sprintf(" Switched on only: median %s.", ImpedanceViewer.ohmText(median(on)));
                end
                [~, hi, nAbove] = obj.limits();
                if nAbove > 0
                    s = s + sprintf(" Colors stop at the %dth percentile (%s): %d channel(s) above it have the top color.", ...
                        ImpedanceViewer.TopPercentile, ImpedanceViewer.ohmText(obj.unscaled(hi)), nAbove);
                end
            end
            if height(obj.Picker.Sites) > 0
                off = nnz(isnan(T.Shank));
                if off > 0
                    s = s + sprintf(" %d channel(s) are not on the probe.", off);
                end
                if any(~T.Enabled)
                    s = s + " Crossed out on the probe: switched off.";
                end
            end
            if obj.Info.NumberedBy == "position"
                s = s + " The channel names repeat numbers (several ports): channels are matched to the probe by their position in the file.";
            end
            obj.Ctl.Summary.Text = s;
        end

        function sayDetail(obj)
            %sayDetail  The selected row's values, or how many rows are selected.
            k = obj.Selected;
            T = obj.Data;
            if isempty(k) || isempty(T)
                obj.Ctl.Detail.Text = "Click a row, a site or a shank.";
                return
            end
            if ~isscalar(k)
                v = T.Magnitude(k);
                v = v(isfinite(v));
                if isempty(v)
                    obj.Ctl.Detail.Text = sprintf("%d channels selected.", numel(k));
                else
                    obj.Ctl.Detail.Text = sprintf("%d channels selected: median %s.", numel(k), ImpedanceViewer.ohmText(median(v)));
                end
                return
            end
            s = sprintf("%s (ch %d", T.Channel(k), T.HardwareNumber(k) + 1);
            if ~isnan(T.Shank(k)); s = s + sprintf(", shank %g", T.Shank(k)); end
            s = s + "): " + ImpedanceViewer.ohmText(T.Magnitude(k));
            if isfinite(T.Phase(k)); s = s + sprintf(" at %g%s", T.Phase(k), char(176)); end
            if ~T.Enabled(k); s = s + ", switched off"; end
            obj.Ctl.Detail.Text = s + ".";
        end

        function onTableSelection(obj, e)
            %onTableSelection  Rows clicked in the table (rows of Data, however the display is sorted).
            k = [];   % SelectionType "row": a list of rows
            if isprop(e, 'Selection') || isfield(e, 'Selection'); k = e.Selection; end
            obj.Selected = unique(reshape(double(k), 1, []), 'stable');
            obj.paintProbe();
            obj.sayDetail();
        end

        function onProbeClick(obj, kind, v)
            %onProbeClick  ProbePicker's clicks: a site selects its row, a shank its sites' rows.
            if kind == "site"
                obj.clickSite(v);
            else
                obj.clickShank(v);
            end
        end
    end

    methods (Static, Access = private)
        function s = hzText(f)
            if f >= 1e3
                s = sprintf("%g kHz", f / 1e3);
            else
                s = sprintf("%g Hz", f);
            end
        end
    end
end
