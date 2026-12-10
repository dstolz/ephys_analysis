function [f, how] = artViewFilter(obj, acfg, Fs)
%artViewFilter  The filter the Artifacts plot draws with, as detection settings' fields.
%   [F, HOW] = artViewFilter(OBJ, ACFG, FS): ACFG (the settings the window
%   is read with: the last preview's, else the dataset's) with its Filter,
%   FilterType, FilterCutoff and FilterOrder set by the plot's Filter
%   (ArtViewFilterDropDown):
%     "detected" (As detected, the default): ACFG's own, the signal as
%                detection filtered it;
%     "raw"      (Raw recording): no filter, broadband (the reference and
%                the ICA view are their own controls);
%     "icafit"   (As the ICA fit): the ICA tab's Fit high-pass and Fit
%                low-pass (ICA.FitHighpassHz, ICA.FitLowpassHz, as the
%                controls stand), the band the ICA model is fitted on;
%     "custom"   (Custom): the plot's own High-pass and Low-pass fields;
%     a band     ("theta", Theta; "spike"; displayBands): band-passed
%                between its edges.
%   For the last three, a 4th-order zero-phase Butterworth, as the fit sample
%   takes it: a high-pass, a low-pass, a band-pass when both are above 0,
%   none (broadband) when both are 0. The display only: detection, the ICA
%   fit and every run keep their own filters. HOW ends the subtitle's
%   description: ", as detected", ", raw recording", ", as the ICA fit",
%   ", display filter" or ", theta band".
%   The High-pass and Low-pass fields are set to the cut-offs F applies (0
%   = none), so they always say what is drawn. A low-pass not above the
%   high-pass, or a cut-off at or above the Nyquist frequency FS/2, is the
%   error EphysPipelineApp:ArtViewFilter.
%
%   See also showArtifactView, artICASignal, EphysDataset.filterContinuous.

f = acfg;
mode = "detected";
if ~isempty(obj.ArtViewFilterDropDown) && isvalid(obj.ArtViewFilterDropDown)
    mode = string(obj.ArtViewFilterDropDown.Value);
end
bands = displayBands();
switch mode
    case "raw"
        hp = 0;
        lp = 0;
        how = ", raw recording";
        name = "Raw recording";
        what = "";
    case "icafit"
        I = obj.gatherICASection();
        hp = I.FitHighpassHz;
        lp = I.FitLowpassHz;
        how = ", as the ICA fit";
        name = "As the ICA fit";
        what = "ICA fit's";
    case "custom"
        hp = obj.ArtViewHighpassField.Value;
        lp = obj.ArtViewLowpassField.Value;
        how = ", display filter";
        name = "Custom";
        what = "display filter's";
    case {bands.key}
        b = bands(string({bands.key}) == mode);
        hp = b.cutoff(1);
        lp = b.cutoff(2);
        how = ", " + lower(b.label) + " band";
        name = string(b.label);
        what = "band's";
    otherwise
        [hp, lp] = cutoffs(acfg);
        how = ", as detected";
        showCutoffs(obj, hp, lp);
        return
end
if hp > 0 && lp > 0 && lp <= hp
    error('EphysPipelineApp:ArtViewFilter', ['The plot''s Filter (%s): the %s low-pass (%g Hz) must be ' ...
        'above its high-pass (%g Hz), or 0 (none).'], name, what, lp, hp);
end
if max(hp, lp) >= Fs / 2
    error('EphysPipelineApp:ArtViewFilter', ['The plot''s Filter (%s): the %s cut-off (%g Hz) must be ' ...
        'below half the sample rate (%g Hz).'], name, what, max(hp, lp), Fs / 2);
end
f.Filter = hp > 0 || lp > 0;
f.FilterOrder = 4;
if hp > 0 && lp > 0
    f.FilterType = "bandpass";
    f.FilterCutoff = [hp lp];
elseif hp > 0
    f.FilterType = "highpass";
    f.FilterCutoff = hp;
elseif lp > 0
    f.FilterType = "lowpass";
    f.FilterCutoff = lp;
end
showCutoffs(obj, hp, lp);
end


function [hp, lp] = cutoffs(acfg)
%cutoffs  The high-pass and low-pass (Hz, 0 = none) of detection settings ACFG.
hp = 0;
lp = 0;
if ~acfg.Filter
    return
end
c = double(acfg.FilterCutoff);
switch string(acfg.FilterType)
    case "highpass", hp = c(1);
    case "lowpass",  lp = c(1);
    otherwise,       hp = c(1); lp = c(end);
end
end


function showCutoffs(obj, hp, lp)
%showCutoffs  The plot's High-pass and Low-pass fields show the cut-offs drawn.
if isempty(obj.ArtViewHighpassField) || ~isvalid(obj.ArtViewHighpassField)
    return
end
obj.ArtViewHighpassField.Value = hp;
obj.ArtViewLowpassField.Value = lp;
end
