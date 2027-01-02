classdef SpectrumViewer < handle
    %SpectrumViewer  One channel's power spectrum and spectrogram in a window: compare signals, follow a plot, measure with the pointer.
    %   The window takes one channel over a stretch of time from one or
    %   several signals (the recording as stored, after ICA, the LFP, ...)
    %   and shows
    %
    %     the spectrum     the power spectral density of every signal ticked,
    %                      over each other: Welch, multitaper or one FFT
    %     the spectrogram  one map per signal ticked, side by side on one
    %                      color scale: short-time FFT, multitaper or, with
    %                      the Wavelet Toolbox, a wavelet scalogram
    %
    %   both, or either alone (channelSpectra works them out: its help says
    %   exactly how). It is for looking and debugging: nothing is written,
    %   and nothing it shows is used by a step.
    %
    %     v = SpectrumViewer(X, Fs=1000)            % any signal: [samples x channels]
    %     v = SpectrumViewer(ds)                    % an EphysDataset: the recording at each
    %                                               % denoising step, the .bin, LFP, MUA, SPIKE
    %     v = SpectrumViewer(signals)               % signals made with SpectrumViewer.signal
    %     v = SpectrumViewer(ds, Channel=12, Start=10, Width=5)
    %
    %   Options:
    %     Fs            the sample rate of X (Hz), needed with a matrix
    %     Name, Units, ChannelNames   of X ("Signal", "uV", "1", "2", ...)
    %     Channel       the channel shown first (default: the first)
    %     Start, Width  the stretch shown first (s; default the first 5 s)
    %     Show          the names of the signals ticked first (default: those
    %                   ticked last time, else the first)
    %     Key           what the samples depend on besides the stretch (follow)
    %     Title         what the window's title names
    %     Settings      a struct of settings in place of those remembered
    %                   (any of defaults()'s fields)
    %     Remember      true (default): the settings are kept between sessions
    %                   (AppPrefs, group "SpectrumViewer"), with the window's
    %                   place. false: neither read nor kept
    %     Parent        a uifigure to center on ([] = none)
    %     Visible       false builds the window hidden (tests)
    %     OnClose       called once when the window goes ([] = none)
    %
    %   Following a plot: follow(START, WIDTH) shows that stretch, as the
    %   pipeline app calls it while its plot moves. Updates wait until
    %   calls stop for Delay seconds (0.25), so a scroll is worked out once,
    %   when it rests. While Lock is on, follow changes nothing; unlocking
    %   shows the last stretch asked for. A stretch that would mean reading
    %   more than MaxFollowValues samples x channels is not read by itself:
    %   the window says so and waits for Update.
    %
    %   Measuring: a click on a plot gives the value there; a drag over the
    %   spectrum gives each signal's power between two frequencies, and over
    %   a spectrogram the power inside the box. The power of a band is the
    %   density summed over its bins times their width, in the signal's unit
    %   squared, with its square root (the RMS in that band). A measurement
    %   stays while the plot moves, worked out again on what is shown. Esc
    %   clears it. Values come from the samples, never from the colors.
    %
    %   Settings (the struct Settings; set(NAME, VALUE) changes one):
    %     View          "both" | "spectrum" | "map"
    %     Spectrum      "welch" | "multitaper" | "fft"
    %     Map           "stft" | "multitaper" | "wavelet"
    %     WindowSec, Overlap, NW    as channelSpectra
    %     Scale         "db" (10 log10) | "log" (the axis) | "linear"
    %     LogFrequency  true | false
    %     FreqRange     [low high] Hz; high 0 = half the highest rate
    %     Colormap      one of Colormaps
    %     AutoColor     true: the color limits are the 1st to 99th percentile
    %                   of every map shown; false: ColorLimits
    %     ColorLimits   [low high], in what the color bar shows
    %     OnTop         true: the window stays above the others
    %     Signals       the names of the signals ticked
    %
    %   Properties (read-only): Fig, Ctl (the controls), Signals, Shown (one
    %   logical per signal), Channel, Start, Width, Settings, Locked, Stale
    %   (why what is drawn is not what was asked for, "" when it is),
    %   Results (what is drawn: per signal shown its name, units, t0 and R,
    %   channelSpectra's struct, or error), Measured (the last measurement),
    %   SpectrumAxes, MapAxes.
    %   Methods: follow, update, setSignals, setChannel, setSpan, showSignals,
    %   set, lock, measureSpectrum, measureMap, clearMeasure, isOpen.
    %   Static: signal, matrixSignals, datasetSignals, defaults, hasWavelet.
    %
    %   Needs the Signal Processing and the Statistics and Machine Learning
    %   Toolboxes (channelSpectra, prctile); the scalogram, the Wavelet
    %   Toolbox (the choice is left out without it).
    %
    %   See also channelSpectra, EphysTraceSource, EphysPipelineApp.

    properties (SetAccess = private)
        Fig = []                                   % the uifigure
        Ctl = struct()                             % the controls
        Signals = struct([])                       % what can be shown (signal)
        Shown (1,:) logical = false(1, 0)          % the signals ticked
        Channel (1,1) double = NaN                 % the channel shown
        Start (1,1) double = 0                     % the stretch's start (s)
        Width (1,1) double = 5                     % its length (s)
        Settings = struct()                        % how it is worked out and drawn (defaults)
        Locked (1,1) logical = false               % follow changes nothing
        Stale (1,1) string = ""                    % why what is drawn is not what was asked for
        Results = struct('name', {}, 'units', {}, 'index', {}, 't0', {}, 'R', {}, 'error', {}, 'note', {})
        Measured = []                              % kind, t, f, index, text
        SpectrumAxes = []
        MapAxes = gobjects(1, 0)
    end

    properties
        Delay (1,1) double {mustBeNonnegative} = 0.25       % follow waits this long for the next call (s; 0 = none)
        MaxFollowValues (1,1) double = 2 ^ 25               % samples x channels one followed update may read
        OnClose = []
        OnUnlock = []                                       % called after Lock is turned off ([] = none): the caller follows again
    end

    properties (Access = private)
        ChannelIds (1,:) double = []               % every channel a signal has
        ChannelNames (1,:) string = string.empty(1, 0)
        Key (1,1) string = ""                      % what the samples depend on besides the stretch (follow)
        Pending = []                               % the stretch asked for while locked
        Held = struct('key', {}, 'x', {}, 't0', {})         % the samples read last, per signal
        Timer = []
        Updating (1,1) logical = false
        Again (1,1) logical = false                % an update was asked for during one
        Drag = []
        Remember (1,1) logical = true
        Title (1,1) string = ""
        Closed (1,1) logical = false
    end

    properties (Constant)
        Colormaps = ["parula" "turbo" "hot" "gray" "bone" "copper" "jet"]
        MaxWidth = 600                             % the longest stretch (s)
        LineColors = [0 0 0; 0.84 0.37 0; 0 0.45 0.70; 0 0.62 0.45; 0.80 0.47 0.65; ...
            0.90 0.62 0; 0.34 0.71 0.91; 0.50 0.35 0.15; 0.45 0.45 0.45]
        PrefGroup = "SpectrumViewer"
    end

    properties (Constant, Access = private)
        Gray = [0.38 0.38 0.38]
        Amber = [0.75 0.40 0]
        MarkColor = [0.85 0.10 0.10]
    end

    methods
        function obj = SpectrumViewer(source, opts)
            arguments
                source
                opts.Fs (1,1) double = NaN
                opts.Name (1,1) string = "Signal"
                opts.Units (1,1) string = "uV"
                opts.ChannelNames (1,:) string = string.empty(1, 0)
                opts.Channel (1,1) double = NaN
                opts.Start (1,1) double = 0
                opts.Width (1,1) double {mustBePositive} = 5
                opts.Show (1,:) string = string.empty(1, 0)
                opts.Key (1,1) string = ""
                opts.Title (1,1) string = ""
                opts.Settings (1,1) struct = struct()
                opts.Remember (1,1) logical = true
                opts.Parent = []
                opts.Visible (1,1) logical = true
                opts.OnClose = []
            end
            names = opts.ChannelNames;
            obj.Title = opts.Title;
            if isa(source, 'EphysDataset')
                S = SpectrumViewer.datasetSignals(source);
                if isempty(names); names = reshape(string(source.ChannelNames), 1, []); end
                if obj.Title == ""; obj.Title = source.Name; end
            elseif isstruct(source)
                S = source;
            elseif isnumeric(source) && ismatrix(source) && ~isempty(source)
                if ~(opts.Fs > 0)
                    error('SpectrumViewer:NoRate', 'A matrix needs its sample rate: SpectrumViewer(X, Fs=1000).');
                end
                S = SpectrumViewer.matrixSignals(source, opts.Fs, Name=opts.Name, Units=opts.Units);
                if obj.Title == ""; obj.Title = opts.Name; end
            else
                error('SpectrumViewer:BadSource', ...
                    'Give a matrix [samples x channels] and its Fs, an EphysDataset, or signals made with SpectrumViewer.signal.');
            end
            if isempty(S)
                error('SpectrumViewer:NoSignal', 'There is no signal to show.');
            end
            obj.Remember = opts.Remember;
            pos = obj.recall(opts.Settings);
            obj.OnClose = opts.OnClose;
            obj.build(opts, pos);
            obj.Start = max(0, opts.Start);
            obj.Width = min(opts.Width, obj.MaxWidth);
            obj.takeSignals(S, names, opts.Show);
            if ~isnan(opts.Channel); obj.Channel = opts.Channel; end
            obj.syncControls();
            obj.Key = opts.Key;
            if opts.Visible; obj.Fig.Visible = "on"; end
            if obj.isLongRead()
                obj.sayStatus();
            else
                obj.update();
            end
        end

        function delete(obj)
            obj.dropTimer();
            obj.reportClose();
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
        end

        function tf = isOpen(obj)
            tf = isvalid(obj) && ~isempty(obj.Fig) && isvalid(obj.Fig);
        end

        function setSignals(obj, S, opts)
            %setSignals  Other signals S (signal), those ticked kept by name; Show ticks these instead.
            %   ChannelNames, Title and Channel go with them. Nothing is
            %   worked out until update or follow.
            arguments
                obj
                S struct
                opts.Show (1,:) string = string.empty(1, 0)
                opts.ChannelNames (1,:) string = string.empty(1, 0)
                opts.Title (1,1) string = obj.Title
                opts.Channel (1,1) double = NaN
            end
            if ~obj.isOpen() || isempty(S); return; end
            obj.Title = opts.Title;
            obj.Held = obj.Held([]);
            obj.Key = "";
            obj.takeSignals(S, opts.ChannelNames, opts.Show);
            if ~isnan(opts.Channel); obj.Channel = opts.Channel; end
            obj.syncControls();
        end

        function follow(obj, start, width, opts)
            %follow  Show the stretch of WIDTH s from START (s), once calls stop for Delay seconds.
            %   Channel=CH changes the channel too. Key=K says what else the
            %   samples depend on (a plot's filter, the components taken
            %   out): another K reads them again. The same stretch, channel
            %   and K as shown do nothing. While Locked it is only kept.
            arguments
                obj
                start (1,1) double
                width (1,1) double
                opts.Channel (1,1) double = NaN
                opts.Key (1,1) string = obj.Key
            end
            if ~obj.isOpen() || ~isfinite(start) || ~(width > 0) || ~isfinite(width); return; end
            want = struct('start', max(0, start), 'width', width, 'channel', opts.Channel, 'key', opts.Key);
            if obj.Locked
                if isnan(want.channel) && ~isempty(obj.Pending); want.channel = obj.Pending.channel; end
                obj.Pending = want;
                return
            end
            obj.take(want);
        end

        function update(obj)
            %update  Read the stretch shown again when it changed, work out the spectra and draw them.
            if ~obj.isOpen(); return; end
            if obj.Updating
                obj.Again = true;
                return
            end
            obj.stopTimer();
            obj.Updating = true;
            done = onCleanup(@() obj.endUpdate());
            obj.compute();
            if ~obj.isOpen(); return; end
            obj.Stale = "";
            obj.draw();
            obj.sayStatus();
        end

        function setChannel(obj, ch)
            %setChannel  Show channel CH.
            if ~ismember(ch, obj.ChannelIds)
                obj.say("No signal here has channel " + ch + ".", obj.Amber);
                return
            end
            obj.Channel = ch;
            obj.syncControls();
            obj.update();
        end

        function setSpan(obj, start, width)
            %setSpan  Show WIDTH s from START (s).
            if ~(isfinite(start) && start >= 0 && isfinite(width) && width > 0)
                obj.say("The stretch must start at 0 s or later and be longer than 0 s.", obj.Amber);
                obj.syncControls();
                return
            end
            obj.Start = start;
            obj.Width = min(width, obj.MaxWidth);
            obj.syncControls();
            obj.update();
        end

        function showSignals(obj, names)
            %showSignals  Tick the signals called NAMES, the others off.
            tf = ismember(string({obj.Signals.Name}), string(names));
            if ~any(tf)
                obj.say("Pick at least one signal.", obj.Amber);
                obj.syncControls();
                return
            end
            obj.Shown = tf;
            obj.Settings.Signals = string({obj.Signals(tf).Name});
            obj.keep();
            obj.syncControls();
            obj.update();
        end

        function set(obj, name, value)
            %set  Change setting NAME (a field of Settings) to VALUE, keep it for next time and draw.
            name = string(name);
            if name == "Signals"
                obj.showSignals(value);
                return
            end
            S = obj.Settings;
            if name == "AutoColor" && ~logical(value) && S.AutoColor   % start from the limits drawn
                ax = obj.MapAxes(isvalid(obj.MapAxes));
                if ~isempty(ax) && S.View ~= "spectrum"; S.ColorLimits = double(ax(1).CLim); end
            elseif name == "Scale"
                S.AutoColor = true;   % limits typed for the other scale mean nothing on this one
            end
            if ~isfield(S, name)
                error('SpectrumViewer:BadSetting', 'There is no setting %s.', name);
            end
            S.(name) = value;
            [S, why] = SpectrumViewer.checked(S);
            if why ~= ""
                obj.say(why, obj.Amber);
                obj.syncControls();   % the control back to what is used
                return
            end
            obj.Settings = S;
            obj.keep();
            obj.syncControls();
            if name == "OnTop"
                obj.applyOnTop();
            elseif ismember(name, ["Scale" "LogFrequency" "Colormap" "AutoColor" "ColorLimits"]) ...
                    || (name == "FreqRange" && S.Map ~= "wavelet")
                obj.Measured = obj.measuredAgain();
                obj.draw();           % the same numbers, drawn otherwise
            else
                obj.update();
            end
        end

        function lock(obj, tf)
            %lock  TF true: stop following. false: follow again, showing the last stretch asked for.
            obj.Locked = logical(tf);
            obj.syncControls();
            want = obj.Pending;
            obj.Pending = [];
            if ~obj.Locked && ~isempty(obj.OnUnlock)
                obj.sayStatus();
                obj.OnUnlock();
                return
            end
            if ~obj.Locked && ~isempty(want)
                obj.take(want);
            else
                obj.sayStatus();
            end
        end

        function M = measureSpectrum(obj, f0, f1)
            %measureSpectrum  Each signal's density at F0 Hz, or its power from F0 to F1 Hz.
            %   M has text (the lines shown) and value, one per signal drawn
            %   (NaN where it has no such frequency): the density of the
            %   nearest bin, or the band's power.
            arguments
                obj
                f0 (1,1) double
                f1 (1,1) double = NaN
            end
            M = struct('kind', "spectrum", 'index', NaN, 't', [], 'f', f0, 'value', [], 'text', strings(0, 1));
            if ~isnan(f1); M.f = sort([f0 f1]); end
            M = obj.valuesOf(M);
            obj.Measured = M;
            obj.drawMeasure();
        end

        function M = measureMap(obj, index, t, f)
            %measureMap  In the map of Results(INDEX): its value at time T and frequency F, or the power in the box T = [t0 t1], F = [f0 f1].
            arguments
                obj
                index (1,1) double
                t (1,:) double
                f (1,:) double
            end
            M = struct('kind', "map", 'index', index, 't', sort(t), 'f', sort(f), 'value', [], 'text', strings(0, 1));
            M = obj.valuesOf(M);
            obj.Measured = M;
            obj.drawMeasure();
        end

        function clearMeasure(obj)
            %clearMeasure  Take the measurement and its marks away.
            obj.Measured = [];
            obj.drawMeasure();
        end
    end

    methods (Static)
        function S = signal(name, Fs, numSamples, channels, readFcn, opts)
            %signal  One signal the window can show.
            %   S = SpectrumViewer.signal(NAME, FS, NUMSAMPLES, CHANNELS,
            %   READFCN): X = READFCN(OFFSET, N, CH) gives N samples (fewer
            %   at the signal's end) of channel CH, one of CHANNELS, from
            %   the 0-based sample OFFSET, a column. Sample k (0-based) is at
            %   k / FS s, on a clock every signal shares. Options: Units
            %   ("uV"), Note (what it is, in words), Warning (what to say
            %   while it is shown), Cost (how many channels a read takes
            %   from the disk; 0 = none, the samples are in memory).
            arguments
                name (1,1) string
                Fs (1,1) double {mustBePositive}
                numSamples (1,1) double
                channels (1,:) double
                readFcn
                opts.Units (1,1) string = "uV"
                opts.Note (1,1) string = ""
                opts.Warning (1,1) string = ""
                opts.Cost (1,1) double = 0
            end
            S = struct('Name', name, 'Fs', Fs, 'NumSamples', numSamples, 'Channels', channels, 'Read', readFcn, ...
                'Units', opts.Units, 'Note', opts.Note, 'Warning', opts.Warning, 'Cost', opts.Cost);
        end

        function S = matrixSignals(X, Fs, opts)
            %matrixSignals  The matrix X [samples x channels] as a signal.
            arguments
                X {mustBeNumeric}
                Fs (1,1) double {mustBePositive}
                opts.Name (1,1) string = "Signal"
                opts.Units (1,1) string = "uV"
            end
            if isrow(X); X = X.'; end
            S = SpectrumViewer.signal(opts.Name, Fs, size(X, 1), 1:size(X, 2), ...
                @(off, n, ch) X(off + 1 : min(size(X, 1), off + n), ch), Units=opts.Units);
        end

        function [S, skipped] = datasetSignals(ds, opts)
            %datasetSignals  Every signal of EphysDataset DS, in the pipeline's order.
            %   The recording as stored, then after each denoising step that
            %   acts on its reads (the line noise, ICA, the references, in
            %   the order in force), each with the steps before it; then the
            %   Sorting .bin and the Signals step's LFP, MUA and SPIKE, those
            %   that exist. Channels are recording channels (1-based). The
            %   AUX inputs and the CSD are left out: their columns are not
            %   channels. SKIPPED says what could not be opened. Nothing is
            %   read here; the first read after ICA fits its model when the
            %   dataset has none yet. Sources: the dataset's trace sources
            %   when the caller has them (EphysTraceSource.forDataset).
            arguments
                ds (1,1) EphysDataset
                opts.Sources = EphysTraceSource.empty(1, 0)
            end
            S = SpectrumViewer.signal("", 1, 0, zeros(1, 0), []);
            S = S(zeros(1, 0));
            sources = opts.Sources;
            skipped = strings(1, 0);
            if isempty(sources); [sources, skipped] = EphysTraceSource.forDataset(ds); end
            for i = 1:numel(sources)
                src = sources(i);
                if src.Kind == "recording"
                    S = [S, recordingSignals(ds, src)]; %#ok<AGROW>
                elseif ~ismember(src.Name, ["AUX" "CSD"])
                    S(end + 1) = SpectrumViewer.signal(src.Name, src.Fs, src.NumSamples, src.RecordingChannels, ...
                        @(off, n, ch) readSource(src, off, n, ch), Units=src.Units, Note=src.Note, ...
                        Cost=src.NumChannels); %#ok<AGROW>
                end
            end
        end

        function S = defaults()
            %defaults  The settings before any are changed.
            S = struct('View', "both", 'Spectrum', "welch", 'Map', "stft", 'WindowSec', 0.5, 'Overlap', 75, ...
                'NW', 3, 'Scale', "db", 'LogFrequency', true, 'FreqRange', [1 0], 'Colormap', "parula", ...
                'AutoColor', true, 'ColorLimits', [-20 40], 'OnTop', true, 'Signals', string.empty(1, 0));
        end

        function tf = hasWavelet()
            %hasWavelet  True when the Wavelet Toolbox is here and licensed.
            tf = ~isempty(which('cwt')) && ~isempty(which('cwtfreqbounds')) && license('test', 'Wavelet_Toolbox') == 1;
        end
    end

    methods (Access = private)
        % --- the window ------------------------------------------------------------
        function build(obj, opts, pos)
            fig = uifigure("Name", "Spectrum", "Visible", "off", "Position", [100 100 1180 680], ...
                "Tag", "SpectrumViewer");
            if numel(pos) == 4
                fig.Position = pos;
            elseif ~isempty(opts.Parent) && isvalid(opts.Parent)
                p = opts.Parent.Position;
                fig.Position(1:2) = p(1:2) + max(0, (p(3:4) - fig.Position(3:4)) / 2);
            end
            fig.Position = fitToScreen(fig.Position);
            fig.CloseRequestFcn = @(~, ~) delete(obj);
            fig.WindowButtonDownFcn = @(~, ~) obj.onDown();
            fig.WindowButtonUpFcn = @(~, ~) obj.onUp();
            fig.WindowKeyPressFcn = @(~, e) obj.onKey(e);
            obj.Fig = fig;
            obj.applyOnTop();

            g = uigridlayout(fig, [1 2], "ColumnWidth", {270, '1x'}, "Padding", [8 8 8 8], "ColumnSpacing", 8);
            c = struct();
            left = uigridlayout(g, [1 2], "ColumnWidth", {92, '1x'}, "Padding", [0 0 6 0], "RowSpacing", 4, ...
                "ColumnSpacing", 6, "Scrollable", "on");
            row = 0;
            heights = {};
            % --- what is shown
            head("Signal");
            add("", @() uilistbox(left, "Items", {'-'}, "ItemsData", 1, "Multiselect", "on", ...
                "Tooltip", "The signals drawn: Ctrl+click for several. Each is a line of the spectrum and a spectrogram of its own.", ...
                "ValueChangedFcn", @(src, ~) obj.showSignals(obj.namesAt(src.Value))), "SignalList", 118);
            add("Channel:", @() uidropdown(left, "Items", {'-'}, "ItemsData", 1, ...
                "ValueChangedFcn", @(src, ~) obj.setChannel(src.Value)), "Channel");
            add("Start (s):", @() uieditfield(left, "numeric", "Limits", [0 Inf], "ValueDisplayFormat", "%.4f", ...
                "ValueChangedFcn", @(src, ~) obj.setSpan(src.Value, obj.Width)), "Start");
            add("Length (s):", @() uieditfield(left, "numeric", "Value", 1, "Limits", [0 obj.MaxWidth], "LowerLimitInclusive", "off", ...
                "ValueDisplayFormat", "%.4g", ...
                "ValueChangedFcn", @(src, ~) obj.setSpan(obj.Start, src.Value)), "Width");
            add("", @() uibutton(left, "state", "Text", "Lock", ...
                "Tooltip", "On: the window stays on this channel and stretch while the plot it follows moves (L). " + ...
                "Off: it follows again.", "ValueChangedFcn", @(src, ~) obj.lock(src.Value)), "Lock", 28);
            add("", @() uibutton(left, "Text", "Update", "Icon", buttonIcon("redraw"), ...
                "Tooltip", "Read the stretch again and draw it.", "ButtonPushedFcn", @(~, ~) obj.readAgain()), "Update", 28);

            head("Analysis");
            add("View:", @() uidropdown(left, "Items", {'Spectrum + spectrogram', 'Spectrum only', 'Spectrogram only'}, ...
                "ItemsData", {'both', 'spectrum', 'map'}, "ValueChangedFcn", @(src, ~) obj.set("View", src.Value)), "View");
            add("Spectrum:", @() uidropdown(left, "Items", {'Welch (windows averaged)', 'Multitaper', 'Single FFT'}, ...
                "ItemsData", {'welch', 'multitaper', 'fft'}, ...
                "Tooltip", "Welch: short windows averaged, steady but coarse. Multitaper: the whole stretch under several " + ...
                "tapers. Single FFT: the whole stretch at once, the finest bins and the noisiest.", ...
                "ValueChangedFcn", @(src, ~) obj.set("Spectrum", src.Value)), "Spectrum");
            maps = {'Short-time FFT', 'Multitaper'};
            mapKeys = {'stft', 'multitaper'};
            if SpectrumViewer.hasWavelet()
                maps{end + 1} = 'Wavelet (scalogram)';
                mapKeys{end + 1} = 'wavelet';
            end
            add("Spectrogram:", @() uidropdown(left, "Items", maps, "ItemsData", mapKeys, ...
                "Tooltip", "Wavelet is offered when the Wavelet Toolbox is installed.", ...
                "ValueChangedFcn", @(src, ~) obj.set("Map", src.Value)), "Map");
            add("Window (s):", @() uieditfield(left, "numeric", "Value", 0.5, "Limits", [0 obj.MaxWidth], ...
                "LowerLimitInclusive", "off", "ValueDisplayFormat", "%.4g", ...
                "Tooltip", "The length of each window of Welch and the spectrogram. Bins are 1 / this wide: 0.5 s gives 2 Hz.", ...
                "ValueChangedFcn", @(src, ~) obj.set("WindowSec", src.Value)), "WindowSec");
            add("Overlap (%):", @() uieditfield(left, "numeric", "Value", 75, "Limits", [0 99], ...
                "ValueChangedFcn", @(src, ~) obj.set("Overlap", src.Value)), "Overlap");
            add("Tapers (NW):", @() uieditfield(left, "numeric", "Value", 3, "Limits", [1.5 20], ...
                "Tooltip", "Multitaper only: the time-halfbandwidth product. 2 NW - 1 tapers; larger is smoother over frequency.", ...
                "ValueChangedFcn", @(src, ~) obj.set("NW", src.Value)), "NW");

            head("Axes and color");
            add("From (Hz):", @() uieditfield(left, "numeric", "Limits", [0 Inf], ...
                "ValueChangedFcn", @(src, ~) obj.set("FreqRange", [src.Value, obj.Settings.FreqRange(2)])), "FreqLow");
            add("To (Hz):", @() uieditfield(left, "numeric", "Limits", [0 Inf], ...
                "Tooltip", "0: up to half the sample rate.", ...
                "ValueChangedFcn", @(src, ~) obj.set("FreqRange", [obj.Settings.FreqRange(1), src.Value])), "FreqHigh");
            add("", @() uicheckbox(left, "Text", "Logarithmic frequency", ...
                "ValueChangedFcn", @(src, ~) obj.set("LogFrequency", src.Value)), "LogFrequency");
            add("Power:", @() uidropdown(left, "Items", {'dB', 'Log axis', 'Linear'}, "ItemsData", {'db', 'log', 'linear'}, ...
                "Tooltip", "dB: 10 log10 of the power. Log axis: the power itself on a logarithmic axis (the spectrogram's " + ...
                "colors are then its log10). Linear: the power itself.", ...
                "ValueChangedFcn", @(src, ~) obj.set("Scale", src.Value)), "Scale");
            add("Colors:", @() uidropdown(left, "Items", cellstr(obj.Colormaps), "ItemsData", cellstr(obj.Colormaps), ...
                "ValueChangedFcn", @(src, ~) obj.set("Colormap", src.Value)), "Colormap");
            add("", @() uicheckbox(left, "Text", "Automatic color limits", ...
                "ValueChangedFcn", @(src, ~) obj.set("AutoColor", src.Value)), "AutoColor");
            add("Color low:", @() uieditfield(left, "numeric", "ValueDisplayFormat", "%.4g", ...
                "ValueChangedFcn", @(src, ~) obj.set("ColorLimits", [src.Value, obj.Settings.ColorLimits(2)])), "ColorLow");
            add("Color high:", @() uieditfield(left, "numeric", "ValueDisplayFormat", "%.4g", ...
                "ValueChangedFcn", @(src, ~) obj.set("ColorLimits", [obj.Settings.ColorLimits(1), src.Value])), "ColorHigh");
            add("", @() uicheckbox(left, "Text", "Keep this window on top", ...
                "ValueChangedFcn", @(src, ~) obj.set("OnTop", src.Value)), "OnTop");
            left.RowHeight = heights;

            right = uigridlayout(g, [4 1], "RowHeight", {'1x', '1.2x', 84, 'fit'}, "Padding", [0 0 0 0], "RowSpacing", 6);
            c.Right = right;
            obj.SpectrumAxes = uiaxes(right);
            obj.SpectrumAxes.Interactions = [];      % a drag measures
            obj.SpectrumAxes.Toolbar.Visible = "off";
            c.Maps = uigridlayout(right, [1 1], "Padding", [0 0 0 0], "ColumnSpacing", 6);
            mg = uigridlayout(right, [1 2], "ColumnWidth", {'1x', 70}, "Padding", [0 0 0 0]);
            c.Measure = uitextarea(mg, "Editable", "off", "Value", SpectrumViewer.measureHint());
            mb = uigridlayout(mg, [2 1], "RowHeight", {26, 26}, "Padding", [0 0 0 0], "RowSpacing", 6);
            c.CopyMeasure = uibutton(mb, "Text", "Copy", "Tooltip", "Copy the measurement as text.", ...
                "ButtonPushedFcn", @(~, ~) clipboard('copy', strjoin(string(c.Measure.Value), newline)));
            c.ClearMeasure = uibutton(mb, "Text", "Clear", "Tooltip", "Take the measurement away (Esc).", ...
                "ButtonPushedFcn", @(~, ~) obj.clearMeasure());
            c.Status = uilabel(right, "Text", "", "WordWrap", "on", "FontColor", obj.Gray);
            styleButton(c.Lock);
            styleButton([c.Update, c.CopyMeasure, c.ClearMeasure]);
            obj.Ctl = c;

            function head(txt)
                row = row + 1;
                l = uilabel(left, "Text", txt, "FontWeight", "bold");
                l.Layout.Row = row;
                l.Layout.Column = [1 2];
                heights{row} = 22;
            end
            function add(label, make, name, height)
                if nargin < 4; height = 24; end
                row = row + 1;
                heights{row} = height;
                h = make();
                h.Layout.Row = row;
                h.Layout.Column = 2;
                if label == ""
                    h.Layout.Column = [1 2];
                else
                    l = uilabel(left, "Text", label);
                    l.Layout.Row = row;
                    l.Layout.Column = 1;
                end
                c.(name) = h;
            end
        end

        function applyOnTop(obj)
            style = "normal";
            if obj.Settings.OnTop; style = "alwaysontop"; end
            obj.Fig.WindowStyle = style;
        end

        function syncControls(obj)
            %syncControls  The controls show what is used.
            if ~obj.isOpen(); return; end
            c = obj.Ctl;
            S = obj.Settings;
            n = numel(obj.Signals);
            set(c.SignalList, "Items", cellstr(string({obj.Signals.Name})), "ItemsData", 1:n, "Value", find(obj.Shown));
            items = compose("%d", obj.ChannelIds);
            if numel(obj.ChannelNames) >= max([obj.ChannelIds, 0])
                items = items + ": " + obj.ChannelNames(obj.ChannelIds);
            end
            set(c.Channel, "Items", cellstr(items), "ItemsData", obj.ChannelIds);
            if ismember(obj.Channel, obj.ChannelIds); c.Channel.Value = obj.Channel; end
            c.Start.Value = obj.Start;
            c.Width.Value = obj.Width;
            c.Lock.Value = obj.Locked;
            if obj.Locked
                c.Lock.Text = "Locked: not following";
                styleButton(c.Lock, "active");
            else
                c.Lock.Text = "Lock";
                styleButton(c.Lock);
            end
            for k = ["View" "Spectrum" "Map" "Scale" "Colormap"]
                if ismember(S.(k), string(c.(k).ItemsData)); c.(k).Value = char(S.(k)); end
            end
            for k = ["WindowSec" "Overlap" "NW" "LogFrequency" "AutoColor" "OnTop"]
                c.(k).Value = S.(k);
            end
            c.FreqLow.Value = S.FreqRange(1);
            c.FreqHigh.Value = S.FreqRange(2);
            c.ColorLow.Value = S.ColorLimits(1);
            c.ColorHigh.Value = S.ColorLimits(2);
            set([c.ColorLow, c.ColorHigh], "Enable", matlab.lang.OnOffSwitchState(~S.AutoColor));
            usesTapers = (S.View ~= "map" && S.Spectrum == "multitaper") || (S.View ~= "spectrum" && S.Map == "multitaper");
            c.NW.Enable = matlab.lang.OnOffSwitchState(usesTapers);
            usesWindow = (S.View ~= "map" && S.Spectrum == "welch") || (S.View ~= "spectrum" && S.Map ~= "wavelet");
            set([c.WindowSec, c.Overlap], "Enable", matlab.lang.OnOffSwitchState(usesWindow));
            c.Spectrum.Enable = matlab.lang.OnOffSwitchState(S.View ~= "map");
            c.Map.Enable = matlab.lang.OnOffSwitchState(S.View ~= "spectrum");
            name = "Spectrum";
            if obj.Title ~= ""; name = name + ": " + obj.Title; end
            if ~isnan(obj.Channel); name = name + ", channel " + obj.Channel; end
            obj.Fig.Name = name;
        end

        function names = namesAt(obj, k)
            names = string({obj.Signals(k).Name});
        end

        % --- the signals -----------------------------------------------------------
        function takeSignals(obj, S, names, show)
            %takeSignals  The signals S, those to tick by name: SHOW, else the ones remembered, else the first.
            obj.Signals = reshape(S, 1, []);
            obj.Results = obj.Results([]);
            obj.ChannelIds = unique([S.Channels]);
            obj.ChannelIds = obj.ChannelIds(isfinite(obj.ChannelIds));
            obj.ChannelNames = names;
            all_ = string({S.Name});
            tf = ismember(all_, show);
            if ~any(tf); tf = ismember(all_, string(obj.Settings.Signals)); end
            if ~any(tf); tf(1) = true; end
            obj.Shown = tf;
            if ~ismember(obj.Channel, obj.ChannelIds) && ~isempty(obj.ChannelIds)
                obj.Channel = obj.ChannelIds(1);
            end
        end

        function take(obj, want)
            %take  Go to the stretch WANT (follow), now or once calls stop.
            ch = obj.Channel;
            if ~isnan(want.channel) && ismember(want.channel, obj.ChannelIds); ch = want.channel; end
            w = min(want.width, obj.MaxWidth);
            s = want.start + (want.width - w) / 2;   % the middle of a longer one
            if s == obj.Start && w == obj.Width && ch == obj.Channel && want.key == obj.Key && obj.Stale == "" ...
                    && ~isempty(obj.Results)
                return
            end
            obj.Start = s;
            obj.Width = w;
            obj.Channel = ch;
            obj.Key = want.key;
            obj.syncControls();
            if obj.isLongRead()
                obj.stopTimer();
                obj.sayStatus();
                return
            end
            obj.Stale = "Waiting for the plot to rest...";
            obj.sayStatus();
            if obj.Delay == 0
                obj.update();
                return
            end
            if isempty(obj.Timer) || ~isvalid(obj.Timer)
                obj.Timer = timer("ExecutionMode", "singleShot", "BusyMode", "drop", "Name", "SpectrumViewer", ...
                    "TimerFcn", @(~, ~) onTimer(obj));
            end
            obj.stopTimer();
            obj.Timer.StartDelay = max(0.001, round(obj.Delay, 3));
            start(obj.Timer);
        end

        function tf = isLongRead(obj)
            %isLongRead  True, and said in Stale, when the stretch is too much to read without being asked (MaxFollowValues).
            S = obj.Signals(obj.Shown);
            tf = sum([S.Cost] .* [S.Fs]) * obj.Width > obj.MaxFollowValues;
            if tf
                obj.Stale = sprintf("NOT updated: %.3g s of the signals ticked is a long read. Press Update, or show less time.", obj.Width);
            end
        end

        function readAgain(obj)
            obj.Held = obj.Held([]);
            obj.update();
        end

        function compute(obj)
            %compute  Results: each signal ticked, its samples read (or those held) and worked out.
            S = obj.Settings;
            o = struct('Spectrum', S.Spectrum, 'Map', S.Map, 'WindowSec', S.WindowSec, 'Overlap', S.Overlap, 'NW', S.NW);
            if S.View == "map"; o.Spectrum = "none"; end
            if S.View == "spectrum"; o.Map = "none"; end
            if o.Map == "wavelet" && ~SpectrumViewer.hasWavelet(); o.Map = "stft"; end
            idx = find(obj.Shown);
            res = obj.Results([]);
            held = obj.Held([]);
            obj.say("Working...", obj.Gray);
            drawnow limitrate
            for i = idx
                if ~obj.isOpen() || i > numel(obj.Signals); return; end
                sg = obj.Signals(i);
                r = struct('name', sg.Name, 'units', sg.Units, 'index', i, 't0', obj.Start, 'R', [], 'error', "", 'note', "");
                try
                    h = obj.samplesOf(sg);
                    held(end + 1) = h; %#ok<AGROW>
                    r.t0 = h.t0;
                    hi = S.FreqRange(2);
                    if hi == 0; hi = Inf; end
                    o.FreqRange = [S.FreqRange(1), hi];
                    r.R = channelSpectra(h.x, sg.Fs, o);
                    got = numel(h.x) / sg.Fs;
                    if got < obj.Width - 1.5 / sg.Fs
                        r.note = sprintf("%s: %.4g s only, the signal ends there", sg.Name, got);
                    end
                    if r.R.cut && (o.Spectrum == "welch" || ismember(o.Map, ["stft" "multitaper"]))
                        r.note = strip(r.note + sprintf("  %s: the window is cut to the stretch, %.3g s", sg.Name, r.R.windowSec));
                    end
                catch ME
                    r.error = string(ME.message);
                end
                res(end + 1) = r; %#ok<AGROW>
            end
            obj.Held = held;
            obj.Results = res;
            obj.Measured = obj.measuredAgain();
        end

        function h = samplesOf(obj, sg)
            %samplesOf  Channel Channel of signal SG over the stretch: the samples held when they are it, else read.
            if ~ismember(obj.Channel, sg.Channels)
                error('SpectrumViewer:NoChannel', 'Channel %g is not in this signal.', obj.Channel);
            end
            a = max(0, round(obj.Start * sg.Fs));
            n = max(1, round(obj.Width * sg.Fs));
            if isfinite(sg.NumSamples); n = min(n, sg.NumSamples - a); end
            if n < 1
                error('SpectrumViewer:PastEnd', 'The signal ends before %.4g s.', obj.Start);
            end
            k = sprintf("%s|%d|%d|%d|%s", sg.Name, obj.Channel, a, n, obj.Key);
            j = find(string({obj.Held.key}) == k, 1);
            if ~isempty(j)
                h = obj.Held(j);
                return
            end
            x = double(reshape(sg.Read(a, n, obj.Channel), [], 1));
            h = struct('key', k, 'x', x, 't0', a / sg.Fs);
        end

        % --- drawing ---------------------------------------------------------------
        function draw(obj)
            if ~obj.isOpen(); return; end
            view = obj.Settings.View;
            rows = {'1x', '1.2x', 84, 'fit'};
            if view == "spectrum"; rows{2} = 0; end
            if view == "map"; rows{1} = 0; end
            obj.Ctl.Right.RowHeight = rows;
            obj.SpectrumAxes.Visible = matlab.lang.OnOffSwitchState(view ~= "map");
            obj.Ctl.Maps.Visible = matlab.lang.OnOffSwitchState(view ~= "spectrum");
            if view ~= "map"; obj.drawSpectrum(); end
            if view ~= "spectrum"; obj.drawMaps(); end
            obj.drawMeasure();
        end

        function [lo, hi] = range(obj)
            %range  The frequencies drawn (Hz): the setting's, its top at most half the highest rate shown.
            lo = obj.Settings.FreqRange(1);
            hi = obj.Settings.FreqRange(2);
            fs = [obj.Signals(obj.Shown).Fs];
            top = max(fs) / 2;
            if hi == 0 || hi > top; hi = top; end
            if lo >= hi; lo = 0; end
            if obj.Settings.LogFrequency && lo <= 0
                lo = min(1, hi / 1000);   % 0 Hz has no place on a log axis
                f = [];
                for r = obj.Results
                    if ~isempty(r.R) && numel(r.R.f) > 1; f(end + 1) = r.R.f(2); end %#ok<AGROW>
                end
                if ~isempty(f); lo = min(f); end
            end
        end

        function drawSpectrum(obj)
            ax = obj.SpectrumAxes;
            cleanAxes(ax);
            S = obj.Settings;
            [lo, hi] = obj.range();
            y = [];
            units = strings(1, 0);
            hold(ax, 'on');
            for r = obj.Results
                if r.error ~= "" || isempty(r.R.pxx); continue; end
                in = r.R.f >= lo & r.R.f <= hi;
                p = SpectrumViewer.scaled(r.R.pxx(in), S.Scale == "db");
                if S.Scale == "log"; p(p <= 0) = NaN; end
                plot(ax, r.R.f(in), p, "Color", obj.colorOf(r.index), "LineWidth", 1, "DisplayName", r.name);
                y = [y; p(isfinite(p))]; %#ok<AGROW>
                units(end + 1) = r.units; %#ok<AGROW>
            end
            hold(ax, 'off');
            if isempty(y)
                noteIn(ax, strjoin(obj.problems(), newline));
                return
            end
            ax.XScale = pick(S.LogFrequency, "log", "linear");
            ax.YScale = pick(S.Scale == "log", "log", "linear");
            ax.XLim = [lo hi];
            yl = [min(y) max(y)];
            switch S.Scale
                case "db",     yl = yl + [-1 1] * max(1, 0.05 * diff(yl));
                case "log",    yl = yl .* [0.7 1.5];
                case "linear", yl = [0, 1.05 * yl(2)];
            end
            if yl(2) > yl(1) && all(isfinite(yl)); ax.YLim = yl; end
            grid(ax, 'on');
            box(ax, 'on');
            xlabel(ax, "Frequency (Hz)");
            ylabel(ax, densityLabel(units, S.Scale));
            legend(ax, "Location", "northeast", "Interpreter", "none", "AutoUpdate", "off");
        end

        function drawMaps(obj)
            n = numel(obj.Results);
            g = obj.Ctl.Maps;
            if numel(obj.MapAxes) ~= n || ~all(isvalid(obj.MapAxes))
                delete(g.Children);
                g.ColumnWidth = repmat({'1x'}, 1, max(1, n));
                obj.MapAxes = gobjects(1, 0);
                for k = 1:n
                    ax = uiaxes(g);
                    ax.Layout.Row = 1;
                    ax.Layout.Column = k;
                    ax.Interactions = [];
                    ax.Toolbar.Visible = "off";
                    obj.MapAxes(k) = ax;
                end
            end
            S = obj.Settings;
            [lo, hi] = obj.range();
            inDb = S.Scale ~= "linear";
            Z = cell(1, n);
            v = [];
            for k = 1:n
                r = obj.Results(k);
                if r.error ~= "" || isempty(r.R.map); continue; end
                in = r.R.map.f >= lo & r.R.map.f <= hi;
                z = SpectrumViewer.scaled(r.R.map.S(in, :), inDb);
                if S.Scale == "log"; z = z / 10; end
                Z{k} = z;
                z = z(isfinite(z));
                v = [v; z(1:ceil(numel(z) / 2e5):end)]; %#ok<AGROW> enough of them for the color limits
            end
            limits = S.ColorLimits;
            if S.AutoColor && ~isempty(v)
                limits = reshape(prctile(v, [1 99]), 1, 2);
                if ~(limits(2) > limits(1)); limits = limits(1) + [-0.5 0.5]; end
            end
            drawn = find(~cellfun(@isempty, Z));
            for k = 1:n
                ax = obj.MapAxes(k);
                r = obj.Results(k);
                colorbar(ax, 'off');
                cleanAxes(ax);
                if isempty(Z{k})
                    noteIn(ax, r.name + newline + pick(r.error == "", "Nothing in this frequency range.", r.error));
                    continue
                end
                M = r.R.map;
                f = M.f(M.f >= lo & M.f <= hi);
                t = r.t0 + M.t;
                [y, rows] = obj.mapRows(f);
                % (image's low-level form: imagesc resets the axes, and with them what a drag does)
                image(ax, "XData", t, "YData", y, "CData", rows(Z{k}), "CDataMapping", "scaled", "HitTest", "off");
                set(ax, "YDir", "normal", "Layer", "top", "CLim", limits);
                colormap(ax, feval(char(S.Colormap), 256));
                half = 0.5 * M.columnSec;
                if numel(t) > 1; half = (t(2) - t(1)) / 2; end
                ax.XLim = [t(1) - half, t(end) + half];
                if S.LogFrequency
                    ax.YLim = log10([lo hi]);
                    logFrequencyTicks(ax);
                else
                    ax.YLim = [lo hi];
                end
                if ~isempty(M.coi)   % below the line the stretch's ends bias the wavelet
                    hold(ax, 'on');
                    co = M.coi;
                    if S.LogFrequency; co = log10(co); end
                    plot(ax, t, co, "w--", "LineWidth", 1, "HitTest", "off");
                    hold(ax, 'off');
                end
                title(ax, r.name, "FontWeight", "normal", "Interpreter", "none", "Color", obj.colorOf(r.index));
                xlabel(ax, "Time (s)");
                if k == drawn(1); ylabel(ax, "Frequency (Hz)"); end
                if k == drawn(end)
                    cb = colorbar(ax);
                    cb.Label.String = mapLabel(r.units, M.density, S.Scale);
                end
            end
        end

        function [y, rows] = mapRows(obj, f)
            %mapRows  Where a map's rows at F Hz go on the axis, evenly spaced, and ROWS(Z) Z on them (bins repeated, never interpolated).
            if obj.Settings.LogFrequency
                [y, k] = logFrequencyRows(f, reshape(1:numel(f), [], 1));
            elseif numel(f) > 2 && max(diff(f)) > 1.01 * min(diff(f))   % the wavelet's: even in log frequency
                y = linspace(f(1), f(end), 1024).';
                k = interp1(f, 1:numel(f), y, "nearest");
            else
                y = f;
                k = reshape(1:numel(f), [], 1);
            end
            rows = @(Z) Z(k, :);
        end

        function c = colorOf(obj, k)
            c = obj.LineColors(mod(k - 1, size(obj.LineColors, 1)) + 1, :);
        end

        % --- measuring -------------------------------------------------------------
        function M = measuredAgain(obj)
            %measuredAgain  The measurement worked out on what is shown now; [] when it is out of it.
            M = obj.Measured;
            if isempty(M); return; end
            if M.kind == "map" && (M.index > numel(obj.Results) || obj.Settings.View == "spectrum") ...
                    || M.kind == "spectrum" && obj.Settings.View == "map"
                M = [];
                return
            end
            M = obj.valuesOf(M);
            if all(isnan(M.value)); M = []; end
        end

        function M = valuesOf(obj, M)
            %valuesOf  M's values and text from Results.
            if M.kind == "spectrum"
                M = obj.spectrumValues(M);
            else
                M = obj.mapValues(M);
            end
        end

        function M = spectrumValues(obj, M)
            band = numel(M.f) == 2;
            M.value = NaN(1, numel(obj.Results));
            lines = strings(0, 1);
            first = NaN;
            for k = 1:numel(obj.Results)
                r = obj.Results(k);
                if r.error ~= "" || isempty(r.R) || isempty(r.R.pxx) || M.f(1) > r.R.f(end); continue; end
                if band
                    [v, pk, nBins, used] = SpectrumViewer.bandPower(r.R.f, r.R.pxx, M.f);
                    s = sprintf("%s: %s^2 (%s RMS), peak at %.4g Hz, %d bins (%.4g-%.4g Hz)", r.name, ...
                        withUnits(v, r.units), withUnits(sqrt(v), r.units), pk, nBins, used(1), used(2));
                else
                    [~, i] = min(abs(r.R.f - M.f));
                    v = r.R.pxx(i);
                    s = sprintf("%s: %s^2/Hz (%.1f dB) at %.4g Hz", r.name, withUnits(v, r.units), 10 * log10(v), r.R.f(i));
                end
                if isnan(first)
                    first = v;
                elseif first > 0 && v > 0
                    s = s + sprintf(", %+.1f dB against the first", 10 * log10(v / first));
                end
                M.value(k) = v;
                lines(end + 1, 1) = s; %#ok<AGROW>
            end
            if band
                top = sprintf("Spectrum, %.4g to %.4g Hz:", M.f);
            else
                top = sprintf("Spectrum at %.4g Hz:", M.f);
            end
            if isempty(lines); lines = "no signal has this frequency"; end
            M.text = [string(top); lines];
        end

        function M = mapValues(obj, M)
            M.value = NaN;
            M.text = "Nothing to measure there.";
            r = obj.Results(M.index);
            if r.error ~= "" || isempty(r.R) || isempty(r.R.map); return; end
            P = r.R.map;
            t = r.t0 + P.t;
            half = P.columnSec / 2;
            if M.t(1) > t(end) + half || M.t(end) < t(1) - half; return; end
            if numel(M.t) == 2
                j = within(t, M.t);
                p = mean(P.S(:, j), 2);
                where = sprintf("%s, %.4g to %.4g s, %.4g to %.4g Hz:", r.name, M.t, M.f);
                if P.density
                    [v, pk, nBins] = SpectrumViewer.bandPower(P.f, p, M.f);
                    M.text = [string(where)
                        sprintf("power %s^2 (%s RMS), peak at %.4g Hz", withUnits(v, r.units), withUnits(sqrt(v), r.units), pk)
                        sprintf("%d bins x %d columns, each column %.3g s long", nBins, numel(j), P.columnSec)];
                else
                    i = within(P.f, M.f);
                    v = mean(p(i));
                    [~, q] = max(p(i));
                    M.text = [string(where)
                        sprintf("mean squared wavelet magnitude %s^2, largest at %.4g Hz", withUnits(v, r.units), P.f(i(q)))
                        sprintf("%d frequencies x %d columns (not a band power: wavelets overlap in frequency)", numel(i), numel(j))];
                end
            else
                [~, i] = min(abs(P.f - M.f));
                [~, j] = min(abs(t - M.t));
                v = P.S(i, j);
                M.text = [sprintf("%s at %.4g s, %.4g Hz:", r.name, t(j), P.f(i))
                    sprintf("%s^2%s (%.1f dB)", withUnits(v, r.units), pick(P.density, "/Hz", ""), 10 * log10(v))];
            end
            M.value = v;
        end

        function drawMeasure(obj)
            %drawMeasure  The measurement's marks on the plots and its text under them.
            if ~obj.isOpen(); return; end
            delete(findall(obj.Fig, 'Tag', 'measure'));
            M = obj.Measured;
            if isempty(M)
                obj.Ctl.Measure.Value = SpectrumViewer.measureHint();
                return
            end
            obj.Ctl.Measure.Value = cellstr(M.text);
            col = obj.MarkColor;
            if M.kind == "spectrum"
                ax = obj.SpectrumAxes;
                if numel(M.f) == 2
                    xregion(ax, M.f(1), M.f(2), "FaceColor", col, "FaceAlpha", 0.15, "Tag", "measure", "HandleVisibility", "off");
                else
                    xline(ax, M.f, "Color", col, "Tag", "measure", "HandleVisibility", "off");
                end
            elseif M.index <= numel(obj.MapAxes)
                ax = obj.MapAxes(M.index);
                f = M.f;
                if obj.Settings.LogFrequency; f = log10(max(f, realmin)); end
                if numel(M.t) == 2
                    obj.markBox(ax, M.t, f);
                else
                    line(ax, M.t, f, "Marker", "+", "MarkerSize", 14, "LineWidth", 2, "Color", col, ...
                        "LineStyle", "none", "Tag", "measure", "HitTest", "off");
                end
            end
        end

        function markBox(obj, ax, t, f)
            line(ax, t([1 2 2 1 1]), f([1 1 2 2 1]), "LineWidth", 1.5, "Color", obj.MarkColor, "Tag", "measure", "HitTest", "off");
        end

        function onDown(obj)
            %onDown  A press on a plot starts a measurement.
            obj.Drag = [];
            if ~strcmp(obj.Fig.SelectionType, 'normal'); return; end
            view = obj.Settings.View;
            if view ~= "map" && obj.isOver(obj.SpectrumAxes)
                ax = obj.SpectrumAxes;
                k = 0;
            else
                if view == "spectrum"; return; end
                k = find(arrayfun(@(a) obj.isOver(a), obj.MapAxes), 1);
                if isempty(k); return; end
                ax = obj.MapAxes(k);
            end
            obj.Drag = struct('ax', ax, 'index', k, 'p', obj.pointerIn(ax), 'pixel', obj.Fig.CurrentPoint);
            obj.Fig.WindowButtonMotionFcn = @(~, ~) obj.onMove();
        end

        function onMove(obj)
            %onMove  The region dragged over so far.
            D = obj.Drag;
            if isempty(D) || ~isvalid(D.ax); return; end
            q = obj.pointerIn(D.ax);
            delete(findall(obj.Fig, 'Tag', 'measure'));
            if D.index == 0
                x = sort([D.p(1) q(1)]);
                if x(2) > x(1)
                    xregion(D.ax, x(1), x(2), "FaceColor", obj.MarkColor, "FaceAlpha", 0.15, "Tag", "measure", "HandleVisibility", "off");
                end
            else
                obj.markBox(D.ax, sort([D.p(1) q(1)]), sort([D.p(2) q(2)]));
            end
        end

        function onUp(obj)
            %onUp  The button let go: a click measures a point, a drag a region.
            D = obj.Drag;
            obj.Drag = [];
            obj.Fig.WindowButtonMotionFcn = '';
            if isempty(D) || ~isvalid(D.ax); return; end
            q = obj.pointerIn(D.ax);
            p = D.p;
            isClick = all(abs(obj.Fig.CurrentPoint - D.pixel) < 4);
            if D.index == 0
                if isClick
                    obj.measureSpectrum(p(1));
                else
                    obj.measureSpectrum(p(1), q(1));
                end
                return
            end
            f = [p(2) q(2)];
            if obj.Settings.LogFrequency; f = 10 .^ f; end
            if isClick
                obj.measureMap(D.index, p(1), f(1));
            else
                obj.measureMap(D.index, [p(1) q(1)], f);
            end
        end

        function onKey(obj, e)
            if ~isempty(e.Modifier); return; end
            switch string(e.Key)
                case "escape", obj.clearMeasure();
                case "l",      obj.lock(~obj.Locked);
            end
        end

        function b = plotBox(~, ax)
            %plotBox  AX's plot box in the figure, [x y w h] pixels.
            pp = getpixelposition(ax, true);
            ip = ax.InnerPosition;
            b = [pp(1:2) + ip(1:2) - ax.OuterPosition(1:2), ip(3:4)];
        end

        function tf = isOver(obj, ax)
            b = obj.plotBox(ax);
            cp = obj.Fig.CurrentPoint;
            tf = all(cp >= b(1:2)) && all(cp <= b(1:2) + b(3:4));
        end

        function q = pointerIn(obj, ax)
            %pointerIn  The pointer in AX's units, [x y], kept inside its limits.
            b = obj.plotBox(ax);
            u = min(max((obj.Fig.CurrentPoint - b(1:2)) ./ max(b(3:4), 1), 0), 1);
            q = [along(ax.XLim, ax.XScale, u(1)), along(ax.YLim, ax.YScale, u(2))];
        end

        % --- what the window says ---------------------------------------------------
        function p = problems(obj)
            %problems  Why signals ticked are not drawn.
            bad = obj.Results(string({obj.Results.error}) ~= "");
            p = string({bad.name}) + ": " + string({bad.error});
            if isempty(p); p = "Nothing to show in this frequency range."; end
        end

        function sayStatus(obj)
            if ~obj.isOpen(); return; end
            if obj.Stale ~= ""
                obj.say(obj.Stale, obj.Amber);
                return
            end
            S = obj.Settings;
            txt = sprintf("Channel %g, %.4f to %.4f s.", obj.Channel, obj.Start, obj.Start + obj.Width);
            r = obj.Results(string({obj.Results.error}) == "");
            if ~isempty(r)
                R = r(1).R;
                if ~isempty(R.pxx)
                    txt = txt + sprintf(" Spectrum: %.3g Hz bins, %d %s.", R.f(2) - R.f(1), R.nAveraged, ...
                        pick(S.Spectrum == "multitaper", "tapers", "window(s)"));
                end
                if ~isempty(R.map)
                    txt = txt + sprintf(" Spectrogram: %d columns", numel(R.map.t));
                    if R.map.averaged > 1; txt = txt + sprintf(", each the mean of %d", R.map.averaged); end
                    txt = txt + ".";
                    if ~isempty(R.map.coi); txt = txt + " Below the dashed line the stretch's ends bias the wavelet."; end
                end
            end
            notes = string({obj.Signals(obj.Shown).Note});
            k = notes ~= "";
            if any(k)
                shown = string({obj.Signals(obj.Shown).Name});
                txt = txt + " " + strjoin(shown(k) + ": " + notes(k), "; ") + ".";
            end
            warn = [string({obj.Results.note}), string({obj.Signals(obj.Shown).Warning})];
            bad = string({obj.Results.error}) ~= "";
            warn = [warn, string({obj.Results(bad).name}) + ": " + string({obj.Results(bad).error})];
            warn = warn(warn ~= "");
            color = obj.Gray;
            if ~isempty(warn)
                txt = txt + " " + strjoin(strip(warn, "right", "."), "; ") + ".";
                color = obj.Amber;
            end
            obj.say(txt, color);
        end

        function say(obj, txt, color)
            if ~obj.isOpen(); return; end
            obj.Ctl.Status.Text = txt;
            obj.Ctl.Status.FontColor = color;
        end

        % --- kept between sessions ---------------------------------------------------
        function pos = recall(obj, given)
            %recall  Settings from those kept last time, GIVEN over them; the window's last place.
            pos = [];
            S = SpectrumViewer.defaults();
            if obj.Remember
                try
                    if AppPrefs.ispref(obj.PrefGroup, "Settings")
                        S = merged(S, AppPrefs.getpref(obj.PrefGroup, "Settings"));
                    end
                    if AppPrefs.ispref(obj.PrefGroup, "Position")
                        p = AppPrefs.getpref(obj.PrefGroup, "Position");
                        if isnumeric(p) && numel(p) == 4 && all(isfinite(p)) && all(p(3:4) > 0)
                            pos = double(reshape(p, 1, 4));
                        end
                    end
                catch ME
                    warning('SpectrumViewer:Preferences', 'The settings kept could not be read: %s', ME.message);
                end
            end
            for k = reshape(string(fieldnames(given)), 1, [])
                if ~isfield(S, k); error('SpectrumViewer:BadSetting', 'There is no setting %s.', k); end
                S.(k) = given.(k);
            end
            [S, why] = SpectrumViewer.checked(S);
            if why ~= ""
                error('SpectrumViewer:BadSetting', '%s', why);
            end
            obj.Settings = S;
        end

        function keep(obj)
            %keep  Settings kept for the next window, this session or another.
            if ~obj.Remember; return; end
            try
                AppPrefs.setpref(obj.PrefGroup, "Settings", obj.Settings);
            catch ME
                warning('SpectrumViewer:Preferences', 'The settings could not be kept: %s', ME.message);
            end
        end

        function reportClose(obj)
            if obj.Closed; return; end
            obj.Closed = true;
            if obj.Remember && ~isempty(obj.Fig) && isvalid(obj.Fig)
                try
                    AppPrefs.setpref(obj.PrefGroup, "Position", obj.Fig.Position);
                catch   % (the place only)
                end
            end
            if ~isempty(obj.OnClose)
                try
                    obj.OnClose();
                catch   % the window goes whatever the caller does
                end
            end
        end

        function endUpdate(obj)
            if ~isvalid(obj); return; end
            obj.Updating = false;
            if obj.Again
                obj.Again = false;
                obj.update();
            end
        end

        function stopTimer(obj)
            if ~isempty(obj.Timer) && isvalid(obj.Timer); stop(obj.Timer); end
        end

        function dropTimer(obj)
            obj.stopTimer();
            if ~isempty(obj.Timer) && isvalid(obj.Timer); delete(obj.Timer); end
            obj.Timer = [];
        end
    end

    methods (Static, Hidden)
        function [p, peak, n, used] = bandPower(f, pxx, band)
            %bandPower  The power of density PXX (at F Hz, evenly spaced) in BAND: the sum of its bins times their width.
            %   PEAK the bin with the most, N how many bins, USED the first
            %   and last. A band between two bins takes the nearest one.
            i = within(f, band);
            df = f(2) - f(1);
            p = sum(pxx(i)) * df;
            [~, k] = max(pxx(i));
            peak = f(i(k));
            n = numel(i);
            used = f(i([1 end]));
        end

        function y = scaled(p, inDb)
            %scaled  P as it is, or in dB with what is not above 0 NaN.
            y = p;
            if inDb
                y(y <= 0) = NaN;
                y = 10 * log10(y);
            end
        end

        function [S, why] = checked(S)
            %checked  The settings S in their own types; WHY says what is wrong ("" = nothing).
            why = "";
            try
                for k = ["View" "Spectrum" "Map" "Scale" "Colormap"]; S.(k) = string(S.(k)); end
                S.Signals = reshape(string(S.Signals), 1, []);
                for k = ["LogFrequency" "AutoColor" "OnTop"]; S.(k) = logical(S.(k)); end
                for k = ["WindowSec" "Overlap" "NW" "FreqRange" "ColorLimits"]
                    S.(k) = double(reshape(S.(k), 1, []));
                end
                one = @(v, set) isscalar(v) && ismember(v, set);
                if ~one(S.View, ["both" "spectrum" "map"]); why = "The view is both, spectrum or map.";
                elseif ~one(S.Spectrum, ["welch" "multitaper" "fft"]); why = "The spectrum is welch, multitaper or fft.";
                elseif ~one(S.Map, ["stft" "multitaper" "wavelet"]); why = "The spectrogram is stft, multitaper or wavelet.";
                elseif ~one(S.Scale, ["db" "log" "linear"]); why = "The power scale is db, log or linear.";
                elseif ~one(S.Colormap, SpectrumViewer.Colormaps); why = "There is no such colormap here.";
                elseif ~(isscalar(S.WindowSec) && S.WindowSec > 0 && isfinite(S.WindowSec)); why = "The window must be longer than 0 s.";
                elseif ~(isscalar(S.Overlap) && S.Overlap >= 0 && S.Overlap < 100); why = "The overlap is from 0 to below 100%.";
                elseif ~(isscalar(S.NW) && S.NW >= 1.5 && isfinite(S.NW)); why = "NW must be at least 1.5.";
                elseif ~(numel(S.FreqRange) == 2 && all(S.FreqRange >= 0) && (S.FreqRange(2) == 0 || S.FreqRange(2) > S.FreqRange(1)))
                    why = "The top frequency must be above the lowest one, or 0 (half the sample rate).";
                elseif ~(numel(S.ColorLimits) == 2 && S.ColorLimits(2) > S.ColorLimits(1)); why = "The high color limit must be above the low one.";
                end
            catch ME
                why = "A setting has the wrong type: " + string(ME.message);
            end
        end

        function t = measureHint()
            t = {'Measure: click a plot for the value there, or drag over it for the power in a region.', ...
                'For looking around only; nothing is saved.'};
        end
    end
end


function onTimer(obj)
%onTimer  The plot followed has rested: update. Nothing it raises reaches the command window as a timer error.
if ~isvalid(obj) || ~obj.isOpen(); return; end
try
    obj.update();
catch ME
    if isvalid(obj) && obj.isOpen()
        obj.Ctl.Status.Text = "Could not update: " + string(ME.message);
    end
end
end


function S = recordingSignals(ds, src)
%recordingSignals  The recording as stored, then after each denoising step that acts, with the steps before it.
none = EphysTraceSource.recording(ds, Reference="none");
S = SpectrumViewer.signal("As recorded", ds.Fs, ds.NumSamples, 1:ds.NumChannels, ...
    @(off, n, ch) readSource(none, off, n, ch), Note="the recording as stored", Cost=ds.NumChannels);
acts = ds.denoiseSteps();
if isempty(acts); return; end
if ~ds.supportsRandomAccess()   % such a reader gives its chunks with every step or none
    S(2) = SpectrumViewer.signal("Denoised", ds.Fs, ds.NumSamples, 1:ds.NumChannels, ...
        @(off, n, ch) readSource(src, off, n, ch), Note="the recording as every step reads it", Cost=ds.NumChannels);
    return
end
order = EphysDataset.checkDenoiseOrder(EphysDataset.normalizeArtifactConfig(ds.ArtifactConfig).DenoiseOrder);
label = struct('LineNoise', "Line noise removed", 'ICA', "ICA removed", 'Reference', "Referenced", ...
    'Detection', "Artifacts filled");
for i = 1:numel(order)
    if ~ismember(order(i), acts); continue; end
    until = "";
    if i < numel(order); until = order(i + 1); end
    warn = "";
    if order(i) == "ICA" && isempty(ds.ICARemove)
        warn = "ICA removed: no component is chosen, so nothing is taken out";
    end
    S(end + 1) = SpectrumViewer.signal(label.(order(i)), ds.Fs, ds.NumSamples, 1:ds.NumChannels, ...
        @(off, n, ch) readPieces(@(a, k) ds.readWindowUV(a, k, Until=until), ds.NumChannels, off, n, ch), ...
        Note="after this denoising step and those before it", Warning=warn, Cost=ds.NumChannels); %#ok<AGROW>
end
end


function x = readSource(src, off, n, ch)
%readSource  N samples of recording channel CH of trace source SRC from sample OFF.
col = find(src.RecordingChannels == ch, 1);
x = readPieces(@(a, k) src.read(a, k), src.NumChannels, off, n, col);
end


function x = readPieces(read, nChan, off, n, col)
%readPieces  Column COL of READ(OFF, N), in pieces of at most 2^23 samples x channels, so a long stretch never holds every channel at once.
most = max(1, floor(2 ^ 23 / max(1, nChan)));
x = zeros(n, 1);
got = 0;
while got < n
    X = read(off + got, min(most, n - got));
    if isempty(X); break; end
    x(got + (1:size(X, 1))) = X(:, col);
    got = got + size(X, 1);
end
x = x(1:got);
end


function i = within(v, lim)
%within  The indices of V inside LIM = [low high]; the one nearest its middle when none is.
i = find(v >= lim(1) & v <= lim(2));
if isempty(i); [~, i] = min(abs(v - mean(lim))); end
end


function S = merged(S, kept)
%merged  The defaults S with what was KEPT, each setting only while it is usable.
if ~(isstruct(kept) && isscalar(kept)); return; end
for k = reshape(string(fieldnames(S)), 1, [])
    if ~isfield(kept, k); continue; end
    T = S;
    T.(k) = kept.(k);
    [T, why] = SpectrumViewer.checked(T);
    if why == ""; S = T; end
end
end


function v = pick(tf, a, b)
if tf; v = a; else; v = b; end
end


function v = along(lim, scale, u)
%along  The value at fraction U of an axis with limits LIM.
if strcmp(scale, 'log')
    v = lim(1) * (lim(2) / lim(1)) ^ u;
else
    v = lim(1) + u * diff(lim);
end
end


function cleanAxes(ax)
legend(ax, 'off');
cla(ax);
hold(ax, 'off');
title(ax, "");
xlabel(ax, "");
ylabel(ax, "");
set(ax, 'XScale', 'linear', 'YScale', 'linear', 'XLimMode', 'auto', 'YLimMode', 'auto', 'XTickMode', 'auto', ...
    'YTickMode', 'auto', 'XTickLabelMode', 'auto', 'YTickLabelMode', 'auto', 'YMinorTick', 'off');
ax.YAxis.MinorTickValuesMode = 'auto';
end


function noteIn(ax, msg)
%noteIn  MSG in the middle of AX, in place of a plot.
set(ax, 'XLim', [0 1], 'YLim', [0 1], 'XTick', [], 'YTick', []);
text(ax, 0.5, 0.5, msg, 'HorizontalAlignment', 'center', 'Color', [0.45 0.45 0.45], 'Interpreter', 'none');
end


function s = withUnits(v, units)
s = sprintf("%.4g %s", v, strrep(units, "uV", char(181) + "V"));
end


function s = densityLabel(units, scale)
%densityLabel  The spectrum's y label: the density in the signals' unit squared per Hz.
u = strjoin(unique(strrep(units, "uV", char(181) + "V"), 'stable'), " or ") + "^2/Hz";
s = "Power density (" + u + ")";
if scale == "db"; s = "Power density (dB re 1 " + u + ")"; end
end


function s = mapLabel(units, density, scale)
%mapLabel  The color bar's label: density, or squared wavelet magnitude, as scaled.
u = strrep(units, "uV", char(181) + "V") + "^2" + pick(density, "/Hz", "");
what = pick(density, "Power density", "Squared magnitude");
switch scale
    case "db",  s = what + " (dB re 1 " + u + ")";
    case "log", s = "log10 " + lower(what) + " (" + u + ")";
    otherwise,  s = what + " (" + u + ")";
end
end
