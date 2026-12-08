function pp = plotPixels(ax)
%plotPixels  The plot box of axes AX, [x y w h] in pixels.
%   A uiaxes' InnerPosition is in pixels; a plain axes' may be normalized,
%   and its Position is then that box. EphysTraceViewer and
%   EphysTraceOverview size their bins by it.
pp = ax.InnerPosition;
if isprop(ax, 'Units') && ~strcmp(ax.Units, 'pixels')
    pp = getpixelposition(ax);
end
end
