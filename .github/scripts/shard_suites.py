#!/usr/bin/env python3
"""Split the MATLAB test suites of a CI run over parallel jobs (shards) of about equal time.

Usage: python shard_suites.py [--max-shards N] [--target SECONDS] SUITES...
       python shard_suites.py --learn LOG [LOG ...]
    SUITES      "all", "none", or suite names as select_suites.py prints them
                (one argument with spaces, or several)
    --max-shards  the most jobs to split over (default 8)
    --target    seconds of tests a job should hold before another is added
                (default 600)
    --learn     read the seconds each suite and section took from the logs of
                a run's test jobs (the "Summary" table and the
                "[test_X 5d.add: 12.3 s]" lines) and write them to
                suite_seconds.json beside this script. Give the logs of every
                test job of one run that ran every suite, for example
                  gh api repos/OWNER/REPO/actions/jobs/JOB_ID/logs > shard1.log

Prints one line of JSON for the workflow's matrix:
    {"include": [{"shard": 1, "of": 3, "suites": "test_A test_B:1,2", "minutes": 14}, ...]}
("include" is empty for "none"). With GITHUB_STEP_SUMMARY set, appends the
shards and their expected minutes to the job summary.

How it splits
- Each suite costs the seconds suite_seconds.json holds for it (the median of
  the known suites when it holds none). The times only balance the jobs: every
  suite asked for is in exactly one shard whatever the file says, and the
  suites and sections are always read from the working tree.
- The number of shards is the total over --target, rounded, at least one and
  at most --max-shards.
- A suite that takes sections (TestSections) and is longer than one shard's
  share is cut into runs of consecutive sections, "test_X:1,1b,2", one run per
  shard. Every section is named in exactly one run. A section whose id is
  another's up to a dot ("5h.align" under "5h") goes with it, since naming
  "5h" runs both. The suite's fixture runs in each of its shards, as do the
  sections a named one declares it needs (Needs), so those run more than once.
  A suite is left whole when one of its S.wants guards would run under no
  named section.
- An item given with sections ("test_X:5i,5j", as select_suites.py --sections
  prints on a pull request) runs those sections only, and is cut the same way
  when it is longer than one shard's share. A chosen id under another chosen
  one ("5h.align" with "5h") is dropped: the other runs it.
- The items go, longest first, to the shard with the least time so far; two
  runs of one suite never share a shard (run_all_tests takes a suite once).
"""
import argparse
import json
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import select_suites  # noqa: E402  (suite_files, read, ACCEPTS, median: one list of suites for CI)

TIMINGS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "suite_seconds.json")
# the section ids exactly as TestSections.list reads them (run_all_tests refuses any other id)
SEC_CALL = re.compile(r'S\.sec\("([^"]+)"')
SEC_HEADER = re.compile(r"fprintf\('\\n== (\S+)\. ")
WANTS_CALL = re.compile(r'S\.wants\("([^"]+)"')
# a job log line: an optional timestamp, then MATLAB's output
STAMP = re.compile(r"^\ufeff?\d{4}-\d\d-\d\dT[\d:.]+Z ")
SUMMARY_ROW = re.compile(r'^\s*"(test_\w+)"\s+"([^"]*)"\s+(?:true|false)\s+([\d.eE+-]+)\s')
SECTION_LINE = re.compile(r"^\s*\[(test_\w+) (\S+): ([\d.]+) s\]\s*$")


def load_timings():
    try:
        with open(TIMINGS, encoding="utf-8") as fh:
            data = json.load(fh)
    except OSError:
        data = {}
    return data.get("suites", {}), data.get("sections", {}), data.get("setup", {})


def under(sid, parent):
    """True when section SID runs when PARENT is named: the same id, or PARENT is its prefix up to a dot."""
    return sid == parent or sid.startswith(parent + ".")


def section_units(text, chosen=None):
    """[(id to name, [the section ids that run with it])] of a suite's text, in file order; [] when the
    suite cannot be cut (it takes no sections, has fewer than two, or has an S.wants guard no named id runs).
    CHOSEN (ids, "5d" for every 5d.*) keeps to those sections, named as they were chosen."""
    if not select_suites.ACCEPTS.search(text):
        return []
    ids = SEC_CALL.findall(text) or SEC_HEADER.findall(text)
    ids = list(dict.fromkeys(ids))
    if chosen is None:
        names = ids
    else:   # in file order, by the first section each runs
        first = {c: next((k for k, i in enumerate(ids) if under(i, c)), len(ids)) for c in dict.fromkeys(chosen)}
        names = sorted(first, key=first.get)
    tops = [i for i in names if not any(i != p and under(i, p) for p in names)]
    if chosen is None and any(not any(under(w, t) for t in tops) for w in WANTS_CALL.findall(text)):
        return []
    units = [(t, [i for i in ids if under(i, t)]) for t in tops]
    return units if len(units) > 1 else []


def cut(suite, units, sec_seconds, setup, default, share):
    """SUITE's units in runs of consecutive sections of about SHARE seconds each: [(item, seconds)]."""
    costs = [sum(sec_seconds.get(i, default) for i in members) for _, members in units]
    n = max(1, math.ceil((sum(costs) + setup) / share))
    if n == 1:
        return None
    per_run = sum(costs) / n
    runs, ids, held = [], [], 0.0
    for k, ((top, _), c) in enumerate(zip(units, costs)):
        left = len(units) - k            # units still to place, this one included
        open_runs = n - len(runs)        # runs still to fill, the current one included
        if ids and open_runs > 1 and (held + c / 2 > per_run or left < open_runs):
            runs.append((ids, held))
            ids, held = [], 0.0
        ids.append(top)
        held += c
    runs.append((ids, held))
    return [(f"{suite}:{','.join(r)}", s + setup) for r, s in runs]


def plan(wanted, max_shards, target):
    """The shards for the items WANTED (suite names, or "suite:ids"): [(items in order, seconds)]."""
    suite_seconds, section_seconds, setups = load_timings()
    files = select_suites.suite_files()
    default = select_suites.median(list(suite_seconds.values())) or 30.0
    known = []
    for item in wanted:
        suite, _, ids = item.partition(":")
        if suite not in files:
            sys.exit(f"shard_suites: no test suite named {suite}")
        secs = section_seconds.get(suite, {})
        if ids:   # some sections only (select_suites.py --sections, or chosen by hand)
            sec_default = select_suites.median(list(secs.values())) or default
            cost = setups.get(suite, 0.0) + sum(
                sum(t for sid, t in secs.items() if under(sid, w)) or sec_default for w in ids.split(","))
        else:
            cost = suite_seconds.get(suite, default)
        known.append((item, suite, cost))
    total = sum(c for _, _, c in known)
    n = max(1, min(max_shards, math.floor(total / target + 0.5)))
    share = total / n
    items = []
    for item, suite, cost in known:
        pieces = None
        if cost > share and n > 1:
            chosen = item.partition(":")[2].split(",") if ":" in item else None
            units = section_units(select_suites.read(files[suite]), chosen)
            if units:
                secs = section_seconds.get(suite, {})
                sec_default = select_suites.median(list(secs.values())) or default
                pieces = cut(suite, units, secs, setups.get(suite, 0.0), sec_default, share)
        for piece, c in (pieces or [(item, cost)]):
            items.append((piece, suite, c))
    n = max(n, max((sum(1 for _, s, _ in items if s == suite) for _, suite, _ in items), default=1))
    shards = [{"items": [], "suites": set(), "seconds": 0.0} for _ in range(n)]
    order = {piece: k for k, (piece, _, _) in enumerate(items)}
    for piece, suite, c in sorted(items, key=lambda it: -it[2]):
        free = [s for s in shards if suite not in s["suites"]]
        s = min(free, key=lambda s: s["seconds"])
        s["items"].append(piece)
        s["suites"].add(suite)
        s["seconds"] += c
    shards = [s for s in shards if s["items"]]
    return [(sorted(s["items"], key=order.get), s["seconds"]) for s in shards]


def check_cover(wanted, shards):
    """Stop unless the shards hold what was asked for, each suite's sections once: nothing lost, nothing twice."""
    files = select_suites.suite_files()
    held = {}
    for items, _ in shards:
        for item in items:
            suite, _, ids = item.partition(":")
            held.setdefault(suite, []).append(ids)
    asked = {}
    for item in wanted:
        suite, _, ids = item.partition(":")
        asked.setdefault(suite, []).append(ids)
    if set(held) != set(asked):
        sys.exit(f"shard_suites: the shards hold other suites than asked for: {sorted(set(held) ^ set(asked))}")
    for suite, parts in held.items():
        if parts == asked[suite]:
            continue   # as asked for: whole, or its chosen sections in one run
        if any(p == "" for p in parts) or len(asked[suite]) != 1:
            sys.exit(f"shard_suites: {suite} is in the shards both whole and in part")
        named = [i for p in parts for i in p.split(",")]
        chosen = asked[suite][0].split(",") if asked[suite][0] else None
        tops = [t for t, _ in section_units(select_suites.read(files[suite]), chosen)]
        if sorted(named) != sorted(tops):
            sys.exit(f"shard_suites: the runs of {suite} do not name each of its sections once")


def learn(logs):
    """Write suite_seconds.json from the job logs LOGS of one run that ran every suite."""
    suites, sections, rows = {}, {}, {}
    for path in logs:
        with open(path, encoding="utf-8", errors="replace") as fh:
            ended = False   # past the Summary table: the run is over
            for line in fh:
                line = STAMP.sub("", line.rstrip("\r\n"))
                m = SUMMARY_ROW.match(line)
                if m:
                    ended = True
                    suites[m.group(1)] = suites.get(m.group(1), 0.0) + float(m.group(3))
                    rows[m.group(1)] = rows.get(m.group(1), 0) + 1
                    continue
                m = SECTION_LINE.match(line)
                # a section closed after the run ended (its suite's workspace was still held) was timed
                # to that moment, not to the section's end: its time is unknown, and counts as setup
                if m and m.group(2) != "sections" and not ended:
                    per = sections.setdefault(m.group(1), {})
                    per[m.group(2)] = max(per.get(m.group(2), 0.0), float(m.group(3)))   # a needed section runs in several shards
    if not suites:
        sys.exit("shard_suites: no Summary table in the logs given")
    files = select_suites.suite_files()
    missing = sorted(set(files) - set(suites))
    if missing:
        print(f"shard_suites: no time in these logs for {', '.join(missing)}; "
              "their old times are dropped (give the logs of every test job of a full run)", file=sys.stderr)
    # the fixture: what a suite's runs took beyond their sections, per run. Only from a run that
    # held the suite whole: in a split run the needed sections run more than once.
    _, _, old_setup = load_timings()
    setup = {}
    for suite, per in sections.items():
        if suite not in suites:
            continue
        if rows[suite] == 1:
            setup[suite] = round(max(0.0, suites[suite] - sum(per.values())), 1)
        else:
            setup[suite] = old_setup.get(suite, 0.0)
            suites[suite] = sum(per.values()) + setup[suite]
    data = {
        "comment": "Seconds each suite and section took in CI; written by shard_suites.py --learn, "
                   "read by it to balance the shards. Wrong or missing times only unbalance them.",
        "suites": {k: round(v, 1) for k, v in sorted(suites.items())},
        "sections": {k: sections[k] for k in sorted(sections) if k in suites},
        "setup": dict(sorted(setup.items())),
    }
    with open(TIMINGS, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, indent=1)
        fh.write("\n")
    print(f"{TIMINGS}: {len(suites)} suites, {sum(suites.values()) / 60:.0f} min")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("suites", nargs="*")
    ap.add_argument("--max-shards", type=int, default=8)
    ap.add_argument("--target", type=float, default=600.0)
    ap.add_argument("--learn", nargs="+", metavar="LOG")
    a = ap.parse_args()
    if a.learn:
        learn(a.learn)
        return
    wanted = [w for arg in a.suites for w in arg.split()]
    if not wanted:
        ap.error("give the suites, all or none")
    if a.max_shards < 1 or a.target <= 0:
        ap.error("--max-shards and --target are positive")
    if wanted == ["none"]:
        shards = []
    else:
        if wanted == ["all"]:
            wanted = list(select_suites.suite_files())
        wanted = list(dict.fromkeys(wanted))
        shards = plan(wanted, a.max_shards, a.target)
        check_cover(wanted, shards)
    include = [{"shard": k + 1, "of": len(shards), "suites": " ".join(items), "minutes": round(sec / 60)}
               for k, (items, sec) in enumerate(shards)]
    print(json.dumps({"include": include}))
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary and include:
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write(f"\n### Shards: {len(include)}\n\n| Shard | Expected | Suites |\n| --- | --- | --- |\n")
            for s in include:
                fh.write(f"| {s['shard']} | {s['minutes']} min | `{s['suites']}` |\n")


if __name__ == "__main__":
    main()
