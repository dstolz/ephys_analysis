classdef ManifestViewerApp < handle
%ManifestViewerApp  Read-only viewer for a dataset's <Name>_manifest.json.
%   ManifestViewerApp(SRC) opens a window showing one dataset manifest
%   (schema in documentation/file-formats.md, "Dataset manifest"). SRC is an
%   EphysDataset, a manifest .json file, or a recording folder that holds a
%   *_manifest.json (the newest one when there are several). With no
%   argument a file dialog asks for the file.
%
%   ManifestViewerApp(SRC, DefaultProbeFile=F) names the probe a dataset
%   without one of its own is used with (the pipeline config's
%   Probe.DefaultProbeFile, as EphysPipeline.probeFor): the Summary names
%   it and the probe plot draws it.
%
%   Tabs:
%     Summary           every field by section, with a live check of each
%                       path it names (still on disk? and was it when the
%                       file was written?), probe vs recording channel
%                       counts, excluded and reference-excluded channels and
%                       artifact periods out of range, the trial pairing
%                       status, when the behavior session started
%                       relative to the recording, and how each output was
%                       made (Processing: per record its file, run, the
%                       common reference applied, a sort referenced twice,
%                       and every option it was made with)
%     Variables         the dataset's variables as they are now (label,
%                       name, value, units, description, when made and
%                       last changed) and when each was created,
%                       updated, renamed or removed, and by whom (only
%                       the latest values are kept). Read-only: the apps' Variables...
%                       dialogs and writeManifestVariables change them
%     Flow chart        how the outputs were made, as a flow chart with four
%                       levels of detail, from the major steps to each
%                       parameter's value, from top to bottom or from left
%                       to right (PipelineDiagram.manifest). Drawn when the
%                       tab is first shown. Save as HTML... and
%                       Open in Browser write it out, its levels included;
%                       V.saveFlowChart(FILE) does so without a dialog.
%     Timeline & probe  the recording span with its manual artifact periods
%                       (and the behavior start), and the probe geometry
%                       with the excluded and reference-excluded channels
%                       marked, each site numbered with its recording
%                       channel (sites of channels disabled at acquisition
%                       left out: EphysDataset.probeOnChannels)
%     Tree              the decoded JSON as an expandable tree
%     JSON              the file's text
%
%   Reload re-reads the file. Rewrite (only when opened from an
%   EphysDataset) asks, then calls ds.writeManifest() and reloads;
%   V.rewrite() does the same without asking. The viewer never edits the
%   manifest itself.
%
%   The lab database's lamp is at the right end of the status bar, and the
%   Help menu has Lab Database..., Lab Database Help, Help: the lamp and
%   Help: the Database window (LabBridge), as in the apps.
%
%   V = ManifestViewerApp(SRC) returns the viewer; V.load(SRC) shows another
%   manifest in the same window. ManifestViewerApp.summaryRows(M) returns the
%   Summary table of a decoded manifest (Section, Field, Value, Check,
%   Level; Level is "", "ok", "warn" or "missing"), and takes
%   DefaultProbeFile= too.
%
%   See also EphysDataset.writeManifest, EphysDataset.applyManifest,
%   EphysPipelineApp.onViewManifest, PipelineDiagram.manifest.

    properties (SetAccess = private)
        File string = ""                 % manifest shown ("" before one is loaded)
        Manifest = []                    % decoded JSON ([] when it did not parse)
        Dataset = EphysDataset.empty     % source dataset, when opened from one
        DefaultProbeFile string = ""     % probe used by a dataset without its own ("" = none)
        Rows table = table()             % the Summary table (summaryRows)
        FlowLevel string = "outputs"     % the Flow chart's level of detail, as last picked
        FlowDirection string = "vertical"  % and its direction ("vertical" or "horizontal")
    end

    properties (Hidden)
        Fig
        PathField
        OpenButton
        ReloadButton
        FolderButton
        RewriteButton
        Tabs
        SummaryTable
        FlowTab
        FlowHTML
        FlowSaveButton
        FlowOpenButton
        FlowHideCheckBox
        FlowSummaryLabel
        FlowStale logical = true         % the chart does not show obj.Manifest yet
        VariablesTab
        VariablesTable                   % the variables now: Label, Name, Value, Units, Description, Created, Updated
        VariableHistoryTable             % every change: Time, Change, Variable, What changed, User (never a value)
        VariablesNote                    % "3 variables, 7 changes" (or why there are none)
        DatabaseTab
        DbStateLabel                     % the session (its file) and what the database was last asked
        DbStepsTable                     % Step, Event, Written, Here, In the database
        DbFilesTable                     % File, Size, SHA-256, Here, In the database, Verified
        DbOutboxTable                    % State, Captured, What, Note: the dataset's records in the outbox
        DbCheckButton
        DbLineageButton
        DbFileIds string = strings(0, 1) % the artifact id of each Files row
        TimeAxes
        ProbeAxes
        Tree
        JsonArea
        StatusLabel
        HelpMenu                         % Help: the lab database's window and its three Help pages
    end

    methods
        function obj = ManifestViewerApp(src, opts)
            arguments
                src = []
                opts.DefaultProbeFile (1,1) string = ""
            end
            obj.DefaultProbeFile = opts.DefaultProbeFile;
            obj.build();
            if isempty(src)
                obj.onOpen();
            else
                obj.load(src);
            end
            if nargout == 0
                clear obj
            end
        end

        function load(obj, src)
            %load  Show the manifest of an EphysDataset, a .json file or a folder.
            note = "";
            ds = EphysDataset.empty;
            if isa(src, 'EphysDataset')
                ds = src(1);
                file = string(ds.manifestFile());
                if ~isfile(file)
                    error('ManifestViewerApp:NotFound', ...
                        'Dataset %s has no manifest yet (%s). ds.writeManifest() writes one.', ds.Name, file);
                end
            else
                [file, note] = ManifestViewerApp.resolveFile(string(src));
            end
            obj.Dataset = ds;
            obj.File = file;
            obj.show(note);
        end

        function reload(obj)
            %reload  Re-read the manifest from disk.
            if obj.File ~= ""
                obj.show("");
            end
        end

        function tf = rewrite(obj)
            %rewrite  Write the manifest again from obj.Dataset (writeManifest) and reload.
            %   TF is false when there is no dataset or nothing was written:
            %   writeManifest keeps a manifest it cannot read (not JSON, an
            %   unknown schema) and writes none without the dataset's folder.
            %   The status line then says why.
            tf = false;
            if isempty(obj.Dataset); return; end
            lastwarn("");
            tf = obj.Dataset.writeManifest();
            why = string(lastwarn());
            obj.reload();
            if ~tf
                if why == ""; why = "its folder is not there: " + obj.Dataset.Folder; end
                obj.StatusLabel.Text = "Not rewritten: " + why;
                obj.StatusLabel.FontColor = [0.8 0 0];
            end
        end

        function saveFlowChart(obj, file)
            %saveFlowChart  Write the Flow chart as a standalone .html file, its levels included.
            writelines(obj.flowHTML(), file, 'Encoding', 'UTF-8');
        end

        function delete(obj)
            if ~isempty(obj.Fig) && isvalid(obj.Fig)
                delete(obj.Fig);
            end
        end

        function ok = checkDatabase(obj)
            %checkDatabase  Ask the lab database about the Steps and the Files (OK false when it does not answer).
            ok = false;
            b = LabBridge.connect(MaxWait=2);
            if isempty(b)
                obj.DbStateLabel.Text = char(LabBridge.statusMessage());
                return
            end
            try
                S = obj.DbStepsTable.Data;
                for k = 1:size(S, 1)
                    E = b.eventRows(struct('EventId', string(S{k, 2})));
                    if height(E) > 0
                        S{k, 5} = 'in the database';
                    else
                        S{k, 5} = 'not in the database';
                    end
                end
                obj.DbStepsTable.Data = S;
                F = obj.DbFilesTable.Data;
                for k = 1:size(F, 1)
                    id = obj.DbFileIds(k);
                    if id == ""; F{k, 4} = 'no id'; continue; end
                    A = b.artifacts(struct('ArtifactId', id));
                    if height(A) == 0
                        F{k, 4} = 'not registered';
                        continue
                    end
                    D = b.dispositions(id);
                    if height(D) > 0
                        F{k, 4} = char(string(D.disposition(1)));   % the latest
                    else
                        F{k, 4} = 'present';
                    end
                    V = b.verifications(id);
                    if height(V) > 0
                        F{k, 5} = char(string(V.status(1)) + " " + string(V.verified_at(1)));
                    else
                        F{k, 5} = 'never verified';
                    end
                end
                obj.DbFilesTable.Data = F;
                ok = true;
            catch ME
                obj.DbStateLabel.Text = char("The lab database could not be read: " + string(ME.message));
            end
        end

        function txt = showLineage(obj)
            %showLineage  What the selected file was made from (the database's lineage, "up"), in a window.
            txt = "";
            sel = obj.DbFilesTable.Selection;
            if isempty(sel) || sel(1) > numel(obj.DbFileIds) || obj.DbFileIds(sel(1)) == ""
                obj.setStatus("Select a file with an id in the Database tab first.");
                return
            end
            b = LabBridge.connect(MaxWait=2);
            if isempty(b)
                obj.setStatus(LabBridge.statusMessage());
                return
            end
            id = obj.DbFileIds(sel(1));
            L = b.lineage(id, "up");
            lines = "Lineage of " + string(obj.DbFilesTable.Data{sel(1), 1}) + " (artifact " + id + ")";
            for k = 1:height(L)
                A = b.artifacts(struct('ArtifactId', string(L.artifact_id(k))));
                E = b.eventRows(struct('EventId', string(L.event_id(k))));
                where = string(L.artifact_id(k));
                if height(A) > 0; where = string(A.relative_path(1)); end
                kind = "";
                if height(E) > 0; kind = string(E.event_type(1)); end
                lines(end + 1, 1) = sprintf('%s%s  made by %s event %s', repmat('  ', 1, L.depth(k)), where, ...
                    kind, string(L.event_id(k))); %#ok<AGROW>
            end
            txt = strjoin(lines, newline);
            AppDialog.showText("Lineage", lines, Parent=obj.Fig);
        end
    end

    methods (Static)
        function t = hereText(id)
            %hereText  Where record ID stands in this computer's outbox, in words.
            t = "";
            if ~LabCapture.enabled(); return; end
            switch labclient.Outbox.stateOf(id, Tool=LabBridge.Tool)
                case "done";               t = "sent";
                case {"pending", "claimed"}; t = "to send";
                case "held";               t = "held: " + labclient.Outbox.note(id, "held", Tool=LabBridge.Tool).reason;
                case "failed";             t = "failed: " + labclient.Outbox.note(id, "failed", Tool=LabBridge.Tool).reason;
                case "discarded";          t = "discarded";
                otherwise;                 t = "not recorded here";
            end
        end

        function T = summaryRows(m, opts)
            %summaryRows  The Summary table of a decoded manifest struct.
            arguments
                m
                opts.DefaultProbeFile (1,1) string = ""
            end
            T = manifestSummary(m, opts.DefaultProbeFile);
        end

        function [file, note] = resolveFile(src)
            %resolveFile  The manifest file for a .json path or a folder.
            note = "";
            if isfolder(src)
                d = dir(fullfile(src, '*_manifest.json'));
                if isempty(d)
                    error('ManifestViewerApp:NotFound', 'No *_manifest.json in %s.', src);
                end
                [~, i] = max([d.datenum]);
                file = string(fullfile(d(i).folder, d(i).name));
                if numel(d) > 1
                    note = sprintf('%d manifests in the folder; showing the newest.', numel(d));
                end
            elseif isfile(src)
                file = src;
            else
                error('ManifestViewerApp:NotFound', 'No such file or folder: %s', src);
            end
        end
    end

    methods (Access = private)
        function build(obj)
            obj.Fig = uifigure('Name', 'Manifest viewer', 'Position', [120 120 980 680], ...
                'CloseRequestFcn', @(~,~) delete(obj));
            g = uigridlayout(obj.Fig, [3 1]);
            g.RowHeight = {32, '1x', 'fit'};
            g.Padding = [10 10 10 10];

            top = uigridlayout(g, [1 6]);
            top.ColumnWidth = {'fit', '1x', 'fit', 'fit', 'fit', 'fit'};
            top.Padding = [0 0 0 0];
            uilabel(top, 'Text', 'Manifest:');
            obj.PathField = uieditfield(top, 'text', 'Editable', 'off');
            obj.OpenButton = uibutton(top, 'Text', 'Open...', ...
                'Tooltip', 'Show another manifest (.json).', ...
                'ButtonPushedFcn', @(~,~) obj.onOpen());
            obj.ReloadButton = uibutton(top, 'Text', 'Reload', 'Enable', 'off', ...
                'Tooltip', 'Read the file again.', ...
                'ButtonPushedFcn', @(~,~) obj.reload());
            obj.FolderButton = uibutton(top, 'Text', 'Open folder', 'Enable', 'off', ...
                'Tooltip', 'Open the folder that holds the manifest.', ...
                'ButtonPushedFcn', @(~,~) obj.onOpenFolder());
            obj.RewriteButton = uibutton(top, 'Text', 'Rewrite', 'Enable', 'off', ...
                'Tooltip', 'Write the manifest again from the dataset''s current state (ds.writeManifest), then reload.', ...
                'ButtonPushedFcn', @(~,~) obj.onRewrite());
            styleButton([obj.OpenButton, obj.FolderButton, obj.RewriteButton]);
            styleButton(obj.ReloadButton, 'primary');

            obj.Tabs = uitabgroup(g, 'SelectionChangedFcn', @(~,~) obj.refreshFlowChart());

            t = uitab(obj.Tabs, 'Title', 'Summary');
            tg = uigridlayout(t, [1 1]);
            obj.SummaryTable = uitable(tg, 'ColumnName', {'Section', 'Field', 'Value', 'Check'}, ...
                'ColumnWidth', {110, 150, '2x', '1x'}, 'RowName', {}, ...
                'ColumnSortable', false);

            obj.VariablesTab = uitab(obj.Tabs, 'Title', 'Variables');
            tg = uigridlayout(obj.VariablesTab, [4 1]);
            tg.RowHeight = {'fit', '1x', 'fit', '2x'};
            obj.VariablesNote = uilabel(tg, 'Text', '', 'WordWrap', 'on', 'FontColor', [0.3 0.3 0.3]);
            obj.VariablesTable = uitable(tg, 'RowName', {}, 'ColumnSortable', true, ...
                'ColumnName', {'Label', 'Name', 'Value', 'Units', 'Description', 'Created', 'Updated'}, ...
                'ColumnWidth', {140, 120, 110, 60, '1x', 130, 130});
            uilabel(tg, 'Text', 'History: when each variable was created, updated, renamed or removed (oldest first). Only the latest values are kept.', ...
                'FontWeight', 'bold', 'WordWrap', 'on');
            obj.VariableHistoryTable = uitable(tg, 'RowName', {}, 'ColumnSortable', true, ...
                'ColumnName', {'Time', 'Change', 'Variable', 'What changed', 'User'}, ...
                'ColumnWidth', {140, 80, 200, '1x', 100});

            obj.DatabaseTab = uitab(obj.Tabs, 'Title', 'Database');
            tg = uigridlayout(obj.DatabaseTab, [6 1]);
            tg.RowHeight = {'fit', 30, '1x', 'fit', '1x', '0.7x'};
            obj.DbStateLabel = uilabel(tg, 'Text', '', 'WordWrap', 'on');
            bar = uigridlayout(tg, [1 3]);
            bar.ColumnWidth = {'fit', 'fit', '1x'};
            bar.Padding = [0 0 0 0];
            obj.DbCheckButton = uibutton(bar, 'Text', 'Check the database', ...
                'Tooltip', 'Ask the lab database what it has of these records and files (2 s at most).', ...
                'ButtonPushedFcn', @(~,~) obj.checkDatabase());
            obj.DbLineageButton = uibutton(bar, 'Text', 'Lineage of the file...', ...
                'Tooltip', 'What the selected file was made from, as the database records it.', ...
                'ButtonPushedFcn', @(~,~) obj.showLineage());
            styleButton([obj.DbCheckButton, obj.DbLineageButton]);
            obj.DbStepsTable = uitable(tg, 'RowName', {}, 'ColumnName', ...
                {'Step', 'Event', 'Written', 'Here', 'In the database'}, ...
                'ColumnWidth', {90, 250, 170, 140, '1x'});
            uilabel(tg, 'Text', 'Files the steps wrote (the processing records'' outputs):', 'FontWeight', 'bold');
            obj.DbFilesTable = uitable(tg, 'RowName', {}, 'SelectionType', 'row', 'Multiselect', 'off', ...
                'ColumnName', {'File', 'Size', 'SHA-256', 'In the database', 'Verified'}, ...
                'ColumnWidth', {'2x', 90, 130, 150, '1x'});
            obj.DbOutboxTable = uitable(tg, 'RowName', {}, 'ColumnName', {'State', 'Captured', 'What', 'Note'}, ...
                'ColumnWidth', {80, 170, 140, '1x'});

            obj.FlowTab = uitab(obj.Tabs, 'Title', 'Flow chart');
            tg = uigridlayout(obj.FlowTab, [2 1]);
            tg.RowHeight = {30, '1x'};
            bar = uigridlayout(tg, [1 4]);
            bar.ColumnWidth = {'fit', 'fit', 'fit', '1x'};
            bar.Padding = [0 0 0 0];
            obj.FlowSaveButton = uibutton(bar, 'Text', 'Save as HTML...', 'Enable', 'off', ...
                'Tooltip', 'Write the chart as a standalone .html file, with its levels of detail (opens in any browser, prints to PDF).', ...
                'ButtonPushedFcn', @(~,~) obj.onSaveFlowChart());
            obj.FlowOpenButton = uibutton(bar, 'Text', 'Open in Browser', 'Enable', 'off', ...
                'Tooltip', 'Open the chart in your default web browser.', ...
                'ButtonPushedFcn', @(~,~) obj.onOpenFlowChart());
            styleButton([obj.FlowSaveButton, obj.FlowOpenButton]);
            obj.FlowHideCheckBox = uicheckbox(bar, 'Text', 'Hide steps not run', 'Value', false, ...
                'Tooltip', 'Leave out the steps that have not run and the arrows that were not read.', ...
                'ValueChangedFcn', @(~,~) obj.onFlowHideChanged());
            obj.FlowSummaryLabel = uilabel(bar, 'Text', '', 'FontColor', [0.4 0.4 0.4]);
            obj.FlowHTML = uihtml(tg, 'HTMLEventReceivedFcn', @(~, evt) obj.onFlowEvent(evt));

            t = uitab(obj.Tabs, 'Title', 'Timeline & probe');
            tg = uigridlayout(t, [2 1]);
            tg.RowHeight = {170, '1x'};
            obj.TimeAxes = uiaxes(tg);
            obj.ProbeAxes = uiaxes(tg);

            t = uitab(obj.Tabs, 'Title', 'Tree');
            tg = uigridlayout(t, [1 1]);
            obj.Tree = uitree(tg);

            t = uitab(obj.Tabs, 'Title', 'JSON');
            tg = uigridlayout(t, [1 1]);
            obj.JsonArea = uitextarea(tg, 'Editable', 'off', 'FontName', 'Courier New');

            bar = uigridlayout(g, [1 2]);
            bar.ColumnWidth = {'1x', 190};
            bar.RowHeight = {'fit'};
            bar.Padding = [0 0 0 0];
            obj.StatusLabel = uilabel(bar, 'Text', 'Open a manifest to view it.', 'WordWrap', 'on');
            LabBridge.lamp(bar, Row=1, Column=2, Parent=obj.Fig);   % the lab database's state; a click opens its window

            % the Help menu: the lab database's entries, worded and ordered as in the apps (the viewer has no File menu)
            fig = obj.Fig;
            obj.HelpMenu = uimenu(fig, 'Text', 'Help');
            uimenu(obj.HelpMenu, 'Text', 'Lab Database...', ...
                'Tooltip', 'Set up the lab database on this computer and see what waits to be sent.', ...
                'MenuSelectedFcn', @(~,~) LabBridge.openWindow(Parent=fig));
            uimenu(obj.HelpMenu, 'Text', 'Lab Database Help', 'Separator', 'on', ...
                'Tooltip', 'What the lab database records, when it is sent and what needs you.', ...
                'MenuSelectedFcn', @(~,~) LabBridge.openHelp("page", Parent=fig));
            uimenu(obj.HelpMenu, 'Text', 'Help: the lamp', ...
                'Tooltip', 'What the lamp at the bottom right says.', ...
                'MenuSelectedFcn', @(~,~) LabBridge.openHelp("lamp", Parent=fig));
            uimenu(obj.HelpMenu, 'Text', 'Help: the Database window', ...
                'Tooltip', 'The window Help > Lab Database... opens.', ...
                'MenuSelectedFcn', @(~,~) LabBridge.openHelp("database_window", Parent=fig));
        end

        function show(obj, note)
            %show  Read obj.File and fill every tab.
            txt = "";
            m = [];
            err = "";
            try
                txt = string(fileread(obj.File));
            catch ME
                err = "Cannot read the file: " + ME.message;
            end
            if err == ""
                try
                    m = jsondecode(txt);
                catch ME
                    err = "Cannot parse the JSON: " + ME.message;
                end
            end
            if err == "" && ~(isstruct(m) && isscalar(m))
                err = "The file does not hold a JSON object.";
                m = [];
            end
            obj.Manifest = m;

            [~, nm, ext] = fileparts(obj.File);
            obj.Fig.Name = "Manifest - " + nm + ext;
            obj.PathField.Value = obj.File;
            obj.JsonArea.Value = splitlines(txt);
            obj.ReloadButton.Enable = 'on';
            obj.FolderButton.Enable = 'on';
            obj.RewriteButton.Enable = matlab.lang.OnOffSwitchState(~isempty(obj.Dataset));
            obj.FlowSaveButton.Enable = matlab.lang.OnOffSwitchState(~isempty(m));
            obj.FlowOpenButton.Enable = matlab.lang.OnOffSwitchState(~isempty(m));
            obj.FlowStale = true;

            if isempty(m)
                obj.Rows = table();
                obj.SummaryTable.Data = table();
                removeStyle(obj.SummaryTable);
                delete(obj.Tree.Children);
                obj.renderVariables([]);
                obj.renderDatabase([]);
                cla(obj.TimeAxes, 'reset');
                cla(obj.ProbeAxes, 'reset');
                obj.StatusLabel.Text = strjoin([err, note], ' ');
                obj.StatusLabel.FontColor = [0.8 0 0];
                obj.Tabs.SelectedTab = findobj(obj.Tabs.Children, 'Title', 'JSON');
                obj.refreshFlowChart();
                return
            end

            obj.Rows = manifestSummary(m, obj.DefaultProbeFile);
            obj.renderSummary();
            obj.renderVariables(m);
            obj.renderDatabase(m);
            obj.renderTimeline(m);
            obj.renderProbe(m);
            obj.renderTree(m);
            obj.refreshFlowChart();

            nMiss = nnz(obj.Rows.Level == "missing");
            nWarn = nnz(obj.Rows.Level == "warn");
            parts = sprintf('%s, updated %s.', txtOf(getf(m, 'schema', "")), txtOf(getf(m, 'updated', "")));
            if nMiss > 0; parts = [parts sprintf(' %d path(s) not found.', nMiss)]; end
            if nWarn > 0; parts = [parts sprintf(' %d warning(s).', nWarn)]; end
            if note ~= ""; parts = [parts ' ' char(note)]; end
            obj.StatusLabel.Text = parts;
            if nMiss + nWarn > 0
                obj.StatusLabel.FontColor = [0.65 0.4 0];
            else
                obj.StatusLabel.FontColor = [0 0 0];
            end
        end

        function renderSummary(obj)
            T = obj.Rows;
            D = T(:, {'Section', 'Field', 'Value', 'Check'});
            % Name each section once, on its first row.
            repeat = [false; T.Section(2:end) == T.Section(1:end-1)];
            D.Section(repeat) = "";
            obj.SummaryTable.Data = D;
            removeStyle(obj.SummaryTable);
            first = find(~repeat);
            if ~isempty(first)
                addStyle(obj.SummaryTable, uistyle('FontWeight', 'bold'), 'cell', [first ones(size(first))]);
            end
            r = find(T.Level == "missing");
            if ~isempty(r)
                addStyle(obj.SummaryTable, uistyle('BackgroundColor', [1 0.85 0.85], 'FontColor', [0 0 0]), 'row', r);
            end
            r = find(T.Level == "warn");
            if ~isempty(r)
                addStyle(obj.SummaryTable, uistyle('BackgroundColor', [1 0.95 0.75], 'FontColor', [0 0 0]), 'row', r);
            end
            r = find(T.Level == "ok");
            if ~isempty(r)
                addStyle(obj.SummaryTable, uistyle('FontColor', [0 0.55 0]), 'cell', [r 4 * ones(size(r))]);
            end
        end

        function renderTimeline(obj, m)
            ax = obj.TimeAxes;
            cla(ax, 'reset');
            dur = numOf(getf(m, 'metadata.duration_s', NaN));
            ma = artifactMatrix(getf(m, 'manual_artifacts', []));
            off = behaviorOffset(m);
            xmax = max([dur; ma(:)], [], 'omitnan');
            if isempty(xmax) || isnan(xmax) || xmax <= 0
                text(ax, 0.5, 0.5, 'No recording duration in the manifest', ...
                    'HorizontalAlignment', 'center', 'Units', 'normalized');
                ax.XTick = []; ax.YTick = [];
                return
            end
            hold(ax, 'on');
            if ~isnan(dur) && dur > 0
                patch(ax, [0 dur dur 0], [0 0 1 1], [0.82 0.82 0.82], 'EdgeColor', 'none');
            end
            for k = 1:height(ma)
                patch(ax, ma(k, [1 2 2 1]), [0 0 1 1], [0.85 0.15 0.15], ...
                    'FaceAlpha', 0.7, 'EdgeColor', 'none');
            end
            if ~isempty(ma)
                % Markers above the bar, so periods too short to see still show.
                plot(ax, mean(ma, 2), 1.08 * ones(height(ma), 1), 'v', ...
                    'Color', [0.85 0.15 0.15], 'MarkerFaceColor', [0.85 0.15 0.15]);
            end
            % The behavior start is drawn only when it falls in the recording;
            % otherwise the title gives it, so the axis stays on the recording.
            if ~isnan(off) && off >= 0 && off <= xmax
                xline(ax, off, '--', 'behavior start', 'Color', [0.1 0.35 0.75], ...
                    'LabelVerticalAlignment', 'bottom');
            end
            hold(ax, 'off');
            lo = min([0; ma(:)], [], 'omitnan');
            pad = 0.01 * (xmax - lo);
            xlim(ax, [lo - pad, xmax + pad]);
            ylim(ax, [0 1.2]);
            ax.YTick = [];
            xlabel(ax, 'Time (s)');
            tot = sum(ma(:, 2) - ma(:, 1));
            ttl = sprintf('Manual artifacts: %d period(s), %.3g s', height(ma), tot);
            if ~isnan(dur) && dur > 0
                ttl = sprintf('%s (%.2g%% of %s)', ttl, 100 * tot / dur, fmtDuration(dur));
            end
            if ~isnan(off) && off < 0
                ttl = sprintf('%s. Behavior started %.3g s before the recording', ttl, -off);
            elseif ~isnan(off) && off > xmax
                ttl = sprintf('%s. Behavior started %.3g s after the recording ended', ttl, off - xmax);
            end
            title(ax, ttl, 'FontWeight', 'normal');
        end

        function renderProbe(obj, m)
            % The dataset's own probe, else the default it is used with
            % (EphysPipeline.probeFor).
            ax = obj.ProbeAxes;
            cla(ax, 'reset');
            pf = txtOf(getf(m, 'probe.file', ""));
            isDefault = pf == "" && obj.DefaultProbeFile ~= "";
            if isDefault; pf = obj.DefaultProbeFile; end
            excl = EphysDataset.parseChannelList(txtOf(getf(m, 'exclude_channels', "")));
            refEx = EphysDataset.parseChannelList(txtOf(getf(m, 'reference_exclude.channels', "")));
            msg = "";
            p = [];
            if pf == ""
                msg = "No probe assigned";
            elseif ~isfile(pf)
                msg = "Probe file not found: " + pf;
            else
                p = readJsonFile(pf, ErrorOnFail=false);
                if ~isstruct(p) || ~isfield(p, 'xc') || ~isfield(p, 'yc')
                    msg = "Not a probe map (no xc / yc): " + pf;
                end
            end
            if msg ~= ""
                text(ax, 0.5, 0.5, msg, 'HorizontalAlignment', 'center', ...
                    'Units', 'normalized', 'Interpreter', 'none');
                ax.XTick = []; ax.YTick = [];
                if ~isempty(excl)
                    title(ax, sprintf('Excluded channels: %s', txtOf(getf(m, 'exclude_channels', ""))), ...
                        'FontWeight', 'normal', 'Interpreter', 'none');
                end
                return
            end

            % Channels disabled at acquisition: the sites matched to the
            % recording's rows by hardware number (as loadAnalysisSource
            % does), the sites not recorded left out.
            nLeft = 0;
            hw = getf(m, 'metadata.channel_numbers', []);
            if iscell(hw); hw = [hw{:}]; end
            if isnumeric(hw)
                [p, info] = EphysDataset.probeOnChannels(p, hw);
                nLeft = numel(info.missing);
            end

            xc = double(p.xc(:));
            yc = double(p.yc(:));
            n = numel(xc);
            ch = (1:n).';
            if isfield(p, 'chanMap') && numel(p.chanMap) == n
                ch = double(p.chanMap(:)) + 1;      % recording channel = chanMap + 1
            end
            isEx = ismember(ch, excl);
            isRef = ismember(ch, refEx);
            hold(ax, 'on');
            scatter(ax, xc(~isEx), yc(~isEx), 40, [0.2 0.4 0.8], 's', 'filled', 'DisplayName', 'in use');
            if any(isEx)
                scatter(ax, xc(isEx), yc(isEx), 70, [0.85 0.15 0.15], 'x', 'LineWidth', 2, ...
                    'DisplayName', 'excluded');
            end
            if any(isRef)
                scatter(ax, xc(isRef), yc(isRef), 110, [0.9 0.55 0.1], 'o', 'LineWidth', 1.5, ...
                    'DisplayName', 'left out of the reference');
            end
            if any(isEx) || any(isRef)
                legend(ax, 'Location', 'bestoutside');
            end
            if n <= 128
                text(ax, xc + 8, yc, string(ch), 'FontSize', 7, 'Color', [0.35 0.35 0.35]);
            end
            hold(ax, 'off');
            ax.DataAspectRatio = [1 1 1];
            padx = max(40, 0.05 * range(xc));
            pady = max(20, 0.03 * range(yc));
            xlim(ax, [min(xc) - padx, max(xc) + padx]);
            ylim(ax, [min(yc) - pady, max(yc) + pady]);
            xlabel(ax, 'x (\mum)');
            ylabel(ax, 'y (\mum)');
            [~, nm, ext] = fileparts(pf);
            ttl = sprintf('%s: %d contacts, %d excluded', nm + ext, n, nnz(isEx));
            if nLeft > 0
                ttl = sprintf('%s, %d not recorded (not drawn)', ttl, nLeft);
            end
            if any(isRef)
                ttl = sprintf('%s, %d left out of the reference', ttl, nnz(isRef));
            end
            off = setdiff([excl(:); refEx(:)], ch);
            if ~isempty(off)
                ttl = sprintf('%s (%d listed channel(s) not on the probe)', ttl, numel(off));
            end
            if isDefault
                ttl = ttl + " (the config's default probe)";
            end
            title(ax, ttl, 'FontWeight', 'normal', 'Interpreter', 'none');
        end

        function renderTree(obj, m)
            delete(obj.Tree.Children);
            addTreeChildren(obj.Tree, m);
        end

        function renderVariables(obj, m)
            %renderVariables  The Variables tab: the variables now, their history, the plot's choices.
            raw = []; rawH = [];
            if isstruct(m) && isfield(m, 'variables'); raw = m.variables; end
            if isstruct(m) && isfield(m, 'variable_history'); rawH = m.variable_history; end
            [s, bad] = DatasetVariables.parse(raw);
            h = DatasetVariables.parseHistory(rawH);
            I = DatasetVariables.info(s);
            val = strings(height(I), 1);
            for k = 1:height(I); val(k) = DatasetVariables.valueText(I.Value{k}); end
            obj.VariablesTable.Data = table(I.Label, I.Name, val, I.Units, I.Description, I.Created, I.Updated, ...
                'VariableNames', {'Label', 'Name', 'Value', 'Units', 'Description', 'Created', 'Updated'});
            obj.VariableHistoryTable.Data = variableHistoryTable(h);
            note = sprintf('%d variable(s) now, %d change(s) in the history.', height(I), numel(h));
            if isempty(m)
                note = '';
            elseif height(I) == 0 && isempty(h)
                note = 'No variables: the apps'' Variables... (pipeline app Project tab, analysis app Data tab, dataset browser) record them.';
            end
            if ~isempty(bad)
                note = sprintf('%s Not valid, so left out by the apps: %s.', note, strjoin(bad, ', '));
            end
            obj.VariablesNote.Text = note;
        end


        function renderDatabase(obj, m)
            %renderDatabase  The Database tab from the manifest and this computer's outbox (the database is asked on Check).
            %   Steps: each processing record with an event id, and where its
            %   record is here: sent, to send, held or failed (with why),
            %   discarded, or not recorded here (captured while the database
            %   was off, or on another computer). Files: every output of
            %   those records. Outbox: the dataset's records waiting here.
            steps = cell(0, 5);
            files = cell(0, 5);
            ids = strings(0, 1);
            P = struct();
            if isstruct(m) && isfield(m, 'processing') && isstruct(m.processing); P = m.processing; end
            for k = string(fieldnames(P)).'
                r = P.(k);
                if ~isstruct(r) || ~isscalar(r) || ~isfield(r, 'event_id'); continue; end
                id = txtOf(r.event_id);
                steps(end + 1, :) = {char(k), char(id), char(txtOf(getf(r, 'created_at', ""))), ...
                    char(ManifestViewerApp.hereText(id)), ''}; %#ok<AGROW>
                o = getf(r, 'outputs', []);
                if isstruct(o); o = num2cell(o); end
                if ~iscell(o); o = {}; end
                for j = 1:numel(o)
                    x = o{j};
                    if ~isstruct(x); continue; end
                    sha = txtOf(getf(x, 'sha256', ""));
                    if strlength(sha) == 64; sha = extractBefore(sha, 13) + "..."; else; sha = "not yet"; end
                    files(end + 1, :) = {char(txtOf(getf(x, 'path', ""))), ...
                        char(fmtNum(numOf(getf(x, 'bytes', NaN)), " B")), char(sha), '', ''}; %#ok<AGROW>
                    ids(end + 1, 1) = txtOf(getf(x, 'artifact_id', "")); %#ok<AGROW>
                end
            end
            obj.DbStepsTable.Data = steps;
            obj.DbFilesTable.Data = files;
            obj.DbFileIds = ids;

            ses = "";
            if isstruct(m) && obj.File ~= ""
                folder = string(fileparts(obj.File));
                [S, found] = LabCapture.readSession(folder, txtOf(getf(m, 'name', "")));
                if found
                    ses = "Session " + S.session_id;
                    if S.subject_id ~= ""; ses = ses + ", assigned to subject " + S.subject_id; end
                    ses = ses + " (" + LabCapture.sessionFile(folder, txtOf(getf(m, 'name', ""))) + ").";
                else
                    ses = "No session file yet: the dataset's first record for the lab database writes one.";
                end
            end
            if ~LabCapture.enabled()
                ses = strtrim(ses + " The lab database is off on this computer: nothing is recorded or sent.");
            end
            obj.DbStateLabel.Text = char(ses);

            out = cell(0, 4);
            if isstruct(m) && obj.File ~= "" && LabCapture.enabled()
                folder = EphysDataset.pathKey(string(fileparts(obj.File)));
                T = labclient.Outbox.list(Tool=LabBridge.Tool);
                for k = 1:height(T)
                    try
                        b = labclient.Outbox.read(T.id(k), Tool=LabBridge.Tool);
                    catch
                        continue
                    end
                    if b.type ~= "event" || EphysDataset.pathKey(b.record.dataset.folder) ~= folder; continue; end
                    what = b.record.event.event_type;
                    a = jsondecode(char(b.record.event.attributes_json));
                    if isfield(a, 'step'); what = what + " " + string(a.step); end
                    out(end + 1, :) = {char(T.state(k)), char(T.captured_at(k)), char(what), char(T.note(k))}; %#ok<AGROW>
                end
            end
            obj.DbOutboxTable.Data = out;
        end

        function [html, summary] = flowHTML(obj)
            %flowHTML  The Flow chart's page, opening on the level and direction last picked.
            [html, summary] = PipelineDiagram.manifest(obj.Manifest, Level=obj.FlowLevel, Direction=obj.FlowDirection, ...
                HideNotRun=obj.FlowHideCheckBox.Value, DefaultProbeFile=obj.DefaultProbeFile);
        end

        function refreshFlowChart(obj)
            %refreshFlowChart  Draw the chart if it is out of date and its tab is shown.
            %   Only then: laying out its four levels takes a moment, and most
            %   openings of the viewer are for the Summary.
            if ~obj.FlowStale || obj.Tabs.SelectedTab ~= obj.FlowTab; return; end
            obj.FlowStale = false;
            if isempty(obj.Manifest)
                obj.FlowHTML.HTMLSource = '';
                obj.FlowSummaryLabel.Text = '';
                return
            end
            try
                [html, summary] = obj.flowHTML();
            catch ME
                html = "<p style=""font:12px sans-serif;color:#b42318"">Could not draw the flow chart: " ...
                    + replace(replace(string(ME.message), "&", "&amp;"), "<", "&lt;") + "</p>";
                summary = "Flow chart failed.";
            end
            obj.FlowHTML.HTMLSource = char(html);
            obj.FlowSummaryLabel.Text = summary;
        end

        function onFlowEvent(obj, evt)
            % The page tells what was picked, to open on it when redrawn.
            if evt.HTMLEventName == "level"
                obj.FlowLevel = string(evt.HTMLEventData);
            elseif evt.HTMLEventName == "direction"
                obj.FlowDirection = string(evt.HTMLEventData);
            end
        end

        function onFlowHideChanged(obj)
            obj.FlowStale = true;
            obj.refreshFlowChart();
        end

        function onSaveFlowChart(obj)
            [folder, base] = fileparts(obj.File);
            base = extractBefore(base + "_manifest", "_manifest");
            [f, p] = uiputfile({'*.html', 'HTML page (*.html)'}, 'Save the flow chart', ...
                char(fullfile(folder, base + "_flowchart.html")));
            figure(obj.Fig);
            if isequal(f, 0); return; end
            try
                obj.saveFlowChart(fullfile(p, f));
                obj.setStatus("Flow chart saved to " + string(fullfile(p, f)));
            catch ME
                uialert(obj.Fig, ME.message, 'Cannot save the flow chart');
            end
        end

        function onOpenFlowChart(obj)
            try
                file = string(tempname) + ".html";
                obj.saveFlowChart(file);
                web("file:///" + file, '-browser');
                obj.setStatus("Flow chart opened in the browser.");
            catch ME
                uialert(obj.Fig, ME.message, 'Cannot open the flow chart');
            end
        end

        function setStatus(obj, msg)
            obj.StatusLabel.Text = msg;
            obj.StatusLabel.FontColor = [0 0 0];
        end

        function onOpen(obj)
            start = pwd;
            if obj.File ~= ""; start = fileparts(obj.File); end
            [f, p] = uigetfile({'*_manifest.json', 'Dataset manifests'; '*.json', 'JSON files'}, ...
                'Open a dataset manifest', char(start));
            figure(obj.Fig);
            if isequal(f, 0); return; end
            try
                obj.load(fullfile(p, f));
            catch ME
                uialert(obj.Fig, ME.message, 'Cannot open');
            end
        end

        function onOpenFolder(obj)
            folder = fileparts(obj.File);
            openInSystem(folder);
        end

        function onRewrite(obj)
            % The file is replaced by the dataset's in-memory state, which a
            % dataset built without applyManifest (not by a scan) lacks.
            if isempty(obj.Dataset); return; end
            uiconfirm(obj.Fig, ["Write the manifest again from " + obj.Dataset.Name + "'s current state?", ...
                "Its probe, exclusions, artifact periods, sorting and behavior entries replace the ones in the file."], ...
                'Rewrite manifest', 'Options', {'Rewrite', 'Cancel'}, ...
                'DefaultOption', 2, 'CancelOption', 2, ...
                'CloseFcn', @(~, e) obj.onRewriteAnswer(e));
        end

        function onRewriteAnswer(obj, e)
            if e.SelectedOption == "Rewrite" && ~obj.rewrite()
                uialert(obj.Fig, obj.StatusLabel.Text, 'Manifest not rewritten', 'Icon', 'warning');
            end
        end
    end
end

%% --- Summary ------------------------------------------------------------
function T = manifestSummary(m, defaultProbe)
R = strings(0, 5);

S = "General";
schema = txtOf(getf(m, 'schema', ""));
if ismember(schema, EphysDataset.ManifestSchemasAccepted)
    R = addRow(R, S, "Schema", schema, "ok", "read by EphysDataset");
else
    R = addRow(R, S, "Schema", schema, "warn", "not a schema EphysDataset reads");
end
R = addRow(R, S, "Name", txtOf(getf(m, 'name', "")));
[lv, ck] = pathCheck(txtOf(getf(m, 'folder', "")), "folder");
R = addRow(R, S, "Folder", txtOf(getf(m, 'folder', "")), lv, ck);
if isfield(m, 'recording_format'); R = addRow(R, S, "Recording format", txtOf(m.recording_format)); end
if isfield(m, 'reader');           R = addRow(R, S, "Reader", txtOf(m.reader)); end
upd = txtOf(getf(m, 'updated', ""));
R = addRow(R, S, "Updated", upd, "", ageText(upd));
[tg, lv, ck] = tagsCheck(getf(m, 'tags', {}));
R = addRow(R, S, "Tags", tg, lv, ck);

% The variables as they are now, a row each, and their history in one row.
if isfield(m, 'variables') || isfield(m, 'variable_history')
    S = "Variables";
    [vs, bad] = DatasetVariables.parse(getf(m, 'variables', []));
    h = DatasetVariables.parseHistory(getf(m, 'variable_history', []));
    for n = DatasetVariables.names(vs)
        e = vs.(n);
        ck = n;
        if e.updated ~= "" && e.updated ~= e.created
            ck = ck + ", updated " + e.updated;
        elseif e.created ~= ""
            ck = ck + ", created " + e.created;
        end
        R = addRow(R, S, DatasetVariables.displayLabel(e.label, e.units), DatasetVariables.valueText(e.value), "", ck);
    end
    for n = bad
        R = addRow(R, S, n, fmtValue(getf(m, "variables." + n, [])), "warn", "not a valid variable: the apps leave it out");
    end
    if isempty(DatasetVariables.names(vs)) && isempty(bad)
        R = addRow(R, S, "Variables", "(none)");
    end
    if isempty(h)
        R = addRow(R, S, "History", "no changes recorded");
    else
        R = addRow(R, S, "History", sprintf('%d change(s)', numel(h)), "", ...
            "last: " + h(end).name + " " + h(end).action + " " + h(end).time + " (Variables tab)");
    end
end

nch = numOf(getf(m, 'metadata.num_channels', NaN));
dur = numOf(getf(m, 'metadata.duration_s', NaN));
if isfield(m, 'metadata') && isstruct(m.metadata)
    S = "Recording";
    md = m.metadata;
    R = addRow(R, S, "Sampling rate", fmtNum(numOf(getf(md, 'fs', NaN)), " Hz"));
    R = addRow(R, S, "Channels", fmtNum(nch, ""));
    R = addRow(R, S, "Duration", fmtDuration(dur));
    R = addRow(R, S, "Acquired", txtOf(getf(md, 'acq_date', "")));
    files = string(getf(md, 'files', strings(0, 1)));
    shown = strjoin(files(1:min(3, end)), ", ");
    if numel(files) > 3; shown = shown + sprintf(", ... (+%d)", numel(files) - 3); end
    R = addRow(R, S, "Files", shown, "", sprintf('%d file(s)', numel(files)));
    % Channels the files do not all hold (switched off or on while recording):
    % left out of every read and output (EphysReader.DroppedChannels).
    dc = getf(md, 'dropped_channels', []);
    if iscell(dc); dc = [dc{:}]; end
    if isstruct(dc) && ~isempty(dc)
        parts = arrayfun(@(d) txtOf(getf(d, 'native', "")) + " from " + txtOf(getf(d, 'file', "")), dc);
        R = addRow(R, S, "Channels left out", strjoin(parts, "; "), "warn", ...
            sprintf('%d channel(s) switched off or on during the recording: not in any read or output', numel(dc)));
    end
end

% The recordings a stitched dataset joins (stitchRecordings).
if isfield(m, 'stitch') && isstruct(m.stitch) && isscalar(m.stitch)
    S = "Stitched recordings";
    ps = getf(m.stitch, 'parts', []);
    if iscell(ps); ps = [ps{:}]; end
    if ~isstruct(ps); ps = struct([]); end
    R = addRow(R, S, "Recordings", sprintf('%d', numel(ps)), "", "stitched " + txtOf(getf(m.stitch, 'created', "")));
    owner = reshape(getf(m.stitch, 'behavior.recording_parts', []), 1, []);
    for k = 1:numel(ps)
        gap = numOf(getf(ps(k), 'gap_before_s', NaN));
        ck = "begins at sample " + fmtNum(numOf(getf(ps(k), 'first_sample', NaN)), "");
        if ~isnan(gap); ck = ck + ", " + fmtDuration(gap) + " after the one before it ended"; end
        R = addRow(R, S, "Recording " + k, txtOf(getf(ps(k), 'name', "")) + ", started " + txtOf(getf(ps(k), 'start', "")) ...
            + ", " + fmtDuration(numOf(getf(ps(k), 'duration_s', NaN))), "", ck);
        f = txtOf(getf(ps(k), 'behavior_file', ""));
        ck = "";
        if f ~= "" && ~ismember(k, owner); ck = "its trials are not known to be this recording's alone"; end
        R = addRow(R, S, "Recording " + k + " ePsych file", ternary(f == "", "none", f), "", ck);
    end
end

if isfield(m, 'probe') && isstruct(m.probe)
    S = "Probe";
    pr = m.probe;
    pf = txtOf(getf(pr, 'file', ""));
    if pf == "" && defaultProbe == ""
        R = addRow(R, S, "File", "", "", "none assigned");
    elseif pf == ""
        % The default is used, never assigned (EphysPipeline.probeFor).
        R = addRow(R, S, "File", "", "", "none: the default probe is used");
        [lv, ck] = pathCheck(defaultProbe, "file");
        R = addRow(R, S, "Default probe", defaultProbe, lv, ck);
    else
        [lv, ck] = pathCheck(pf, "file", getf(pr, 'exists', []));
        R = addRow(R, S, "File", pf, lv, ck);
        pn = numOf(getf(pr, 'num_channels', NaN));
        lv = ""; ck = "";
        if ~isnan(pn) && ~isnan(nch) && pn > nch
            lv = "warn"; ck = sprintf('more than the recording''s %g', nch);
        elseif ~isnan(pn) && ~isnan(nch) && pn < nch
            ck = sprintf('recording has %g', nch);
        end
        R = addRow(R, S, "Channels", fmtNum(pn, ""), lv, ck);
        R = addRow(R, S, "Shanks", fmtNum(numOf(getf(pr, 'num_shanks', NaN)), ""));
        R = addRow(R, S, "Depth", fmtNum(numOf(getf(pr, 'depth_um', NaN)), " µm"));
        R = addRow(R, S, "Notes", txtOf(getf(pr, 'notes', "")));
    end
end

S = "Channels";
if isfield(m, 'exclude_channels')
    ex = txtOf(m.exclude_channels);
    [lv, ck] = channelCheck(ex, nch, "excluded");
    R = addRow(R, S, "Excluded", ex, lv, ck);
end
if isfield(m, 'reference_exclude') && isstruct(m.reference_exclude)
    re = m.reference_exclude;
    rc = txtOf(getf(re, 'channels', ""));
    [lv, ck] = channelCheck(rc, nch, "left out of the common reference");
    src = txtOf(getf(re, 'source', ""));
    switch src
        case "suggested"; ck = ck + ", suggested by the noise floor";
        case "manual";    ck = ck + ", set by hand";
        case "";          ck = "never set: the first referenced read suggests it";
        otherwise
            lv = "warn"; ck = "unknown source """ + src + """: applyManifest ignores it";
    end
    R = addRow(R, S, "Reference exclude", rc, lv, ck);
end
if isfield(m, 'local_reference') && isstruct(m.local_reference) && isscalar(m.local_reference)
    lr = m.local_reference;
    groups = getf(lr, 'groups', []);
    txt = ManifestText.localReference(groups);
    lv = ""; ck = "";
    try
        EphysDataset.parseLocalReferenceRecord(groups);
    catch ME
        lv = "warn"; ck = "cannot be read: " + string(ME.message);
    end
    on = isequal(getf(lr, 'enabled', false), true);
    if txt == "" && on
        txt = "none"; lv = "warn"; ck = "on, but no reference assigned: a run stops";
    elseif txt == ""
        txt = "none";
    elseif ck == ""
        ck = ternary(on, "on", "off (Reference.Local)");
        pf = txtOf(getf(lr, 'probe', ""));
        if pf ~= ""; ck = ck + ", drawn on " + pf; end
    end
    R = addRow(R, S, "Local reference", txt, lv, ck);
end

if isfield(m, 'manual_artifacts')
    S = "Manual artifacts";
    ma = artifactMatrix(m.manual_artifacts);
    tot = sum(ma(:, 2) - ma(:, 1));
    R = addRow(R, S, "Periods", sprintf('%d', height(ma)));
    val = sprintf('%.4g s', tot);
    if ~isnan(dur) && dur > 0; val = sprintf('%s (%.2g%% of the recording)', val, 100 * tot / dur); end
    R = addRow(R, S, "Total", val);
    bad = ma(:, 2) <= ma(:, 1) | ma(:, 1) < 0;
    if ~isnan(dur); bad = bad | ma(:, 2) > dur; end
    if any(bad)
        R = addRow(R, S, "Out of range", mat2str(find(bad).'), "warn", ...
            "periods that end before they start or fall outside the recording");
    end
end

if isfield(m, 'artifact_adjustments')
    S = "Detected artifacts moved by hand";
    aa = artifactMatrix(m.artifact_adjustments, 4);
    R = addRow(R, S, "Artifacts", sprintf('%d', height(aa)), "", ...
        "used with these bounds while the detector finds them as it did (Artifacts tab)");
    if ~isempty(aa)
        R = addRow(R, S, "Change", sprintf('%.4g s in all', sum((aa(:, 4) - aa(:, 3)) - (aa(:, 2) - aa(:, 1)))), ...
            "", "the moved spans' total length minus the detected spans'");
    end
    bad = aa(:, 4) <= aa(:, 3) | aa(:, 3) < 0;
    if ~isnan(dur); bad = bad | aa(:, 4) > dur; end
    if any(bad)
        R = addRow(R, S, "Out of range", mat2str(find(bad).'), "warn", ...
            "moved spans that end before they start or fall outside the recording");
    end
end

if isfield(m, 'artifacts') && isstruct(m.artifacts)
    S = "Artifacts";
    ar = m.artifacts;
    af = txtOf(getf(ar, 'file', ""));
    [lv, ck] = pathCheck(af, "file", getf(ar, 'exists', []));
    if af ~= "" && lv == "missing"; ck = "not written (Artifacts.CacheIntervals off, or no detection yet)"; end
    R = addRow(R, S, "Interval file", af, lv, ck);
    nd = numOf(getf(ar, 'detected', NaN));
    R = addRow(R, S, "Detected", fmtNum(nd, ""), "", ...
        ternary(isnan(nd), "unknown: no interval file", "automatic detection, from the interval file"));
    ds_ = numOf(getf(ar, 'detected_s', NaN));
    if ~isnan(ds_)
        val = sprintf('%.4g s', ds_);
        if ~isnan(dur) && dur > 0; val = sprintf('%s (%.2g%% of the recording)', val, 100 * ds_ / dur); end
        R = addRow(R, S, "Detected total", val);
    end
    R = addRow(R, S, "Created", txtOf(getf(ar, 'created', "")));
    R = addRow(R, S, "Manual", fmtNum(numOf(getf(ar, 'manual', NaN)), ""));
    R = addRow(R, S, "Moved by hand", fmtNum(numOf(getf(ar, 'adjusted', NaN)), ""));
    hd = getf(ar, 'handling', []);
    if isstruct(hd) && isscalar(hd)
        R = addRow(R, S, "Auto-detection", yesNo(getf(hd, 'auto_detection', false)));
        for stp = ["sorting" "spikes" "signals"]
            if isstruct(getf(hd, stp, []))
                per = txtOf(getf(hd, stp + ".periods", ""));
                tr = txtOf(getf(hd, stp + ".treatment", ""));
                if per ~= ""; tr = tr + " (" + per + ")"; end
                R = addRow(R, S, "Handling: " + stp, tr);
            end
        end
        R = addRow(R, S, "Noise band (Hz)", fmtNum(numOf(getf(hd, 'noise_band_hz', NaN)), ""), "", "0 = broadband");
        R = addRow(R, S, "Noise seed", fmtNum(numOf(getf(hd, 'noise_seed', NaN)), ""), "", "empty = a new draw each run");
    else
        R = addRow(R, S, "Handling", "not recorded", "", "no pipeline config was applied when this was written");
    end
end

if isfield(m, 'bin') && isstruct(m.bin)
    S = "Binary (.bin)";
    bf = txtOf(getf(m.bin, 'file', ""));
    was = isequal(getf(m.bin, 'exists', false), true);
    lv = ""; ck = "";
    if bf == ""
        % nothing to check
    elseif isfile(bf)
        lv = "ok"; ck = "found";
        if ~was; ck = "found (absent when written)"; end
    elseif was
        lv = "warn"; ck = "not found (present when written)";
    else
        ck = "not written yet";
    end
    R = addRow(R, S, "File", bf, lv, ck);
end

if isfield(m, 'kilosort') && isstruct(m.kilosort)
    S = "Kilosort run";
    ks = m.kilosort;
    R = addRow(R, S, "Has results", yesNo(getf(ks, 'has_results', false)));
    [lv, ck] = pathCheck(txtOf(getf(ks, 'results_dir', "")), "folder");
    R = addRow(R, S, "Results folder", txtOf(getf(ks, 'results_dir', "")), lv, ck);
    R = addRow(R, S, "Units", fmtNum(numOf(getf(ks, 'num_units', NaN)), ""));
    R = addRow(R, S, "State", txtOf(getf(ks, 'state', "")));
end

if isfield(m, 'sorting') && isstruct(m.sorting)
    S = "Sorting";
    so = m.sorting;
    [lv, ck] = pathCheck(txtOf(getf(so, 'results_dir', "")), "sorting", getf(so, 'exists', []));
    R = addRow(R, S, "Results folder", txtOf(getf(so, 'results_dir', "")), lv, ck);
    R = addRow(R, S, "Source", txtOf(getf(so, 'source', "")));
    R = addRow(R, S, "Curated in phy", yesNo(getf(so, 'curated', false)));
    R = addRow(R, S, "Units", fmtNum(numOf(getf(so, 'num_units', NaN)), ""));
    R = addRow(R, S, "Updated", txtOf(getf(so, 'updated', "")));
end

if isfield(m, 'processing') && isstruct(m.processing) && isscalar(m.processing)
    % One group of rows per record: its file checked now, when and in which
    % run it was written, the reference in words, then every other field
    % (the options as run first), one row per leaf.
    S = "Processing";
    labels = struct('artifacts', "Artifact detection", 'bin', "Sorting .bin", 'sorting', "Sort", ...
        'signals', "Signals", 'spikes', "Spikes", 'behavior', "Behavior file", 'nwb', "NWB export");
    shown = ["file" "files" "results_dir" "exists" "created" "run_id" "reference" "bin_reference" "bin_local_reference" "own_reference" ...
        "event_id" "created_at" "started_at" "performer" "code_version" "outputs"];
    missingKinds = strings(1, 0);
    for k = string(fieldnames(m.processing)).'
        r = m.processing.(k);
        lab = k;
        if isfield(labels, k); lab = labels.(k); end
        if ~(isstruct(r) && isscalar(r))
            missingKinds(end+1) = lab; %#ok<AGROW>
            continue
        end
        was = getf(r, 'exists', []);
        if isfield(r, 'files')
            f = string(r.files);
            lv = "ok"; ck = "found";
            if isempty(f) || ~all(isfile(f))
                lv = "missing"; ck = sprintf('%d of %d not found', nnz(~isfile(f)), numel(f));
            end
            R = addRow(R, S, lab + " files", strjoin(f, ", "), lv, ck);
        elseif isfield(r, 'file')
            [lv, ck] = pathCheck(txtOf(r.file), "file", was);
            R = addRow(R, S, lab + " file", txtOf(r.file), lv, ck);
        elseif isfield(r, 'results_dir')
            [lv, ck] = pathCheck(txtOf(r.results_dir), "folder", was);
            R = addRow(R, S, lab + " folder", txtOf(r.results_dir), lv, ck);
        end
        run = txtOf(getf(r, 'run_id', ""));
        R = addRow(R, S, lab + " written", txtOf(getf(r, 'created', "")), "", ...
            ternary(run == "", "outside a pipeline run", "pipeline run " + run));
        if isfield(r, 'event_id')
            % what the lab database is told (LabCapture): the step's id, who ran
            % it with which code, and the files it wrote
            ck = "";
            if txtOf(getf(r, 'started_at', "")) ~= ""; ck = "started " + txtOf(r.started_at); end
            R = addRow(R, S, lab + " event", txtOf(r.event_id), "", ck);
            pf = getf(r, 'performer', struct());
            who = strjoin([txtOf(getf(pf, 'os_user', "")), txtOf(getf(pf, 'host', ""))], " on ");
            R = addRow(R, S, lab + " by", who, "", "code " + txtOf(getf(r, 'code_version', "")));
            o = getf(r, 'outputs', []);
            if isstruct(o); o = num2cell(o); end
            if ~iscell(o); o = {}; end
            nHash = sum(cellfun(@(x) isstruct(x) && strlength(txtOf(getf(x, 'sha256', ""))) == 64, o));
            R = addRow(R, S, lab + " outputs", sprintf('%d file(s), %d with SHA-256', numel(o), nHash));
        end
        if isfield(r, 'bin_reference')
            [v, lv, ck] = sortReferenceText(r);
            R = addRow(R, S, lab + " reference", v, lv, ck);
        elseif isfield(r, 'reference')
            R = addRow(R, S, lab + " reference", referenceText(r.reference));
        end
        rest = setdiff(string(fieldnames(r)).', shown, 'stable');
        rest = [intersect("options", rest), setdiff(rest, "options", 'stable')];   % the options first
        for f = rest
            if isstruct(r.(f)) && isscalar(r.(f))
                R = addFlat(R, S, lab + " " + f, r.(f));
            else
                R = addRow(R, S, lab + " " + f, fmtValue(r.(f)));
            end
        end
    end
    if ~isempty(missingKinds)
        R = addRow(R, S, "Not recorded", strjoin(missingKinds, ", "), "", "not written yet");
    end
end

if isfield(m, 'behavior') && isstruct(m.behavior)
    S = "Behavior";
    b = m.behavior;
    bf = txtOf(getf(b, 'file', ""));
    [lv, ck] = pathCheck(bf, "file", getf(b, 'exists', []));
    if bf == ""; ck = "no session associated"; end
    R = addRow(R, S, "Session file", bf, lv, ck);
    R = addRow(R, S, "Subject", txtOf(getf(b, 'subject', "")));
    off = behaviorOffset(m);
    ck = "";
    if ~isnan(off); ck = sprintf('%+.1f min from the recording start', off / 60); end
    R = addRow(R, S, "Start", txtOf(getf(b, 'start_time', "")), "", ck);
    R = addRow(R, S, "Trials", fmtNum(numOf(getf(b, 'n_trials', NaN)), ""));
    pa = getf(b, 'pairing', []);
    if isstruct(pa) && isscalar(pa)
        st = txtOf(getf(pa, 'status', ""));
        if isempty(EphysDataset.normalizeTrialPairing(pa))
            lv = "warn"; ck = "not a usable pairing record: the dataset ignores it";
        elseif st == "approved"
            lv = "ok"; ck = ternary(isequal(getf(pa, 'auto_approved', false), true), ...
                "approved automatically", "approved after review");
        else
            lv = "warn"; ck = "needs review on the Trials tab";
        end
        R = addRow(R, S, "Pairing", st, lv, ck);
        R = addRow(R, S, "Cut trials", "[start end] " + fmtValue(reshape(getf(pa, 'cut_trials', []), 1, [])));
        R = addRow(R, S, "Cut intervals", "[start end] " + fmtValue(reshape(getf(pa, 'cut_intervals', []), 1, [])));
        drops = reshape(getf(pa, 'drop_intervals', []), 1, []);
        if isempty(drops)
            R = addRow(R, S, "Dropped intervals", "none");
        else
            R = addRow(R, S, "Dropped intervals", fmtValue(drops), "", "trial-line intervals left out of the pairing, by number");
        end
        R = addRow(R, S, "Trial line", txtOf(getf(pa, 'trial_line', "")));
        R = addRow(R, S, "Pairing summary", txtOf(getf(pa, 'summary', "")));
        R = addRow(R, S, "Pairing updated", txtOf(getf(pa, 'updated', "")));
    elseif bf ~= ""
        R = addRow(R, S, "Pairing", "none", "", "trials not paired yet");
    end
end

known = ["schema" "name" "folder" "recording_format" "reader" "updated" "metadata" "stitch" "probe" ...
    "exclude_channels" "tags" "variables" "variable_history" "reference_exclude" "local_reference" "manual_artifacts" "artifact_adjustments" "artifacts" "bin" "kilosort" ...
    "sorting" "processing" "behavior"];
other = setdiff(string(fieldnames(m)).', known, 'stable');
for f = other
    if isstruct(m.(f)) && isscalar(m.(f))
        R = addFlat(R, "Other", f, m.(f));
    else
        R = addRow(R, "Other", f, fmtValue(m.(f)));
    end
end

T = array2table(R, 'VariableNames', {'Section', 'Field', 'Value', 'Check', 'Level'});
end

function T = variableHistoryTable(h)
% The history as the Variables tab lists it: a row per change, when and
% what part changed, never a value.
n = numel(h);
[tm, act, nm, chg, usr] = deal(strings(n, 1));
for k = 1:n
    r = h(k);
    tm(k) = r.time;
    act(k) = r.action;
    nm(k) = r.name;
    if r.action == "renamed"; nm(k) = r.name + " (was " + r.previous_name + ")"; end
    chg(k) = strjoin(r.changed, ", ");
    usr(k) = r.user;
end
T = table(tm, act, nm, chg, usr, 'VariableNames', {'Time', 'Change', 'Variable', 'WhatChanged', 'User'});
end


function [txt, level, check] = tagsCheck(v)
% The manifest's tags as the table shows them (", "-joined, "(none)" when
% empty), and whether applyManifest would keep them all.
level = ""; check = "";
try
    [t, bad] = TagSet.parse(v);
catch
    txt = fmtValue(v); level = "warn"; check = "not a list of text: applyManifest ignores it";
    return
end
txt = TagSet.toText(t, TagSet.DisplayDelimiter);
if txt == ""; txt = "(none)"; end
if ~isempty(bad)
    level = "warn";
    check = "applyManifest drops " + strjoin(string(bad), ", ") + " (not a valid tag)";
elseif numel(t) > TagSet.MaxTags
    level = "warn";
    check = sprintf('more than the limit of %d: applyManifest keeps the first %d', TagSet.MaxTags, TagSet.MaxTags);
end
end

function R = addRow(R, section, field, value, level, check)
if nargin < 5; level = ""; end
if nargin < 6; check = ""; end
R(end + 1, :) = [string(section), string(field), string(value), string(check), string(level)];
end

function R = addFlat(R, section, prefix, s)
% One row per leaf of a struct, dotted names for nested fields.
for f = string(fieldnames(s)).'
    v = s.(f);
    name = prefix + "." + f;
    if isstruct(v) && isscalar(v)
        R = addFlat(R, section, name, v);
    else
        R = addRow(R, section, name, fmtValue(v));
    end
end
end

function [level, check] = pathCheck(p, kind, was)
% Live check of a path the manifest names. "" paths are not checked. WAS is
% the manifest's recorded "exists" ([] when it has none); when it differs
% from what is on disk now, the check says so.
if nargin < 3; was = []; end
level = ""; check = "";
if p == ""; return; end
switch kind
    case "folder";  ok = isfolder(p);
    case "sorting"; ok = isfile(fullfile(p, 'params.py'));
    otherwise;      ok = isfile(p);
end
if ok
    level = "ok"; check = "found";
    if kind == "sorting"; check = "params.py found"; end
else
    level = "missing"; check = "not found";
    if kind == "sorting"; check = "no params.py here"; end
end
if (islogical(was) || isnumeric(was)) && isscalar(was) && logical(was) ~= ok
    check = check + ternary(logical(was), " (there when written)", " (not there when written)");
end
end

function [level, check] = channelCheck(list, nch, what)
% A compact channel list: how many it names, and a warning for channels
% past the recording's channel count.
chs = EphysDataset.parseChannelList(list);
level = "";
check = sprintf('%d %s', numel(chs), what);
if ~isnan(nch) && any(chs > nch)
    level = "warn";
    check = sprintf('%s; %d beyond the recording''s %g channels', check, nnz(chs > nch), nch);
end
end

function off = behaviorOffset(m)
% Seconds from the recording's acq_date to the behavior start_time (NaN if either is missing).
off = NaN;
t0 = parseStamp(txtOf(getf(m, 'metadata.acq_date', "")));
t1 = parseStamp(txtOf(getf(m, 'behavior.start_time', "")));
if ~isnat(t0) && ~isnat(t1)
    off = seconds(t1 - t0);
end
end

function t = parseStamp(s)
t = NaT;
if s == ""; return; end
try
    t = datetime(s, 'InputFormat', 'yyyy-MM-dd HH:mm:ss');
catch
end
end

function s = ageText(stamp)
s = "";
t = parseStamp(stamp);
if isnat(t); return; end
d = datetime('now') - t;
if d < 0
    s = "in the future";
elseif d < hours(1)
    s = sprintf('%d min ago', floor(minutes(d)));
elseif d < days(2)
    s = sprintf('%.1f h ago', hours(d));
else
    s = sprintf('%d days ago', floor(days(d)));
end
end

function s = referenceText(ref)
s = ManifestText.reference(ref);
end

function [s, level, check] = sortReferenceText(r)
[s, level, check] = ManifestText.sortReference(r);
end

function ma = artifactMatrix(v, nCol)
% manual_artifacts as [k x 2], artifact_adjustments as [k x 4] (NCOL):
% jsondecode collapses one row to a vector.
if nargin < 2; nCol = 2; end
ma = zeros(0, nCol);
if isempty(v) || ~isnumeric(v); return; end
v = double(v);
if isvector(v) && numel(v) == nCol
    ma = v(:).';
elseif size(v, 2) == nCol
    ma = v;
end
end

%% --- Tree ---------------------------------------------------------------
function addTreeChildren(parent, v)
cap = 500;
if isstruct(v) && isscalar(v)
    for f = string(fieldnames(v)).'
        addTreeNode(parent, f, v.(f));
    end
elseif isstruct(v)
    for k = 1:min(numel(v), cap)
        addTreeNode(parent, sprintf('(%d)', k), v(k));
    end
elseif iscell(v)
    for k = 1:min(numel(v), cap)
        addTreeNode(parent, sprintf('[%d]', k), v{k});
    end
elseif isstring(v)
    for k = 1:min(numel(v), cap)
        addTreeNode(parent, sprintf('[%d]', k), v(k));
    end
else   % numeric / logical matrix: one node per row
    for k = 1:min(size(v, 1), cap)
        addTreeNode(parent, sprintf('[%d]', k), v(k, :));
    end
end
end

function addTreeNode(parent, label, v)
label = string(label);
if isLeaf(v)
    uitreenode(parent, 'Text', label + ": " + fmtValue(v));
else
    node = uitreenode(parent, 'Text', label + "  " + shapeText(v));
    addTreeChildren(node, v);
end
end

function tf = isLeaf(v)
if isstruct(v) || iscell(v)
    tf = isempty(v);
elseif isstring(v)
    tf = numel(v) <= 1;
elseif isnumeric(v) || islogical(v)
    tf = size(v, 1) <= 1 || size(v, 2) <= 1;
else
    tf = true;
end
end

function s = shapeText(v)
if isstruct(v) && isscalar(v)
    s = sprintf('{%d fields}', numel(fieldnames(v)));
else
    s = sprintf('[%s]', strjoin(string(size(v)), 'x'));
end
end

%% --- Formatting ---------------------------------------------------------
function v = getf(s, path, default)
v = ManifestText.field(s, path, default);
end

function s = txtOf(v)
s = ManifestText.text(v);
end

function x = numOf(v)
x = ManifestText.number(v);
end

function s = fmtNum(x, unit)
if isnan(x)
    s = "";
else
    s = string(num2str(x, 10)) + unit;
end
end

function s = fmtDuration(sec)
if isnan(sec)
    s = "";
    return
end
d = seconds(sec);
d.Format = 'hh:mm:ss';
s = sprintf('%.4g s (%s)', sec, char(d));
end

function s = yesNo(v)
x = numOf(v);
s = "";
if ~isnan(x); s = ternary(x ~= 0, "yes", "no"); end
end

function s = fmtValue(v)
s = ManifestText.value(v);
end

function out = ternary(cond, a, b)
if cond
    out = a;
else
    out = b;
end
end
