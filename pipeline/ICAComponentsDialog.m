classdef ICAComponentsDialog < handle
    %ICAComponentsDialog  A dataset's ICA components, reviewed and ticked for removal, in a window of its own.
    %   The window lists the components of a dataset's ICA model
    %   (EphysDataset.prepareICA), one row each, with the measures the
    %   suggestion rules read (icaSuggest): the share of the fit sample's
    %   variance, the breadth over the channels, the kurtosis, the line
    %   ratio, the correlation with the channels' average and the artifact
    %   ratio, and the rules a component meets. Tick Remove on the
    %   components to take out of every step's signal; Suggest ticks what
    %   the rules give, Clear unticks all. A header click sorts the table.
    %
    %   Click a row to see the component: its mixing weights (how much of
    %   it each channel carries) on the probe at the true site positions,
    %   colored blue (negative) through white to red (positive), or by
    %   channel without a probe; its time course over a stretch of the
    %   recording as stored, WindowSec long around TimeSec (setStretch: the
    %   app gives the stretch its Artifacts plot shows); its power spectrum
    %   over that stretch. What the ticked components take out of the
    %   channels is drawn by the caller (the app's Artifacts plot), told of
    %   every change through OnChange.
    %
    %     dlg = ICAComponentsDialog(st, Remove=ds.ICARemove, Source=ds.ICARemoveSource, ...
    %         Dataset=ds.Name, Probe=probe, NumChannels=ds.NumChannels, NumSamples=ds.NumSamples, ...
    %         ReadFcn=@(off, n) ds.readWindowUV(off, n, Reference=false), Rules=rules, ...
    %         FitFcn=@() ds.prepareICA(Refresh=true), OnSave=@(remove) keep(remove), ...
    %         OnChange=@() redraw(), Modal=false, Parent=fig);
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
    %                  stored, [NSAMP x NumChannels] microvolts, from the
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
    %     Modal        true makes the window modal (WindowStyle "modal"),
    %                  false (default) leaves the app usable beside it; the
    %                  Modal box in the window changes it (setModal)
    %     OnModalChanged  OnModalChanged(TF): called when the Modal box is
    %                  changed, to remember the choice ([] = none)
    %     Parent       the uifigure to center on ([] = none)
    %     Visible      false builds the window hidden (tests)
    %     Message      a note shown in red beside the buttons at open (""
    %                  = none), e.g. that the dataset's earlier choice was
    %                  voided by a new model
    %
    %   The window does not block (no uiwait), modal or not: OnSave saves.
    %   Cancel or closing it saves nothing. Fit again replaces the model
    %   and clears the ticks, since component numbers do not carry over to a
    %   new fit (a fit that gives the same model, the same key, keeps them).
    %   What Fit again does to the caller's model is FitFcn's: with the
    %   app's (EphysDataset.prepareICA(Refresh=true)) the new model is the
    %   dataset's at once, and a choice saved on the old one is void, even
    %   if the window is then canceled.
    %
    %   Properties (read-only): Fig, Ctl (the controls: Intro, Table,
    %   Summary, Problems, WeightsTitle, WeightAxes, TimeAxes, SpectrumAxes,
    %   Message, Suggest, Clear, FitAgain, Modal, Cancel, Save), Picker (the
    %   ProbePicker, [] without a probe), Plots (the lines drawn: Weights
    %   (the stem, without a probe), TimeLine, SpectrumLine), State,
    %   Selected (the component shown, [] = none), Missing (numbers ticked
    %   that the model lacks), How ("none" | "suggested" | "manual"),
    %   Problems, Suggestion (remove, why: what the rules give), ReadMessage
    %   (why the stretch is not shown, "" when it is), TimeSec, WindowSec,
    %   Modal, RemovedShare (the share of the fit sample's variance the
    %   ticked components carry).
    %   Methods, the paths the controls take: tick(K, TF), select(K),
    %   suggest, clear, remove (the ticked numbers), setStretch(TIME,
    %   WINDOW), setModal(TF), fitAgain, save, cancel, isOpen.
    %
    %   See also EphysDataset.prepareICA, icaProjection, icaSuggest, ProbePicker,
    %   LocalReferenceDialog, EphysPipelineApp.

    properties (SetAccess = private)
        Fig = []                                   % the uifigure
        Ctl = struct()                             % the controls
        Picker = []                                % the ProbePicker drawing the weights ([] without a probe)
        Plots = struct('Weights', [], 'TimeLine', [], 'SpectrumLine', [])
        State = []                                 % the ICA state shown (EphysDataset.prepareICA)
        Selected (1,:) double = []                 % the component shown ([] = none)
        Missing (1,:) double = []                  % component numbers ticked that the model lacks
        How (1,1) string = "none"                  % how the ticks came about: "none" | "suggested" | "manual"
        Problems (1,:) string = string.empty(1, 0) % what keeps Save off
        Suggestion = struct('remove', zeros(1, 0), 'why', strings(1, 0))   % what the rules give
        ReadMessage (1,1) string = ""              % why the stretch is not shown ("" = it is)
        TimeSec (1,1) double = 0                   % the middle of the stretch shown (s)
        WindowSec (1,1) double = 2                 % the stretch's length (s)
        Modal (1,1) logical = false                % the window is modal
    end

    properties (Dependent)
        RemovedShare                               % the share of the fit sample's variance the ticked components carry
    end

    properties
        OnSave = []                                % OnSave(REMOVE)
        FitFcn = []                                % ST = FitFcn() | FitFcn(PROGRESSDLG)
        ReadFcn = []                               % X = ReadFcn(SAMPLEOFFSET, NSAMP), as stored
        Rules = []                                 % icaSuggest's rules
        OnChange = []                              % OnChange(): the ticks, the component shown or the model changed, or the window closed
        OnModalChanged = []                        % OnModalChanged(TF): the Modal box changed
    end

    properties (Access = private)
        Ticked (:,1) logical = false(0, 1)         % one per component: Remove ticked
        Stretch = []                               % the stretch read last: offset, n, X
        Sort = struct('column', "", 'direction', "")   % the table's sort (TableSort)
        SuggestError (1,1) string = ""             % why the rules could not be applied
        Refitted (1,1) string = ""                 % "" | "new" | "same": what Fit again gave
        Changed (1,1) logical = false              % the ticks differ from those the window opened with
        NumChannels (1,1) double = Inf
        NumSamples (1,1) double = NaN
        Done (1,1) logical = false
    end

    properties (Constant, Access = private)
        Gray = [0.38 0.38 0.38]
        Red = [0.75 0.1 0.1]
        TraceColor = [0.15 0.45 0.80]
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
                opts.OnSave = []
                opts.OnChange = []
                opts.Time (1,1) double = NaN
                opts.Window (1,1) double = 2
                opts.Modal (1,1) logical = false
                opts.OnModalChanged = []
                opts.Parent = []
                opts.Visible (1,1) logical = true
                opts.Message (1,1) string = ""
            end
            ICAComponentsDialog.checkState(st);
            obj.NumChannels = opts.NumChannels;
            if ~(obj.NumChannels > 0); obj.NumChannels = Inf; end
            obj.NumSamples = opts.NumSamples;
            obj.ReadFcn = opts.ReadFcn;
            obj.Rules = opts.Rules;
            obj.FitFcn = opts.FitFcn;
            obj.OnSave = opts.OnSave;
            obj.OnChange = opts.OnChange;
            obj.OnModalChanged = opts.OnModalChanged;
            obj.Modal = opts.Modal;
            obj.State = st;
            obj.loadRemove(opts.Remove);
            switch lower(opts.Source)
                case "suggested"; obj.How = "suggested";
                case "manual";    obj.How = "manual";
                otherwise;        obj.How = "none";
            end
            obj.computeSuggestion();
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
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
        end

        function v = get.RemovedShare(obj)
            m = obj.measures();
            v = sum(m.varShare(obj.Ticked));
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

        function select(obj, k)
            %select  Show component K: its weights, its time course and spectrum, and Before / after.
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

        function setStretch(obj, t, w)
            %setStretch  Show the stretch WINDOW seconds long around time T (s); the shown component's plots are drawn again.
            if nargin < 3; w = obj.WindowSec; end
            if obj.Done; return; end
            if ~(isscalar(t) && isnumeric(t) && isfinite(t) && t >= 0 && isscalar(w) && isnumeric(w) && isfinite(w) && w > 0)
                obj.showMessage("The time is 0 s or later, and the window longer than 0 s.");
                return
            end
            obj.TimeSec = double(t);
            obj.WindowSec = double(w);
            obj.showMessage("");
            obj.drawSelected();
        end

        function setModal(obj, tf)
            %setModal  Make the window modal (TF true) or leave the app usable beside it (false).
            if obj.Done; return; end
            obj.Modal = logical(tf);
            obj.Ctl.Modal.Value = obj.Modal;
            if obj.Modal
                obj.Fig.WindowStyle = "modal";
            else
                obj.Fig.WindowStyle = "normal";
            end
        end

        function fitAgain(obj)
            %fitAgain  FitFcn's new model in place of the one shown; the ticks are cleared unless it is the same model.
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
            obj.computeSuggestion();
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
            style = "normal";
            if obj.Modal; style = "modal"; end
            fig = uifigure("Name", name, "Visible", "off", "Position", [100 100 1280 640], ...
                "WindowStyle", style, "Tag", "ICAComponentsDialog");
            parent = opts.Parent;
            if ~isempty(parent) && isvalid(parent)
                p = parent.Position;
                fig.Position(1:2) = p(1:2) + max(0, (p(3:4) - fig.Position(3:4)) / 2);
            end
            fig.Position = fitToScreen(fig.Position);
            fig.CloseRequestFcn = @(~, ~) obj.cancel();
            obj.Fig = fig;
            gray = ICAComponentsDialog.Gray;
            red = ICAComponentsDialog.Red;

            g = uigridlayout(fig, [3 1], "RowHeight", {'fit', '1x', 34}, "RowSpacing", 6);
            c = struct();
            c.Intro = uilabel(g, "WordWrap", "on", "Text", ...
                "Each row is one component that ICA found in a sample of the recording, as stored. Tick Remove on " + ...
                "the components that are noise (shared by every channel alike, line noise, artifacts); every step " + ...
                "then takes them out of the recording before anything else, and keeps the rest. Click a row to see " + ...
                "the component: how much of it each channel carries, and its time course and spectrum over the " + ...
                "stretch the Artifacts plot shows. The Artifacts plot follows the ticks as you change them " + ...
                "(ICA view: original, ICA removed, or both); with Modal off you can use it while this window is open.");

            % --- the table (left) and the selected component (right)
            m = uigridlayout(g, [1 2], "ColumnWidth", {'1x', '1x'}, "Padding", [0 0 0 0], "ColumnSpacing", 10);
            left = uigridlayout(m, [3 1], "RowHeight", {'1x', 'fit', 'fit'}, "Padding", [0 0 0 0], "RowSpacing", 4);
            left.Layout.Column = 1;
            c.Table = uitable(left, "RowName", {}, ...
                "ColumnName", {'Remove', '#', 'Variance (%)', 'Breadth', 'Kurtosis', 'Line ratio', 'CAR corr.', ...
                'Artifact ratio', 'Suggested'}, ...
                "ColumnWidth", {60, 36, 84, 66, 66, 70, 70, 86, 'auto'}, ...
                "ColumnEditable", [true false false false false false false false false], ...
                "ColumnSortable", true, ...
                "Tooltip", "One row per component. Tick Remove to take it out of every step's signal " + ...
                "(Script name: ds.ICARemove). Click a row to see it. Variance: its share of the fit sample's " + ...
                "variance. Breadth: how evenly it spreads over the channels (1: every channel alike). Kurtosis: " + ...
                "how spiky it is (3: like noise). Line ratio: its power at the line frequency over the frequencies " + ...
                "beside it. CAR corr.: its correlation with the average of the channels. Artifact ratio: its " + ...
                "energy in the marked artifact periods over their share of the recording. Suggested: the rules it " + ...
                "meets. Click a header to sort.", ...
                "CellEditCallback", @(~, e) obj.onTableEdit(e), ...
                "CellSelectionCallback", @(~, e) obj.onTableSelect(e), ...
                "DisplayDataChangedFcn", @(src, e) obj.onTableSorted(src, e));
            c.Table.Layout.Row = 1;
            c.Summary = uilabel(left, "Text", "", "WordWrap", "on", "FontColor", gray);
            c.Summary.Layout.Row = 2;
            c.Problems = uilabel(left, "Text", "", "WordWrap", "on", "FontColor", red);
            c.Problems.Layout.Row = 3;

            right = uigridlayout(m, [2 2], "ColumnWidth", {'1x', '1x'}, "RowHeight", {'1x', '1x'}, ...
                "Padding", [0 0 0 0], "ColumnSpacing", 8, "RowSpacing", 8);
            right.Layout.Column = 2;
            wg = uigridlayout(right, [2 1], "RowHeight", {'fit', '1x'}, "Padding", [0 0 0 0], "RowSpacing", 2);
            wg.Layout.Row = [1 2];
            wg.Layout.Column = 1;
            c.WeightsTitle = uilabel(wg, "Text", "", "WordWrap", "on", "FontWeight", "bold");
            c.WeightsTitle.Layout.Row = 1;
            S = ProbePicker.sitesOf(opts.Probe);
            if height(S) > 0 && any(ismember(S.channel, obj.State.channels))
                P = ProbePicker(wg);
                P.Axes.Layout.Row = 2;
                P.Enable = "off";   % the probe only shows the weights
                obj.Picker = P;
                c.WeightAxes = P.Axes;
            else
                c.WeightAxes = uiaxes(wg);
                c.WeightAxes.Layout.Row = 2;
            end
            c.TimeAxes = uiaxes(right);
            c.TimeAxes.Layout.Row = 1;
            c.TimeAxes.Layout.Column = 2;
            c.SpectrumAxes = uiaxes(right);
            c.SpectrumAxes.Layout.Row = 2;
            c.SpectrumAxes.Layout.Column = 2;

            % --- the buttons
            fg = uigridlayout(g, [1 7], "ColumnWidth", {90, 90, 110, '1x', 'fit', 90, 90}, "RowHeight", {30}, ...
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
                "numbers do not carry over to a new model." + newline + "Script name: ds.prepareICA(Refresh=true)");
            c.FitAgain.Layout.Column = 3;
            c.Message = uilabel(fg, "Text", "", "WordWrap", "on", "FontColor", red);
            c.Message.Layout.Column = 4;
            c.Modal = uicheckbox(fg, "Text", "Modal", "Value", obj.Modal, ...
                "ValueChangedFcn", @(src, ~) obj.onModalBox(src.Value), ...
                "Tooltip", "Ticked: the window stays in front and the app cannot be used until it closes. " + ...
                "Unticked: the app stays usable, so you can zoom, pan and page the Artifacts plot (keys and " + ...
                "mouse) while you pick components here. Remembered for next time.");
            c.Modal.Layout.Column = 5;
            c.Cancel = uibutton(fg, "Text", "Cancel", "ButtonPushedFcn", @(~, ~) obj.cancel(), ...
                "Tooltip", "Close, saving nothing.");
            c.Cancel.Layout.Column = 6;
            c.Save = uibutton(fg, "Text", "Save", "ButtonPushedFcn", @(~, ~) obj.save(), ...
                "Tooltip", "Keep the ticked components as this dataset's choice, in its manifest, and close. " + ...
                "Every step then removes them." + newline + ...
                "Script name: ds.ICARemove (ds.ICARemoveSource = ""manual"")");
            c.Save.Layout.Column = 7;
            styleButton([c.Suggest, c.Clear, c.FitAgain, c.Cancel]);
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
            for f = {'varShare', 'breadth', 'kurtosis', 'lineRatio', 'carCorr', 'artifactRatio'}
                v = NaN(n, 1);
                if isfield(src, f{1}) && numel(src.(f{1})) == n
                    v = reshape(double(src.(f{1})), [], 1);
                end
                m.(f{1}) = v;
            end
        end

        function onTableEdit(obj, e)
            if obj.Done || isempty(e.Indices); return; end
            D = obj.Ctl.Table.Data;
            row = e.Indices(1);
            if e.Indices(2) ~= 1 || row > height(D); return; end
            obj.tick(D.Component(row), logical(e.NewData));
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
                m.artifactRatio, sug, 'VariableNames', {'Remove', 'Component', 'Variance', 'Breadth', 'Kurtosis', ...
                'LineRatio', 'CARCorr', 'ArtifactRatio', 'Suggested'});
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
        end

        function styleTable(obj)
            %styleTable  The shown component's row tinted, the Suggested cells in amber.
            t = obj.Ctl.Table;
            removeStyle(t);
            D = t.Data;
            if ~istable(D) || height(D) == 0; return; end
            rows = find(D.Suggested ~= "");
            if ~isempty(rows)
                addStyle(t, uistyle("FontColor", [0.65 0.38 0.0]), "cell", [rows, repmat(9, numel(rows), 1)]);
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
            rk = NaN;
            if isfield(obj.State, 'rank') && isscalar(obj.State.rank); rk = double(obj.State.rank); end
            if isfinite(rk) && rk < nCh
                t = t + sprintf(" (rank %d: the channels hold only %d independent signals)", rk, rk);
            end
            r = obj.remove();
            t = t + sprintf(". %d ticked to remove, carrying %.1f%% of the fit sample's variance.", ...
                numel(r), 100 * obj.RemovedShare);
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
                case "same"; t = t + " Fitted again: the same settings, channels and recording give the same " + ...
                        "model, so the ticks are kept.";
            end
            if obj.Changed
                t = t + " Not saved yet: press Save to keep this choice.";
            end
        end

        function drawSelected(obj)
            %drawSelected  The shown component's weights, time course and spectrum.
            c = obj.Ctl;
            k = obj.Selected;
            obj.Plots = struct('Weights', [], 'TimeLine', [], 'SpectrumLine', []);
            if isempty(k)
                hint = "Click a component in the table to see it here.";
                c.WeightsTitle.Text = "Mixing weights: click a component in the table.";
                if ~isempty(obj.Picker)
                    if height(obj.Picker.Sites) > 0
                        obj.Picker.paintGroups(NaN(height(obj.Picker.Sites), 3));
                    end
                else
                    obj.noteIn(c.WeightAxes, hint);
                end
                obj.noteIn(c.TimeAxes, hint);
                obj.noteIn(c.SpectrumAxes, hint);
                return
            end
            obj.drawWeights(k);
            X = obj.readStretch();
            if isempty(X)
                obj.noteIn(c.TimeAxes, obj.ReadMessage);
                obj.noteIn(c.SpectrumAxes, obj.ReadMessage);
                return
            end
            obj.drawTime(k, X);
        end

        function drawWeights(obj, k)
            %drawWeights  Component K's mixing weights: on the probe (a color per site) or by channel.
            st = obj.State;
            w = double(st.A(:, k));
            m = max(abs(w));
            if ~(m > 0); m = 1; end
            obj.Ctl.WeightsTitle.Text = sprintf("Component %d: mixing weight on each channel " + ...
                "(blue negative, white 0, red positive; largest %.3g)", k, m);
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

        function drawTime(obj, k, X)
            %drawTime  Component K's time course over the stretch X, and its power spectrum.
            st = obj.State;
            Fs = obj.fs();
            s = (X(:, st.channels) - reshape(st.mean, 1, [])) * st.U(k, :).';
            t = (obj.Stretch.offset + (0:size(X, 1) - 1).') / Fs;
            ax = obj.Ctl.TimeAxes;
            ICAComponentsDialog.resetAxes(ax);
            obj.Plots.TimeLine = plot(ax, t, s, "Color", ICAComponentsDialog.TraceColor, "LineWidth", 0.75);
            xlim(ax, [t(1) t(end)]);
            xlabel(ax, "Time (s)");
            ylabel(ax, "Component (a.u.)");
            title(ax, sprintf("Component %d: time course", k));

            ax = obj.Ctl.SpectrumAxes;
            try
                [pxx, f] = pwelch(s, [], [], [], Fs);
                keep = f > 0 & pxx > 0;
                ICAComponentsDialog.resetAxes(ax);
                obj.Plots.SpectrumLine = plot(ax, f(keep), pxx(keep), "Color", ICAComponentsDialog.TraceColor, ...
                    "LineWidth", 0.75);
                ax.XScale = "log";
                ax.YScale = "log";
                xlabel(ax, "Frequency (Hz)");
                ylabel(ax, "Power (a.u.^2/Hz)");
                title(ax, sprintf("Component %d: power spectrum", k));
            catch ME
                obj.noteIn(ax, "The spectrum cannot be worked out: " + string(ME.message));
            end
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

        function onModalBox(obj, tf)
            %onModalBox  The Modal box: the window's modality, remembered through OnModalChanged.
            obj.setModal(tf);
            if isempty(obj.OnModalChanged); return; end
            try
                obj.OnModalChanged(logical(tf));
            catch ME
                obj.showMessage("The Modal choice could not be remembered: " + string(ME.message));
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

        function X = currentStretch(obj)
            %currentStretch  The stretch read last when it is the one asked for, else [] (nothing is read).
            X = [];
            [off, n, why] = obj.stretchRange();
            if why == "" && ~isempty(obj.Stretch) && obj.Stretch.offset == off && obj.Stretch.n == n
                X = obj.Stretch.X;
            end
        end

        function X = readStretch(obj)
            %readStretch  The stretch asked for, read once (ReadFcn) and kept; [] with ReadMessage when it cannot be.
            X = obj.currentStretch();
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
            try
                X = obj.ReadFcn(off, n);
            catch ME
                X = [];
                obj.ReadMessage = "Could not read the recording: " + string(ME.message);
                return
            end
            want = obj.NumChannels;
            need = max([0, reshape(double(obj.State.channels), 1, [])]);
            if ~(isnumeric(X) && ismatrix(X) && size(X, 1) == n && size(X, 2) >= need ...
                    && (~isfinite(want) || size(X, 2) == want))
                if ~isfinite(want); want = need; end
                obj.ReadMessage = sprintf("The read gave %d x %d (samples x channels), not %d x %d.", ...
                    size(X, 1), size(X, 2), n, want);
                X = [];
                return
            end
            X = double(X);
            obj.Stretch = struct('offset', off, 'n', n, 'X', X);
            obj.ReadMessage = "";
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
            if ~isempty(obj.Fig) && isvalid(obj.Fig); delete(obj.Fig); end
            obj.notifyChange();   % closed: the caller goes back to the dataset's saved choice
        end
    end

    methods (Static, Access = private)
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

        function resetAxes(ax)
            %resetAxes  Axes AX empty, linear and in automatic limits and ticks.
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
