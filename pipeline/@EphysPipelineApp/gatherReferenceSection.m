function R = gatherReferenceSection(obj)
%gatherReferenceSection  Reference section from the Artifacts tab's common-reference panel.
R = obj.Config.Reference;
R.Mode    = string(obj.ArtRefDropDown.Value);
R.Local   = logical(obj.ArtRefLocalCheckBox.Value);
R.LocalAutoAssign = logical(obj.ArtRefLocalAutoCheckBox.Value);   % the probes' defaults (LocalDefault*) stay as the config has them
R.BadLow  = obj.ArtRefLowField.Value;
R.BadHigh = obj.ArtRefHighField.Value;
end
