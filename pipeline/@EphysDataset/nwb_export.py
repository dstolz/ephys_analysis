"""Write one dataset as an NWB file from the staging folder EphysDataset.exportNWB fills.

Usage:  nwb_export.py <stage.json>

The staging folder holds
  stage.json   the structure and every text: session, subject, device,
               electrode groups, electrode and unit and trial text columns,
               the signals, events and what each array in stage.npz is
  stage.npz    every number, exactly as MATLAB holds it: rates, positions,
               spike times, trial times and columns, interval tables
  signal_<SIG>.npy
               one array per signal, shape (channels, samples), C order, so
               a block of samples of every channel is one run per channel

The file is built with pynwb, written as "~<name>.partial.nwb" next to the
target, checked with nwbinspector (which also runs pynwb's validation) and
then renamed into place. The finished file is reopened with pynwb and its
units compared with the staged arrays: the number of units, of spike times,
and a SHA-256 of the spike times; with a CSD, also its shape, a SHA-256 of
its float32 samples, unit, rate, conversion and point table. nwb_status.json in the staging folder says
how it went:
  {"state": "done", "file", "inspector": [messages], "verified": {...},
   "versions": {...}}
  {"state": "error", "message", "traceback", "versions": {...}}
with verified {"state": "verified" | "mismatch" | "unchecked", "message",
"units", "spikes", "sha256"}: "unchecked" when the file could not be read back
here (reported, not fatal), "mismatch" when it differs from what was staged.
and the script prints NWB_EXPORT_DONE or NWB_EXPORT_ERROR as its last line.
Nothing is converted here: signals keep their dtype and are scaled by the
conversion given (microvolts x 1e-6 = volts), and times are written as
given (MATLAB has already put them on the clock of the signals).
A signal of kind "csd" (current source density) is no voltage at an
electrode: it is a TimeSeries in the unit given (A/m^3, conversion 1e3 from
the stored uA/mm^3) in processing/ecephys, with the table of its points
(DynamicTable CSD_points) beside it.
"""
import hashlib
import json
import os
import sys
import traceback
import uuid
from datetime import datetime

import numpy as np


def versions():
    out = {"python": sys.version.split()[0], "numpy": np.__version__}
    for name in ("pynwb", "hdmf", "h5py", "nwbinspector"):
        try:
            out[name] = __import__(name).__version__
        except Exception:  # noqa: BLE001 - a version is only for the record
            out[name] = ""
    return out


def as_list(x):
    """A JSON list as a list: MATLAB's jsonencode writes a one-element struct array or text as the element alone."""
    if x is None:
        return []
    if isinstance(x, list):
        return x
    return [x]


def text(x):
    """None for an empty or missing text (pynwb takes None for "not given")."""
    if x is None:
        return None
    if isinstance(x, list):
        x = [str(v) for v in x if str(v) != ""]
        return x or None
    x = str(x)
    return x or None


def point_table(name, pts, arrays):
    """The CSD's points as a DynamicTable: one row per column of the CSD series, in its order."""
    from hdmf.common import DynamicTable
    table = DynamicTable(name=name, description=pts["description"])
    cols = as_list(pts["columns"])
    for c in cols:
        table.add_column(name=c["name"], description=c["description"])
    for k in range(int(pts["count"])):
        row = {}
        for c in cols:
            if c["kind"] == "text":
                row[c["name"]] = as_list(c["values"])[k]
            elif c["kind"] == "int":
                row[c["name"]] = int(np.atleast_1d(arrays[c["key"]])[k])
            else:
                row[c["name"]] = float(np.atleast_1d(arrays[c["key"]])[k])
        table.add_row(**row)
    return table


def build(st, folder, arrays):
    from pynwb import NWBFile, TimeSeries
    from pynwb.ecephys import ElectricalSeries, FilteredEphys, LFP
    from pynwb.epoch import TimeIntervals
    from pynwb.file import Subject
    from hdmf.backends.hdf5.h5_utils import H5DataIO
    from hdmf.data_utils import DataChunkIterator

    s = st["session"]
    nwb = NWBFile(
        session_description=s["description"],
        identifier=s.get("identifier") or str(uuid.uuid4()),
        session_start_time=datetime.fromisoformat(s["start_time"]),
        session_id=text(s.get("session_id")),
        experimenter=text(s.get("experimenter")),
        experiment_description=text(s.get("experiment_description")),
        lab=text(s.get("lab")),
        institution=text(s.get("institution")),
        keywords=text(s.get("keywords")),
        notes=text(s.get("notes")),
        source_script=text(s.get("source_script")),
        source_script_file_name=text(s.get("source_script_file_name")),
    )
    sub = st.get("subject")
    if sub:
        nwb.subject = Subject(
            subject_id=text(sub.get("subject_id")),
            species=text(sub.get("species")),
            sex=text(sub.get("sex")),
            age=text(sub.get("age")),
            description=text(sub.get("description")),
            strain=text(sub.get("strain")),
            genotype=text(sub.get("genotype")),
        )

    # --- electrodes -------------------------------------------------------------------
    d = st["device"]
    device = nwb.create_device(name=d["name"], description=text(d.get("description")),
                               manufacturer=text(d.get("manufacturer")))
    groups = {}
    for g in as_list(st["electrode_groups"]):
        groups[g["name"]] = nwb.create_electrode_group(
            name=g["name"], description=g["description"], location=g["location"], device=device)
    el = st["electrodes"]
    n_el = int(el["count"])
    if n_el > 0:
        extra = as_list(el["extra_columns"])
        for c in extra:
            nwb.add_electrode_column(name=c["name"], description=c["description"])
        rel = el.get("positions", False)
        group_of = as_list(el["group"])
        location_of = as_list(el["location"])
        for i in range(n_el):
            row = dict(group=groups[group_of[i]], location=location_of[i])
            if rel:
                row["rel_x"] = float(arrays["electrodes_rel_x"][i])
                row["rel_y"] = float(arrays["electrodes_rel_y"][i])
            for c in extra:
                if c["kind"] == "text":
                    row[c["name"]] = as_list(c["values"])[i]
                elif c["kind"] == "bool":
                    row[c["name"]] = bool(arrays[c["key"]][i])
                else:
                    row[c["name"]] = arrays[c["key"]][i].item()
            nwb.add_electrode(**row)

    # --- signals ------------------------------------------------------------------------
    modules = {}
    for sig in as_list(st["signals"]):
        name = sig["name"]
        data = np.load(os.path.join(folder, sig["file"]), mmap_mode="r")   # (channels, samples)
        data = data.T                                                      # (samples, channels): a view
        n_t, n_c = data.shape
        block = max(1, min(n_t, int(sig.get("chunk_samples", 65536))))
        it = DataChunkIterator(data=data, buffer_size=block, iter_axis=0)
        io_data = H5DataIO(data=it, chunks=(min(n_t, 16384), n_c), compression="gzip", compression_opts=4)
        rate = float(arrays[sig["rate_key"]])
        conversion = float(arrays[sig["conversion_key"]])
        if sig["kind"] == "aux":
            ts = TimeSeries(name=name, data=io_data, unit="volts", rate=rate, starting_time=0.0,
                            conversion=conversion, description=sig["description"], comments=sig.get("comments", ""))
            nwb.add_acquisition(ts)
            continue
        if "ecephys" not in modules:
            modules["ecephys"] = nwb.create_processing_module(
                name="ecephys", description="Signals derived from the wideband recording (ephys_analysis Signals step)")
        if sig["kind"] == "csd":
            # Not a voltage at an electrode: a TimeSeries in its own unit (an ElectricalSeries is
            # volts), with the table of its points beside it in the same module.
            ts = TimeSeries(name=name, data=io_data, unit=sig["unit"], rate=rate, starting_time=0.0,
                            conversion=conversion, description=sig["description"], comments=sig.get("comments", ""))
            modules["ecephys"].add(ts)
            pts = sig.get("points")
            if pts:
                modules["ecephys"].add(point_table(name + "_points", pts, arrays))
            continue
        rows = [int(v) for v in np.atleast_1d(arrays[sig["electrodes_key"]])]
        region = nwb.create_electrode_table_region(region=rows, description=name + ": the electrode of each column")
        es = ElectricalSeries(name=name, data=io_data, electrodes=region, rate=rate, starting_time=0.0,
                              conversion=conversion, filtering=text(sig.get("filtering")),
                              description=sig["description"], comments=sig.get("comments", ""))
        # the container joins the file before the series does, so the series' link to the
        # electrodes table is made inside one file
        box = LFP(name="LFP") if sig["kind"] == "lfp" else FilteredEphys(name=name)
        modules["ecephys"].add(box)
        box.add_electrical_series(es)

    # --- units --------------------------------------------------------------------------
    u = st.get("units")
    if u and int(u["count"]) > 0:
        import warnings
        from pynwb.misc import Units
        has_el = nwb.electrodes is not None and len(nwb.electrodes) > 0
        with warnings.catch_warnings():
            # the link is made before the table joins the file, which hdmf warns about; it is
            # fine once nwb.units is set
            warnings.filterwarnings("ignore", message="The linked table for DynamicTableRegion")
            nwb.units = Units(name="units", description=u["description"],
                              electrode_table=nwb.electrodes if has_el else None,
                              resolution=float(arrays["units_resolution"]) if "units_resolution" in arrays.files else None)
        ucols = as_list(u["columns"])
        for c in ucols:
            nwb.add_unit_column(name=c["name"], description=c["description"])
        times = arrays["units_spike_times"]
        ends = np.atleast_1d(arrays["units_spike_index"]).astype(np.int64)
        ids = np.atleast_1d(arrays["units_id"]).astype(np.int64)
        elec = np.atleast_1d(arrays["units_electrode"]).astype(np.int64)
        start = 0
        for k in range(int(u["count"])):
            row = dict(spike_times=times[start:ends[k]], id=int(ids[k]))
            if has_el:
                row["electrodes"] = [int(elec[k])] if elec[k] >= 0 else []   # every row needs the column
            for c in ucols:
                if c["kind"] == "text":
                    row[c["name"]] = as_list(c["values"])[k]
                elif c["kind"] == "bool":
                    row[c["name"]] = bool(np.atleast_1d(arrays[c["key"]])[k])
                else:
                    row[c["name"]] = float(np.atleast_1d(arrays[c["key"]])[k])
            nwb.add_unit(**row)
            start = int(ends[k])

    # --- trials -------------------------------------------------------------------------
    t = st.get("trials")
    if t and int(t["count"]) > 0:
        tcols = as_list(t["columns"])
        for c in tcols:
            nwb.add_trial_column(name=c["name"], description=c["description"])
        t0 = np.atleast_1d(arrays["trials_start_time"])
        t1 = np.atleast_1d(arrays["trials_stop_time"])
        for k in range(int(t["count"])):
            row = dict(start_time=float(t0[k]), stop_time=float(t1[k]))
            for c in tcols:
                if c["kind"] == "text":
                    row[c["name"]] = as_list(c["values"])[k]
                elif c["kind"] == "bool":
                    row[c["name"]] = bool(np.atleast_1d(arrays[c["key"]])[k])
                else:
                    row[c["name"]] = float(np.atleast_1d(arrays[c["key"]])[k])
            nwb.add_trial(**row)

    # --- digital lines and the periods erased -------------------------------------------
    for ev in as_list(st.get("events")):
        iv = np.atleast_2d(arrays[ev["key"]])
        if iv.size == 0:
            continue                        # a line without a pulse makes no table
        ti = TimeIntervals(name=ev["name"], description=ev["description"])
        for a, b in iv:
            ti.add_interval(start_time=float(a), stop_time=float(b))
        nwb.add_time_intervals(ti)
    if "invalid_times" in arrays.files:
        iv = np.atleast_2d(arrays["invalid_times"])
        if iv.size:
            nwb.add_invalid_times_column(name="reason", description="why the period is invalid")
            for a, b in iv:
                nwb.add_invalid_time_interval(start_time=float(a), stop_time=float(b), reason=st.get("invalid_reason", ""))
    return nwb


def inspect(path):
    from nwbinspector import inspect_nwbfile
    out = []
    for m in inspect_nwbfile(nwbfile_path=path):
        if m is None:
            continue
        out.append({
            "importance": m.importance.name,
            "severity": m.severity.name,
            "check": m.check_function_name,
            "message": m.message,
            "object_type": m.object_type,
            "object_name": m.object_name,
            "location": m.location or "",
        })
    return out


def times_digest(times):
    """SHA-256 of spike times as little-endian float64, in order: the same bytes in the file as staged."""
    return hashlib.sha256(np.ascontiguousarray(times, dtype="<f8").tobytes()).hexdigest()


def staged_units(st, arrays):
    """What the finished file must hold of the units, from the staged arrays: count, spikes, digest.

    None without units. Called while the staging archive is open."""
    u = st.get("units")
    if not (u and int(u["count"]) > 0):
        return None
    ends = np.atleast_1d(arrays["units_spike_index"]).astype(np.int64)
    times = np.atleast_1d(arrays["units_spike_times"])[: int(ends[-1])]
    return {"count": int(u["count"]), "spikes": int(times.size), "sha256": times_digest(times)}


def compare_units(expected, n_units, times):
    """The mismatches between the staged units and what was read back ([] = equal).

    expected is staged_units' answer (None: no units staged), n_units the number of units in the file
    and times the file's spike times, every unit's one after the other."""
    if expected is None:
        return [] if n_units == 0 else ["the file holds %d units, none were staged" % n_units]
    problems = []
    if n_units != expected["count"]:
        problems.append("%d units in the file, %d staged" % (n_units, expected["count"]))
    if int(times.size) != expected["spikes"]:
        problems.append("%d spike times in the file, %d staged" % (int(times.size), expected["spikes"]))
    elif times_digest(times) != expected["sha256"]:
        problems.append("the spike times in the file differ from the staged ones (SHA-256 %s, staged %s)"
                        % (times_digest(times), expected["sha256"]))
    return problems


CSD_CHUNK = 65536   # samples hashed at a time


def chunk_digest(blocks):
    """SHA-256 of float32 sample blocks (samples x points) as little-endian bytes, in order."""
    h = hashlib.sha256()
    for b in blocks:
        h.update(np.ascontiguousarray(b, dtype="<f4").tobytes())
    return h.hexdigest()


def point_columns(pts, arrays):
    """The staged point table's columns by name: text as lists, numbers as float arrays (None without a table)."""
    if not pts:
        return None
    out = {}
    for c in as_list(pts["columns"]):
        if c["kind"] == "text":
            out[c["name"]] = [str(v) for v in as_list(c["values"])]
        else:
            out[c["name"]] = np.atleast_1d(arrays[c["key"]]).astype("f8")
    return out


def staged_csd(st, folder, arrays):
    """What the finished file must hold of the CSD, from the staged arrays: None without one.

    shape (samples, points), the SHA-256 of its float32 samples, unit, rate, conversion and the point
    table's columns. Called while the staging archive is open."""
    for sig in as_list(st.get("signals")):
        if sig.get("kind") != "csd":
            continue
        data = np.load(os.path.join(folder, sig["file"]), mmap_mode="r")   # (points, samples)
        n_c, n_t = data.shape
        digest = chunk_digest(data[:, a:a + CSD_CHUNK].T for a in range(0, n_t, CSD_CHUNK))
        return {"shape": [int(n_t), int(n_c)], "sha256": digest, "unit": sig["unit"],
                "rate": float(arrays[sig["rate_key"]]), "conversion": float(arrays[sig["conversion_key"]]),
                "points": point_columns(sig.get("points"), arrays)}
    return None


def read_csd(nwb):
    """The CSD as the finished file holds it (same keys as staged_csd's answer); None without one.

    Called while the file is open."""
    if "ecephys" not in nwb.processing:
        return None
    mod = nwb.processing["ecephys"]
    ts = mod.data_interfaces.get("CSD")
    if ts is None:
        return None
    data = ts.data
    n_t, n_c = data.shape
    digest = chunk_digest(data[a:a + CSD_CHUNK] for a in range(0, n_t, CSD_CHUNK))
    table = mod.data_interfaces.get("CSD_points")
    points = None
    if table is not None:
        points = {}
        for name in table.colnames:
            col = table[name][:]
            if len(col) and isinstance(col[0], str):
                points[name] = [str(v) for v in col]
            else:
                points[name] = np.asarray(col, dtype="f8")
    return {"shape": [int(n_t), int(n_c)], "sha256": digest, "unit": ts.unit, "rate": float(ts.rate),
            "conversion": float(ts.conversion), "points": points}


def compare_csd(expected, got):
    """The mismatches between the staged CSD and the file's ([] = equal).

    Both are staged_csd's / read_csd's answers: None for no CSD."""
    if expected is None:
        return [] if got is None else ["the file holds a CSD, none was staged"]
    if got is None:
        return ["the file holds no CSD"]
    problems = []
    if got["shape"] != expected["shape"]:
        problems.append("CSD of %s samples x points in the file, %s staged" % (got["shape"], expected["shape"]))
    elif got["sha256"] != expected["sha256"]:
        problems.append("the CSD samples in the file differ from the staged ones")
    for key in ("unit", "rate", "conversion"):
        if got[key] != expected[key]:
            problems.append("CSD %s %r in the file, %r staged" % (key, got[key], expected[key]))
    ep, gp = expected["points"], got["points"]
    if ep is None or gp is None:
        if ep is not gp:
            problems.append("the CSD point table is %s" % ("missing in the file" if gp is None else "not staged"))
    else:
        for name, want in ep.items():
            have = gp.get(name)
            if have is None:
                problems.append("CSD_points has no column %s" % name)
            elif isinstance(want, list):
                if list(have) != want:
                    problems.append("CSD_points column %s differs from the staged one" % name)
            elif not np.array_equal(np.asarray(have, dtype="f8"), want, equal_nan=True):
                problems.append("CSD_points column %s differs from the staged one" % name)
    return problems


def verify(path, expected, expected_csd=None):
    """Reopen the finished file with pynwb and compare its units, and its CSD, with the staged ones.

    Returns {"state": "verified" | "mismatch" | "unchecked", "message", "units", "spikes", "sha256"}.
    "unchecked" says the file could not be read back here (no pynwb read path, an unreadable file):
    a report, not a failure of the export; "mismatch" means the file is not what was staged."""
    out = {"state": "unchecked", "message": "", "units": None, "spikes": None, "sha256": None}
    try:
        from pynwb import NWBHDF5IO
        with NWBHDF5IO(path, "r") as io:
            nwb = io.read()
            units = nwb.units
            n_units = 0 if units is None else len(units)
            if n_units:
                times = np.concatenate([np.asarray(units.get_unit_spike_times(i), dtype="<f8") for i in range(n_units)])
            else:
                times = np.zeros(0, dtype="<f8")
            got_csd = read_csd(nwb)
        out["units"] = int(n_units)
        out["spikes"] = int(times.size)
        out["sha256"] = times_digest(times)
        problems = compare_units(expected, n_units, times) + compare_csd(expected_csd, got_csd)
        if problems:
            out["state"] = "mismatch"
            out["message"] = "; ".join(problems)
        else:
            out["state"] = "verified"
            out["message"] = ("%d units, %d spike times and their checksum equal the staged ones" % (n_units, times.size)
                              if expected is not None else "reopened with pynwb; no units staged")
            if expected_csd is not None:
                out["message"] += ("; CSD of %d samples x %d points (samples by checksum, unit, rate, conversion "
                                   "and point table) equal the staged one" % tuple(expected_csd["shape"]))
    except Exception as e:  # noqa: BLE001 - a check that cannot run is reported, never fatal
        out["state"] = "unchecked"
        out["message"] = "could not read the file back: %s: %s" % (type(e).__name__, e)
    return out


def main(stage_path):
    folder = os.path.dirname(os.path.abspath(stage_path))
    status_path = os.path.join(folder, "nwb_status.json")
    partial = None
    try:
        from pynwb import NWBHDF5IO
        with open(stage_path, encoding="utf-8") as f:
            st = json.load(f)
        if st.get("format") != "ephys_analysis-nwb-stage/1":
            raise ValueError("unknown staging format %r" % st.get("format"))
        target = st["target"]
        tdir, tname = os.path.split(target)
        partial = os.path.join(tdir, "~" + os.path.splitext(tname)[0] + ".partial.nwb")
        if os.path.exists(partial):
            os.remove(partial)
        with np.load(os.path.join(folder, "stage.npz"), allow_pickle=False) as arrays:
            expected, expected_csd, expected_error = None, None, ""
            try:
                expected = staged_units(st, arrays)
                expected_csd = staged_csd(st, folder, arrays)
            except Exception as e:  # noqa: BLE001 - the check is reported unchecked below; the export goes on
                expected_error = "could not summarize the staged units or CSD: %s: %s" % (type(e).__name__, e)
            nwb = build(st, folder, arrays)
            with NWBHDF5IO(partial, "w") as io:
                io.write(nwb)
        messages = None
        if st.get("inspect", True):
            try:
                messages = inspect(partial)
            except Exception as ie:  # noqa: BLE001 - the file is complete; a checker failure must not discard it
                messages = [{"importance": "ERROR", "severity": "HIGH", "check": "nwbinspector",
                             "message": "nwbinspector could not check the file: %s: %s" % (type(ie).__name__, ie),
                             "object_type": "", "object_name": "", "location": ""}]
        os.replace(partial, target)
        if expected_error:
            verified = {"state": "unchecked", "message": expected_error, "units": None, "spikes": None, "sha256": None}
        else:
            verified = verify(target, expected, expected_csd)
        status = {"state": "done", "file": target, "inspector": messages, "verified": verified,
                  "versions": versions()}
        with open(status_path, "w", encoding="utf-8") as f:
            json.dump(status, f, indent=1)
        print("NWB_EXPORT_DONE")
        return 0
    except Exception as e:  # noqa: BLE001 - every failure is reported to MATLAB
        if partial is not None and os.path.exists(partial):
            try:
                os.remove(partial)          # never leave half a file behind
            except OSError:
                pass
        status = {"state": "error", "message": "%s: %s" % (type(e).__name__, e),
                  "traceback": traceback.format_exc(), "versions": versions()}
        try:
            with open(status_path, "w", encoding="utf-8") as f:
                json.dump(status, f, indent=1)
        finally:
            print(traceback.format_exc(), file=sys.stderr)
            print("NWB_EXPORT_ERROR")
        return 1


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("usage: nwb_export.py <stage.json>", file=sys.stderr)
        print("NWB_EXPORT_ERROR")
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
