# Lab database

The toolbox can record its work in the lab's
lab database: which recordings
there are, which files every step wrote, from what and with which settings,
and where those files are now. The apps also use it to find files. It is
optional. With the database turned off, or out of reach, every app and every
pipeline run works exactly as before: nothing waits for the server and
nothing fails because of it.

> Status, 2026-11-18: everything on this page is in place: the settings, the
> connection, the storage roots and the Database window; the outbox, where
> every pipeline step, copied session, file movement, phy curation and run of
> figures is recorded on this computer as it is written; sending it to the
> server; and finding recordings and files through the database. The client
> itself is the `labclient` package of the CarasLabDB-client repository, held here as a submodule (see
> [One client for every toolbox](#one-client-for-every-toolbox-on-the-computer)
> and [Requirements](#requirements)).

## What is recorded

Whenever a step writes a file, a record of it is kept on this computer, in
the *outbox*, until it can be sent. Nothing waits for the server, and a
record that cannot be kept never stops the step (it is a warning).

| Written by | Recorded as |
| --- | --- |
| the artifact detection (when its intervals are kept in a file), `.bin`, Signals, Spikes, Behavior, NWB export | one analysis event per step: `ephys_analysis/<step>`, the record of how the output was made (its own JSON text), the code and the machine, when it started and ended, the files it read and the files it wrote |
| a sort, once it is done | one analysis event, `kilosort4` or `spikeinterface/<sorter>`, under the id it got when it was launched, whichever computer finds it done |
| the Copy tab (`copySessions`), per session copied | a recording event with the recording files where they were copied to, and a behavior event with the ePsych file and its trial count, at the start time saved in the file (`Info.StartTime`; else, and for a stitched file, the time it was paired by). A file ePsych recorded itself is filed as a copy of ePsych's event when both say the same time and trial count; otherwise it is held for you. A session copied again (to a backup, another computer) whose raw files are byte for byte those of a recording already in the database is that recording, when it agrees with it: the same time, and the same value of every detail both give (acquisition system, duration; for an ePsych file, the start time and trial count). Its files are then recorded as copies of the recording's, in its session, and the folder's session file takes that session; no second session or recording is made. When it does not agree, it is held ([a copy that says something else](#a-copy-that-says-something-else)). A record of the folder sent before that (a step) waits while its raw files are being hashed, so it finds the session too |
| the pipeline's output transfer (its Transfer section), and the copy for the analysis app (**File → Copy files for the analysis app...**), per batch | each copy of a file a step wrote, as a file of that step; for a move, the source recorded as moved to its copy. A move with the database on checks every copy by SHA-256, and removes a source only once its copy is noted: when the records of a batch cannot be kept (this computer's disk is full, for example), the batch's recorded files stay where they were. A copy that is not its source's bytes is held |
| the Clean up tab (`runLocalCleanup`) | each file it removes that a record names: deleted or recycled, recorded as deleted; moved, its new place recorded and the file as moved there |
| a run of figures (the analysis app's Run, the pipeline's Analysis step, `EphysAnalysisRunner.run`) | one analysis event, `ephys_analysis/figures`: the analysis config the run started with (an edit made while it ran is not in it), the code and the machine, when it started and ended; its inputs the files it read (each dataset's read ledger, by the files' ids where the dataset's records name them as they were read; any other file listed, not guessed); its outputs the reports, the run record and the figure files under a storage root mapped here (the others listed as `unrecorded_outputs`). A figure file kept from an earlier run (`Export.Overwrite` off: on disk already, not written again) is not an output of this run; it is listed as `kept_outputs`. A file the run wrote itself is never kept: when two datasets' (or figures') pages have one file name, the first page's file is written and recorded once, as its output, and the later page is not written (its result row says so). A report written again at the same place with other bytes replaces the earlier one. It names a session when the run covers one dataset. A canceled run is recorded as failed (`outcome` canceled), with the files it wrote before the cancel. A run that stops with an error is recorded too, as failed (`outcome` failed, `error` the error), with the files it wrote before the error (also the pages a figure wrote before it failed or was canceled: its result row lists them; a page stopped on a worker while it was drawn is not listed, and the Log says it may have left a file partly written); the error still reaches the app or the script. A run that finished without drawing a figure, because each figure it tried failed, is failed as well (`outcome` finished); `figure_errors` counts a run's failed figures, so one that drew some and failed others is succeeded and says how many failed. The Log says what is kept (the event, its status, how many files it read and wrote) and which files were left out: those under no storage root mapped here, by folder, and the kept ones. Ctrl+C stops MATLAB itself: such a run is not recorded (press **Cancel**) |
| phy, saving in a sort a record names (seen at the next scan) | one analysis event, `phy`, ended when phy saved: its inputs the sort's files as recorded, its outputs the files phy changed or added, each changed one replacing the version before. Opened with **Open in phy** in the pipeline app, the launch is noted (who, on which computer, when), and the event names that person as who opened phy; opened another way, the event says it is not known. The event's person is whoever records it. When phy noted the save itself (its `phy_curation_history.jsonl` in the sort's folder names each save: the phy session and the time), the record carries that name, so a save that phy also records is one event in the database, whichever record arrives first; what this record lists that the other did not (a file, an input) is then added to that event |

Previews, results kept in memory, the manifests, locks, logs, caches and the
favorites and notes are not recorded. A record of a step that wrote nothing
(an artifact detection kept in memory) is not kept either.

Each file is recorded with its storage root and path, its size, time and
SHA-256. Files up to **HashInProcessMB** (256 MB) are hashed at once; a larger
one by a separate process (PowerShell with .NET's SHA-256 on Windows,
`shasum -a 256` on macOS, `sha256sum` on Linux), so no step waits for it. A hash is kept
only for the bytes that were captured: when a file's size or time changes
before it is hashed, its record is held, with the reason, for you to look at.
A file a step rewrote is recorded as a new file that replaces the earlier one;
rewritten with the same bytes, it is the same file. When two steps list one
file (**Behavior** adds its events to the extract files **Signals** wrote), the
file belongs to the step that was recorded last. Only the bytes say which,
so a file over the limit that a step writes again with the size it had is
hashed at once after all, in MATLAB, when the hash of the version before is
known (from the dataset's record or this computer's outbox): the step waits
for one read of the file. When that hash is not known (the earlier version
was recorded on another computer and its hash is not in the record), the file
is hashed later as usual and recorded as a new file that replaces the earlier
one.

For the files of a run of figures, which no dataset's record lists, this
computer keeps its own list of the last file recorded at each place:
`analysis_outputs.json` in its database folder, read once per run for the
lookups and once more just before it is written (to keep what another
MATLAB here noted meanwhile), and written once per run. Nothing is taken out of it: a file that is not there now (deleted,
or on a share that is not mounted) may be written again, and the run that
writes it needs the entry to record what it replaces. A list that cannot be
read is left as it is, with a warning (`LabCapture:OutputLedger`), and the
run is recorded without it; delete the file to start a new list.

The records keep their ids, so sending one twice writes it once. The
dataset's session id is kept in its folder, in `<Name>_labdb.json`, so every
record of a dataset names the same session, from every computer.

The outbox is the folder `tools/ephys_analysis/outbox` below this computer's
client folder, which the lab's programs share:
`%LOCALAPPDATA%\caraslabdb\client` on Windows,
`~/Library/Application Support/caraslabdb/client` on macOS, and
`$XDG_DATA_HOME/caraslabdb/client` (else `~/.local/share/caraslabdb/client`)
on Linux. The format of a record is in
[file-formats.md](file-formats.md#lab-database-bundle-caraslabdb-bundle2).

### Finding recordings

**File → Open from database...** finds recordings in the lab database: by
subject, project, the days they were recorded (from, to) and tags.
**Search** (Enter) lists each session with where it is on this computer (its
storage root mapped here, and whether the folder is there now) and the
folders here that hold its outputs, wherever they were copied to. **Open**
(Ctrl+Enter) opens the sessions selected:

- **The analysis app** shows their output folders (the source's folders
  mode; the config's figures stay, and the config is unsaved until you save
  it).
- **The pipeline app** makes the folder that holds the session folders the
  project root, scans it, and ticks those sessions (the others unticked).
  It turns **Recursive** on when a session is deeper than the folders
  directly in the root.
- **The dataset browser** makes the folder that holds their output folders
  the root, scans it, and ticks those recordings.

A session that is not on this computer (its storage root not mapped here,
or its folder not there) is named in the message and left out. Sessions on
different drives or shares cannot be opened together in the pipeline app or
the browser: they have no folder in common. The status bar names a folder
the scan did not find as a dataset.

The database only says where to look: the apps read the files they find
there as always. A dataset's output folder is known from its files' rows,
which name each file's place in it (`dataset_rel`, [file formats](file-formats.md)),
never guessed from a path. While the database does not answer, the last
search is shown, with its date.

When a dataset's file is not in its folders but its manifest says it was
written, the apps also look in the folders the database names for its
session (a copy or a move by the output transfer), by the same rules as in
its own folders; a file found in its own folders always wins. See
[DatasetOutputs](DatasetOutputs.md#files-that-have-moved-the-lab-database).

In scripts: `T = LabLocator.sessions(Subject="G-0421")`,
`LabLocator.outputFolders(T)`, and `LabLocator.commonFolder(folders)` (the
folder that holds them, as the apps use it).

## When it is sent

### Sending

What waits in the outbox is sent when the database answers:

- **While an app is open,** every 15 s, one record at a time. Records not
  tried yet go first (oldest first), then those that wait, the one tried
  longest ago first. Each try waits 2 s at most for the server. Nothing is
  sent while a pipeline run or an analysis run is going.
- **At the end of a pipeline run started by a script** (for up to 10 s;
  `EphysPipeline.FlushLabRecords`), and at the end of a scheduled copy or a
  background precompute (up to a minute). What is left is sent later. After a
  run started in the pipeline app, the app's timer sends its records.
- **From the Database window:** **Send now** (Ctrl+R).

Sending a record twice writes it once: the database keeps each record's id
and digest. A connection that breaks while a record is sent leaves it
waiting; it is sent again later, and the database answers that it has it.

**The session.** A record's session is the one its dataset's session file
names. The first record of a dataset creates it, in the storage root of the
dataset's folder, for the subject the folder's name gives.

**Who did the work.** Every record names the person: the one set up on the
computer that captured it, or else the person your login is. A record
captured under another login waits for you to choose **Send as me** in the
Database window; the database notes that it was sent on that person's
behalf, and stamps your login.

**Inputs.** Each file a step read is linked to the step when the database has
that file. When it does not have it yet (the copy that registers it is still
waiting), the link is sent later; a link that has waited 14 days is held. A file this computer cannot name (one it
did not capture) is listed with the record (`unresolved_inputs`), never
matched by its path alone.

### Where a dataset stands

- **The manifest viewer's Database tab** lists the dataset's steps and the
  files they wrote, with where each record is on this computer (sent, to
  send, held or failed with why, discarded, or not recorded here: captured
  while the database was off, or on another computer), and the dataset's
  records in the outbox. **Check the database** asks the database (2 s at
  most) whether it has each step, whether each file is present (or was
  replaced, moved or deleted) and when it was last verified. **Lineage of
  the file...** shows what the selected file was made from.
- **The pipeline app's Review tab** has a **Database** column: the
  dataset's records, as "4 sent, 1 to send".

### In scripts

```matlab
b  = labclient.DB.connect();        % the open connection, or [] (never an error)
st = labclient.DB.status();         % State, Message, Since, NextTry
s  = labclient.Settings.load();     % this computer's settings
[root, rel, why] = labclient.Roots.locate("Z:\data\G-0421\s1\s1_extract.mat", s);
p  = labclient.Roots.resolve("nas-main", "G-0421/s1/s1_extract.mat", s);
```

`labclient.DB.connect(Force=true)` tries again at once, while offline. Turn
the database off for a script with `s.Enabled = false;
labclient.Settings.save(s)`.

A writer called from a script records its work as the pipeline does. What
waits in the outbox, and sending it:

```matlab
T = labclient.Outbox.list(Tool="ephys_analysis");   % id, tool, state, type, captured_at, sealed, file, note
c = labclient.Outbox.counts(Tool="ephys_analysis");   % pending, claimed, held, failed, done, discarded, unreadable
n = labclient.Hasher.work(Budget=30);   % finish the hashes that are still needed
r = LabBridge.flush(Budget=30);    % send for up to 30 s: sent, pending, held, failed, unreadable, message
                                   % (nothing while a run in this MATLAB has sending suspended: message says so)
r = ds.Processing.spikes;          % event_id, outputs (path, bytes, mtime, artifact_id, sha256)
```

A writer of your own stores its record the same way:
`ds.setProcessing("spikes", r, StartedAt=t0, Provenance=prov)`. A script that
sends with `labclient.Sync.flush` itself should call `LabBridge.registerTool()`
first (anything captured in that MATLAB has done it already), or the records
of datasets wait for a MATLAB that has.

## Turning it on

### Set it up

Open **File → Lab Database...** (Ctrl+Shift+D) in any of the apps (the pipeline
app, the analysis app, the dataset browser), or click the **Database** lamp at
the right end of the status bar of an app or of the manifest viewer (which
has the entry under **Help**, having no File menu).

1. Tick **Use the lab database on this computer**.
2. Fill in the **Server**, the **Port** (5432 unless you were told otherwise)
   and the **Database** (`lab`).
3. **Your login** is your own database login, never a shared one. The
   database administrator creates it and maps it to you.
4. **Your email** is needed only when your login is not mapped to you.
5. **Lab time zone** is the zone in which times written without one are read:
   old files and rig clocks. It starts as this computer's zone.
6. Click **Set password...**. MATLAB's own window asks for it and stores it
   in your MATLAB vault. The toolbox never sees it typed, and it is not
   written to the preferences, a config, a script or any file.
7. Click **Test connection** (F5). The window says what came of it, and
   which lab person you are in the database.

The settings are kept in the client's preferences (group `CarasLabDBClient`, the same for every toolbox on the computer). The window's
keys are Ctrl+S (save), F5 (test the connection), Ctrl+R (send now),
Ctrl+L (the Local cache window), F1 (help), Esc or Ctrl+W (close) and
Ctrl+? (the list).

### Storage roots

The database stores a file as a *storage root* and a path below it, for
example `nas-main` and
`G-0421/G-0421_260702_141210/G-0421_extract.mat`. Each computer says where
each root is on it, under **Storage roots on this computer**: pick the folder
(**Browse...**), type the root's name and click **Add**. For example,
`nas-main` might be `\\nas\data` on one computer and `/Volumes/data` on
another.

A workstation's own data disk is a root of its own, for example
`ws-rig2-d`, so files written there are recorded as soon as they are
written. Copies and moves to the NAS add their own records. To create such a
root, map it and choose **Remove / Register... → Register**: the root is
added to the database and a marker file (`.caraslabdb-root.json`, holding
the root's name and id) is written at the top of its folder.

A folder whose marker names another root is refused. A mistyped drive letter,
or a share mounted at another letter, therefore cannot file data under the
wrong root. On Windows and macOS, which ignore letter case in paths,
paths are stored with the spelling the files have on disk, so a path typed in
another case is not a second file.

### Requirements

- The submodule `external/CarasLabDB-client`: clone with
  `git clone --recurse-submodules`, or run `git submodule update --init` in
  an existing clone. This toolbox needs interface version 25 of the client or
  later. Without it, or with a client another program loaded in the same
  MATLAB that is older, the lamp's place holds a gray button, "Database: not
  available", that says which, and the apps work without the database
  ([Working without the client](#working-without-the-client)).
- MATLAB R2024b or later and the Database Toolbox (the client connects with
  its native `postgresql` interface). Without the Database Toolbox the lamp
  says **attention** with the reason, and nothing is sent; the apps work as
  before.
- MATLAB's vault (`setSecret`, `getSecret`) for the password.

### The lamp

| Lamp | Meaning |
| --- | --- |
| Database: off | not set up, or turned off, on this computer |
| Database: connected | the connection is open |
| Database: offline | the server did not answer; the apps keep working, and a new try waits a pause that grows with each failure (5 s, 10 s, ... up to 5 minutes) |
| Database: attention | something on this computer must be fixed: no password stored, the login refused, the Database Toolbox missing. The tooltip says what |
| Database: not available | a gray button in the lamp's place: the lab database client (the submodule) is missing or older than this toolbox needs, or MATLAB is older than R2024b. The tooltip and a click say which; the apps work as before |
| ... · N to send | N records wait to be sent |
| ... · N need you | N records are held, failed or unreadable (the lamp is red): see the outbox in the Database window |

Before opening a connection, the toolbox checks that the server accepts one
within **ConnectTimeout** (default 5 s). An unreachable server therefore costs
a few seconds once, not a window that hangs.

### One client for every toolbox on the computer

The client, the Database window and its lamp are not part of this toolbox:
they are the `+labclient` package of the
[CarasLabDB-client](https://github.com/dstolz/CarasLabDB-client) repository,
which this repository holds as the submodule `external/CarasLabDB-client`. A
computer is set up once, whichever program records: one set of settings, one
vault password, one map of storage roots, one lamp. Each program has an outbox
of its own, named by its tool: this toolbox's is `ephys_analysis`, every
record it writes names that tool, and a MATLAB sends only the tools registered
in it.

The settings are kept in the MATLAB preferences, group `CarasLabDBClient`;
the outboxes, the hashes and the caches in the client folder (this toolbox's
records in `tools/ephys_analysis` below it; [where it is](#what-is-recorded)).

## Records that need you

The lamp says **· N need you**, and the Database window lists each record with
the reason. No dialog opens when a record is kept, held or refused.

### A subject the database does not have

A folder whose subject the database does not have holds its dataset's records.
The client's timer opens no window. Open the Database window and click
**Assign subjects...**: a window shows one subject that records wait for, on
**Assign to existing** with no subject chosen.

- **Assign to existing**: the folder name may be misspelled; the subjects
  are listed nearest first.
- **Create subject**: add it to the database (its id, project, species and
  sex). It is offered only after the lab has cut over from its master log.
  Until then a new animal is entered in the master log; its record stays held
  until the animal has arrived in the database and you assign or release it.
- **Next subject** leaves this subject's records held and shows the next.

The choice is noted in the dataset's session file (and, while the box for the
other datasets is ticked, as it is when the window opens, in those of the
other datasets whose folders name the same subject). Folders are never
renamed. The records of a scheduled copy, which no one watches, stay held
until a person assigns or releases them.

### A copy that says something else

A recording or behavior session whose raw files are byte for byte those of one
already in the database, but which gives another time or another value of a
detail both give, is held with both values, and nothing of it is sent. Later
records of the folder wait meanwhile. In the Database window, read the note and
decide:

- this record is wrong: **File as copy** (its files become files of the
  database's event, whose values stay), or **Discard...**;
- the database is wrong: correct the event there, then **Release**.

### The outbox's states

A record that cannot be sent is kept, with the reason in its note:

| In the outbox | Means | What to do |
| --- | --- | --- |
| to send | waits for the server, for its SHA-256 (shown as hashing), for input files that are not in the database yet, or for the step that made its files | nothing, unless what it waits for is never recorded ([work done while the database was off](#working-without-the-client)): then **Discard...** |
| held | waits for you: a subject; a storage root to map or register; another login; a file that changed after it was captured; a [copy that says something else](#a-copy-that-says-something-else) than its event; files that are another subject's, or a retracted event's; input files missing for 14 days; a file or folder name the database does not take (a character outside printable ASCII, one of `< > : " \| ? *`, or a name ending in a period or a space); a conflict (the same id sent with other content) | read the note; fix it, then **Release**. A name the database does not take: rename the file or folder, record the work again and discard this record |
| failed | the database refused it, for the reason given | fix the cause, then **Retry** |
| unreadable | a damaged record file, which is no record any more: nothing sends it | **Details**, record the work again if it was not sent, then **Discard...** it |
| discarded | you chose never to send it (**Discard...**, which asks first); it is kept, with who and why | nothing |

The lamp counts them: **· N to send**, or **· N need you** (held, failed or
unreadable; the lamp turns red).

## Working without the client

Every app and every pipeline run works without the database. The database is
off on a computer when the box **Use the lab database on this computer** is
not ticked (the lamp says **off**), or when the client cannot be loaded (the
gray button **Database: not available**, whose tooltip and click say why; **File
→ Lab Database...** says the same). A server that does not answer is not
"off": records are kept and sent later.

While the database is off:

- nothing is put in the outbox, so nothing is sent: no record of a step, a
  copied session, a file transfer or clean up, or a run of figures;
- each pipeline step still stamps its own record in the dataset's manifest (an id, the
  times, who ran it, the code, and each output's id, size and time), with or
  without the client.

Turning the database on later does not send that work: nothing goes back over
it. What is recorded afterwards is only what happens, or is first seen, while
the database is on:

- a step run again, or a session copied to a new place;
- a background sort launched while it was off, when its finished run is taken
  into the dataset's record while it is on;
- a phy save in a sort made while it was off, at the next scan.

A later record that reads a file a step wrote while the database was off
cannot link it: the link waits for the file and is held after 14 days. **Discard...** it. A
transfer or clean up of such files makes a record that waits for the step that
made them, which never comes: it stays **to send** until you **Discard...**
it.

## For developers

[`LabBridge`](../pipeline/LabBridge.m) is the door to the client, and the only
code that loads it (`useLabClient`, with `LabBridge.ClientVersion`, interface
version 25; nothing else puts the submodule on the path, and `addpath_nogit`
leaves the folder out). The tool's name is `ephys_analysis`
(`LabBridge.Tool`). Under it the toolbox registers its hooks (the dataset
session files, `LabCapture.readSession` and the others), the first time
anything is captured. `LabBridge.openHelp` opens this page, or the client's
own wiki about its lamp and its window. A run started in the pipeline app does
not send at its end (the app sets `EphysPipeline.FlushLabRecords` to false;
the sending timer does it).

### Where the code is

The client is in the CarasLabDB-client repository (`matlab/+labclient`: `DB`, `Settings`,
`Secrets`, `Roots`, `Bundles`, `Outbox`, `Hasher`, `Sync`, `SubjectCache`,
`Backend`, `CarasBackend`, `FakeBackend`, `Panel`, `Lamp`,
`SubjectAssignDialog`, `Prefs`, `fileSha256`, `pathKey`); see its README. In
this repository:

| File | What |
| --- | --- |
| [`LabBridge`](../pipeline/LabBridge.m) | the door to the client: loading it from the submodule, the lamp, the window, its key and its help, the sending timer, `suspend` and `flush` (none ever throws; all safe with the client missing), this toolbox's tool hooks |
| [`LabCapture`](../pipeline/LabCapture.m) | what a step or a copy records, and the session file; `EphysDataset.setProcessing` calls it |
| [`LabLocator`](../pipeline/LabLocator.m), [`LabLocatorDialog`](../pipeline/LabLocatorDialog.m) | finding recordings through the database, and where they are here |

### Tests

`test_LabDB` tests this toolbox's side: `LabBridge`, the hooks it registers,
the hand-over of the test preference store to the client, a missing client
turning recording off with a sentence, and a step's record being the same with
the database off and on. `test_LabCapture` checks what the steps and
copies record, in a temporary preference store and a temporary client folder,
and `test_LabSync` the sending of those records against the client's in-memory
database (`labclient.FakeBackend`): once, a lost answer, a conflict, subjects
to assign, another login, a copy and the step that read it, an unreachable
server, a failed step, runs of figures (the config they started with, a run
that throws, a `LogFcn` that throws as a run ends, one that drew no figure,
kept figure files, the output ledger),
a discarded record. They need no server and no
Database Toolbox, and touch nothing of yours. The client's own tests (the
bundles, the outbox, the hashes, the settings, the window, the lamp, the
records of no dataset, the subject cache) are in the CarasLabDB-client repository.
