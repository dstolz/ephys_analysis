classdef AppSplash < handle
%AppSplash  The small window an app shows while it starts: its name, version, step and a progress bar.
%   S = AppSplash(NAME, STEPS, WEIGHTS) opens a small window centered on
%   the screen with the app's NAME, its version and the date and time of
%   its commit (ephysVersion), whether a newer version is on GitHub, the
%   text of the step under way and a progress bar. STEPS (string keys) are
%   the startup steps in order; WEIGHTS (one each, the seconds the step
%   takes, as measured) set the share of the bar each one fills, so the bar
%   moves at an even pace. The app builds its own figure hidden meanwhile,
%   then shows it and closes the splash (EphysPipelineApp, EphysFigGenApp,
%   ChannelMapperApp, EphysDatasetBrowser).
%
%   The window stays above all other windows, MATLAB's included, until it
%   closes; it does not take the focus.
%
%   S.step(KEY, TEXT) starts step KEY: the bar jumps to the end of the
%   steps before it (a step skipped is passed over) and TEXT shows. A KEY
%   not in STEPS shows TEXT and leaves the bar where it is.
%   S.progress(FRAC, TEXT) moves the bar FRAC (0-1) of the way through the
%   current step, and shows TEXT when given (a scan's dataset count).
%   S.close() closes the window; the startup is over (Active false) and
%   later calls do nothing. Calls on an empty AppSplash do nothing too, so
%   an app calls them whether or not it is starting (isActive).
%
%   Newer version: the first splash of a MATLAB session asks GitHub
%   (ephysUpdateCheck) on a thread of the backgroundPool, so the startup
%   does not wait for it. The line under the version says "Checking GitHub
%   ..." until the answer is in (seen at the next step), then whether a
%   newer version is there (Update). A newer version is also written in the
%   Command Window, with the git command that gets it, once the answer is
%   in, even when the splash has closed by then. Later splashes of the
%   session show the same answer without asking again.
%
%   S.offerSkip(TEXT) adds a button (default "Skip scan") under the bar,
%   for a startup step that can take long (reading a project from a slow
%   network share). S.skipRequested() says whether it was pressed: the
%   step asks between its units of work (a dataset), and leaves what it
%   was doing undone. Without a window (Show=false) nothing is offered and
%   skipRequested is false.
%
%   S.alert(FIG, MESSAGE, TITLE, ...) is uialert held back while the app
%   starts (uialert refuses a hidden figure): close() shows the alerts
%   held, on the app's window shown by then. Closed or empty, S.alert is
%   uialert.
%
%   On Windows the window is a Windows Forms form on a thread of its own
%   (pipeline/private/AppSplashHost.cs, compiled once into tempdir): it
%   paints and answers Windows while MATLAB is busy, the Skip button takes
%   a click at once, and no drawnow is needed (which would also push the
%   app's hidden figure to the screen piece by piece). It puts itself back
%   on top twice a second, past Windows' refusal to let MATLAB.exe change
%   the z-order while MATLAB's desktop (a process of its own since R2025a)
%   has the foreground: that refusal left it behind the desktop. isTopmost
%   says whether it is. Elsewhere, or when .NET fails, it is a uifigure
%   with WindowStyle "alwaysontop" (Window says which).
%
%   S = AppSplash(..., Show=false) opens no window and asks GitHub
%   nothing: the steps are only recorded. The apps start that way under
%   -batch (the test runs), where no one watches; their Splash= option sets
%   it.
%
%   S.History lists the steps taken: Step, Text and Seconds (since the
%   splash opened, when the step started); the time spent in each step is
%   what WEIGHTS should hold.
%
%   See also EphysPipelineApp, EphysFigGenApp, ephysVersion, ephysUpdateCheck.

    properties (SetAccess = private)
        Name (1,1) string = ""
        Steps (1,:) string = string.empty(1, 0)    % the step keys, in order
        Weights (1,:) double = zeros(1, 0)         % each step's share of the bar (seconds measured)
        Window (1,1) string = ""                   % the window shown: "forms" (Windows), "figure", "" (none)
        Active (1,1) logical = true                % false once closed
        Current (1,1) string = ""                  % the step under way ("" before the first)
        Value (1,1) double = 0                     % how far the bar is (0-1)
        Text (1,1) string = ""                     % the step's text shown
        History table = table(string.empty(0, 1), string.empty(0, 1), zeros(0, 1), ...
            'VariableNames', ["Step" "Text" "Seconds"])
        Alerts cell = {}                           % the alerts held back until close (alert)
        Skipped (1,1) logical = false              % the Skip button was pressed (offerSkip)
        Update = []                                % ephysUpdateCheck's answer once shown ([] before, or with no window)
    end

    properties (Hidden, SetAccess = private)
        Host = []         % the Windows Forms window on its own thread (EphysAnalysis.AppSplashHost; Window "forms")
        Fig = []          % the uifigure (Window "figure")
        StepLabel = []    % the uifigure's step text
        NoteLabel = []    % the uifigure's line on the newer version
        BarFill = []      % the uifigure's filled part of the bar, sized to Value
        BarWidth (1,1) double = 0
        BarHeight (1,1) double = 0
        Clock = []        % tic at construction
        SkipButton = []   % offerSkip's button: a uibutton, or true on the Forms window
        Grid = []         % the uifigure's grid (the skip button takes a row of it)
        Checking (1,1) logical = false   % the line says "Checking GitHub ..." (pollUpdate)
    end

    properties (Constant, Hidden)
        Size = [440 164]                     % the window, px (scaled by the screen's DPI on Windows)
        Background = [0.97 0.97 0.98]
        Edge = [0.72 0.74 0.80]              % the Forms window's thin edge
        BarColor = [0.15 0.45 0.80]          % styleButton's "primary" blue
        TrackColor = [0.84 0.86 0.90]
        NoteColors = struct('unknown', [0.40 0.40 0.45], 'current', [0.18 0.49 0.20], 'newer', [0.78 0.36 0.00])
        SkipRow = 46                         % the px the Skip button's row adds (96 dpi)
    end

    methods
        function obj = AppSplash(name, steps, weights, opts)
            arguments
                name (1,1) string
                steps (1,:) string
                weights (1,:) double {mustBeNonnegative}
                opts.Show (1,1) logical = true
            end
            assert(numel(steps) == numel(weights), 'AppSplash:Weights', 'One weight per step.');
            obj.Name = name;
            obj.Steps = steps;
            obj.Weights = weights;
            obj.Clock = tic;
            if ~opts.Show; return; end
            v = versionText();
            if ispc
                try
                    obj.buildHost(v);
                    obj.Window = "forms";
                catch
                    obj.closeHost();   % no .NET here, or the window would not compile: a uifigure instead
                end
            end
            if obj.Window == ""
                obj.buildFigure(v);
                obj.Window = "figure";
            end
            sessionUpdate(true);   % asks GitHub once a session, in the background
            obj.pollUpdate();
        end

        function step(obj, key, text)
            %step  Start step KEY (one of Steps) and show TEXT.
            arguments
                obj AppSplash
                key (1,1) string
                text (1,1) string = ""
            end
            if ~isActive(obj); return; end
            obj.History(end+1, :) = {key, text, toc(obj.Clock)};
            obj.pollUpdate();
            k = find(obj.Steps == key, 1);
            if isempty(k)   % not a step of the list: the text only, the bar stays
                obj.show(obj.Value, text);
                return
            end
            obj.Current = key;
            obj.show(sum(obj.Weights(1:k-1)) / max(sum(obj.Weights), eps), text);
        end

        function progress(obj, frac, text)
            %progress  Move the bar FRAC of the way through the current step; TEXT when given.
            arguments
                obj AppSplash
                frac (1,1) double
                text string = string.empty
            end
            if ~isActive(obj) || obj.Current == ""; return; end
            k = find(obj.Steps == obj.Current, 1);
            total = max(sum(obj.Weights), eps);
            v = (sum(obj.Weights(1:k-1)) + min(max(frac, 0), 1) * obj.Weights(k)) / total;
            if isempty(text); text = obj.Text; end
            obj.show(v, text, true);   % a scan's many datasets: a uifigure redraws at most 20 times a second
        end

        function tf = isActive(obj)
            %isActive  True while the app is starting (not closed, not empty).
            tf = ~isempty(obj) && isvalid(obj) && obj.Active;
        end

        function tf = isOpen(obj)
            %isOpen  True while the window shows.
            tf = ~isempty(obj) && isvalid(obj) && ((~isempty(obj.Host) && obj.Host.IsOpen) ...
                || (~isempty(obj.Fig) && isvalid(obj.Fig)));
        end

        function tf = isTopmost(obj)
            %isTopmost  True while the window shows above the other windows (as Windows has it, on the Forms window).
            tf = false;
            if ~obj.isOpen(); return; end
            if ~isempty(obj.Host)
                try tf = logical(obj.Host.IsTopmost); catch; end
            else
                tf = obj.Fig.WindowStyle == "alwaysontop";
            end
        end

        function offerSkip(obj, text)
            %offerSkip  Add a button under the bar that asks to skip the step under way (skipRequested).
            %   The window grows by one row. Nothing happens without a window
            %   or once the button is there.
            arguments
                obj AppSplash
                text (1,1) string = "Skip scan"
            end
            if ~isActive(obj) || ~isempty(obj.SkipButton); return; end
            obj.Skipped = false;
            if obj.Window == "forms" && ~isempty(obj.Host)
                try
                    obj.Host.OfferSkip(char(text), int32(obj.SkipRow));
                    obj.SkipButton = true;
                catch
                end
            elseif ~isempty(obj.Fig) && isvalid(obj.Fig)
                obj.Fig.Position(4) = obj.Fig.Position(4) + obj.SkipRow;
                obj.Grid.RowHeight = [obj.Grid.RowHeight, {34}];
                b = uibutton(obj.Grid, "Text", text, "ButtonPushedFcn", @(~, ~) obj.markSkipped());
                b.Layout.Row = numel(obj.Grid.RowHeight);
                styleButton(b, "primary");
                obj.SkipButton = b;
                drawnow;
            end
        end

        function tf = skipRequested(obj)
            %skipRequested  True once the Skip button (offerSkip) was pressed.
            tf = false;
            if isempty(obj) || ~isvalid(obj); return; end
            if ~obj.Skipped && obj.Window == "forms" && ~isempty(obj.Host)
                try
                    if obj.Host.SkipRequested; obj.Skipped = true; end   % the window's thread says "Skipping ..." itself
                catch
                end
            end
            tf = obj.Skipped;
        end

        function alert(obj, fig, message, title, varargin)
            %alert  uialert(FIG, MESSAGE, TITLE, ...), held back while the app starts.
            %   uialert refuses a hidden figure, and the app's window is
            %   hidden until it is built: while the splash is active the
            %   alert waits, and close() shows it on FIG (shown by then).
            %   Otherwise, and on an empty AppSplash, it shows at once
            %   (AppDialog.alert: the tests can read it instead).
            if isActive(obj)
                obj.Alerts{end+1} = [{fig, message, title}, varargin];
            else
                AppDialog.alert(fig, string(message), string(title), varargin{:});   % the tests read it (AppDialog.capture)
            end
        end

        function close(obj)
            %close  Close the window: the startup is over. The alerts held back show.
            if isempty(obj) || ~isvalid(obj); return; end
            obj.Active = false;
            obj.closeHost();
            if ~isempty(obj.Fig) && isvalid(obj.Fig)
                delete(obj.Fig);
            end
            held = obj.Alerts;
            obj.Alerts = {};
            for k = 1:numel(held)
                a = held{k};
                if isvalid(a{1}) && a{1}.Visible == "on"   % not when the startup failed and the window went
                    uialert(a{:});
                end
            end
        end

        function delete(obj)
            obj.closeHost();
            if ~isempty(obj.Fig) && isvalid(obj.Fig)
                delete(obj.Fig);
            end
        end
    end

    methods (Access = private)
        function markSkipped(obj)
            %markSkipped  The uifigure's Skip button was pressed: remember it and say so on the button.
            obj.Skipped = true;
            if ~isempty(obj.SkipButton) && isvalid(obj.SkipButton)
                obj.SkipButton.Text = "Skipping ...";
                obj.SkipButton.Enable = "off";
            end
        end

        function buildHost(obj, v)
            %buildHost  The window as a borderless Windows Forms form on its own thread (AppSplashHost.cs).
            NET.addAssembly(splashAssembly());
            sz = obj.Size;
            obj.Host = EphysAnalysis.AppSplashHost(char(obj.Name), char(v), int32(sz(1)), int32(sz(2)), ...
                rgbInt(obj.Background), rgbInt(obj.Edge), rgbInt(obj.BarColor), rgbInt(obj.TrackColor));
            obj.Host.Open(int32(5000));
        end

        function buildFigure(obj, v)
            %buildFigure  The window as a small uifigure, centered on the screen, above the other windows.
            sz = obj.Size;
            pad = 20;
            pos = [100 100 sz];
            try
                r = groot().ScreenSize;   % [x y w h]
                pos(1:2) = round(r(1:2) + (r(3:4) - sz) / 2);
            catch
            end
            obj.Fig = uifigure("Name", obj.Name, "Position", pos, "Resize", "off", ...
                "Visible", "off", "Tag", "AppSplash", "Color", obj.Background, "WindowStyle", "alwaysontop");
            obj.Fig.CloseRequestFcn = @(~,~) [];   % it closes when the app is up
            g = uigridlayout(obj.Fig, [5 1], "Padding", [pad 16 pad 18], "RowSpacing", 6, ...
                "RowHeight", {28, 18, 18, '1x', 12}, "ColumnWidth", {'1x'}, "BackgroundColor", obj.Background);
            obj.Grid = g;
            uilabel(g, "Text", obj.Name, "FontSize", 20, "FontWeight", "bold", "FontColor", [0.10 0.10 0.10]);
            uilabel(g, "Text", v, "FontSize", 11, "FontColor", [0.40 0.40 0.45]);
            obj.NoteLabel = uilabel(g, "Text", "", "FontSize", 11, "FontColor", obj.NoteColors.unknown);
            obj.StepLabel = uilabel(g, "Text", "Starting ...", "FontSize", 12, ...
                "FontColor", [0.15 0.15 0.15], "VerticalAlignment", "bottom");
            track = uipanel(g, "BorderType", "none", "BackgroundColor", obj.TrackColor, ...
                "AutoResizeChildren", "off");
            obj.BarWidth = sz(1) - 2 * pad;
            obj.BarHeight = 12;
            obj.BarFill = uipanel(track, "BorderType", "none", "BackgroundColor", obj.BarColor, ...
                "Position", [1 1 1 12], "Visible", "off");
            obj.Fig.Visible = "on";
            drawnow;
        end

        function show(obj, value, text, limited)
            %show  Set the bar to VALUE and the text to TEXT, and paint them when a window shows (LIMITED: a uifigure's drawnow limitrate).
            if nargin < 4; limited = false; end
            obj.Value = value;
            obj.Text = text;
            if obj.Window == "forms" && ~isempty(obj.Host)
                try
                    obj.Host.SetStep(char(text), value);   % painted by the window's own thread
                catch
                end
            elseif ~isempty(obj.Fig) && isvalid(obj.Fig)
                w = round(value * obj.BarWidth);
                if text ~= ""; obj.StepLabel.Text = text; end
                obj.BarFill.Position = [1 1 max(w, 1) obj.BarHeight];
                obj.BarFill.Visible = w >= 1;
                if limited
                    drawnow limitrate;
                else
                    drawnow;
                end
            end
        end

        function pollUpdate(obj)
            %pollUpdate  Show the session's check for a newer version: "Checking ..." until it is in, then its answer.
            if ~isempty(obj.Update) || ~obj.isOpen(); return; end
            u = sessionUpdate(false);
            if isempty(u)
                if ~obj.Checking
                    obj.Checking = true;
                    obj.note("Checking GitHub for a newer version ...", "unknown");
                end
                return
            end
            obj.Update = u;
            obj.note(u.Message, u.State);
        end

        function note(obj, text, state)
            %note  The line under the version, in the color of STATE ("unknown", "current", "newer").
            if ~isfield(obj.NoteColors, state); state = "unknown"; end
            rgb = obj.NoteColors.(state);
            bold = state == "newer";
            if obj.Window == "forms" && ~isempty(obj.Host)
                try
                    obj.Host.SetNote(char(text), rgbInt(rgb), bold);
                catch
                end
            elseif ~isempty(obj.NoteLabel) && isvalid(obj.NoteLabel)
                obj.NoteLabel.Text = text;
                obj.NoteLabel.FontColor = rgb;
                if bold; obj.NoteLabel.FontWeight = "bold"; else; obj.NoteLabel.FontWeight = "normal"; end
            end
        end

        function closeHost(obj)
            if isempty(obj.Host); return; end
            try
                obj.Host.Close(int32(2000));
            catch
            end
            obj.Host = [];
        end
    end
end


function v = versionText()
%versionText  "Version 0.1.0, commit 29f8451, 2026-11-10 08:46" (ephysVersion), "" when it cannot tell.
%   The date and time are the commit's.
info = localVersion();
v = "";
if isempty(info); return; end
parts = ["Version " + info.Version, "commit " + info.Commit, strtrim(info.CommitDate + " " + info.CommitTime)];
v = strjoin(parts([info.Version info.Commit info.CommitDate] ~= ""), ", ");
end


function info = localVersion()
%localVersion  ephysVersion, read once a session: git takes a moment, and a splash is no place to wait ([] when it fails).
persistent cached
if isempty(cached)
    try
        cached = ephysVersion();
    catch
        cached = struct([]);
    end
end
info = cached;
end


function u = sessionUpdate(start)
%sessionUpdate  The session's check for a newer version (ephysUpdateCheck): its answer, [] while it runs.
%   START begins it on the backgroundPool when it has not begun (git cannot
%   run on a thread worker: this copy's version is read here and passed
%   in). Once in, the answer is kept for the session; a newer version is
%   also written in the Command Window then (announceUpdate).
persistent future answer
u = answer;
if ~isempty(answer); return; end
if isempty(future)
    if ~start; return; end
    info = localVersion();
    try
        if isempty(info); error('AppSplash:NoVersion', 'The version of this copy is not known.'); end
        future = parfeval(backgroundPool, @ephysUpdateCheck, 1, info);
        afterEach(future, @announceUpdate, 0);
    catch
        answer = struct('State', "unknown", 'Behind', NaN, 'Latest', "", ...
            'Message', "Could not check GitHub for a newer version.");
        u = answer;
        return
    end
end
if future.State == "finished"
    if isempty(future.Error)
        answer = fetchOutputs(future);
    else
        answer = struct('State', "unknown", 'Behind', NaN, 'Latest', "", ...
            'Message', "Could not check GitHub for a newer version.");
    end
    u = answer;
end
end


function announceUpdate(u)
%announceUpdate  A newer version on GitHub, written in the Command Window with the command that gets it.
if u.State ~= "newer"; return; end
info = localVersion();
fprintf('ephys_analysis: %s\n', u.Message);
if ~isempty(info) && info.Commit ~= ""
    fprintf('  To update, run in a terminal:  git -C "%s" pull\n', info.Folder);
end
end


function dll = splashAssembly()
%splashAssembly  AppSplashHost.cs compiled once (CSharpCodeProvider) into tempdir\ephys_analysis, named by a hash of its text.
%   A new text compiles to a new file; two MATLABs compiling at once each
%   write their own and keep the first one moved into place.
persistent loaded
if ~isempty(loaded); dll = loaded; return; end
src = fileread(fullfile(fileparts(mfilename('fullpath')), 'private', 'AppSplashHost.cs'));
sha = System.Security.Cryptography.SHA256.Create();
h = uint8(sha.ComputeHash(unicode2native(src, 'UTF-8')));
key = lower(reshape(dec2hex(h(1:6))', 1, []));
folder = fullfile(tempdir, 'ephys_analysis');
dll = fullfile(folder, "AppSplashHost_" + key + ".dll");
if ~isfile(dll)
    if ~isfolder(folder); mkdir(folder); end
    tmp = fullfile(folder, "AppSplashHost_" + key + "_" + string(feature('getpid')) + ".dll");
    NET.addAssembly('System');
    cp = System.CodeDom.Compiler.CompilerParameters();
    cp.ReferencedAssemblies.Add('System.dll');
    cp.ReferencedAssemblies.Add('System.Drawing.dll');
    cp.ReferencedAssemblies.Add('System.Windows.Forms.dll');
    cp.GenerateInMemory = false;
    cp.OutputAssembly = char(tmp);
    cp.CompilerOptions = '/optimize';
    srcs = NET.createArray('System.String', 1);
    srcs(1) = src;
    res = Microsoft.CSharp.CSharpCodeProvider().CompileAssemblyFromSource(cp, srcs);
    if res.Errors.HasErrors
        error('AppSplash:Compile', 'AppSplashHost.cs did not compile: %s', char(res.Errors.Item(0).ToString()));
    end
    if ~isfile(dll)
        movefile(tmp, dll);
    else
        delete(tmp);
    end
end
loaded = dll;
end


function n = rgbInt(rgb)
%rgbInt  MATLAB RGB (0-1) as 0xRRGGBB (int32), for AppSplashHost.
c = round(255 * rgb);
n = int32(c(1) * 65536 + c(2) * 256 + c(3));
end
