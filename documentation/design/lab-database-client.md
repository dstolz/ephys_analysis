# Design note: this repository's own lab database client

Status: draft for review (step 1). Nothing is implemented yet.
Developer note: not a wiki page (it is not in `tools/wiki/pages.json`).

Sources read: this repository at `6a010dd`, and CarasLabDB at `1cb59bf`
(2026-12-01). The CarasLabDB paths below are relative to that repository.

## 1. Goal and boundary

The lab rule says no repository may depend on the CarasLabDB repository.
This repository will talk to the lab's PostgreSQL server through its own
code, using the Database Toolbox `postgresql` connection. It will not call
the `CarasLabDB` class or the `labclient` package, and nothing will look for
a CarasLabDB checkout.

What the server stores and is asked must not change. The bundles in the
outbox, and the SQL statements sent for them, must be byte-identical to what
the current path produces.

## 2. How the server is reached today

The call chain is
`LabBridge` / `LabCapture` → `labclient.*` → `labclient.CarasBackend` →
`@CarasLabDB` → the Database Toolbox `postgresql`.

### Connection
- `postgresql(Username, Password, Server=, PortNumber=, DatabaseName=)`
  (`@CarasLabDB/CarasLabDB.m:323-324`).
  - No SSL options and no `application_name` are passed.
  - `PGCONNECT_TIMEOUT` is set only for the duration of that call (`:319-325`).
- Before opening, a TCP probe runs:
  `tcpclient(Server, Port, ConnectTimeout=min(ConnectTimeout,10))`
  (`+labclient/CarasBackend.m:31`).
- Session setup, in `pInitSession` (`CarasLabDB.m:2886-2941`):
  - `SET TIME ZONE '<local IANA zone>'`;
  - a schema version check against `lab.schema_version`, which must equal 1;
  - `SET statement_timeout` / `SET lock_timeout`.
- The person is looked up locally and is not sent as a session variable
  (`CarasLabDB.m:2744-2814`):
  - from `PersonEmail` with `lower(email)=lower(...)` on `lab.person`;
  - otherwise with `lab.fn_current_person()`.

### Authentication
- Each person has their own login: plain username and password.
- The password is kept in the MATLAB vault under the key
  `"CarasLabDB:" + Username + "@" + Server + ":" + Port + "/" + DatabaseName`
  (`+labclient/Secrets.m:26-30`). The vault functions need R2024a or later.
- The server stamps `recorded_login := session_user` itself
  (`fn_stamp_login`, `design_docs/schema.sql:2362-2404`).

### How SQL is sent
- Nothing is sent as a bound parameter. Every value is formatted into the SQL
  text as a literal by `CarasLabDB.sqlLiteral` (`CarasLabDB.m:3454-3572`):
  - datetimes as `TIMESTAMPTZ 'yyyy-MM-dd HH:mm:ss.SSSSSSxxx'`;
  - JSON as `'...'::jsonb`;
  - text with `'` doubled, or `E'...'` when the text contains a backslash;
  - doubles in their shortest exact form.
- Writes run inside `pTransact` (`:2557-2626`):
  - `AutoCommit` off;
  - `SET LOCAL caraslabdb.txn = '<marker>'`;
  - the marker is checked before commit (`transactionInterrupted`);
  - rollback on error.

### What `recordEvent` does
`recordEvent` is not a server function. It runs plain SQL in one client
transaction (`@CarasLabDB/recordEvent.m`, `CarasLabDB.m:2233-2434`):
1. It reads `attributes->>'client_digest'` for the event id.
   - A different digest raises `CarasLabDB:idConflict` and nothing is written.
   - The same digest returns `Outcome="existing"`. This is the idempotent resend.
2. For each output it finds the current file row through
   `lab.fn_normalized_path` and `lab.artifact_version`.
   - A withdrawn file raises `fileWithdrawn`.
   - An active row is reused and noted in `unchanged_outputs`.
3. It inserts into `lab.event` and `lab.<type>_event`.
4. With `MissingInputs="skip"` it drops inputs the server does not have and
   reports them; it then inserts the rest into `lab.event_input`.
5. It inserts into `lab.artifact`, and adds `restored` / `replaced` rows to
   `lab.artifact_disposition`.

The digest is stored as `attributes.client_digest`, written by recordEvent
itself (`recordEvent.m:232`).

### Rules the client applies before anything is sent
- **Identifiers.** Lower-case uuids (`Bundles.newId`). The event id is the
  bundle id. `PersonId` must be a lower-case uuid (`Settings.m:126-132`).
- **Digest.** SHA-256 over the UTF-8 bytes of `jsonencode(canonicalRecord(record))`
  (`Bundles.m:402-409, 644-647, 742-756`).
  - Empty `dataset.tool` and empty `subject_id` are dropped first.
  - Lists stay arrays.
  - The digest is sealed only once every output has a 64-character SHA-256.
- **Times.**
  - Text `yyyy-MM-dd'T'HH:mm:ss.SSSSSSxxx`, and must carry a zone (`Bundles.m:58-75`).
  - File mtimes are written to the millisecond.
  - At send time the text is parsed to a UTC datetime (`Sync.m:1655-1667`).
- **Attribution.**
  - `RecordedBy` is `performer.person_id`; else a unique match on `performer.person_email`
    through `lab.person`; else, when the record is this login's, `fn_current_person`
    (`Sync.m:1526-1538`).
  - A record captured under another `db_username` is held (`needs_login`)
    until someone chooses "Send as me". That adds `sent_on_behalf_of`
    (`Sync.m:636-645, 693-704`).
- **Resend.** An outbox id is written once. `Outbox.put` refuses changed
  content for an id that is already `done` (`labclient:Outbox:Sent`); a
  supersede is a new event (`Outbox.m:121-129`).
- **Holds** are local outbox states. Nothing on the server holds a record.
  A record is held for:
  - a subject the server does not have (`needs_subject`);
  - no person;
  - a storage root that is not mapped or not registered;
  - a bad path (`Roots.pathProblem`);
  - a folder/session mismatch;
  - an ambiguous or withdrawn copy;
  - a digest conflict;
  - a file that changed after it was captured;
  - a record the database would refuse (`not_sendable`).
  The full list is in `Sync.m:633-749, 1409-1524`.
- **Failed** means any other error from the server. Unreachable and transient
  errors leave the record pending and back off (`Sync.m:1596-1638`).
- **Supersede and correction.** recordEvent never sets `supersedes`. The
  client only *reads* corrections: `currentEvent` and `versionInForce`
  follow `superseded_by`.
- **Copies.** A recording or behavior event whose raw files are byte for byte
  those of one current event is not recorded again. Its files are added with
  `addArtifact` under that event (`Sync.m:790-956`).
- **Files and dispositions** (moves, deletions, replacements) go as `files`
  bundles through `addArtifact` / `addArtifactDisposition` (`Sync.m:958-1258`).
- **Ordering.** `after` ids must be done first. Inputs the server lacked are
  sent later as `edges` bundles through `addEventInput ... ON CONFLICT DO NOTHING`.

### Unverified
- The MATLAB error identifiers the Database Toolbox gives for server errors.
- The driver's types for `timestamptz` and `uuid` columns. I know them only
  from code comments.
- How `jsonencode` formats edge cases: non-ASCII, control characters, and
  doubles other than the golden-file examples.
- What happens on Windows when `movefile 'f'` is used as an atomic replace.

## 3. Inventory of dependencies

### Path, setup, CI and tools
| Where | What |
|---|---|
| `pipeline/useCarasLabDB.m:1-28` | looks in `CARASLABDB_DIR`, then a sibling `CarasLabDB`, then a sibling of the parent folder, and calls `addpath` |
| `pipeline/LabBridge.m:50-64, 157-159` | `available()` calls `useCarasLabDB`; the missing-client message tells the user to get CarasLabDB |
| `pipeline/run_all_tests.m:87` | `useCarasLabDB()` |
| `pipeline/usePicard.m:20` | "See also useCarasLabDB" (a comment) |
| `.github/workflows/matlab-tests.yml:79-89` | step "Check out CarasLabDB beside this repository" (`git clone`) |
| `tools/wiki/gen_api.py:1022` | lists `useCarasLabDB` in an API group |
| `pipeline/AppPrefs.m:154-161, 183-184` | sets `CARASLABDB_CLIENT_PREFS_FILE` for test preference stores |
| `documentation/README.md:48, 441-452` | dependency text: CarasLabDB must be on the path |
| `documentation/database.md:4, 16, 40, 110, 230, 239-353` | the client is CarasLabDB's; Requirements (`:299-321`) say to obtain it; the API is `labclient.*` |
| `documentation/file-formats.md:1851-1955` | the bundle format, described as `labclient.*` |

### Calls into labclient (all in `pipeline/` unless a path says otherwise)

**LabBridge.m** (the door to the package):
- `available` / `recentEnough`: `labclient.Api.Version` (`:74`).
- `migrate` (`:80-146`) uses `labclient.Prefs`, `DB.folder`, `DB.EnvVar`
  and `Settings.save`. It moves the old `%LOCALAPPDATA%\ephys_analysis\labdb`
  files into the client folder and writes `migration_from_ephys_analysis.log`.
- `registerTool` (`:162-176`): `labclient.Sync.registerTool` with the hooks
  `readSession`, `copyOfSession` and `assignSubject`, and `TakesUntagged=true`.
- `lamp` (`:185-203`): `labclient.Lamp`. It also starts the `Sync` timer and
  reads the outbox counts.
- `openWindow` (`:205-223`): `labclient.Panel.open`. Through the window:
  - settings are written to the preferences;
  - the password goes to the vault;
  - roots are registered (`addStorageRoot`, plus a `.caraslabdb-root.json`
    marker on the share);
  - outbox records can be moved (retry, hold, release, send as me, discard);
  - subjects can be assigned (`SubjectAssignDialog`: `getSubjects`,
    `getProjects`, `getSpecies`, `addSubject`; `Sync.release` then calls
    `LabCapture.assignSubject`, which writes `<Name>_labdb.json`).
- `start`, `suspend` and `flush` (`:225-254`): `labclient.Sync`. These read
  and write the outbox and the hashing folder, and send.
- `connect` / `statusMessage` (`:256-273`): `labclient.DB`.
- `newId`, `timeText`, `noItems`, `toItems`, `snapshot`, `item`, `sha256`
  (`:277-408`): `labclient.Bundles` and `labclient.fileSha256`. These are
  pure functions, with a fallback in place already.

**LabCapture.m**:
- `enabled` and `settings` (`:52-61`): `Settings.load` and `Sync.enabled`,
  which read the preferences.
- Writes to the outbox. Each builds a bundle with `Bundles.event`, `files` or
  `disposition`, seals it, and calls `Outbox.put`, which writes
  `outbox/pending|held/<id>.json`:
  - `processing` (`:220-225`): an `analysis` event;
  - `failure` (`:288-292`): a failed `analysis` event;
  - `copiedSession` (`:345-365`): `recording` and `behavior` events (`After=`);
  - `curation` (`:603-615`): `analysis`;
  - `analysisRun` (`:810-820`): `analysis` with no dataset;
  - `transferred` (`:892-925`): `files` bundles with `moved` dispositions;
  - `cleanedUp` (`:973-993`): `files` bundles with `moved` / `deleted` dispositions.
- `locate` and `hashSmall` (`:1425-1440`): `Roots.locate` (which reads the
  root markers) and `Hasher.hashNow`.
- `startLarge` (`:1442-1453`): `Hasher.start`, which writes
  `hashing/<id>_<k>.job.json` and starts a PowerShell or `sha256sum` process.
- `outputLedger` (`:1317-1326`): `<DB.folder()>/analysis_outputs.json`.
- `:749`: `Roots.locate`. `:1080`: `Bundles.TimeFormat`.

**LabLocator.m**:
- Server reads through the backend object: `sessions`, `subjects`,
  `storageRoots` and `artifacts(PresentOnly)` (`:46-123`).
- `Roots.resolve` (`:79, 123, 226`).
- A cache in `<DB.folder()>/snapshot` (`:238-252`). `Bundles.TimeFormat` and
  `timeText` are used at `:212-252`.

**LabLocatorDialog.m:202-205**: `projects`.

**ManifestViewerApp.m**:
- Server reads through the backend: `eventRows`, `artifacts`,
  `dispositions`, `verifications` and `lineage` (`:181-257`).
- Reads of the local outbox: `Outbox.stateOf` and `note` (`:262-266`),
  `Outbox.list` and `read` (`:730-733`).

**Other callers**:
- `@EphysPipelineApp/refreshReviewDatasets.m:89`: `Sync.datasetText`, which
  reads outbox states.
- `CopySchedule.m:541`, `SessionPrecompute.m:325` and
  `@EphysPipeline/run.m:203`: `LabBridge.flush`.
- `@EphysPipeline/run.m:133` and `analysis/@EphysAnalysisRunner/run.m:176`:
  `LabBridge.suspend`.
- `analysis/EphysDatasetBrowser.m:2366-2370`: `openWindow` and `start`.
- `@EphysPipelineApp/buildMenus.m:64`, `buildUI.m:167`,
  `analysis/@EphysFigGenApp/buildMenus.m:38` and `buildUI.m:49`: the lamp
  and the window.
- Comments only: `@EphysDataset/setProcessing.m:12, 30`,
  `@DatasetOutputs/DatasetOutputs.m:56` and
  `@EphysPipelineApp/buildMenus.m:9`.

### Tests that use CarasLabDB's test doubles
| Suite | Uses | Replacement |
|---|---|---|
| `test_LabSync.m` (≈130 references) | `labclient.FakeBackend`, `Secrets.useFake`, `DB.useTemporary`, `DB.useBackend`, `Sync.useManual`, `SubjectAssignDialog`, `Panel` | the same scenarios against this repository's own fake (§8) |
| `test_LabCapture.m` (24) | `Secrets.useFake`, `DB.useTemporary`, `Outbox`, `Bundles`, `fileSha256` | the same assertions through the new module |
| `test_LabDB.m` (42) | tests the bridge to the package: version check, tool registration, untagged, preference hand-over, migration, lamp | replaced: most of these exist only to exercise the bridge. Each replacement will be listed |

`CHANGELOG.md` has 24 mentions. These are history and stay.

## 4. The interface module

A package, `pipeline/+labdb/`. Only what this repository uses goes in it.
It is written fresh, and no CarasLabDB file is copied.

| Class | Operations |
|---|---|
| `labdb.Server` | `open(settings, password)`, `close`, `isOpen`, `probe`. Reads: `storageRoots`, `sessions(filters)`, `subjects(filters)`, `projects`, `species`, `persons(Email)`, `currentPerson`, `events(EventId, ActiveOnly)`, `artifacts(filters)`, `dispositions(id)`, `latestDisposition(id)`, `verifications(id)`, `lineage(id, dir)`. Writes: `recordEvent(req)`, `addSession`, `addArtifact`, `addDisposition`, `addEventInput(skip)`, `addSubject`, `addStorageRoot`. A connection can be injected for tests |
| `labdb.Sql` | literal formatting, the same rules as §2; one transaction helper with the marker check |
| `labdb.Settings`, `labdb.Secret` | load, save and check the settings; the vault password |
| `labdb.Bundle` | `event`, `files`, `edges`, `disposition`, `item`, `seal`, `encode`, `decode`, `newId`, `timeText`, `snapshot`, `problems`, `toolOf` |
| `labdb.Outbox` | `put`, `read`, `update`, `list`, `counts`, `stateOf`, `note`, `move`; claim and heartbeat; stale-claim recovery |
| `labdb.Hasher` | `hashNow`, `start`, `work`, `limitBytes` |
| `labdb.Roots` | `locate`, `resolve`, `pathProblem`, the marker |
| `labdb.Connection` | the one connection per MATLAB: `connect(Force, MaxWait)` never throws; `status`, `lost`, the backoff |
| `labdb.Sender` | `tick`, `flush`, `start`, `stop`, `suspend`, `datasetText`, `subjectHolds`, `release`; the send rules of §2 |
| `labdb.Lamp`, `labdb.Window`, `labdb.SubjectDialog` | the UI this repository shows today |

`LabBridge` stays as the single door. Its methods keep their names and
signatures, so the callers outside it change only where they call
`labclient.*` directly. `useCarasLabDB.m` is removed.

Not carried over, because this repository never calls them:
- `SubjectCache` (subject status, tags and variables);
- `getSubjectCurrent`, `getVariables`, `getEntityTags`, `getVariableValues`;
- `Tags`;
- the tool-hook registry (see §6).

## 5. What the server receives, per operation

For every write, the new code sends the same statements, in the same order,
with the same literals, as the `CarasLabDB` method named.

| Operation | Today: `CarasLabDB.m` | Statements |
|---|---|---|
| `recordEvent` | `recordEvent.m`, `:2233-2434` | one transaction (§2), `MissingInputs="skip"` |
| `addSession` | `:713-742` | `INSERT INTO lab.session ... RETURNING session_id` (one transaction) |
| `addArtifact` | `addArtifact.m` (without `Supersedes`) | `INSERT INTO lab.artifact ... RETURNING artifact_id` |
| `addDisposition` | `:793-836` | `INSERT INTO lab.artifact_disposition ... RETURNING disposition_id` |
| `addEventInput` | `:749-773` (`IfExists="skip"`) | `INSERT ... ON CONFLICT (event_id, artifact_id) DO NOTHING RETURNING event_id` |
| `addSubject` | `:683-711` | `INSERT INTO lab.subject` |
| `addStorageRoot` | `:439-449` | `INSERT INTO lab.storage_root ... RETURNING root_id` |
| reads | `getSessions`, `getArtifacts`, `getEvents`, `getSubjects`, `getProjects`, `getSpecies`, `getPersons`, `getStorageRoots`, `getArtifactDispositions`, `getArtifactVerifications`, `artifactLineage`, `fn_current_person` | the same `SELECT`s from the same views, with the same filters |

### How "the same" is shown (before the old path is removed)
1. **Bundles.** For each capture path in §3 (`processing`, `failure`,
   `copiedSession`, `curation`, `analysisRun`, `transferred`, `cleanedUp`),
   one fixed input is built through the old `labclient.Bundles` and through
   `labdb.Bundle`. The test compares the encoded text byte for byte, the
   digest, and every field of the decoded record.
2. **SQL.** A recording connection (our own) is handed both to `CarasLabDB`
   (`Connection=`) and to `labdb.Server`. For each operation, with the same
   request, the test compares the statement lists text for text.
3. These outputs are saved as fixtures under `pipeline/testdata/labdb/`.
   They are generated by our code paths and are not CarasLabDB files. The
   permanent tests then compare the new code with the fixtures.
4. The comparison tests need a CarasLabDB checkout on the path. They run in
   one transitional commit, and are then removed together with the old path.

## 6. Records already in local folders

These locations are written today and are shared with every other toolbox on
the computer that uses `labclient` (EPsych):

| What | Where | Shared |
|---|---|---|
| outbox | `%LOCALAPPDATA%\caraslabdb\client\outbox\<state>\` (or `CARASLABDB_CLIENT_DIR`) | yes |
| hash jobs | `...\client\hashing\` | yes |
| settings | MATLAB preferences, group `CarasLabDBClient` | yes |
| password | the vault key in §2 | yes |
| root markers | `.caraslabdb-root.json` at each storage root | yes |
| output ledger | `...\client\analysis_outputs.json` | this repository only |
| locator cache | `...\client\snapshot\` | this repository only |
| session files | `<dataset>\<Name>_labdb.json` | this repository only |
| earlier outbox | `%LOCALAPPDATA%\ephys_analysis\labdb` (moved by `LabBridge.migrate`) | this repository only |

There are two pending-record problems:
- Records this repository wrote carry `dataset.tool = "ephys_analysis"`, or
  have no tool if they predate tagging. EPsych's `labclient` skips both kinds
  (`Sync.m:610-613`). Once this repository stops registering its hooks with
  `labclient`, nothing sends them unless the new sender does.
- Records with no dataset (`analysisRun`), and `files` / `edges` bundles, can
  be sent by any sender, so EPsych's `labclient` may send them.

The options are open question 1 (review message). My proposal, option A: keep the same
folders, preference group, vault key and file format, as a documented
contract. The new sender:
- claims with the same rename-and-heartbeat protocol, so it is safe beside
  EPsych's sender;
- sends only `event` records whose tool is `ephys_analysis` or untagged, and
  any `files` / `edges` record or record with no dataset;
- never rewrites, moves or resends a record outside that protocol.

A pending record then goes the way it would go today. This keeps
"one setup per computer". It also means the two clients must agree on the
format; that is a shared contract, not a code dependency.

## 7. When the server cannot be reached

The behavior must not get worse. It is kept as it is today:
- `connect` never throws.
- It runs a TCP probe first, with `MaxWait` applied.
- Failures back off 5, 10, 20 … up to 300 s.
- The sending timer runs every 15 s with BusyMode drop.
- Sending is suspended during pipeline and analysis runs.
- `flush` has a budget.
- Every record is written to the outbox before any sending is tried.
- Capture never fails a step; a failure there is only a warning.
- The lamp shows off, connected, offline or attention.
- The locator falls back to its last answer while offline.

The tests `anUnreachableServerCostsNoWait` and `nothingIsSentWhileSuspended`
carry over.

## 8. Tests without CarasLabDB's test doubles

- `pipeline/test_support/LabFakeConnection` scripts and records SQL text,
  `commit`, `rollback` and the `AutoCommit` state. `labdb.Server` tests
  assert the statements against the fixtures of §5.
- `LabFakeServer` is an in-memory stand-in for the subset of `labdb.Server`
  the sender uses. It follows the server-visible rules this repository's
  tests rely on:
  - `client_digest` idempotency and conflict;
  - missing inputs skipped;
  - foreign-key refusals for unknown subjects and roots;
  - superseded and retracted views;
  - the disposition policy.
  Switches: unreachable, refuse, fail-next.
- The test isolation stays: a temporary preference file, a fake vault and a
  temporary client folder. These are now this repository's own
  (`AppPrefs.useTemporary` extended).
- Production is never touched. There is no scratch PostgreSQL in this
  repository's CI. The schema is in CarasLabDB (`design_docs/schema.sql`),
  and fetching it would be a dependency. Tests against a real server are
  therefore not part of this work unless you provide a scratch server or a
  schema dump (open question 4).

## 9. What the server lacks, and other repositories

- **The server already offers everything this repository needs.** Idempotency
  is enforced only in the client (a check, then an insert, in one
  transaction). Two senders sending the same id at once would get a
  primary-key error for the second. That is unchanged from today and
  prevented by the claim protocol. A server function `lab.record_event` would
  close this; it is optional, and I have not proposed one.
- **The CarasLabDB `consumers` CI job** (`.github/workflows/tests.yml:365-383`,
  `tests/check_consumers.py`) clones this repository and checks its
  `labclient.` calls. After this change it will warn that this repository has
  no references. I report it and leave it.
- **CarasLabDB's CLAUDE.md** ("One setup per computer … Never reintroduce a
  toolbox-specific store") and its description of `+labclient` as the one
  client conflict with the new lab rule. I report it and leave it.
