function onCopyFind(obj)
%onCopyFind  List and pair the subjects' source sessions for the chosen days (findCopySessions).
%   The Subject ID field holds IDs and patterns (SUBJ-ID-12*) as
%   findCopySessions takes them; blank is every subject. Paired rows are
%   ticked; unpaired and ambiguous rows can be ticked by hand.
%   Recording folders are matched with the Project tab's Name
%   pattern first, then with the recording formats' default patterns.
%   The progress dialog's Cancel stops the search at its next subject,
%   folder or header (findCopySessions' CancelFcn) and leaves the table as
%   it was. So does the dialog's loss (the app closed).

subj = strtrim(string(obj.CopySubjectField.Value));
what = subj;
if any(subj == ["", "*"]); what = "every subject"; end
d0 = obj.CopyFromDatePicker.Value;
d1 = obj.CopyToDatePicker.Value;
if isempty(d0) || isnat(d0)
    uialert(obj.Fig, "Choose the first day to search.", "Find sessions");
    return
end
if isempty(d1) || isnat(d1); d1 = d0; end

obj.savePreferences();
obj.CopyFindButton.Enable = "off";
cleanup = onCleanup(@() set(obj.CopyFindButton, "Enable", "on"));
dlg = uiprogressdlg(obj.Fig, "Title", "Find sessions", "Indeterminate", "on", "Cancelable", "on", ...
    "Message", sprintf("Listing %s on the source...", what));
drawnow;
try
    obj.copyLog(sprintf("Find sessions: %s, %s to %s", what, string(d0, 'yyyy-MM-dd'), string(d1, 'yyyy-MM-dd')));
    T = findCopySessions(subj, [d0 d1], ...
        EpsychRoot=string(obj.CopyEpsychRootField.Value), ...
        RecordingRoots=obj.copyRecordingRoots(), ...
        DestRoot=string(obj.CopyDestRootField.Value), ...
        NamePattern=string(obj.NamePatternField.Value), ...
        MaxLeadTime=minutes(obj.CopyMaxLeadField.Value), ...
        MaxLagTime=minutes(obj.CopyMaxLagField.Value), ...
        AmbiguityMargin=seconds(obj.CopyMarginField.Value), ...
        MinRecordingDuration=minutes(obj.CopyMinDurationField.Value), ...
        LogFcn=@(m) obj.copyLog(m), CancelFcn=@() cancelAsked(dlg));
    close(dlg);
catch ME
    if isvalid(dlg); close(dlg); end
    if strcmp(ME.identifier, 'findCopySessions:Canceled')
        if ~isvalid(obj) || ~isvalid(obj.Fig); return; end   % the app was closed
        obj.copyLog("Find sessions canceled; the list is unchanged.");
        obj.setStatus("Find sessions canceled: the list is unchanged.", "Press Find sessions to search again.");
        return
    end
    obj.reportFailure("Find sessions", "find the sessions", what, ME, ...
        "check that the source drive is mounted and the recording and Epsych2 roots are right, then press Find sessions again", Where="copy");
    obj.setStatus("Find sessions failed: " + string(ME.message), "Check the roots (is the source drive mounted?).");
    return
end

obj.CopyFound = T;
obj.CopySessions = T;
obj.CopyTicked = T.Status == "paired";
obj.CopyStatus = strings(height(T), 1);
obj.CopyMessage = strings(height(T), 1);
obj.refreshCopyTable();
nAmb = nnz(T.Status == "ambiguous");
hint = "Tick the sessions to copy, then Preview or Copy selected.";
if nAmb > 0
    hint = sprintf("%d ambiguous row(s) are not ticked: pair them by hand, or tick the ones to copy.", nAmb);
end
obj.setStatus(sprintf("Copy: %s", obj.CopySummaryLabel.Text), hint);
end


function tf = cancelAsked(dlg)
%cancelAsked  True once the dialog's Cancel was pressed, or the dialog is gone.
%   The drawnow lets a click on Cancel reach the dialog between header reads.
drawnow limitrate;
tf = ~isvalid(dlg) || dlg.CancelRequested;
end
