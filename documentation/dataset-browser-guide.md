# Dataset browser guide

The dataset browser, `EphysDatasetBrowser`, gathers the responses of many
recordings into one table, so you can compare sessions, subjects or
conditions and run your own statistics. You tick the recordings, say what to
measure around which event, and press **Compute**. You get one block of
numbers: a row for every unit (or channel) of every recording you ticked, a
column for every time bin, and a layer for every group of trials.

Use the [analysis app](analysis-app-guide.md) to *look* at recordings one
unit at a time; use the browser to *pool* them for analysis. This page is for
people who use the browser's window. The [window's reference](EphysDatasetBrowser.md)
has the details of every control.

<!-- wiki: ![The dataset browser after a compute: the filtered datasets on the left, the settings on the right](images/dataset-browser.png) -->

## What it does

- **Finds** every recording of a project the pipeline has processed, and
  shows what each has: sorted units, detected spikes, behavior, signals, tags.
- **Filters** them by subject, tag or any word, so you tick just the ones you
  want (all the hits of the OFC recordings, say).
- **Computes**, for each ticked recording, every unit's firing rate (or
  spike count, or auROC) or every channel's signal around an event, averaged
  over each group of trials.
- **Remembers** each recording's part, so ticking one more recording computes
  only that one, and the result is there again the next time you open it.
- **Keeps the recordings it read in memory**, so trying hits, then misses,
  or another time window, does not read the files again: only the first
  **Compute** waits for the disk.
- **Hands the result to a script** of yours, or to one of the scripts that
  come with it: a summary plot, FieldTrip, Chronux, neuroGLM, the mTRF
  toolbox, or a current source density estimate.

## Before you start

The recordings must have been processed by the pipeline: sorted units or
detected spikes for spike measures, derived signals (LFP, MUA, ...) for
signal measures, and paired behavior trials to choose or group trials.

## Open it

```matlab
EphysDatasetBrowser("D:\EPHYS")      % your project folder
```

`EphysDatasetBrowser` alone opens the project you used last, with your last
ticks, settings and result.

A small start-up window shows while it opens. It stays in front of your
other windows, and it says whether a newer version is on GitHub. If the project
is on a slow network share, press **Skip scan** on that window. The browser opens
without listing the recordings; press **Scan** when you want them.

## The window

- **Top row:** the project folder (**Project root**), the dataset name
  **Pattern**, and **Scan** to list the recordings again. For another project,
  change the folder and press **Scan**: the project's own pattern, ticks and
  result come back, unless you type another pattern. A folder that cannot be
  found changes nothing.
- **Left:** the filter, and the table of recordings. The window calls each
  processed recording a dataset. Tick **Use** for each
  recording to include. **Tick shown only** ticks what the filter shows;
  **Untick all** clears the ticks. The **Cached** column says which
  recordings are already computed with these settings (green), computed
  with other settings (yellow) or gave nothing (red: *skipped* with the
  reason, such as *skipped: no sorted units*, or *error*). Right-click the
  table for more: clear the sort, forget what was computed, or see the
  details of the last run.
- **Right:** the settings, in tabs:
  - **Data**: what to measure: sorted `units`, `detected` spikes, or a
    signal (`LFP`, `MUA`, `SPIKE`, `AUX`, or `CSD`, the current source density the
    pipeline estimated: a row for each point along the probe). Tick several to get one result
    for each. **Downsample...**, at the end of the row, sets a lower rate
    for each signal. The button turns amber while a rate is set.
  - **Event**: the event to align to and the window around it, as in the
    analysis app's Alignment tab. **Epoch Diagram** draws how the epochs are
    cut on one recording.
  - **Trials**: which trials count (hits only, say) and how they are grouped
    (by `Depth`, say). **Epochs per group** counts them.
  - **Channels**: which shanks or channels to keep, picked on the probe. For
    `CSD`, a channel keeps the CSD point at its site, and a shank keeps every
    point on it; a point between sites (a CSD estimated every N µm) has no
    channel, so leave **Channels** blank to keep those. If the note under the
    fields says *The picks differ*, the spikes and the signals you ticked would
    be computed with different channels: edit the fields to give them one pick.
  - **Measure**: firing rate, count or auROC, the bin size, and an optional
    normalization against the baseline. For sorted `units`, **Unit
    classes** picks which units count: tick **su** for single units only.
    With no box ticked, every unit counts.
- **Bottom:** **Compute**, **Details...**, the post-processing script, and a
  progress bar with **Cancel**.
- **Cache** menu: what the browser keeps between computes (see
  [Faster changes: the Cache menu](#faster-changes-the-cache-menu)).
- **Help → Keyboard shortcuts and right-click menus** lists the keys and what
  the right-click menu of the table does.

## A typical session

1. **Filter and tick.** Type a subject or a tag in the filter, press **Tick
   shown only**, and check the count above the table.
2. **Choose the data and the event.** On the right, tick **units** in
   **Data**, set the **Event** (the stimulus onset, say; set **Pre (s)** to -0.5
   and **Post (s)** to 1: 0.5 s before the event to 1 s after), and on
   **Trials** group by the parameter you care about.
3. **Check the trials.** **Epochs per group** shows the trials in each group
   for one recording (the row you clicked, else the first ticked). Click other
   rows to check them; the window follows. A group with fewer than 5 epochs
   is marked in red: change the filter or the grouping before you compute. **Copy table**
   copies the numbers, to paste into a spreadsheet or your methods notes.
4. **Compute.** The text at the bottom of the **Settings** panel, below
   **Post-processing script**, sums up the result: *812 units × 200 bins × 5
   groups from 32 of 34 datasets*. When it starts with *Out of date:*, the
   settings, the ticks or (after a **Scan**) the recordings' files changed since:
   press **Compute** again. If some recordings gave
   nothing, the line at the very bottom names them and why (*2 not computed:
   recA (no sorted units), recB (error: ...)*) and **Details...** lists
   them all.
5. **Use the result.** Pick a script in the **Post-processing script** list
   (start with `S_EphysDatasetBrowserBasicOutput`, which sorts the units and the
   groups and draws a summary), and press **Run now**; or tick **Run it after
   each Compute or Raw Data** to run it every time.
6. **Save the settings** (**File → Save settings**) to compute the same thing
   again later, or on other recordings.

## Pick recordings by tag

The browser is where [tags](pipeline-app-guide.md#tag-your-datasets) pay
off most. Tag your recordings (by area, cohort, condition, training stage)
in the pipeline app or right here, and a group is one filter away:

- **Tags** *any of* `ofc`, `acx` keeps the recordings with either tag;
  *all of* `ofc`, `cohort-3` keeps those with both.
- **not** `pilot`, `exclude` leaves out every recording with either tag.
- **Tick shown only** ticks exactly what the filter shows.

**Tag recordings here.** Click a recording's **Tags** cell to change its
tags: pick from the tags in use or type new ones, then **OK**. To tag several
at once, select their rows (Shift+click, Ctrl+click) or tick them, right-click
the table and choose **Edit tags...** (the selected rows) or **Edit tags
(ticked)...**, then **Add to all** or **Remove from all**. The tags are saved
in each recording's manifest, so the pipeline app and the analysis app see
them too. After the next **Scan**, a recording you retagged is computed again.

The result is named after the filter's tags (`ofc_StimOnset_Hit_FiringRate`),
and every row of it carries its recording's tags (the Tags column), so a
script can split or check the result by tag. The browser reopens with the
same filter, so the same group can be computed again later: press **Tick
shown only** and **Compute** to take in the recordings tagged since.

## Record values on recordings

[Variables](pipeline-app-guide.md#record-values-on-your-datasets) are values
you record on a recording: a probe depth, a dose, a cohort number. Click a
recording's **Variables** cell, or select (or tick) rows, right-click the
table and choose **Edit variables...** (**Edit variables (ticked)...**). The
window has a row per recording and a column per variable: **New variable**,
type its label (the name tables use is suggested), then each recording's
value, and **OK**. Only the latest value is kept; the manifest viewer
(right-click, **Open manifest viewer**) shows when each one changed. Every
row of a result carries its recording's values, one column each
(`var_probeDepth`), so a script can sort or split the result by them.

## Faster changes: the Cache menu

The first **Compute** reads each recording from disk, which is the slow part
on a network drive. After that, the browser keeps what it read in memory: a
new event, time window, trial choice (Hit, then Miss), grouping or bin size is
computed without reading the files again. Settings you computed before come
back at once, with nothing computed at all.

Everything is on when you start; turn things off in the **Cache** menu when
you need to:

- **Reuse computed results**: off makes every **Compute** start from scratch.
- **Keep results of earlier settings**: going back to settings you used
  before (up to 5) is instant.
- **Save computed results in the result file**: off keeps the result file
  small; the browser then computes again after a restart.
- **Keep loaded spike data in memory** and **Keep loaded signals in memory**:
  which data stay. Signals are large; turn them off if memory runs short.
- **Memory for loaded data**: the most memory they may take. When it is full,
  the recordings you used least recently are let go.
- **Keep data loaded by Compute**, **by Raw Data** and **by scripts**: which
  buttons keep what they read. **Raw Data** is off at first, because its
  data are kept in `B.Sessions` already.
- **Compute here while the data fit**: with **Workers** set, reads the
  recordings in this MATLAB, so they stay in memory for the next **Compute**.
- **Clear loaded data** gives the memory back now. Closing the window does too.
- **Forget all computed results** makes the next **Compute** start from
  scratch. It asks first: **Forget** or **Cancel**.

The grayed line in the menu shows how much memory the loaded data take now.
**Scan** keeps them for the recordings whose files did not change.

## Common tasks

| ...do this | Do this |
| --- | --- |
| compare the same measure across two definitions of the event or trials | keep each as an **Event & trial definition** (**+**), then switch between them in one click |
| keep only single units, not multiunits | tick **units** in **Data**, then on **Measure** tick **su** under **Unit classes** (and leave **mua** unticked) before **Compute** |
| look at single trials, not just the averages | tick **Keep single trials, not just averages** before **Compute** |
| get the whole recording, not cut around events (for a model or a toolbox) | **Raw Data** (or **Trials Only** for the behavior alone) |
| use less memory, or work at a lower rate (an LFP at 250 Hz, say) | **Downsample...** beside **Data**: type a rate for each signal (blank keeps the rate on file), **OK**. The signal is filtered first, so nothing aliases. The window shows the band that passes unchanged (up to 0.38 × the new rate) |
| hand the data to FieldTrip, Chronux, neuroGLM, the mTRF toolbox or a CSD estimate | pick that script in the **Post-processing script** list and **Run now**. The two CSD scripts estimate a CSD from the LFP you computed; they leave out the CSD the pipeline already saved (**Data** *CSD*), which is a CSD already, and they use the iCSD that comes with the repository |
| measure the current source density (CSD) the pipeline estimated | tick **CSD** in **Data** (the Signals step must have written it: **CSD** shows in the **Signals** column), then **Compute**. The result has a row per point along the probe, in µA/mm³ (positive = a source). To keep some, pick channels or shanks on the **Channels** tab. **Magnitude** does not apply to it |
| run the same computation without the window | **File → Export compute script...** |
| compute faster | set **Workers** to compute several recordings at once (needs the Parallel Computing Toolbox and memory for one recording per worker); after the first **Compute**, the [Cache menu](#faster-changes-the-cache-menu) keeps the recordings in memory |
| free memory | **Cache → Clear loaded data**, or a smaller **Cache → Memory for loaded data** |
| start a recording again from scratch | right-click the table: **Forget cached (ticked)** (all recordings: **Cache → Forget all computed results**) |
| tag the recordings you picked (`cohort-3`) | tick them, right-click the table: **Edit tags (ticked)...**, type the tag, **Add to all**, **OK** |
| see how a recording was processed (its manifest) | click its row, then right-click the table: **Open manifest viewer** (or **File → Open manifest viewer**) |

## The lab database

If your lab uses its database, the app can record there what it does. It is
optional, and the app works the same without it.

- **Set it up once:** **File → Lab Database...** (Ctrl+Shift+D). Tick the box, type the server
  and your login, click **Set password...**, then **Test connection**.
- **The lamp** at the bottom right of the window says **connected**, **offline**
  (the server did not answer; keep working) or **attention** (something on
  this computer needs fixing; point at the lamp to see what). Click it to
  open the Database window.
- **Find recordings:** **File → Open from database...**. Type a subject,
  pick a project or days, **Search**, select the sessions and **Open**: the
  folder that holds their outputs becomes the root, it is scanned, and
  those recordings are ticked.
- **Records wait for you** when the lamp says **· N need you**: open the
  Database window and read the outbox. A folder whose subject the database
  does not have holds its records: click **Assign subjects...** and pick the
  right one (the folder name may be misspelled; the folder is not renamed). A
  new animal is entered in the lab's master log until the lab has cut over
  from it; assign or release the record once the animal has arrived in the
  database.

**Help** has **Lab Database Help**, **Help: the lamp** and **Help: the Database
window**. See [Lab database](database.md) for the details.

## When something goes wrong

- **A recording is missing from the result.** Look at its **Cached** cell
  (red: *skipped: ...* with the reason, or *error*) and at the line at the
  bottom, which names the recordings that were not computed. **Details...**
  (or right-click the table: **Details of the last run...**) lists every
  recording of the last **Compute** with its status and the whole reason.
  *Skipped* means the recording has nothing to give these settings (no
  sorted units, no LFP, no CSD, ...): run the missing pipeline step, or untick it.
  A recording has no CSD when its probe has no column of at least 3 sites,
  or the Signals step's **CSD** was not ticked: its **Cached** cell then says
  *skipped: no CSD extract*, and the line above the **Data** boxes says *N of M
  ticked lack CSD (skipped)*.
  *Error* means something failed: the reason says what; fix it and press
  **Compute** again (only the failed recordings are computed again).
- **Compute stops, saying the time bases differ.** The recordings' signals
  were saved at different rates. Press **Downsample...** beside **Data**, type
  one rate for that signal, no higher than the lowest rate among them, and
  press **Compute** again.
- **An edit is undone at once.** The setting does not fit the others; the
  status line at the bottom says why.
- **A script fails.** The status line names the script and the line; the
  result is kept, so fix the script and press **Run now** again.
- **MATLAB runs out of memory.** Turn off **Cache → Keep loaded signals in
  memory**, or pick a smaller **Cache → Memory for loaded data**.
- More: [Errors and warnings](EphysDatasetBrowser.md#errors-and-warnings).

<!-- wiki: ![The Details window after a Compute: a row per recording and kind of data, with its status](images/dataset-browser-details.png) -->

## Next

<!-- wiki
- To use the result in your own MATLAB code, write a post-processing script, or compute without the window: [Dataset browser scripting](Dataset-Browser-Scripting).
- To take the data into an analysis toolbox: [Toolbox connectors](Analysis-Toolbox-Exports), [neuroGLM](NeuroGLM-Connector), [mTRF](mTRF-Connector), [current source density](CSD-Connectors).
-->
- To look at the units of a recording one at a time: the
  [analysis app guide](analysis-app-guide.md).
