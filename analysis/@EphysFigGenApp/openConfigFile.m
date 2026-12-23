function ok = openConfigFile(obj, file)
%openConfigFile  Load an analysis config JSON (no save prompt) and scan its source.
%   Returns true on success; adds the file to the recent list. A file that
%   cannot be read, or holds a value a control cannot take (Export.Dpi
%   outside 10-2400, say), is an alert and false: the window keeps the
%   config it had (at startup, the defaults). The source
%   is scanned when its root or folders exist (a root on a network share
%   that does not answer within 5 s is not: folderReachable; the status
%   bar says so), with its own selection (scanOpened: not the ticks of the
%   config shown before). Not scanned, it keeps its own selection too: the
%   datasets listed stay the last config's scan, their ticks not taken as
%   its selection while they are another source's (gatherSourceSection,
%   scanIsCurrent), and set from its selection while they are its
%   source's (tickConfigSelection; the keys it ticks that those lack are
%   said and stay in its selection until a scan). The config's LoadWarnings
%   (dropped fields; a version-1 file's migration of its plots and session
%   plots to figures) go to the status bar and, one line each, to the Log.
ok = false;
try
    ws = warning('off', 'EphysAnalysisConfig:LoadWarnings');
    cfg = EphysAnalysisConfig.load(file);
    warning(ws);
catch ME
    warning(ws);   % (a file that cannot be read: the warning on again too)
    obj.Splash.alert(obj.Fig, "Could not open the analysis config " + string(file) + ":" + newline + string(ME.message) + ...
        newline + newline + "Pick a config saved by this app (File > Save config), or start one with File > New config.", "Open config");
    return
end
obj.SelectedFigure = min(1, numel(cfg.Figures));
try
    obj.applyConfig(cfg, MarkSaved=true);   % all or nothing: on an error the controls keep the config they had
catch ME
    obj.Splash.alert(obj.Fig, "Could not show the analysis config " + string(file) + ":" + newline + string(ME.message) + ...
        newline + newline + "A value in the file is probably outside what its control takes (Export.Dpi 10 to 2400, " + ...
        "Report.Dpi 10 to 1200, Export.FigureSizeCm 2 to 200, for example). Correct it in the file and open it again.", "Open config");
    return
end
obj.addRecentConfig(file);
obj.savePreferences();
msg = "Opened " + string(file);
if ~isempty(cfg.LoadWarnings); msg = msg + " (" + strjoin(cfg.LoadWarnings, "; ") + ")"; end
obj.setStatus(msg);
for w = cfg.LoadWarnings
    obj.log("Open " + string(file) + ": " + w);   % a version-1 config's migration notes stay in the Log tab after a scan
end
S = cfg.Source;
scanned = false;
if S.Mode == "project" && S.Root ~= ""
    [there, why] = folderReachable(S.Root, 5);
    if there
        scanOpened(obj);
        scanned = true;
    else
        obj.setStatus(msg + ". Its project " + S.Root + " was not scanned: " + why + ".");
    end
elseif S.Mode == "folders" && ~isempty(S.Folders) && all(isfolder(S.Folders))
    scanOpened(obj);
    scanned = true;
end
if ~scanned
    tickConfigSelection(obj);   % the last scan's datasets, when they are this source's: ticked by its own selection
end
ok = true;
end
