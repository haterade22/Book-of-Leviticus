#!/usr/bin/env python3
"""Make data/levi-stats.json: the measured numbers that every player's LEVI gets, from the maintainer's wade analysis.

    python -B tools/player_stats.py                   from the newest <mudlet profiles>/*/wades/insights.json
    python -B tools/player_stats.py --from FILE       from that insights.json
    python -B tools/player_stats.py --check           the file in the tree is valid and holds only allowed keys (CI)

The plan: docs/plans/player-data-pipeline.md, step 1. The package holds the file (tools/convert_to_muddler.py) and
ataxiaWades.insights() (mnemosyne/020) reads it when the player has no insights.json of their own.

ONLY THE KEYS IN `ALLOWED` GO OUT. A new key of insights.json is not published until it is named here. Never `top`, `news`,
`head`, `waves` (one player's deaths) or `armour` (our own armour). Inside the allowed keys every key and string is walked,
and the run is refused (exit 1, the key path, never the text) on: what tools/check_secrets.py calls a finding (secrets,
e-mail, user-home path, the maintainer's own names), a character name of ours, a file path, a date with a clock time.
A character of ours: the name that ataxia_isMaintainer() tests (misc_scripts/038), and the names of the `open` rows of the
wade journals beside the source file (the rule of `levi share`).
"""
import argparse
import glob
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import check_secrets  # noqa: E402

FORMAT = 1
OUT = os.path.join("data", "levi-stats.json")
MAX_BYTES = 2 * 1024 * 1024  # mnemosyne/020 R.SHIPPED_MAX
ALLOWED = ("affn", "affw", "affs", "dmg", "off", "boon_usage", "procs", "focus", "shields", "resources", "stat_pools", "abil")
HEADER = ("format", "made", "wades", "ripples")
PROFILES = os.path.join(os.path.expanduser("~"), ".config", "mudlet", "profiles")
OWN_ITEMS = os.path.join("src_new", "scripts", "levi_ataxia", "levi", "ataxia", "misc_scripts", "038_Own_Items.lua")

FILE_PATH = re.compile(r"(?i)[a-z]:[\\/]|\\|/(home|users)/|~/|\.(jsonl?|log|txt|lua|db|html)\b")
CLOCK_DATE = re.compile(r"\b20\d\d[-/]?\d\d[-/]?\d\d[ T_,]+\d\d[:h]?\d\d")


class Refused(Exception):
    pass


def maintainer_names(root=ROOT):
    """The character name(s) that the shipped code itself calls ours. No name found = refuse: the check would be blind."""
    with open(os.path.join(root, OWN_ITEMS), encoding="utf-8") as f:
        body = re.search(r"function ataxia_isMaintainer\(\)(.*?)\nend", f.read(), re.S)
    names = re.findall(r'==\s*"([A-Za-z]{3,})"', body.group(1)) if body else []
    if not names:
        raise Refused("no character name found in ataxia_isMaintainer (%s)" % OWN_ITEMS)
    return {n.lower() for n in names}


def journal_names(folder):
    """The names of the `open` rows of the wade journals: each character that waded on this computer."""
    names = set()
    for path in glob.glob(os.path.join(glob.escape(folder), "*.jsonl")):
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                if '"open"' not in line:
                    continue
                try:
                    row = json.loads(line)
                except ValueError:
                    continue
                name = row.get("name") if isinstance(row, dict) and row.get("e") == "open" else None
                if isinstance(name, str) and len(name) >= 3:
                    names.add(name.lower())
    return names


def personal(text, names):
    """Why this text is personal, or None."""
    kinds = check_secrets.scan_line(OUT.replace(os.sep, "/"), text)
    if kinds:
        return kinds[0]
    if any(w.lower() in names for w in re.findall(r"[A-Za-z]+", text)):
        return "character-name"
    if FILE_PATH.search(text):
        return "file-path"
    if CLOCK_DATE.search(text):
        return "date-and-time"
    return None


def walk(value, where, names):
    """The value without its nulls (Mudlet reads a JSON null as a userdata, which is true). Raises Refused on a personal text."""
    if isinstance(value, dict):
        out = {}
        for k, v in value.items():
            why = personal(k, names)
            if why:
                raise Refused("%s: a key is personal (%s)" % (where, why))
            if v is not None:
                out[k] = walk(v, where + "." + k, names)
        return out
    if isinstance(value, list):
        return [walk(v, "%s[%d]" % (where, i), names) for i, v in enumerate(value)]
    if isinstance(value, str):
        why = personal(value, names)
        if why:
            raise Refused("%s: personal (%s)" % (where, why))
    return value


def build(ins, names):
    if not isinstance(ins, dict):
        raise Refused("the source is no table")
    head = re.match(r"analysis of (\d+) wades", str(ins.get("head", "")))
    made = ins.get("made")
    if not head or not isinstance(made, (int, float)):
        raise Refused("the source has no `head` with a wade count, or no `made`")
    out = {k: walk(ins[k], k, names) for k in ALLOWED if ins.get(k) is not None}
    if not out:
        raise Refused("the source holds none of the allowed keys")
    ripples = next((r.get("n") for r in out.get("dmg") or [] if isinstance(r, dict) and r.get("from") == 1), None)
    out.update({"format": FORMAT, "made": time.strftime("%Y-%m-%d", time.gmtime(made)), "wades": int(head.group(1)),
                "ripples": int(ripples or out.get("affn") or 0)})
    return out


def dump(data):
    """The one form of the file: the same input gives the same bytes."""
    text = json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=True, allow_nan=False) + "\n"
    if len(text) >= MAX_BYTES:
        raise Refused("the file would be %d bytes; the client reads less than %d" % (len(text), MAX_BYTES))
    return text.encode("ascii")


def check(path, names):
    """The faults of the file in the tree, as texts. None = []."""
    try:
        with open(path, "rb") as f:
            raw = f.read()
        data = json.loads(raw.decode("ascii"))
    except (OSError, ValueError):
        return ["the file is missing, or is not ASCII JSON"]
    if not isinstance(data, dict) or data.get("format") != FORMAT:
        return ["no `format` %d" % FORMAT]
    bad = ["a key that is not allowed: %s" % k for k in sorted(data) if k not in ALLOWED and k not in HEADER and not personal(k, names)]
    if any(personal(k, names) for k in data):
        bad.append("a personal key at the top")
    try:                        # a date in the future would win over each later file in every player's client
        if time.strptime(str(data.get("made")), "%Y-%m-%d") > time.gmtime(time.time() + 86400) or len(str(data["made"])) != 10:
            bad.append("`made` is in the future")
    except ValueError:
        bad.append("`made` is no date")
    bad += ["`%s` is no number" % k for k in ("wades", "ripples") if type(data.get(k)) is not int]
    if bad:
        return bad
    try:
        clean = {k: walk(v, k, names) if k in ALLOWED else v for k, v in data.items()}
        if dump(clean) != raw:
            bad.append("not in the form that this tool writes (nulls, order or spacing)")
    except (Refused, ValueError) as e:
        bad.append(str(e))
    return bad


def newest_source(profiles=PROFILES):
    found = []
    for name in ("insights-2.json", "insights.json"):   # the first is never written by tools older than v4.7.845 (wade_report.py NEW_NAME)
        found = found or glob.glob(os.path.join(glob.escape(profiles), "*", "wades", name))
    if not found:
        raise Refused("no insights.json under the Mudlet profiles; give --from")
    return max(found, key=os.path.getmtime)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--from", dest="source", help="the insights.json to read")
    ap.add_argument("--out", default=os.path.join(ROOT, OUT))
    ap.add_argument("--check", action="store_true", help="judge the file in the tree; write nothing")
    a = ap.parse_args(argv)
    try:
        names = maintainer_names()
        if a.check:
            bad = check(a.out, names)
            for b in bad:
                print("REFUSED: %s: %s" % (OUT.replace(os.sep, "/"), b))
            if not bad:
                print("player stats: the file is valid and holds only allowed keys")
            return 1 if bad else 0
        source = a.source or newest_source()
        with open(source, encoding="utf-8") as f:
            ins = json.load(f)
        data = build(ins, names | journal_names(os.path.dirname(os.path.abspath(source))))
        blob = dump(data)
    except (Refused, OSError, ValueError) as e:
        # A ValueError or an OSError can quote the file or a home path: only its kind is said.
        print("REFUSED: %s" % (e if isinstance(e, Refused) else type(e).__name__))
        return 1
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    with open(a.out, "wb") as f:
        f.write(blob)
    print("player stats: %d bytes, %d wades, %d ripples, made %s, keys %s" % (
        len(blob), data["wades"], data["ripples"], data["made"], " ".join(k for k in ALLOWED if k in data)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
