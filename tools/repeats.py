#!/usr/bin/env python3
"""The repeat-fault measure: the record of faults that come back from a known cause, and its numbers (debate A FINAL, 2026-12-16, sections 1-2).

THE RECORD  Append-only JSON lines OUTSIDE git, one file per session: `<parent of the repo>/.wades/repeats/<session>.jsonl` (the folder of
tools/wade_db.py OUT; LEVI_REPEATS overrides it, the tests use that). Nothing here ever rewrites a line; a correction is a new line.
  event  {"kind":"event","id","time","session","cause","disposition":"escaped"|"blocked","observer","source","note"}
         escaped = the harm happened (it reached the maintainer, a release, or a reviewer after a report), dated at the event, however late found;
         blocked = a control stopped the attempt before the harm.
  run    {"kind":"run","id","time","session","control","result":"pass"|"block"|"error"|"report","detail","agent" (a subagent's id, when the call was its)}: one line for each run of a control
         (the hook tools/hook_python_stdin.py, .githooks/pre-push, each blind re-derivation of a number). A `block` run is a blocked attempt.
  read   {"kind":"read","id","time","window":[from,to],"messages","corrections","repeat_corrections","calibration":"k/5","model"}: the weekly
         read of the maintainer's messages by a Claude Haiku agent (docs/processes.md row `repeats-read`). Its C and T count only with
         calibration 4/5 or better and 100 messages or more.
  minutes {"kind":"minutes","id","time","minutes"}: the maintainer's own estimate of his weekly minutes on corrections, unblocking, reviews
         and model upkeep (M). Reported, no threshold.

THE NUMBERS  (per active day = a day with any line in the record)
  A = attempts of a known cause = R + B; R = escaped events; B = blocked events + `block` runs; N = causes whose first event is in the window.
  C, T = repeat corrections and all corrections per 100 maintainer messages; M = the newest minutes line. What has no line is UNVERIFIED, never 0.
  Slices: from --since (the day the controls went in), groups of 7 active days. The baseline is 2026-12-16 (13 events, 4 causes: `seed`).

    python -B tools/repeats.py report [--since 2026-12-17]   the numbers, overall and per 7-active-day slice
    python -B tools/repeats.py seed                         the 13 events of 2026-12-16 (once: the ids make a second run a no-op)
    python -B tools/repeats.py event --cause C --disposition escaped|blocked --observer O --source S [--note N] [--time T] [--session S]
    python -B tools/repeats.py run --control C --result pass|block|error|report [--detail D]     prints the run id
    python -B tools/repeats.py read --from D --to D --messages N --corrections T --repeat-corrections C --calibration 4/5 --model M
    python -B tools/repeats.py minutes N
    python -B tools/repeats.py tags FILE   every `[checked: <run>]` tag in FILE names a `rederive` run that passed; exit 1 when one does not
Tests: tools/test_repeats.py. Standard library only (the hook imports this file on every shell call).
"""
import argparse
import glob
import json
import os
import re
import sys
import time
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CAUSES = {
    "python-stdin": "a Python that takes its code from stdin (`python -`) is run",
    "live-check-no-proof": "a live-check row without a proof entry",
    "doc-missing-file": "a doc cites a file that is not in the repository",
    "unchecked-number": "a number passed on to the maintainer before an independent check",
}
DISPOSITIONS = ("escaped", "blocked")
RESULTS = ("pass", "block", "error", "report")      # report: a control in report-only mode found something and let the call go (tools/hook_delete_guard.py)
SLICE = 7
MIN_MESSAGES = 100
MIN_CALIBRATION = 4
TAG = re.compile(r"\[checked: ([^\]\s]+)\]")
SAFE = re.compile(r"[^A-Za-z0-9_.-]")

FACTS = ".tmp/debates/facts.md"          # the session's facts file of 2026-12-16 (outside git); the line numbers below are its rows
SEED = ([("python-stdin", "escaped", "the PM session", FACTS + " line 23", "agent run %d of 6 of `python -`" % k) for k in range(1, 7)]
        + [("unchecked-number", "escaped", "a review after the report", FACTS + " line 24", n) for n in
           ("11,000 reported, 8,200 after review", "\"22 of 22\" reported, 15 proven after review", "a parry result 19 vs 12 from an unfair comparison")]
        + [("doc-missing-file", "escaped", "the PM session", FACTS + " line 25", "a doc cited a log path that is not in the repo (%d of 2)" % k) for k in (1, 2)]
        + [("live-check-no-proof", "blocked", "the release gate", FACTS + " line 26", "release stop: a live-check row without a proof entry"),
           ("live-check-no-proof", "blocked", "the PM session", FACTS + " line 26", "near miss: a live-check row without a proof entry")])
SEED_DAY = "2026-12-16"


def folder():
    return os.environ.get("LEVI_REPEATS") or os.path.join(os.path.dirname(ROOT), ".wades", "repeats")


def now_iso():
    return time.strftime("%Y-%m-%dT%H:%M:%S")


def append(line, session):
    d = folder()
    os.makedirs(d, exist_ok=True)
    name = SAFE.sub("_", session or "unknown")[:80] or "unknown"
    with open(os.path.join(d, name + ".jsonl"), "a", encoding="utf-8") as f:
        f.write(json.dumps(line, sort_keys=True) + "\n")
    return line["id"]


def new_id(prefix):
    return "%s-%s-%s" % (prefix, time.strftime("%Y%m%d%H%M%S"), uuid.uuid4().hex[:8])


def add_run(control, result, session=None, detail="", when=None, agent=None):
    if result not in RESULTS:
        raise ValueError("result must be one of %s" % (RESULTS,))
    line = {"kind": "run", "id": new_id("r"), "time": when or now_iso(), "session": session or "unknown",
            "control": control, "result": result, "detail": (detail or "")[:300]}
    if agent:
        line["agent"] = str(agent)
    return append(line, session)


def add_event(cause, disposition, observer, source, note="", session=None, when=None, eid=None):
    if disposition not in DISPOSITIONS:
        raise ValueError("disposition must be one of %s" % (DISPOSITIONS,))
    if not observer or not source:
        raise ValueError("an event needs its observer and its source")
    return append({"kind": "event", "id": eid or new_id("e"), "time": when or now_iso(), "session": session or "unknown", "cause": cause,
                   "disposition": disposition, "observer": observer, "source": source, "note": note}, session)


def load(path=None):
    """All lines of all files, deduplicated by id (the first wins). A line that is not JSON is counted, never guessed."""
    seen, out, bad = set(), {"event": [], "run": [], "read": [], "minutes": []}, 0
    for p in sorted(glob.glob(os.path.join(path or folder(), "*.jsonl"))):
        with open(p, encoding="utf-8", errors="replace") as f:
            for raw in f:
                raw = raw.strip()
                if not raw:
                    continue
                try:
                    d = json.loads(raw)
                except ValueError:
                    bad += 1
                    continue
                if not isinstance(d, dict) or d.get("kind") not in out or not d.get("id"):
                    bad += 1
                    continue
                if d["id"] in seen:
                    continue
                seen.add(d["id"])
                out[d["kind"]].append(d)
    out["bad"] = bad
    return out


def day(d):
    return str(d.get("time", ""))[:10]


def numbers(rec, days):
    """A, R, B, N (per active day) for the active days `days` (a set of 'YYYY-MM-DD')."""
    n = len(days) or 0
    ev = [e for e in rec["event"] if day(e) in days]
    blocks = [r for r in rec["run"] if day(r) in days and r.get("result") == "block"]
    errors = [r for r in rec["run"] if day(r) in days and r.get("result") == "error"]
    first = {}
    for e in sorted(rec["event"], key=lambda e: e.get("time", "")):
        first.setdefault(e.get("cause"), day(e))
    R = sum(e.get("disposition") == "escaped" for e in ev)
    B = sum(e.get("disposition") == "blocked" for e in ev) + len(blocks)
    N = sum(1 for c, d in first.items() if d in days)
    per = (lambda x: round(x / float(n), 2)) if n else (lambda x: None)
    by_cause = {}
    for e in ev:
        by_cause.setdefault(e.get("cause"), [0, 0])[e.get("disposition") == "blocked"] += 1
    for r in blocks:
        by_cause.setdefault(r.get("control"), [0, 0])[1] += 1
    return {"days": n, "A": per(R + B), "R": per(R), "B": per(B), "N": N, "counts": {"A": R + B, "R": R, "B": B},
            "errors": len(errors), "by_cause": by_cause}


def corrections(rec, days):
    """C and T per 100 messages from the reads inside the days; UNVERIFIED unless calibrated and 100 messages or more."""
    reads = [r for r in rec["read"] if day(r) in days]
    ok = [r for r in reads if int(str(r.get("calibration", "0/5")).split("/")[0] or 0) >= MIN_CALIBRATION]
    msgs = sum(int(r.get("messages", 0)) for r in ok)
    if not ok or msgs < MIN_MESSAGES:
        why = "no read" if not reads else ("no calibrated read (4 of 5 known corrections)" if not ok else "%d messages, %d needed" % (msgs, MIN_MESSAGES))
        return {"C": "UNVERIFIED (%s)" % why, "T": "UNVERIFIED (%s)" % why}
    return {"C": round(100.0 * sum(int(r.get("repeat_corrections", 0)) for r in ok) / msgs, 2),
            "T": round(100.0 * sum(int(r.get("corrections", 0)) for r in ok) / msgs, 2), "messages": msgs}


def active_days(rec):
    return sorted({day(d) for k in ("event", "run") for d in rec[k] if day(d)})


def report(rec, since=None):
    days = active_days(rec)
    lines = ["repeats: %d events, %d runs, %d reads, %d unreadable lines; %d active days" % (
        len(rec["event"]), len(rec["run"]), len(rec["read"]), rec.get("bad", 0), len(days))]
    base = numbers(rec, {SEED_DAY}) if SEED_DAY in days else None
    lines.append("baseline %s: %s" % (SEED_DAY, fmt(base) if base else "UNVERIFIED (no line on that day: run `seed`)"))
    after = [d for d in days if since and d >= since]
    for k in range(0, len(after), SLICE):
        chunk = after[k:k + SLICE]
        nb = numbers(rec, set(chunk))
        cc = corrections(rec, set(chunk))
        lines.append("slice %s..%s (%d active days%s): %s; C %s, T %s" % (chunk[0], chunk[-1], len(chunk), "" if len(chunk) == SLICE else ", OPEN",
                                                                         fmt(nb), cc["C"], cc["T"]))
    if since and not after:
        lines.append("no active day since %s: every slice UNVERIFIED" % since)
    mins = sorted(rec["minutes"], key=lambda m: m.get("time", ""))
    lines.append("M: %s" % ("%s minutes a week (%s)" % (mins[-1].get("minutes"), day(mins[-1])) if mins else "UNVERIFIED (no estimate yet)"))
    errs = sum(r.get("result") == "error" for r in rec["run"])
    if errs:
        lines.append("control errors: %d run lines say `error` (a hook that failed open): read them" % errs)
    return lines


def fmt(nb):
    return "A %s, R %s, B %s per active day (A %d = R %d + B %d), N %d; by cause %s" % (
        nb["A"], nb["R"], nb["B"], nb["counts"]["A"], nb["counts"]["R"], nb["counts"]["B"], nb["N"],
        ", ".join("%s %d/%d" % (c, v[0], v[1]) for c, v in sorted(nb["by_cause"].items())) or "none")


def seed():
    have = {e["id"] for e in load()["event"]}
    added = 0
    count = {}
    for cause, disp, observer, source, note in SEED:
        count[cause] = count.get(cause, 0) + 1
        eid = "%s-%s-%d" % (SEED_DAY, cause, count[cause])
        if eid in have:
            continue
        add_event(cause, disp, observer, source, note, session="seed-" + SEED_DAY, when=SEED_DAY + "T00:00:00", eid=eid)
        added += 1
    return added


def check_tags(text, rec):
    """The tags of a report that name no passing `rederive` run."""
    ok = {r["id"] for r in rec["run"] if r.get("control") == "rederive" and r.get("result") == "pass"}
    tags = TAG.findall(text)
    return tags, [t for t in tags if t not in ok]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("report")
    r.add_argument("--since")
    sub.add_parser("seed")
    e = sub.add_parser("event")
    e.add_argument("--cause", required=True)
    e.add_argument("--disposition", required=True, choices=DISPOSITIONS)
    e.add_argument("--observer", required=True)
    e.add_argument("--source", required=True)
    e.add_argument("--note", default="")
    e.add_argument("--time")
    e.add_argument("--session", default="pm")
    u = sub.add_parser("run")
    u.add_argument("--control", required=True)
    u.add_argument("--result", required=True, choices=RESULTS)
    u.add_argument("--detail", default="")
    u.add_argument("--session", default="pm")
    d = sub.add_parser("read")
    for k in ("--from", "--to", "--model", "--calibration"):
        d.add_argument(k, required=True)
    for k in ("--messages", "--corrections", "--repeat-corrections"):
        d.add_argument(k, required=True, type=int)
    m = sub.add_parser("minutes")
    m.add_argument("minutes", type=int)
    t = sub.add_parser("tags")
    t.add_argument("file")
    a = ap.parse_args(argv)
    if a.cmd == "report":
        print("\n".join(report(load(), a.since)))
    elif a.cmd == "seed":
        print("seed: %d events added (%d in the seed)" % (seed(), len(SEED)))
    elif a.cmd == "event":
        print(add_event(a.cause, a.disposition, a.observer, a.source, a.note, session=a.session, when=a.time))
    elif a.cmd == "run":
        print(add_run(a.control, a.result, session=a.session, detail=a.detail))
    elif a.cmd == "read":
        if not re.fullmatch(r"\d/5", a.calibration):
            ap.error("--calibration is k/5: how many of the 5 known corrections of 2026-12-16 the read found")
        print(append({"kind": "read", "id": new_id("read"), "time": now_iso(), "window": [getattr(a, "from"), a.to], "messages": a.messages,
                      "corrections": a.corrections, "repeat_corrections": a.repeat_corrections, "calibration": a.calibration, "model": a.model}, "reads"))
    elif a.cmd == "minutes":
        print(append({"kind": "minutes", "id": new_id("m"), "time": now_iso(), "minutes": a.minutes}, "minutes"))
    elif a.cmd == "tags":
        with open(a.file, encoding="utf-8") as f:
            tags, bad = check_tags(f.read(), load())
        print("%d tags; %s" % (len(tags), "every tag names a passing rederive run" if not bad else "NO passing rederive run for: " + ", ".join(bad)))
        return 1 if bad else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
