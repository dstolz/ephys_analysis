# Current source density: iCSD and kCSD

The current source density (CSD) of a laminar recording is the current that
flows out of the tissue (a *source*) or into it (a *sink*) along a line of
contacts, estimated from the potentials the contacts record. Two toolboxes
estimate it, and there are two ways to get one:

| You want | Use | Where it is |
| --- | --- | --- |
| a CSD of every recording, saved beside the LFP, to look at, draw and share | the **Signals step's CSD**: tick **CSD** on the pipeline app's [Signals tab](EphysPipelineApp.md#csd-current-source-density) | `<Name>_extract_CSD.mat`; the analysis app, the dataset browser, the Visualize tab and the NWB export read it |
| a CSD of potentials you already hold (a browser result, a matrix from a script) | the estimators below: [`csdOptions`, `csdEstimator`, `csdApply`](#estimating-a-csd-from-a-script), or `icsdEstimate` / `kcsdEstimate` directly | your script |
| a CSD of the browser's epochs, after the fact, with its figures | the [browser scripts](#the-browser-scripts) over `epochMatrixCSD` and `sessionDataCSD` | the browser's result |

The Signals step estimates over the whole session, once, with one linear
matrix per column of the probe, so it is the one to use for a recording you
will look at again. The after-the-fact helpers estimate from potentials
already cut into epochs or held in a script. They take **potentials** only:
given data that is a CSD already (`epochMatrixCSD`, `sessionDataCSD` and the
browser scripts refuse the data `"CSD"`), they say so and name what to use
instead, the data as it is.

The estimators use two toolboxes:

| Estimator | Toolbox | Runs in |
| --- | --- | --- |
| [`icsdEstimate`](../analysis/icsdEstimate.m) | [iCSD](https://github.com/dstolz/iCSD): the CSDplotter methods of Pettersen, Devor, Ulbert, Dale & Einevoll 2006 (*J Neurosci Methods* 154:116) — standard, delta, step and spline inverse CSD | MATLAB. **Bundled** in [`toolboxes/iCSD`](../toolboxes/iCSD); `useICSD` puts it on the path, so there is no setup |
| [`kcsdEstimate`](../analysis/kcsdEstimate.m) | [kCSD-python](https://github.com/Neuroinflab/kCSD-python): kernel CSD, Potworowski, Jakuczun, Łęski & Wójcik 2012 (*Neural Comput* 24:541) | a Python with `kcsd`, through `system` ([`kcsd_estimate.py`](../analysis/kcsd_estimate.py)); no `pyenv`. Not part of this repository |

Both take the same inputs and give the same units, so a script can swap one
for the other: potentials in V, positions in mm below the top channel, CSD in
µA/mm³ (positive = source, negative = sink). The potentials of the browser
come from two shared builders that arrange its data along the probe:

| Builder | Input | Gives |
| --- | --- | --- |
| [`epochMatrixCSD`](../analysis/epochMatrixCSD.m) | `B.Result` of a signal with *Keep single trials* | the evoked potential of each group per shank profile, plus every epoch |
| [`sessionDataCSD`](../analysis/sessionDataCSD.m) | `B.Sessions` of a signal (*Raw Data*) | the whole signal per shank profile and, with `Window=`, the kept trials cut and averaged per group |

Underneath, [`laminarColumns`](../analysis/laminarColumns.m) turns a channel
table (`R.rows`, `D.channels`, `selectChannels`' META) into the profiles.

The iCSD toolbox's methods under `toolboxes/iCSD/methods` are Pettersen's
CSDplotter code, under the GNU GPL (see
[`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md)). The bundled
files differ from the fork where they are fixed, each with a dated note at its
top ("Changed 12/10/2026"). The inversion matrices the toolbox caches are kept
in the folder `ephys_analysis_iCSD` of MATLAB's `tempdir`, never in the
repository; they are written under a temporary name and then renamed, so
MATLABs running at once do not read half a file, and a saved matrix of the wrong
size or with non-finite values is computed again. The matrix of unequally
spaced spline contacts is not cached at all (two layouts could share a cache
name). The step method samples its fine grid at the centers of each contact's
interval, `cond_top` defaults to `cond` in `iCSD_step` and `iCSD_spline`, and a
spline contact at the surface or two contacts at one position
(`icsd:elPosPositive`), or unequally spaced delta positions
(`icsd:notEquallySpaced`), are errors, not silently wrong estimates.

## Estimating a CSD from a script

Three functions in `pipeline/` do what the Signals step does, on potentials
you hold:

```matlab
o = csdOptions(o)               % the options, defaults filled in and checked
E = csdEstimator(chan, o)       % one linear estimator per column of the probe
Y = csdApply(E, POT)            % [nSamples x nPoints] single, uA/mm^3
```

`csdOptions` takes a struct of the config's `CSD_` settings without the
prefix (`Method`, `Layout`, `Columns`, `Grid`, `StepUm`, `Cond`, `CondTop`,
`DiamMm`, `SmoothMm`, `ThreePoint`, `Vaknin`, `SurfaceMm`, `KSelect`, `KR`,
`KLambda`, `KRs`, `KLambdas`, `KSampleN`, `KH`, `KNSources`, `KSrcType`,
`KExtMm`; the meanings and defaults are those of the pipeline app's
[CSD tab](EphysPipelineApp.md#csd-current-source-density)), fills what is
missing and checks every value: a bad one is the error `csdOptions:<Name>`.
`csdOptions()` alone returns the defaults. `Method` is `"spline"` (the
default), `"delta"`, `"step"`, `"standard"` or `"kcsd"`; `Grid` is `"sites"`
(the CSD at the electrodes, the default) or `"step"` (every `StepUm`, at least
5 µm and at most a column's own spacing).

`csdEstimator(chan, o)` builds the estimator. `chan` is a table with one row
per column of the potentials: `channel` (the recording channel), `label`
(string) and `x`, `y`, `shank` (µm, the probe's coordinates as
`EphysDataset.channelLayout` gives them; `NaN` off the probe), and optionally `bad` (logical,
absent = none bad: the channels the Signals step replaced as bad). It groups the
channels into columns with `laminarColumns` (a column needs 3 or more sites),
averages channels at one site (within 1 µm), and returns a plain struct `E`:
`labels` and `points` (the CSD's points), `columns` (per column its sites, its
points and its matrix `W`), `units` (`"uA/mm^3"`), `skipped` (the channels in
no column) and the options as run. With no column at all it returns an empty
`E.columns`, not an error.

A bad channel's potentials never enter the estimate: its column of `W` is all
zero (`E.columns(k).bad` lists such channels), and a site is bad only when every
channel at it is. On the sites grid a bad site is still a point, estimated by the
method's model of the good sites: *spline* and *kcsd* do this and take the uneven
spacing it leaves. *delta*, *step* and *standard* cannot leave a site out and stop
with `csdEstimator:BadChannel`, whose message names the column and the channels and
says to use `Method` `"spline"` or `"kcsd"`. A bad channel at the very top or
bottom of a column gets the spline model's boundary value (0), not a real
estimate. A column left with fewer than 3 good sites has no estimate (its channels
are in `E.skipped`). Do not fill a bad channel in beforehand for the CSD's sake: give
it to `chan.bad`. With `Method` `"kcsd"` and `KSelect` `"cv"` or
`"lcurve"` pass a sample of potentials, `csdEstimator(chan, o, Sample=X)`
(`[n x nCols]`, µV), on which kCSD chooses its R and lambda.

`csdApply(E, POT)` applies it: `POT` is `[nSamples x nCols]` potentials in
**µV**, the columns the rows of `chan`; `Y` is `[nSamples x nPoints]` single in
µA/mm³, one column per point of `E`. The products are taken in double, a block
of samples at a time, so a whole session needs memory for `Y` and one block.
A `NaN` in a column's channels makes that sample `NaN` at every point of the
column.

A worked example, from a potentials matrix and a channel table:

```matlab
% 16 contacts 100 um apart on one shank; POT is [nSamples x 16] in uV, the columns in chan's order
n    = 16;
chan = table((1:n).', "ch" + (1:n).', zeros(n, 1), (1500:-100:0).', ones(n, 1), ...
    'VariableNames', ["channel" "label" "x" "y" "shank"]);
o = csdOptions(struct('Method', "spline", 'Grid', "sites", 'Cond', 0.3));
E = csdEstimator(chan, o);
Y = csdApply(E, POT);                         % uA/mm^3, positive = source
E.labels                                      % one point per site, named by its channel's label
E.columns(1).W                                % Y(t, points)' = W * POT(t, cols)', the whole estimator
t = (0:size(Y, 1) - 1) / 1000;                % s, for POT sampled at 1000 Hz
imagesc(t, E.points.depth_mm, Y.');           % depth (mm below the top site) against time
```

For kCSD give it a sample, and say where Python and kCSD-python are (or leave
them to be found):

```matlab
o = csdOptions(struct('Method', "kcsd", 'KSelect', "cv"));     % R and lambda by cross-validation
E = csdEstimator(chan, o, Sample=POT(round(linspace(1, size(POT, 1), 2000)), :));
Y = csdApply(E, POT);
```

With the channels of a dataset, take the table from its probe, and read the
labels from the extract:

```matlab
ds = EphysDataset("D:\EPHYS\SUBJ-ID-1255\SUBJ-ID-1255_260908_103949");
L  = ds.channelLayout();                      % x, y, shank per channel, from the dataset's probe
chan = table((1:numel(L.x)).', "ch" + (1:numel(L.x)).', L.x(:), L.y(:), L.shank(:), ...
    'VariableNames', ["channel" "label" "x" "y" "shank"]);
```

### Use the saved CSD when you can

The Signals step has already done this over the whole session, from the
potentials filtered as you asked, with the artifact periods erased and the
bad channels left out of the estimate, and it records how. Load it instead of estimating
it again:

```matlab
out = ds.outputs();
if out.has("CSD")
    S = out.load("CSD");                      % S.Y.CSD [nSamples x nPoints] uA/mm^3, S.info.CSD
    labels = S.info.CSD.labels;               % one per point
end
src = loadAnalysisSource(out);
[Y, fs, meta] = selectChannels(src, "CSD");   % as the analysis app reads it: meta has label, shank, x, y, units
rec = recordingChannels(S.info, size(S.Y.CSD, 2), "CSD");   % the recording channel at each point (NaN between sites)
```

`DatasetOutputs.load("CSD")` is `out.CSD`; a file written before the CSD
existed holds no `Y.CSD`, and `has("CSD")` is false for it. A dataset whose
probe gives no column of 3 or more sites has no `_CSD` file either. To run
the Signals step's CSD on one dataset from a script, use `deriveSignals` or
`toMat` with `dataTypeOut` `"CSD"` and the options `CSD_Fs`, `CSD_bpLoHi`,
`CSD_NotchHz`, `CSD_NotchBW` and `csd` ([the step from a
script](EphysPipelineApp.md#signals-from-a-script)).

The dataset browser reads the saved CSD as its **Data** *CSD*, a row per
point, and its datasets can be picked by [tag](EphysDatasetBrowser.md#without-a-window):

```matlab
B = EphysDatasetBrowser(root, Visible=false);
B.setFilter(Tags="V1");                       % the datasets tagged V1 in the pipeline app
B.tickShown();
B.Settings = epochMatrixSettings(B.Settings, data="CSD");
R = B.compute();                              % R.data: a row per CSD point, R.valueUnits "uA/mm^3"
```

`EphysDataset.csdColumns` gives the probe's laminar columns for a set of
channels, from the probe file alone, without reading the recording:

```matlab
[C, why] = ds.csdColumns(ProbeFile="D:\probes\H64.json", Options=struct('Columns', "auto"));
if isempty(C); disp(why); end                 % why this dataset can have no CSD
```

## Laminar profiles

A CSD is estimated along a line of contacts. `laminarColumns` finds those
lines on the probe:

- Channels without a position (no probe, or `NaN`) are left out, and a
  column of fewer than `MinChannels` (3) channels is dropped.
- Each shank is one profile when no two of its channels share a depth
  (`Columns="auto"`): a staggered design, like the lab's two-column linear
  arrays, interleaves into one profile with twice the resolution, the small
  x offset ignored. When two columns share depths, each x gives its own
  profile. `"separate"` and `"merged"` force either; `"2d"` keeps a shank's
  layout as `[x depth]` positions for `kcsdEstimate`'s KCSD2D.
- `depth_mm` is each channel's distance below the profile's top channel
  (largest y), ascending, so the top channel is at 0 and depth grows down the
  shank. `h_mm` is the spacing (the median step), `uniform` whether every step
  is within 1 % of it (a channel left out breaks it; the step, delta and
  standard iCSD then refuse, the spline and kCSD carry on).

The builders then give, per profile, `pots` `[nChan x nTime x nGroups]` in V
(the result's unit, uV as a rule, scaled), channels top down, the group's
epochs averaged as `R.data` is (`signal.statistic`); `epochs`
`[nChan x nTime x nEpochs]` for single trials; `t`, `fs`, `groupLabels`,
`nEpochs` and a `cfg` (with the dataset's recorded `variables`, a struct of
values: `cfg.variables.probeDepth`). The whole-session builder also keeps `signal`
`[nChan x nSamples]`, the `artifacts` and the `events`, and cuts the kept
trials with `mTRFExport.trials` (a trial off the signal or touching an erased
period is dropped) around `Align` (`TrialOnset` by default, a column of the
trials table on the digital clock), whereas the result's epochs are cut around
the browser's event line, so the two routes agree only when that event is the
trial onset and the result applies no detrend or baseline. A group without
trials gives an all-NaN page of `pots`; both estimators leave such pages NaN.
Both builders refuse data that is a CSD already (`epochMatrixCSD:AlreadyCSD`,
`sessionDataCSD:AlreadyCSD`): the saved CSD's result has a row per point
(`R.rows`: label, shank, x, y), in µA/mm³, to use as it is.

## icsdEstimate

```matlab
[csd, z, info] = icsdEstimate(pots, depth_mm, Method="spline", Cond=0.3);
```

`Method` is `"spline"` (default), `"delta"`, `"step"` or `"standard"`;
`pots` may have a third dimension (every page at once; the methods are
linear). `csd` is `[nZ x nTime (x nGroups)]` in µA/mm³ and `z` the depths
(the channels' own for delta and standard, the inner ones for standard with
`Vaknin=false`; spline's `NumOut` points run from the surface to one spacing
below the bottom channel, and step's grid is set by `ContPoints`, the
toolbox's `cont_points`, 200 by default). The toolbox's
parameters are passed in SI, as its functions take them: `Cond` and
`CondTop` (S/m), `Diam` (m), `GaussSigma` (m, the spatial smoothing of spline
and step), `B0`, `B1` (the 3-point filter of delta and standard) and `Vaknin`.
`Surface` is the top channel's depth below the surface, mm (one spacing by
default); it matters only with two layers (`CondTop` ≠ `Cond`; the step method
takes one medium only), and `z` stays relative to the top channel.

Delta, step and standard need equally spaced channels (`icsdEstimate:NotUniform`
otherwise: the toolbox's delta forward matrix is built from the first spacing
alone, and the second difference assumes one spacing); spline takes any spacing.
The spline's imaginary top node sits at the surface, so `Surface` must be
positive for it (`icsdEstimate:Surface`). The Gaussian smoothing (spline and
step) is a convolution on the output grid, so a finer grid (`NumOut`,
`ContPoints`) samples it more finely; it no longer shifts the smoothed
profile toward the surface (see [the changelog](../CHANGELOG.md)). `icsdEstimate`'s help gives
where each method samples its grid.

The methods agree in amplitude, which the units pin down (positions go to the
toolbox in mm, `Diam` and `GaussSigma` in m, the CSD comes back in A/m³): on a
Gaussian bump of potential (1 mV, width 0.2 mm, channels 0.1 mm apart) spline,
delta and step give nearly the same peak (13.2, 13.4 and 13.4 µA/mm³, within
2%; measured with the bundled toolbox after the fixes to the standard method's scale
and to the smoothing), and the standard
method without smoothing (`B1=0`) 11.1 µA/mm³, because it assumes sheets of
infinite extent while the others model a column of `Diam` 0.5 mm. Widen the
column (`Diam=5e-3`) and delta meets the standard method within 0.2% (11.1 µA/mm³).

## kcsdEstimate

```matlab
[csd, G, info] = kcsdEstimate(depth_mm, pots, Rs=h * [1 2 3 4], Lambdas=[0 logspace(-8, -1, 15)]);
[csd, G, info] = kcsdEstimate(pos_mm, pots);        % [x depth]: KCSD2D
[csd, G, info] = kcsdEstimate(depth_mm, pots, Rs=h * [1 2 3], LCurve=true, Estimator=true);
```

kCSD fits the potentials with a field of Gaussian basis sources of width `R`
under a ridge `lambda` and reads the CSD off a grid finer than the channels:
`csd` is `[nX x nTime (x nGroups)]` on `G.x` (mm below the top channel), or
`[nX x nY x nTime (x nGroups)]` on `G.x`, `G.y` for a 2-D layout. The options
are kCSD's keyword arguments in its units (mm, S/m): `Sigma` (0.3 here; kCSD's
own default is 1), `H`, `NSources`, `RInit`, `Gdx`, `Gdy`, `ExtX`, `ExtY`, the
grid bounds, `Lambda` and `SrcType`. `Lambdas` and `Rs` cross-validate (kCSD's
`cross_validate`, leave one electrode out) and use the best pair;
`CrossValidate=true` does so with kCSD's defaults; `LCurve=true` picks by its
L-curve instead (without `Lambdas`, as kCSD's own `L_curve`: 20 lambdas
log-spaced from the smallest singular value of kCSD's kernel to the standard
deviation of its diagonal, taken once at `RInit`). `info` holds `lambd` and `R`
as used, `nSources`, `potEst` (the potentials the estimate reproduces at the
channels, V, a fit check), the cross-validation table (`cv.errors`
`[nRs x nLambdas]`), the Python used (`python`), the kCSD-python folder it was
imported from (`source`, `""` = the installed `kcsd`) and `seconds`, the
profile's own time in kCSD. With `Estimator=true`, `info.estimator` is
`[nGrid x nChan]`, µA/mm³ per V: the linear map kCSD applied with the R and
lambda it ended on, `csd(:, t) = info.estimator * pots(:, t)`. That map is what
the Signals step's CSD applies to a whole session.

Several profiles (a shank each) go through **one Python run**: give `pos` and
`pots` as cell arrays of the same size and `csd`, `G` and `info` come back as
cell arrays, so Python starts and imports kcsd once, not once per profile. The
options apply to all of them; `PerProfile`, a struct array with an element per
profile whose fields are option names (`Rs`, `RInit`, ...), sets them for one
profile (a basis width per channel spacing, say). The browser script does this
for all the profiles of the epochs and the sessions together.

The arrays go to Python and back as `.npz` files (`writeNPZ`, `readNPZ`) in a
temporary folder; `kcsd_estimate.py` beside `kcsdEstimate.m` runs the
estimator. Which Python runs it, and which kCSD-python it imports, is found
in this order (an explicit `Python=` or `Source=` is used as given):

| | Python (`Python=`) | kCSD-python (`Source=`) |
| --- | --- | --- |
| 1 | this computer's setting, `AppPrefs` group `"CSD"`, key `KCSDPython` (the pipeline app's CSD tab writes it) | `AppPrefs` group `"CSD"`, key `KCSDFolder` |
| 2 | the environment variable `KCSD_PYTHON` | a checkout named `kCSD-python` beside this repository's folder |
| 3 | MATLAB's `pyenv` executable | the `kcsd` installed in that Python |
| 4 | a `miniconda3` or `anaconda3` base install: the user's (`%LOCALAPPDATA%` or the profile), then all users' (`%ProgramData%`) | |
| 5 | `python` on the PATH | |

The Python used is the first that imports numpy, scipy and `kcsd`, and is
remembered for the session; with none, `kcsdEstimate:NoPython` lists what was
tried. kCSD-python's validation module still imports
`scipy.integrate.simps`, removed in SciPy 1.14; the script puts the alias back
before importing. Units: positions in mm, potentials in mV and conductivity
in S/m make kCSD's CSD µA/mm³ directly; `kcsdEstimate` converts V to mV on the
way out.

## The browser scripts

[`S_EphysDatasetBrowserToICSD.m`](../analysis/browser_scripts/S_EphysDatasetBrowserToICSD.m)
and [`S_EphysDatasetBrowserToKCSD.m`](../analysis/browser_scripts/S_EphysDatasetBrowserToKCSD.m)
are [post-processing scripts](EphysDatasetBrowser.md#the-post-processing-script)
of the dataset browser. Either works from `B.Result` (a signal computed with
*Keep single trials*: `csdEpochs`) and from `B.Sessions` (whole sessions of a
signal, the kept trials cut in the browser's window around `TrialOnset`:
`csdSessions`), one element per shank profile, and runs when its data is
there. The iCSD script estimates every method in `opts.methods` (`csd.<method>`,
`z.<method>`; delta, step and standard are skipped, with a warning, on a profile whose
channels are not equally spaced) and draws the first profile by every method beside its LFP,
then the first method for every group of every profile of the first dataset
with the potentials overlaid. The kCSD script cross-validates `R` over
`opts.rsPerSpacing` channel spacings and `lambda` over `opts.lambdas`, estimates every
group at once (`csd`, `grid`, `info`) and draws the LFP, the kCSD, the fit at
the channels, the cross-validation error per `R` and, for a 2-D layout, a map
of the shank at the largest |CSD|, then every group of every profile. Both
save one file per dataset when `opts.outDir` is set, the whole-session signal left
out.

Two things changed with the Signals step's CSD. The iCSD script finds the
bundled toolbox itself (`opts.icsdPath` is `""`; a folder of your own copy
goes ahead of it), and the kCSD script finds Python and kCSD-python as
[above](#kcsdestimate) (`opts.kcsdPython` and `opts.kcsdSource` still name them by
hand). And both **leave out data that is a CSD already**: the saved CSD
(**Data** *CSD*, `B.Result` of data `"CSD"` or `B.Sessions` of it) is not
estimated again, since it is one. If it is all the browser holds, they stop
with a message saying so; use `B.Result.data` as it is. They also no longer
stop when there are epochs but no whole sessions (or whole sessions but no
epochs).

Positive CSD (red in the plots) is a source and negative (blue) a sink; the
depth axis runs down.

## Tests

`test_CSDEstimate` checks `laminarColumns`, the two builders on made-up data,
the estimators on known potentials (the standard iCSD recovers the
constant CSD of a quadratic potential; every method and kCSD put a Gaussian
bump's source at its center; spline, delta, step and standard agree on its
amplitude within 30%, delta with a wide column meets standard within 2%;
pages are linear; cross-validation tables; a 2-D layout; several profiles in
one Python run equal their own runs; every error), and `csdOptions`,
`csdEstimator` and `csdApply`. The iCSD section runs with the bundled
toolbox, the kCSD section when a Python with kcsd is found.
`test_EphysDatasetBrowser`'s `csdOfEpochsAndSessions` checks the builders on the
analysis fixture: the epochs' and the whole sessions' evoked potentials
agree.
