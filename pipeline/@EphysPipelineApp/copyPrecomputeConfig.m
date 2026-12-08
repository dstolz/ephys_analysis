function [file, why] = copyPrecomputeConfig(obj)
%copyPrecomputeConfig  The pipeline config file the precompute uses, or why there is none.
%   FILE is the Precompute panel's Config or, blank there, this app's
%   config file (Config.File): the precompute reads the config from its
%   file, so edits not saved yet do not count. WHY is "" when FILE is there,
%   else a sentence for the Copy tab.
file = strtrim(string(obj.CopyPrecomputeConfigField.Value));
why = "";
if file == ""
    file = obj.Config.File;
    if file == ""
        why = "name the pipeline config it uses in the Precompute panel, or save this app's config: " + ...
            "the precompute reads it from its file";
        return
    end
end
if ~isfile(file)
    why = "its pipeline config is not there: " + file;
end
end
