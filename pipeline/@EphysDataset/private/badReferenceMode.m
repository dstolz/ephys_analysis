function badReferenceMode(obj, mode)
%badReferenceMode  Error on a common reference MODE other than "none", "car" or "cmr".
%   badReferenceMode(DS, MODE) throws EphysDataset:applyReference:BadMode.
%   "wcar", the adaptive weighted CAR, was removed: a dataset or a script
%   that still names it is told so, and what to choose instead.
%
%   See also EphysDataset.prepareReference, EphysDataset.referenceTrace.
if mode == "wcar"
    error('EphysDataset:applyReference:BadMode', ...
        ['%s: Reference "wcar" (the adaptive weighted CAR) was removed. Set ArtifactConfig.Reference ' ...
         '(the pipeline config''s Reference.Mode) to "none", "car" or "cmr".'], obj.Name);
end
error('EphysDataset:applyReference:BadMode', ...
    '%s: unknown Reference "%s" (use "none", "car" or "cmr").', obj.Name, mode);
end
