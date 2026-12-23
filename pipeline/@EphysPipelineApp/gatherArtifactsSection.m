function A = gatherArtifactsSection(obj)
%gatherArtifactsSection  Artifacts section from the Artifacts tab.
%   FilterType, FilterOrder and a band's upper edge have no control: they
%   keep the working config's values. The High-pass field is a high-pass
%   filter's cutoff, or a band-pass filter's lower edge (a low-pass
%   filter's cutoff is kept too). The common-reference panel is the
%   Reference section (gatherReferenceSection). 0 Hz in the High-pass field
%   is not a cut-off: the field takes the cut-off in force again and the
%   status line says to untick High-pass before detecting for no filter.
%   (A loaded config's cut-off of 0 stays 0, which validate() reports.)
A = obj.Config.Artifacts;
A.Enabled     = logical(obj.ArtEnableCheckBox.Value);
A.ExcludeBadChannels = logical(obj.ArtBadCheckBox.Value);
A.Method      = string(obj.ArtMethodDropDown.Value);
A.Threshold   = obj.ArtThresholdField.Value;
A.MergeGapMs  = obj.ArtMergeGapField.Value;
A.MinChannels = max(1, round(obj.ArtMinChannelsField.Value));
A.PadMs       = obj.ArtPadField.Value;
A.CommonModeUnreferenced = logical(obj.ArtCommonModeUnrefCheckBox.Value);
winMs = obj.ArtRmsWindowField.Value;
if winMs > 0; A.RmsWindowMs = winMs; else; A.RmsWindowMs = NaN; end
A.Filter       = logical(obj.ArtFilterCheckBox.Value);
if A.FilterType ~= "lowpass"
    if obj.ArtHighpassField.Value > 0
        A.FilterCutoff(1) = obj.ArtHighpassField.Value;
    elseif A.FilterCutoff(1) > 0   % 0 typed: never an all-but-zero cut-off in its place
        obj.ArtHighpassField.Value = A.FilterCutoff(1);
        obj.setStatus("Artifacts, High-pass (Hz): a high-pass cut-off must be above 0 Hz, so " + ...
            A.FilterCutoff(1) + " Hz is kept.", "Untick High-pass before detecting for no filter.");
    else
        A.FilterCutoff(1) = 0;
    end
end
A.Fill           = string(obj.ArtFillDropDown.Value);
A.ApplyToSorting = logical(obj.ArtApplySortingCheckBox.Value);
A.ApplyToSpikes  = logical(obj.ArtApplySpikesCheckBox.Value);
A.ApplyToSignals = logical(obj.ArtApplySignalsCheckBox.Value);
A.CacheIntervals = logical(obj.ArtCacheCheckBox.Value);
end
