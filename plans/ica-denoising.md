# Plan: ICA denoising as an optional setting for every read of the recording

Status: **implemented on 2026-12-07 (PR #66); not yet run in MATLAB by a person.** What was built
differs from this plan in the places listed under "As built" at the end. The adaptive weighted
CAR (`"wcar"`, `prepareWCAR`) it mentions was removed on 2026-12-08; what it says about it is
history.

## Context

The owner asked for a plan to include ICA denoising in `EphysPipelineApp` (2026-12-07), and
allowed any external toolbox except EEGLAB.

ICA denoising, as meant here: fit an unmixing matrix U (components x channels) and a mixing matrix
A (channels x components) to a sample of the recording, pick the components R that are artifact,
and subtract their share from every channel: X_clean = X - X * U_R' * A_R'. Once U, A and R are
fixed, this is one fixed channels x channels matrix applied sample by sample.

Published use on rodent recordings: Whitmore & Lin 2016, "Unmasking local activity within local
field potentials (LFPs) by removing distal electrical signals using independent component
analysis" (*NeuroImage* 132:79-92, doi:10.1016/j.neuroimage.2016.02.032; found through PubMed).
They identified components from the reference electrode and volume-conducted (movement, muscle)
noise by their distributed spatial pattern and their power spectra; these accounted for 23-77% of
the variance of unprocessed LFPs in awake rats. That paper is about LFP and EEG. I found no paper
that validates ICA component removal before spike sorting (one PubMed search, no result; not an
exhaustive search).

## Decisions made with the owner (2026-12-07)

| # | Question | Answer |
| --- | --- | --- |
| 1 | Which reads take it | **Every read**, like `Reference.Mode`: artifact detection, the noise level of the fill, the sorting `.bin`, spike detection, the derived signals, the viewers. |
| 2 | Where in the order | **First, on the recording as stored**, before the local and the common reference. The model does not depend on the reference settings, and a signal derived without the reference (the LFP, by default) can still take it. |
| 3 | A step or a setting | **A setting, not a step**: a config section `ICA` beside `Reference`, the model fitted once per recording and kept, as the weighted CAR's state is (`prepareWCAR`). The step count stays 8. |
| 4 | Who picks the components | **Per dataset, kept in the manifest; reviewed by hand by default** (`ICA.Selection` `"manual"`): a run stops on a dataset whose components were not reviewed. `"auto"` applies the suggestion rules to datasets never reviewed. |
| 5 | Derived signals | **A tick per signal type**: `Signals.LFP_ICA`, `MUA_ICA`, `SPIKE_ICA`, as `Signals.<TYPE>_Reference`. (The recommendation was one switch.) |
| 6 | Algorithm | **Picard as the default, `rica` selectable** (`ICA.Method`). Picard: Ablin, Cardoso & Gramfort 2018, *IEEE Trans. Signal Process.*; maximum-likelihood ICA, the Infomax objective; MATLAB code in the `matlab_octave` folder of github.com/pierreablin/picard; package listings give BSD-3-Clause; not bundled, on the path as neuroGLM and stimgen are. `rica`: Statistics and Machine Learning Toolbox, nothing external. EEGLAB is excluded by the owner, and with it FieldTrip's `runica` and `binica`, which are EEGLAB's code. |
| 7 | One model or one per band | **One model**, fitted on the high-passed broadband signal, applied to the broadband read. |

Not asked, and set here: the three `Signals.<TYPE>_ICA` ticks default to on. Say so if the LFP,
or MUA and SPIKE, should default to off.

## Feasibility findings

- **It fits the read path, more simply than the weighted CAR did.** The fitted projection is
  memoryless, as CAR and CMR are (`applyReference.m`), so it does not depend on how the recording
  is cut into chunks, the order they are read in or the worker that reads them. No state
  checkpoints are needed. Only the fit is a pass over (a sample of) the recording.
- **Where the reads are.** `EphysDataset.readChunkUV` / `readWindowUV` (`EphysDataset.m:630`,
  `:664`) serve `toBin`, `artifactIntervals`, `analyzeArtifacts`, `noiseLevels`, `detectSpikes`,
  `EphysTraceSource` and the app's artifact and spike previews. `deriveSignals` reads the whole
  recording with `readData` and conditions it itself (line noise at `deriveSignals.m:542`, then
  the reference). `prepareWCAR` and `wcarRows` read the raw rows on their own
  (`prepareWCAR.m:314`).
- **The weighted CAR must follow.** With ICA first, the plain CAR that `"wcar"` weighs is taken
  over the ICA-cleaned channels: `prepareWCAR` and `wcarRows` apply the projection to the rows
  they read, and the state's key gains the projection's hash.
- **Per-dataset state already has a pattern.** `ReferenceExclude` / `ReferenceExcludeSource`
  (`""`, `"suggested"`, `"manual"`; manifest `reference_exclude`, `EphysDataset.m:1112`, `:1294`)
  is the model for the removed components and where they came from.
- **Stale outputs.** `EphysPipeline.configHash` hashes what decides a step's output
  (`referencePart`); an ICA part joins it. Dropped while ICA is off, as `Local` is, so existing
  outputs do not turn stale.
- **Limits, to be documented.**
  - Rank: removing r components takes r dimensions out of the kept channels. CAR already takes
    one. The effect on Kilosort4's whitening is not known and is tested on the synthetic project
    before anything is recommended.
  - The model is fitted on the high-passed sample and applied to the broadband read. A removed
    component's spatial filter also takes its share of slow drift and channel offsets, which it
    spreads over the channels of its mixing column. CAR does the same with the mean.
  - A removed component with a broad mixing column also removes its share of every spike, as a
    reference does.
  - `rica` is a feature-learning estimator (reconstruction cost plus a sparsity penalty), not a
    classic ICA estimator; whether it separates sources well enough is checked in the tests
    before it is offered.
- **Not verified yet.** `picard.m`'s signature and options, and its LICENSE file (read both
  before coding). `rica`'s options were checked against MathWorks' documentation pages only
  (`TransformWeights`, `InitialTransformWeights`, `ContrastFcn`; introduced in R2017a), not run.
  MATLAB is not installed in the cloud container this plan was written in.

## Implementation

### 1. Core: `pipeline/icaFit.m`, `icaProjection.m`, `icaSuggest.m` (new, public so tests call them directly)

- `model = icaFit(X, Fs=..., Method=..., NumComponents=NaN, Exclude=..., SegmentSamples=...)`: X is the fit sample
  [nSamples x nGood], already high-passed.
  1. Center; whiten with `pca` (Statistics and Machine Learning Toolbox). `NumComponents` NaN =
     the numerical rank, so a null direction is dropped and reported, never inverted.
  2. Rotate the whitened sample: `picard` or `rica` (`ContrastFcn`, `IterationLimit`,
     `InitialTransformWeights` = identity), from a fixed start so a refit of the same sample
     gives the same model. A fit that does not converge is an error, not a warning.
  3. U = rotation * whitening; A = `pinv(U)`. Components ordered by the variance they explain;
     sign such that the largest mixing weight is positive.
  4. Measures per component, for the table and the suggestion: share of variance; spatial
     breadth (the participation ratio of the mixing column, 1 = equal on every channel);
     `kurtosis`; line ratio (`pwelch` power at the line frequency and its harmonics over the
     neighboring bins); correlation with the sample's common average; share of the component's
     variance inside the dataset's manual artifact periods.
- `P = icaProjection(model, remove)`: the [nGood x nGood] matrix I - U_R' * A_R'.
- `remove = icaSuggest(model, rules)`: the components whose measures pass the config's
  thresholds. The default thresholds are starting values to be tuned on the owner's data; the
  tests check the rules on synthetic mixtures only.

### 2. `EphysDataset`

- Properties: `ICARemove` (component numbers), `ICARemoveSource` (`""`, `"suggested"`,
  `"manual"`), `ICAModelKey` (the model the choice was made on), `ICAState` (the model in
  memory). Manifest: `ica: {remove, source, model}`; `applyManifest`, `manifestStruct` and
  `editableState` follow.
- `ArtifactConfig` gains `ICA` (the options below), set by `EphysPipelineConfig.artifactConfig`.
- `prepareICA(Refresh=, ProgressFcn=)` (new, modeled on `prepareWCAR`):
  - The channels fitted: all but `ExcludeChannels` and the bad channels in force
    (`excludedChannels`). The others pass through unchanged.
  - The fit sample: segments of `FitSegmentSec` spread evenly over the recording
    (`readWindowUV`, as stored), each high-passed at `FitHighpassHz` with
    `EphysDataset.filterContinuous` and its edges trimmed, the manual artifact periods left out,
    enough of them for `FitSamples` rows (at least 30 x channels^2). The segments stay
    contiguous, so the components' spectra are taken within them. Needs random access, as the
    weighted CAR does.
  - Kept as `<outputFolder>/<Name>_ica.mat` with a fingerprint (reader, files and their modified
    times, sample count, rate, channels fitted, the fit options, the method and its version).
    A refit whose key differs from `ICAModelKey` voids the choice: `ICARemoveSource` goes back
    to `""`.
  - With `Selection` `"auto"` and no choice made, `icaSuggest` fills `ICARemove`
    (`"suggested"`) and writes the manifest, as `prepareReference` does for `ReferenceExclude`.
- `applyICA(X)` (new): `X(:, good) = X(:, good) * P'`. `readChunkUV` and `readWindowUV` call it
  before `applyReference`, under a new option `Denoise` whose default is the value of
  `Reference`. The callers that pass `Reference=false` (the common-mode detector in
  `artifactChunk` / `artifactBaseline`, `measureArtifactSelection`, `EphysTraceSource` "none")
  therefore keep getting the recording as stored.
- `prepareWCAR`, `wcarRows`: apply the projection to the rows they read; the state key includes
  the projection's hash.
- Entry points call `prepareICA()` beside `prepareReference()` / `prepareWCAR()`: `toBin`,
  `artifactIntervals`, `analyzeArtifacts`, `noiseLevels`, `detectSpikes`.
- `deriveSignals`, new option `icaSignals` (the types ticked; `signalOptions` fills it from
  `Signals.<TYPE>_ICA`):
  - Every channel is read when a ticked signal is derived (as with a reference).
  - Before the kept channels are picked, the removed components' time courses
    S_R = X(:, good) * U_R' are taken over every fitted channel ([nSamples x r], small). A kept
    column is then cleaned with X(:, j) - S_R * A_R(j, :)', and the reference trace of a signal
    that takes both is taken over the cleaned channels (for CAR, R - S_R * mean(A_R(ref, :))';
    for CMR the median of the cleaned channels, block by block; the weighted CAR's automatic Q
    likewise).
  - The passes (`deriveSignals.m:451`, two today: as recorded, then referenced in place) become
    up to four states: ICA or not, reference or not. Three are reached in place, in the order
    as recorded, then ICA, then ICA with the reference. The fourth, a signal that takes the
    reference but not ICA while another signal takes ICA, needs the recording as stored again:
    it is read a second time rather than rebuilt by adding the removed part back, which would
    not be exact in single precision. The progress says so; `checkMemory` counts S_R and the
    passes.
  - The line-noise removal stays where it is, before every pass. The model was fitted on the
    recording with its line noise; this is documented.
  - `info.ica` records the method, the fit options, the model key, the components removed, their
    U_R and A_R (so the projection can be rebuilt from the file alone) and each channel's share
    of variance removed; `info.<TYPE>.ica` says whether the signal took it.
- `spikesToMat`, `toBin` / the sort record, `recordDetection` (the artifact cache's settings) and
  `referenceInfo` record the same `ica` struct, so a cached interval list or a `.bin` made with
  another projection is not reused.
- `icaProblems()` (new, as `localReferenceProblems`): what a run would stop on (not fitted and
  no random access; `Selection` `"manual"` and no reviewed choice; the choice belongs to another
  model).
- Classdef declarations in `EphysDataset.m` for the new methods.

### 3. Config (`pipeline/@EphysPipelineConfig`)

- `defaults.m`, new section `ICA`: `Enabled` false, `Method` `"picard"`, `NumComponents` NaN,
  `FitHighpassHz` 1, `FitSegmentSec` 2, `FitSamples` 2^20 (at least 30 x channels^2; a
  starting value), `Selection` `"manual"`, the suggestion rules `Suggest_*`
  (thresholds for breadth with common-average correlation, line ratio, kurtosis, artifact
  share; each NaN = rule off), `LineHz` 60. `Signals.LFP_ICA`, `MUA_ICA`, `SPIKE_ICA`, each true
  (decision 5): which derived signals take it while `ICA.Enabled` is on.
- `validate.m`: member values; ranges; `Method` `"picard"` without `picard` on the path, or
  `"rica"` without the toolbox, is an error that names what to install; a warning for `"auto"`
  with every rule off; a warning for `ICA.Enabled` with a Signals step that ticks no signal for
  it (the other reads still take it).
- `artifactConfig(a, r)` takes the section as a third, optional argument; `signalOptions.m`
  maps the three ticks to `icaSignals`. Older configs get the section from `normalizeSection`.

### 4. `EphysPipeline`

- `configHash`: `icaPart(c, d)` (the section less `Enabled`, with the dataset's `ICARemove` and
  model key) in `"signals"`, `"spikes"` and `"sorting"`, dropped while ICA is off.
- `prepareICAFor(d, report, span)` beside `prepareWCARFor` (`EphysPipeline.m:1048`): the fit's
  progress is reported under the step that first reads the dataset (artifacts, sorting, spikes).
- `plan` and `checkRun`: `icaProblems` rows block the steps that read the recording.
- `EphysPipelineScript`: the `artifactConfig` and `stepOptions` literals
  (`EphysPipelineScript.m:145`, `:151`) carry the section; the standalone script calls
  `prepareICA`.

### 5. App (`pipeline/@EphysPipelineApp`)

- Artifacts tab, a third panel between the two that are there (*Bad channels, before every
  step* and *Common reference, for every step*): **ICA denoising, before every step**.
  **Enable**, Method, Components (automatic or a number), Fit high-pass, Selection, a line with
  the active dataset's state (components, removed, by hand or suggested, or what a run would
  stop on, in red), and **ICA components...**. `gatherICASection` / `applyICASection`,
  `refreshICAPanel`, as the reference panel's.
- `pipeline/ICAComponentsDialog.m` (new, modeled on `LocalReferenceDialog` and `AppDialog`): the
  components table (Remove tick, the measures, Suggested), sortable (`TableSort`); the selected
  component's mixing weights on the probe (`ProbePicker`, `channelLayout`), a stretch of its
  time course and its spectrum; a stretch of the recording before and after the ticked choice;
  **Fit again**, **Suggest**, **Save** (writes the manifest), **Cancel**. The fit runs under a
  dialog (`prepareICAInDialog`, as `prepareWCARInDialog`).
- Signals tab: an **ICA** tick beside each signal's **Reference** tick (`buildSignalsTab`,
  `gatherConvertConfig` / `applyConvertConfig`), on while `ICA.Enabled` is; the order line at
  the bottom of the tab names ICA first.
- **Apply to ticked datasets** is not offered: components are numbered per fit and do not carry
  from one recording to another.
- Visualize *As the pipeline*, the artifact viewer and the spike preview show the denoised
  signal through the read path; `EphysTraceSource`'s cache key (`:154`) gains the projection's
  hash.
- Tab state: the Artifacts tab turns amber or red for `ICA` issues, as for `Reference`.
  Diagram: the recording box names ICA as it names the reference; *Every parameter* lists the
  section (`PipelineDiagram`).
- Clean up: `<Name>_ica.mat` is a record of what was removed, not a disposable cache; it is
  listed with the manifest, not with a step's outputs.

### 6. Documentation (same commits as the code)

- `EphysDataset.md`: a section "ICA denoising" (the model, the fit sample, the measures and
  rules, the order of operations, the limits above, the citations) and the method rows.
- `EphysPipeline.md`: the `ICA` section, validation, plan rows, the hash.
- `EphysPipelineApp.md`: the panel, the window, *In a run*; `pipeline-app-guide.md`: a short
  "Remove shared noise with ICA" task in plain words.
- `file-formats.md`: `<Name>_ica.mat`, the manifest's `ica`, `info.ica`.
- `intan2matlab.md` if the option is passed through; `README.md` Dependencies (`pca`,
  `kurtosis`, `rica`: Statistics and Machine Learning; `pwelch`: Signal Processing; Picard under
  optional toolboxes); `THIRD_PARTY_NOTICES.md` only if Picard is bundled; `CHANGELOG.md`.
- Wiki, when the owner asks: `gen_pages.py`, `gen_api.py` (a group for the new public
  functions), a screenshot of the panel and the window, `app-artifacts-tab.png` retaken.

### 7. Tests

New suites (function style, `check()`, as `test_WeightedCAR.m`): `pipeline/test_ICADenoise.m`
(the core), `test_ICADataset.m` (the read path and the state) and `test_ICADeriveSignals.m`.
Between them:
1. Recovery: known sources through a known mixing matrix; each method's Amari index below a
   bound, and a refit gives the same model bit for bit.
2. Projection: removing component k zeroes source k's share (to the estimate's accuracy) and
   leaves a recording made without it unchanged to 1e-9 of its scale; removing none is the
   identity; rank-reduced input.
3. Chunk independence: `readChunkUV` over any chunking equals one `readWindowUV` of the whole
   recording exactly; excluded and bad channels pass through unchanged.
4. Order: ICA then CAR / CMR / `"wcar"` equals the reference applied to the projected
   recording; `Reference=false` returns the recording as stored.
5. `deriveSignals`, `toBin`, `detectSpikes`, `artifactIntervals` on a universal-binary fixture
   (the `writeRecording` pattern of `test_CommonReference`): each equals the same call on a
   recording projected beforehand; `info.ica` rebuilds the projection. `deriveSignals` for each
   of the 16 combinations of ICA and reference ticks over LFP and SPIKE (CAR, CMR, `"wcar"`
   and the local reference among them), the second-read case included, and with
   `keepAmpChannels`.
6. State: cache reuse and refit by fingerprint; a refit voids the choice; manifest round trip;
   `"manual"` blocks an unreviewed dataset, `"auto"` suggests.
7. Suggestion rules on a synthetic mixture with a common-mode artifact, a line component and a
   localized source: the first two suggested, the third not.
8. Config: defaults, validate messages, the hash changes with the choice and not while ICA is
   off, the dry-run text. Benchmark (informational): fit seconds by channel count.

Existing suites extended: `test_EphysPipelineApp` (the panel's gather / apply, the tab state),
a dialog suite `test_ICAComponentsDialog` (as `test_LocalReferenceDialog`),
`test_EphysPipelineScript`, `test_ClassdefDeclarations`.

## Order of work

1. A numpy prototype of the projection, the chunk independence and the order with the
   references (as for the weighted CAR), and a reading of `picard.m`.
2. Core, `EphysDataset`, config, pipeline, script, their documentation and tests: usable from a
   script, with the choice set by `ds.ICARemove`.
3. The app panel, the components window, the diagram, the guide.
4. With the owner: the suggestion thresholds on real recordings, and a sort of one recording
   with and without ICA before it is recommended ahead of Kilosort4.

## Verification

- Suites named by `python .github/scripts/select_suites.py --worktree --sections --why --expect`
  once the change is finished, run through `tools\Run-Tests.ps1 -Select`. Expected:
  `test_ICADenoise`, `test_ICADataset`, `test_ICADeriveSignals`, `test_ICAComponentsDialog`, `test_CommonReference`, `test_WeightedCAR`,
  `test_DeriveSignals`, `test_EphysDataset`, `test_EphysPipelineConfig`, `test_EphysPipeline`,
  `test_EphysPipelineScript`, `test_PipelineScriptSave`, `test_ClassdefDeclarations`,
  `test_EphysTraceViewer`, `test_Provenance`, and the sections of `test_EphysPipelineApp` that
  build the Artifacts tab. The whole suite is not run.
- The tests show that the code does what it says on synthetic data. They do not show that ICA
  improves the owner's recordings; step 4 of the order of work is where that is looked at.

## As built (2026-12-07)

Written by subagents against one interface spec, reviewed by independent agents, and checked by
CI; MATLAB was not available where the code was written. Where the code differs from the plan
above:

- **Chunk independence.** `X * P'` done in chunks is not bit-identical to the whole (BLAS). The
  reads apply the projection with separate element-wise operations instead (`applyICA`), whose
  result for a row does not depend on the chunking; `icaProjection` returns P for inspection.
- **The model key** is a hash of the fit's inputs and of the unmixing matrix itself. A refit
  keeps the key, and the choice made on it, only when it reproduces the model. The fingerprint
  of the inputs alone decides whether `<Name>_ica.mat` is reused without a fit.
- **A choice made by hand is never replaced by a suggestion.** Under `"auto"`, a hand-made
  choice voided by a refit leaves the dataset waiting: nothing is removed and the writers
  refuse until a person reviews it.
- **Unreviewed datasets.** The writers (`toBin`, `detectSpikes`, `artifactIntervals`,
  `deriveSignals`) refuse before and after the fit; plain reads return the recording without
  ICA, and the app's views say so.
- **The hash** holds the fit options, the model key and the removed components, not the
  suggestion rules, `Selection` or `LineHz`. It holds them whenever ICA is on, so outputs made
  before ICA was turned on read as stale.
- **`rica`** needed two steps of this repository's own to separate sub-Gaussian sources (a
  refit with the sign of each feature, then the nearest orthonormal rotation).
- **Picard** is run in its orthogonal mode (Picard-O) on data whitened here; it returns no
  convergence flag, so `icaFit` recomputes its stopping quantity.
- **No `Seed`**: both methods start from the identity. **`FitSegmentSec`** (2 s) replaces
  `FitWindowSec`.
- **The plan row does not note a second read** of the recording; the progress text does.
- **The components window** is `ICAComponentsDialog`; **Fit again** replaces the model at once.
- **CI** clones Picard at a pinned commit beside the repository.
- **Not done:** the suggestion thresholds were checked on synthetic mixtures only; no sort was
  compared with and without ICA; the wiki and its two screenshots (`app-ica-panel.png`,
  `app-ica-components.png`) wait for the owner's request.

