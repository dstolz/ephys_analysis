function M = artDetectionStore(obj)
%artDetectionStore  The app's automatic artifact detections (ArtDetections), made on first use.
%   M = artDetectionStore(OBJ) is a containers.Map of [k x 2] detected
%   periods (s, half-open, before the bounds moved by hand and the manual
%   periods) by EphysPipeline.detectionKey: the one every pipeline the app
%   builds keeps its detections in (buildPipeline).
%
%   See also keepArtDetection, buildPipeline, EphysPipeline.artifactIntervalsFor.
M = obj.ArtDetections;
if ~isa(M, 'containers.Map')
    M = containers.Map('KeyType', 'char', 'ValueType', 'any');
    obj.ArtDetections = M;
end
end
