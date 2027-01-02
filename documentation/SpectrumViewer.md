# SpectrumViewer

`SpectrumViewer` ([source](../pipeline/SpectrumViewer.m)) is a `handle` class
that opens a window on **one channel's frequency content**: its power
spectrum, its spectrogram, or both. It is for looking and debugging (line
noise, chewing, what ICA took out). It writes no data, and no step uses what
it shows.

## Opening it from the pipeline app

| From | How |
| --- | --- |
| the Visualize tab | **Spectrum of a channel...** in the panel on the left, or **F** with the pointer over a lane |
| the Artifacts tab | **Spectrum...** above the plot, or **F** with the pointer over a lane |
| the ICA components window | **Spectrum...**: the channel that carries most of the selected component, before and after the ticked components are taken out |

Click a lane to pick its channel. A faint blue band marks it, and a second
click lets it go. The buttons open the picked channel, or the top lane's when
none is picked.

**The window follows the plot it was opened from.** Pan, zoom or page the plot
and the window shows the same stretch. Click another lane and it changes
channel. Change the plot's filter, or tick an ICA component, and it is worked
out again. It waits until the plot rests (0.25 s), so a scroll is worked out
once. **Lock** (or **L** in the window) holds it still; unlocking it goes to
what the plot shows then.

A stretch that would mean a long read (about 17 s of 64 channels at 30 kHz
per signal ticked) is not read by itself. The window says *NOT updated* in
amber, and **Update** reads it. What the Artifacts plot draws is already in
memory, so it always follows.

## The signals

Tick several to compare them: each is a line of the spectrum and a
spectrogram of its own, on one color scale.

| Signal | What it is |
| --- | --- |
| As plotted | what the plot draws, with its display filter and reference, and on the Artifacts plot its **ICA** view |
| Plot: before ICA, Plot: ICA removed | the Artifacts plot only: its window before and after the components are taken out (the ICA components window's ticks while it is open, saved or not). Both are under the plot's **Filter**: set it to *Raw recording* to compare the whole band |
| As recorded | the recording as stored |
| Line noise removed, ICA removed, Artifacts filled, Referenced | the recording after that step of the **Denoise order** and those before it. Only the steps that are on |
| Sorting .bin, LFP, MUA, SPIKE | the files the steps wrote, those that exist |

The signals from *As recorded* on have no display filter. The AUX inputs and the CSD
can be seen only as *As plotted*.

## What is worked out

| Setting | Choices |
| --- | --- |
| Spectrum | **Welch**: windows averaged, steady but coarse. **Multitaper**: the whole stretch under several Slepian tapers (`pmtm`). **Single FFT**: the whole stretch at once, the finest bins and the noisiest |
| Spectrogram | **Short-time FFT**, **Multitaper**, or **Wavelet (scalogram)**, offered only when the Wavelet Toolbox is installed |
| Window (s), Overlap (%) | the windows of Welch and of the spectrogram. Bins are 1 / window wide: 0.5 s gives 2 Hz. A window longer than the stretch is cut to it, and the status line says so |
| Tapers (NW) | multitaper: 2 NW - 1 tapers. Larger is smoother over frequency |

The mean over the stretch is taken off, and nothing else. The spectrum and the
short-time and multitaper spectrograms are power densities, in the signal's
unit squared per Hz (µV²/Hz). The scalogram is not a density: it is the
squared size of the wavelet coefficients (µV²), where a sine of amplitude A
gives about A². Below its dashed line the ends of the stretch bias it.

## How it is drawn

**From / To (Hz)** (To 0: half the sample rate), **Logarithmic frequency**,
**Power** (*dB*, *Log axis*, *Linear*), **Colors** (the colormap) and the color
limits: automatic (the 1st to 99th percentile of every map shown) or typed.
**Keep this window on top** is on at first. None of these change a number.

The settings, the signals ticked and the window's place are kept between
sessions (`AppPrefs`, group `SpectrumViewer`).

## Measuring

- **Click** a plot: the value there.
- **Drag** over the spectrum: each signal's power between two frequencies, its
  square root (the RMS in that band), the peak, and the difference from the
  first signal in dB.
- **Drag** a box on a spectrogram: the power in that band, averaged over those
  times. On a scalogram it is the mean squared coefficient, not a band power,
  since wavelets overlap in frequency.

A band's power is the sum of the density over its bins times their width. The
text says which bins were used. The measurement stays while the plot moves,
worked out again on what is shown. **Copy** copies it; **Esc** or **Clear**
removes it.

## From a script

```matlab
SpectrumViewer(X, Fs=1000)                       % any signal: [samples x channels]
SpectrumViewer(ds, Channel=12, Start=10, Width=5) % an EphysDataset at each step

v = SpectrumViewer(ds, Show=["As recorded" "ICA removed"]);
v.set("Spectrum", "multitaper");
v.set("FreqRange", [1 200]);
M = v.measureSpectrum(4, 8);                     % M.value: each signal's power, 4-8 Hz
v.follow(20, 5);                                 % another stretch, as a plot calls it

R = channelSpectra(x, Fs, struct('Map', "none")); % the numbers, no window: R.f, R.pxx
```

`SpectrumViewer.signal` makes a signal of your own from a read function, to
compare things the dataset does not hold. `help SpectrumViewer` and
`help channelSpectra` list every option.

## Tests

`test_SpectrumViewer`: `channelSpectra` against signals of known power, and the
window (views, scales, following, the lock, the wait, measuring by method and
by pointer, settings kept, a dataset's signals). `test_EphysPipelineApp` opens
it from both tabs, `test_ICAComponentsDialog` checks the button.
