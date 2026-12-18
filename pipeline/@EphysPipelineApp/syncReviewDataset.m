function syncReviewDataset(obj, opts)
%syncReviewDataset  Show the active dataset's sorted output on the Review tab.
%   Lists the dataset's sorts (reviewSorts: its own, then every other folder
%   under its output folder holding one) and loads the one its Sort cell in
%   the Datasets table picked (reviewSortChoice), else its own: the associated output (an explicit SortingDir, else its
%   Sorter's run folder, kilosort4 or si_<sorter>), else its most recently
%   changed sort so results in other folders are still found. A dataset
%   without sorted output clears the tab, and so does one whose hand-picked
%   folder is not there now (sortingMissing): no other sort stands in for
%   it, though the Sort cell still offers the others to pick by hand; the
%   folder field then holds no other dataset's sort. The dataset's row of
%   the Datasets table is read again (refreshReviewDatasets), with its
%   count of sorts.
%
%   Load=false (what happens on its own: the active dataset changes while
%   the Review tab is open, the tab is next opened (ReviewDatasetIdx), a
%   Sort cell is edited (onReviewSortEdited)) does all of that but reads no
%   sort: the folder field names the sort to review, the tab is cleared
%   and says to press Load dataset, whose button runs this with Load=true
%   (the default). Use this sort makes the one shown the dataset's own
%   (onReviewUseSort); Browse... / Load still take any results folder.
arguments
    obj (1,1) EphysPipelineApp
    opts.Load (1,1) logical = true
end
idx = obj.SelectedDatasetIdx;
obj.ReviewDatasetIdx = idx;
obj.ReviewLoadButton.Enable = "off";   % on below, when there is a sort to load
if idx < 1; return; end
obj.applyConfigToProject();
d = obj.Project.Datasets(idx);
[obj.ReviewSorts, use] = reviewSorts(d);
obj.refreshReviewDatasets(Datasets=idx);   % its row in the Datasets table, read now
if d.sortingMissing()
    obj.showReviewSorts(d.SortingDir);
    clearReview(obj, d.Name + "'s sorted-output folder is not there now: " + d.SortingDir + ...
        ". Connect its disk or share, or choose another on the Sorting tab (Use folder... / Use auto).", d.SortingDir);
    return
end
if use == 0
    obj.showReviewSorts("");
    clearReview(obj, d.Name + " has no sorted output yet. Run the Sorting step, or pin a results folder on the Sorting tab.", "");
    return
end
folder = obj.reviewSortChoice(idx);
if folder == ""; folder = obj.ReviewSorts(use).dir; end
obj.ReviewLoadButton.Enable = "on";
if ~opts.Load
    % Nothing read: the previous sort is cleared, so it is never taken for this one.
    k = find(EphysDataset.pathKey(string({obj.ReviewSorts.dir})) == EphysDataset.pathKey(folder), 1);
    what = folder;
    if ~isempty(k); what = string(obj.ReviewSorts(k).label); end
    clearReview(obj, d.Name + " is not loaded yet." + newline + "Sort: " + what + newline + ...
        "Press Load dataset to review it (pick another sort in its Sort cell first, if you like).", folder);
    obj.savePreferences();
    return
end
obj.showReviewSorts(folder);
obj.ReviewFolderField.Value = char(folder);
obj.savePreferences();
try
    obj.loadReviewResults();
catch
    % loadReviewResults has already reported the failure in an alert.
end
end


function clearReview(obj, message, folder)
%clearReview  Empty the summary, units table and plots.
%   The folder field shows FOLDER (the missing pinned folder, else ""), so
%   Load, Open folder and phy no longer reach the previous dataset's sort.
obj.ReviewFolderField.Value = char(folder);
obj.ReviewData = struct([]);
obj.ReviewSelectedUnit = 0;
obj.ReviewSpikeWaves = struct([]);
obj.ReviewUnitsTable.Data = {};
syncReviewShanks(obj);                    % the Shanks row turned off, kept for the next sort
obj.ReviewUseSortButton.Enable = "off";   % no sort shown
stylePhyButton(obj.ReviewPhyButton, "");
for ax = [obj.ReviewShankAxes, obj.ReviewISIAxes, obj.ReviewACGAxes, obj.ReviewAmpAxes, obj.ReviewRateAxes, obj.ReviewUnitShankAxes]
    cla(ax, 'reset');
end
obj.ReviewSummaryLabel.Text = message;
end
