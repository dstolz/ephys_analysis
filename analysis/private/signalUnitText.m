function s = signalUnitText(u)
%signalUnitText  A signal's unit as a label shows it: µV for uV, µA/mm³ for the CSD's uA/mm^3; any other as it is.
%   S = signalUnitText(U) for a unit as the files and results hold it
%   (selectChannels' META.units, evokedPotential's R.units): "uV" -> "µV",
%   "uA/mm^3" (the current source density's, EphysDataset.deriveSignals)
%   -> "µA/mm³". Plain text: no TeX is needed to show it.
%
%   See also selectChannels, chronuxPowerUnits.
s = replace(string(u), ["uA/mm^3" "uV"], ["µA/mm³" "µV"]);
end
