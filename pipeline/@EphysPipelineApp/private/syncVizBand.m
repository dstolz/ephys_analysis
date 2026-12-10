function syncVizBand(obj)
%syncVizBand  The Visualize tab's Band says what High-pass and Low-pass hold.
%   The band whose edges they are (displayBands), None when both are blank,
%   else Custom. Called when a cut-off is typed and when the saved display
%   options are read (loadPreferences).
%
%   See also buildVisualizeTab, displayBands.

if isempty(obj.VizBandDropDown) || ~isvalid(obj.VizBandDropDown); return; end
hp = sscanf(char(string(obj.VizHighpassField.Value)), '%g');
lp = sscanf(char(string(obj.VizLowpassField.Value)), '%g');
if isempty(hp) && isempty(lp)
    obj.VizBandDropDown.Value = 'none';
    return
end
b = [];
if ~isempty(hp) && ~isempty(lp)
    b = displayBands(hp(1), lp(1));
end
if isempty(b)
    obj.VizBandDropDown.Value = 'custom';
else
    obj.VizBandDropDown.Value = b(1).key;
end
end
