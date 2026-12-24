function onKeyPress(obj, evt)
%onKeyPress  The figure's key presses: on the Figures tab the editor's supersections and sections, the search field, the columns, the panels and the observations.
%   EVT is the WindowKeyPressFcn event (Key, Modifier, Character). Only
%   with the Figures tab showing (but Escape during an Arrange drag or
%   Set corners, and Ctrl+Shift+D, the Database window:
%   LabBridge.isWindowKey); Cmd instead of
%   Ctrl on a Mac; a digit on the digit row or the number pad:
%     Alt+1 to Alt+3        a supersection: Figure, Panel, Look
%                           (gotoFigureSuper; Option on a Mac)
%     Ctrl+1 to Ctrl+9, 0   a section, named in its header (formLayout):
%                           Observations 1, Alignment 2, Layout 3, Panel 4,
%                           Panel alignment 5, Layers 6, Analysis 7,
%                           Display 8, Axes 9, Annotations 0
%                           (gotoFigureSection)
%     Ctrl+F                the search field (its matches: onFigureSearch)
%     F6, Shift+F6          the next or previous column: the figure list,
%                           the editor, the preview's controls
%                           (focusFigurePane)
%     Ctrl+], Ctrl+[        the next or previous panel of the figure, in
%                           its panel order, round at the ends
%     Ctrl+Alt+arrows       the panel above, below, left or right of the
%                           selected one, by the panels' rects
%                           (stepFigurePanel)
%     Escape                with several panels selected (Shift+click):
%                           the shown one alone (after a search's and an
%                           Arrange drag's Escape)
%     Arrows (Arrange)      with Arrange on and its overlay clicked last
%                           (FigureArrangeFocus; a click since in a field,
%                           the tree or a button, found by the window's
%                           CurrentObject, gives the arrows back to it:
%                           arrangeHasFocus): nudge the selected
%                           panel by the snap step; Shift+arrows ten
%                           steps, Ctrl+arrows one pixel of the preview,
%                           Alt+arrows resize it (its right or top edge;
%                           Alt+Shift ten steps) (nudgePanel)
%     Page Up, Page Down    the previous and next observation
%                           (onFigureObservationStep), left alone while a
%                           preview computes or draws
%     Ctrl+P, Ctrl+R        Preview, Redraw All (Ctrl+G, Generate
%                           selected figure, is the File menu's
%                           accelerator, not a key of this function)
%     Ctrl+U                Test report (the Export tab's button)
%     Ctrl+T                Auto on or off
%     Ctrl+K                Export preview
%     Ctrl+E, Ctrl+W        Export code, Open in window
%                           (pressFigureButton: each does what its button
%                           does, and nothing while the button is off)
%     Ctrl+Shift+Z          redo the last edit undone (onUndoRedo); Ctrl+Z
%                           and Ctrl+Y are the Edit menu's accelerators,
%                           not keys of this function
%     Ctrl+Shift+A          apply the last edit to other figures (the Edit
%                           menu's item: onApplyToFigures)
%   Any key with Ctrl (Cmd) down, Ctrl itself too, on any tab, notes it
%   held (CtrlHeld, until onKeyRelease sees it let go, or a key comes
%   without it): an edit of the figure editor made meanwhile opens Apply
%   to figures (onConfigChanged).
%   While a search is under way (FigureSearchState: typed in the field, or
%   a match picked in its list), Enter goes to the match picked (else the
%   first) with the focus on its control, Down and Up (after typing) pick
%   another match, and Escape clears the search (gotoFigureRow). Escape,
%   while Arrange drags a panel or waits for Set corners' clicks
%   (FigureArrangeMode), cancels it (cancelArrange), on any tab. A chord with more modifiers than
%   these is left alone (AltGr is Ctrl+Alt on Windows: a digit or a letter
%   with it is a character, not a key of the app's).
key = string(evt.Key);
obj.CtrlHeld = any(ismember([key string(evt.Modifier)], ["control" "command"]));
if LabBridge.isWindowKey(evt)
    obj.CtrlHeld = false;   % let go in the window that opens
    LabBridge.openWindow(Parent=obj.Fig);
    return
end
if key == "escape" && obj.FigureArrangeMode ~= ""
    obj.cancelArrange("");   % a drag or Set corners over the preview: nothing changes
    obj.setStatus("Arrange: canceled; the figure is unchanged.");
    return
end
if obj.Tabs.SelectedTab ~= obj.TabFigures; return; end
mods = string(evt.Modifier);
ctrl = any(ismember(mods, ["control" "command"]));
alt = any(mods == "alt");
shift = any(mods == "shift");
bare = isempty(mods);
digit = erase(key, "numpad");
isDigit = strlength(digit) == 1 && isstrprop(digit, 'digit');

% the search: Enter, Down / Up and Escape while it is under way
if bare && obj.FigureSearchState ~= "" && ismember(key, ["return" "escape" "downarrow" "uparrow"])
    lb = obj.FigureSearchList;
    switch key
        case "return"
            v = lb.Value;
            if ~(isnumeric(v) && isscalar(v) && v >= 1) && ~isempty(lb.ItemsData); v = lb.ItemsData(1); end
            if isnumeric(v) && isscalar(v) && v >= 1; obj.gotoFigureRow(v); end
            return
        case "escape"
            obj.FigureSearchField.Value = '';
            obj.onFigureSearch("");
            try focus(obj.FigureSearchField); catch; end
            return
        otherwise
            if obj.FigureSearchState == "typing" && isnumeric(lb.ItemsData) && ~isempty(lb.ItemsData) && lb.ItemsData(1) >= 1
                at = find(lb.ItemsData == lb.Value, 1);
                if isempty(at); at = 0; end
                at = min(max(at + 1 - 2 * (key == "uparrow"), 1), numel(lb.ItemsData));
                lb.Value = lb.ItemsData(at);
                obj.gotoFigureRow(lb.Value, Focus=false);   % the editor shows it; typing goes on in the field
                return
            end
    end
end
if bare && key == "escape" && ~isempty(obj.FigurePanelExtra)   % several panels selected: the shown one alone
    obj.FigurePanelExtra = strings(1, 0);
    obj.syncFigureEditor();
    sel = selectedPanelIds(obj);
    if ~isempty(sel); obj.setStatus("Selected " + sel(1) + " alone."); end
    return
end
if bare && any(key == ["pageup" "pagedown"])
    if ~ismember(obj.FigurePreviewState, ["computing" "drawing"])
        obj.onFigureObservationStep(1 - 2 * (key == "pageup"));
    end
    return
end
if ctrl && shift && ~alt && key == "z"
    obj.onUndoRedo("redo");
    return
end
if ctrl && shift && ~alt && key == "a"
    obj.onApplyToFigures();
    return
end
if key == "f6" && ~ctrl && ~alt
    obj.focusFigurePane(1 - 2 * shift);
    return
end
if alt && ~ctrl && ~shift && isDigit
    u = str2double(digit);
    if u >= 1 && u <= numel(obj.FigureSupers); obj.gotoFigureSuper(obj.FigureSupers(u).Name); end
    return
end
arrow = ismember(key, ["uparrow" "downarrow" "leftarrow" "rightarrow"]);
if arrow && obj.FigureArrangeFocus && ~arrangeHasFocus(obj)
    obj.FigureArrangeFocus = false;   % the last click was in a field, the tree or a button: its arrow keys are its own
end
if arrow && obj.FigureArrange && obj.FigureArrangeFocus && ~(ctrl && alt)   % Arrange's nudges (Ctrl+Alt still selects)
    d = [(key == "rightarrow") - (key == "leftarrow"), (key == "uparrow") - (key == "downarrow")];
    if alt
        how = "resize";
        if shift; how = "resizeTen"; end
    elseif ctrl
        how = "pixel";
    elseif shift
        how = "ten";
    else
        how = "step";
    end
    obj.nudgePanel(d(1), d(2), how);
    return
end
if ctrl && alt && ~shift && arrow
    obj.stepFigurePanel(erase(key, "arrow"));
    return
end
if ~ctrl || alt || shift; return; end
if key == "f"
    obj.FigureSearchState = "typing";
    try focus(obj.FigureSearchField); catch; end
    return
end
if ismember(key, ["rightbracket" "bracketright" "]"]) || isequal(evt.Character, ']')
    obj.stepFigurePanel("next");
    return
end
if ismember(key, ["leftbracket" "bracketleft" "["]) || isequal(evt.Character, '[')
    obj.stepFigurePanel("previous");
    return
end
if any(key == ["p" "r" "u" "t" "k" "e" "w"])
    obj.pressFigureButton(key);
    return
end
if ~isDigit; return; end
S = obj.FigureSections;
i = find([S.Key] == digit, 1);
if ~isempty(i); obj.gotoFigureSection(S(i).Name); end
end
