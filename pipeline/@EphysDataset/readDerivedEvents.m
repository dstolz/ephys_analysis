function [D, other] = readDerivedEvents(obj, opts)
%readDerivedEvents  The derived events of this dataset's behavior file.
%   D = ds.readDerivedEvents() returns behavior.derivedEvents of
%   <outputFolder>/<Name>_behavior.mat (deriveEvents' D: name, line,
%   conditions, combine, inDataset, intervals, ... one element per derived
%   event), or an empty (1 x 0) D when there is no behavior file or it has
%   none. The behavior step computes them (behaviorStruct); the extract
%   (toMat, writeExtractEvents), the exports (every format) and the analysis
%   (loadAnalysisSource) take them from there.
%
%   The default file counts only while it is of the session the dataset
%   names now (BehaviorFile): after the session was cleared or replaced, the
%   old file's derived events are left out, with the warning
%   EphysDataset:readDerivedEvents:OtherSession, until the behavior step
%   writes the file again. [D, OTHER] = ... says why (a text; "" when the
%   file counts), also when there is neither a file nor a session.
%
%   Options
%     File       the behavior file ("" = the default), or a behaviorStruct
%
%   See also deriveEvents, EphysDataset.behaviorStruct,
%   EphysDataset.writeExtractEvents.

arguments
    obj (1,1) EphysDataset
    opts.File = ""
end

[~, D] = deriveEvents(struct(), table(), []);
other = "";
b = opts.File;
standard = false;
if ~isstruct(b)
    f = string(b);
    standard = f == "";
    if standard
        f = string(fullfile(obj.outputFolder(), obj.Name + "_behavior.mat"));
    end
    if ~isfile(f)
        if standard; other = obj.otherSession([]); end
        return
    end
    w = whos('-file', f);
    if ~any(string({w.name}) == "behavior")
        return
    end
    L = load(f, 'behavior');
    b = L.behavior;
end
if standard; other = obj.otherSession(b); end
if isfield(b, 'derivedEvents') && isstruct(b.derivedEvents) && ~isempty(b.derivedEvents)
    if other ~= ""
        warning('EphysDataset:readDerivedEvents:OtherSession', ...
            '%s: the derived events of %s are left out: %s. Run the Behavior step again (behaviorToMat), or delete the file.', ...
            obj.Name, f, other);
        return
    end
    D = reshape(b.derivedEvents, 1, []);
end
end
