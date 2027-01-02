classdef ICAComponentsDialog < handle
    %ICAComponentsDialog  A dataset's ICA components, reviewed and ticked for removal, in a window of its own.
    %   The window lists the components of a dataset's ICA model
    %   (EphysDataset.prepareICA), one row each, with the measures the
    %   suggestion rules read (icaSuggest): the share of the fit sample's
    %   variance, the breadth over the channels, the kurtosis, the line
    %   ratio, the correlation with the channels' average and the artifact
    %   ratio, and the rules a component meets. Tick Remove on the
    %   components to take out of every step's signal (the R key ticks or
    %   unticks the selected row: toggleSelected); Suggest ticks what the
    %   rules give, Clear unticks all. A header click sorts the table.
    %
    %   Click a row to see the component: its mixing weights (how much of
    %   it each channel carries) on the probe at the true site positions,
    %   colored blue (negative) through white to red (positive), or by
    %   channel without a probe; its time course over a stretch of the
    %   recording as the model sees it (as stored, through the denoising
    %   steps placed before ICA), WindowSec long around TimeSec (setStretch: the
    %   app gives the stretch its Artifacts plot shows); its power spectrum
    %   over that stretch (its title gives the share of the component's
    %   power between 300 Hz and 6 kHz, the spike band: a component with
    %   much of its power there, on few channels, may be a neuron rather
    %   than noise). The list above the weights switches that panel to the
    %   share of each channel's variance that the ticked components together
    %   remove (white none, red all of it; showWeights). The list above the
    %   time course switches that panel to the component's average around
    %   the onsets of the artifact periods the caller has (ArtifactsFcn: the
    %   detected and the manual ones): 50 ms before to 100 ms after each
    %   onset, the baseline before the onset taken off, as a mean with a band
    %   of its standard error, up to 50 onsets spread over the list (showTime);
    %   the spectrum stays that of the stretch. A component that is large
    %   there is one that carries the artifacts. Go to peak (OnGoTo) asks
    %   the caller to show the recording where the shown component is
    %   largest. What the ticked
    %   components take out of the channels is drawn by the caller (the
    %   app's Artifacts plot), told of every change through OnChange.
    %
    %   A Filter (the option, or setFilter; the app gives the one its
    %   Artifacts plot draws with) draws the time course over the stretch
    %   filtered: a zero-phase Butterworth high-pass, low-pass or band-pass
    %   of the component, its title naming it. The stretch is then read with
    %   a margin each side for the filter's edges, as the Artifacts plot reads
    %   it (10 periods of the lowest cut-off, at least 50 ms, inside the
    %   recording), so the app serves it from the window its plot holds. The
    %   spectrum draws the filtered component over the unfiltered one (light
    %   gray), and its spike band share stays the unfiltered one's: a
    %   property of the component, not of the display. The average around
    %   the artifact onsets is not filtered (each onset's baseline is taken
    %   off).
    %
    %     dlg = ICAComponentsDialog(st, Remove=ds.ICARemove, Source=ds.ICARemoveSource, ...
    %         Dataset=ds.Name, Probe=probe, NumChannels=ds.NumChannels, NumSamples=ds.NumSamples, ...
    %         ReadFcn=@(off, n) ds.readWindowUV(off, n, Until="ICA"), Rules=rules, ...
    %         FitFcn=@() ds.prepareICA(Refresh=true), ...
    %         ChoiceFcn=@() deal(ds.ICARemove, ds.ICARemoveSource), OnSave=@(remove) keep(remove), ...
    %         OnChange=@() redraw(), Position=lastPos, OnClose=@(pos) keepPos(pos), Parent=fig, ...
    %         OnGoTo=@(k) showPeak(k), ArtifactsFcn=@() periods());
    %
    %   ST is the state of EphysDataset.prepareICA (the icaFit model's
    %   fields: U, A, mean, Fs, rank, measures, ...; plus key and channels,
    %   the recording channels fitted). Options:
    %     Remove       the component numbers ticked when the window opens;
    %                  a number the model lacks is listed in red, and Save
    %                  stays off until it is unticked (Clear, Suggest)
    %     Source       how that choice came about: "" (not reviewed),
    %                  "suggested" or "manual"
    %     Dataset      the dataset's name, in the title
    %     Probe        the probe map (decoded JSON: chanMap, xc, yc,
    %                  kcoords), [] = none (the weights drawn by channel)
    %     NumChannels  the recording's channel count (a read must give as
    %                  many columns; default Inf: at least the channels fitted)
    %     NumSamples   the recording's sample count (a stretch past it is
    %                  not read; default NaN: unknown)
    %     ReadFcn      X = ReadFcn(SAMPLEOFFSET, NSAMP): the recording as
    %                  the model is fitted on (as stored, through the
    %                  denoising steps placed before ICA: readWindowUV,
    %                  Until="ICA"), [NSAMP x NumChannels] microvolts, from the
    %                  0-based SAMPLEOFFSET. Not called until a component
    %                  is picked. An error is shown in the plots, never thrown.
    %     Rules        the struct icaSuggest takes ([] = Suggest is off)
    %     FitFcn       ST = FitFcn() or ST = FitFcn(PROGRESSDLG): fits again
    %                  and returns the new state ([] = no Fit again button).
    %                  A function of one argument gets the window's progress
    %                  dialog (a uiprogressdlg, or [] while the window is
    %                  hidden) to show its progress in. The dialog has a
    %                  Cancel button: FitFcn stops (throws) once its
    %                  CancelRequested is true, as prepareICAInDialog does,
    %                  and the window says the fit was canceled. The
    %                  dialog belongs to the window: closing or deleting the
    %                  window during the fit deletes it, which
    %                  prepareICAInDialog takes as a Cancel too; the window
    %                  is then left alone (fitAgain).
    %     ChoiceFcn    [REMOVE, SOURCE] = ChoiceFcn(): the choice the caller
    %                  holds now, as Remove and Source. Asked after a fit
    %                  again: a new model may come with a choice of its own
    %                  (prepareICA stores new suggestions under ICA.Selection
    %                  "auto"), which the window then shows, since the steps
    %                  remove it even if the window is canceled ([] = none:
    %                  a new model has no ticks)
    %     OnSave       OnSave(REMOVE): Save calls it with the ticked
    %                  component numbers (a sorted row vector), then closes;
    %                  an error it raises is shown and the window stays open
    %     OnChange     OnChange(): called after every change the caller may
    %                  draw (a tick, Suggest, Clear, the component shown,
    %                  Fit again) and once the window closes (Save, Cancel);
    %                  read remove(), Selected, State and isOpen() in it. An
    %                  error it raises is shown, never thrown
    %     Time         the middle of the stretch at open (s; default NaN:
    %                  the middle of the recording)
    %     Window       the stretch's length at open (s; default 2)
    %     Position     where the window opens, [x y width height] in pixels
    %                  (fitted to its screen: fitToScreen); [] (default)
    %                  centers it on Parent
    %     OnClose      OnClose(POSITION): called once when the window goes,
    %                  however (Save, Cancel, its close box, or deleted),
    %                  with its last Position, to open the next one there
    %                  ([] = none). An error it raises is ignored
    %     OnGoTo       OnGoTo(K): the Go to peak button calls it with the shown
    %                  component's number; the caller shows the recording
    %                  where that component is largest ([] = no button). An
    %                  error it raises (e.g. while the recording is still
    %                  being read) is shown beside the buttons, never thrown
    %     OnSpectrum   OnSpectrum(CH): the Spectrum... button calls it with
    %                  the recording channel that carries most of the
    %                  component shown (openSpectrum); the caller shows its
    %                  spectrum before and after the ticked components are
    %                  taken out ([] = no button)
    %     ArtifactsFcn IV = ArtifactsFcn(): the artifact periods the caller
    %                  has now, detected and manual, [n x 2] onset and
    %                  offset in recording seconds, possibly empty ([] = the
    %                  average around artifact onsets has nothing to draw).
    %                  Asked again whenever the time panel is drawn
    %     Parent       the uifigure to center on ([] = none)
    %     Visible      false builds the window hidden (tests)
    %     Message      a note shown in red beside the buttons at open (""
    %                  = none), e.g. that the dataset's earlier choice was
    %                  voided by a new model
    %     Taper        the distance taper the reads give the removed
    %                  components (EphysDataset.icaTaperKey: um, and x and
    %                  y, the site of every recording channel; [] = none,
    %                  the default): the variance removed per channel is
    %                  then each component's share times its taper squared
    %                  (icaProjection), and the line under the table says so
    %     Filter       the filter the time course is drawn with (above): a
    %                  struct of Type ("highpass" | "lowpass" | "bandpass"),
    %                  Cutoff (Hz: one, or [low high] for a band-pass, below
    %                  half the model's Fs) and Order (optional, 4 by
    %                  default); [] (default) = none. One that is not is the
    %                  error ICAComponentsDialog:BadFilter
    %
    %   A model fitted shank by shank (ST.groups, ST.group: ICA.Groups
    %   "shank", icaFit's Groups) has a Shank column after #, the
    %   component's shank (NaN: the channels off the probe), and the weights
    %   panel's title names it; its weights are 0 off that shank.
    %
    %   A model fitted over all channels together, on a probe with two or
    %   more shanks among them, has a Main shank (%) column after #: the
    %   shank carrying most of the component, and that shank's share of its
    %   summed squared mixing weights ("2: 97"; "off": the channels off the
    %   probe). A click on its header sorts by shank, the largest share
    %   first within each.
    %
    %   The window stays above the other windows (WindowStyle
    %   "alwaysontop") but is not modal: the app stays usable beside it, so
    %   its plot can be zoomed, panned and paged without hiding the window.
    %   It does not block (no uiwait): OnSave saves. A model whose fit did
    %   not converge (ST.converged false: kept under ICA.KeepUnconverged,
    %   icaFit) is shown as any other, and the line under the table says so.
    %   Cancel or closing it saves nothing. Fit again replaces the model
    %   and clears the ticks, since component numbers do not carry over to a
    %   new fit (a fit that gives the same model, the same key, keeps them);
    %   the ticks are then those of the choice the caller holds for the new
    %   model (ChoiceFcn), none without one.
    %   What Fit again does to the caller's model is FitFcn's: with the
    %   app's (EphysDataset.prepareICA(Refresh=true)) the new model is the
    %   dataset's at once, and a choice saved on the old one is void, even
    %   if the window is then canceled.
    %
    %   Properties (read-only): Fig, Ctl (the controls: Intro, Table,
    %   Summary, Warnings, Problems, WeightsMode, WeightsTitle, WeightAxes,
    %   TimeMode, TimeAxes, SpectrumAxes, Message, Suggest, Clear, FitAgain,
    %   GoToPeak, Spectrum, Cancel, Save), Picker (the
    %   ProbePicker, [] without a probe), Plots (the lines drawn: Weights
    %   (the stem, without a probe), TimeLine, SpectrumLine (filtered with a
    %   Filter), SpectrumUnfiltered (the gray one under it; [] without a
    %   Filter)), Filter (as the option Filter, Order filled in; [] = none), State,
    %   Selected (the component shown, [] = none), Missing (numbers ticked
    %   that the model lacks), How ("none" | "suggested" | "manual"),
    %   Problems, Suggestion (remove, why: what the rules give), ReadMessage
    %   (why the stretch is not shown, "" when it is), TimeSec, WindowSec,
    %   RemovedShare (the share of the fit sample's variance the ticked
    %   components carry), WeightsMode ("weights" | "removed": what the
    %   weights panel shows), SpikeBandShare (the share of the shown
    %   component's power at 300 Hz to min(6 kHz, Fs/2) over the stretch,
    %   unfiltered, 0 to 1; NaN when no spectrum is drawn), TimeMode ("stretch" |
    %   "artifacts": what the time panel shows), ArtifactAverage (the shown
    %   component's average around the artifact onsets, as drawn: a struct
    %   of t (s from the onset), mean and sem (columns), n (the onsets
    %   averaged) and total (the periods given); [] when not drawn),
    %   SpikeLike (the component numbers icaSpikeLike finds to look like a
    %   neuron rather than noise: on few channels, most of their power in the
    %   spike band; empty for a model without the spike band measure),
    %   Warnings (the sentence beside the table when a ticked component is in
    %   SpikeLike; a warning never turns Save off, only Problems does).
    %   The table's Spike band (%) column is the model's measures.spikeBand
    %   (the share of a component's power at 300 Hz to min(6 kHz, Fs / 2) on
    %   the fit sample; NaN for a model fitted before that measure, which Fit
    %   again fills); the cells of the components in SpikeLike are amber.
    %   Settable: OnSave, FitFcn, ChoiceFcn, ReadFcn, Rules, OnChange, OnClose, OnGoTo,
    %   OnSpectrum (its button is there only when it was given at open),
    %   ArtifactsFcn.
    %   Methods, the paths the controls take: tick(K, TF), toggleSelected
    %   (the R key: Remove flipped on the component shown), select(K),
    %   showWeights(MODE), showTime(MODE), goToPeak, openSpectrum, suggest, clear, remove
    %   (the ticked numbers), setStretch(TIME, WINDOW) (setStretch(TIME,
    %   WINDOW, Filter=F) takes filter F too, in one draw), setFilter(F) (as
    %   the option Filter; one that is not is said in the window and the
    %   filter kept), fitAgain, save,
    %   cancel, isOpen; setTaper(TAPER) takes a new distance taper (as the
    %   option Taper) while the window is open, as the app's Distance taper
    %   is changed.
    %
    %   See also EphysDataset.prepareICA, icaProjection, icaSuggest, ProbePicker,
    %   LocalReferenceDialog, EphysPipelineApp.

    properties (SetAccess = private)
        Fig = []                                   % the uifigure
        Ctl = struct()                             % the controls
        Picker = []                                % the ProbePicker drawing the weights ([] without a probe)
        Plots = struct('Weights', [], 'TimeLine', [], 'SpectrumLine', [], 'SpectrumUnfiltered', [])
        Filter = []                                % the time course's filter: Type, Cutoff, Order ([] = none)
        State = []                                 % the ICA state shown (EphysDataset.prepareICA)
        Selected (1,:) double = []                 % the component shown ([] = none)
        Missing (1,:) double = []                  % component numbers ticked that the model lacks
        How (1,1) string = "none"                  % how the ticks came about: "none" | "suggested" | "manual"
        Problems (1,:) string = string.empty(1, 0) % what keeps Save off
        Suggestion = struct('remove', zeros(1, 0), 'why', strings(1, 0))   % what the rules give
        ReadMessage (1,1) string = ""              % why the stretch is not shown ("" = it is)
        TimeSec (1,1) double = 0                   % the middle of the stretch shown (s)
        WindowSec (1,1) double = 2                 % the stretch's length (s)
        WeightsMode (1,1) string = "weights"       % the weights panel: "weights" (the shown component's) | "removed" (variance the ticked ones remove per channel)
        SpikeBandShare (1,1) double = NaN          % the shown component's share of power at 300 Hz to min(6 kHz, Fs/2) (NaN: no spectrum drawn)
        TimeMode (1,1) string = "stretch"          % the time panel: "stretch" (the time course over the stretch) | "artifacts" (the average around artifact onsets)
        ArtifactAverage = []                       % the shown component's average around the onsets, as drawn: t, mean, sem, n, total ([] = not drawn)
        SpikeLike (1,:) double = zeros(1, 0)       % components that look like a neuron rather than noise (icaSpikeLike)
        Warnings (1,:) string = string.empty(1, 0) % what to check before saving (does not turn Save off)
        Taper = []                                 % the reads' distance taper (um, x, y; EphysDataset.icaTaperKey), [] = none
    end

    properties (Dependent)
        RemovedShare                               % the share of the fit sample's variance the ticked components carry (as the taper leaves it)
    end

    properties
        OnSave = []                                % OnSave(REMOVE)
        FitFcn = []                                % ST = FitFcn() | FitFcn(PROGRESSDLG)
        ChoiceFcn = []                             % [REMOVE, SOURCE] = ChoiceFcn(): the choice the caller holds now
        ReadFcn = []                               % X = ReadFcn(SAMPLEOFFSET, NSAMP), as stored
        Rules = []                                 % icaSuggest's rules
        OnChange = []                              % OnChange(): the ticks, the component shown or the model changed, or the window closed
        OnClose = []                               % OnClose(POSITION): the window went, from POSITION
        OnGoTo = []                                % OnGoTo(K): show the recording where component K is largest
        OnSpectrum = []                            % OnSpectrum(CH): the spectrum of recording channel CH, before and after the removal
        ArtifactsFcn = []                          % IV = ArtifactsFcn(): the artifact periods now, [n x 2] seconds
    end

    properties (Access = private)
        ArtCache = []                              % the average around the onsets of every component: key, size, intervals, result
        Ticked (:,1) logical = false(0, 1)         % one per component: Remove ticked
        Sites = []                                 % the probe's connected sites (ProbePicker.sitesOf), for each channel's shank
        Stretch = []                               % the stretch read last: offset, n, first (the read's first sample), X (with the filter's margin)
        Sort = struct('column', "", 'direction', "")   % the table's sort (TableSort)
        SuggestError (1,1) string = ""             % why the rules could not be applied
        Refitted (1,1) string = ""                 % "" | "new" | "same": what Fit again gave
        HeldShown (1,1) logical = false            % the ticks were taken from ChoiceFcn after Fit again
        Changed (1,1) logical = false              % the ticks differ from the choice the window last took (at open, or from ChoiceFcn)
        NumChannels (1,1) double = Inf
        NumSamples (1,1) double = NaN
        Done (1,1) logical = false
        CloseReported (1,1) logical = false        % OnClose was called (once)
    end

    properties (Constant)
        ArtifactPre = 0.05                         % the average around an artifact onset starts this long before it (s)
        ArtifactPost = 0.10                        % and ends this long after it (s)
        MaxArtifacts = 50                          % at most this many onsets are averaged (evenly spread over the list)
    end

    properties (Constant, Access = private)
        Gray = [0.38 0.38 0.38]
        LightGray = [0.72 0.72 0.72]               % the unfiltered spectrum, under the filtered one
        Red = [0.75 0.1 0.1]
        TraceColor = [0.15 0.45 0.80]
        Amber = [0.65 0.38 0.0]                    % the Suggested cells, the spike-band cells and the warning
    end

    methods
        function obj = ICAComponentsDialog(st, opts)
            arguments
                st
                opts.Remove = []
                opts.Source (1,1) string = ""
                opts.Dataset (1,1) string = ""
                opts.Probe = []
                opts.NumChannels (1,1) double = Inf
                opts.NumSamples (1,1) double = NaN
                opts.ReadFcn = []
                opts.Rules = []
                opts.FitFcn = []
                opts.ChoiceFcn = []
                opts.OnSave = []
                opts.OnChange = []
                opts.Time (1,1) double = NaN
                opts.Window (1,1) double = 2
                opts.Position = []
                opts.OnClose = []
                opts.OnGoTo = []
                opts.ArtifactsFcn = []
                opts.OnSpectrum = []
                opts.Parent = []
                opts.Visible (1,1) logical = true
                opts.Message (1,1) string = ""
                opts.Taper = []
                opts.Filter = []
            end
            ICAComponentsDialog.checkState(st);
            obj.Taper = ICAComponentsDialog.usableTaper(opts.Taper);
            obj.NumChannels = opts.NumChannels;
            if ~(obj.NumChannels > 0); obj.NumChannels = Inf; end
            obj.NumSamples = opts.NumSamples;
            obj.ReadFcn = opts.ReadFcn;
            obj.Rules = opts.Rules;
            obj.FitFcn = opts.FitFcn;
            obj.ChoiceFcn = opts.ChoiceFcn;
            obj.OnSave = opts.OnSave;
            obj.OnChange = opts.OnChange;
            obj.OnClose = opts.OnClose;
            obj.OnGoTo = opts.OnGoTo;
            obj.ArtifactsFcn = opts.ArtifactsFcn;
            obj.OnSpectrum = opts.OnSpectrum;
            obj.State = st;
            obj.Sites = ProbePicker.sitesOf(opts.Probe);
            [obj.Filter, why] = ICAComponentsDialog.usableFilter(opts.Filter, obj.fs());
            if why ~= ""
                error('ICAComponentsDialog:BadFilter', '%s', why);
            end
            obj.loadChoice(opts.Remove, opts.Source);
            obj.computeSuggestion();
            obj.computeSpikeLike();
            Fs = obj.fs();
            if isfinite(opts.Window) && opts.Window > 0; obj.WindowSec = opts.Window; end
            if isfinite(opts.Time) && opts.Time >= 0
                obj.TimeSec = opts.Time;                  % the stretch the caller shows
            elseif obj.NumSamples > 0 && isfinite(obj.NumSamples) && Fs > 0
                obj.TimeSec = obj.NumSamples / Fs / 2;   % the middle of the recording
            else
                obj.TimeSec = obj.WindowSec / 2;          % its start
            end
            obj.build(opts);
            obj.refresh();
            obj.drawSelected();
            obj.showMessage(opts.Message);
        end

        function delete(obj)
            obj.reportClose();
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
        end

        function set.OnGoTo(obj, f)
            obj.OnGoTo = f;
            obj.updateGoTo();   % the button follows (nothing yet while the window is being built)
        end

        function v = get.RemovedShare(obj)
            m = obj.measures();
            if isempty(obj.Taper)
                v = sum(m.varShare(obj.Ticked));
                return
            end
            A = double(obj.State.A);   % under the taper each component loses sum(A.^2 .* T.^2) of its sum(A.^2)
            f = reshape(sum(A.^2 .* obj.taperWeights().^2, 1) ./ sum(A.^2, 1), [], 1);
            v = sum(m.varShare(obj.Ticked) .* f(obj.Ticked));
        end

        function tf = isOpen(obj)
            tf = isvalid(obj) && ~obj.Done && ~isempty(obj.Fig) && isvalid(obj.Fig);
        end

        function r = remove(obj)
            %remove  The component numbers ticked, a sorted row vector.
            r = reshape(find(obj.Ticked), 1, []);
        end

        function tick(obj, k, tf)
            %tick  Tick (TF true, the default) or untick components K; unticking a number the model lacks drops it.
            if nargin < 3; tf = true; end
            if obj.Done; return; end
            k = reshape(double(k), 1, []);
            n = obj.numComponents();
            in = k >= 1 & k <= n & k == round(k);
            if ~tf
                obj.Missing = obj.Missing(~ismember(obj.Missing, k));
            elseif any(~in)
                obj.showMessage(obj.rangeText());
            end
            obj.Ticked(k(in)) = logical(tf);
            obj.How = "manual";
            obj.Changed = true;
            obj.refresh();
            obj.notifyChange();
        end

        function toggleSelected(obj)
            %toggleSelected  Flip Remove on the component shown (Selected): the R key. Says so when none is shown.
            if obj.Done; return; end
            if isempty(obj.Selected)
                obj.showMessage("Click a row first: R ticks or unticks Remove on the component shown.");
                return
            end
            k = obj.Selected;
            obj.tick(k, ~obj.Ticked(k));
        end

        function setTaper(obj, tk)
            %setTaper  Take the reads' distance taper TK (as the option Taper: um, x, y; [] = none) and show what it leaves.
            %   The variance removed (RemovedShare, the line under the
            %   table and the removed view of the weights panel) follows;
            %   the ticks, the model and the component shown are kept.
            if obj.Done; return; end
            tk = ICAComponentsDialog.usableTaper(tk);
            if isequal(tk, obj.Taper); return; end
            obj.Taper = tk;
            obj.refresh();
        end

        function select(obj, k)
            %select  Show component K: its weights, its time course and its spectrum.
            if obj.Done; return; end
            n = obj.numComponents();
            if ~(isscalar(k) && isnumeric(k) && k >= 1 && k <= n && k == round(k))
                obj.showMessage(obj.rangeText());
                return
            end
            obj.Selected = double(k);
            obj.showMessage("");
            obj.styleTable();
            obj.drawSelected();
            obj.notifyChange();
        end

        function showWeights(obj, mode)
            %showWeights  Switch the weights panel: "weights" (the shown component's) or "removed" (variance the ticked components remove per channel).
            if obj.Done; return; end
            mode = string(mode);
            if ~(isscalar(mode) && any(mode == ["weights", "removed"]))
                obj.showMessage("The weights panel shows ""weights"" or ""removed"".");
                return
            end
            obj.WeightsMode = mode;
            obj.Ctl.WeightsMode.Value = char(mode);
            obj.drawWeightsPanel();
        end

        function showTime(obj, mode)
            %showTime  Switch the time panel: "stretch" (the time course over the stretch) or "artifacts" (the average around artifact onsets).
            if obj.Done; return; end
            mode = string(mode);
            if ~(isscalar(mode) && any(mode == ["stretch", "artifacts"]))
                obj.showMessage("The time panel shows ""stretch"" or ""artifacts"".");
                return
            end
            obj.TimeMode = mode;
            obj.Ctl.TimeMode.Value = char(mode);
            obj.drawSelected();
        end

        function goToPeak(obj)
            %goToPeak  OnGoTo(Selected): the caller shows the recording where the shown component is largest; its error is shown.
            if obj.Done || isempty(obj.OnGoTo); return; end
            if isempty(obj.Selected)
                obj.showMessage("Click a component in the table first.");
                return
            end
            try
                obj.OnGoTo(obj.Selected);
                obj.showMessage("");
            catch ME
                obj.showMessage("Go to peak: " + string(ME.message));
            end
        end

        function openSpectrum(obj)
            %openSpectrum  Ask the caller (OnSpectrum) for the spectrum of the channel carrying most of the component shown.
            %   With none shown, of the first one ticked, else of the first
            %   channel fitted. An error is shown, never thrown.
            if obj.Done || isempty(obj.OnSpectrum); return; end
            k = [obj.Selected, obj.remove()];
            ch = double(obj.State.channels(1));
            if ~isempty(k)
                [~, i] = max(abs(double(obj.State.A(:, k(1)))));
                ch = double(obj.State.channels(i));
            end
            try
                obj.OnSpectrum(ch);
            catch ME
                obj.showMessage("The spectrum could not be shown: " + string(ME.message));
            end
        end

        function suggest(obj)
            %suggest  Tick what the rules give (Rules, icaSuggest), in place of the ticks there are.
            if obj.Done; return; end
            if isempty(obj.Rules)
                obj.showMessage("No rules were given, so nothing can be suggested.");
                return
            end
            if obj.SuggestError ~= ""
                obj.showMessage(obj.SuggestError);
                return
            end
            obj.Ticked(:) = false;
            obj.Ticked(obj.Suggestion.remove) = true;
            obj.Missing = [];
            obj.How = "suggested";
            obj.Changed = true;
            obj.showMessage("");
            obj.refresh();
            obj.notifyChange();
        end

        function clear(obj)
            %clear  Untick every component (and drop numbers the model lacks).
            if obj.Done; return; end
            obj.Ticked(:) = false;
            obj.Missing = [];
            obj.How = "manual";
            obj.Changed = true;
            obj.showMessage("");
            obj.refresh();
            obj.notifyChange();
        end

        function setStretch(obj, t, w, opts)
            %setStretch  Show the stretch WINDOW seconds long around time T (s); the shown component's plots are drawn again.
            %   setStretch(T, WINDOW, Filter=F) takes filter F too (as
            %   setFilter), drawn once. A bad time, window or filter is said
            %   in the window, and nothing changes.
            arguments
                obj
                t
                w = obj.WindowSec
                opts.Filter
            end
            if obj.Done; return; end
            if ~(isscalar(t) && isnumeric(t) && isfinite(t) && t >= 0 && isscalar(w) && isnumeric(w) && isfinite(w) && w > 0)
                obj.showMessage("The time is 0 s or later, and the window longer than 0 s.");
                return
            end
            f = obj.Filter;
            if isfield(opts, 'Filter')
                [f, why] = ICAComponentsDialog.usableFilter(opts.Filter, obj.fs());
                if why ~= ""
                    obj.showMessage(why);
                    return
                end
            end
            obj.TimeSec = double(t);
            obj.WindowSec = double(w);
            obj.Filter = f;
            obj.showMessage("");
            obj.drawSelected();
        end

        function setFilter(obj, f)
            %setFilter  Draw the time course filtered by F (as the option Filter; [] = none); the shown component's plots are drawn again.
            %   One that is not a filter is said in the window, and the
            %   filter shown kept. The same filter draws nothing again.
            if obj.Done; return; end
            [f, why] = ICAComponentsDialog.usableFilter(f, obj.fs());
            if why ~= ""
                obj.showMessage(why);
                return
            end
            if isequaln(f, obj.Filter); return; end
            obj.Filter = f;
            obj.showMessage("");
            obj.drawSelected();
        end

        function fitAgain(obj)
            %fitAgain  FitFcn's new model in place of the one shown; the ticks are cleared unless it is the same model.
            %   Then the choice the caller holds now (ChoiceFcn) is ticked: a
            %   refit may have stored new suggestions, which every step
            %   removes even if the window is canceled. Ticks changed here
            %   and not saved stay when the model is the same.
            %   The window may be closed or deleted while FitFcn runs (it
            %   draws, so the app stays usable): its progress dialog goes
            %   with it, which stops a fit that watches the dialog
            %   (prepareICAInDialog: as a Cancel, nothing kept), and the
            %   window is then left alone, whatever FitFcn returned or threw.
            if obj.Done || isempty(obj.FitFcn); return; end
            pd = [];
            if obj.Fig.Visible
                pd = uiprogressdlg(obj.Fig, "Title", "Fit again", "Indeterminate", "on", "Cancelable", "on", ...
                    "Message", "Fitting the components again on the recording's evenly spaced fit stretches...");
            end
            closer = onCleanup(@() closeProgress(pd));
            try
                if takesArgument(obj.FitFcn)
                    st = obj.FitFcn(pd);
                else
                    st = obj.FitFcn();
                end
                if isempty(st)
                    error('ICAComponentsDialog:fitAgain:NoModel', 'the fit gave no model (is ICA still enabled?)');
                end
                ICAComponentsDialog.checkState(st);
            catch ME
                if ~isvalid(obj) || ~obj.isOpen()
                    return   % closed or deleted during the fit (its progress dialog with it): nothing to show
                end
                if ~isempty(pd) && isvalid(pd) && pd.CancelRequested
                    obj.showMessage("Fit again was canceled, so the model shown is kept.");
                else
                    obj.showMessage("The fit failed, so the model shown is kept: " + string(ME.message));
                end
                return
            end
            if ~isvalid(obj) || ~obj.isOpen()
                return   % closed or deleted during a fit shown nowhere (a hidden window): the window is gone
            end
            delete(closer);
            same = keyOf(obj.State) ~= "" && keyOf(obj.State) == keyOf(st) && size(obj.State.U, 1) == size(st.U, 1);
            kept = obj.remove();
            obj.State = st;
            obj.Stretch = [];   % read again: the channels fitted may differ
            obj.ArtCache = [];
            obj.computeSuggestion();
            obj.computeSpikeLike();
            obj.Ticked = false(obj.numComponents(), 1);
            if same
                obj.Ticked(kept) = true;
                obj.Refitted = "same";
            else
                obj.Missing = [];
                obj.How = "none";
                obj.Selected = [];
                obj.Changed = obj.Changed || ~isempty(kept);
                obj.Refitted = "new";
            end
            obj.HeldShown = false;
            if ~isempty(obj.ChoiceFcn) && ~(same && obj.Changed)
                [held, source] = obj.ChoiceFcn();
                held = reshape(double(held), 1, []);
                obj.HeldShown = ~isempty(held) && ~(same && isequal(unique(held), sort([kept obj.Missing])));
                obj.loadChoice(held, source);
                obj.Changed = false;   % the window shows what the caller holds
            end
            obj.showMessage("");
            obj.refresh();
            obj.drawSelected();
            obj.notifyChange();
        end

        function save(obj)
            %save  OnSave(remove()) and close; an error from OnSave is shown and the window stays open.
            if obj.Done; return; end
            if ~isempty(obj.Problems)
                obj.showMessage("Fix what is listed in red first.");
                return
            end
            if ~isempty(obj.OnSave)
                try
                    obj.OnSave(obj.remove());
                catch ME
                    obj.showMessage("Not saved: " + string(ME.message));
                    return
                end
            end
            obj.finish();
        end

        function cancel(obj)
            %cancel  Close, saving nothing.
            obj.finish();
        end
    end

    methods (Access = private)
        function build(obj, opts)
            name = "ICA components";
            if opts.Dataset ~= ""; name = name + ": " + opts.Dataset; end
            fig = uifigure("Name", name, "Visible", "off", "Position", [100 100 1280 640], ...
                "WindowStyle", "alwaysontop", "Tag", "ICAComponentsDialog");   % above the app, which stays usable
            parent = opts.Parent;
            pos = opts.Position;
            if isnumeric(pos) && numel(pos) == 4 && all(isfinite(pos)) && all(pos(3:4) > 0)
                fig.Position = double(reshape(pos, 1, 4));   % where the last one was left
            elseif ~isempty(parent) && isvalid(parent)
                p = parent.Position;
                fig.Position(1:2) = p(1:2) + max(0, (p(3:4) - fig.Position(3:4)) / 2);
            end
            fig.Position = fitToScreen(fig.Position);
            fig.CloseRequestFcn = @(~, ~) obj.cancel();
            fig.WindowKeyPressFcn = @(~, e) obj.onKey(e);
            obj.Fig = fig;
            gray = ICAComponentsDialog.Gray;
            red = ICAComponentsDialog.Red;

            g = uigridlayout(fig, [3 1], "RowHeight", {'fit', '1x', 34}, "RowSpacing", 6);
            c = struct();
            c.Intro = uilabel(g, "WordWrap", "on", "Text", ...
                "Each row is one component that ICA found in a sample of the recording, as the steps placed before " + ...
                "ICA in the Denoise order leave it. Tick Remove on " + ...
                "the components that are noise (shared by every channel alike, line noise, artifacts); every step " + ...
                "then takes them out of the recording at ICA's place in that order, and keeps the rest. Click a row to see " + ...
                "the component: how much of it each channel carries, and its time course and spectrum over the " + ...
                "stretch the Artifacts plot shows. The Artifacts plot follows the ticks as you change them " + ...
                "(ICA view: original, ICA removed, or both), and you can zoom, pan and page it while this window " + ...
                "stays in front. Move this window off the plot: it opens where you leave it.");

            % --- the table (left) and the selected component (right)
            m = uigridlayout(g, [1 2], "ColumnWidth", {'1x', '1x'}, "Padding", [0 0 0 0], "ColumnSpacing", 10);
            left = uigridlayout(m, [4 1], "RowHeight", {'1x', 'fit', 'fit', 'fit'}, "Padding", [0 0 0 0], "RowSpacing", 4);
            left.Layout.Column = 1;
            c.Table = uitable(left, "RowName", {}, ...
                "ColumnName", {'Remove', '#', 'Variance (%)', 'Breadth', 'Kurtosis', 'Line ratio', 'CAR corr.', ...
                'Artifact ratio', 'Spike band (%)', 'Suggested'}, ...
                "ColumnWidth", {60, 36, 84, 66, 66, 70, 70, 86, 94, 'auto'}, ...
                "ColumnEditable", [true false false false false false false false false false], ...
                "ColumnSortable", true, ...
                "Tooltip", "One row per component. Tick Remove to take it out of every step's signal " + ...
                "(Script name: ds.ICARemove). Click a row to see it; R ticks or unticks Remove on that row. " + ...
                "Variance: its share of the fit sample's " + ...
                "variance. Breadth: how evenly it spreads over the channels (1: every channel alike). Kurtosis: " + ...
                "how spiky it is (3: like noise). Line ratio: its power at the line frequency over the frequencies " + ...
                "beside it. CAR corr.: its correlation with the average of the channels. Artifact ratio: its " + ...
                "energy in the marked artifact periods over their share of the recording. Spike band: its share of " + ...
                "power at 300 Hz to 6 kHz on the fit sample (NaN for a model fitted before this measure: Fit again " + ...
                "fills it). Suggested: the rules it meets. Main shank (with two or more shanks fitted together): " + ...
                "the shank carrying most of the component, and its share of the squared weights. Click a header " + ...
                "to sort.", ...
                "CellEditCallback", @(~, e) obj.onTableEdit(e), ...
                "CellSelectionCallback", @(~, e) obj.onTableSelect(e), ...
                "DisplayDataChangedFcn", @(src, e) obj.onTableSorted(src, e));
            c.Table.Layout.Row = 1;
            c.Summary = uilabel(left, "Text", "", "WordWrap", "on", "FontColor", gray);
            c.Summary.Layout.Row = 2;
            c.Warnings = uilabel(left, "Text", "", "WordWrap", "on", "FontColor", ICAComponentsDialog.Amber);
            c.Warnings.Layout.Row = 3;
            c.Problems = uilabel(left, "Text", "", "WordWrap", "on", "FontColor", red);
            c.Problems.Layout.Row = 4;

            right = uigridlayout(m, [2 2], "ColumnWidth", {'1x', '1x'}, "RowHeight", {'1x', '1x'}, ...
                "Padding", [0 0 0 0], "ColumnSpacing", 8, "RowSpacing", 8);
            right.Layout.Column = 2;
            wg = uigridlayout(right, [3 1], "RowHeight", {'fit', 'fit', '1x'}, "Padding", [0 0 0 0], "RowSpacing", 2);
            wg.Layout.Row = [1 2];
            wg.Layout.Column = 1;
            c.WeightsMode = uidropdown(wg, "Items", {'Weights of the selected component', ...
                'Variance removed per channel (ticked)'}, "ItemsData", {'weights', 'removed'}, "Value", 'weights', ...
                "ValueChangedFcn", @(src, ~) obj.showWeights(src.Value), ...
                "Tooltip", "What this panel shows. Weights: how much of the component picked in the table each " + ...
                "channel carries. Variance removed: for each channel, how much of its variance on the fit sample " + ...
                "the ticked components take out together, from white (none) to red (all of it). A few red " + ...
                "channels mean the ticked set removes most of those channels' signal.");
            c.WeightsMode.Layout.Row = 1;
            c.WeightsTitle = uilabel(wg, "Text", "", "WordWrap", "on", "FontWeight", "bold");
            c.WeightsTitle.Layout.Row = 2;
            S = obj.Sites;
            if height(S) > 0 && any(ismember(S.channel, obj.State.channels))
                P = ProbePicker(wg);
                P.Axes.Layout.Row = 3;
                P.Enable = "off";   % the probe only shows the weights
                obj.Picker = P;
                c.WeightAxes = P.Axes;
            else
                c.WeightAxes = uiaxes(wg);
                c.WeightAxes.Layout.Row = 3;
            end
            tg = uigridlayout(right, [2 1], "RowHeight", {'fit', '1x'}, "Padding", [0 0 0 0], "RowSpacing", 2);
            tg.Layout.Row = 1;
            tg.Layout.Column = 2;
            c.TimeMode = uidropdown(tg, "Items", {'Time course over the stretch shown', ...
                'Average around artifact onsets'}, "ItemsData", {'stretch', 'artifacts'}, "Value", 'stretch', ...
                "ValueChangedFcn", @(src, ~) obj.showTime(src.Value), ...
                "Tooltip", "What this panel shows. Time course: the component picked in the table over the stretch " + ...
                "of the recording the Artifacts plot shows. Average around artifact onsets: the component's " + ...
                "average from 50 ms before to 100 ms after the start of each artifact period (up to 50 of them, " + ...
                "detected and manual), with its spread as a band. A component that jumps at the onset carries " + ...
                "the artifacts.");
            c.TimeMode.Layout.Row = 1;
            c.TimeAxes = uiaxes(tg);
            c.TimeAxes.Layout.Row = 2;
            c.SpectrumAxes = uiaxes(right);
            c.SpectrumAxes.Layout.Row = 2;
            c.SpectrumAxes.Layout.Column = 2;

            % --- the buttons
            fg = uigridlayout(g, [1 8], "ColumnWidth", {90, 90, 110, 100, 110, '1x', 90, 90}, "RowHeight", {30}, ...
                "Padding", [0 0 0 0]);
            c.Suggest = uibutton(fg, "Text", "Suggest", "ButtonPushedFcn", @(~, ~) obj.suggest(), ...
                "Tooltip", "Tick the components the rules suggest (the Suggested column), in place of the ticks " + ...
                "there are." + newline + "Script name: icaSuggest; the rules are ICA.Suggest_Breadth, " + ...
                "Suggest_CarCorr, Suggest_LineRatio, Suggest_Kurtosis, Suggest_ArtifactRatio");
            c.Suggest.Layout.Column = 1;
            c.Clear = uibutton(fg, "Text", "Clear", "ButtonPushedFcn", @(~, ~) obj.clear(), ...
                "Tooltip", "Untick every component: remove nothing.");
            c.Clear.Layout.Column = 2;
            c.FitAgain = uibutton(fg, "Text", "Fit again", "ButtonPushedFcn", @(~, ~) obj.fitAgain(), ...
                "Visible", matlab.lang.OnOffSwitchState(~isempty(obj.FitFcn)), ...
                "Tooltip", "Fit the components again, from the same evenly spaced stretches of the recording. " + ...
                "With the same settings, channels and recording files this gives the same model, and the ticks " + ...
                "are kept. If the ICA settings, the channels fitted or the recording changed, it gives a new model, " + ...
                "which replaces this one at once (even if you then cancel), and the ticks are cleared: component " + ...
                "numbers do not carry over to a new model. With the components picked automatically (suggestion " + ...
                "rules), the new suggestions are then ticked, and every step removes them until you save " + ...
                "another choice." + newline + "Script name: ds.prepareICA(Refresh=true)");
            c.FitAgain.Layout.Column = 3;
            c.GoToPeak = uibutton(fg, "Text", "Go to peak", "ButtonPushedFcn", @(~, ~) obj.goToPeak(), ...
                "Visible", matlab.lang.OnOffSwitchState(~isempty(obj.OnGoTo)), "Enable", "off", ...
                "Tooltip", "Show, in the Artifacts plot, the stretch of the recording where the selected " + ...
                "component is largest.");
            c.GoToPeak.Layout.Column = 4;
            c.Spectrum = uibutton(fg, "Text", "Spectrum...", "ButtonPushedFcn", @(~, ~) obj.openSpectrum(), ...
                "Visible", matlab.lang.OnOffSwitchState(~isempty(obj.OnSpectrum)), ...
                "Tooltip", "The spectrum and spectrogram of one channel before and after the ticked components are " + ...
                "taken out, over the stretch the Artifacts plot shows and under its Filter. It follows the ticks. " + ...
                "The channel is the one that carries most of the selected component.");
            c.Spectrum.Layout.Column = 5;
            c.Message = uilabel(fg, "Text", "", "WordWrap", "on", "FontColor", red);
            c.Message.Layout.Column = 6;
            c.Cancel = uibutton(fg, "Text", "Cancel", "ButtonPushedFcn", @(~, ~) obj.cancel(), ...
                "Tooltip", "Close, saving nothing.");
            c.Cancel.Layout.Column = 7;
            c.Save = uibutton(fg, "Text", "Save", "ButtonPushedFcn", @(~, ~) obj.save(), ...
                "Tooltip", "Keep the ticked components as this dataset's choice, in its manifest, and close. " + ...
                "Every step then removes them." + newline + ...
                "Script name: ds.ICARemove (ds.ICARemoveSource = ""manual"")");
            c.Save.Layout.Column = 8;
            styleButton([c.Suggest, c.Clear, c.FitAgain, c.GoToPeak, c.Spectrum, c.Cancel]);
            styleButton(c.Save, "confirm");
            obj.Ctl = c;

            % the probe, drawn once the window has its size (ProbePicker writes the channels beside the sites when they fit)
            fig.Visible = matlab.lang.OnOffSwitchState(opts.Visible);
            if opts.Visible; drawnow; end
            if ~isempty(obj.Picker)
                obj.Picker.setProbe(opts.Probe);
            end
        end

        function loadRemove(obj, r)
            %loadRemove  The ticks from R: the model's components ticked, any other number kept in Missing.
            r = reshape(double(r), 1, []);
            n = obj.numComponents();
            ok = r >= 1 & r <= n & r == round(r);
            obj.Ticked = false(n, 1);
            obj.Ticked(r(ok)) = true;
            obj.Missing = unique(r(~ok));
        end

        function loadChoice(obj, r, source)
            %loadChoice  The ticks from R (loadRemove) and how they came about from SOURCE (as the option Source).
            obj.loadRemove(r);
            switch lower(string(source))
                case "suggested"; obj.How = "suggested";
                case "manual";    obj.How = "manual";
                otherwise;        obj.How = "none";
            end
        end

        function computeSuggestion(obj)
            %computeSuggestion  What the rules give for the model shown (icaSuggest).
            obj.Suggestion = struct('remove', zeros(1, 0), 'why', strings(1, 0));
            obj.SuggestError = "";
            n = obj.numComponents();
            if isempty(obj.Rules) || n == 0; return; end
            try
                [r, why] = icaSuggest(obj.State, obj.Rules);
                r = reshape(double(r), 1, []);
                why = reshape(string(why), 1, []);
                if numel(why) ~= numel(r); why = repmat("suggested", 1, numel(r)); end
                ok = r >= 1 & r <= n & r == round(r);
                obj.Suggestion = struct('remove', r(ok), 'why', why(ok));
            catch ME
                obj.SuggestError = "The rules cannot be applied: " + string(ME.message);
            end
        end

        function computeSpikeLike(obj)
            %computeSpikeLike  The components that look like a neuron rather than noise for the model shown (icaSpikeLike); none when it cannot say.
            obj.SpikeLike = zeros(1, 0);
            n = obj.numComponents();
            if n == 0; return; end
            try
                k = reshape(double(icaSpikeLike(obj.State)), 1, []);
                obj.SpikeLike = unique(k(k >= 1 & k <= n & k == round(k)));
            catch
                obj.SpikeLike = zeros(1, 0);   % a state it cannot read: no warning, the table still shows the measure
            end
            obj.SpikeLike = reshape(obj.SpikeLike, 1, []);
        end

        function updateGoTo(obj)
            %updateGoTo  Go to peak: shown when OnGoTo was given, enabled while a component is shown.
            if ~isfield(obj.Ctl, 'GoToPeak') || ~isvalid(obj.Ctl.GoToPeak); return; end
            obj.Ctl.GoToPeak.Visible = matlab.lang.OnOffSwitchState(~isempty(obj.OnGoTo));
            obj.Ctl.GoToPeak.Enable = matlab.lang.OnOffSwitchState(~isempty(obj.Selected));
        end

        function n = numComponents(obj)
            n = size(obj.State.U, 1);
        end

        function Fs = fs(obj)
            Fs = NaN;
            if isfield(obj.State, 'Fs') && isscalar(obj.State.Fs); Fs = double(obj.State.Fs); end
        end

        function t = rangeText(obj)
            n = obj.numComponents();
            if n == 0
                t = "This model has no components.";
            else
                t = sprintf("This model has components 1 to %d.", n);
            end
        end

        function m = measures(obj)
            %measures  The model's measures, a column each; NaN for one the state lacks.
            n = obj.numComponents();
            src = struct();
            if isfield(obj.State, 'measures') && isstruct(obj.State.measures); src = obj.State.measures; end
            m = struct();
            for f = {'varShare', 'breadth', 'kurtosis', 'lineRatio', 'carCorr', 'artifactRatio', 'spikeBand'}
                v = NaN(n, 1);
                if isfield(src, f{1}) && numel(src.(f{1})) == n
                    v = reshape(double(src.(f{1})), [], 1);
                end
                m.(f{1}) = v;
            end
        end

        function s = shankOf(obj)
            %shankOf  Each component's shank, a column (NaN: the channels off the probe); [] for a model not fitted shank by shank.
            s = [];
            st = obj.State;
            n = obj.numComponents();
            if ~(isfield(st, 'groups') && isfield(st, 'group') && numel(st.group) == n && numel(st.groups) > 1)
                return
            end
            g = double(st.groups);
            s = reshape(g(double(st.group)), [], 1);
        end

        function v = mainShankOf(obj)
            %mainShankOf  Each component's main shank and that shank's share of its squared mixing weights, "SHANK: PERCENT".
            %   A categorical column whose order is shank by shank (the
            %   channels off the probe, "off", last), the largest share first
            %   within each, so a sort of the table follows it. [] without
            %   two or more shanks among the channels fitted.
            v = [];
            n = obj.numComponents();
            if n == 0; return; end
            ch = reshape(double(obj.State.channels), [], 1);
            shank = Inf(numel(ch), 1);   % Inf: off the probe
            [on, j] = ismember(ch, obj.Sites.channel);
            shank(on) = obj.Sites.shank(j(on));
            ids = unique(shank);
            if nnz(isfinite(ids)) < 2; return; end
            [~, g] = ismember(shank, ids);
            P = double(obj.State.A) .^ 2;
            total = sum(P, 1);
            share = zeros(numel(ids), n);
            for i = 1:numel(ids)
                share(i, :) = sum(P(g == i, :), 1) ./ total;
            end
            [top, main] = max(share, [], 1);
            names = compose("%g", ids);
            names(isinf(ids)) = "off";
            label = names(main(:)) + ": " + compose("%.0f", 100 * top(:));
            [~, order] = sortrows([main(:), -top(:)]);
            v = categorical(label, unique(label(order), 'stable'), 'Ordinal', true);
        end

        function layoutColumns(obj, extra)
            %layoutColumns  The table's column names, widths and editable flags, with the shank column EXTRA after # ("" = none).
            names = {'Remove', '#', 'Variance (%)', 'Breadth', 'Kurtosis', 'Line ratio', 'CAR corr.', ...
                'Artifact ratio', 'Spike band (%)', 'Suggested'};
            widths = {60, 36, 84, 66, 66, 70, 70, 86, 94, 'auto'};
            if extra ~= ""
                width = 50;
                if extra ~= "Shank"; width = 104; end
                names = [names(1:2), {char(extra)}, names(3:end)];
                widths = [widths(1:2), {width}, widths(3:end)];
            end
            t = obj.Ctl.Table;
            if isequal(t.ColumnName(:).', names); return; end
            t.ColumnName = names;
            t.ColumnWidth = widths;
            t.ColumnEditable = [true false(1, numel(names) - 1)];
        end

        function T = taperWeights(obj)
            %taperWeights  [nFitted x nComp]: the share of each component each channel loses under the reads' taper (all 1 without one).
            st = obj.State;
            ch = reshape(double(st.channels), [], 1);
            n = obj.numComponents();
            T = ones(numel(ch), n);
            tk = obj.Taper;
            if isempty(tk) || n == 0; return; end
            xy = NaN(numel(ch), 2);
            in = ch >= 1 & ch <= numel(tk.x);
            xy(in, :) = [reshape(double(tk.x(ch(in))), [], 1), reshape(double(tk.y(ch(in))), [], 1)];
            [~, ~, ~, T] = icaProjection(st, 1:n, TaperUm=tk.um, Positions=xy);
        end

        function onTableEdit(obj, e)
            if obj.Done || isempty(e.Indices); return; end
            D = obj.Ctl.Table.Data;
            row = e.Indices(1);
            if e.Indices(2) ~= 1 || row > height(D); return; end
            obj.tick(D.Component(row), logical(e.NewData));
        end

        function onKey(obj, e)
            %onKey  The window's keys: R (no modifier) flips Remove on the selected row (toggleSelected).
            if obj.Done; return; end
            if lower(string(e.Key)) == "r" && isempty(e.Modifier)
                obj.toggleSelected();
            end
        end

        function onTableSelect(obj, e)
            if obj.Done || isempty(e.Indices); return; end
            D = obj.Ctl.Table.Data;
            row = e.Indices(1, 1);   % a row of Data, whatever the display's sort
            if row > height(D); return; end
            k = D.Component(row);
            if ~isequal(k, obj.Selected)
                obj.select(k);
            end
        end

        function onTableSorted(obj, src, e)
            %onTableSorted  Remember a header click: the next fill of the table keeps that order (TableSort).
            obj.Sort = TableSort.fromEvent(src, e, obj.Sort);
        end

        function showMessage(obj, t)
            obj.Ctl.Message.Text = string(t);
        end

        function refresh(obj)
            %refresh  The table, the summary, what keeps Save off and the buttons, from the ticks.
            n = obj.numComponents();
            m = obj.measures();
            sug = strings(n, 1);
            sug(obj.Suggestion.remove) = obj.Suggestion.why;
            T = table(obj.Ticked, (1:n).', 100 * m.varShare, m.breadth, m.kurtosis, m.lineRatio, m.carCorr, ...
                m.artifactRatio, 100 * m.spikeBand, sug, 'VariableNames', {'Remove', 'Component', 'Variance', ...
                'Breadth', 'Kurtosis', 'LineRatio', 'CARCorr', 'ArtifactRatio', 'SpikeBand', 'Suggested'});
            shank = obj.shankOf();
            extra = "";
            if ~isempty(shank)   % fitted shank by shank: each component's shank, after its number
                T = addvars(T, shank, 'After', 'Component', 'NewVariableNames', 'Shank');
                extra = "Shank";
            else                 % fitted together: the shank each component sits mostly on
                main = obj.mainShankOf();
                if ~isempty(main)
                    T = addvars(T, main, 'After', 'Component', 'NewVariableNames', 'MainShank');
                    extra = "Main shank (%)";
                end
            end
            obj.layoutColumns(extra);
            obj.Ctl.Table.Data = TableSort.apply(T, obj.Sort);
            obj.styleTable();

            p = strings(1, 0);
            if n == 0
                p(end + 1) = "The fit found no components, so there is nothing to choose. Press Fit again, " + ...
                    "or turn ICA denoising off.";
            end
            if ~isempty(obj.Missing)
                p(end + 1) = sprintf("Component(s) %s are not in this model (it has %d): press Clear or Suggest.", ...
                    strjoin(string(obj.Missing), ", "), n);
            end
            w = obj.SpikeLike(ismember(obj.SpikeLike, find(obj.Ticked)));   % ticked components that look like neurons
            if isempty(w)
                obj.Warnings = strings(1, 0);
                obj.Ctl.Warnings.Text = "";
            else
                obj.Warnings = sprintf("Component(s) %s look like a neuron rather than noise (on few channels, " + ...
                    "with most of their power in the spike band): removing them removes spikes. Check What ICA " + ...
                    "removes on the Artifacts plot before saving.", strjoin(string(w), ", "));
                obj.Ctl.Warnings.Text = obj.Warnings;
            end
            obj.Problems = p;
            if isempty(p)
                obj.Ctl.Problems.Text = "";
            else
                obj.Ctl.Problems.Text = strjoin(p, " ");
            end
            obj.Ctl.Summary.Text = obj.summary();
            obj.Ctl.Save.Enable = matlab.lang.OnOffSwitchState(isempty(p));
            obj.Ctl.Suggest.Enable = matlab.lang.OnOffSwitchState(~isempty(obj.Rules) && n > 0 && obj.SuggestError == "");
            obj.Ctl.Clear.Enable = matlab.lang.OnOffSwitchState(n > 0 || ~isempty(obj.Missing));
            if obj.WeightsMode == "removed"
                obj.drawWeightsPanel();   % the panel follows the ticks
            end
        end

        function styleTable(obj)
            %styleTable  The shown component's row tinted, the Suggested cells and the spike band cells of neuron-like components in amber.
            t = obj.Ctl.Table;
            removeStyle(t);
            D = t.Data;
            if ~istable(D) || height(D) == 0; return; end
            amber = uistyle("FontColor", ICAComponentsDialog.Amber);
            col = @(name) find(strcmp(D.Properties.VariableNames, name), 1);   % a Shank column moves the others
            rows = find(D.Suggested ~= "");
            if ~isempty(rows)
                addStyle(t, amber, "cell", [rows, repmat(col('Suggested'), numel(rows), 1)]);
            end
            rows = find(ismember(D.Component, obj.SpikeLike));
            if ~isempty(rows)
                addStyle(t, amber, "cell", [rows, repmat(col('SpikeBand'), numel(rows), 1)]);
            end
            if ~isempty(obj.Selected)
                r = find(D.Component == obj.Selected, 1);
                if ~isempty(r)
                    addStyle(t, uistyle("BackgroundColor", [0.85 0.92 1.0]), "row", r);
                end
            end
        end

        function t = summary(obj)
            %summary  The line under the table: the model, the ticks and the share of variance they carry, how they came about.
            n = obj.numComponents();
            nCh = numel(obj.State.channels);
            t = string(sprintf("%d component(s) fitted on %d channel(s)", n, nCh));
            shank = obj.shankOf();
            if ~isempty(shank)
                t = t + sprintf(", each of %d shank(s) on its own", numel(unique(shank(~isnan(shank)))));
                if any(isnan(shank)); t = t + " (and the channels off the probe together)"; end
            end
            rk = NaN;
            if isfield(obj.State, 'rank') && isscalar(obj.State.rank); rk = double(obj.State.rank); end
            if isfinite(rk) && rk < nCh
                t = t + sprintf(" (rank %d: the channels hold only %d independent signals)", rk, rk);
            end
            if isfield(obj.State, 'converged') && ~isempty(obj.State.converged) && ~logical(obj.State.converged(1))
                t = t + ", kept though the fit did not converge (a source may be split over two components, " + ...
                    "or two mixed in one: check them before removing any)";
            end
            r = obj.remove();
            t = t + sprintf(". %d ticked to remove, carrying %.1f%% of the fit sample's variance.", ...
                numel(r), 100 * obj.RemovedShare);
            if ~isempty(obj.Taper)
                t = t + sprintf(" Taken out with a %g µm distance taper: in full at a component's peak site, " + ...
                    "less with distance from it.", obj.Taper.um);
            end
            switch obj.How
                case "suggested"; t = t + " Choice: as the rules suggest.";
                case "manual";    t = t + " Choice: set by hand.";
                otherwise;        t = t + " Choice: not reviewed yet.";
            end
            if obj.SuggestError ~= ""
                t = t + " " + obj.SuggestError;
            elseif ~isempty(obj.Rules) && n > 0
                if isempty(obj.Suggestion.remove)
                    t = t + " The rules suggest none.";
                else
                    t = t + " The rules suggest " + strjoin(string(obj.Suggestion.remove), ", ") + ".";
                end
            end
            switch obj.Refitted
                case "new";  t = t + " Fitted again, a new model (the settings, the channels fitted or the " + ...
                        "recording changed): the ticks were cleared, because component numbers do not carry " + ...
                        "over to a new fit; a choice saved on the old model no longer applies, even if you cancel.";
                case "same"
                    t = t + " Fitted again: the same settings, channels and recording give the same model";
                    if obj.HeldShown; t = t + "."; else; t = t + ", so the ticks are kept."; end
            end
            if obj.HeldShown && ~obj.Changed
                t = t + " The components ticked now are the choice the dataset holds for this model: every step " + ...
                    "removes them, even if you cancel.";
            end
            if obj.Changed
                t = t + " Not saved yet: press Save to keep this choice.";
            end
        end

        function drawSelected(obj)
            %drawSelected  The shown component's weights, time course and spectrum.
            c = obj.Ctl;
            k = obj.Selected;
            obj.Plots = struct('Weights', [], 'TimeLine', [], 'SpectrumLine', [], 'SpectrumUnfiltered', []);
            obj.SpikeBandShare = NaN;
            obj.ArtifactAverage = [];
            obj.updateGoTo();
            obj.drawWeightsPanel();
            if isempty(k)
                hint = "Click a component in the table to see it here.";
                obj.noteIn(c.TimeAxes, hint);
                obj.noteIn(c.SpectrumAxes, hint);
                return
            end
            [X, rows] = obj.readStretch();
            if ~isempty(X)
                [s, raw, how] = obj.componentOver(k, X, rows);
            end
            if obj.TimeMode == "artifacts"
                obj.drawArtifacts(k);   % reads its own stretches: shown even when the stretch cannot be read
            elseif isempty(X)
                obj.noteIn(c.TimeAxes, obj.ReadMessage);
            else
                obj.drawTime(k, s, how);
            end
            if isempty(X)
                obj.noteIn(c.SpectrumAxes, obj.ReadMessage);
            else
                obj.drawSpectrum(k, s, raw, how);
            end
        end

        function [s, raw, how] = componentOver(obj, k, X, rows)
            %componentOver  Component K over the stretch: RAW as stored, S filtered by Filter (RAW without one), HOW the filter in words ("" = none).
            %   X is the read with its filter margin (readStretch), ROWS the
            %   stretch's rows of it. The component is (X(:, channels) -
            %   mean) * U(k, :)', filtered over the whole read and then cut
            %   to the stretch, so the filter's edges fall in the margin. A
            %   read too short to filter (12 times the order or less) is
            %   drawn unfiltered.
            st = obj.State;
            y = (X(:, st.channels) - reshape(st.mean, 1, [])) * st.U(k, :).';
            raw = y(rows);
            s = raw;
            how = "";
            f = obj.Filter;
            if isempty(f) || numel(y) <= 12 * f.Order
                return
            end
            y = EphysDataset().filterContinuous(y, Type=f.Type, Cutoff=f.Cutoff, Order=f.Order, Fs=obj.fs());
            s = y(rows);
            how = ICAComponentsDialog.filterText(f);
        end

        function drawWeightsPanel(obj)
            %drawWeightsPanel  The weights panel in its mode: the variance the ticked components remove, or the shown component's weights (a hint when none).
            obj.Plots.Weights = [];
            if obj.WeightsMode == "removed"
                obj.drawRemovedShare();
                return
            end
            k = obj.Selected;
            if ~isempty(k)
                obj.drawWeights(k);
                return
            end
            obj.Ctl.WeightsTitle.Text = "Mixing weights: click a component in the table.";
            obj.paintNone("Click a component in the table to see it here.");
        end

        function paintNone(obj, hint)
            %paintNone  Nothing to show in the weights panel: the probe's sites painted NaN, or HINT in the axes without a probe.
            if ~isempty(obj.Picker)
                if height(obj.Picker.Sites) > 0
                    obj.Picker.paintGroups(NaN(height(obj.Picker.Sites), 3));
                end
            else
                obj.noteIn(obj.Ctl.WeightAxes, hint);
            end
        end

        function drawRemovedShare(obj)
            %drawRemovedShare  The share of each channel's variance the ticked components together remove (fit sample), white 0 to red 100%.
            st = obj.State;
            ch = reshape(double(st.channels), [], 1);
            n = obj.numComponents();
            if ~(isfield(st, 'channelShare') && isnumeric(st.channelShare) ...
                    && isequal(size(st.channelShare), [numel(ch) n]))
                msg = "This model does not hold each channel's share of variance: press Fit again.";
                obj.Ctl.WeightsTitle.Text = msg;
                obj.paintNone(msg);
                return
            end
            T = obj.taperWeights();   % all 1 without a taper
            v = min(max(sum(double(st.channelShare(:, obj.Ticked)) .* T(:, obj.Ticked).^2, 2), 0), 1);   % a fixed scale, so tick sets compare
            nTick = nnz(obj.Ticked);
            if nTick == 0
                obj.Ctl.WeightsTitle.Text = "No component ticked: nothing is removed from any channel.";
            else
                [mx, im] = max(v);
                tapered = "";
                if ~isempty(obj.Taper); tapered = sprintf(", with the %g µm taper", obj.Taper.um); end
                obj.Ctl.WeightsTitle.Text = sprintf("Variance the %d ticked component(s) remove from each channel " + ...
                    "(white 0%%, red 100%%; largest %.0f%% on ch %d; fit sample%s)", nTick, 100 * mx, ch(im), tapered);
            end
            if ~isempty(obj.Picker)
                S = obj.Picker.Sites;
                C = ICAComponentsDialog.weightColors(v, 1);
                siteColor = NaN(height(S), 3);
                [on, j] = ismember(S.channel, ch);
                siteColor(on, :) = C(j(on), :);   % channels not fitted stay unpainted
                obj.Picker.paintGroups(siteColor);
            else
                ax = obj.Ctl.WeightAxes;
                ICAComponentsDialog.resetAxes(ax);
                obj.Plots.Weights = stem(ax, ch, 100 * v, "filled", "Color", ICAComponentsDialog.TraceColor);
                xlabel(ax, "Channel");
                ylabel(ax, "Variance removed (%)");
                ylim(ax, [0 100]);
            end
        end

        function drawWeights(obj, k)
            %drawWeights  Component K's mixing weights: on the probe (a color per site) or by channel.
            st = obj.State;
            w = double(st.A(:, k));
            m = max(abs(w));
            if ~(m > 0); m = 1; end
            shank = obj.shankOf();
            on = "";
            if ~isempty(shank) && isnan(shank(k))
                on = " (the channels off the probe)";
            elseif ~isempty(shank)
                on = sprintf(" (shank %g)", shank(k));
            end
            obj.Ctl.WeightsTitle.Text = sprintf("Component %d%s: mixing weight on each channel " + ...
                "(blue negative, white 0, red positive; largest %.3g)", k, on, m);
            ch = reshape(double(st.channels), [], 1);
            if ~isempty(obj.Picker)
                S = obj.Picker.Sites;
                C = ICAComponentsDialog.weightColors(w, m);
                siteColor = NaN(height(S), 3);
                [on, j] = ismember(S.channel, ch);
                siteColor(on, :) = C(j(on), :);   % channels not fitted stay white
                obj.Picker.paintGroups(siteColor);
            else
                ax = obj.Ctl.WeightAxes;
                ICAComponentsDialog.resetAxes(ax);
                obj.Plots.Weights = stem(ax, ch, w, "filled", "Color", ICAComponentsDialog.TraceColor);
                xlabel(ax, "Channel");
                ylabel(ax, "Mixing weight");
            end
        end

        function drawTime(obj, k, s, how)
            %drawTime  Component K's time course S over the stretch, filtered as HOW says ("" = not).
            Fs = obj.fs();
            t = (obj.Stretch.offset + (0:numel(s) - 1).') / Fs;
            ax = obj.Ctl.TimeAxes;
            ICAComponentsDialog.resetAxes(ax);
            obj.Plots.TimeLine = plot(ax, t, s, "Color", ICAComponentsDialog.TraceColor, "LineWidth", 0.75);
            xlim(ax, [t(1) t(end)]);
            xlabel(ax, "Time (s)");
            ylabel(ax, "Component (a.u.)");
            if how == ""
                title(ax, sprintf("Component %d: time course", k));
            else
                title(ax, sprintf("Component %d: time course, %s", k, how));
            end
        end

        function drawSpectrum(obj, k, s, raw, how)
            %drawSpectrum  Component K's power spectrum over the stretch, and its spike band share.
            %   RAW is the component as stored; S filtered as HOW says (""
            %   = not, S is RAW). Filtered, S's spectrum is drawn over
            %   RAW's (light gray), in RAW's limits; the share is RAW's.
            Fs = obj.fs();
            ax = obj.Ctl.SpectrumAxes;
            obj.SpikeBandShare = NaN;
            try
                [pxx, f] = pwelch(raw, [], [], [], Fs);
                lo = 300;
                hi = min(6000, Fs / 2);
                share = NaN;
                if hi > lo && numel(f) > 2 && f(2) <= lo && f(end) >= hi
                    % the DC bin is left out of the whole: the recording as stored can carry an offset
                    share = bandpower(pxx, f, [lo hi], "psd") / bandpower(pxx, f, [f(2) f(end)], "psd");
                    if ~isfinite(share); share = NaN; end
                end
                keep = f > 0 & pxx > 0;
                ICAComponentsDialog.resetAxes(ax);
                if how == ""
                    obj.Plots.SpectrumLine = plot(ax, f(keep), pxx(keep), "Color", ICAComponentsDialog.TraceColor, ...
                        "LineWidth", 0.75);
                else
                    [pf, ff] = pwelch(s, [], [], [], Fs);
                    keepF = ff > 0 & pf > 0;
                    hold(ax, 'on');
                    obj.Plots.SpectrumUnfiltered = plot(ax, f(keep), pxx(keep), "Color", ICAComponentsDialog.LightGray, ...
                        "LineWidth", 0.75, "DisplayName", "Unfiltered");
                    obj.Plots.SpectrumLine = plot(ax, ff(keepF), pf(keepF), "Color", ICAComponentsDialog.TraceColor, ...
                        "LineWidth", 0.75, "DisplayName", upper(extractBefore(how, 2)) + extractAfter(how, 1));
                    hold(ax, 'off');
                    legend(ax, "Location", "southwest", "Box", "off");
                end
                ax.XScale = "log";
                ax.YScale = "log";
                if how ~= "" && any(keep)
                    ax.YLim = [min(pxx(keep)) / 10, max(pxx(keep)) * 2];   % the unfiltered one's: a steep roll-off falls out of the bottom
                end
                xlabel(ax, "Frequency (Hz)");
                ylabel(ax, "Power (a.u.^2/Hz)");
                unfiltered = "";
                if how ~= ""; unfiltered = "unfiltered "; end
                if isnan(share)
                    title(ax, sprintf("Component %d: power spectrum", k));
                else
                    title(ax, sprintf("Component %d: power spectrum (%.0f%% of its %spower at %g-%g Hz)", ...
                        k, 100 * share, unfiltered, lo, hi));
                end
                obj.SpikeBandShare = share;
            catch ME
                obj.SpikeBandShare = NaN;
                obj.noteIn(ax, "The spectrum cannot be worked out: " + string(ME.message));
            end
        end

        function drawArtifacts(obj, k)
            %drawArtifacts  Component K's average around the artifact onsets, a band of its standard error; a note when there is none to draw.
            ax = obj.Ctl.TimeAxes;
            try
                [R, why] = obj.artifactAverage();
            catch ME
                R = [];
                why = "The average around the artifact onsets cannot be worked out: " + string(ME.message);
            end
            if why ~= ""
                obj.noteIn(ax, why);
                return
            end
            m = R.mean(:, k);
            e = R.sem(:, k);
            tms = 1000 * R.t;
            obj.ArtifactAverage = struct('t', R.t, 'mean', m, 'sem', e, 'n', R.n, 'total', R.total);
            ICAComponentsDialog.resetAxes(ax);
            hold(ax, 'on');
            fill(ax, [tms; flipud(tms)], [m + e; flipud(m - e)], ICAComponentsDialog.TraceColor, ...
                "FaceAlpha", 0.25, "EdgeColor", "none", "PickableParts", "none");
            obj.Plots.TimeLine = plot(ax, tms, m, "Color", ICAComponentsDialog.TraceColor, "LineWidth", 1);
            xline(ax, 0, '--');
            hold(ax, 'off');
            xlim(ax, [tms(1) tms(end)]);
            xlabel(ax, "Time from artifact onset (ms)");
            ylabel(ax, "Component (a.u.)");
            if R.n < R.total
                title(ax, sprintf("Component %d: average around %d of %d artifact onsets", k, R.n, R.total));
            else
                title(ax, sprintf("Component %d: average around %d artifact onset(s)", k, R.n));
            end
        end

        function [R, why] = artifactAverage(obj)
            %artifactAverage  Every component's average and standard error around the onsets of ArtifactsFcn's periods, kept until the model or the list changes; WHY when there is none.
            %   The window ArtifactPre before to ArtifactPost after each onset
            %   is read (ReadFcn; at most MaxArtifacts onsets, evenly spread
            %   over the list; one at the recording's edge is skipped), each
            %   component's signal taken as in drawTime, its mean before the
            %   onset taken off (the recording as stored carries an offset),
            %   and the mean and standard error taken over the onsets.
            R = [];
            why = "";
            noPeriods = "No artifact periods yet: press Detect / Preview on the Artifacts tab, or mark manual periods there.";
            if isempty(obj.ArtifactsFcn)
                why = noPeriods;
                return
            end
            try
                iv = double(obj.ArtifactsFcn());
            catch ME
                why = "Could not get the artifact periods: " + string(ME.message);
                return
            end
            if ~(ismatrix(iv) && size(iv, 2) >= 2)
                iv = zeros(0, 2);
            end
            iv = iv(:, 1:2);
            c = obj.ArtCache;
            if ~isempty(c) && c.key == keyOf(obj.State) && isequal(c.usize, size(obj.State.U)) && isequaln(c.iv, iv)
                R = c.result;
                return
            end
            ok = all(isfinite(iv), 2) & iv(:, 1) <= iv(:, 2);
            onsets = iv(ok, 1);
            total = numel(onsets);
            if total == 0
                why = noPeriods;
                return
            end
            Fs = obj.fs();
            if ~(Fs > 0)
                why = "The model does not give the sampling rate, so no stretch can be read.";
                return
            elseif isempty(obj.ReadFcn)
                why = "No way to read the recording was given.";
                return
            end
            if total > ICAComponentsDialog.MaxArtifacts
                onsets = onsets(unique(round(linspace(1, total, ICAComponentsDialog.MaxArtifacts))));
            end
            st = obj.State;
            nPre = round(ICAComponentsDialog.ArtifactPre * Fs);
            n = round((ICAComponentsDialog.ArtifactPre + ICAComponentsDialog.ArtifactPost) * Fs);
            nComp = obj.numComponents();
            tot = zeros(n, nComp);
            tot2 = zeros(n, nComp);
            used = 0;
            for onset = reshape(onsets, 1, [])
                off = round((onset - ICAComponentsDialog.ArtifactPre) * Fs);
                if off < 0 || (isfinite(obj.NumSamples) && off + n > obj.NumSamples)
                    continue   % too close to the recording's edge
                end
                try
                    X = obj.ReadFcn(off, n);
                catch ME
                    why = "Could not read the recording: " + string(ME.message);
                    return
                end
                [X, msg] = obj.checkRead(X, n);
                if msg ~= ""
                    why = msg;
                    return
                end
                S = (X(:, st.channels) - reshape(st.mean, 1, [])) * st.U.';
                if nPre >= 1
                    S = S - mean(S(1:nPre, :), 1);   % the baseline before the onset
                end
                tot = tot + S;
                tot2 = tot2 + S .^ 2;
                used = used + 1;
            end
            if used == 0
                why = sprintf("No artifact onset has %g ms before it and %g ms after it inside the recording.", ...
                    1000 * ICAComponentsDialog.ArtifactPre, 1000 * ICAComponentsDialog.ArtifactPost);
                return
            end
            mu = tot / used;
            sem = zeros(n, nComp);
            if used > 1
                sem = sqrt(max(tot2 - used * mu .^ 2, 0) / (used - 1)) / sqrt(used);   % std / sqrt(N)
            end
            R = struct('t', ((0:n - 1).' - nPre) / Fs, 'mean', mu, 'sem', sem, 'n', used, 'total', total);
            obj.ArtCache = struct('key', keyOf(st), 'usize', size(st.U), 'iv', iv, 'result', R);
        end

        function notifyChange(obj)
            %notifyChange  OnChange(): the caller draws what the ticks take out; an error it raises is shown, not thrown.
            if isempty(obj.OnChange); return; end
            try
                obj.OnChange();
            catch ME
                if ~obj.Done
                    obj.showMessage("The Artifacts plot could not follow: " + string(ME.message));
                end
            end
        end

        function reportClose(obj)
            %reportClose  OnClose(POSITION), once, while the window is still there to give its position; an error is ignored.
            if obj.CloseReported || isempty(obj.Fig) || ~isvalid(obj.Fig); return; end
            obj.CloseReported = true;
            if isempty(obj.OnClose); return; end
            try
                obj.OnClose(obj.Fig.Position);
            catch
                % the window goes anyway: where it was is only a convenience for the next one
            end
        end

        function [off, n, why] = stretchRange(obj)
            %stretchRange  The stretch asked for, in samples (0-based OFF, N long), or WHY it cannot be read.
            Fs = obj.fs();
            why = "";
            n = round(obj.WindowSec * Fs);
            off = round((obj.TimeSec - obj.WindowSec / 2) * Fs);
            if ~(Fs > 0)
                why = "The model does not give the sampling rate, so no stretch can be read.";
            elseif n < 8
                why = sprintf("A window of %g s holds too few samples: make it longer.", obj.WindowSec);
            elseif off < 0
                why = sprintf("The stretch starts before the recording: pick a time of at least %g s, " + ...
                    "or a shorter window.", obj.WindowSec / 2);
            elseif isfinite(obj.NumSamples) && off + n > obj.NumSamples
                why = sprintf("The stretch (%g to %g s) runs past the end of the recording (%g s): pick an " + ...
                    "earlier time or a shorter window.", off / Fs, (off + n) / Fs, obj.NumSamples / Fs);
            elseif isempty(obj.ReadFcn)
                why = "No way to read the recording was given.";
            end
        end

        function pad = filterMargin(obj)
            %filterMargin  Samples read beyond each end of the stretch for the Filter's edges (0 without one).
            %   As the app's Artifacts plot reads (showArtifactView): 10
            %   periods of the lowest cut-off, at least 50 ms. The same
            %   margin lets the app serve the read from the window its plot
            %   holds.
            pad = 0;
            Fs = obj.fs();
            if isempty(obj.Filter) || ~(Fs > 0); return; end
            pad = round(max(0.05, 10 / min(obj.Filter.Cutoff)) * Fs);
        end

        function [a, z] = readRange(obj, off, n)
            %readRange  The samples [A, Z) read for the stretch OFF, N: with the filter's margin, inside the recording (none after it when its length is not known).
            pad = obj.filterMargin();
            a = max(0, off - pad);
            z = off + n;
            if isfinite(obj.NumSamples)
                z = min(obj.NumSamples, z + pad);
            end
        end

        function [X, rows] = currentStretch(obj)
            %currentStretch  The read kept when it holds the stretch asked for and its margin, and the stretch's ROWS of it; else [] (nothing is read).
            X = [];
            rows = [];
            [off, n, why] = obj.stretchRange();
            S = obj.Stretch;
            if why ~= "" || isempty(S) || S.offset ~= off || S.n ~= n
                return
            end
            [a, z] = obj.readRange(off, n);
            if S.first <= a && S.first + size(S.X, 1) >= z   % a wider margin than asked for serves too
                X = S.X;
                rows = off - S.first + (1:n).';
            end
        end

        function [X, rows] = readStretch(obj)
            %readStretch  The stretch asked for with its filter margin, read once (ReadFcn) and kept; [] with ReadMessage when it cannot be.
            %   ROWS are the stretch's rows of X (all of them without a Filter).
            [X, rows] = obj.currentStretch();
            if ~isempty(X)
                obj.ReadMessage = "";
                return
            end
            obj.Stretch = [];
            [off, n, why] = obj.stretchRange();
            if why ~= ""
                obj.ReadMessage = why;
                return
            end
            [a, z] = obj.readRange(off, n);
            try
                X = obj.ReadFcn(a, z - a);
            catch ME
                X = [];
                obj.ReadMessage = "Could not read the recording: " + string(ME.message);
                return
            end
            [X, msg] = obj.checkRead(X, z - a);
            if msg ~= ""
                obj.ReadMessage = msg;
                return
            end
            obj.Stretch = struct('offset', off, 'n', n, 'first', a, 'X', X);
            rows = off - a + (1:n).';
            obj.ReadMessage = "";
        end

        function [X, msg] = checkRead(obj, X, n)
            %checkRead  A read X is N samples of at least the channels fitted (and NumChannels when given), as double; else [] and MSG says what came.
            msg = "";
            want = obj.NumChannels;
            need = max([0, reshape(double(obj.State.channels), 1, [])]);
            if ~(isnumeric(X) && ismatrix(X) && size(X, 1) == n && size(X, 2) >= need ...
                    && (~isfinite(want) || size(X, 2) == want))
                if ~isfinite(want); want = need; end
                msg = sprintf("The read gave %d x %d (samples x channels), not %d x %d.", ...
                    size(X, 1), size(X, 2), n, want);
                X = [];
                return
            end
            X = double(X);
        end

        function noteIn(~, ax, msg)
            %noteIn  MSG in the middle of axes AX, in place of a plot.
            ICAComponentsDialog.resetAxes(ax);
            ax.XLim = [0 1];
            ax.YLim = [0 1];
            ax.XTick = [];
            ax.YTick = [];
            text(ax, 0.5, 0.5, wrapText(string(msg), 60), "HorizontalAlignment", "center", ...
                "Color", ICAComponentsDialog.Gray, "FontSize", 11, "PickableParts", "none");
        end

        function finish(obj)
            if obj.Done; return; end
            obj.Done = true;
            obj.reportClose();
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
            obj.notifyChange();   % closed: the caller goes back to the dataset's saved choice
        end
    end

    methods (Static, Access = private)
        function tk = usableTaper(tk)
            %usableTaper  TK when it is a taper (a struct of um > 0, x and y); [] otherwise (none).
            if ~(isstruct(tk) && isscalar(tk) && all(isfield(tk, {'um', 'x', 'y'})) ...
                    && isnumeric(tk.um) && isscalar(tk.um) && tk.um > 0)
                tk = [];
            end
        end

        function checkState(st)
            %checkState  ST is an ICA state the window can show: U, A, mean, channels and Fs that agree.
            ok = isstruct(st) && isscalar(st) && all(isfield(st, {'U', 'A', 'mean', 'channels', 'Fs'}));
            if ok
                nG = numel(st.channels);
                ok = size(st.U, 2) == nG && size(st.A, 1) == nG && size(st.A, 2) == size(st.U, 1) ...
                    && numel(st.mean) == nG;
            end
            if ~ok
                error('ICAComponentsDialog:BadState', ['The ICA state is not one EphysDataset.prepareICA gives ' ...
                    '(U, A, mean, channels and Fs, their sizes agreeing).']);
            end
        end

        function C = weightColors(w, m)
            %weightColors  A color per weight W on a diverging map (blue -M, white 0, red +M).
            cmap = blueWhiteRed(256);
            i = round((w(:) / m + 1) / 2 * 255) + 1;
            i = min(max(i, 1), 256);   % a color index only: the weights themselves are not changed
            C = cmap(i, :);
        end

        function [f, why] = usableFilter(f, Fs)
            %usableFilter  F as the window keeps it: [] (none) or a struct of Type, Cutoff (a row, Hz) and Order; WHY ("" = fine) when it is not one.
            %   Its cut-offs must be below half the sample rate FS (when FS
            %   is known), a band-pass's [low high] with low below high.
            why = "";
            if isempty(f)
                f = [];
                return
            end
            bad = "The filter is [] (none) or a struct of Type (""highpass"", ""lowpass"" or ""bandpass""), " + ...
                "Cutoff (Hz, above 0; [low high] for a band-pass) and Order (optional, 4 by default).";
            ok = isstruct(f) && isscalar(f) && all(isfield(f, {'Type', 'Cutoff'})) && isnumeric(f.Cutoff) ...
                && (ischar(f.Type) || isstring(f.Type));
            if ok
                type = string(f.Type);
                c = reshape(double(f.Cutoff), 1, []);
                order = 4;
                if isfield(f, 'Order') && ~isempty(f.Order); order = f.Order; end
                ok = isscalar(type) && any(type == ["highpass", "lowpass", "bandpass"]) && ~isempty(c) ...
                    && all(isfinite(c) & c > 0) && isnumeric(order) && isscalar(order) && order >= 1 ...
                    && order == round(order);
            end
            if ok
                if type == "bandpass"
                    ok = numel(c) == 2 && c(1) < c(2);
                else
                    ok = isscalar(c);
                end
            end
            if ~ok
                f = [];
                why = bad;
                return
            end
            if Fs > 0 && max(c) >= Fs / 2
                f = [];
                why = sprintf("The filter's cut-off (%g Hz) must be below half the sample rate (%g Hz).", max(c), Fs / 2);
                return
            end
            f = struct('Type', type, 'Cutoff', c, 'Order', double(order));
        end

        function s = filterText(f)
            %filterText  Filter F in words: "high-passed at 300 Hz", "low-passed at 300 Hz", "band-passed 1-300 Hz".
            cut = strjoin(compose("%g", f.Cutoff), "-");
            switch f.Type
                case "highpass", s = "high-passed at " + cut + " Hz";
                case "lowpass",  s = "low-passed at " + cut + " Hz";
                otherwise,       s = "band-passed " + cut + " Hz";
            end
        end

        function resetAxes(ax)
            %resetAxes  Axes AX empty, linear and in automatic limits and ticks, with no legend.
            legend(ax, 'off');
            cla(ax);
            title(ax, "");
            xlabel(ax, "");
            ylabel(ax, "");
            ax.XScale = "linear";
            ax.YScale = "linear";
            ax.XLimMode = "auto";
            ax.YLimMode = "auto";
            ax.XTickMode = "auto";
            ax.YTickMode = "auto";
            ax.YTickLabelMode = "auto";
        end
    end
end


function k = keyOf(st)
%keyOf  ST's key as one string ("" when it has none).
k = "";
if isstruct(st) && isfield(st, 'key') && ~isempty(st.key)
    k = string(st.key);
    k = k(1);
end
end


function tf = takesArgument(f)
%takesArgument  True when function F takes an argument (FitFcn(PROGRESSDLG)).
try
    tf = nargin(f) ~= 0;
catch
    tf = false;
end
end


function closeProgress(pd)
if ~isempty(pd) && isvalid(pd); close(pd); end
end


function s = wrapText(s, width)
%wrapText  S broken into lines of about WIDTH characters, at spaces.
words = split(s, " ");
lines = strings(0, 1);
line = "";
for w = reshape(words, 1, [])
    if line == ""
        line = w;
    elseif strlength(line) + 1 + strlength(w) <= width
        line = line + " " + w;
    else
        lines(end + 1, 1) = line; %#ok<AGROW>
        line = w;
    end
end
lines(end + 1, 1) = line;
s = strjoin(lines, newline);
end
