# ImpedanceViewer

`ImpedanceViewer` ([source](../pipeline/ImpedanceViewer.m)) is a `handle`
class that opens a window showing **one Intan impedance file**: the `.csv`
Intan RHX writes when its impedances are saved
(`SUBJ-ID-1172_261211_152800_impedance.csv`). It only reads the file.

The window shows the file three ways:

- **a table**, one row per channel. Click a column header to sort it.
  **Color the table rows** paints each row in the color of its magnitude.
- **the probe**, drawn at its true site positions, each site in the color of
  its channel's magnitude, with a color bar. A site whose channel the file
  lacks is white. A channel switched off in RHX is crossed out.
- **a histogram** of the magnitudes: **All channels** (every channel in the
  file), or **Each shank** (one histogram per shank of the probe, on the same
  bins, drawn over each other in their own colors).

## Opening it

From the GUI: **Impedance** in the Project tab's Tools panel (on when the
dataset has an impedance file; the table's **No impedance**
[status box](EphysPipelineApp.md#status-filter) lists the datasets without
one), or
**Dataset → View impedance...**, opens the impedance file of the
[active dataset](EphysPipelineApp.md#which-dataset-does-an-action-act-on)
([`onViewImpedance`](../pipeline/@EphysPipelineApp/onViewImpedance.m)), on the
probe the steps would use for it (its own, a probe rule's, or the config's
default). Which file is the dataset's:

1. one in the dataset's folder. A session folder the
   [Copy tab](EphysPipelineApp.md#copy) copied holds its recording's, so this
   is the usual case. With several, the one measured nearest the recording's
   start.
2. else, beside the dataset's folder, the one measured on the recording's day
   nearest its start, before or after it. This is the source's layout: RHX
   saves the file in the subject's folder, next to the recording folders.

A dataset without an impedance file opens the window empty, saying so.
**Open...** then chooses any impedance file.

Programmatically:

```matlab
ImpedanceViewer("S:/.../SUBJ-ID-1172/SUBJ-ID-1172_261211_152800_impedance.csv")
ImpedanceViewer(ds)                                   % an EphysDataset: its file, on its probe
ImpedanceViewer("D:/EPHYS/SUBJ-ID-1172/SUBJ-ID-1172_261211_151724")   % a folder's file
ImpedanceViewer(file, Probe="H64LP.json", Histogram="shank", ColorRows=true)
ImpedanceViewer()                                     % empty: Open... chooses a file

v = ImpedanceViewer(file, Probe=probeFile);
v.setHistogram("shank");      % or "probe": every channel
v.setLogScale(false);         % colors and bins over the magnitude itself
v.setColorRows(true);
v.selectRows(3);              % as clicking row 3
v.load(otherFile);            % another file in the same window

f = ImpedanceViewer.fileFor(ds.Folder, ds.AcqDate);  % the file, no window
[T, info] = readImpedance(f);                         % the table, no window
```

| Option | Meaning |
| --- | --- |
| `Probe` | the probe map: a Kilosort `.json` file, or its decoded JSON (`chanMap`, `xc`, `yc`, `kcoords`, `connected`). `[]` = none. For an `EphysDataset`, its `ProbeFile`, else its `DefaultProbeFile` |
| `ProbeName` | the probe's name in the window (default: the file's name) |
| `Time` | the recording's start (`datetime`): a folder's file is the one measured nearest it. An `EphysDataset` gives its `AcqDate` |
| `Dataset` | a name for the window's title. An `EphysDataset` gives its `Name` |
| `Histogram` | `"probe"` (every channel, the default) or `"shank"` |
| `LogScale` | `true` (the default) or `false` |
| `ColorRows` | `false` (the default) or `true` |
| `Parent` | a `uifigure` to center the window on |
| `Visible` | `false` builds the window hidden (tests) |

A path that is neither a file nor a folder raises `ImpedanceViewer:NotFound`.
A file that is not an impedance file raises `readImpedance:NotImpedance`.

## The window

| Part | What it does |
| --- | --- |
| **Open...** | opens another impedance file. The line beside it names the file shown and when it was measured |
| **Probe...** | chooses the probe map (a Kilosort `.json`) to draw the impedances on. The line beside it says how many of the probe's sites have an impedance in the file |
| **Histogram** | **All channels** or **Each shank** (off without a probe) |
| **Log scale** | on: the colors and the histogram's bins are spread over the logarithm of the magnitude. Impedances span decades, and on this scale an open site (several MΩ) or a short (a few kΩ) stands apart from the rest. Off: over the magnitude itself |
| **Color the table rows** | paints each row in its magnitude's color, with white text on dark rows. Off: the rows of channels switched off in RHX are gray |
| the line after the options | the clicked channel's values (name, channel, shank, magnitude and phase), or how many channels are selected and their median |
| the table | **Ch** (the channel's hardware number + 1, the number the probe map writes beside its site), **Channel** (the native name, `A-012`), **Name** (its name in RHX), **Port**, **Enabled** (switched on in RHX when the impedances were saved), **Shank** (the shank its site is on, numbered as under the probe drawing; blank off the probe), **Magnitude (kΩ)**, **Phase (°)**, **Series R (kΩ)**, **Series C (pF)**. Switched-off channels are in italics |
| the probe | click a site to select its row; click a shank to select the rows of its sites. The selected rows' sites are drawn as diamonds |
| the summary at the bottom | how many channels the file has and how many were switched on, the median and range of the magnitude (and the median of the switched-on channels alone), how many channels are not on the probe |

The color scale runs from the smallest magnitude in the file (dark blue) to
its 95th percentile (yellow), so that one open channel of several megohms
does not leave every other channel the same dark blue. Channels above the
95th percentile are yellow too: the top of the color bar then reads
"≥ 1.2 MΩ" (the percentile's value), and the line under the table says how
many channels are above it. With 10 channels or fewer the 95th percentile
is the largest value. The table, the probe and the color bar use
the same colors; the histogram always shows every value.

**How a channel meets its site.** A probe map's `chanMap` holds each site's
hardware channel number. The file names each channel natively (`A-012` is
number 12), so a site shows the impedance of the channel with its number. The
probe is drawn as its file has it, every site included: a channel switched
off at acquisition keeps its site, crossed out, since it was still measured.
When the names repeat numbers (two ports: `A-000` and `B-000`), the channels
are numbered by their position in the file (0, 1, 2, ...), as a recording of
every one of them is numbered, and the summary says so.

## Impedance files

Intan RHX writes one row per channel:

```text
Channel Number,Channel Name,Port,Enabled,Impedance Magnitude at 1000 Hz (ohms),Impedance Phase at 1000 Hz (degrees),Series RC equivalent R (Ohms),Series RC equivalent C (Farads)
A-000,A-000,Port A,1,3.51e+05,-72,1.10e+05,4.77e-10
```

[`readImpedance`](../pipeline/readImpedance.m) reads it into a table
(`Channel`, `Name`, `Port`, `Enabled`, `Magnitude` and `SeriesR` in ohms,
`Phase` in degrees, `SeriesC` in farads, `HardwareNumber`), and its `INFO`
gives the frequency of the measurement (from the header) and when it was
measured. [`impedanceFiles`](../pipeline/impedanceFiles.m) lists the files
named `*_impedance.csv` in a folder with their times: the time in the name
(`_<yyMMdd>_<HHmmss>_impedance.csv`), else the file's modified time. With
`Near=T` it gives, for each time, the file measured on that day nearest it.

**Copying.** The Copy tab copies each recording's impedance file into its
session folder ([Copy](EphysPipelineApp.md#copy)): `findCopySessions` pairs
each recording with the file of its day nearest its start (its
`ImpedanceFile` column), and `copySessions` copies, verifies and records it
(`impedance` in [`session_manifest.json`](file-formats.md#copy-manifest-session_manifestjson)).
Clean up keeps it when it removes the raw recording files.

## Tests

`test_ImpedanceViewer`: `readImpedance` (the columns, a custom name, switched-off
channels, two ports numbered by position, the frequency, refusals),
`impedanceFiles` (letter case, times from names and from the file, the nearest
of a day), and the window, hidden (the table, the probe's colors and crosses,
the color bar, both histograms, row colors and the linear scale, rows and sites
selecting each other, no probe and a probe chosen later, a folder's file,
`load`). `test_CopySessions` covers the copy, `test_EphysPipelineApp` the
Dataset menu item.
