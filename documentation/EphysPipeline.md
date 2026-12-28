# EphysPipelineConfig, EphysPipeline, EphysPipelineScript

Three classes make a preprocessing run reproducible outside the GUI:

| Class | Kind | Role |
| --- | --- | --- |
| [`EphysPipelineConfig`](../pipeline/@EphysPipelineConfig/EphysPipelineConfig.m) | value | every setting of every step, which steps are enabled, the project root / output root and the dataset selection; round-trips through JSON exactly |
| [`EphysPipeline`](../pipeline/@EphysPipeline/EphysPipeline.m) | handle | runs a config over an [`EphysProject`](EphysProject.md): plan, validate, run, cancel, progress, results |
| [`EphysPipelineScript`](../pipeline/@EphysPipelineScript/EphysPipelineScript.m) | static | writes MATLAB scripts that reproduce a config's run, with or without the two classes above |

The GUI ([`EphysPipelineApp`](EphysPipelineApp.md)) edits one config
and runs it through the same `EphysPipeline`, so a run from the app, from a
saved config, or from a generated script does the same thing.

Per-dataset state (probe, channel exclusions, manual artifact periods, the
sorted-output folder, the Epsych2 session) is **not** in the config. It lives in
each dataset's manifest ([file-formats.md](file-formats.md#dataset-manifest))
and is restored by `EphysProject.refresh()` before a run.

```matlab
cfg = EphysPipelineConfig();
cfg.Name = "LFP + spikes";
cfg.Project.Root = "D:\EPHYS\subj1";
cfg.Project.OutputRoot = "D:\EPHYS\subj1_out";
cfg.Signals.Enabled = true;                  % LFP .mat per dataset
cfg.Spikes.Enabled = true;                   % threshold-detected spikes
cfg.Export.Enabled = true;  cfg.Export.Formats = "nwb";   % an NWB 2 file (needs Python)
cfg = cfg.save("D:\EPHYS\subj1\pipeline.json");

pipe = EphysPipeline(cfg);                   % scans Root, restores manifests
disp(pipe.plan())                            % what would run; writes nothing
R = pipe.run();                              % every enabled step, in order
```

---

## EphysPipelineConfig

### Sections

One struct property per section. Assigning a section normalizes it: missing
fields take their defaults, values are coerced to the type and shape of the
default (`"Inf"` → `Inf`, a one-element list read from JSON → string array),
and unknown fields are dropped with a warning. `EphysPipelineConfig.defaults(section)`
returns the defaults and is the single source of truth for field names.

| Section | Step | Holds |
| --- | --- | --- |
| `Project` | – | `Root`, `Recursive` (`true`: search every sub-folder of `Root` for recordings; `false`: only `Root` and the folders directly in it), `OutputRoot` (`""` = outputs next to each recording), `Selection` (`"all"` or `"list"`), `Datasets` (root-relative keys, see [Dataset keys](#dataset-keys)), `NamePattern` (`"{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"`, see [Dataset name tokens](#dataset-name-tokens); also labels sorted units, see [Unit labels](#unit-labels)), `TokenColumns` (list text, `"SubjectID"`: tokens shown as app table columns), `SaveScript` (`true`: each run saves its standalone script as `<Root>/pipeline_<name>.m`, see [Run](#run)), `AutoTag` (`false`) with `NewDatasetTags` (list, none): a refresh gives these tags to each dataset found for the first time, one with no manifest yet ([Tags for new datasets](EphysPipelineApp.md#tags-for-new-datasets)), `Filters` (the app's Project table filters, [saved with the config](EphysPipelineApp.md#saved-filters): `Tokens` (name token → filter text), `Tags`, `TagMode` (`"any"` or `"all"`), `ExcludeTags`, `Search`, `Status` (the ticked states); no step reads them) |
| `Acquisition` | – | reader options, see [Acquisition](#acquisition): `OpenEphys.Recordings` (`"concatenate"`), `OpenEphys.RecordNode` (`""`), `OpenEphys.Stream` (`""`), `OpenEphys.EventStream` (`""`), `TDT.Stream` (`""`), `TDT.GainToMicrovolts` (`NaN`) |
| `Parallel` | – | `Enabled` (run the chunks of the artifacts and spike-detection steps on a process pool, and, with background sorting dataset by dataset, write each sorting `.bin` on it), `MaxWorkers` (`NaN` = automatic; always capped by free memory); see [Parallel execution](#parallel-execution) |
| `Probe` | `probe` (always runs) | `DefaultProbeFile` (used for datasets without a probe of their own: for sorting, to place the derived signals' bad channels, and for the app's Artifacts lanes), `WriteDefaultToManifest` (`true`: also assign it to them and save it to their manifests), `AutoAssign` with `RuleSubjects` / `RuleProbes` (probe rules: the first subject pattern matching a dataset's `SubjectID` gives it that probe file; with `AutoAssign` the probe check assigns it and saves it to the manifest, before the default is used) |
| `Reference` | – | the common reference, a setting for every step that reads the recording: `Mode` (`"none"`, `"car"` or `"cmr"`: subtracted once from each read of the recording, at its place in `Denoise.Order` (last, by default): artifact detection, the noise level of the artifact fill, the sorting `.bin` (Kilosort4's own `do_CAR`, or a SpikeInterface sorter's own common reference, is then off), spike detection, the derived signals of `Signals.<TYPE>_Reference` and the app's Visualize *As the pipeline*), `BadLow`, `BadHigh` (0.3 and 2: the noise band, as a multiple of the median, outside which a channel is suggested to stay out of the reference). Carried onto every dataset's `ArtifactConfig` as `Reference`, `ReferenceBadLow` and `ReferenceBadHigh` (`artifactConfig(A, R, ...)`). `Local` (`false`: subtract each dataset's [local reference](EphysDataset.md#local-reference-a-channel-per-shank-or-probe), its `LocalReferenceMap`, before `Mode`; carried as `ArtifactConfig.LocalReference`), `LocalAutoAssign` (`false`: a dataset without a local reference of its own takes its probe's default, see [A probe's default local reference](#a-probes-default-local-reference)), `LocalDefaultProbes` / `LocalDefaultMaps` (one entry each per probe: the probe file, matched by its name, and its default map as one line, `"17: 1-16; 40: 33-48"`, on the probe's channels) |
| `ICA` | – | ICA denoising ([the method](EphysDataset.md#ica-denoising)), a setting for every step that reads the recording: each read of the recording has the components chosen for the dataset subtracted from every channel it was fitted on, at its place in `Denoise.Order` (by default after the line noise and before the local and the common reference; the model is fitted on the recording as the steps before it leave it, see [The order of the denoising steps](EphysDataset.md#the-order-of-the-denoising-steps)) (artifact detection, the noise level of the artifact fill, the sorting `.bin`, spike detection, the derived signals of `Signals.<TYPE>_ICA` and the app's Visualize *As the pipeline*; Kilosort4's own `do_CAR` depends on the `Reference` alone, as without ICA). `Enabled` (`false`: no components are taken out), `Method` (`"picard"`: Picard, bundled in `toolboxes/picard_matlab`, where `usePicard` finds it; a copy on the MATLAB path, or one the environment variable `PICARD_DIR` names, is used instead; `"rica"`: MATLAB's `rica`, in the Statistics and Machine Learning Toolbox), `Groups` (`"all"`: one model of every channel; `"shank"`: a model per shank of the dataset's probe, its own or else `probeFor`'s rule or default (its `kcoords`), so a component is made from and taken out of one shank only; the channels off the probe are fitted together, and without a probe, or with one shank, every channel is; another choice fits another model, see [The fit](EphysDataset.md#the-fit)), `NumComponents` (`NaN`: the rank of the fit sample, one component per fitted channel when it is full rank; else a whole number of 1 or more), `FitHighpassHz` (1, 0 or more: a zero-phase high-pass of the fit sample only, 0 = none; the data themselves are not filtered), `FitLowpassHz` (0, 0 or more: a zero-phase low-pass of the fit sample only, 0 = none; with `FitHighpassHz`, a band-pass between the two, so it must be above it; below the Nyquist frequency, or the fit stops with `EphysDataset:prepareICA:FilterAboveNyquist`; the components' measures are taken on the filtered sample, so a low-pass at 300 Hz or below leaves no component looking like a neuron; another value fits another model), `FitSegmentSec` (2, > 0: the length of each segment of the fit sample, in seconds), `FitSamples` (2^20: the rows wanted in the fit sample; at least 30 × channels² are used), `Tolerance` (`NaN`: the method's own convergence threshold, 1e-7 for Picard and 1e-6 for RICA; else > 0: a larger value stops the fit sooner, for a fit that ends with *did not converge*), `MaxIterations` (`NaN`: the method's own iteration limit, 500 for Picard and 1000 for each of RICA's fits; else a whole number of 1 or more: the most iterations the fit may take before it ends with *did not converge*; a fit stops where it converges, so changing it keeps the models already fitted), `KeepUnconverged` (`false`: a fit that did not converge is an error and nothing is kept; `true`: its components are kept as the fit left them, with a warning, for review as any others; they may not be fully separated. Such a model is fitted again when `MaxIterations` changes or this goes off), `Device` (`"cpu"`; `"gpu"`: Picard's fit runs on an NVIDIA GPU through the Parallel Computing Toolbox, many times faster, see [On the GPU](EphysDataset.md#on-the-gpu); RICA always fits on the CPU; where MATLAB finds no GPU it can use, the fit runs on the CPU with a warning; changing it keeps the models already fitted), `TaperUm` (0: no taper, each removed component is taken out of every channel as fitted; else, in µm, each is taken out in full at its peak site and less with distance from it, a Gaussian of this width on the dataset's probe; it applies to every removed component, so a broad one is left partly in place far from its peak; changing it keeps the model and the components chosen, see the [distance taper](EphysDataset.md#ica-denoising)), `Selection` (`"manual"`: a dataset's components are picked by hand, and a run stops on a dataset that was never reviewed; `"auto"`: a dataset never reviewed takes the components the suggestion rules pick, and a choice made by hand is kept), `LineHz` (60, > 0: the mains frequency of the line-noise measure), and the suggestion rules, each off while `NaN`: `Suggest_Breadth` (0.8, in (0, 1]) with `Suggest_CarCorr` (0.8, in [0, 1]) (one rule, which needs both: a component spread over this share of the channels that also follows their average), `Suggest_LineRatio` (10, > 0: mains pickup), `Suggest_Kurtosis` (`NaN`, a finite number: spiky components) and `Suggest_ArtifactRatio` (`NaN`, > 0: components that live in the manual artifact periods). Carried onto every dataset's `ArtifactConfig` as `ICA` (`artifactConfig(A, R, I)`; the third argument is optional, and without it the dataset's ICA stays off). The config holds the settings only: which components a dataset removes (`ICARemove`) and the model they were chosen on are the dataset's own, in its manifest, and the fitted model is kept in `<Name>_ica.mat` (see [ICA denoising](#ica-denoising)) |
| `LineNoise` | – | mains interference, a setting for every step that reads the recording: removed from each read of the recording with [`removeLineNoise`](EphysDataset.md#line-noise-removelinenoise), at its place in `Denoise.Order` (first, by default: before ICA and the reference, so from every signal and from the reference itself; artifact detection, the noise level of the artifact fill, the sorting `.bin`, spike detection, every derived signal and the app's Visualize *As the pipeline*). A read takes `removeLineNoise`'s settling time beyond each end (`EphysDataset.lineNoiseMargin`), so a window of the recording reads what one run over the whole recording gives. `Enabled` (`false`), `Hz` (`60`; `50` in Europe), `Harmonics` (`1:3`: the multiples of `Hz` removed, 1 being `Hz` itself), and `removeLineNoise`'s `WindowSec` (`2`), `MaxDeviationHz` (`0.25`), `Tracking` (`"window"`; `"global"`: one frequency for all that is read at once, so a step that reads in chunks finds one per chunk, a warning in `validate`; `"fixed"`: `Hz` exactly), `SmoothWindows` (`5`, odd), `PerChannel` (`false`), `Gate` (`"soft"`, `"hard"`, `"none"`) and `MinSNR` (`6` dB). The artifact periods are left out of its fits. Carried onto every dataset's `ArtifactConfig` as `LineNoise` (`artifactConfig(A, R, I, L)`). `validate` checks the fields while it is on. A derived signal's extract reports it in `info.lineNoise`. While it comes before ICA, turning it on or changing its settings fits the ICA models again |
| `Denoise` | – | `Order` (`["LineNoise" "ICA" "Reference" "Detection"]`): the order every read of the recording takes the line noise, ICA and the reference (local, then common) in, and where the automatic artifact detection reads among them (`"Detection"`: it takes the steps before it, and an ICA placed after it leaves the detected periods out of its fit); each of the four once, or the three denoising steps alone, which put `"Detection"` last ([The order of the denoising steps](EphysDataset.md#the-order-of-the-denoising-steps), [Where the automatic detection reads](EphysDataset.md#where-the-automatic-detection-reads)). A step that is off is skipped, so only the order of the steps that are on counts. Carried onto every dataset's `ArtifactConfig` as `DenoiseOrder` (`artifactConfig(A, R, I, L, D)`). An ICA model is fitted on the recording as the steps before ICA leave it, so moving a step before or after ICA fits the models again. A derived signal made in another order than the default says so in `info.denoiseOrder`; one made in the default order has no such field. With the reference before ICA, a signal ticked for ICA (`Signals.<TYPE>_ICA`) takes the reference too, ticked for it or not, because the model is fitted on referenced data: the signals hash counts it as referenced, and `validate` warns about it. `validate` refuses an order that is not the four, or the three denoising steps, each once |
| `Behavior` | `behavior` | `Enabled`, `Search` (`true`; `false`: no search or matching, only the sessions already associated), `SearchDirs`, `Match` (`"prefix"`, `"time"`, `"prefix-then-time"`), `MaxStartOffsetMin` (30), `Overwrite`, `WriteFile` (`true`: write `<Name>_behavior.mat` for every associated dataset), `PairTrials` (`true`), `AutoApprove` (`false`: approve a pairing whose trial and interval counts match without cuts), `TrialLine` (`"InTrial"`), `DerivedEvents` (none: new lines from a line's intervals in the trials that meet conditions, see [Derived events](#derived-events)) |
| `Artifacts` | `artifacts` | `Enabled` (automatic detection; manual periods always apply), `ExcludeBadChannels` (`false`: find the [bad channels](EphysDataset.md#bad-channels), a noise floor outside `Reference.BadLow` / `BadHigh`, of a dataset whose list was never set; carried onto the datasets' `ArtifactConfig`. A dataset's bad channels are left out of every step either way, the Signals step and so the exports included), `Method`, `Threshold`, `RmsWindowMs`, `MergeGapMs`, `MinChannels`, `PadMs`, `Filter`, `FilterType`, `FilterCutoff` (a scalar, or `[lo hi]` for a band-pass), `FilterOrder`, `CommonModeUnreferenced` (`true`: under a common or a local reference the automatic detection also flags the samples where the unreferenced recording's mean across the channels that take part exceeds `CommonModeThreshold`, and combines the two, since the reference removes a broad artifact only from the signals that take it), `CommonModeThreshold` (`1500` µV; must be positive; both are part of the artifact cache's fingerprint, so a changed value detects again), `Fill` (`"noise"` or `"zero"`: what replaces the artifact samples), `NoiseBandHz`, `NoiseSeed`, `ApplyToSorting`, `ApplyToSpikes`, `ApplyToSignals` (whether the automatic detections reach those steps; manual periods always do), `CacheIntervals` |
| `Sorting` | `sorting` | `Enabled`, `Sorter` (`"kilosort4"`, the default: Kilosort4 with the `KS4` settings below; or the name of a SpikeInterface sorter such as `"spykingcircus2"` or `"tridesclous2"`, run with `runSpikeInterface` into `si_<sorter>/`, see [Running a SpikeInterface sorter](EphysDataset.md#running-a-spikeinterface-sorter); every dataset's sorted output follows it), `SIParams` (per SpikeInterface sorter, `SIParams.<sorter>`: its parameters as JSON text, merged over SpikeInterface's defaults; `""` or missing = the defaults; `siParams(S)` reads the sorter's), `PythonExe`, `CondaEnv`, `Execution` (`"background"` or `"blocking"`), `MaxConcurrent` (background runs at once, default 1; see [Background Kilosort4 runs](#background-kilosort4-runs)), `Devices` (torch devices shared out among the runs, e.g. `["cuda:0" "cuda:1"]`; empty = Kilosort4's choice), `DryRun`, `SkipExisting` (`true`: a dataset already sorted is skipped, since a re-sort takes hours and sets the earlier sort's curation aside; turn it off to sort again), `BinDir` (the folder the sorting `.bin` and its sidecar are written to, `<BinDir>/<Name>.bin`, apart from the other outputs; `""`, the default, = the dataset's output folder), `KS4` (one typed field per `kilosortParamSpec` entry), `KS4ExtraJSON`; `Quality`: good-unit criteria on the units' quality metrics ([`unitQualityCriteria`](../pipeline/unitQualityCriteria.m): `isiViolationsRatioMax` 0.5, `presenceRatioMin` 0.9, `amplitudeCutoffMax` 0.1, the rest off), which the app's Review tab and QC report apply ([Unit quality metrics](EphysDataset.md#unit-quality-metrics)) |
| `Signals` | `signals` | `Enabled`, `OutputDir`, `Suffix` (`"_extract"`), `SeparateFiles` (`true`: `<Name><Suffix>_<TYPE>.mat` per signal type), `MatVersion`, `OverwriteStale` (`false`: with a signal's `<TYPE>_Overwrite` off, still write its file again when it was made with other options than the config's now; see [Plan](#plan)), `LFP` / `MUA` / `SPIKE` / `AUX` / `CSD` (the signals computed; `CSD` is the current source density along the probe's columns, `false` by default), `LFP_Overwrite` / `MUA_Overwrite` / `SPIKE_Overwrite` / `AUX_Overwrite` / `CSD_Overwrite` (`false` each: whether an existing file of that signal is written again; off, it is kept and only the missing files are written. Every computed signal is still derived, so a file written equals the one a run writing them all gives. One file for every signal (`SeparateFiles` off) is written again when any computed signal's is on. A config with the former single `Overwrite`, saved or set (`cfg.Signals.Overwrite = true`), turns every one on; see [`signalsDecision`](#plan)), `LFP_Reference` / `MUA_Reference` / `SPIKE_Reference` / `CSD_Reference` (`false` / `true` / `true` / `false`: which signals the reference of the `Reference` section is subtracted from; the LFP is taken as recorded by default), `LFP_ICA` / `MUA_ICA` / `SPIKE_ICA` / `CSD_ICA` (`true` each: which signals the ICA denoising of the `ICA` section takes effect on, at its place in `Denoise.Order` (before the references, by default), while `ICA.Enabled` is on; nothing is removed while it is off), `BlankArtifacts` (`true`: erase the dataset's artifact periods, a straight line across each, before any signal is derived, and record them in every file as `info.artifacts`; `false`: the recording as it is, no periods recorded), `LFP_Fs`, `LFP_HighpassOn/Hz`, `LFP_LowpassOn/Hz`, `LFP_NotchOn/Hz/BW`, `CSD_Fs`, `CSD_HighpassOn/Hz`, `CSD_LowpassOn/Hz`, `CSD_NotchOn/Hz/BW` (the CSD's potentials' own rate and filters, as the LFP's; they are not saved), `CSD_Method` (`"spline"`, `"delta"`, `"step"`, `"standard"` or `"kcsd"`), `CSD_Layout` (`"1d"` or `"2d"`, kCSD only), `CSD_Columns` (`"auto"`, `"separate"`, `"merged"`), `CSD_Grid` (`"sites"` or `"step"`), `CSD_StepUm`, `CSD_Cond`, `CSD_CondTop`, `CSD_DiamMm`, `CSD_SmoothMm`, `CSD_ThreePoint`, `CSD_Vaknin`, `CSD_SurfaceMm`, `CSD_KSelect` (`"cv"`, `"lcurve"`, `"fixed"`), `CSD_KR`, `CSD_KLambda`, `CSD_KRs`, `CSD_KLambdas`, `CSD_KSampleN`, `CSD_KH`, `CSD_KNSources`, `CSD_KSrcType`, `CSD_KExtMm` (the estimator's options, `csdOptions` without the prefix; `CSD_CondTop` and `CSD_SurfaceMm` `NaN` = the tissue's conductivity and one channel spacing; `CSD_KRs` and `CSD_KLambdas` are list text, `""` = the default set; the meanings and defaults are on [the CSD tab](EphysPipelineApp.md#csd-current-source-density). The CSD's file has a hash of its own (`configHash(c, "signals:csd", d)`, recorded as `Processing.signals.csd_hash`): the CSD's rate, filters, ticks and estimator options (the kCSD ones left out for an iCSD method, `CSD_StepUm` on the `"sites"` grid), the settings every signal shares (channels, bad channels, artifact erasing, line noise), the reference and ICA while they apply, and the probe. The hash of the LFP / MUA / SPIKE / AUX files (`options_hash`) holds nothing of the CSD, neither its tick nor any `CSD_` field, so ticking the CSD or changing a setting only it uses turns no other file stale, and a CSD file just written reads `exists: up to date`; a setting every signal shares stales every file, and one file holding the CSD and the others is stale when either part is. kCSD-python's folder and Python are this computer's `AppPrefs` group `"CSD"`, not config fields), `MUA_Fs`, `MUA_IntegrationHz`, `MUA_bpLoHi`, `SPIKE_KeepOriginal`, `SPIKE_Fs`, `SPIKE_bpLoHi`, `LabelField` (`"custom"` or `"native"`: which name labels channels, aux inputs and digital lines), `LineNames` (`"native=name"` entries naming digital lines, e.g. `"TTL4=InTrial"`; see [line names](#digital-line-names)), `InvertedLines` (digital lines with inverted polarity: onset = falling edge; see [polarity](#digital-line-polarity)), `KeepChannels`, `BadMode`, `BadThreshold`, `BadList` (recording channels, like `KeepChannels`), `ChannelRemap`, `ExcludeHandling` (`"none"`, `"drop"`, `"interpolate"`: what to do with the manifest's excluded channels), the line noise is the `LineNoise` section's, removed from every read (a config or script that still has `Signals.LineNoise`, from before that section, has it moved there when it is loaded or assigned; a `LineNoise` section of its own wins) |
| `Spikes` | `spikes` | `Enabled`, the `detectSpikes` options (`Filter`, `Band`, `FilterOrder`, `Polarity`, `ThresholdMethod`, `Threshold` (`NaN` = the method's default), `ThresholdScope` (`"chunk"`: each chunk's noise; `"recording"`: each channel's noise over the whole recording, measured by a first pass; see [detectSpikes](EphysDataset.md#whole-recording-mode)), `Align`, `AlignWindowMs`, `MinPeriodMs`, `MaxAmplitudeUV`, `Coincidence` (`"remove"` (default): one spike seen on neighboring sites kept once, where its trough is deepest; `"tag"`: every copy kept and numbered; `"none"`), `CoincidenceRadiusUm` (`50`: sites this close on the dataset's probe, `probeFor`, are neighbors), `CoincidenceJitterMs` (`0.5`: troughs this close are one spike), `Waveforms`, `WindowMs`, `WaveformSource`, `EdgeHandling`, `MaxChunkSamples`, `EdgePadMs`), `Channels` (`"all"`, `"excludeManifest"`, `"list"`) + `ChannelList`, `ArtifactMode` (`"erase"` (default): erase the periods before detection, which then runs on the cleaned recording; `"reject"`: drop the events inside the artifact periods, before the coincidence pass; `"none"`: ignore them), `OutputDir`, `Suffix` (`"_spikes"`), `MatVersion`, `Overwrite`, `OverwriteStale` (as for Signals) |
| `Export` | `export` | `Enabled`, `Formats` (`"nwb"`, the one format: an NWB 2 file, which needs a Python with pynwb and nwbinspector), `Signals` (`[]` = every signal in the extract), `IncludeUnits`, `IncludeEvents`, `Groups`, `OutputDir`, `Overwrite`, `OverwriteStale` (as for Signals); `UnitQuality` (`true`): the exported units carry their quality metrics (`EphysDataset.unitQuality`; a sort whose metrics cannot be computed is exported without them, with a warning); `NWB`: the `nwb` format's metadata (`SessionDescription`, `ExperimentDescription`, `Experimenter`, `Lab`, `Institution`, `Keywords`, `Location`, `SubjectId`, `Species`, `Sex`, `Age`, `SubjectDescription`, `Strain`, `Genotype`, `TimeZone`, `SessionStartTime`; `""` is not written), `Trials`, `Inspect` and the Python that writes it (`PythonExe`, `CondaEnv`; `""` = the Sorting step's). `validate` checks the Python, `Sex`, `Age` (ISO 8601), `TimeZone` and `SessionStartTime`, and warns when species, sex or age is not set. The inputs of the analysis toolboxes and the data organized by event are made in the [EphysDatasetBrowser](EphysDatasetBrowser.md#the-post-processing-script), not by this step. The retired formats `chronux`, `fieldtrip`, `kcsd` and `epochs` are unknown formats: a config that lists one loads (the settings only they used are dropped, named in `LoadWarnings`) and `validate` refuses it with an error naming the format, which stops the run |
| `Analysis` | `analysis` | `Enabled`, `ConfigFile` (an [analysis config](EphysAnalysisConfig.md), `.json`, read when the step runs), `Figures` (`true`: write the figure files), `Report` (`true`: write the report). The step runs the analysis config over the selected datasets, not over its own `Source`; where and how the figures and the report are written is the analysis config's `Export` / `Report` (their own `Enabled` is not used). See [Analysis step](#analysis-step) |
| `Transfer` | – | `Enabled`, `Destination` (a full path), `Method` (`"copy"`; `"move"`: removed here once copied and the run is over), `When` (`"step"`: each output once its step has written it; `"run"`: once the run is over), `IfExists` (`"version"`: a new `<key>_v2`, `_v3`, ... when the dataset's folder is there; `"overwrite"`; `"skip"`: the files already there are kept), `Verify` (`"size"` and time, or `"hash"`: SHA-256): copy or move each dataset's outputs to `<Destination>/<dataset key>`, the raw data's subject/session folders, in the background. See [Copying the outputs elsewhere](#copying-the-outputs-elsewhere) |
| `AnalysisCopy` | – | `Enabled` only: once a Run of the [pipeline app](EphysPipelineApp.md#copying-files-for-the-analysis-app) has made the files, copy the ones the analysis app reads. What to copy, where to and what to do when the folder has files are the settings last used in the app's copy window, not part of the config. The app acts on it; `EphysPipeline.run` does not |

`Name` and `Description` are free text. `File` (where the config was loaded
from or saved to) and `LoadWarnings` are transient.

Channel lists (`KeepChannels`, `BadList`, `ChannelRemap`, `ChannelList`) and the
notch list are kept as typed text and parsed when a run starts
(`parseOrderedList`, `parseFreqList`: order and repeats are kept, anything
unparseable is an error). `KeepChannels`, `BadList`, `Spikes.ChannelList` and
the manifest exclusions are recording channels (1-based, in header order);
`ChannelRemap` indexes the kept channels, those left once a dataset's bad (or
dropped) channels are out; a remap past them is an error for that dataset,
before its recording is read. `signalOptions` maps `BadList` and
the `"interpolate"` exclusions to columns of the kept data, which is what
`deriveSignals` takes, and drops the channels that are not kept.

### Acquisition

Reader options, pushed to every dataset as `ReaderOptions` and used by
`EphysProject.discover`. Each reader reads its own sub-struct.

| Field | Default | Meaning |
| --- | --- | --- |
| `OpenEphys.Recordings` | `"concatenate"` | an Open Ephys session with several recordings is one dataset (`"concatenate"`), one dataset per recording in part folders (`"separate"`), or refused (`"single"`); see [Open Ephys sessions](EphysDataset.md#open-ephys-sessions) |
| `OpenEphys.RecordNode` | `""` | Record Node id to read; `""` = the only one (the lowest id, with a warning, when there are several) |
| `OpenEphys.Stream` | `""` | continuous stream to read, by name; `""` = the stream with the most headstage channels |
| `OpenEphys.EventStream` | `""` | the stream whose TTL events to use when they sit on another stream than the continuous data (Neuropixels data often has them on an NI-DAQ stream); matched by folder or stream name, case ignored; `""` = the stream's own. Binary format only |
| `TDT.Stream` | `""` | TDT stream store read as the amplifier channels (`"Wav1"`); `""` = the stream with the most channels, the highest rate among those (a warning when several have that many channels); see [TDT Synapse blocks](EphysDataset.md#tdt-synapse-blocks) |
| `TDT.GainToMicrovolts` | `NaN` | microvolts per stored unit; `NaN` = 1e6 for float streams (TDT stores them in volts); required for a stream stored as integers |

`validate()` checks the mode, that `RecordNode` is blank or digits, and that
`TDT.GainToMicrovolts` is `NaN` or positive. The
section decides which folders are datasets (in `"separate"` mode), so changing
it needs a rescan; the app rescans on every change.

### JSON

`cfg.save(file)` / `EphysPipelineConfig.load(file)`; the on-disk schema is in
[file-formats.md](file-formats.md#pipeline-config-json). `Inf`, `NaN` and empty
values round-trip exactly (`isequaln(load(save(cfg)), cfg)`), and so does a
band-pass `Artifacts.FilterCutoff` (`[lo hi]`, a row where the default is a
scalar). A file with
another `schema` or a newer `version` raises `EphysPipelineConfig:BadSchema`;
there is no migration. Unknown fields are dropped and listed in
`LoadWarnings`.

### Validation

`issues = cfg.validate()` returns a table (`Step`, `Field`, `Severity`,
`Message`). `Project`, `Acquisition`, `Parallel`, `Probe`, `Reference` and `Denoise` are always checked, `LineNoise` while it is on; a step section only when
it is enabled (`Signals.LabelField` and `Signals.LineNames` also when
`Behavior` is, since they name the trial line). Severity `"error"` stops `run()`. A choice must be spelled as
listed, in that case: a `Project.Selection` other than `"all"` / `"list"`, or a `Signals.BadMode` other than
`"none"` / `"manual"` / `"auto"`, is an error, as is a `Spikes.Band` (while `Filter` is on) or `Spikes.WindowMs`
that is not two numbers. Cross-step rule: a background
sorting run cannot feed the sorted-unit consumers (`Export.IncludeUnits`, and
an enabled figure of sorted units in the Analysis step's config, a session figure included: one that observes sorted units or has a `units` layer) in
the same run; set `Sorting.Execution = "blocking"` or run Export and Analysis later. When
that consumer is on, `Project.NamePattern` must be able to label units (a
`SubjectID` token and `Date` / `Time` tokens with datetime formats); otherwise
it is an error. With `Artifacts.Enabled` and `Method` `"microvolts"` or
`"commonmode"`, a `Threshold` below 50 µV is a warning: a robust-SD multiplier
(the `rms` / `mad` default, 9) read as microvolts sits inside the noise and
flags almost every sample. The `Reference` checks (step `"reference"`):
`Mode` must be `"none"`, `"car"` or `"cmr"` (`"wcar"`, the adaptive weighted
CAR, was removed: the error says so), and `0 <= BadLow < BadHigh` (errors on
that field, whichever steps are on).

The `ICA` checks (step `"reference"`, `Field` `ICA.<field>`; the values are
checked whether or not ICA is on, the packages only while it is): `Method`
must be `"picard"` or `"rica"`; `NumComponents` `NaN` or a whole number of 1 or
more; `FitHighpassHz` finite and 0 or more; `FitLowpassHz` finite and 0 or more,
and above `FitHighpassHz` while both are above 0; `FitSegmentSec` finite and above 0;
`FitSamples` a whole number of 1 or more; `Tolerance` `NaN` or finite and above
0; `MaxIterations` `NaN` or a whole number of 1 or more; `KeepUnconverged` `true` or `false`; `Device` `"cpu"` or `"gpu"`; `Groups` `"all"` or `"shank"`; `TaperUm` finite and 0 or more; `Selection` `"manual"` or `"auto"`;
`LineHz` finite and above 0; `Suggest_Breadth` `NaN` or in (0, 1];
`Suggest_CarCorr` `NaN` or in [0, 1]; `Suggest_LineRatio` and
`Suggest_ArtifactRatio` `NaN` or above 0; `Suggest_Kurtosis` `NaN` or finite
(all errors). With `Enabled`, `Method` `"picard"` without Picard on the path
(or found by `usePicard`: `PICARD_DIR`, the copy bundled in
`toolboxes/picard_matlab`, or a checkout beside the repository), and
`"rica"` without `rica` on the path (the Statistics and Machine Learning
Toolbox), are errors on `ICA.Method` that say what to install or which method
to use instead. With `Enabled` and `Device` `"gpu"`, a warning on `ICA.Device`
when `Method` is `"rica"` (RICA fits on the CPU), or when MATLAB finds no GPU it
can use (`canUseGPU`; the fit then runs on the CPU). With `Enabled` and `Selection` `"auto"`, every suggestion rule
off is a warning on `ICA.Selection` (no component is ever removed). With a
Signals step on, ICA on and none of the derived signals (LFP, MUA, SPIKE, CSD) that are ticked ticked
for ICA is a warning on `Signals.LFP_ICA` (the other reads still take ICA).

The `LineNoise` checks (step `"reference"`, `Field` `LineNoise.<field>`, while
it is on): `Hz` finite and above 0; `Harmonics` whole numbers of 1 or more;
`WindowSec`, `MaxDeviationHz`, `SmoothWindows` (odd), `Tracking`, `Gate` and
`MinSNR` as `removeLineNoise` takes them, and a window long enough for the
frequency search and the background beside the highest harmonic (all errors).
`Tracking` `"global"` is a warning: it finds one frequency in what is read at
once, so the steps that read the recording in chunks find one per chunk. The
`Denoise` check (step `"reference"`, `Field` `Denoise.Order`): the order must
be `"LineNoise"`, `"ICA"`, `"Reference"` and `"Detection"`, each once, or the
first three alone, which put `"Detection"` last (an error otherwise).

A config file is read in the current shape only. The adaptive weighted CAR
was removed: a config saved while it existed loads with its options dropped.
`Reference.WCAR_*` are dropped without a word (every config of that time has
them), and `Signals.ReferenceMethod` and `Signals.WCAR_*`, from when it was an
option of the Signals step, are dropped and named in `LoadWarnings` (any
unknown field is). A `Reference.Mode` of `"wcar"` loads as it is and
`validate` refuses it; set `"none"`, `"car"` or `"cmr"`. The outputs made
with the weighted CAR's options at their defaults stay current: `configHash`
hashes the `Reference` section as it held them.

The `Parallel` checks: `MaxWorkers` must be `NaN` or a whole number ≥ 1
(error); `Enabled` without a licensed Parallel Computing Toolbox is a warning
(the steps run serially). With sorting enabled, `Sorting.Sorter` must be
`"kilosort4"` or an identifier (a SpikeInterface sorter name), and with a
SpikeInterface sorter its `SIParams` must be blank or a JSON object (NaN and
Infinity, which Python's json reads, are accepted); the Kilosort4 checks
below then do not apply, and `Devices` is a warning (they are Kilosort4's).
`Sorting.MaxConcurrent` must
be a whole number ≥ 1 (error), and each of `Sorting.Devices` must be a torch
device, `cpu`, `mps`, `cuda` or `cuda:N` (error). More devices than
`MaxConcurrent`, several devices with blocking runs (only the first is used)
and `Devices` next to a `torch_device` in `KS4ExtraJSON` (`Devices` wins) are
warnings. So are background runs two or more at once (`MaxConcurrent` ≥ 2)
with no more than one device listed: every run then goes on the same GPU (the
one device, else the `torch_device` of `KS4ExtraJSON`, else Kilosort4's first
GPU), and on a small card they can run out of its memory (CUDA out of
memory). The warning is on `MaxConcurrent`; a single device or `torch_device`
of `cpu` raises none.

The `Analysis` checks, with the step enabled: no `ConfigFile` is an error.
With `CheckPaths` (the default), the file is read too: a file that is not
there, is not an analysis config, or cannot be read because the analysis
module is not on the path is an error. The analysis config's own
`validate()` issues, its `Source` aside (the step replaces it), become rows
of step `analysis` with `Field` `<Section>.<Field>` of the analysis config
(`Figures.unit_card.window`, ...), and so do its load warnings, but for a
version 1 file (one that still holds `Plots` and `SessionPlots`, which are
migrated to figures every time it is read), whose migration notes give one
warning: *analysis config <file> is version 1: open and save it in the
analysis app to migrate it once*. Without `CheckPaths` the file is not read. Writing neither the figures nor the
report, and the Signals step off, are warnings.

The `Transfer` checks, with `Transfer.Enabled` (step `"transfer"`): no
`Destination`, one that is not a full path (a drive letter, or
`\\server\share`), the project root itself, or the output root or a folder
in it (the copies would land among the outputs they copy) are errors, and so
are a `Method`, `When`, `IfExists` or `Verify` outside their choices and a
platform without robocopy (Windows only). With `CheckPaths`, a destination
that is not there yet is a warning (the first copy creates it).

With `AnalysisCopy.Enabled` (step `"analysiscopy"`), a platform without
robocopy (Windows only) is an error, and so is a `Transfer` that moves the
outputs (`Transfer.Method = "move"`): the move removes them here once they are
copied, while the files for the analysis app are read from them.

### Helpers

| Static | Returns |
| --- | --- |
| `defaults(section)`, `normalizeSection(section, s)` | defaults; a normalized copy |
| `artifactConfig(A, R, I, L, D)` | the `EphysDataset.ArtifactConfig` struct for an `Artifacts` section and a `Reference` section (`Mode`, `BadLow`, `BadHigh` as `Reference`, `ReferenceBadLow`, `ReferenceBadHigh`); both are required. The `ICA`, `LineNoise` and `Denoise` sections are optional: `I` as `ICA`, `L` as `LineNoise`, `D.Order` as `DenoiseOrder`; one left out keeps the dataset default (ICA and the line noise off, the default order) |
| `detectOptions(K, P)` | `detectSpikes` name-value options for a `Spikes` section; with a `Parallel` section `P`, its `UseParallel` / `MaxWorkers` too |
| `parallelOptions(P)` | `UseParallel` / `MaxWorkers` name-value options for a `Parallel` section (`MaxWorkers` omitted when `NaN`) |
| `spikeChannels(K, ds)` | the channel list for a dataset (`"all"`, `"excludeManifest"`, `"list"`), the bad channels left out; a selection that leaves no channel is `EphysPipelineConfig:NoSpikeChannels`, never a detection on every channel |
| `signalOptions(S, ExcludeChannels=, NumChannels=)` | `deriveSignals` options for a `Signals` section, with the exclude handling applied (error IDs `EphysPipelineConfig:Signals*`) |
| `exportOptions(E, fmt)` | the name-value options of `exportNWB` for the Export section `E` (`fmt` is `"nwb"`, the only format): `Signals`, `Units`, `UnitQuality`, `Events`, `Groups`, `Overwrite`, `Trials`, `Inspect`, `PythonExe`, `CondaEnv` and `Metadata` (the rest of `Export.NWB`); the caller adds the dataset's `ProbeFile`, `Extract`, `Behavior` and `Provenance` |
| `ks4Settings(S)` | the Kilosort4 settings struct (blank / `Inf` fields omitted, `KS4ExtraJSON` merged last) |
| `outputSearchDirs(cfg)` | the `Signals` / `Spikes` / `Export` `OutputDir` settings that are not blank, once each: where `outputsFor` and the Analysis step also look for a dataset's outputs |
| `analysisSource(cfg, keys)` | the analysis config `Source` the Analysis step runs with: `Mode` `"project"` on this config's `Root`, `OutputRoot`, `NamePattern` and Open Ephys recording mode, `Selection` `"list"` of the dataset `keys` |
| `[acfg, msg] = loadAnalysisConfig(file)` | the Analysis step's `EphysAnalysisConfig` (load warnings kept on `acfg.LoadWarnings`), or `[]` and why not: no file chosen, the file is not there, the analysis module is not on the path, or it is not an analysis config |
| `[S, report] = ks4ForProbe(S, probeFile)` | `S` with the Kilosort4 parameters listed in the probe's parameter file ([`<probe>.ks4.json`](file-formats.md#kilosort4-probe-parameters-probeks4json)) set; the others and `KS4ExtraJSON` kept. `report`: `File`, `Description`, `Changes` (a table with one row per parameter: old, new, changed, the file's reason) and `Notes` (extra-JSON overrides). Errors `EphysPipelineConfig:NoProbeParams`, `:BadParams`, `:BadValue` |
| `file = writeKS4Params(probeFile, values, Description=, Reasons=, Overwrite=)` | writes a struct of typed Kilosort4 parameters as the probe's parameter file. Errors `EphysPipelineConfig:ParamsExist`, `:BadParams` |
| `[values, report] = ks4ProbeDefaults(probe, ExcludeChannels=)` | good defaults for `KS4ProbeParams` derived from a probe `.json` file or struct ([rules](EphysPipelineApp.md#optimize-for-probe)). `report`: `Probe`, `Summary`, `Geometry` (sites, shanks, row / lateral / nearest-contact spacing, width, span), `Reasons` (per parameter) and `Notes`. Errors `EphysPipelineConfig:BadProbe`, `:ProbeEmpty` |
| `ks4ParamsFile(probeFile)` | the probe's parameter file path, `<folder>/<probe>.ks4.json` |
| `ks4ParamText`, `ks4ParamFromText`, `kilosortParamSpec` | the typed Kilosort4 parameter spec and its text form (used by the GUI); `ks4ParamText` writes each number with `numberText`, so a value round-trips exactly |
| `t = numberText(v)` | a number as the shortest text that `str2double` reads back as the same double: a whole number in full (`"120000"`, not `"1.2e+05"`), any other with as many significant digits as it takes (`"0.1953125"`, where `string` gives `"0.19531"`); `"Inf"`, `"NaN"`. The GUI writes the numbers in its text fields with it |
| `validateSuffix(s)` | rejects `\ / : * ? " < > \|` |
| `datasetKey(root, folder)` | root-relative key with forward slashes |

Instance: `stepSection(step)`, `stepEnabled(step)`, `enabledSteps()`,
`isequalConfig(other)`, `toStruct()`, `fromStruct(s)`.

Constants for probe parameter files: `KS4ProbeParams` (the probe-dependent
parameters: `nblocks`, `dmin`, `dminx`, `nearest_chans`, `nearest_templates`,
`min_template_size`, `x_centers`), `KS4ParamsSuffix` (`".ks4.json"`),
`KS4ParamsSchema` (`"ephys-ks4-params/1"`).

### Dataset keys

Dataset names are folder leaves and are not unique (`mouse1/sess1` and
`mouse2/sess1`). The config's `Project.Datasets` therefore holds
**root-relative keys** with forward slashes (`"mouse1/sess1"`), and
`EphysProject.datasetKey(i)` / `findByKey(key)` map between them and datasets.
`plan()` compares the output folders and files of the selected datasets with
those of every dataset in the project, selected or not, from names and
folders alone. Two recordings with the same name under one
`Project.OutputRoot` share `<OutputRoot>/<Name>`, where each would read or
overwrite the other's outputs, so the rows of either are
`error: output folder shared with <key>`: rename one recording folder, or
leave `OutputRoot` empty (outputs next to each recording). A file two datasets
would both write (the same name in a configured step `OutputDir`) is
`duplicate output`. Both stop the run.

### Dataset name tokens

`Project.NamePattern` describes how a dataset name splits into tokens;
`[values, names, ok, formats] = parseNameTokens(name, pattern)` applies it (the
whole name must match; `ok` is false and `values` are `""` otherwise;
`formats` holds each token's datetime format, `""` for free text and regex
tokens).

| In the pattern | Matches |
| --- | --- |
| `{Token}` | any text, as short as possible |
| `{Token:yyMMdd}` | a format made only of `y M d H h m s`: that many digits |
| `{Token:yyyy-MM-dd}` | runs of those letters joined by separators (any characters other than letters and digits): the digits per run, the separators literally |
| `{Token:regex}` | any other format is a regular expression |
| `*` | any text that is not kept (e.g. a trailing suffix) |
| other text | itself (e.g. the `_` separators) |

The default `"{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"` splits
`SUBJ-ID-1245_260916_143015` into `SubjectID = "SUBJ-ID-1245"`,
`Date = "260916"`, `Time = "143015"`. Fixed text belongs in the pattern as
literal text: `"SUBJ-ID-{SubjectID}_{Date:yyMMdd}_{Time:HHmmss}"` gives
`SubjectID = "1245"` for the same name, which is what the lab configs in
`pipeline/pipeline_configs` use. Open Ephys session folders
(`SUBJ-ID-1219_2026-07-07_16-35-39_active`) match
`OpenEphysReader.DefaultNamePattern`,
`"{SubjectID}_{Date:yyyy-MM-dd}_{Time:HH-mm-ss}*"` (the `*` takes the GUI's
appended text). Token names must be unique valid
identifiers; `validate()` reports an invalid pattern as an error and a
`TokenColumns` entry missing from the pattern as a warning.

### Unit labels

The `SubjectID`, `Date` and `Time` tokens label every sorted unit, so a unit
leads back to its recording wherever it ends up:

| Label part | Example | From |
| --- | --- | --- |
| class + cluster id (at least 3 digits) | `su042` | phy label (`good` → `su`, `mua`, `noise`, `unsorted` → `uns`, else `other`) and `spike_clusters.npy` |
| subject | `1255` | `SubjectID` token |
| recording start, to the minute | `260908T1039` | `Date` + `Time` tokens |

`su042_1255_260908T1039` splits with `split(labels, "_")` and filters with
`startsWith(labels, "su")`. The `units` struct carries the same facts as
columns (`class`, `subject`, `recordingStart` to the second, `datasetKey` =
root-relative folder), with the unit's location (`channel`, `channelName`,
`ksChannel`, `shank`, peak site `peakX` / `peakY`, template center `x` / `y`)
and `notes` (see [Reading sorted units](EphysDataset.md#reading-sorted-units)).
A unit is identified by `datasetKey` + `unitId`.

- **Names that do not match.** A dataset whose name gives no subject and start
  cannot label units. Its export rows (`IncludeUnits`) plan as
  `error: unit identity`, and
  `ds.readSortedUnits()` throws `EphysDataset:unitIdentity:*`.
- **Collisions.** Two recordings of one subject starting in the same minute
  would share labels. `T = P.unitIdentities(Among=idx, NamePattern="")` lists
  each dataset's `Subject`, `RecordingStart`, `LabelSuffix` and `Status`
  (`ok`, `pattern`, `nomatch`, `subject`, `datetime` or `collision`). `plan()`
  checks the selected datasets plus every dataset that is already sorted and
  marks the unit rows `error: unit label collision`.
- **Tables.** [`T = unitTable(units)`](../pipeline/unitTable.m) takes `units`
  structs or `.mat` files holding a `units` variable and returns one
  row per unit (`label`, `class`, `subject`, `recordingStart`, `datasetKey`,
  `unitId`, `group`, `channel`, `channelName`, `ksChannel`, `shank`, `peakX`,
  `peakY`, `x`, `y`, `notes`, `nSpikes`, `amplitude`, `contamPct`, `curated`,
  `fs`, `resultsDir`, `times`). Notes are re-read from each sort folder when it
  is reachable (`RefreshNotes=true`). The same unit twice is an error
  (`unitTable:DuplicateUnit`); a shared label is a warning
  (`unitTable:DuplicateLabel`).

```matlab
T  = unitTable(ds.readSortedUnits());
su = T(T.class == "su" & T.subject == "1255" & T.shank == 2, :);
```

---

## EphysPipeline

### Construction

```matlab
pipe = EphysPipeline(cfg)                         % EphysProject(cfg.Project.Root, ...) + refresh() of the selected datasets
pipe = EphysPipeline(cfg, Project=P)              % reuse a project (the GUI's)
pipe = EphysPipeline(cfg, Project=P, Refresh=false)
pipe = EphysPipeline(cfg, Project=P, Detections=M) % share the automatic detections kept in M
```

Construction always calls `EphysPipeline.applyConfigToDatasets(cfg, P)`
(pushes `PythonExe`, `CondaEnv`, `ArtifactConfig`, `TrialConfig`,
`ReaderOptions`, `OutputDir` (`<OutputRoot>/<Name>`, or `""` without an output
root), `BinDir` (`Sorting.BinDir`: where the sorting `.bin` goes, `""` = the
output folder), `BinFilter`, `BinHighpassHz` and `BinLowpassHz`
(`Sorting.BinFilter` / `BinHighpassHz` / `BinLowpassHz`: the sorting `.bin`
written band-pass filtered), `NamePattern`, `DatasetKey` and `DefaultProbeFile`
(`fallbackProbe`: the probe a dataset without its own is laid out on, which the
ICA's shanks and taper read) into every dataset; never touches
`ProbeFile`, `SortingDir` or `BehaviorFile`)
and `selectDatasets()`. Assigning a new `Config` does both again. Only the
selected datasets are then refreshed (`EphysProject.refresh(Datasets=)`:
headers and manifests); `Refresh=false` skips that.
`Detections=M` (a `containers.Map`) keeps the automatic detections
`artifactIntervalsFor` makes or reads in `M`, keyed by
`EphysPipeline.detectionKey(cfg, d)`, so pipelines built one after another
share them: the app builds each of its pipelines on its own store, so an ICA
fit placed after the detection takes what **Detect / Preview** found. `run()`
starts a store of its own (`reset`).
`EphysPipeline:NoRoot` when the root does not exist.

### Properties

| Property | Meaning |
| --- | --- |
| `Config`, `Project` | the config and the project it runs on |
| `DatasetIdx` | indices of the selected datasets (`Selection = "all"` → all) |
| `ProgressFcn` | `ProgressFcn(evt)`, `evt` = `step`, `dataset`, `index`, `count`, `done`, `total`, `message` (see [Progress events](#progress-events)) |
| `LogFcn` | one line per event (default `fprintf`) |
| `CancelRequested` | set by `cancel()` |
| `Results` | table `Step`, `Dataset`, `Status`, `Message`, `Output`, `Seconds`, one row per step × dataset |
| `LaunchedRuns` | background Kilosort4 runs (`Name`, `statusFile`, `resultsDir` (the run's kilosort4 folder, which identifies the dataset), `logFile`, `logPos`, `done`, `device`, `started` (`NaT` while queued), `queued`; `EphysPipeline.emptyRuns()`), the shape the app's monitor consumes. `EphysPipeline.sortRun(name, res)` builds one from a `launchSorting` result; `sortRun(name, res, Queued=true)` one for a prepared run waiting in a queue |
| `LaunchFcn` | `LaunchFcn(run)` is called with each background run (a `LaunchedRuns` element) as soon as it starts (default none) |
| `PriorRuns` | background runs started elsewhere, in `LaunchedRuns`' shape, queued ones included; while they are running they take slots of `Sorting.MaxConcurrent` (queued ones do not), and their `device` counts when GPUs are shared out. A dataset with a run here or in `LaunchedRuns` that is queued or still going is not sorted again (`activeRun`) |
| `QueueFcn` | `QueueFcn(d, res)`: when set, background runs are not started by the step but handed over prepared ([below](#background-kilosort4-runs)); default none |
| `SortingWaiting` | how many datasets the sorting step has still to start (or, with `QueueFcn`, to hand over) |
| `RunRecordFile`, `ScriptFile` | the run record and the pipeline script the last `run()` wrote (`""` when none) |
| `Transfer` | the [`OutputTransfer`](#copying-the-outputs-elsewhere) copying the last `run()`'s outputs elsewhere (`[]` when `Transfer.Enabled` is off, for a dry run, and until the run has an output to copy) |
| `TransferFcn` | `TransferFcn(X)` is called with the run's `OutputTransfer` as it is made, so a caller can follow it (default none) |
| `TransferWait` | `true` (default): `run()` waits for its transfer before it returns; `false`: it returns while the copies go on, and whoever follows the transfer polls it (the app) |
| `TransferTimeout` | `86400` (seconds): the longest `run()` / `transferOutputs` wait for the transfer; then the log says `TIMEOUT` and it returns (the transfer goes on whenever something polls it). A batch waiting for a background sort that ended without a status no longer waits for ever either (`sortRunLive`) |
| `FlushLabRecords` | `true` (default): `run()` ends by sending what waits for the [lab database](database.md#sending), for up to 10 s; `false`: it leaves that to the sending timer (the app) |
| `LockedDatasets` | the datasets whose run lock the running `run()` holds ([Run locks](#run-locks)); empty outside `run()` |

### Plan

`T = pipe.plan()` (or `plan(Steps=...)`) returns a table (`Step`, `Dataset`,
`Key`, `Output`, `Status`, `Note`) and writes nothing.

| Status | Meaning |
| --- | --- |
| `ready` | will run |
| `ok` / `associated` | the probe (the dataset's own, else `Probe.DefaultProbeFile`: `probeFor`) fits / behavior file already associated |
| `behavior file missing` | the associated session file is not there (a disk or share not connected); the association is kept, and nothing is paired or written |
| `exists: up to date` | the output file exists and was made with these options: the `options_hash` of its `Processing` record is the hash of the config as it stands (`stepHash`). Kept unless `Overwrite` is on |
| `exists: stale (options changed)` | it exists but was made with other options (the config, or what the step reads of the dataset - the reference, channels left out, artifact periods, probe - changed since). Kept unless `Overwrite` is on or `OverwriteStale` writes it again (`exists: overwrite (stale)`) |
| `exists: skip`, `exists: overwrite` | the output file exists; `Overwrite` decides (for Signals, each file its own signal's `<TYPE>_Overwrite`: `EphysPipeline.signalsDecision(c, d, exists)` gives every file's row, and the run writes only the files it does not keep). `skip` too when no record says what it was made with (a script made it, or an earlier version): it is kept |
| `skip: no probe column for CSD` | the channels the Signals step keeps (`KeepChannels`, dropped exclusions, the dataset's bad channels: the same the run keeps) on the dataset's probe (its own, a rule's, else `Probe.DefaultProbeFile`: `probeFor`) give the CSD no column of 3 or more channels with positions, or there is no probe; the Note says which (`EphysDataset.csdColumns` reads only the probe file). The `_CSD` file is never written then, `CSD_Overwrite` or not, since the probe and the channels decide, and one already there is kept, not up to date and not deleted (the Note says so); with one file for every signal the row is written as it would be and its Note says the CSD is left out |
| `skip: no aux inputs recorded` | the Signals step's `_AUX` file is missing, and the dataset's last Signals record asked for AUX and holds none: the recording has no aux inputs, so the missing file does not make the step run again. It is written along when another file of the dataset is, or with `AUX_Overwrite` on |
| `exists: skip (SkipExisting)`, `exists: will re-sort` | sorted output exists; the Note says `up to date` or `stale: sorted with other options` (a stale sort is never sorted again by itself: that is `SkipExisting` off) |
| `skip: Kilosort4 queued`, `skip: Kilosort4 running` | a Kilosort4 run for this dataset waits in a queue or is going (`PriorRuns`, `LaunchedRuns`) |
| `skip: in use by another session` | another MATLAB or machine holds the dataset's run or sort lock ([Run locks](#run-locks)); the Note says where and since when |
| `no recording files` | the folder holds no readable recording |
| `no probe`, `probe file missing`, `probe-channel mismatch` | probe preflight; the sorting row is `no probe` or `probe file missing` too |
| `error: probe-channel mismatch` | sorting rows: the probe has more sites than the recording has channels (the `.bin` would be written and Kilosort4 fail on it); stops the run. A recording with channels disabled at acquisition is checked against the probe as its channels sit on it (`EphysDataset.recordedProbe`), so it is `ok` and the Note says how many sites were left out |
| `no extract file` | export needs the Signals output (the files of `Export.Signals` only: `exportExtractFiles`) |
| `duplicate output` | another dataset of the project, selected or not, writes the same file (the same name in a configured step `OutputDir`) |
| `error: output folder shared with <key>` | another dataset of the project has the same name, so both would use `<OutputRoot>/<Name>` (see [Dataset keys](#dataset-keys)) |
| `error: .bin shared with <key>` | `Sorting.BinDir` is set and another dataset of the project has the same name, so both would write `<BinDir>/<Name>.bin` (sorting rows only) |
| `error: sorting folder missing` | the step reads sorted units but the dataset's hand-picked sorted-output folder (`SortingDir`) is not there; a sort is never read from anywhere else |
| `error: unit identity` | the step reads sorted units but the name gives no subject and start (see [Unit labels](#unit-labels)) |
| `error: unit label collision` | another selected or sorted dataset has the same subject and start minute |
| `error: ICA` | `ICA.Enabled` is on and the dataset's recording must not be read yet (the Note says which): with `Selection` `"manual"`, its components were never reviewed, or a refit voided the choice; a choice made on another model than the one the run takes; with `Selection` `"auto"`, a choice made by hand that a refit voided (no suggestion replaces it: the dataset waits until a person reviews it); or its recording cannot be read from any sample, which the fit needs. An invalid ICA option is not a plan row: `validate` reports it once. On the rows of the steps that read the recording through ICA: artifacts (while detection is on and ICA comes before `"Detection"` in `Denoise.Order`; placed before ICA the detection reads without it, and the fit leaves its periods out), sorting, spikes, and signals when a signal takes ICA or erases periods detected on the denoised recording. It stops the run before any step, a dry run included. It clears when the dataset's components are chosen (the app's **ICA components...** window, or a script, see [ICA denoising](#ica-denoising)), when `Selection` is `"auto"` and the choice was a suggestion, or when ICA is turned off. Nothing is fitted to tell: a dataset with no model yet under `"auto"` is fitted and its components suggested when it runs. With ICA before the reference and a [local reference](EphysDataset.md#local-reference-a-channel-per-shank-or-probe) channel the model leaves out, nothing stops: the Note of the rows that take both says that what ICA removes comes back through that channel (`[p, notes] = icaProblems()`) |
| `error: ...` | a setting cannot apply (for example `LFP_Fs` above the recording rate, or `error: CSD_Fs above the recording rate`) |
| `error: analysis config` | the Analysis step's config cannot be loaded (`Note` says why) |
| `error: figure folder`, `error: report folder` | an analysis config's folder pattern cannot be filled for this dataset |
| `exists: new version`, `exists: overwrite`, `exists: skip` (step `transfer`) | the dataset's folder at `Transfer.Destination` already holds something; `Transfer.IfExists` decides, and with `"version"` `Output` is the new version folder |
| `error: destination is the output folder` (step `transfer`) | `<Destination>/<dataset key>` is the dataset's output or recording folder: the copies would land on its own files |

**Up to date or stale.** The writers record `options_hash` in every
`Processing` record (`EphysDataset.processingRecord`). A pipeline run gives
them `EphysPipeline.stepHash(step, d)`: `"cfg-"` and a hash of the step's
section of the config - but for what only says where or whether the file is
written (`Enabled`, `Overwrite`, `OverwriteStale`, `OutputDir`, `Suffix`,
`MatVersion`; for a sort also how it runs: `Execution`, `MaxConcurrent`,
`Devices`, `DryRun`, `SkipExisting`, `PythonExe`, `CondaEnv`, `BinDir`, and
`BinFilter` / `BinHighpassHz` / `BinLowpassHz` while the `.bin` filter is off, so a sort of an
unfiltered `.bin` keeps the hash it had before the option existed) - with
what else decides the result for that dataset: the `Reference` section, while
ICA is on the fit options and the dataset's chosen components ([ICA denoising](#ica-denoising)), while
the line noise is on its settings, the order of the denoising steps when the
steps that are on are not in the default order (so the outputs made before
the `LineNoise` and `Denoise` sections existed stay current; a derived signal's
line noise counts where `Signals.LineNoise` did), the
channels left out, the `Artifacts` section and the dataset's manual and moved
periods when the step erases them (with where the detection reads in
`Denoise.Order` while it is not after every step that is on), the probe when the step reads its geometry
(a sort, the spikes' coincidence, an export) and, for an export, the sorted
folder and the Signals record's own hash. `outputState(step, d)` compares the
recorded hash with the current one (`"current"`, `"stale"`, or `"unknown"`
for a record without a `cfg-` hash: a writer called by hand, or none) and
`existingOutput(...)` turns it into the plan's status and the step's action.
Signals, Spikes and Export keep an output that exists unless `Overwrite` is on,
or `OverwriteStale` is on and it is stale. Their app tabs show `Overwrite`
only: `OverwriteStale` is for scripts and config files. The static
`EphysPipeline.configHash(c, step, d)` and
`EphysPipeline.outputDecision(c, step, d, overwrite, overwriteStale)` do the
same from a config or a struct of its sections, without a pipeline: a standalone
script ([below](#ephyspipelinescript)) records and compares the same hash, so a
run of either kind judges the files of the other.

With `Transfer.Enabled`, each selected dataset has a `transfer` row, `Output`
the folder its outputs would go to (`ready` when it is not there yet). The
row only looks: nothing is created.

The Analysis step has one row per dataset and enabled figure
(`analysis:<figure id>`, `Output` the figure folder, `""` without `Analysis.Figures`), one
row per enabled session figure (`Dataset` `""`, `Output` the sessions folder) and one
per report (`analysis:report`, `Output` its file(s); `Dataset` and `Key` `""`
for one report over every dataset): `pipe.analysisTargets(acfg, idx)`. Which
figures a dataset can have is known only when it runs. Its folders and its
report are shared by design, so they are not `duplicate output`.

The probe row's status is the probe step's own (`EphysPipeline.probeStatus`).
Rows whose status starts with `duplicate` or `error` stop `run()`
(`EphysPipeline:PlanInvalid`); a config with validation errors stops it before
that (`EphysPipeline:ConfigInvalid`). `T = pipe.checkRun(Steps=)` makes these
checks (it validates, logs the warnings, plans, and raises either error) and
returns the plan; `run()` calls it, and a script that calls the step methods
one by one calls it first.

### Run locks

Two sessions that write one dataset's outputs - two MATLABs on this machine,
or two machines on one share - corrupt each other's files, and a long run
cannot see an edit another session makes. [`RunLock`](../pipeline/RunLock.m)
keeps a small JSON file per dataset in its output folder
([format](file-formats.md#run-and-sort-locks-name_runlockjson-name_sortlockjson)):

- `run()` takes `<Name>_run.lock.json` for each selected dataset before the first
  step and gives it up at the end, also after an error or a cancel (a dry run,
  or a run of the probe and behavior steps alone, takes none). The lock's heartbeat is refreshed as the run reports progress.
- `runKilosort` / `runSpikeInterface` take `<Name>_sort.lock.json` before the
  `.bin` is written; a background sort keeps it until the run ends.

The steps that write (`sorting`, `signals`, `spikes`, `export`) skip a dataset a
live lock of another process holds, recording `skipped` with the reason (`in
use by another session (HOST, since T): ...`), and `plan()` lists the row as
`skip: in use by another session`. `pipe.inUse(d)` is that check. A lock is
live while its process is alive (this host) or its heartbeat is less than 10
minutes old (another host; a sort 30 minutes, or its log is being written);
a stale lock is ignored and replaced, and the locks of this process never
count. `RunLock.heldElsewhere(d)`, `RunLock.describe(info)` and
`RunLock.acquire(d, "run" | "sort", what)` / `release` are there for scripts.

### Run

`R = pipe.run(Steps=[], DryRun=false)` validates, plans (`checkRun`), then runs each enabled
step in `EphysPipelineConfig.StepNames` order. With `DryRun=true` every step
runs with `DryRun`: nothing is written (no manifest, cache, behavior or
output file), no artifact detection streams the recording, and each step
records `dry run` rows saying what it would do; the sorting step writes only
its `settings.json` and `run_ks4.py`, into `kilosort4\dryrun`.

**Provenance.** Every file a run writes records the code version (the
release, the git commit and whether the checkout had uncommitted changes),
MATLAB, host, user, the config and the run's id: `pipe.provenance()`, passed
to each writer as `Provenance=` and stored in the file's `conversion`
struct or JSON ([format](file-formats.md#provenance)). When the run
ends (finished, canceled or failed; not a dry run) it writes a run record,
`<OutputRoot or Root>/pipeline_runs/<runId>_<name>.json`, with the steps,
datasets, config, code, machine and every Results row
([format](file-formats.md#run-records)); `pipe.RunRecordFile` names it and
the log ends with `Run record: <file>`. A step method called on its own
records the config but no run id, and writes no record.

**Pipeline script.** With `Project.SaveScript` on (the default), the run
first saves the config's standalone script
([`EphysPipelineScript.standalone`](#ephyspipelinescript): every setting
written out, no config file needed) as `<Root>/pipeline_<name>.m`, the config
name made a MATLAB name (`EphysPipeline.scriptFileFor`). It holds what the
run used whether or not the config was saved. Its header names the run
(`% Saved by EphysPipeline.run, run <runId>`, the id in every output and the
run record) and, when the run ran only some steps, which; the script itself
runs the config's enabled steps. Each run replaces the script the previous
run saved, so copy it to keep edits; a file of that name that no run saved is
left as it is (warning `EphysPipeline:ScriptExists`; a saved script has a
`% Saved by EphysPipeline` line in its header). `pipe.ScriptFile` names
the file (`""` when nothing was saved), the run record's `script` field too,
and the log says `Pipeline script: <file>`. A dry run saves none; a script
that cannot be written is a warning (`EphysPipeline:Script`) and the run goes
on. `pipe.writeScript()` saves it on its own (its header then says
`% Saved by EphysPipeline.writeScript, outside a run`).

**Copying the outputs.** With `Transfer.Enabled` (not a dry run), each
dataset's outputs are copied or moved to `<Transfer.Destination>/<dataset
key>` in the background while the run goes on, each one as soon as its step
has recorded it (`When = "step"`), or all of them once the steps are over
(`"run"`; also after a cancel or an error: what was written is copied). The
transfer is then closed, and with `TransferWait` (the default) `run()` waits
for it before it writes the run record; see
[Copying the outputs elsewhere](#copying-the-outputs-elsewhere).

| Step | Method | Does |
| --- | --- | --- |
| `probe` | `checkProbes()` | checks each dataset's probe (`probeFor`: its own, else `Probe.DefaultProbeFile`, read at each call) against its channel count. With `AutoAssign`, a dataset without a probe first takes that of the first matching probe rule, assigned and saved to its manifest (a dry run saves nothing; a missing rule file is reported, not saved). The default is assigned to a dataset, and saved to its manifest, only with `WriteDefaultToManifest`; otherwise it is only used |
| `behavior` | `checkBehavior()` | for datasets without a `BehaviorFile` (or all with `Overwrite`) runs `findEpsychSessions` over `SearchDirs` and `matchEpsychSession`; sets `BehaviorFile`, writes the manifest; reports unmatched and ambiguous datasets. With `Search` off, no folder is searched and nothing is matched: only datasets that already have a `BehaviorFile` (associated by hand, or the session file in the recording folder) are paired and written, and the others are reported `no session`. An associated session is kept unless `Overwrite`, also while its file is not there (`behavior file missing`: nothing is paired or written). With `WriteFile`, every dataset that ends up associated (matched or kept) gets `behaviorToMat` → `<outputFolder>/<Name>_behavior.mat`, rewritten each run (result step `behavior:file`). With `PairTrials`, trials are first paired with the `TrialLine` intervals (`EphysDataset.pairTrials`, result step `behavior:pairing`): a recorded pairing that still matches is reused (`approved`, `auto-approved` or `needs review`); with `AutoApprove`, a pairing whose counts match without cuts or drops, whose Epsych2 timestamps agree with the line and that has no partial edge interval is approved (`auto-approved`, `EphysDataset.autoApproveTrialPairing`); anything else is recorded in the manifest as unreviewed (`needs review`, or `count mismatch`); `no trial line` when the recording has no such line. The pairing columns go into the behavior file, with the [derived events](#derived-events) (named in the `behavior:file` row; one a session cannot meet is a `behavior:derived` row, `left out`), and an existing extract's events follow |
| `artifacts` | `runArtifacts()` | computes `artifactIntervals()` per dataset and caches them (see below) |
| `sorting` | `runSorting()` | `runKilosort(ProbeFile=probeFor(d), ExtraSettings=ks4Settings, ArtifactIntervals=, DryRun=, Launch=false)` (writes the `.bin` with the artifact periods erased; a dry run writes only `settings.json` and `run_ks4.py`, into `kilosort4\dryrun`, and detects nothing), then `launchSorting(res, Wait=, Device=)` and `writeManifest`. Background runs go at most `Sorting.MaxConcurrent` at a time, spread over `Sorting.Devices` ([below](#background-kilosort4-runs)), and are listed in `LaunchedRuns` with status `launched`; with `QueueFcn` set they are handed over with status `queued`. Skipped: a dataset with a Kilosort4 run queued or still going (`activeRun`), so its `.bin` is never rewritten under a running sort; one without a probe or whose probe file is not there; with `SkipExisting`, one already sorted (also when its hand-picked sorted-output folder is not there now). A cancel stops the datasets not started yet; a run already launched, queued or finished keeps its row. With background runs and the `artifacts` step in the same `run()`, the two steps go dataset by dataset ([below](#with-the-artifacts-step)) |
| `signals` | `runSignals()` | `toMat(File=, SeparateFiles=, Types=, SignalOptions=, MatVersion=, Overwrite=, ProgressFcn=)` with the configured exclude handling. `Types` are the signals whose files are written (`signalsDecision`: missing, or their `<TYPE>_Overwrite` on, or stale with `OverwriteStale`); every computed signal is derived, but the CSD, which is derived only when its file is written (it feeds no other signal; the `_CSD` file is judged on its own hash). A file kept has a `skipped` result row with the reason, and a dry run says `would write LFP (derives LFP+MUA)`. When a file kept was not made with the config as it is (stale, or no record), the record written keeps the earlier hash (or none), so the plan never calls the kept file up to date. `SignalOptions.referenceSignals` lists the computed signals whose `<TYPE>_Reference` is on; with `Reference.Mode` set, the log says `common CAR reference over N channel(s), subtracted from MUA, SPIKE` and a dry run `MUA+SPIKE CAR referenced`. With `ICA.Enabled`, `SignalOptions.icaSignals` lists the computed signals whose `<TYPE>_ICA` is on: the dataset's ICA components are taken out of them first, before the references (see [ICA denoising](#ica-denoising)); the log says `ICA denoising (removes component(s) 1,4 (chosen by hand)), taken out of LFP, MUA first` and a dry run `LFP+MUA ICA denoised`. When bad channels are to be interpolated (`BadList`, or the manifest exclusions with `ExcludeHandling = "interpolate"`), `SignalOptions.probeFile` is `probeFor(d)`: the dataset's own probe, else `Probe.DefaultProbeFile`, whose geometry places them. With `Signals.BlankArtifacts`, the dataset's artifact periods (`artifactIntervalsForStep(d, Artifacts.ApplyToSignals, ...)`, as Sorting and Spikes take them) go in as `SignalOptions.artifactIntervals` and are erased before any signal is derived; the log says `N artifact period(s) erased before deriving (<source>, <samples> samples)` and each result message ends `, N artifact period(s) erased`. A dry run says `artifact periods erased (manual + automatic)` or `(manual)`. With `Signals.CSD`, `SignalOptions.dataTypeOut` holds `"CSD"`, `csd` the estimator's options and `probeFile` is `probeFor(d)`; the log says `CSD (spline) along the probe's columns, its potentials at 1000 Hz`, or, for a dataset whose kept channels give no column, `the kept channels give the CSD no column on the probe (3 or more channels with positions on a shank); CSD not written` (its `_CSD` result row is `skipped`); an estimator error (an iCSD method on a column with a gap or a bad channel, kCSD without Python) is the `_CSD` file's `error` row with the estimator's message, logged as `CSD ERROR <message>; the other signals are written`, and the other signals' files are written all the same (`toMat` returns it as `out.csdError`, `deriveSignals` as its fourth output). The CSD is derived only on a run that writes its file (one combined file is the exception) |
| `spikes` | `runSpikeDetection()` | `spikesToMat(DetectOptions=, Channels=, ArtifactMode=, ArtifactIntervals=, ...)`: threshold detection only; the sorted units stay in the sorting folder (with `ArtifactMode` `"erase"` the result message ends `, N artifact period(s) erased before detection`) |
| `export` | `runExport()` | `exportNWB(...)` per dataset (the `nwb` format), with the units and events as configured. `exportNWB` reads the extract files of `Export.Signals` (per-type files of other signals are not read), the sorted units and their quality metrics (`UnitQuality`) itself; `plan()` and `runExport` find the extract files by the same rule (`exportExtractFiles`), and the plan's Note says when the recorded trial pairing is not approved. With `IncludeUnits`, a dataset whose hand-picked sorted-output folder is not there is skipped. It writes `<Name>.nwb` ([EphysDataset.exportNWB](EphysDataset.md#neurodata-without-borders-nwb)) with the probe `probeFor` gives, the trials of the behavior step's file, `Export.NWB`'s metadata and its Python (else the Sorting step's); its result message counts the electrodes, units, trials and lines and nwbinspector's findings (`..., N critical or above`), and ends with `WARNING:` when there is something to check before you use the file: a trial pairing that is not approved or whose counts differ, trials left out, a behavior file of a session the dataset no longer names (its trials are not exported), or signal files made with different bad channels or artifact periods |
| `analysis` | `runAnalysis()` | runs the analysis config `Analysis.ConfigFile` with [`EphysAnalysisRunner`](EphysAnalysis.md) over the selected datasets; see [Analysis step](#analysis-step) |

Each step method can be called directly; it then runs even when the step is
disabled in the config. Call `checkRun()` first for the checks `run()` makes;
each step method takes `Datasets=` (indices) and `DryRun=true`. Result statuses are `done`, `skipped`, `dry run`,
`launched`, `queued`, `error`, `canceled` and `not run`. Errors on one dataset are
recorded and the run continues with the next. Work that ends after its step
has returned (a background Kilosort4 run) can restate its row with
`pipe.updateResult(step, dataset, output, status, message, addSeconds)`; the
static `EphysPipeline.restateResult(T, ...)` does the same to any results
table.

**Needs attention.** After the finishing line, `run()` (unless canceled)
logs the rows that need you, one line per dataset (at most 10 datasets and 3
things each, the rest counted), with the app tab for each; it logs nothing
when no row needs you. `T = pipe.needsAttention()` gives every such row as a
table (`Dataset`, `Step`, `Status`, `Needs`, `Tab`), and
`pipe.needsAttention(R)` reads another Results table. Listed: errors;
`needs review`, `count mismatch` and `no trial line`; a derived event left
out; a behavior session that is `ambiguous`, `unmatched` (unless the trials
came from TDT epocs) or whose file is missing; a probe file that is missing
or does not fit; no probe, only when a step needed one (sorting or the CSD
skipped, coincident spike copies kept); a step skipped because a sort is still
going, another session uses the dataset, or the extract or the sorted-output
folder is not there (a missing extract not when the Signals step ran, dry-ran
or failed for that dataset in the same run); an output kept although it was
made with other settings, a CSD file that cannot be made again among them;
and a sorting `.bin` with clipped values. Rows that are `done`, skipped because the output exists or is up to
date, or `canceled` are not listed.

**Clipped values.** When values of the `.bin` a sort reads were beyond its
integer limits and were clipped (large spikes may then be distorted), the
sorting row's message ends `; clipping: N of M .bin values (P%, all
channels) were clipped at the int16 limits`. Its status does not change, and
`updateResult` / `restateResult` keep the note.

Helpers: `f = pipe.probeFor(d)` is the probe file a dataset is sorted with,
and whose geometry places its bad channels in the signals step (its own, else
with `Probe.AutoAssign` the first matching probe rule, else
`Probe.DefaultProbeFile`, read at each call; `""` for none; the second output
says which: `"own"`, `"rule"`, `"default"`, `""`);
`[f, source] = EphysPipeline.fallbackProbe(cfg.Probe, d)` the same choice for a
dataset without a probe of its own, whatever its `ProbeFile` (the rule, else the
default; what `applyConfigToDatasets` sets as its `DefaultProbeFile`);
`[probe, k] = EphysPipeline.probeRule(d, subjects, probes)` the probe of the
first rule whose subject pattern (`*` and `?`, not case sensitive; `*` matches
every dataset) matches the `SubjectID` of `d`'s name, and its index (`""`, 0 for
none); `T = EphysPipeline.assignProbeRules(datasets, subjects, probes)` sets
`ProbeFile` on the datasets without one that match a rule and saves their
manifests (`Overwrite=true` also replaces a dataset's own probe, `DryRun=true`
changes nothing; a rule whose probe file is missing is skipped);
`[M, pf, why, has] = EphysPipeline.localReferenceDefault(d, cfg.Probe, cfg.Reference)`
and `T = EphysPipeline.assignLocalReferenceDefaults(datasets, cfg.Probe, cfg.Reference)`
give a probe's default local reference to datasets (see below);
`[st, note] = EphysPipeline.probeStatus(probe, d)` how that probe fits the
dataset (`ok`, `no probe`, `probe file missing`, `probe-channel mismatch`);
`run = pipe.activeRun(d)` a Kilosort4 run of the dataset in `PriorRuns` or
`LaunchedRuns` that is queued or still going (`[]` when none); and
`f = pipe.exportExtractFiles(d)` the extract files the Export step reads (with
`Signals.SeparateFiles` and a non-empty `Export.Signals`, only those signal
types' files).

#### A probe's default local reference

A local reference map belongs to a dataset, but a probe can have a default
that datasets without a map of their own take: `Reference.LocalDefaultProbes`
names the probe files and `Reference.LocalDefaultMaps` gives each one's map as
one line of text, the groups separated by semicolons, each its reference
channel, a colon and its channels (`EphysDataset.localReferenceText` writes it,
`parseLocalReferenceText` reads it). The map is on the probe's channels:
channel `c` is chanMap value `c-1`, as on a recording of every channel.

```matlab
cfg.Reference.Local = true;
cfg.Reference.LocalAutoAssign = true;
cfg.Reference.LocalDefaultProbes = "C:\probes\H3_64ch.json";
cfg.Reference.LocalDefaultMaps   = "17: 1-32; 49: 33-64";   % one reference per shank
```

`[M, pf, why, has] = EphysPipeline.localReferenceDefault(d, cfg.Probe, cfg.Reference)`
is the map dataset `d` would take: `pf` is the probe the steps use for it
(`probeFor`), `has` is true when a default names a file of that name (the
folder may differ), and `M` is the default moved onto `d`'s own channels,
matched by hardware number (`EphysDataset.recordedProbe`,
`translateLocalReferenceMap`), so a recording with channels disabled at
acquisition gets the channels it recorded. `M` is empty, and `why` says why,
when the probe has no default, cannot be read, or `d` did not record a
reference channel of it.
`T = EphysPipeline.assignLocalReferenceDefaults(datasets, cfg.Probe, cfg.Reference)`
sets the map (and `LocalReferenceProbe`) on each dataset that has none and
whose probe has a default, and saves its manifest; a dataset's own map is never
replaced, and `DryRun=true` changes nothing. `T` has a row per such dataset:
`Dataset`, `Probe`, `Map` (its text), `Status` (`"assigned"`, `"would
assign"`, or why not) and `Saved`. With `LocalAutoAssign` on, `run()` calls it
on the selected datasets once its checks pass (not in a dry run) and logs each
one, and the plan checks such a dataset with the map it would take; the app
calls it on every Scan, and the standalone script before its steps.
`key = EphysPipeline.localReferenceKey(d, probe)` is each of `d`'s channels as a
chanMap value of `probe`, through which maps move between recordings.
`configHash` leaves `LocalAutoAssign` and the defaults out: only a dataset's
own map decides its outputs.

**Artifact cache.** `artifactIntervalsFor(d)` returns the intervals for a
dataset: manual periods always, automatic detections when `Artifacts.Enabled`.
Automatic detection streams the whole recording, so its result - the
automatic detection alone - is cached in
`<outputFolder>/<Name>_artifacts.json` (schema in
[file-formats.md](file-formats.md#artifact-cache)), keyed by a fingerprint of
what decides it: the detector settings, the common reference (the `Reference`
section, as the dataset's `ArtifactConfig` carries it) and the
channels it is taken over, `ExcludeChannels`, the recording files and, while ICA
removes components, the model and the components ([ICA denoising](#ica-denoising)). A cache
with a different
fingerprint is recomputed, and `artifactIntervalsFor(d, report, Refresh=true)`
recomputes it whatever is kept. The fingerprint is one function,
`fp = EphysPipeline.artifactFingerprint(acfg, d)`, of the dataset
`ArtifactConfig` a config detects with (`acfg = EphysPipeline.detectionConfig(cfg)`)
and the dataset as it stands (it returns `d.detectionFingerprint(acfg)`, the
same key the dataset's own reads use); it reads nothing, so `artifactIntervalsFor` first
settles the reference's left-out channels (`EphysDataset.prepareReference`).
Each detection `artifactIntervalsFor` makes or reads is also handed to the
dataset (`d.holdDetection(auto)`): with **Detection** placed before a step
that acts, the dataset's reads fill those periods at its place
([Where the automatic detection reads](EphysDataset.md#where-the-automatic-detection-reads)),
and take them from there without detecting again.
`[ok, match, iv] = EphysPipeline.cachedDetection(cfg, d)` asks the cache without
detecting, writing or changing anything: `match` is true when
`<Name>_artifacts.json` holds a detection with the fingerprint `cfg` gives for
`d` (the current settings would detect the same periods; `iv` is that
detection), false when there is no file or it was made with other settings.
`ok` is false when that cannot be known without reading the recording:
automatic detection is off in `cfg`, a common reference is on while the
dataset's `ReferenceExcludeSource` is `""` (the first referenced read suggests
the channels it leaves out, which the fingerprint holds), or the dataset's
sample count is not known. With `Preview=true` automatic detection counts as
on whatever `cfg` says, as the Artifacts tab's preview detects. A fourth
output, `[ok, match, iv, summary] = ...`, gives on a match what the detection
found as `EphysDataset.analyzeArtifacts` reports it (settings, per-channel
counts, the intervals), from the file's `summary`; `[]` for a file written
before the summary was kept. The Visualize tab uses it to say whether the last
run's periods are those the current settings find, and the Artifacts tab to
show a matching detection without reading the recording. The precompute after
a copy ([`SessionPrecompute`](../pipeline/SessionPrecompute.m)) fills the
cache ahead of curation. The bounds moved by hand on the Artifacts tab
(`d.ArtifactAdjustments`, applied with `EphysDataset.adjustArtifacts`) and the
manual periods are applied on every call, so moving a bound or marking a
period needs no new detection; the cache keeps the detection as found. A detection is also kept for the rest of
the run (`reused`), so the steps that need it detect once even with
`CacheIntervals` off. `[key, fp] = EphysPipeline.detectionKey(cfg, d)` is the
key it is kept under (the dataset's folder and `fp`, the fingerprint of
`detectionConfig(cfg)` with detection on). `artifactIntervalsFor(d, report,
Always=true)` detects, and keeps the detection in the cache file, whatever
`Artifacts.Enabled` and `CacheIntervals` say, as with both on; the dataset's
`ArtifactConfig` stays the config's own, so its ICA fit after that is the one
a run with the config makes. The precompute after a copy uses it. `ApplyToSorting` / `ApplyToSpikes` / `ApplyToSignals`
decide whether the automatic detections reach those steps (manual periods
always do): each step calls `[iv, source] = artifactIntervalsForStep(d,
applyAuto, report)`, which is `artifactIntervalsFor(d, report)` when
`applyAuto` and the manual periods alone (`source` `"manual"`) otherwise.
Sorting erases the periods in its `.bin`, Signals (with
`Signals.BlankArtifacts`) in the amplifier data before it derives LFP / MUA /
SPIKE, and Spikes erases them before detection (`Spikes.ArtifactMode`
`"erase"`) or rejects the events inside them (`"reject"`).

**Cancel.** `pipe.cancel()` makes the next progress notification throw
`EphysPipeline:Canceled`. The current dataset is marked `canceled` (its
output is written atomically, so nothing half-done is left behind), the
remaining rows are `not run`, and `run()` returns normally.

#### ICA denoising

With `ICA.Enabled`, every step that reads a dataset's recording first takes
that dataset's chosen ICA components out of it, before the local and the
common reference (the method, the measures and the limits are in
[ICA denoising](EphysDataset.md#ica-denoising)). The components are the
dataset's own, in its manifest (`ds.ICARemove`); the model they belong to is
fitted once per dataset and kept in `<Name>_ica.mat`. The config says only how
the model is fitted and who chooses the components.

**The model.** The first step of a run that reads a dataset (the artifact
detection, the sorting `.bin`, spike detection or a signal that takes ICA)
first calls `worked = prepareICAFor(d, report, span)`: `EphysDataset.prepareICA`
with the step's progress, so the fit shows as that step's own (as the weighted
CAR's state does, see [Progress events](#progress-events)). It fits the model on
a sample of the recording, or reads `<Name>_ica.mat` when the file matches,
and, with `Selection` `"auto"`, picks the components of a dataset never
reviewed. The model covers the channels every step keeps (all but the channels
excluded on the Probe tab and the bad channels, which are settled
first); the others pass through unchanged. `worked` is true when the model was
fitted there, and the caller's progress then goes on after `span`. The log
says

```
[ica] <Name>: ICA model over 61 channel(s), 61 component(s) (picard; fitted in 94.3 s, kept in <Name>_ica.mat)
[ica] <Name>: removes component(s) 1,4 (chosen by hand)
```

the first when the model was fitted or read (`picard on the GPU` for a model
fitted there, `ICA.Device` `"gpu"`), the second when the choice is new
or changed (`(suggested)` for the rules' pick, `removes no component (none
chosen)` for a dataset with none). The signals step adds `[signals] <Name>:
ICA denoising (...), taken out of LFP, MUA first`, and its dry run says `LFP+MUA ICA denoised`.
`<Name>_ica.mat` is reused without a fit while its fingerprint matches: the
recording files, rate, sample count and channels fitted, and `Method`,
`NumComponents`, `FitHighpassHz`, `FitSegmentSec`, `FitSamples` and `Tolerance`
(only when it is set: not `NaN` and not the method's own, 1e-7 for Picard or
1e-6 for RICA, which fits the same model; so the models fitted before it
existed are kept, and typing the method's own in changes nothing),
`Groups` while it is `"shank"`, with the probe's path and each channel's shank,
and `FitLowpassHz` while it is not 0.
`MaxIterations`, `KeepUnconverged`, `Device`, `TaperUm`, `Selection`, `LineHz` and the
suggestion rules are not in it: changing them keeps the model (its measures stay
as they were taken; a fit stops where it converges, so the iteration limit
decides only whether a slow fit fails; the CPU and the GPU fit the same model to
rounding). The one exception is a model kept though its fit did not converge
(`KeepUnconverged` on): it is reused only while that stays on and `MaxIterations`
is the limit it ran under, and is fitted again otherwise. The model's key
(`ICAModelKey` on a dataset: the key of the model its choice was made on,
`""` when there is no choice) is a hash of that fingerprint and of the model
itself (the channels fitted, the number of components and a digest of the
unmixing matrix). A model fitted again (the file deleted, `Refresh`, another
machine or MATLAB release) keeps its key, and the choice made on it, only if it
reproduces the model; any other refit has a new key and voids the choice
(components are numbered per model; the warning
`EphysDataset:prepareICA:ChoiceVoided`).

**Choosing the components.** With `Selection` `"manual"` a dataset must be
reviewed before a run takes it: its components are picked in the app's **ICA
components...** window, or set from a script (below). Until then the plan says
`error: ICA` on its rows and stops the run, a dry run included. A choice a
refit voided leaves the dataset not reviewed again. With `"auto"` the
suggestion rules decide for a dataset never reviewed, on its first read, and
the pick is saved in its manifest as `suggested`; a voided suggestion is
suggested again. A choice made by hand is kept, but when a refit voids it,
no suggestion replaces it: nothing is removed, the plan says `error: ICA`, and
the dataset waits until a person reviews it. The steps that write
(the sorting `.bin`, spike detection, artifact detection, the signals) check
before the fit and again after it, and stop before writing anything
(`EphysDataset:ICA:Problems`); the app's preview and the noise levels
(`analyzeArtifacts`, `noiseLevels`) do not stop. `ds.ICARemoveSource` is `""`
(never chosen), `"suggested"` or `"manual"`.

**Signals.** A signal takes ICA while its `Signals.<TYPE>_ICA` is on, the
dataset removes components and the signal is derived; the others are derived
from the recording as stored. When a signal takes the reference but not ICA
while another takes ICA, `deriveSignals` reads the recording a second time for
it (its progress names that read). Without such a pair the recording is read
once, as without ICA.

**When outputs turn stale.** While `ICA.Enabled` is on, the `options_hash` of
the sorting and the spike detection also holds the fit options (`Method`,
`NumComponents`, `FitHighpassHz`, `FitSegmentSec`, `FitSamples`, and `Tolerance`
while it is set, not `NaN` and not the method's own, so the outputs made before
it existed stay current and typing the method's own in leaves them current; the
same options as the model's fingerprint, `Groups` among them while it is
`"shank"` and `FitLowpassHz` while it is not 0; not `MaxIterations`, `KeepUnconverged` or
`Device`: a model kept though it did not converge has a key of its own), the dataset's
`ICAModelKey` and its `ICARemove`, and the taper while `TaperUm` is above 0
(its width and the probe's site positions, `icaTaperKey`; a new taper or probe
makes the outputs stale); the signals' holds them only while a derived
signal takes ICA (its `<TYPE>_ICA` ticks too), or when the artifact periods it
erases were detected on the denoised recording. An export follows its signals
file's hash. The ICA part is in the hash whenever ICA is on, even when nothing
is removed, so turning ICA on marks the outputs made before as `exists: stale
(options changed)`, as does changing a fit option or a dataset's components.
`Selection`, `LineHz` and the `Suggest_*` rules are not hashed, since the
components they lead to are. While ICA is off none of it is hashed, so the hash
is what it was before ICA existed: outputs made without it are current, and
turning ICA off again brings back the hashes they were made with.

**Artifact cache.** While ICA is on and the dataset removes components, the
fingerprint of `<Name>_artifacts.json` holds the model's key and the
components removed, so a cache made without ICA, or with other components, is
detected again. The other ICA settings decide only the model, whose key holds
them. `cachedDetection` reports `ok` false (it cannot know without reading
the recording) while ICA is on and the dataset's components were never chosen.

**Generated scripts.** The standalone script carries the `ICA` section while
ICA is on (the `ICA` field of `artifactConfig` and of `stepOptions`, so it
records and compares the same hashes). When the Sorting or Spikes step is on,
or a Signals step that takes ICA (or erases periods detected on the denoised
recording), it runs, before any step, `EphysPipeline.requireICA(d)` on each dataset, which stops with the same
message as the plan's `error: ICA`, then `d.prepareBadChannels(); d.prepareICA()`
(the model, fitted or read, and with `Selection` `"auto"` the suggestion), then
`requireICA` again. With ICA off nothing of ICA is written but the config
listing. Kilosort4's own `do_CAR` depends on the `Reference` alone, with or
without ICA: only a common reference turns it off.

**From a script.** Enable ICA in the config, fit each dataset's model, set its
components and run:

```matlab
cfg.ICA.Enabled   = true;                    % fit once per dataset, remove the chosen components from every read
cfg.ICA.Method    = "picard";                % or "rica": nothing to install
cfg.ICA.Selection = "manual";                % "auto": the suggestion rules decide for datasets never reviewed
pipe = EphysPipeline(cfg);
D = pipe.Project.Datasets;
tagged = D(arrayfun(@(d) any(strcmp(d.Tags, 'cohort-3')), D));   % the cohort-3 recordings
for d = tagged
    st = d.prepareICA();                     % the model, fitted once and kept in <Name>_ica.mat (it can take minutes)
    disp(table((1:st.nComponents).', st.measures.varShare, st.measures.breadth, st.measures.carCorr, ...
        VariableNames=["Component" "VarShare" "Breadth" "CarCorr"]))
    d.ICARemove       = [1 4];               % the components you picked: those that are noise
    d.ICARemoveSource = "manual";            % reviewed
    d.ICAModelKey     = st.key;              % the model they were chosen on
    d.writeManifest();                       % kept in the manifest's ica block
end
disp(pipe.plan())                            % no "error: ICA" left for the tagged datasets
R = pipe.run();
```

Set the three properties in that order (`prepareICA`'s help gives the recipe):
the key ties the choice to the model whose numbering it uses. `st.measures` holds one value per component (`varShare`, `breadth`,
`kurtosis`, `lineRatio`, `carCorr`, `artifactRatio`, `spikeBand`); `icaSuggest(st,
rules)` returns what the rules pick, and `icaSpikeLike(st)` the components that look like a
neuron (on few channels, most of their power at 300 Hz to 6 kHz). The numbers belong to this model: a
refit with other settings voids them.

### Analysis step

`runAnalysis` loads the analysis config when the step runs
(`analysisConfig`: `loadAnalysisConfig`, then `Source` =
`analysisSource(cfg, keys)` of the selected datasets), so what the
[analysis app](EphysFigGenApp.md) saved last is what runs. An
`EphysAnalysisRunner` scans the project root again, keeps those keys and also
looks for each dataset's outputs in `outputSearchDirs`. Each dataset's
outputs are read first (`loadAnalysisSource`): one that cannot be read, or a
key the scan does not find, is an `analysis` row with status `error`, and
the others still run. `run(Export=Analysis.Figures,
Report=Analysis.Report)` then draws every enabled
[figure](EphysAnalysisConfig.md#figures) on every dataset (a version 1 config
is migrated as it is loaded, so its plots run as figures):

- one row per dataset and figure, step `analysis:<figure id>`: `done` (`Output`
  the files written, a page per observation), `skipped` (`Message`: why the dataset
  cannot have it, `figureSkipReason`), `error` or `canceled` (the dry run's `Note`
  reads `figure of <unit | channel | dataset>`). The enabled [session
  figures](EphysAnalysisConfig.md#session-figures) (figures drawn across the
  datasets) run too, once, after the datasets: step `analysis:<figure id>`,
  `Dataset` `sessions: <label>` (`sessions: all`, or the subject or trial group),
  `Output` the files written in the sessions folder. The dry run lists each as one
  row (step `analysis:<figure id>`, `Dataset` `""`, `Output` the sessions folder
  for the first dataset, `Note` `figure of a <unit | channel | dataset> across N
  dataset(s)`, or `across its N listed dataset(s)` with `sessions.datasets "list"`),
  and the log's counts include them;
- with `Report`, one `analysis:report` row per report: `Dataset` `""` for one
  report over every dataset, else the dataset (`Report.PerDataset`), `Output` its
  own report, also when two datasets have the same name. After a
  cancel, the report over every dataset is not written (`canceled`).

The runner also writes its own run record,
`<report folder>/analysis_runs/<runId>_<name>.json`. A dry run reads the
analysis config and lists `analysisTargets` as `dry run` rows; it draws and
writes nothing. The step needs the repository's `analysis` folder on the
path; the rest of the pipeline never does.

### Copying the outputs elsewhere

The `Transfer` section copies, or moves, each dataset's outputs to another
folder while the pipeline runs, for instance from a fast local disk to the
share where the analysis happens. It is not a step: it follows the steps.

```matlab
cfg.Transfer.Enabled = true;
cfg.Transfer.Destination = "S:\ANALYSIS\EXTRACT";
cfg.Transfer.When = "step";          % each output as soon as its step has written it
cfg.Transfer.IfExists = "version";   % an earlier copy stays: this run's go to <session>_v2
R = EphysPipeline(cfg).run();        % waits for the copies at the end (TransferWait)
```

**Where the files go.** A dataset's files go to `<Destination>/<key>`, its
recording folder below the project root (`EphysPipeline.transferKey`: the
`DatasetKey`, such as `SUBJ-ID-1255/SUBJ-ID-1255_260916_110907`; the name
for a recording at the root itself), so the copies have the raw data's
subject/session folders whatever `Project.OutputRoot` is. A file keeps its
path below the dataset's output folder (`kilosort4/params.py`,
`analysis/...`); one written elsewhere (a step's `OutputDir`) keeps its name.
A folder is copied with its subfolders, without hidden ones (phy's `.phy`
cache).

**What is copied** (`transferOutputs`): the `Output` of each Results row of
a dataset whose status is `done`, or `skipped` because the output is there
already (`Overwrite` off, `Sorting.SkipExisting`), for the steps
`behavior:file`, `artifacts` (the cache), `sorting` (the sort folder, never
the `.bin`), `signals`, `spikes`, `export:nwb` and the analysis's
per-dataset `analysis:<figure>` / `analysis:report`. A `launched` or `queued`
background sort is copied once its status file says it has finished; one
that fails or is stopped is not (`skipped`). The dataset's manifest
(`<Name>_manifest.json`, in its recording folder) goes last and is never
removed. The probe check, the session association, the analysis report
over every dataset and the run record name nothing to copy.

**When.** With `When = "step"`, each row's outputs are queued as the row is
recorded (`addResult`), so a dataset's signals are copied while the next
dataset is processed; `progress()` polls the transfer twice a second at
most. With `"run"`, they are all queued once the steps are over. Either way
the transfer is closed when the run ends: no more batches. A batch copied
before then is looked at once more, and files it copied that changed since
(say `quality_metrics.json`, which Export can write into the sort folder),
or that appeared in a folder it copied, are copied again in a batch of their
own.

**If the folder is there** (`IfExists`):

| `IfExists` | When `<Destination>/<key>` holds anything |
| --- | --- |
| `"version"` (default) | the run's copies of that dataset go to a new version folder, `<key>_v2` (`_v3`, ...: the first free one), decided at its first batch, so the earlier copy stays as it is and this one stays whole |
| `"overwrite"` | the files already there are replaced (robocopy leaves one with the source's size and time) |
| `"skip"` | the files already there are left as they are; only the missing ones are copied. A file this run copied itself and that changed here since is copied again |

Files in the folder that the run does not copy are never touched. A
version folder still reads as the dataset: `EphysProject` over a copy (no
recordings) names the dataset of `<session>_v2` `<session>`
(`EphysProject.outputFolderName`), so its files are found and its units
labeled as the first copy's, and `DatasetOutputs(folder)` does the same; its
key keeps the folder's name, so both copies are datasets of their own.

**Move.** `Method = "move"` copies and checks first, then, once the run is
over (the transfer closed: nothing reads or rewrites the outputs any more),
removes each copied file here that has not changed since it was copied. A
file another program has open stays, and the message counts it as not
removed. So does a file whose destination is that same file under another
name (the destination is the output folder itself, reached through a mapped
drive or its `\\server` path): there is no second copy, so nothing is
removed. The manifest stays. A sort folder that has gone this way becomes the dataset's
sorting folder (`EphysPipeline.repointMovedSort`: `SortingDir`, saved in its
manifest), so the units are read at the destination from then on.

**Checks.** Each copy must have its source's size and modified time (to
2 s); with `Verify = "hash"` the SHA-256 of each source and copy must match
too (both are read once more). A batch with a file that fails is `failed`
and keeps what was copied; before a job starts, the free space at the
destination is checked.

**In the background.** The copying runs outside MATLAB in
[`copy_engine.ps1`](../pipeline/copy_engine.ps1) (robocopy, `/Z`, 8
threads; as `copySessions` copies sessions), one job at a time; MATLAB only
reads its progress and checks what it copied. The job folders are those of
`copySessions` (`%LOCALAPPDATA%\ephys_analysis\copy_jobs`), so a session copy
sees a folder a transfer is writing. Windows only (`platformSupport("copy")`).

**Results.** Each dataset has one `transfer` row, `Output` its folder at the
destination, restated as its batches go (`OutputTransfer.statusOf`):
`queued`, `waiting` (for a background sort, also one that has not started
yet because every slot is taken), `copying`, `copied` (a move,
removed once the run is over), `done`, `error`, `canceled` or `skipped`.
With `TransferWait`, `run()` waits for the transfer (logging where it is
every 30 s) before it writes the run record; without it (the app), `run()`
returns and the copies go on as long as something polls the transfer:
`pipe.Transfer.poll()`, or `pipe.Transfer.wait()`.

**OutputTransfer** ([`OutputTransfer.m`](../pipeline/OutputTransfer.m)) is
the transfer itself, usable on its own:

```matlab
X = OutputTransfer("S:\backup", Method="copy", IfExists="version", Verify="size");
X.add("SUBJ1/SUBJ1_260101_120000", ["D:\out\rec\rec_spikes.mat" "D:\out\rec\kilosort4"], ...
    Base="D:\out\rec", Dataset="rec", Label="outputs");
X.close();       % no more batches (a move removes what it copied from now on)
X.wait();        % poll until done; X.poll() advances without waiting
disp(X.table())  % Key, Dataset, Label, State, Message, DestDir, Files, Bytes
```

| Method | Does |
| --- | --- |
| `add(key, paths, Base=, Dataset=, Label=, Keep=, WaitFor=, Since=, OnMoved=)` | queue a batch (`Keep`: copied, never removed; `WaitFor`: a sort's status file, `Since`: when that sort was started or queued, `NaT` for one already going; `OnMoved(folder, newFolder)`: once a move has taken a folder's files) |
| `poll()` | read the engine's progress, check a finished job, queue the batches whose sort has ended, start the next job; once closed, look at earlier batches again and remove what a move copied. Never waits |
| `close()`, `cancel()`, `wait(LogEvery=30)` | no more batches; stop (the job in flight stops between files, what it copied stays, a move removes nothing more); poll until done |
| `skipSort(resultsDir, why)` | the queued sort writing into that folder will not run: skip the batches waiting for it |
| `progress()` | `Phase`, `Fraction`, `BytesDone`, `BytesTotal`, `Batches` (`[finished total]`), `Waiting`, `Failed`, `Current`, `Message` |
| `statusOf(key)` | `[status, message, folder]` of one dataset, for a result row |
| `datasetFolder(key)`, `OutputTransfer.versionFolder(dest, key, ifExists)` | where the transfer puts, or a new one would put, a dataset's files |

`ProgressFcn(info)` hears `progress()` as the copy moves, `BatchFcn(batch)`
each batch that changes state, `LogFcn(msg)` a line per batch queued and
ended.

**Scripts.** The compact script calls `pipe.transferOutputs()` after its
steps (the step methods record the rows it copies); the standalone script
ends with an `OutputTransfer` section that copies what its steps wrote, once
they are all done.

### Background Kilosort4 runs

With `Sorting.Execution = "background"`, at most `Sorting.MaxConcurrent`
(default 1) Kilosort4 processes run at once, so a batch does not overload the
GPU. A SpikeInterface sorter's runs (`Sorting.Sorter`) take the same slots,
and go the same way through what follows, but for the GPUs: each is given
the cores divided among the runs at once (`n_jobs`). A dataset with a run of
either kind queued or going is skipped (`activeRun`), since both sort its
`.bin`. For each dataset, `runSorting` writes the run files first
(`Launch=false`): the `.bin` and `settings.json`. Then it waits until a slot is free and starts the run
with [`launchSorting`](EphysDataset.md#running-kilosort4). The next dataset's
files are therefore ready while the current runs sort. A slot frees when a
run's `ks4_status.json` says it is done or failed, or its process has exited
without writing one
([`EphysDataset.sortRunState`](EphysDataset.md#running-kilosort4)). Runs listed
in `PriorRuns` take slots too (queued ones do not); the app passes the runs it
is still following, and a dataset with a run there that is queued or going is
skipped. While it waits, the step reports `waiting for a free Kilosort4
slot (N at a time): R running, F finished, W still to start`, and `cancel()`
stops the wait. The dataset it was waiting to start and the rest are marked
`canceled`, and runs already started carry on. The step returns once the
last dataset has started, so a later step in the same run overlaps only the
last runs. The `artifacts` step before it overlaps them all
([below](#with-the-artifacts-step)). Blocking runs always go one at a time.

**GPUs.** `Sorting.Devices` lists torch devices to share out, such as
`["cuda:0" "cuda:1"]`. Each background run gets the device the fewest
running runs use, the first listed on a tie, so two runs at once on a
two-GPU machine get one GPU each. The device goes to the driver as
`--device` and overrides a `torch_device` in `KS4ExtraJSON`. Blocking runs
use the first device. Empty (the default) leaves the choice to Kilosort4,
which takes the first GPU. With more devices than `MaxConcurrent`, the
extra ones stay idle, and validation warns. With two or more runs at once and
no more than one device, they all share one GPU, and validation warns too.

**Queued.** With `QueueFcn` set, `runSorting` starts no background run
itself and never waits for a slot. It writes each dataset's run files, calls
`QueueFcn(d, res)` with the prepared result, and records the row as `queued`.
The owner of `QueueFcn` starts each run later with
`d.launchSorting(res, Wait=false, Device=...)` when a slot frees, and can
restate the row with `updateResult`. The step returns once the last
dataset's files are written, so the steps after it start at once. The app
uses this for its **Queue the waiting runs** option.

#### With the artifacts step

When a `run()` has both the `artifacts` and the `sorting` steps and the
sorting runs in the background (`EphysPipeline.overlapSorting(cfg, steps)`:
`Execution = "background"`, not `Sorting.DryRun`, not a dry run), the two
steps go dataset by dataset instead of one after the other
(`runSorting(Artifacts=true)`). For each dataset its artifacts are found
(its `artifacts` row, as `runArtifacts` records it), then its `.bin` and run
files are written and its run starts. The first dataset therefore sorts
while the next datasets' artifacts are found, and sorting no longer waits
for the detection of every dataset. The log names the two steps together
(`--- steps: artifacts + sorting, dataset by dataset ...`); each still has
its own result rows and progress events.

A run that finds every `MaxConcurrent` slot taken is not waited for: it is
held, its row `queued` (`waiting for a free Kilosort4 slot`), and the next
dataset's artifacts are found meanwhile. Held runs start in dataset order as
slots free, checked between datasets and every 2 s while the step reports
progress; each row then says `launched`. Several `.bin` files can wait on
disk at once this way. Once the last dataset's files are written, the step
waits for slots for the runs still held, as above. A cancel drops the held
runs (rows `canceled`, `canceled before launch`) and gives up their sort
locks, so another session can sort those datasets; runs already started carry
on. With `QueueFcn` set, nothing is held: each prepared run is handed over
as soon as it is ready. Blocking runs hold MATLAB while they sort, so with
`Execution = "blocking"` the steps go one after the other.

**The `.bin` on a worker.** Writing a dataset's `.bin` (the whole recording,
its artifact periods erased) is most of what its sort waits for before it
can start. With `Parallel.Enabled` as well, the detection does not wait for
it either: each dataset's `.bin` is written on a worker of the process pool
(`EphysDataset.writeSortBin`, through `parfeval`; the open pool, else a new
one), and the next dataset's artifacts are found while it is written. The
log says `<name>: its .bin is written on a parallel worker; Kilosort4 starts
once it is there, while the next datasets go on`. The sort lock is taken
first, on the client. When the worker is done (checked between datasets and
every 2 s, as for held runs), the `.bin`'s record goes into the dataset's
`Processing.bin`, its run files are written
(`runKilosort(..., BinWritten=true)`, which does not write the `.bin` again),
and the run starts, is held or is handed to `QueueFcn` as above. Its
`sorting` row is added then, so it can come after later datasets'
`artifacts` rows. Once the last dataset's artifacts are found, the step waits
for the `.bin` files still being written. A failure on the worker is the
dataset's `error` row with the worker's message; a cancel stops the writes
still going (rows `canceled while its .bin was written`; `toBin` keeps no
partial `.bin`). Without the Parallel Computing Toolbox, or with a thread
pool open, each `.bin` is written before its run starts, as with `Parallel`
off. The worker and the next dataset's detection read the disk at once.

`EphysDataset.stopSortRun(statusFile)` stops a background run that is going:
its status becomes `"canceled"` and its slot frees.

`[free, device] = sortingSlot(runs, maxRunning, devices)` checks for a slot
without waiting (`runs` is a struct array with `statusFile` and `device`,
such as `LaunchedRuns` or `launchSorting` results). `device =
waitForSortingSlot(runs, maxRunning, Devices=...)` waits for one. The
standalone script uses them the same way:

```matlab
launched = [];
for d = datasets
    res = d.runKilosort(ExtraSettings=ks4, Launch=false);   % the run files
    device = waitForSortingSlot(launched, 2, Devices=["cuda:0" "cuda:1"]);
    res = d.launchSorting(res, Wait=false, Device=device);
    launched = [launched, res];
end
```

### Progress events

`ProgressFcn(evt)` is called with a struct:

| Field | Meaning |
| --- | --- |
| `step` | the step name (`probe` ... `analysis`, as in `StepNames`) |
| `dataset` | the dataset's name; `""` when the step is starting |
| `index`, `count` | the dataset's place in the step's selection; `index` is 0 when the step is starting |
| `done`, `total` | how far that dataset is (`done / total`, 0 to 1) |
| `message` | what is being done (`starting`, `detecting: <file>`, `nwb: exporting`, ...) |

A step is therefore `(max(index, 1) - 1 + done / total) / count` done, and
that fraction only grows while the step runs. `run()` sends one event with
`dataset = ""`, `index = 0` and `message = "starting"` as each step starts,
so every step is seen to begin, including those that report nothing else;
after `cancel()` it sends none, and the step records its datasets as
`canceled` instead. Every step also reports each dataset as it begins it.
Artifact detection that Sorting, Signals or Spikes needs (no valid cache)
reports as that step: it fills the first half of the dataset's share, and the
sort, the derivation or the spike detection the second. The ICA model's fit
reports within the dataset's share too (see [ICA denoising](#ica-denoising)). The
app turns these fractions into a time left with `ProgressClock` (pipeline/,
`update(fraction)` gives *about 3 min left*, after 1% and 5 s, smoothed), which
every time left in both apps uses. Export reports as `export` (the result row is `export:nwb`). Analysis reports as `analysis`:
reading the config and each dataset's outputs at 0, then the figures
sharing each dataset's share (`figure <id>`). A
direct `artifactIntervalsFor(d)` reports as `artifacts`, dataset 1 of 1; its
optional third argument `report(done, total, message)` sends the detection's
progress elsewhere.

### Parallel execution

With `Parallel.Enabled`, the two steps that stream the recording chunk by
chunk — `artifacts` (`artifactIntervals`) and detection in `spikes`
(`detectSpikes`) — process their chunks on a **process pool**: the open pool
when there is one, otherwise a pool started with as many workers as the cap
below. The signals and export steps are unaffected: signals holds the whole
recording in memory and its filters are already multithreaded, export is file
bound. Sorting is an external Python process, but when it goes dataset by
dataset with the artifacts step in the background, each dataset's `.bin` is
written on a worker of the pool while the next dataset's artifacts are found
([The `.bin` on a worker](#with-the-artifacts-step)). An artifact detection that
Sorting or Signals runs for want of a cached one goes through the same
`artifactIntervals` call, and so uses the pool. A step's result is
**identical** with and without the pool, so the artifact cache is shared
between modes and a spikes file differs only in `detection.options.UseParallel`.

The number of chunks in flight is derived from memory in one place
(`parallelChunkPool`): each chunk costs about five (artifacts) or six (spikes)
copies of one double-precision chunk, and the cap is
`floor((available − reserve) / perChunk)`, then `min` with `MaxWorkers` and the
pool size, with `reserve = max(2 GB, 10 %)` kept for the client. On a 32 GB
machine with 60-second, 64-channel files that is four or five workers whatever
the pool size. Progress is reported on the client as chunks finish, so the bars
behave as in a serial run, and **Cancel** takes effect after the chunk in
flight: the outstanding chunks are canceled and nothing is written. When the
pool cannot be used — no Parallel Computing Toolbox, a chunk whose sample count
is unknown, a thread pool open instead of a process pool, memory for fewer than
two workers, or `MaxWorkers` 1 — the step runs serially and warns
`EphysDataset:<method>:SerialFallback` with the reason. The pipeline never
deletes a pool.

What to expect: each chunk is read by its worker, so several workers read the
disk at once. On an internal SSD the steps scale with the worker cap; on a slow
external disk concurrent reads can be no faster than one, so compare the
`Seconds` column of `Results` before relying on it. The spike detector's
workers read the context before their chunk as one short window
(`readWindowUV`, which every built-in reader supports), not the whole
preceding file; only a `Files` list that skips or reorders files makes them
read the previous listed chunk.

---

## EphysPipelineScript

```matlab
txt = EphysPipelineScript.compact(cfg, ConfigFile="D:\EPHYS\pipeline.json", File="run_subj1.m");
txt = EphysPipelineScript.standalone(cfg, File="run_subj1_standalone.m");
```

| Form | Contents |
| --- | --- |
| `compact` | loads the JSON config, builds an `EphysPipeline`, calls `checkRun()` (`run()`'s checks: a config error or a blocking plan row stops the script) and prints the plan, gives the datasets their probe's default local reference as `run()` does (with `Reference.LocalAutoAssign`), then one `pipe.<step>()` line per step. Disabled steps are written commented out. Override hints for the output root, the selection, the execution mode and the background runs at once are included as comments. Keep the config file next to it |
| `standalone` | every parameter written out as MATLAB literals, in `%%` sections; builds `EphysProject`, selects datasets by key, `refresh()`es them, pushes `ArtifactConfig` and `TrialConfig` onto them, and calls `artifactIntervals`, `runKilosort`, `toMat`, `spikesToMat`, `exportNWB` and the Epsych2 functions directly. Each step does what the runner's does: the behavior step pairs and approves trials as `checkBehavior` does, the default probe is used without being assigned (unless `WriteDefaultToManifest`), for sorting and to place the derived signals' bad channels, and the export passes `exportNWB` the extract files of `Export.Signals` only (it reads them, the units and their quality metrics itself). The Analysis step carries the analysis config as its JSON (as it was when the script was written; when it cannot be read then, the script loads the file), points it at the datasets above and runs `EphysAnalysisRunner`, leaving out a dataset whose outputs cannot be read. Signals, Spikes and Export keep or write again an output by the runner's rule (`Overwrite`, `OverwriteStale`; `EphysPipeline.outputDecision`) and record the same options hash, so a run of the script and a pipeline run judge each other's files. The runner's cache of artifact detections and its plan checks are left out. It never builds an `EphysPipeline`, only its static helpers, so it documents exactly what a run does and needs no config file. The config JSON is embedded in the header comment |

Both scripts write to separate output folders when their config does. In
[`test_EphysPipelineScript`](../pipeline/test_EphysPipelineScript.m) the two
produce identical `_spikes.mat`, `_behavior.mat` and (with a Python that has
pynwb and nwbinspector) `.nwb` files and `settings.json`
(timestamps and paths aside); its runs leave the Signals step off, so no
`_extract.mat` is compared.
`EphysPipelineScript.literal(v)` renders strings, string lists, numbers
(including `Inf`, `NaN`, `[]`), logicals and structs so that
`eval(literal(v))` reproduces `v`.

The GUI's **File → Generate script** menu writes either form. Each pipeline
run also saves the standalone form in the project root unless
`Project.SaveScript` is off ([Run](#run)); `standalone(cfg, Note=)` adds the
comment lines that name the run to its header.

---

## Epsych2 sessions

[Epsych2](https://github.com/dstolz/epsych2) saves one plain `.mat` per
subject and session with two variables: `Data` (a struct array, one element
per completed trial, with one field per readable parameter plus `TrialIndex`,
`TrialID`, `computerTimestamp` and `isTest`) and `Info` (the session snapshot:
`Subject`, `StartTime`, `Protocol`, `TrialTable`, ...). No Epsych2 code is
needed to read it.

| Function | Returns |
| --- | --- |
| `[trials, info, meta] = readEpsychSession(file)` | `trials = struct2table(Data)` (values as saved; response codes stay raw bit masks), `info = Info`, `meta` (`file`, `subject`, `startTime`, `nTrials`, `formatVersion`, `responseCodeField`, `parameterNames`, ...). `readEpsychSession:NotEpsych` when `Data` / `Info` are missing |
| `meta = epsychSessionMeta(file)` | the cheap summary (only `Info` is read) |
| `[Data, Info] = stitchEpsychSessions(files, OutFile=)` | several sessions of one subject joined into one, always in chronological order (by `Info.StartTime`, else the first trial's `computerTimestamp`). `Data` gains `StitchPart` (session number) and `StitchPartTrial` (row in that session); `TrialIndex` is renumbered `1..N`; a parameter some sessions lack is `[]`. `Info` is the earliest session's plus `Info.Stitch.Parts` (`File`, `Name`, `Bytes`, `StartTime`, `NTrials`, each session's own `Info`). `OutFile` also saves `Data` and `Info` (`-v7`). Refuses overlapping sessions, different subjects and already stitched files. The Copy tab uses it for [stitched sessions](EphysPipelineApp.md#stitching-epsych-files) |
| `T = findEpsychSessions(dirs, Recursive=true)` | table `File`, `Stem`, `Subject`, `StartTime`, `NTrials`, `FormatVersion`, sorted by start time |
| `match = matchEpsychSession(T, ds, Match=, MaxStartOffsetMin=)` | `"prefix"`: the recording folder name or one of its files starts with the session file stem (how Epsych2 names Intan RHX recordings; the longest stem wins, ties are ambiguous; a stem without a date must not end inside a number, so `M1.mat` is not the session of `M12_260101_120000`); `"time"`: nearest `StartTime` to the recording's `AcqDate` within the tolerance, a session whose `Subject` (when it has one) is not contained, ignoring case, in the recording's name or file names being vetoed (`M1` is not contained in `M12_...`; two animals recorded at once start sessions within minutes of each other); `"prefix-then-time"` (default). `match` has `file`, `method`, `candidates`, `ambiguous`, `reason` |

On a dataset: `ds.BehaviorFile`, `ds.readBehavior()` (the three outputs above),
`ds.behaviorStruct()` (`trials`, `info`, `meta`, `file`, `subject`,
`startTime`, `nTrials`, or `[]`), and `ds.behaviorToMat()`, which saves that
struct once as `<outputFolder>/<Name>_behavior.mat` (the behavior step does
this when `Behavior.WriteFile`). No other output carries behavior data. The
manifest records `file` (as recorded, even while it is not there), `exists`,
`subject`, `start_time` and `n_trials`.

**TDT epocs as trials.** A TDT block without an associated Epsych2 session
whose `Behavior.TrialLine` is one of its epoc stores (`"Freq"`, or the name
`Signals.LineNames` gives it) takes its trials from the epocs
(`ds.behaviorSource()` is `"epocs"`; an associated Epsych2 session always
wins). Each epoc of that store on the stream is one trial, and every other
epoc store except `Tick` is a parameter column holding the value that store
has at the trial's onset (see
[TDT Synapse blocks](EphysDataset.md#tdt-synapse-blocks)). The behavior step
pairs them with the store's own event line, which matches one to one, so the
pairing is approved automatically (`auto-approved`), and writes
`<Name>_behavior.mat` as for a session: the NWB export, the EphysDatasetBrowser and the
analysis module's grouping, filters and tuning parameters use them unchanged. The step's
association row still reports the Epsych2 outcome (`no session`,
`unmatched`). There are no response codes: a response selection raises
`selectTrials:NoRespCode`. The app's Trials tab loads and pairs them too.

### Stitching recordings

A session interrupted and restarted leaves two recordings and two Epsych2
sessions. `stitchRecordings` makes them one dataset, which every step then
reads as one recording. Only this call (or **Stitch...** in the
[pipeline app](EphysPipelineApp.md#stitching-recordings)) does it: no scan or
run stitches on its own.

```matlab
P = EphysProject("D:\Data");
i = P.findByKey(["SUBJ-ID-1_261220_143732" "SUBJ-ID-1_261220_144533"]);
S = stitchRecordings(P.Datasets(i), DryRun=true);   % checks only
disp(S.warnings.')
stitchRecordings(P.Datasets(i));
P.discover(); P.refresh();                          % lists the stitched dataset instead
d = P.Datasets(P.findByKey("SUBJ-ID-1_261220_143732_stitched"));
struct2table(d.Stitch.parts)                        % each recording: start, length, gap before it
```

| Function | Does |
| --- | --- |
| `S = stitchRecordings(datasets, DryRun=, Parent=)` | checks the recordings (datasets or folders, any order), joins their Epsych2 sessions and writes the folder `<first recording>_stitched`. `S`: `name`, `folder`, `parts`, `behavior`, `warnings`, `reused`, `written`. Intan `*.rhd` recordings only; its errors are in the function's help |
| `folders = unstitchRecordings(folderOrDataset)` | undoes it and returns the recordings' folders; deletes nothing |
| `S = recordingStitch(folder)` | what a stitched folder joins, `[]` for any other folder |

The raw files stay where they are and are read from there. The time between
the recordings is not in the rows: it is in the dataset's `Gaps` and
`Stitch` and in the [manifest](file-formats.md#dataset-manifest)'s `stitch`.
A dataset's trials are paired within each recording (`Joins`, `TrialParts`
[below](#pairing-trials-with-the-trial-line)).

### Digital-line names

Readers name digital lines by their native names (`DIGITAL-IN-04` on Intan,
`TTL4` on Open Ephys). Every events output names them by
`Signals.LabelField` (`"custom"`: Intan's custom names, such as the `InTrial`
set in RHX; `"native"`) unless `Signals.LineNames` names a line:
`LineNames = ["TTL1=Trough" "TTL4=InTrial"]` makes Open Ephys lines match the
Epsych2 names. `Behavior.TrialLine` and `Signals.InvertedLines` use the final
names. `validate()` checks the `native=name` form, that names are valid
identifiers and that no native line or name appears twice. The events cache
stores the native names, so renaming a line (the app's **Trials** tab edits
`LineNames` in place) never re-reads a recording. See
[EphysDataset → Digital-line names](EphysDataset.md#digital-line-names).

### Digital-line polarity

Readers return every digital line as its HIGH runs. `Signals.InvertedLines`
lists the lines whose TTL logic is inverted:

| Polarity | On while | Onset | Offset |
| --- | --- | --- | --- |
| normal (default) | high | rising edge: first high sample | last high sample before the falling edge |
| inverted | low | falling edge: first low sample | last low sample before the rising edge |

`digitalLinePolarity(events, invertedLines, nSamples, Fs)` does the
relabeling. An inverted line's intervals are the complement of its high runs
within the recording, so a low stretch at either end of the recording counts,
just as a high stretch there does for a normal line. It applies everywhere
events are produced: `deriveSignals` / `toMat` (option `invertedLines`, by
default the dataset's `TrialConfig.InvertedLines`, also for a hand-run
`toMat` / `deriveSignals` and `ChronuxDataset`'s derived signals;
`info.invertedLines` lists the lines inverted), and therefore the NWB export and the
EphysDatasetBrowser's epochs built from the extract; `ChronuxDataset` with `Signal="RAW"`
(`SignalOptions.invertedLines`, else `TrialConfig.InvertedLines`, with the line
naming from `TrialConfig` too); `intan2matlab`; and the trial pairing. Names a recording does not have are
ignored. The events cache (`<Name>_events.mat`) keeps the raw high runs.

### Pairing trials with the trial line

Epsych2 holds a digital line on for the duration of every trial (`InTrial`
by default; its Intan dig-in name matches the Epsych2 parameter).
`P = pairEpsychTrials(trials, events, Fs, Name=Value)` pairs each trial with
one interval of that line. It depends on nothing but the trials table and the
universal events struct:

- **Pairing.** The Epsych2 timestamps are not used. The first trial pairs
  with the first interval, the second with the second, and so on: every
  interval is taken to be one trial. When the numbers differ, the first
  `min(nTrials, nIntervals)` still pair in order and the result carries a
  warning (`countMismatch`, `warnings`, and a
  `pairEpsychTrials:CountMismatch` warning unless `Warn=false`). That happens
  when the recording was started after the session began or stopped before
  it ended, or when the line carries intervals that are not trials.
  `CutTrials=[start end]` and `CutIntervals=[start end]` drop trials or
  intervals from either end before pairing, and `DropIntervals=[k ...]`
  drops single intervals from the middle of the list (a glitch pulse on the
  line), numbered as in `P.intervals`; that is how a mismatch is resolved,
  and the only adjustment there is.
- **Stitched recordings.** `Joins` gives the first row of each recording after
  the first and `TrialParts` the recording of each trial;
  `EphysDataset.pairTrials` sets both for a
  [stitched dataset](#stitching-recordings). Each recording's trials then pair
  with its own intervals, in order, an interval that spans a join is cut
  there, the counts are compared for each recording and the timing check
  starts afresh at each join. `P.joins`, `P.intervalPart` and `P.trialPart`
  report them. The cuts still count from the start and the end of the whole
  session, so extra trials at the start of a later recording cannot be cut.
- **Timing cross-check.** Pairing by order alone cannot tell a good pairing
  from one thrown off by a glitch pulse plus a missing last pulse (the counts
  still agree, and every trial after the glitch is paired with the next
  trial's interval). When the trials have the Epsych2 `computerTimestamp`,
  it is checked against the intervals. Epsych2 logs that time once it sees
  the trial is over and starts the next trial only after that, so on the
  recording's clock a trial's timestamp falls after its own interval's
  offset and before the next trial's onset. It is not the trial's end: on
  real sessions it comes tens of ms after the offset on most trials, 1–3 s
  after it on a hit (the reward) and up to 20 s on the odd trial, so only
  those two bounds are tested. Each paired trial bounds the offset between
  the computer's clock and the recording's (`ts − next onset` to
  `ts − offset`, widened by `timingTolerance`, 0.5 s, for drift between the
  clocks); the first trial whose bounds miss those of all the trials before
  it is reported as `timingMismatch` (its row; 0 for none) with a
  `pairEpsychTrials:TimingMismatch` warning when the counts agree (with a
  count mismatch the pairing is not trusted anyway, and the check runs again
  after the cuts). A trial paired one interval too early was logged after
  the next onset it was given; one paired too late, before its interval
  ended. `timingChecked` counts the paired trials checked (a trial
  without a timestamp is skipped; 0 for a session without
  `computerTimestamp`, which is not checked: `summary` then says *timing not
  checked*).
- **Intervals at the recording edges.** An interval that begins at the first
  sample or ends at the last sample (`NumSamples`) is partial: the line was
  already on when the recording started (during a trial, or before Epsych2
  had set the line to its idle level, which for an inverted line is high) or
  still on when it stopped. They are listed in `partialIntervals`, their
  trials are flagged `partial`, and the mismatch warning names them, since
  they are usually what has to be cut.
- **Polarity.** `InvertedLines` names lines with inverted polarity
  (`Signals.InvertedLines` in the config, see
  [digital-line polarity](#digital-line-polarity)); pass events that already
  had it applied with `InvertedLines` empty.
- **Output.** `interval`, `onset` / `offset` (s, `t = row/Fs`), `onsetSample` /
  `offsetSample` (1-based rows at `Fs`), `signalSamples.<SIG>`
  (`round((t − 1/Fs) · SignalFs.<SIG>) + 1`: row r at `Fs` lies at
  `(r − 1)/Fs` on the continuous clock, and this is the signal's sample nearest
  it, the `ChronuxDataset.trials` `"event"` onset rule),
  `flag` (`ok`, `partial`, `cut`, `unpaired`), `intervals` and `events`
  (polarity applied), `partialIntervals`, `unpairedTrials`,
  `unpairedIntervals`, `dropIntervals`, `timingMismatch`, `lines.<line>` (per
  trial, the intervals of every other line that overlap it: one that begins
  at or before `TrialOffset + 1/Fs` and ends at or after `TrialOnset`) and
  `columns`, the table appended to `behavior.trials`. `TrialOffset` is the
  last high row of the trial line, so an event on the first low row after it
  (`TrialOffset + 1/Fs`) still belongs to the trial: the same rule decides
  which trial owns an event in `resolveEvents` and a derived event's intervals
  (`containingTrial`; an interval that begins between trials belongs, for a
  derived event, to the first trial it overlaps, the rule that lists it in
  that trial's `TrialEvents`).

On a dataset, `P = ds.pairTrials()` reads the session and the digital events.
The events are cached as `<outputFolder>/<Name>_events.mat`, because reading
them can mean reading the recording. The settings come from `ds.TrialConfig`
(`EphysPipelineConfig.trialConfig(cfg)`: the Behavior settings plus
`Signals.LabelField`, `Signals.LineNames`, `Signals.InvertedLines` and the rates of the enabled
LFP / MUA / resampled SPIKE signals). A pairing is reviewed, not trusted:
`ds.setTrialPairing(P, "approved")` stores its cuts in the manifest
(`behavior.pairing`). Later `pairTrials` calls reuse them while the
fingerprint still matches (the session stem, trial count, start time and
first timestamp, trial line, polarity and the line's intervals), and report
`stale = true` (cuts dropped) otherwise; `Cuts="none"` ignores the record and
`Cuts=struct('trials', [s e], 'intervals', [s e], 'drop', [k ...])` tries other
cuts and drops (`drop` omitted keeps the recorded drops). With
`Behavior.AutoApprove`, `ds.autoApproveTrialPairing(P)` approves a pairing
that cuts and drops nothing, whose trial and interval counts match, whose
timestamps agree with the line (`timingMismatch` 0) and that has no `partial`
trial, and marks it automatic (`auto_approved`); anything else still needs
review. The app's
**Trials** tab does this interactively, and its **Prefetch ticked** button
reads (and caches) the digital lines of many datasets in one go. In the behavior step a mismatch is a
`count mismatch` result row and a `WARNING` log line.
`ds.behaviorToMat(Pairing=P)` writes the columns and a `pairing` summary into
the behavior file.

### Derived events

A derived event is a new digital line made from an existing one: the
intervals of a line in the trials that meet conditions on the trial
parameters. With a `Depth` parameter of `0 -2 -4 ... -16`, `Depth >= -6` makes
one group of trials and `Depth < -6 & Depth >= -10` another; each becomes a
line of its own name that every step, export and plot takes like a recorded
line. The definitions are `Behavior.DerivedEvents`, edited on the app's
**Trials** tab ([Derived events](EphysPipelineApp.md#derived-events)), and
each keeps its conditions as typed:

| Field | Default | Meaning |
| --- | --- | --- |
| `Name` | `""` | the new line's name, a valid MATLAB identifier that is no line yet |
| `Line` | `"Trial"` | the line whose intervals are taken (`"Trial"` = the trial line); a derived event defined before this one counts too |
| `Conditions` | none | one or more logical expressions over the trial columns, in the [trial-filter language](EphysAnalysis.md#trialselection-which-trials-in-which-groups) (MATLAB operators and an allow-list of functions, never `eval`) |
| `Combine` | `"all"` | `"all"`: a trial must meet every condition (AND); `"any"`: at least one (OR) |
| `InDataset` | `false` | also put the line in the original dataset: the extract's `events` (listed in `info.derivedEvents`) and a true / false trials column of its name in the behavior file |

```matlab
cfg.Behavior.DerivedEvents = [ ...
    struct('Name', "Shallow", 'Line', "Trial", 'Conditions', "Depth >= -6", 'Combine', "all", 'InDataset', false), ...
    struct('Name', "Mid", 'Line', "Stim", 'Conditions', ["Depth < -6" "Depth >= -10"], 'Combine', "all", 'InDataset', true)];
```

[`deriveEvents`](../pipeline/deriveEvents.m) makes them, in order: an
interval of `Line` belongs to the paired trial whose `[TrialOnset,
TrialOffset]` holds its onset, and is kept when that trial meets the
conditions; intervals outside every paired trial are dropped. The behavior
step makes them from the pairing (`behaviorStruct`), so they need
`PairTrials` (`validate` warns otherwise) and they follow every approval.
They then reach:

- **the behavior file**: `behavior.derivedEvents` (each definition with its
  `intervals`, `trials` (the trial mask), `expression`, `description` and
  counts), each line in every trial's `TrialEvents` / `TrialEventSamples`, and
  for `InDataset` a logical trials column;
- **the extract** (`InDataset` only): `toMat` adds them to `events`, and the
  behavior step brings the existing extract files up to date
  (`writeExtractEvents`: only `events` and `info` are rewritten);
- **the NWB export**, `InDataset` or not, which describes each by its
  definition;
- **the analysis app** and `loadAnalysisSource`: lines of `src.events` and of
  every trial's `TrialEvents`, so `eventRef(line="Mid")` aligns to one in
  either scope; `InDataset` columns are trial parameters for filters and
  groups;
- **Visualize**: event rows like the recorded lines.

One config serves many sessions, so a definition a session cannot meet (a
condition on a parameter its trials lack) is left out of that session with a
warning, and the rest are still made.

---

## Tests

| Suite | Checks |
| --- | --- |
| [`test_EphysPipelineConfig.m`](../pipeline/test_EphysPipelineConfig.m) | defaults and normalization (fills, coercion, string lists, dropped and reported fields, a config with the retired Export formats and settings, probe rules, the tags for new datasets, the `Parallel` section, an old `Spikes.UseParallel` dropped, a band-pass `FilterCutoff`); exact save / load round trip with `Inf`, `NaN`, `[]`, one-element lists and bands; `BadSchema` (schema and version); `ks4Settings` (autos left out, extra JSON last, `shank_spacing`), `ks4ParamText` / `ks4ParamFromText` (values in full, an exact round trip) and `numberText`; `ks4ProbeDefaults` on synthetic layouts (staggered 4-shank, Neuropixels-like, dense multi-shank, sparse column, 2-D grid, exclusions, shanks without `kcoords`); probe parameter files (`writeKS4Params` / `ks4ForProbe`: round trip, a hand-written subset, refusals, every file shipped in `pipeline/probes` loads); every `signalOptions` error and each `ExcludeHandling` mode; `detectOptions`, `parallelOptions`, channel selection, `artifactConfig` (the Artifacts and Reference sections, both required) and `exportOptions` for the NWB exporter; the `Reference` section (defaults, coercion, the old `Artifacts.Reference` fields dropped with a warning, the round trip, validation with every step off); `validate` on enabled steps only: `MaxWorkers`, `PythonExe`, the background-sorting rule, `MaxConcurrent` (several runs at once on one GPU: no device, one device, a `torch_device`, the CPU), `KS4.nt`, `Sorting.Devices` (and its round trip), the export formats (a retired one is unknown), the unit-label `NamePattern` rule, `NewDatasetTags` that are no tags or past 12; the `Analysis` section (its defaults and coercion, `analysisSource`, `outputSearchDirs`); `parseNameTokens` and `TokenColumns` |
| [`test_EphysPipeline.m`](../pipeline/test_EphysPipeline.m) | selection by root-relative key (`"all"`, unknown keys dropped) and outputs under `OutputRoot` or next to the recording; `plan()` writes nothing and flags existing / duplicate outputs, missing probe, sorting output and extract file, unit identity errors and unit label collisions, a name that does not match `NamePattern`, a rate above the recording's; the default probe (used, not assigned, unless `WriteDefaultToManifest`) and probe rules (`AutoAssign`, `"*"`, a dataset's own probe kept); `checkBehavior` (by prefix, the manifest, `Behavior.WriteFile`, `Overwrite`, a session file that is not there, `DryRun`, `Behavior.Search` off); the artifact cache (reused; new manual periods and moved bounds need no new detection; invalidated by settings and excluded channels; coverage logged; `cachedDetection` matches it to the settings without detecting or writing: a match, other settings, detection off, a reference not yet settled, `Preview`, the summary kept with the detection and a cache without one); sorting dry run (a `settings.json` carrying the KS4 settings, no `.bin`); `runSpikeDetection` (detections only; the coincident copies `Spikes.Coincidence` removes on the dataset's probe) outputs equal the direct call; `runExport` writes `<Name>.nwb` (the file only with a Python that has pynwb and nwbinspector: `NWB_PYTHON`, else `pyenv`; otherwise the row records the error); `run()` (dry run, `Steps=`, progress events, a cancel between steps, no partial `.mat`); `runSignals` equals `toMat`, erases the artifact periods (manual + automatic; manual only without `Artifacts.ApplyToSignals`; none without `Signals.BlankArtifacts`) and every per-type file and the NWB export carry them; the reference per signal, `ExcludeHandling`; the Sorting step's `.bin` with the periods erased; Kilosort4 runs queued or going skipped; two recordings with one name under one output root refused; associations offline, curated = phy's `cluster_group.tsv`, `phyStatus` (no phy, opened, saved without a change, labels counted, merges / splits past `templates.npy`), unreadable manifests left alone, manifest channel lists parsed, never evaluated; `Parallel.Enabled` reaches the artifacts and spikes steps and is logged; a probe with more sites than the recording has channels blocks the sorting row (`plan`, `checkRun`, `runSorting`); up to date or stale outputs (`stepHash`, `outputState`, `OverwriteStale`) and a dataset another session holds (`RunLock`, `inUse`) |
| [`test_DerivedEvents.m`](../pipeline/test_DerivedEvents.m) | `deriveEvents`: one condition, several with `all` / `any`, text and response-word conditions, a line built on an earlier derived one, unpaired trials and intervals outside every trial, the errors and `OnError="skip"`; `Behavior.DerivedEvents` normalized (struct array, cell array, JSON round trip), validated, carried by `trialConfig` and the standalone script; on a synthetic recording the behavior file (`derivedEvents`, `TrialEvents`, the `InDataset` column, a definition left out, none without a pairing), the extract's events (`toMat`, `writeExtractEvents` without touching the signals), the NWB export (`exportNWB`), the analysis source (`resolveEvents` in both scopes, `selectTrials`), and `DerivedEventsDialog` |
| [`test_TrialPairing.m`](../pipeline/test_TrialPairing.m) | `pairEpsychTrials`: equal counts, a recording started late or stopped early (partial intervals at the edges, the count-mismatch warning, the cuts that resolve it), cut validation, a glitch pulse plus a missing last pulse (equal counts, the timing cross-check and the `DropIntervals` cut that resolves it), events on the first low row after a trial, inverted lines (one idle at the recording start, `NumSamples` needed, `digitalLinePolarity`), nested lines, derived-signal samples; `digitalEvents` cache; `pairTrials` / `setTrialPairing` manifest round trip with cuts and a dropped interval, `Cuts="none"` and staleness (another session with the same name and trial count does not inherit an approval), and whether the manifest was written; `autoApproveTrialPairing` (only matching counts without cuts, drops, a timing mismatch or a partial interval, the `auto_approved` mark, cleared by a hand approval); the behavior file written as `-v7` with its small `pairing` copy; `behaviorToMat(Pairing=)` and the behavior file brought up to date when the pairing's status changes; line polarity, label field and line names from `TrialConfig` in `toMat` events and `ChronuxDataset`; the behavior step records, reuses and reports pairings, `AutoApprove`, a count mismatch and a missing trial line included; `validate` requires a trial line |
| [`test_EphysPipelineScript.m`](../pipeline/test_EphysPipelineScript.m) | `literal` round-trips; the compact script makes `run()`'s checks first (a plan error stops it before any step) and comments out disabled steps (`runAnalysis` among them); the standalone text never mentions the pipeline classes and carries probe rules only with `AutoAssign` and the tags for new datasets only with `Project.AutoTag`, background Kilosort4 runs waiting for a slot (`MaxConcurrent`) and shared over `Sorting.Devices`, the name pattern, `Project.Recursive` and `Acquisition`, the trial config and the default probe, the `Reference` section, the `Parallel` section in the chunked steps, the artifact periods in its signals step, interpolated channels on the probe in effect, the NWB export from `Export.Signals`' extract files, the probe in effect and the behavior file's trials (nothing for a config with no format ticked); both scripts are `checkcode`-clean, run, and produce identical spikes files, NWB files (with a Python that has pynwb and nwbinspector) and `settings.json`; with the behavior step both pair, auto-approve and write identical behavior files (also with `Behavior.Search` off) |
| [`test_OutputTransfer.m`](../pipeline/test_OutputTransfer.m) | (Windows) `OutputTransfer`: the key's folders (paths below the output folder kept, hidden folders left out), `IfExists` (a version folder decided once per dataset, overwrite, skip), a move that removes only once closed and keeps `Keep` files, `OnMoved`, SHA-256 checks, a batch waiting for a sort (an earlier run's status ignored, a failed sort skipped), cancel, files changed after their batch was copied, progress, refusals; the `Transfer` section (defaults, round trip, validation), its plan rows, `run()` copying after each step and after the run, a second run's version folder, a move, a dry run copying nothing, `transferOutputs` after step methods, a moved sort folder becoming the sorting folder, the compact and standalone scripts |
| [`test_RunAttention.m`](../pipeline/test_RunAttention.m) | `needsAttention`: which result rows it lists, grouped by dataset with their tabs; the log lines after a run's finishing line, capped; the note of clipped `.bin` values in the sorting row, also of a kept `.bin`, and kept by `restateResult` |
| [`test_SortingConcurrency.m`](../pipeline/test_SortingConcurrency.m) | (Windows; stand-in "python" `.cmd` files, no Kilosort4 or GPU) `sortRunState`; `sortingSlot` / `waitForSortingSlot`; background runs `Sorting.MaxConcurrent` at a time (one and two slots, a run that exits without a status, `PriorRuns`, a cancel while waiting, blocking runs one at a time); `Sorting.Devices` (a free GPU per run, `--device`, the result rows); `QueueFcn` and `launchSorting`; `restateResult`; `stopSortRun` and `sortRunProcesses`; the shared-GPU warning in the run's log; paths with `&` `^` `( )` and spaces and non-ASCII run folders (`ks4_launch.cmd`); a new sort setting the earlier sort's curation aside (`previous_*`); the sort lock (`RunLock:Held`), a `.bin` kept for a second sort, the sort's record going into `Processing.sorting` only once the run is done, and a run whose launcher was killed freeing its slot (`sortRunLive`); a `run()` of the artifacts and sorting steps together (`overlapSorting`: the first sort starts after the first dataset's artifacts, the rest found while it sorts, a run held while the slot is taken, a cancel while one is held) |
| [`test_OpenEphysReader.m`](../pipeline/test_OpenEphysReader.m) | Open Ephys sessions in every record engine; the `Acquisition` modes; `LineNames` validation and naming; a synthetic Open Ephys project through `EphysPipeline` |
| [`test_TDTReader.m`](../pipeline/test_TDTReader.m) | TDT Synapse blocks: samples from TEV and SEV, stream choice and gain, epocs and their rows, `Acquisition.TDT`; trials from the epocs of a block without an Epsych2 session, through the behavior step; synthetic TDT recordings and projects |
| [`test_UnitLabels.m`](../pipeline/test_UnitLabels.m) | `parseNameTokens` formats; `nameIdentity` (literal prefix, non-matching names, pattern, subject and date errors, dates and times with separators), class and id padding, identity columns, peak site and template center, `writeUnitNotes` / `readUnitNotes`, `readSortedUnits` identity errors, `EphysProject` pattern push and `unitIdentities` collisions, `unitTable` (columns, filtering, quality-metric columns, duplicates, files, refreshed notes) |
| [`test_EpsychSession.m`](../pipeline/test_EpsychSession.m) | synthetic `Data` / `Info` files: `epsychSessionMeta` / `readEpsychSession` (`NotEpsych`, `NotFound`), `findEpsychSessions` (recursive or not, missing folders), `matchEpsychSession` (by prefix, by time within the tolerance, ambiguity, the longest stem); `stitchEpsychSessions` (trials in time order, `TrialIndex` renumbered, missing parameters, the parts under `Info.Stitch`, `OutFile`, and its refusals); two Epsych2 files in one session folder associate neither |
| [`test_StitchRecordings.m`](../pipeline/test_StitchRecordings.m) | `stitchRecordings` on synthetic `*.rhd` recordings: samples, events and gaps across the join, what is carried over, each refusal, the manifest's `stitch` block, discovery in place of the recordings, pairing within each recording, undoing and stitching again, a pipeline run |
| [`test_PipelineAnalysisStep.m`](../analysis/test_PipelineAnalysisStep.m) | the Analysis step over a synthetic project: its validation (the analysis config's own issues under `Figures.<id>.<field>`, its `Source` ignored, a missing file, a version 1 config's single migration warning, nothing written, background sorting feeding unit figures), plan rows per dataset and figure, a session figure's row and the report row, a dry run writing nothing, a run writing every dataset's figures, the report and both run records with progress that only grows, cancel, a `list` selection with one report per dataset, and both scripts (the standalone one carries the analysis config and writes the report again) |

Run everything with [`run_all_tests.m`](../pipeline/run_all_tests.m).
