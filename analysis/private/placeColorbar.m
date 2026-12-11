function inside = placeColorbar(cb, look, auto)
%placeColorbar  Put a panel's color bar inside its axes or outside on the right, by the panel's colorbar option.
%   INSIDE = placeColorbar(CB, LOOK) places the color bar CB of the panel
%   LOOK.panel (renderFigure's look) by its options.colorbar:
%     "auto"     (default; also a panel without the option) inside its axes
%                (Location "east") when the panel shares the figure's time
%                axis and another time panel shares its column
%                (inTimeColumn), so the plot is not narrowed; else outside
%     "inside"   inside its axes, on the right (Location "east")
%     "outside"  outside, on the right (Location "eastoutside"): the layout
%                makes room for it, and the panels whose edges line up with
%                this one's move in with it (figurePlace's aligned classes),
%                so a time stack's time axes still line up
%   placeColorbar(CB, LOOK, AUTO) takes AUTO (true: inside) for "auto" in
%   place of the column test (a coherogram's: inside whenever it shares the
%   time axis). CB [] or deleted places nothing; INSIDE is still returned
%   (renderFigure keys a kept drawing on it).
%
%   See also inTimeColumn, drawHeatmapPanel, drawPsthPanel, drawSpectrogramPanel, drawCoherencePanel, drawItpcPanel.
mode = "auto";
if isfield(look.panel, 'options') && isstruct(look.panel.options) && isfield(look.panel.options, 'colorbar')
    mode = string(look.panel.options.colorbar);
end
switch mode
    case "inside"
        inside = true;
    case "outside"
        inside = false;
    otherwise
        if nargin < 3
            auto = look.panel.sharesTime && inTimeColumn(look);   % beside the axes it would narrow them, out of line with the time panels above and below
        end
        inside = logical(auto);
end
if isempty(cb) || ~isgraphics(cb); return; end
if inside
    cb.Location = 'east';
else
    cb.Location = 'eastoutside';
end
end
