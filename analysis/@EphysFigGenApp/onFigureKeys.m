function w = onFigureKeys(obj)
%onFigureKeys  A window listing every key of the Figures tab and the right-click menus: the "?" button over the editor, and Help > Keyboard shortcuts and right-click menus.
%   W is the window, "Keyboard shortcuts and right-click menus": a table of
%   the keys (onKeyPress) and the right-click menus, and what each does,
%   with Close (Escape, or closing the app, closes it
%   too). One window at a
%   time: a second call brings the open one to the front. Ctrl is Cmd and
%   Alt is Option on a Mac.
old = findall(groot, 'Type', 'figure', 'Tag', 'EphysFigureKeys');
if ~isempty(old)
    w = old(1);
    figure(w);
    return
end
c = "Ctrl";
a = "Alt";
if ismac; c = "Cmd"; a = "Option"; end
K = [ ...
    a + "+1, " + a + "+2, " + a + "+3",  "Go to a supersection of the editor: Figure, Panel, Look (it opens if collapsed; Tab then moves into it)"
    c + "+1 ... " + c + "+9, " + c + "+0", "Go to a section: Observations 1, Alignment 2, Layout 3, Panel 4, Panel alignment 5, Layers 6, Analysis 7, Display 8, Axes 9, Annotations 0 (each header names its key; First-spike latency, Sessions, Probe layout, Waveform, Style and Design and looks have none: the search finds them)"
    c + "+F",                          "Go to the search field: type part of a setting's name"
    "Enter (searching)",                 "Go to the match picked, else the first: its supersection and section open, the editor scrolls to it, its control takes the focus"
    "Down, Up (searching)",              "Pick another match (the editor shows it); Tab also moves into the list of matches"
    "Escape (searching)",                "Clear the search"
    "F6, Shift+F6",                      "Go to the next or previous column: the figure list, the editor, the preview's controls"
    "Tab, Shift+Tab",                    "Move through the controls, top to bottom (collapsed sections are skipped)"
    "Space, Enter (on a header)",        "Collapse or expand that supersection or section"
    c + "+], " + c + "+[",             "Select the next or previous panel of the figure (round at the ends); the preview outlines it"
    c + "+" + a + "+arrows",           "Select the panel above, below, left or right of the selected one"
    c + "+Click a panel (preview)",     "Select that panel alone: the editor shows its settings, the preview outlines it"
    "Shift+Click a panel (preview)",     "Add the panel to the selected ones, or take it out: the editor then shows only the settings they all have, an edit goes to all of them, and each one is outlined"
    "Escape (several panels selected)",  "Keep only the first selected panel (the one whose values the editor shows)"
    "Page Up, Page Down",                "Preview the previous or next observation (the < and > buttons)"
    c + "+P, " + c + "+R",              "Preview, Redraw All (the buttons at the left of the Dataset, Observation and Favorites rows)"
    c + "+G",                           "Generate selected figure (the File menu): its files for every observation on the ticked datasets"
    c + "+U",                           "Test report: every enabled figure for the observation picked (and the dataset's), in the browser"
    c + "+T",                           "Auto: off, or on again where its slider was"
    c + "+E, " + c + "+W",              "Export code, Open in window (the buttons under the preview)"
    "Arrows (Arrange)",                  "Nudge the selected panel by the snap step (the Layout section's Snap step), after a click on the preview"
    "Shift+Arrows (Arrange)",            "Nudge it by ten steps"
    c + "+Arrows (Arrange)",            "Nudge it by one pixel of the preview: the finest move the screen shows"
    a + "+Arrows (Arrange)",            "Resize it: its right or top edge by one step (with Shift, ten)"
    a + " held while dragging (Arrange)", "No snapping: the box goes exactly where the pointer puts it"
    "Shift+click a box (Arrange)",       "Add the panel to the selection, or take it out, as Shift+Click on the preview does: a drag, a resize and the arrows then act on every panel selected, a box's Remove panel removes them all; a plain click selects one alone"
    "Right-click a box (Arrange)",        "Set corners, Bring forward, Send back, Remove panel; on the floating legend's dashed box: Make it a legend panel here"
    "Align bar (Arrange)",               "In the template controls' place above the preview while Arrange is on: with panels selected, line them up (left, center, right, top, middle or bottom edges) or space them evenly across or up the page, by their boxes, their axes or their axes with labels"
    "Escape (Arrange: a drag or Set corners)", "Cancel the drag, or Set corners' clicks: the figure is unchanged"
    c + "+Z",                          "Undo the last edit of the figures: the layout, a panel, a layer, an option, the figure list (the Edit menu names it)"
    c + "+Y, " + c + "+Shift+Z",       "Redo the last edit undone"
    c + "+N, " + c + "+O, " + c + "+S", "New, open, save the config (the File menu)"
    c + "+Shift+D",                     "On any tab: the Database window (File > Lab Database...)"
    "Right-click the preview",            "Change the colors, fonts, labels, limits and line styles of the part of the plot under the pointer (Edit aesthetics...), edit its label text, or Go to setting: the row of the editor that controls it"
    "Right-click the datasets table",     "Data tab: Clear sort (a click on a column header sorts it)"
    "Right-click the Template list",      "Figures tab: open your templates folder, keep them in another folder, report a template issue or ask for a feature"];
w = uifigure('Name', 'Keyboard shortcuts and right-click menus', 'Tag', 'EphysFigureKeys', 'Position', [obj.Fig.Position(1:2) + [80 80] 720 590], ...
    'WindowStyle', 'alwaysontop');
g = uigridlayout(w, [3 1], 'RowHeight', {'fit', '1x', 30});
uilabel(g, 'Text', "The keys work with the Figures tab showing (the menus' keys and " + c + "+Shift+D on any tab). The search, the sections and the panels are also reached with the mouse: " + ...
    "the search field over the editor, the headers, a Ctrl+Click on a panel in the preview. Right-click menus are listed at the end.", 'WordWrap', 'on');
t = uitable(g, 'Data', table(K(:, 1), K(:, 2), 'VariableNames', ["Key" "Does"]), 'ColumnWidth', {190, 'auto'}, ...
    'RowName', {}, 'ColumnEditable', false, 'Tag', 'keysTable');
t.Layout.Row = 2;
b = uibutton(g, 'Text', 'Close', 'ButtonPushedFcn', @(~, ~) delete(w));
styleButton(b, "primary");
w.WindowKeyPressFcn = @(f, evt) closeOnEscape(f, evt);
addlistener(obj.Fig, 'ObjectBeingDestroyed', @(~, ~) delete(w(isvalid(w))));   % it closes with the app
end


function closeOnEscape(f, evt)
if string(evt.Key) == "escape"; delete(f); end
end
