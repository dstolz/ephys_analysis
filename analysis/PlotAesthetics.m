classdef PlotAesthetics
    %PlotAesthetics  Colors, lines, markers and fonts of a drawn plot's components.
    %   The analysis renderers name what they draw (tagPart): an object's Tag
    %   is its role ("rate", "sem", "rasterTicks", ...: roles lists them)
    %   and the group, series or channel it draws is its "PlotGroup"
    %   appdata. Titles, axis labels, legends and color bars are found
    %   through their axes, or their tiled layout (a grid's x and y labels
    %   and the plot's title). A rule -- role, group, property, value -- sets
    %   that property on every component of the role, in every tile; group
    %   "" means every group. A rule may also name a panel (its fifth field,
    %   panel: a figure panel's id): it then reaches that panel's components
    %   alone; "" (the default) means every panel. renderFigure applies the user's rules for each
    %   panel's type and for "figure" (preferences) and then the figure's
    %   own (its aesthetics field, saved in the config); renderChronux the
    %   user's rules for its result's kind. In a visible figure a
    %   right-click on any component opens PlotAestheticsDialog.
    %
    %   Rules
    %     R = PlotAesthetics.emptyRules()          1x0 struct: role, group, property, value, panel
    %     R = PlotAesthetics.rule(ROLE, PROP, V)   one rule (Group=, Panel=)
    %     R = PlotAesthetics.normalizeRules(V)      from a struct array, a cell (jsondecode) or []
    %     R = PlotAesthetics.mergeRules(R, NEW)     NEW added; the rules they cover dropped
    %     n = PlotAesthetics.apply(TARGET, R)       set on what is drawn in TARGET (n: values set)
    %     R = PlotAesthetics.userRules(KIND)        the user's rules for a kind (PlotDesign.kindNames)
    %     R = PlotAesthetics.userRules(KIND, FROM)  ... from FROM, the preference group as a struct (a snapshot)
    %     PlotAesthetics.setUserRules(KIND, R)      ([] forgets them)
    %   The user's rules are preferences (AppPrefs group "PlotAesthetics",
    %   one per kind: a panel type such as "psth", "figure", or a Chronux
    %   kind such as "chronuxSpectrum"), so they follow the user, not the
    %   config.
    %
    %   Components
    %     T = PlotAesthetics.components(TARGET)     one row per component (see components)
    %     P = PlotAesthetics.editableProperties(H)  what the editor offers for object H
    %     v = PlotAesthetics.typedValue(P, V)       V as property P takes it (a color from text, ...)
    %     v = PlotAesthetics.getValue(H, NAME)      PlotAesthetics.setValue(H, NAME, V)
    %   Scale
    %     s = PlotAesthetics.drawScale(H)           the scale H's drawing is shown at (1: as exported)
    %     PlotAesthetics.scaleSizes(H, S)           every size drawn in H times S
    %   A drawing shown larger or smaller than its export page (renderFigure
    %   Scale=, the app's preview) is drawn at the export's sizes and then
    %   has every font size, line width, marker size, error bar cap and
    %   legend token (SizeProps) times its scale, a scatter's marker area
    %   times its square; its root keeps the scale (appdata ScaleKey).
    %   getValue gives such a size as the export has it and setValue takes
    %   one so, so rules, the editor and PlotDesign.capture speak of the
    %   exported sizes whatever the scale shown.
    %   Editing
    %     PlotAesthetics.enableEditing(TARGET, CONTEXT)   right-click menu (renderFigure)
    %     d = PlotAesthetics.edit(H)                      the editor on component H
    %     cm = PlotAesthetics.menuOf(H)                   H's right-click menu, every item made
    %   The right-click menu also has Design: choose a whole look for every
    %   figure, or save this figure's look as one (PlotDesign).
    %
    %   See also PlotAestheticsDialog, PlotDesign, renderFigure, renderChronux, tagPart, AppPrefs.

    properties (Constant)
        PrefGroup = "PlotAesthetics"            % AppPrefs group: one rule set per kind (a panel type, "figure", a Chronux kind)
        ContextKey = "PlotAestheticsContext"    % appdata of the target renderFigure / renderChronux drew into
        MenuTag = "PlotAestheticsMenu"
        GotoTag = "PlotAestheticsGoto"
        ItemsKey = "PlotAestheticsItems"        % appdata of a right-click menu whose further items are made when it opens (fillMenu)
        ScaleKey = "PlotDrawScale"              % appdata of the root of a drawing shown at a scale (renderFigure Scale=)
        SizeProps = ["FontSize" "LineWidth" "MarkerSize" "CapSize" "SizeData" "ItemTokenSize"]   % sizes a scale multiplies (SizeData: an area, by its square)
    end

    methods (Static)
        %% --- rules ------------------------------------------------------------
        function R = emptyRules()
            %emptyRules  No rules: a 1x0 struct with fields role, group, property, value, panel.
            R = repmat(struct('role', "", 'group', "", 'property', "", 'value', [], 'panel', ""), 1, 0);
        end

        function R = rule(role, property, value, opts)
            %rule  One rule: PROPERTY of the components of ROLE set to VALUE.
            %   R = PlotAesthetics.rule(ROLE, PROPERTY, VALUE) reaches every
            %   group in every panel; Group=G only the group G (a trial
            %   group's label, a series, a channel), Panel=ID only the
            %   components drawn in the figure panel ID. Checked as
            %   normalizeRules checks it (PlotAesthetics:BadRule).
            arguments
                role (1,1) string
                property (1,1) string
                value
                opts.Group (1,1) string = ""
                opts.Panel (1,1) string = ""
            end
            R = PlotAesthetics.normalizeRules(struct('role', role, 'group', opts.Group, 'property', property, ...
                'value', {value}, 'panel', opts.Panel), "rule");
        end

        function R = normalizeRules(v, path)
            %normalizeRules  Rules from a struct array, a cell of structs (jsondecode) or [].
            %   Each rule needs a role and a property the editor knows
            %   (editableProperties); group defaults to "" (every group) and
            %   panel to "" (every panel). A
            %   value is a number, a color [r g b] (a column from JSON becomes
            %   a row), or text ("none", "--", "bold", "on"). Raises
            %   PlotAesthetics:BadRule naming PATH (default "aesthetics").
            arguments
                v = []
                path (1,1) string = "aesthetics"
            end
            R = PlotAesthetics.emptyRules();
            if isempty(v); return; end
            if isstruct(v)
                v = num2cell(v);
            elseif ~iscell(v)
                error('PlotAesthetics:BadRule', '%s must be a list of rules (role, group, property, value).', path);
            end
            known = string(fieldnames(PlotAesthetics.catalog())).';
            for k = 1:numel(v)
                r = v{k};
                where = sprintf('%s(%d)', path, k);
                if ~isstruct(r) || ~isscalar(r) || ~all(isfield(r, {'role', 'property', 'value'}))
                    error('PlotAesthetics:BadRule', '%s must have a role, a property and a value.', where);
                end
                role = textOf(r.role);
                prop = textOf(r.property);
                group = "";
                if isfield(r, 'group'); group = textOf(r.group); end
                panel = "";
                if isfield(r, 'panel'); panel = textOf(r.panel); end
                if ismissing(role) || role == "" || ismissing(prop) || ismissing(group) || ismissing(panel)
                    error('PlotAesthetics:BadRule', '%s: role, group, property and panel must be text.', where);
                end
                if ~ismember(prop, known)
                    error('PlotAesthetics:BadRule', '%s: unknown property "%s" (one of %s).', where, prop, strjoin(known, ", "));
                end
                R(1, end+1) = struct('role', role, 'group', group, 'property', prop, ...
                    'value', PlotAesthetics.normalizeValue(r.value, where), 'panel', panel); %#ok<AGROW>
            end
        end

        function R = mergeRules(R, new)
            %mergeRules  Add NEW to R, each replacing the rules it covers.
            %   A new rule replaces the rules of its role and property for its
            %   group; one for every group (group "") replaces that role and
            %   property's rules for any group. The panel counts the same
            %   way: a rule for one panel replaces that panel's, one for
            %   every panel (panel "") the rules of any panel. Later rules
            %   win when applied, so the order is kept.
            R = PlotAesthetics.normalizeRules(R);
            new = PlotAesthetics.normalizeRules(new);
            for n = new
                if isempty(R)
                    drop = false(1, 0);
                else
                    drop = [R.role] == n.role & [R.property] == n.property & (n.group == "" | [R.group] == n.group) ...
                        & (n.panel == "" | [R.panel] == n.panel);
                end
                R = [R(~drop) n];
            end
        end

        function n = apply(target, rules)
            %apply  Set RULES on the components drawn in TARGET; n = values set.
            %   Rules go in order (later ones win). A rule that names a
            %   panel reaches the components of the tiles of that name alone
            %   (components' TileName: renderFigure names a panel's axes by
            %   its id), so none of the plot's own (its title, a legend
            %   outside the panels). A rule whose property a
            %   component lacks is skipped there; a value its object refuses
            %   raises the warning PlotAesthetics:BadValue (once per rule).
            n = 0;
            rules = PlotAesthetics.normalizeRules(rules);
            if isempty(rules); return; end
            T = PlotAesthetics.components(target);
            for r = rules
                hit = find(T.Role == r.role & (r.group == "" | T.Group == r.group) ...
                    & (r.panel == "" | (T.Tile > 0 & T.TileName == r.panel)));
                failed = "";
                for i = hit(:).'
                    for h = reshape(T.Handles{i}, 1, [])
                        if ~PlotAesthetics.hasProperty(h, r.property); continue; end
                        try
                            PlotAesthetics.setValue(h, r.property, r.value);
                            n = n + 1;
                        catch ME
                            failed = string(ME.message);
                        end
                    end
                end
                if failed ~= ""
                    warning('PlotAesthetics:BadValue', 'Cannot set %s of %s to %s: %s', r.property, ...
                        PlotAesthetics.roleLabel(r.role), PlotAesthetics.valueText(r.value), failed);
                end
            end
        end

        function R = userRules(kind, from)
            %userRules  The user's remembered rules for plots of KIND (preferences).
            %   An unreadable preference gives no rules and the warning
            %   PlotAesthetics:BadPreference.
            %   R = PlotAesthetics.userRules(KIND, FROM) reads them from FROM
            %   instead: a struct with a field per kind, as the preference
            %   group reads whole (AppPrefs.getpref(PlotAesthetics.PrefGroup)),
            %   e.g. a snapshot taken when an analysis run starts
            %   (EphysAnalysisRunner: every page of the run drawn with the
            %   rules as they were then; renderFigure UserRules=). FROM [] =
            %   the preferences.
            arguments
                kind (1,1) string
                from = []
            end
            R = PlotAesthetics.emptyRules();
            if ~isvarname(kind); return; end
            if isstruct(from)
                if ~isscalar(from) || ~isfield(from, char(kind)); return; end
            elseif ~AppPrefs.ispref(PlotAesthetics.PrefGroup, kind)
                return
            end
            try
                if isstruct(from)
                    v = from.(char(kind));
                else
                    v = AppPrefs.getpref(PlotAesthetics.PrefGroup, kind);
                end
                R = PlotAesthetics.normalizeRules(v, kind);
            catch ME
                warning('PlotAesthetics:BadPreference', 'Your remembered %s aesthetics are not readable: %s', kind, ME.message);
            end
        end

        function setUserRules(kind, R)
            %setUserRules  Remember R for every plot of KIND (empty: forget them).
            arguments
                kind (1,1) string {mustBeValidVariableName}
                R = []
            end
            R = PlotAesthetics.normalizeRules(R, kind);
            if isempty(R)
                if AppPrefs.ispref(PlotAesthetics.PrefGroup, kind)
                    AppPrefs.rmpref(PlotAesthetics.PrefGroup, kind);
                end
            else
                AppPrefs.setpref(PlotAesthetics.PrefGroup, kind, R);
            end
        end

        %% --- components ----------------------------------------------------------
        function T = components(target)
            %components  What is drawn in TARGET, one row per component.
            %   TARGET is what renderFigure drew into (or its layout or axes).
            %   Columns: Handles (cell: the objects, e.g. every patch of one
            %   SEM band), Role, Group, Tile (axes number in tile order; 0 =
            %   the whole plot), TileName (the unit, channel or group it
            %   shows), Type (Line, Patch, Text, ...), Label (role and group,
            %   for people) and Key (tile, role and group: the same component
            %   after a redraw). The plot's own rows come first, then each
            %   tile's, the tiles that share a name (a unit's raster and rate
            %   panels) together. Untagged objects are listed on their own with
            %   role "". Titles, axis labels, legends and color bars count
            %   when they show something; a grid's x and y labels (its tiled
            %   layout's) and a figure's title and subtitle (its hidden
            %   titleHost axes', renderFigure) are the plot's own, tile 0.
            C = struct('h', {}, 'role', {}, 'group', {}, 'tile', {}, 'name', {});
            for tl = PlotAesthetics.layoutsIn(target)
                C = addText(C, tl.Title, "plotTitle", 0, "Plot");
                C = addText(C, tl.Subtitle, "plotSubtitle", 0, "Plot");
                C = addText(C, tl.XLabel, "xlabel", 0, "Plot");   % a grid's labels, once for every tile
                C = addText(C, tl.YLabel, "ylabel", 0, "Plot");
            end
            for host = reshape(flipud(findall(target, 'Type', 'axes', 'Tag', 'titleHost')), 1, [])
                C = addText(C, host.Title, "plotTitle", 0, "Plot");   % a figure's title (renderFigure: a hidden axes holds it)
                C = addText(C, host.Subtitle, "plotSubtitle", 0, "Plot");
            end
            for host = reshape(flipud(findall(target, 'Type', 'axes', 'Tag', 'legendHost')), 1, [])
                if ~isempty(host.Legend) && isvalid(host.Legend)   % a legend outside the grid belongs to the plot
                    C(end+1) = struct('h', host.Legend, 'role', "legend", 'group', "", 'tile', 0, 'name', "Plot"); %#ok<AGROW>
                end
            end
            for tl = PlotAesthetics.layoutsIn(target)
                for host = reshape(findall(tl.Parent, '-depth', 1, 'Type', 'axes', 'Tag', 'noteHost'), 1, [])
                    if ~isequal(getappdata(host, 'NoteOwner'), tl); continue; end   % the plot's own text note, drawNote
                    for tx = reshape(flipud(findall(host, 'Type', 'text')), 1, [])
                        C(end+1) = struct('h', tx, 'role', "note", 'group', "", 'tile', 0, 'name', "Plot"); %#ok<AGROW>
                    end
                end
            end
            axs = PlotAesthetics.axesIn(target);
            for t = 1:numel(axs)
                ax = axs(t);
                name = string(getappdata(ax, 'PlotTile'));
                if isempty(name) || name == ""; name = strjoin(string(ax.Title.String), " "); end
                if name == ""; name = "Tile " + t; end
                role = string(ax.Tag);
                if ~ismember(role, ["axes" "rasterAxes" "probeAxes"]); role = "axes"; end   % an aux panel ("auxAxes") is styled as a data panel
                C(end+1) = struct('h', ax, 'role', role, 'group', "", 'tile', t, 'name', name); %#ok<AGROW>
                C = addText(C, ax.Title, "tileTitle", t, name);
                C = addText(C, ax.Subtitle, "tileSubtitle", t, name);
                C = addText(C, ax.XLabel, "xlabel", t, name);
                if numel(ax.YAxis) > 1
                    C = addText(C, ax.YAxis(1).Label, "ylabel", t, name);
                    C = addText(C, ax.YAxis(2).Label, "ylabelRight", t, name);
                else
                    C = addText(C, ax.YLabel, "ylabel", t, name);
                end
                if ~isempty(ax.Legend) && isvalid(ax.Legend)
                    C(end+1) = struct('h', ax.Legend, 'role', "legend", 'group', "", 'tile', t, 'name', name); %#ok<AGROW>
                end
                if ~isempty(ax.Colorbar) && isvalid(ax.Colorbar)
                    C(end+1) = struct('h', ax.Colorbar, 'role', "colorbar", 'group', "", 'tile', t, 'name', name); %#ok<AGROW>
                end
                kids = flipud(allchild(ax));
                if numel(ax.YAxis) > 1   % a yyaxis lists the active side's children: the other side's too (an aux signal "over" a plot)
                    kids = [kids; otherSideChildren(ax, kids)]; %#ok<AGROW>
                end
                for c = reshape(kids, 1, [])
                    g = string(getappdata(c, 'PlotGroup'));
                    if isempty(g); g = ""; end
                    C(end+1) = struct('h', c, 'role', string(c.Tag), 'group', g, 'tile', t, 'name', name); %#ok<AGROW>
                end
            end
            % One row per tile, role and group (untagged objects each alone).
            n = numel(C);
            key = strings(n, 1);
            for i = 1:n
                if C(i).role == ""
                    key(i) = C(i).tile + "|#" + i;
                else
                    key(i) = C(i).tile + "|" + C(i).role + "|" + C(i).group;
                end
            end
            [Key, first, which] = unique(key, 'stable');
            m = numel(Key);
            Handles = cell(m, 1);
            for j = 1:m
                Handles{j} = [C(which == j).h];
            end
            Role = reshape([C(first).role], [], 1);
            Group = reshape([C(first).group], [], 1);
            Tile = reshape([C(first).tile], [], 1);
            TileName = reshape([C(first).name], [], 1);
            if m == 0
                Role = strings(0, 1); Group = strings(0, 1); Tile = zeros(0, 1); TileName = strings(0, 1);
            end
            Type = strings(m, 1);
            Label = strings(m, 1);
            for j = 1:m
                Type(j) = PlotAesthetics.typeName(Handles{j}(1));
                if Role(j) == ""
                    Label(j) = Type(j) + " (untagged)";
                else
                    Label(j) = PlotAesthetics.roleLabel(Role(j));
                end
                if Group(j) ~= ""; Label(j) = Label(j) + " · " + Group(j); end
            end
            T = table(Handles, Role, Group, Tile, TileName, Type, Label, Key);
            % A tile's axes together (a PSTH's raster and rate panels share their unit's name).
            [~, ~, byName] = unique(TileName, 'stable');
            byName(Tile == 0) = 0;
            [~, o] = sortrows([byName Tile (1:m).']);
            T = T(o, :);
        end

        function T = roles()
            %roles  Every role the renderers give, with its name for people.
            x = [ ...
                "plotTitle"    "Plot title"
                "plotSubtitle" "Plot subtitle"
                "axes"         "Axes"
                "rasterAxes"   "Raster axes"
                "tileTitle"    "Tile title"
                "tileSubtitle" "Tile subtitle"
                "xlabel"       "X label"
                "ylabel"       "Y label"
                "ylabelRight"  "Right y label"
                "legend"       "Legend"
                "note"         "Note"
                "colorbar"     "Color bar"
                "rate"         "PSTH"
                "rateFill"     "PSTH fill"
                "smoothLine"   "PSTH smoothed line"
                "sem"          "Error band"
                "stopLine"     "Stop event (mean)"
                "stackBase"    "Row baseline"
                "memberLine"   "Session line"
                "sessionDivider" "Session divider"
                "columnDivider" "CSD column divider"
                "overlayLine"  "Overlay line"
                "overlayRegion" "Overlay region"
                "zeroLine"     "Event line (t = 0)"
                "chanceLine"   "auROC 0.5 line"
                "modWindow"    "auROC modulation window"
                "modMarks"     "auROC modulation calls"
                "rasterTicks"  "Raster ticks"
                "rasterBand"   "Raster group band"
                "rasterStop"   "Raster stop dots"
                "rasterEvent"  "Raster event marks"
                "firstSpike"   "First-spike latency marks"
                "latencyBox"   "Latency box (quartiles)"
                "latencyMedian" "Latency box median"
                "latencyWhisker" "Latency box whiskers"
                "latencyOutlier" "Latency box outliers"
                "latencyOnset" "Response onset (CUSUM)"
                "trialCount"   "Trial count (n = 24)"
                "eventLine"    "Event latency line"
                "eventRug"     "Event latency rug"
                "eventSpan"    "Event span (onset to offset)"
                "eventBar"     "Event trace bars"
                "eventTick"    "Event trace ticks (short bars)"
                "eventLevel"   "Event trace level"
                "eventBaseline" "Event trace baseline"
                "eventGroupBand" "Event trace group band"
                "layerNote"    "Layer note"
                "trace"        "Mean trace"
                "channelTrace" "Channel trace"
                "trialTrace"   "Trial traces"
                "phase"        "Coherence phase"
                "confLine"     "Coherence confidence level"
                "rateLine"     "Mean firing rate"
                "bar"          "Bar"
                "errorBar"     "Error bar"
                "box"          "Box"
                "points"       "Epoch points"
                "meanBar"      "Mean bar"
                "curve"        "Tuning curve"
                "distPoints"   "Trial values (points)"
                "distBox"      "Trial values (box)"
                "distViolin"   "Trial values (violin)"
                "distSummary"  "Trial summary (center +/- error)"
                "distLine"     "Trial summary line"
                "sigBracket"   "Significance bracket"
                "sigText"      "Significance stars"
                "statText"     "Group test (p)"
                "histBar"      "Histogram bars"
                "histLine"     "Histogram outline / ECDF"
                "histSummary"  "Histogram summary line"
                "scatterPoints" "Scatter points"
                "fitLine"      "Fit line"
                "fitBand"      "Fit confidence band"
                "marginalBar"  "Marginal histogram"
                "image"        "Image"
                "strfContour"  "STRF significance outline"
                "strfBest"     "Best ripple (bTM, bRD)"
                "strfStats"    "STRF statistics"
                "probeShank"   "Probe shank"
                "sites"        "Sites"
                "emptySites"   "Sites without a value"
                "siteLabels"   "Site labels"
                "shankLabels"  "Shank labels"
                "probeAxes"    "Probe axes (probe figure)"
                "probeBody"    "Probe body (probe figure)"
                "probeSites"   "Probe sites (probe figure)"
                "tileLeaders"  "Tile leaders (probe figure)"
                "tileLabels"   "Tile labels (probe figure)"
                "unitDots"     "Unit positions"
                "unitLabels"   "Unit labels"
                "unitLeaders"  "Unit label leaders"
                "unitArrows"   "Unit label arrowheads"
                "waveBox"      "Waveform box"
                "waveBand"     "Waveform error band"
                "waveSpikes"   "Waveform spikes"
                "waveMean"     "Waveform mean"
                "waveLabel"    "Waveform amplitude"
                "waveZero"     "Waveform spike time (t = 0)"
                "waveSites"    "Waveform probe sites"
                "waveName"     "Waveform unit name"
                "waveScale"    "Waveform scale bar"];
            T = table(x(:, 1), x(:, 2), 'VariableNames', ["Role" "Label"]);
        end

        function s = roleLabel(role)
            %roleLabel  A role's name for people (the role itself when unknown).
            T = PlotAesthetics.roles();
            s = string(role);
            k = find(T.Role == s, 1);
            if ~isempty(k); s = T.Label(k); end
        end

        %% --- properties ------------------------------------------------------------
        function P = editableProperties(h)
            %editableProperties  The properties the editor offers for object H, in order.
            %   P: a struct array (Name, Label, Type, Limits, Step, Choices,
            %   ChoiceLabels, Hint). Type is "color" (an RGB triplet, or a
            %   word such as none / flat where the object takes one),
            %   "number", "vector" (two numbers: TickLength), "choice",
            %   "onoff", "font" or "colormap" (axes holding an image or
            %   colored markers: a colormap name).
            C = PlotAesthetics.catalog();
            L = PlotAesthetics.classLists();
            type = PlotAesthetics.typeName(h);
            if isfield(L, type)
                names = L.(type);
            else
                names = string(fieldnames(C)).';
            end
            names = names(arrayfun(@(n) PlotAesthetics.hasProperty(h, n), names));
            P = repmat(C.Visible, 1, 0);
            O = PlotAesthetics.classLabels();
            for n = names
                p = C.(n);
                if isfield(O, type) && isfield(O.(type), n); p.Label = O.(type).(n); end
                P(end+1) = p; %#ok<AGROW>
            end
        end

        function tf = hasProperty(h, name)
            %hasProperty  True when H has the property NAME (Colormap: axes only).
            name = string(name);
            if name == "Colormap"
                tf = isa(h, 'matlab.graphics.axis.Axes');
            else
                tf = isprop(h, name);
            end
        end

        function v = getValue(h, name)
            %getValue  The value of property NAME of H, as a rule stores it.
            %   On / off as "on" / "off", text as a string, numbers as double;
            %   Colormap is the axes' colormap matrix. A size (SizeProps) of
            %   a drawing shown at a scale (drawScale) as the export has it.
            v = get(h, char(name));
            if isa(v, 'matlab.lang.OnOffSwitchState') || ischar(v) || iscellstr(v)
                v = string(v);
            elseif isnumeric(v) || islogical(v)
                v = double(v);
                if ismember(string(name), PlotAesthetics.SizeProps)
                    s = PlotAesthetics.drawScale(h);
                    if s ~= 1; v = round(v / s ^ (1 + (string(name) == "SizeData")), 6); end   % (no rounding error in a rule)
                end
            end
        end

        function setValue(h, name, v)
            %setValue  Set property NAME of H to V (a Colormap name sets the axes' colormap).
            %   A size (SizeProps) is taken as the export has it: a drawing
            %   shown at a scale (drawScale) gets it times its scale.
            name = string(name);
            if isnumeric(v) && ismember(name, PlotAesthetics.SizeProps)
                v = v * PlotAesthetics.drawScale(h) ^ (1 + (name == "SizeData"));
            end
            if name == "Colormap" && (isstring(v) || ischar(v))
                colormap(h, feval(char(v), 256));
            elseif isstring(v)
                set(h, char(name), char(v));
            else
                set(h, char(name), v);
            end
        end

        function s = drawScale(h)
            %drawScale  The scale the drawing H belongs to is shown at: its root's appdata ScaleKey (renderFigure Scale=), 1 when none.
            s = 1;
            key = char(PlotAesthetics.ScaleKey);
            while ~isempty(h) && isscalar(h) && isgraphics(h)
                if isappdata(h, key)
                    s = getappdata(h, key);
                    return
                end
                h = h.Parent;
            end
        end

        function scaleSizes(h, s)
            %scaleSizes  Multiply every size drawn in H by S: font sizes, line widths, marker sizes, caps, legend tokens; a scatter's marker area by S^2.
            %   H: graphics objects (renderFigure's root, or a panel's
            %   axes); everything in them (findall) and their axes' titles,
            %   labels, color bars and legends, the graphics objects only (not a panel or
            %   figure H is drawn on). A font size in "auto" mode follows
            %   its axes' (a title's, label's, legend's or color bar's) and
            %   is left to follow it; a font in normalized units is left as
            %   it is. Every other size is scaled, its default too. Every
            %   size is read first and the axes are set first: an axes'
            %   FontSize sets its title's, labels', legend's and color
            %   bar's, so theirs are set again after it.
            if s == 1 || isempty(h); return; end
            h = h(isgraphics(h));
            if isempty(h); return; end
            O = findall(h);
            hid = findall(h, 'Type', 'axes', 'HandleVisibility', 'off');   % an app's overlay over the drawing (the analysis app's Arrange): not drawn, not scaled
            axs = findall(h, 'Type', 'axes');
            if ~isempty(hid)
                O = O(~ismember(O, findall(hid)));
                axs = axs(~ismember(axs, hid));
            end
            for ax = reshape(axs, 1, [])   % (an empty title or label is not always among them)
                labels = [ax.Title ax.Subtitle ax.XLabel ax.ZLabel];
                for y = reshape(ax.YAxis, 1, []); labels = [labels y.Label]; end %#ok<AGROW>
                for x = [ax.Colorbar ax.Legend labels]
                    if isvalid(x) && ~any(O == x); O(end+1, 1) = x; end %#ok<AGROW>
                end
            end
            O = O(arrayfun(@(o) startsWith(class(o), "matlab.graphics."), O));
            isAxes = arrayfun(@(o) isa(o, 'matlab.graphics.axis.AbstractAxes'), O);
            O = [O(isAxes); O(~isAxes)];
            props = PlotAesthetics.SizeProps;
            todo = cell(0, 3);   % object, property, scaled value: read before anything is set
            for o = reshape(O, 1, [])
                follows = isa(o, 'matlab.graphics.primitive.Text') || isa(o, 'matlab.graphics.illustration.Legend') || ...
                    isa(o, 'matlab.graphics.illustration.ColorBar');   % a font that can follow its axes'
                for p = props
                    if ~isprop(o, p); continue; end
                    if p == "FontSize" && follows && strcmp(o.FontSizeMode, 'auto'); continue; end   % follows its axes'
                    if p == "FontSize" && isprop(o, 'FontUnits') && strcmp(o.FontUnits, 'normalized'); continue; end
                    v = get(o, p);
                    if ~isnumeric(v) || isempty(v); continue; end
                    todo(end+1, :) = {o, char(p), round(v * s ^ (1 + (p == "SizeData")), 9)}; %#ok<AGROW>   % (rounded: scaled back, the same value)
                end
            end
            for i = 1:size(todo, 1)
                try
                    set(todo{i, 1}, todo{i, 2}, todo{i, 3});
                catch
                end
            end
        end

        function [v, ok] = parseColor(txt)
            %parseColor  A color from text: a name, #rrggbb, "r g b" (0-1 or 0-255), or a word.
            %   The words none, flat, auto and interp are kept as text (the
            %   object decides whether it takes them). OK is false when TXT
            %   is none of these.
            txt = lower(strtrim(string(txt)));
            ok = true;
            if any(txt == ["none" "flat" "auto" "interp"])
                v = txt;
                return
            end
            nums = str2double(split(strtrim(regexprep(txt, '[\[\],;]', ' '))));
            if numel(nums) == 3 && all(isfinite(nums))
                if any(nums > 1); nums = nums / 255; end
                v = reshape(min(max(nums, 0), 1), 1, 3);
                return
            end
            try
                v = validatecolor(txt);
            catch
                v = [];
                ok = false;
            end
        end

        function v = typedValue(P, v, opts)
            %typedValue  V as property P takes it: a color from text, on / off from true / false.
            %   V = PlotAesthetics.typedValue(P, V), P an entry of
            %   editableProperties (or of catalog), is what the aesthetics
            %   editor and the command line (PlotPartNode) make of a value
            %   given for it: a color as text ("red", "#1f77b4", "0.2 0.4
            %   0.6") becomes [r g b], or stays a word the objects take
            %   (none, flat, auto, interp: parseColor); true / false (1 / 0)
            %   for an on / off property becomes "on" / "off". Text that
            %   is no color raises PlotAesthetics:BadValue.
            %   Strict=true (the command line, where no control limits
            %   what is typed) also refuses, with PlotAesthetics:BadValue,
            %   what the editor's controls cannot give: a color that is
            %   not three numbers 0-1; a number that is not one finite
            %   number within P.Limits; a vector that is not two numbers;
            %   a choice that is none of P.Choices (its ChoiceLabels are
            %   taken too, "dashed" for "--", whatever the case, and come
            %   back as the choice); on / off that is neither; a font or
            %   a colormap that is not one word of text (a colormap: a
            %   function on the path).
            arguments
                P (1,1) struct
                v
                opts.Strict (1,1) logical = false
            end
            if P.Type == "color" && (isstring(v) || ischar(v))
                txt = string(v);
                [v, good] = PlotAesthetics.parseColor(txt);
                if ~good
                    error('PlotAesthetics:BadValue', '"%s" is not a color.', strjoin(txt, " "));
                end
            elseif P.Type == "onoff" && (islogical(v) || isnumeric(v))
                v = string(matlab.lang.OnOffSwitchState(v));
            end
            if ~opts.Strict; return; end
            if ischar(v); v = string(v); end
            isText = isstring(v) && isscalar(v) && ~ismissing(v);
            bad = "";
            switch P.Type
                case "color"
                    if ~isText && ~(isnumeric(v) && numel(v) == 3 && all(isfinite(v(:)) & v(:) >= 0 & v(:) <= 1))
                        bad = "a color: a name, #rrggbb, or three numbers 0-1";
                    end
                case "number"
                    if ~(isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v) && v >= P.Limits(1) && v <= P.Limits(2))
                        bad = sprintf("one number from %g to %g", P.Limits(1), P.Limits(2));
                    end
                case "vector"
                    if ~(isnumeric(v) && numel(v) == 2 && isreal(v) && all(isfinite(v(:))))
                        bad = "two numbers";
                    end
                case "choice"
                    k = [];
                    if isText
                        k = find(strcmpi(P.Choices, v), 1);
                        if isempty(k); k = find(strcmpi(P.ChoiceLabels, v), 1); end
                    end
                    if isempty(k)
                        bad = "one of " + strjoin(P.Choices, ", ");
                    else
                        v = P.Choices(k);
                    end
                case "onoff"
                    if ~(isText && ismember(lower(v), ["on" "off"]))
                        bad = "on or off (true or false)";
                    else
                        v = lower(v);
                    end
                case "font"
                    if ~(isText && strlength(v) > 0); bad = "a font's name"; end
                case "colormap"
                    if ~(isText && ismember(exist(char(v)), [2 5])) %#ok<EXIST> a colormap function
                        bad = "a colormap function's name (parula, turbo, gray, blueWhiteRed, ...)";
                    end
            end
            if bad ~= ""
                error('PlotAesthetics:BadValue', '%s takes %s.', P.Name, bad);
            end
        end

        function s = valueText(v)
            %valueText  A rule value for people: #rrggbb for a color, else the value.
            if isnumeric(v) && numel(v) == 3 && all(v >= 0 & v <= 1)
                s = string(sprintf('#%02X%02X%02X', round(255 * v)));
            elseif isnumeric(v) && isscalar(v)
                s = string(sprintf('%.4g', v));
            elseif isnumeric(v)
                s = string(mat2str(v, 4));
            else
                s = string(v);
            end
        end

        %% --- editing --------------------------------------------------------------
        function enableEditing(target, context)
            %enableEditing  Right-click any component drawn in TARGET to edit its aesthetics.
            %   CONTEXT (a struct; renderFigure builds it) is kept on TARGET:
            %   kind, id, title, root (the layout or axes drawn), target
            %   (TARGET), plotRules, onGoto (called with a part's role and its
            %   panel's id by the menu's "Go to setting"; [] or absent: no item),
            %   onRemember (called with the plot's new rules; [] = they cannot
            %   be saved with the plot), redraw (draws the plot again with
            %   given plot rules), design (the PlotDesign drawn in) and
            %   followsDesign (redrawn when another design is chosen:
            %   PlotDesign.track). Every component gets its own context menu
            %   (UserData = the component), since a uifigure does not say which
            %   object was right-clicked; its Design submenu is filled when
            %   the menu opens. With onAxisEdit (called with the ids of the
            %   panels to change, a string row, and a struct of the panel
            %   fields to set: xLabel, yLabel, xSide, ySide; renderFigure's)
            %   a panel's x or y label also gets "Edit label text..."
            %   (blank: the automatic label), "Move to top" / "Move to
            %   bottom" (x) or "Move to right" / "Move to left" (y; not on a
            %   yyaxis, which has a y axis each side) and "Move every
            %   panel's X axis to top" (... Y axis to right, ...: every
            %   panel in one call, those of context.panelIds when given,
            %   else every panel drawn); a panel's axes get the same for
            %   both of its axes ("Edit X label text...", "Edit Y label
            %   text...", "Move X axis to top", "Move Y axis to right" and
            %   the every-panel moves), so a label that shows nothing (a
            %   time stack's inner one) can still be set.
            %   Each menu is made with its first item, "Edit aesthetics...",
            %   alone; the others are made when it first opens (fillMenu,
            %   from its ContextMenuOpeningFcn; what they will be is its
            %   appdata ItemsKey), since every menu item is a web component
            %   a uifigure draws: made at once they took most of a
            %   preview's drawing time. menuOf(H) makes them without
            %   opening it. A component that has a menu made for it with
            %   the same onGoto and onAxisEdit (a part renderFigure kept
            %   from its last drawing: Reuse) keeps it. With context.menuRoot
            %   (an array of axes, hosts included) only the components under
            %   those get a menu, while the edits still apply to context.root
            %   (renderProbeFigure: a page of tiles gets menus on the probe
            %   axes, one tile, the title and the legend, not on every part
            %   of every tile).
            fig = ancestor(target, 'figure');
            if isempty(fig); return; end
            setappdata(target, PlotAesthetics.ContextKey, context);
            menuRoot = context.root;   % the components that get a menu: all of them, or context.menuRoot (renderProbeFigure: the
            if isfield(context, 'menuRoot') && ~isempty(context.menuRoot); menuRoot = context.menuRoot; end   % probe, one tile, the title, the legend)
            T = PlotAesthetics.components(menuRoot);
            for i = find(ismember(T.Role, ["legend" "colorbar"])).'
                setappdata(T.Handles{i}(1), 'PlotAestheticsHolder', target);   % not inside TARGET when it is an axes
            end
            L = PlotAesthetics.layoutsIn(menuRoot);
            objs = [L, T.Handles{:}];
            roles = repmat("", 1, numel(L));   % each object's role, a panel's label (tile > 0) apart
            for i = 1:height(T)
                r = "";
                if T.Tile(i) > 0; r = T.Role(i); end
                roles = [roles repmat(r, 1, numel(T.Handles{i}))]; %#ok<AGROW>
            end
            keep = isvalid(objs);
            keep(keep) = arrayfun(@(o) isprop(o, 'ContextMenu'), objs(keep));
            objs = objs(keep);
            roles = roles(keep);
            axisMenu = isfield(context, 'onAxisEdit') && ~isempty(context.onAxisEdit);
            goto = isfield(context, 'onGoto') && ~isempty(context.onGoto);
            flags = [goto axisMenu];   % what a menu's items are made for
            old = findall(fig, '-depth', 1, 'Type', 'uicontextmenu', 'Tag', PlotAesthetics.MenuTag);   % (a figure's children: its whole tree is slow to walk in the app)
            has = false(1, numel(objs));   % an object that keeps its menu: one made for it alike (a part renderFigure kept, Reuse)
            for k = 1:numel(old)
                o = old(k).UserData;
                if ~isgraphics(o)
                    delete(old(k));   % its object was redrawn away
                    continue
                end
                i = find(o == objs, 1);
                if isempty(i); continue; end   % another plot's
                if isequal(o.ContextMenu, old(k)) && isequal(getappdata(old(k), 'PlotAestheticsFlags'), flags)
                    has(i) = true;
                else
                    delete(old(k));   % it is given a fresh menu below
                end
            end
            % One menu per object: on a graphics canvas the opening event does not say which object was
            % right-clicked (it has no ContextObject). Its further items wait until it opens (fillMenu).
            for i = find(~has)
                o = objs(i);
                cm = uicontextmenu(fig, 'Tag', PlotAesthetics.MenuTag, 'UserData', o, ...
                    'ContextMenuOpeningFcn', @PlotAesthetics.onMenuOpening);
                uimenu(cm, 'Text', 'Edit aesthetics...', 'MenuSelectedFcn', @PlotAesthetics.onMenuEdit);
                axisRole = "";   % a panel's label or axes: its axis items
                if axisMenu && ismember(roles(i), ["xlabel" "ylabel" "axes" "rasterAxes"]); axisRole = roles(i); end
                setappdata(cm, PlotAesthetics.ItemsKey, struct('goto', goto, 'axis', axisRole, 'more', {{}}));
                setappdata(cm, 'PlotAestheticsFlags', flags);
                o.ContextMenu = cm;
            end
            PlotDesign.track(target);
        end

        function cm = menuOf(h)
            %menuOf  The right-click menu enableEditing gave component H, with every item made (fillMenu); [] when it has none.
            cm = [];
            if ~isprop(h, 'ContextMenu') || isempty(h.ContextMenu) || ~isvalid(h.ContextMenu); return; end
            cm = h.ContextMenu;
            PlotAesthetics.fillMenu(cm);
        end

        function fillMenu(cm)
            %fillMenu  Make the items of a right-click menu of enableEditing's that wait until it opens (once).
            %   After "Edit aesthetics...": the items others asked for
            %   (addMenuItem: FigureDataTips' "Data tip fields..."), "Go to
            %   setting" (with the context's onGoto), a panel's x or y
            %   label's or axes' own items (with onAxisEdit) and the Design
            %   submenu (filled each time the menu opens: onMenuOpening).
            if isempty(cm) || ~isvalid(cm) || ~isappdata(cm, PlotAesthetics.ItemsKey); return; end
            S = getappdata(cm, PlotAesthetics.ItemsKey);
            rmappdata(cm, PlotAesthetics.ItemsKey);
            o = cm.UserData;
            for f = reshape(S.more, 1, [])
                f{1}(cm);
            end
            if S.goto
                uimenu(cm, 'Text', 'Go to setting', 'Tag', PlotAesthetics.GotoTag, 'MenuSelectedFcn', @PlotAesthetics.onMenuGoto);
            end
            if ismember(S.axis, ["xlabel" "ylabel"]) && isgraphics(o)
                axisItems(cm, o, S.axis);
            elseif ismember(S.axis, ["axes" "rasterAxes"]) && isgraphics(o)
                axesItems(cm, o);
            end
            uimenu(cm, 'Text', 'Design', 'Tag', PlotDesign.MenuTag);
        end

        function addMenuItem(cm, make)
            %addMenuItem  Have MAKE(CM) add items to a right-click menu of enableEditing's, just after "Edit aesthetics...".
            %   While the menu's further items wait (fillMenu) they are made
            %   with them, first; in a menu whose items are made already,
            %   now, and moved up to just after "Edit aesthetics...".
            if isappdata(cm, PlotAesthetics.ItemsKey)
                S = getappdata(cm, PlotAesthetics.ItemsKey);
                S.more{end+1} = make;
                setappdata(cm, PlotAesthetics.ItemsKey, S);
                return
            end
            was = cm.Children;
            make(cm);
            kids = cm.Children;   % newest first
            isOld = arrayfun(@(c) any(c == was), kids);
            added = kids(~isOld);
            edit = findobj(was, 'flat', 'Text', 'Edit aesthetics...');
            if isempty(added) || isempty(edit); return; end
            kids = kids(isOld);
            i = find(kids == edit(1), 1);
            cm.Children = [kids(1:i-1); added; kids(i:end)];
        end

        function d = edit(h)
            %edit  Open the aesthetics editor on component H of a figure renderFigure drew.
            %   Errors (PlotAesthetics:NotEditable) when H is not part of an
            %   editable plot.
            ctx = PlotAesthetics.contextOf(h);
            if isempty(ctx)
                error('PlotAesthetics:NotEditable', 'This is not part of a figure drawn by renderFigure or renderChronux in a visible figure.');
            end
            d = PlotAestheticsDialog(ctx, h);
        end

        function [ctx, holder] = contextOf(h)
            %contextOf  The editing context of the plot H belongs to ([] when none).
            ctx = [];
            holder = [];
            o = h;
            while ~isempty(o) && isvalid(o)
                if isappdata(o, PlotAesthetics.ContextKey)
                    c = getappdata(o, PlotAesthetics.ContextKey);
                    if isstruct(c) && isgraphics(c.root)
                        ctx = c;
                        holder = o;
                    end
                    return
                end
                if isappdata(o, 'PlotAestheticsHolder')
                    o = getappdata(o, 'PlotAestheticsHolder');
                    continue
                end
                o = o.Parent;
            end
        end
    end

    methods (Static, Hidden)
        function onMenuOpening(cm, ~)
            %onMenuOpening  Make the menu's waiting items (fillMenu), then fill the Design submenu: every design (the chosen one ticked), then save.
            PlotAesthetics.fillMenu(cm);
            dm = findobj(cm.Children, 'flat', 'Tag', PlotDesign.MenuTag);
            h = cm.UserData;
            if isempty(dm) || isempty(h) || ~isvalid(h); return; end
            try
                PlotDesign.fillMenu(dm, h);
            catch
            end
        end

        function onMenuGoto(menu, ~)
            %onMenuGoto  "Go to setting": the editor setting that controls the right-clicked part.
            h = menu.Parent.UserData;
            if isempty(h) || ~isvalid(h); return; end
            ctx = PlotAesthetics.contextOf(h);
            if isempty(ctx) || ~isfield(ctx, 'onGoto') || isempty(ctx.onGoto); return; end
            [role, panel] = PlotAesthetics.partOf(h, ctx);
            try
                ctx.onGoto(role, panel);
            catch ME
                fig = ancestor(h, 'figure');
                if ~isempty(fig); uialert(fig, ME.message, 'Go to setting'); end
            end
        end

        function onMenuLabel(menu, ~)
            %onMenuLabel  "Edit label text...": the panel's own text for the right-clicked x or y label (blank: automatic).
            h = menu.Parent.UserData;
            if isempty(h) || ~isvalid(h); return; end
            ctx = PlotAesthetics.contextOf(h);
            if isempty(ctx); return; end
            [role, panel] = PlotAesthetics.partOf(h, ctx);
            if panel == "" || ~ismember(role, ["xlabel" "ylabel"]); return; end
            axisName = upper(extractBefore(role, 2));
            was = PlotAesthetics.typedLabel(ctx, panel, lower(axisName), strjoin(string(h.String), " "));
            [txt, ok] = askLabelText(ancestor(h, 'figure'), axisName, panel, was);
            if ~ok || txt == was; return; end   % unchanged: an automatic label stays automatic
            PlotAesthetics.axisEdit(h, struct(char(lower(axisName) + "Label"), txt));
        end

        function onMenuAxesLabel(menu, ~)
            %onMenuAxesLabel  "Edit X label text..." / "Edit Y label text..." on a panel's axes (menu UserData: "x" or "y"): the panel's own text for that label.
            %   The label need not show anything: a time stack's inner
            %   panel draws no x label, but the text is kept for the panel.
            ax = menu.Parent.UserData;
            if isempty(ax) || ~isvalid(ax); return; end
            ctx = PlotAesthetics.contextOf(ax);
            if isempty(ctx); return; end
            [~, panel] = PlotAesthetics.partOf(ax, ctx);
            if panel == ""; return; end
            letter = string(menu.UserData);
            lab = ax.XLabel;
            if letter == "y"; lab = ax.YAxis(1).Label; end   % (a yyaxis: its left one, as panelAxes sets it)
            was = PlotAesthetics.typedLabel(ctx, panel, letter, strjoin(string(lab.String), " "));
            [txt, ok] = askLabelText(ancestor(ax, 'figure'), upper(letter), panel, was);
            if ~ok || txt == was; return; end
            PlotAesthetics.axisEdit(ax, struct(char(letter + "Label"), txt));
        end

        function txt = typedLabel(ctx, panel, letter, shown)
            %typedLabel  The text "Edit label text..." starts with: the panel's own x or y label as typed (its label variables unfilled, the context's ownLabels), else SHOWN (what is drawn: the automatic label).
            txt = shown;
            if ~isfield(ctx, 'ownLabels') || ~isstruct(ctx.ownLabels); return; end
            k = find(ctx.ownLabels.id == panel, 1);
            if isempty(k); return; end
            own = ctx.ownLabels.(char(letter))(k);
            if own ~= ""; txt = own; end
        end

        function onMenuSide(menu, ~)
            %onMenuSide  "Move to top" / "bottom" / "right" / "left": the right-clicked label's (or axes') axis to that side (menu UserData: the change).
            h = menu.Parent.UserData;
            if isempty(h) || ~isvalid(h); return; end
            PlotAesthetics.axisEdit(h, menu.UserData);
        end

        function onMenuSideAll(menu, ~)
            %onMenuSideAll  "Move every panel's X axis to top" (...): that axis of every panel of the figure to that side, in one edit (menu UserData: the change).
            h = menu.Parent.UserData;
            if isempty(h) || ~isvalid(h); return; end
            PlotAesthetics.axisEdit(h, menu.UserData, true);
        end

        function axisEdit(h, change, every)
            %axisEdit  Set the panel fields CHANGE (xLabel, yLabel, xSide, ySide) of the panel the label or axes H is in, through the context's onAxisEdit.
            %   axisEdit(H, CHANGE, true) sets them on every panel of the
            %   plot in one call: the context's panelIds when it has them
            %   (renderFigure's: every panel of the figure), else every
            %   panel drawn.
            if nargin < 3; every = false; end
            ctx = PlotAesthetics.contextOf(h);
            if isempty(ctx) || ~isfield(ctx, 'onAxisEdit') || isempty(ctx.onAxisEdit)
                error('PlotAesthetics:NotEditable', 'This label is not part of a figure whose panels can be edited.');
            end
            [~, panel] = PlotAesthetics.partOf(h, ctx);
            if panel == ""; return; end
            if every
                if isfield(ctx, 'panelIds') && ~isempty(ctx.panelIds)
                    panel = reshape(string(ctx.panelIds), 1, []);
                else
                    T = PlotAesthetics.components(ctx.root);
                    panel = reshape(unique(T.TileName(T.Tile > 0 & ismember(T.Role, ["axes" "rasterAxes"])), 'stable'), 1, []);
                end
            end
            try
                ctx.onAxisEdit(panel, change);
            catch ME
                fig = ancestor(h, 'figure');
                if ~isempty(fig) && isvalid(fig); uialert(fig, ME.message, 'Axis label'); end
            end
        end

        function [role, panel] = partOf(h, ctx)
            %partOf  The role of the part H is (a layout: the plot's title) and the id of the panel it is in ("" for the figure's own).
            T = PlotAesthetics.components(ctx.root);
            role = "";
            panel = "";
            k = [];
            if isa(h, 'matlab.graphics.layout.TiledChartLayout')
                k = find(T.Role == "plotTitle", 1);
            else
                for i = 1:height(T)
                    if any(arrayfun(@(x) isequal(x, h), T.Handles{i})); k = i; break; end
                end
                if isempty(k)
                    ax = ancestor(h, 'axes');
                    k = find(ismember(T.Role, ["axes" "rasterAxes"]) & arrayfun(@(c) isequal(T.Handles{c}(1), ax), (1:height(T)).'), 1);
                end
            end
            if isempty(k); return; end
            role = T.Role(k);
            if T.Tile(k) > 0; panel = T.TileName(k); end
        end

        function onMenuEdit(menu, ~)
            %onMenuEdit  "Edit aesthetics...": the editor on the right-clicked object.
            h = menu.Parent.UserData;
            if isempty(h) || ~isvalid(h); return; end
            try
                PlotAesthetics.edit(h);
            catch ME
                fig = ancestor(h, 'figure');
                if ~isempty(fig); uialert(fig, ME.message, 'Plot aesthetics'); end
            end
        end

        function L = layoutsIn(target)
            %layoutsIn  The tiled layouts in TARGET (and TARGET itself), as a row.
            L = findall(target, 'Type', 'tiledlayout');
            L = reshape(flipud(L(:)), 1, []);
        end

        function axs = axesIn(target)
            %axesIn  The axes in TARGET, in tile order (then the order drawn).
            if isa(target, 'matlab.graphics.axis.Axes')
                axs = reshape(target, [], 1);
                if numel(axs) > 1   % an array of axes (apply over one panel's tiles, a menuRoot): its hidden hosts apart
                    axs = axs(~ismember({axs.Tag}, {'legendHost' 'noteHost' 'titleHost'}));
                end
                return
            end
            axs = flipud(findall(target, 'Type', 'axes'));
            axs = axs(~strcmp(get(axs, {'HandleVisibility'}), 'off'));   % an app's overlay over the drawing (the analysis app's Arrange): no part of it
            if isempty(axs); axs = gobjects(0, 1); return; end   % nothing drawn (a figure without panels): no Tag to read
            axs = axs(~ismember({axs.Tag}, {'legendHost' 'noteHost' 'titleHost'}));   % hidden hosts of a legend outside the grid (placeLegend), of the note (drawNote) and of a figure's title (renderFigure)
            n = numel(axs);
            chains = cell(n, 1);   % the tiles from the outermost layout in: a nested layout's tile, then the tile within it (a PSTH's
            for k = 1:n            % raster and rate panel; a figure panel's axes beside its note's band, in a coherence pair: three deep)
                L = axs(k).Layout;
                c = Inf;
                if isscalar(L) && isprop(L, 'Tile') && isnumeric(L.Tile)   % (renderFigure's axes sit in no tiled layout: drawn order)
                    c = L.Tile;
                    p = axs(k).Parent;
                    while isa(p, 'matlab.graphics.layout.TiledChartLayout') && isa(p.Parent, 'matlab.graphics.layout.TiledChartLayout') ...
                            && isnumeric(p.Layout.Tile)
                        c = [p.Layout.Tile c]; %#ok<AGROW>
                        p = p.Parent;
                    end
                end
                chains{k} = c;
            end
            depth = max([1; cellfun(@numel, chains)]);
            tile = zeros(n, depth + 1);   % a shorter chain ends in zeros: an outer tile before the tiles nested in it
            for k = 1:n
                tile(k, 1:numel(chains{k})) = chains{k};
            end
            [~, o] = sortrows([tile (1:n).']);
            axs = reshape(axs(o), 1, []);
        end

        function s = typeName(h)
            %typeName  The short class name of H (Line, Patch, Axes, ...).
            parts = split(string(class(h)), ".");
            s = parts(end);
        end

        function v = normalizeValue(v, where)
            %normalizeValue  A rule value: a double row, or a string scalar.
            if isa(v, 'matlab.lang.OnOffSwitchState'); v = string(v); end
            if ischar(v) || (isstring(v) && isscalar(v))
                v = string(v);
            elseif isnumeric(v) || islogical(v)
                v = reshape(double(v), 1, []);
                if ~ismember(size(v, 2), [1 2 3])
                    error('PlotAesthetics:BadRule', '%s: a value is a number, two numbers, a color [r g b] or text.', where);
                end
            else
                error('PlotAesthetics:BadRule', '%s: a value is a number, two numbers, a color [r g b] or text.', where);
            end
        end

        function C = catalog()
            %catalog  Every property the editor knows: label, control type and limits.
            lineStyles = ["-" "--" ":" "-." "none"];
            lineLabels = ["solid" "dashed" "dotted" "dash-dot" "none"];
            markers = ["none" "o" "square" "diamond" "^" "v" ">" "<" "+" "*" "." "x" "_" "|" "pentagram" "hexagram"];
            markerLabels = ["none" "circle" "square" "diamond" "triangle up" "triangle down" "triangle right" ...
                "triangle left" "plus" "asterisk" "point" "cross" "horizontal line" "vertical line" "pentagram" "hexagram"];
            locations = ["best" "bestoutside" "north" "south" "east" "west" "northeast" "northwest" "southeast" ...
                "southwest" "northoutside" "southoutside" "eastoutside" "westoutside" "layout" "none"];
            colorHint = "A name (red), #rrggbb or r g b";
            C = struct();
            C.Visible = prop("Visible", "onoff");
            C.Color = prop("Color", "color", Hint=colorHint + "; none hides it");
            C.FaceColor = prop("Fill color", "color", Hint=colorHint + "; none, or flat (per-point colors)");
            C.EdgeColor = prop("Edge color", "color", Hint=colorHint + "; none, or flat");
            C.MarkerEdgeColor = prop("Marker edge color", "color", Hint=colorHint + "; auto (the line's), none, or flat");
            C.MarkerFaceColor = prop("Marker fill color", "color", Hint=colorHint + "; auto, none, or flat");
            C.BackgroundColor = prop("Background", "color", Hint=colorHint + "; none");
            C.XColor = prop("X axis color", "color", Hint=colorHint);
            C.YColor = prop("Y axis color", "color", Hint=colorHint);
            C.GridColor = prop("Grid color", "color", Hint=colorHint);
            C.TextColor = prop("Text color", "color", Hint=colorHint);
            C.BoxFaceColor = prop("Box fill color", "color", Hint=colorHint);
            C.BoxEdgeColor = prop("Box edge color", "color", Hint=colorHint);
            C.BoxMedianLineColor = prop("Median color", "color", Hint=colorHint);
            C.WhiskerLineColor = prop("Whisker color", "color", Hint=colorHint);
            C.MarkerColor = prop("Outlier color", "color", Hint=colorHint);
            C.LineStyle = prop("Line style", "choice", Choices=lineStyles, ChoiceLabels=lineLabels);
            C.WhiskerLineStyle = prop("Whisker style", "choice", Choices=lineStyles, ChoiceLabels=lineLabels);
            C.GridLineStyle = prop("Grid style", "choice", Choices=lineStyles, ChoiceLabels=lineLabels);
            C.LineWidth = prop("Line width", "number", Limits=[0.1 20], Step=0.25);
            C.Marker = prop("Marker", "choice", Choices=markers, ChoiceLabels=markerLabels);
            C.MarkerStyle = prop("Outlier marker", "choice", Choices=markers, ChoiceLabels=markerLabels);
            C.MarkerSize = prop("Marker size", "number", Limits=[0.5 60], Step=1);
            C.SizeData = prop("Marker area", "number", Limits=[1 2000], Step=5, Hint="Points squared");
            C.FaceAlpha = prop("Fill opacity", "number", Limits=[0 1], Step=0.05);
            C.EdgeAlpha = prop("Edge opacity", "number", Limits=[0 1], Step=0.05);
            C.Alpha = prop("Opacity", "number", Limits=[0 1], Step=0.05);
            C.MarkerFaceAlpha = prop("Marker fill opacity", "number", Limits=[0 1], Step=0.05);
            C.MarkerEdgeAlpha = prop("Marker edge opacity", "number", Limits=[0 1], Step=0.05);
            C.BoxFaceAlpha = prop("Box fill opacity", "number", Limits=[0 1], Step=0.05);
            C.GridAlpha = prop("Grid opacity", "number", Limits=[0 1], Step=0.05);
            C.BarWidth = prop("Bar width", "number", Limits=[0.05 1], Step=0.05, Hint="Share of the space between bars");
            C.BoxWidth = prop("Box width", "number", Limits=[0.01 5], Step=0.05, Hint="In x units");
            C.CapSize = prop("Cap size", "number", Limits=[0 40], Step=1);
            C.FontSize = prop("Font size", "number", Limits=[4 48], Step=1);
            C.FontWeight = prop("Font weight", "choice", Choices=["normal" "bold"]);
            C.FontAngle = prop("Font angle", "choice", Choices=["normal" "italic"]);
            C.FontName = prop("Font", "font");
            C.TickDir = prop("Tick direction", "choice", Choices=["in" "out" "both" "none"]);
            C.TickLength = prop("Tick length", "vector", Hint="Two numbers, fractions of the axis length: 2-D and 3-D (e.g. 0.01 0.025)");
            C.TickDirection = prop("Tick direction", "choice", Choices=["in" "out" "both"]);
            C.Box = prop("Box", "onoff");
            C.XGrid = prop("X grid", "onoff");
            C.YGrid = prop("Y grid", "onoff");
            C.XMinorTick = prop("X minor ticks", "onoff");
            C.YMinorTick = prop("Y minor ticks", "onoff");
            C.Location = prop("Location", "choice", Choices=locations);
            C.Orientation = prop("Orientation", "choice", Choices=["vertical" "horizontal"]);
            C.NumColumns = prop("Columns", "number", Limits=[1 12], Step=1);
            C.Colormap = prop("Colormap", "colormap", Hint="A colormap function: parula, turbo, hot, gray, blueWhiteRed, ...");
            for f = string(fieldnames(C)).'
                C.(f).Name = f;
            end
        end

        function L = classLists()
            %classLists  The properties offered per object type, in the editor's order.
            L = struct();
            marker = ["Marker" "MarkerSize" "MarkerEdgeColor" "MarkerFaceColor"];
            L.Line = ["Visible" "Color" "LineStyle" "LineWidth" marker];
            L.Stair = L.Line;
            L.Patch = ["Visible" "FaceColor" "FaceAlpha" "EdgeColor" "EdgeAlpha" "LineStyle" "LineWidth"];
            L.Area = L.Patch;
            L.ConstantLine = ["Visible" "Color" "Alpha" "LineStyle" "LineWidth"];
            L.ConstantRegion = ["Visible" "FaceColor" "FaceAlpha" "EdgeColor" "LineStyle" "LineWidth"];
            L.Bar = ["Visible" "FaceColor" "FaceAlpha" "EdgeColor" "EdgeAlpha" "LineStyle" "LineWidth" "BarWidth"];
            L.ErrorBar = ["Visible" "Color" "LineStyle" "LineWidth" "CapSize" marker];
            L.BoxChart = ["Visible" "BoxFaceColor" "BoxFaceAlpha" "BoxEdgeColor" "BoxMedianLineColor" ...
                "WhiskerLineColor" "WhiskerLineStyle" "LineWidth" "BoxWidth" "MarkerStyle" "MarkerSize" "MarkerColor"];
            L.Scatter = ["Visible" "Marker" "SizeData" "MarkerFaceColor" "MarkerEdgeColor" "MarkerFaceAlpha" ...
                "MarkerEdgeAlpha" "LineWidth"];
            L.ViolinPlot = ["Visible" "FaceColor" "FaceAlpha" "EdgeColor" "LineStyle" "LineWidth"];
            L.Image = "Visible";
            L.Text = ["Visible" "Color" "FontSize" "FontWeight" "FontAngle" "FontName" "BackgroundColor" "EdgeColor"];
            L.Axes = ["Visible" "Color" "XColor" "YColor" "LineWidth" "FontSize" "FontName" "TickDir" "TickLength" "Box" ...
                "XGrid" "YGrid" "GridColor" "GridAlpha" "GridLineStyle" "XMinorTick" "YMinorTick" "Colormap"];
            L.Legend = ["Visible" "FontSize" "FontName" "Location" "Orientation" "NumColumns" "Box" "Color" "EdgeColor" "TextColor"];
            L.ColorBar = ["Visible" "FontSize" "FontName" "Color" "LineWidth" "TickDirection" "Box"];
        end

        function O = classLabels()
            %classLabels  Labels that differ by object type.
            O = struct();
            O.Axes = struct('Color', "Background", 'LineWidth', "Axis line width", 'FontSize', "Tick font size");
            O.Legend = struct('Color', "Background", 'EdgeColor', "Box color");
            O.ColorBar = struct('Color', "Tick color", 'LineWidth', "Outline width");
            O.Text = struct('EdgeColor', "Box color");
            O.Patch = struct('LineStyle', "Edge style", 'LineWidth', "Edge width");
            O.Bar = struct('LineStyle', "Edge style", 'LineWidth', "Edge width");
            O.Scatter = struct('LineWidth', "Marker edge width");
        end
    end
end


function kids = otherSideChildren(ax, have)
%otherSideChildren  The children of the side of a yyaxis AX that is not active, but for those in HAVE.
%   The active side is made active again after; nothing drawn changes.
kids = gobjects(0, 1);
side = ax.YAxisLocation;
other = 'right';
if strcmp(side, 'right'); other = 'left'; end
try
    yyaxis(ax, other);
    k = flipud(allchild(ax));
    yyaxis(ax, side);
catch
    return
end
for i = 1:numel(k)
    if ~any(k(i) == have); kids(end+1, 1) = k(i); end %#ok<AGROW>
end
end


function axisItems(cm, h, role)
%axisItems  A panel's x or y label's own items in its menu CM: its text, and its axis (and every panel's) to the other side.
%   The side is the one the label's axes do not show now; a yyaxis (a y
%   axis on each side) has no y side to move to.
uimenu(cm, 'Text', 'Edit label text...', 'Separator', 'on', 'MenuSelectedFcn', @PlotAesthetics.onMenuLabel);
ax = ancestor(h, 'axes');
if isempty(ax); return; end
sideItems(cm, ax, extractBefore(role, 2), "Move to ");
end


function axesItems(cm, ax)
%axesItems  A panel's axes' own items in its menu CM: both labels' text, and each axis (and every panel's) to the other side.
%   As a label's menu (axisItems) for both axes at once, so a label that
%   shows nothing (a time stack's inner panel's x label) can be set too.
uimenu(cm, 'Text', 'Edit X label text...', 'Separator', 'on', 'UserData', "x", 'MenuSelectedFcn', @PlotAesthetics.onMenuAxesLabel);
uimenu(cm, 'Text', 'Edit Y label text...', 'UserData', "y", 'MenuSelectedFcn', @PlotAesthetics.onMenuAxesLabel);
sideItems(cm, ax, "x", "Move X axis to ");
sideItems(cm, ax, "y", "Move Y axis to ");
end


function sideItems(cm, ax, letter, own)
%sideItems  "<OWN><side>" and "Move every panel's X axis to <side>" (LETTER "x" or "y") in menu CM: the side AX does not show that axis on now.
%   A yyaxis (a y axis on each side) has no y side to move to: no y items.
if letter == "x"
    side = "top";
    if strcmp(ax.XAxisLocation, 'top'); side = "bottom"; end
elseif isscalar(ax.YAxis)
    side = "right";
    if strcmp(ax.YAxisLocation, 'right'); side = "left"; end
else
    return
end
change = struct(char(letter + "Side"), side);
uimenu(cm, 'Text', char(own + side), 'UserData', change, 'MenuSelectedFcn', @PlotAesthetics.onMenuSide);
uimenu(cm, 'Text', char("Move every panel's " + upper(letter) + " axis to " + side), 'UserData', change, ...
    'MenuSelectedFcn', @PlotAesthetics.onMenuSideAll);
end


function C = addText(C, h, role, tile, name)
%addText  A title or label, when it shows something.
if isempty(h) || ~isvalid(h); return; end
s = h.String;
if isempty(s) || all(strlength(string(s)) == 0); return; end
C(end+1) = struct('h', h, 'role', role, 'group', "", 'tile', tile, 'name', name);
end


function p = prop(label, type, o)
%prop  One catalog entry (PlotAesthetics.catalog).
arguments
    label (1,1) string
    type (1,1) string
    o.Limits (1,2) double = [-Inf Inf]
    o.Step (1,1) double = 1
    o.Choices (1,:) string = string.empty(1, 0)
    o.ChoiceLabels (1,:) string = string.empty(1, 0)
    o.Hint (1,1) string = ""
end
if isempty(o.ChoiceLabels); o.ChoiceLabels = o.Choices; end
p = struct('Name', "", 'Label', label, 'Type', type, 'Limits', o.Limits, 'Step', o.Step, ...
    'Choices', o.Choices, 'ChoiceLabels', o.ChoiceLabels, 'Hint', o.Hint);
end


function s = textOf(v)
%textOf  A text field of a rule as a string scalar (missing when it is not text).
if ischar(v) || (isstring(v) && isscalar(v))
    s = string(v);
elseif isempty(v) && (isnumeric(v) || isstring(v))
    s = "";
else
    s = string(missing);
end
end
