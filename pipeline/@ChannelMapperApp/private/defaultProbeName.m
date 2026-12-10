function name = defaultProbeName(obj)
%defaultProbeName  The probe file name the export and Save to probe folder offer: <design>_<package>_<headstage>.
%   File-safe, without ".json"; the design is left out when there is none.
parts = strings(0, 1);
if obj.ProbeId ~= ""
    parts(end + 1) = extractAfter(obj.ProbeId, "/");
end
parts(end + 1) = extractAfter(obj.PackageId, "/");
parts(end + 1) = extractAfter(obj.HeadstageId, "/");
name = HardwareBank.safeName(strjoin(parts, "_"));
end
