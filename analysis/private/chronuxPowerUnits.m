function u = chronuxPowerUnits(u)
%chronuxPowerUnits  The units of power of a signal in units U: µV²/Hz, V²/Hz, (µA/mm³)²/Hz (the CSD's), ...
u = string(u);
if startsWith(u, "micro") || u == "uV" || u == "µV"
    u = "µV²/Hz";
elseif startsWith(u, "volt") || u == "V"
    u = "V²/Hz";
elseif startsWith(u, "uA/mm") || startsWith(u, "µA/mm")   % the CSD's uA/mm^3
    u = "(" + signalUnitText(u) + ")²/Hz";
else
    u = u + "²/Hz";
end
end
