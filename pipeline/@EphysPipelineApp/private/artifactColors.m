function c = artifactColors()
%artifactColors  The shading colors of the two kinds of artifact period, and of the ICA lines on the strip.
%   C.auto is the color of the detected (automatic) artifacts, orange, and
%   C.manual that of the manual periods, purple. The Artifacts tab's plot
%   and the Visualize tab shade them so; red stays the color of the
%   samples a run removes (drawArtifactView), clear of both. C.selection,
%   blue, is the stretch selected with Measure on the Artifacts tab's plot
%   (measureArtifactSelection).
%
%   On the strip of the whole recording under that plot
%   (drawArtifactOverview), beside the gray signal, the blue box and the
%   shading: C.icaRemoved, dark red, the line of the ICA components taken
%   out, and C.icaComponent, teal, the line of the component picked in the
%   ICA components window.
%
%   See also drawArtifactView, refreshVizShading, drawArtifactOverview.
c = struct('auto', [0.95 0.6 0.1], 'manual', [0.5 0.25 0.85], 'selection', [0.15 0.45 0.9], ...
    'icaRemoved', [0.7 0.1 0.1], 'icaComponent', [0 0.55 0.5]);
end
