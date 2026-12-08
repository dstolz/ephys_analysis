function setupTraceAxes(ax)
%setupTraceAxes  Axes for a trace plot or its overview strip.
%   No built-in interactions (EphysTraceViewer takes the wheel and the
%   drags; an overview strip's owner takes its clicks), manual limits, lane
%   names in the ticks. Used by EphysTraceViewer and EphysTraceOverview.
try
    ax.Toolbar.Visible = 'off';
catch
end
try
    disableDefaultInteractivity(ax);
catch
end
ax.Interactions = [];
hold(ax, 'on');
set(ax, 'XLimMode', 'manual', 'YLimMode', 'manual', 'Box', 'on', 'TickDir', 'out', ...
    'TickLabelInterpreter', 'none', 'YDir', 'normal', 'Layer', 'top');
end
