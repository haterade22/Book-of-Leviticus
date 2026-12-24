#!/usr/bin/env python3
"""Read the wade files that other players sent (`levi share`, misc_scripts/061) into a store of their own.

    python -B tools/player_import.py add FILE...     check each file and take its new rows
    python -B tools/player_import.py report          each sender: class, wades, deepest ripple, deaths
    python -B tools/player_import.py --store DIR ..  another store (default: %LOCALAPPDATA%/LEVI/players)

The plan: docs/plans/player-data-pipeline.md, step 4. THE FILE COMES FROM A STRANGER, so nothing in it is trusted: it is data and never
code, a row or a field that `levi share` does not write is dropped (KINDS and WHO are read from 061, so the two lists are one), a value has a
type, a size and a limit, and a file with too many bad rows is refused whole. No text of a file is ever printed but a class name that we know.

A SENDER HAS NO NAME. The first file of a sender makes a random id. A later file is the same sender's when its first line has the random number of an
earlier file (4.7.843 and later), or when it holds a `start` row that we have (a share file repeats the newest 3 MB); its known rows are not taken
twice. Two limits, to check by hand before a number counts "three senders": a player on two computers, or on an older version with more than 3 MB
between two files, gets a second id; and a file that copies the public file of another player joins that player's rows.

THE ROWS ARE ANOTHER PLAYER'S (rule 5 of the knowledge base): their artefacts are not known. They are never merged into our own database, and
the store is outside git. Nothing here publishes a number: that needs three senders (the plan, "Merge").
"""
import argparse
import collections
import json
import math
import os
import re
import sys
import time
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import wade_db  # noqa: E402

SHARE = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "misc_scripts", "061_Share_Data.lua")
FORMAT = 1
MAX_BYTES = 8 * 1024 * 1024      # `levi share` stops near 3 MB of records
MAX_LINE = 256 * 1024
MAX_TEXT = 120                   # the longest text of ours is a denizen's or a boon's name
MAX_ITEMS = 2000                 # the entries of one table
MAX_DEPTH = 6
MAX_NUMBER = 1e12
MAX_RIPPLE = 200
MAX_ECHOES = 1000                # of all boons in a `held` row together: the reader makes a row for each
FIRST_DAY = 1790000000           # 2026-09-21, before the first wade log
BAD_SHARE = 0.02                 # more bad rows than this: the file is refused
CLASSES = frozenset("""Alchemist Apostate Bard Blademaster Depthswalker Druid Infernal Jester Magi Monk Occultist Paladin Pariah Priest Psion
Runewarden Sentinel Serpent Shaman Sylvan Unnamable""".split())
PLAIN = re.compile(r"[^\x00-\x1f\x7f<>\\{}]*\Z")


class Refused(Exception):
    pass


def lists(path=SHARE):
    """(kinds, who) as the shipped script writes them: {kind: {field}} and {field: type}."""
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    who = dict(re.findall(r'(\w+) = "(string|number)"', re.search(r"local WHO = \{(.*?)\}", text, re.S).group(1)))
    body = re.search(r"local KINDS = \{(.*?)\n\}", text, re.S).group(1)
    kinds = {}
    for m in re.finditer(r'(?:\["(\w+)"\]|(\w+)) = set\(((?:"[^"]*"(?:\s*\.\.\s*)?)+)\)', body):
        kinds[m.group(1) or m.group(2)] = set(" ".join(re.findall(r'"([^"]*)"', m.group(3))).split())
    if len(kinds) < 10 or "class" not in who:
        raise Refused("the lists KINDS and WHO could not be read from %s" % path)
    return kinds, who


def value(v, depth=0):
    """True when v holds only small plain data."""
    if v is None or isinstance(v, bool):
        return True
    if isinstance(v, int):
        return abs(v) <= MAX_NUMBER              # before isfinite: a whole number of 400 digits is too large for it
    if isinstance(v, float):
        return math.isfinite(v) and abs(v) <= MAX_NUMBER
    if isinstance(v, str):
        return len(v) <= MAX_TEXT and PLAIN.match(v) is not None
    if depth >= MAX_DEPTH or len(v) > MAX_ITEMS:
        return False
    if isinstance(v, dict):
        return all(value(k) and value(x, depth + 1) for k, x in v.items())
    return all(value(x, depth + 1) for x in v)


def number(v, low, high):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and low <= v <= high


def known_class(name):
    """A class of the game, a dragon or an elemental lord; else None."""
    if not isinstance(name, str):
        return None
    ok = name in CLASSES or re.fullmatch(r"(?:(?:Red|Black|Silver|Golden|Blue|Green) )?Dragon", name) \
        or re.fullmatch(r"(?:Air|Earth|Fire|Water)(?: (?:Lord|Lady|Elemental))?", name)
    return name if ok else None


def clean(row, kinds, who, now):
    """The row with only the fields that `levi share` writes, or None."""
    if not isinstance(row, dict) or not isinstance(row.get("e"), str) or row["e"] not in kinds or not number(row.get("t"), FIRST_DAY, now + 86400):
        return None
    out = {k: v for k, v in row.items() if k in kinds[row["e"]] or k in ("t", "e")}
    if not value(out) or ("n" in out and not (number(out["n"], 0, MAX_RIPPLE) and out["n"] == int(out["n"]))):
        return None
    if "n" in out:
        out["n"] = int(out["n"])
    if out["e"] == "held" and not (isinstance(out.get("b"), list) and all(
            isinstance(b, list) and len(b) > 1 and isinstance(b[0], str) and number(b[1] or 1, 0, MAX_ECHOES) for b in out["b"])
            and sum(b[1] or 1 for b in out["b"]) <= MAX_ECHOES):
        return None
    if "who" in out:
        if not isinstance(out["who"], dict):
            return None
        out["who"] = {k: v for k, v in out["who"].items() if k in who and isinstance(v, str if who[k] == "string" else (int, float)) and not isinstance(v, bool)}
        if "class" in out["who"] and not known_class(out["who"]["class"]):
            return None
    return out


def key(row):
    """A row is its kind and its time. Not its text: a later file can name a denizen or a boon that was "?" before, or hold a field more."""
    return "%s %r" % (row["e"], row["t"])


def read_file(path, now=None):
    """The clean rows of one share file, and how many were dropped. Refused: with the reason, never with the file's text."""
    now = time.time() if now is None else now
    if os.path.getsize(path) > MAX_BYTES:
        raise Refused("larger than %d MB" % (MAX_BYTES // 2 ** 20))
    with open(path, "rb") as fh:
        lines = fh.read(MAX_BYTES + 1).split(b"\n")
    kinds, who = lists()

    def parsed(line):
        if len(line) > MAX_LINE:
            return None
        try:
            return json.loads(line.decode("utf-8-sig"), parse_constant=lambda _: None)
        except (ValueError, RecursionError):
            return None

    head = parsed(lines[0])
    if not isinstance(head, dict) or head.get("e") != "share" or head.get("v") != FORMAT:
        raise Refused("not a file of `levi share` (format %d)" % FORMAT)
    rows, bad = [], 0
    for line in lines[1:]:
        if line.strip():
            row = clean(parsed(line), kinds, who, now)
            if row is None:
                bad += 1
            else:
                rows.append(row)
    if not any(r["e"] == "start" for r in rows):
        raise Refused("no start of a wade in it")
    if bad > BAD_SHARE * (bad + len(rows)):
        raise Refused("%d of %d rows are not what `levi share` writes" % (bad, bad + len(rows)))
    number = head.get("id")
    return rows, bad, number if isinstance(number, str) and re.fullmatch(r"[0-9a-f]{12}", number) else None


def numbers(store, sender):
    """The random numbers of a sender's files. A broken list is an empty one: the rows still tell who it is."""
    try:
        with open(os.path.join(store, sender, "numbers.json"), encoding="utf-8") as fh:
            got = json.load(fh)
    except (OSError, ValueError):
        return []
    return got if isinstance(got, list) else []


def senders(store):
    """{id: rows} of the store."""
    out = {}
    for name in sorted(os.listdir(store)) if os.path.isdir(store) else []:
        path = os.path.join(store, name, "wades", "rows.jsonl")
        if re.fullmatch(r"[0-9a-f]{12}", name) and os.path.exists(path):
            with open(path, encoding="utf-8") as fh:
                out[name] = [json.loads(line) for line in fh if line.strip()]
    return out


def write(store, sender, rows):
    folder = os.path.join(store, sender, "wades")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, "rows.jsonl")
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        for row in sorted(rows, key=lambda r: r["t"]):      # a stable sort: rows of one time keep the file's order
            fh.write(json.dumps(row) + "\n")
    os.replace(tmp, path)


def add(store, path, now=None):
    """Take one file. Returns (sender, new rows, dropped rows, a new sender?)."""
    rows, bad, number = read_file(path, now)
    starts = {key(r) for r in rows if r["e"] == "start"}
    known = senders(store)
    mine = [s for s, have in known.items() if number in numbers(store, s) or starts & {key(r) for r in have if r["e"] == "start"}]
    if len(mine) > 1:
        raise Refused("it matches %d senders" % len(mine))
    sender = mine[0] if mine else uuid.uuid4().hex[:12]
    have = known.get(sender, [])
    seen = collections.Counter(key(r) for r in have)
    fresh = []
    for r in rows:
        k = key(r)
        if seen[k] > 0:
            seen[k] -= 1
        else:
            fresh.append(r)
    try:
        summary(have + fresh)       # what cannot be read is not stored: it would stop each later report
    except Exception:               # noqa: BLE001 -- any fault of a stranger's rows, and its text can hold theirs
        raise Refused("its rows cannot be read as wades") from None
    if fresh:
        write(store, sender, have + fresh)
    old = numbers(store, sender)
    if number and number not in old:
        path = os.path.join(store, sender, "numbers.json")
        with open(path + ".tmp", "w", encoding="utf-8") as fh:
            json.dump(old + [number], fh)
        os.replace(path + ".tmp", path)
    return sender, len(fresh), bad, not mine


def summary(rows):
    """What one sender's rows say, through the reader of our own journals."""
    wades = wade_db.journal_wades(sorted(rows, key=lambda r: r["t"]))
    classes = collections.Counter(known_class((r.get("who") or {}).get("class")) for r in rows if r["e"] == "start")
    classes.pop(None, None)
    return {"wades": len(wades), "classes": dict(classes), "deepest": int(max((r.get("n") or 0 for r in rows), default=0)),
            "deaths": sum(r["e"] == "death" for r in rows)}


def report(store):
    lines = []
    for sender, rows in senders(store).items():
        try:
            s = summary(rows)
        except Exception:           # noqa: BLE001 -- stored by an older version of this tool
            lines.append("%s  its rows cannot be read" % sender)
            continue
        lines.append("%s  %d wades, deepest ripple %d, %d deaths  (%s)" % (
            sender, s["wades"], s["deepest"], s["deaths"], ", ".join("%s %d" % c for c in sorted(s["classes"].items())) or "class not known"))
    lines.append("%d sender(s). ANOTHER PLAYER's numbers: their artefacts are not known; not merged into ours." % len(lines))
    return lines


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--store", default=os.path.join(os.environ.get("LOCALAPPDATA") or os.path.expanduser("~"), "LEVI", "players"))
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("add").add_argument("file", nargs="+")
    sub.add_parser("report")
    args = ap.parse_args(argv)
    if args.cmd == "report":
        print("\n".join(report(args.store)))
        return 0
    failed = 0
    for i, path in enumerate(args.file, 1):
        try:
            sender, fresh, bad, new = add(args.store, path)
            print("file %d: %s sender %s, %d new rows, %d dropped" % (i, "a new" if new else "the known", sender, fresh, bad))
        except (Refused, OSError) as err:
            failed += 1
            print("file %d: REFUSED -- %s" % (i, err if isinstance(err, Refused) else type(err).__name__))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
