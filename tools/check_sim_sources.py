#!/usr/bin/env python3
"""Gate sim-sources: every simulator parameter that rests on a game fact names its kb source, and was re-checked since
that source last changed.

The maintainer, 2026-12-16: "Ensure that we are updating our simulation with everything we learned and keep ongoing
and audit it." The simulators: tools/sim/*.lua (driven by tools/kb_sim.py and tools/theorycraft.py), the hand rules
kb/sim/rules_hand.json, tools/parry_sim.py, the simulated opponent of tools/opponent_model.py, and the Pariah attacker
(tools/sim/pariah.lua, driven by tools/pariah_sim.py).

    python -B tools/check_sim_sources.py                       # the gate (exit 1 on a breach)
    python -B tools/check_sim_sources.py --list                # every parameter, its class and its sources
    python -B tools/check_sim_sources.py --stamp ID [ID ...] --by NAME   # after a re-check: store the passage's hash
    python -B tools/check_sim_sources.py --stamp-changed --by NAME       # the same, for every changed parameter

THE PARAMETERS
  rule:<id>   each rule of kb/sim/rules_hand.json. Its sources are parsed from its own "source" text: a path, then
              ":" and lines (19, 59-66, 318-323,366-371), or for a .json file a key path (clocks.rebounding).
              tools/sim/sources.json "overrides" may replace the parsed list, with a reason.
  <file>.<NAME>  each constant the scan finds in a simulator file: a module-level UPPER_CASE Python name whose value
              holds a number or a bool (a dict is one parameter per key), or a Lua line `[local] [X.]NAME = ...` with a
              digit. tools/sim/sources.json "params" holds one entry per parameter, with "site" and "anchor" (text that
              must stay in the site file, so a changed value breaks it), and either "sources" or "model" (the reason it
              is a model choice and no game fact). An entry may also name a parameter the scan cannot see (a literal
              inside a function): its anchor keeps it honest.

A SOURCE is a kb fact when its path starts with kb/, .claude/classes/ or .claude/projects/. Code (tools/, src_new/) is
hashed too, but it is not a kb source.

FAILS
  UNSOURCED   a parameter with no kb source that is not a model choice (a rule tagged ASSUMED, WIKI or PLAYER with
              alternatives is a model choice by its tag; its note is the reason).
  CHANGED     the hash of the cited passages (and, for a rule, its value and source text) differs from the stamp in
              tools/sim/sources.json: re-check the parameter against the passage, then --stamp it.
  GONE        a cited file, line or key does not exist, or an anchor is no longer in its site file.
  UNANCHORED  a source cites a LINE of a generated file (GENERATED) and tools/sim/sources.json "anchors" holds no key
              text for it; MOVED: the cited line no longer holds its key (a regeneration shifted the rows; the hash alone
              would have stamped the wrong row).
  UNLISTED    the scan found a constant that has no entry; STALE: an entry whose parameter is gone.
"""

import argparse
import ast
import datetime
import hashlib
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEDGER = os.path.join("tools", "sim", "sources.json")
RULES_HAND = os.path.join("kb", "sim", "rules_hand.json")
# The simulator files the scan reads, and the prefix of their parameter ids.
SCAN = (
    ("tools/kb_sim.py", "kb_sim", "py"),
    ("tools/parry_sim.py", "parry_sim", "py"),
    ("tools/opponent_model.py", "opponent_model", "py"),
    ("tools/sim/forward.lua", "forward", "lua"),
    ("tools/sim/victim.lua", "victim", "lua"),
    ("tools/sim/attackers.lua", "attackers", "lua"),
    ("tools/sim/fight.lua", "fight", "lua"),
    ("tools/sim/pariah.lua", "pariah", "lua"),
    ("tools/pariah_sim.py", "pariah_sim", "py"),
)
# Files a generator rewrites: a regeneration can shift their rows, so a cited LINE of one must carry a key text (the ledger's
# "anchors": {"path:line": "text the line must hold"}). Without it the hash would stamp whatever row moved onto the line.
GENERATED = ("kb/mechanics/clocks.md", "kb/mechanics/clocks.json", "kb/mechanics/scoreboard.md", "kb/mechanics/replay.md",
             "kb/sim/rules.md", "kb/sim/rules.json", "kb/sim/corpus.md", "kb/sim/corpus.json", "kb/sim/forward.md",
             "kb/sim/forward.json", "kb/classes/threat-matrix.md", "kb/classes/dossiers.md")
KB_PREFIXES = ("kb/", ".claude/classes/", ".claude/projects/")
SOFT_TAGS = ("ASSUMED", "WIKI", "PLAYER")
PATH_RE = re.compile(r"(?:kb|tools|src_new|\.claude)/[\w./\-()]*?\.(?:md|json|txt|log|wiki|lua|py|yaml)")
RANGE_RE = re.compile(r"\s*(\d+)(?:\s*-\s*(\d+))?(\s*\([^)]*\))?\s*(,)?")
KEY_RE = re.compile(r"^[\s,]*([A-Za-z_][\w.\[\]<>*]*)")


def read_text(root, rel):
    with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as fh:
        return fh.read().replace("\r\n", "\n")


# ---------------------------------------------------------------------------------------------
# Sources: parse, then hash the passage each one names
# ---------------------------------------------------------------------------------------------


def parse_sources(text):
    """'kb/a.md:19; kb/b.txt:3-5,9 (x), 12; tools/sim/victim.lua (V.clock)' -> [(path, spec)], spec a list of (lo, hi)
    line ranges, a JSON key path (str), or None for the whole file. A piece with no path is skipped."""
    out = []
    for m in PATH_RE.finditer(text or ""):
        path, rest = m.group(0), text[m.end():]
        if any(path == p for p, _ in out) and not rest.startswith(":"):
            continue
        spec = None
        if rest.startswith(":"):
            rest, ranges = rest[1:], []
            while True:
                r = RANGE_RE.match(rest)
                if not r:
                    break
                lo = int(r.group(1))
                ranges.append((lo, int(r.group(2) or lo)))
                rest = rest[r.end():]
                if not r.group(4):
                    break
            spec = ranges or None
        elif path.endswith(".json"):
            k = KEY_RE.match(rest)
            if k and not PATH_RE.match(rest.lstrip(" ,")):
                spec = k.group(1).rstrip(":")
        out.append((path, spec))
    return out


def json_at(data, key):
    """The longest prefix of the dotted key that resolves (a segment with < or * ends it). None when none does."""
    node, found = data, False
    for seg in key.replace("[]", "").split("."):
        if not seg or "<" in seg or "*" in seg:
            break
        if isinstance(node, dict) and seg in node:
            node, found = node[seg], True
        else:
            break
    return node if found else None


def passage(root, path, spec):
    """(text, error). The text is what the source names: its lines, its JSON value, or the whole file."""
    full = os.path.join(root, path)
    if not os.path.isfile(full):
        return None, "%s: no such file" % path
    text = read_text(root, path)
    if isinstance(spec, list):
        lines = text.split("\n")
        if lines and lines[-1] == "":
            lines.pop()                  # the final newline ends the last line; it starts none
        parts = []
        for lo, hi in spec:
            if lo < 1 or hi > len(lines) or hi < lo:
                return None, "%s:%d-%d: past the end (%d lines)" % (path, lo, hi, len(lines))
            parts.append("\n".join(lines[lo - 1:hi]))
        return "\n".join(parts), None
    if isinstance(spec, str):
        strict = spec.startswith("#")
        key = spec[1:] if strict else spec
        try:
            node = json_at(json.loads(text), key)
        except ValueError:
            node = None
        if node is not None:
            return json.dumps(node, sort_keys=True, ensure_ascii=False), None
        if strict:
            # An explicit `path#key` that resolves to nothing used to hash the whole file: any change anywhere in it
            # flagged the parameter, and the typo itself was never seen (four Apostate sources, 2026-12-17).
            # A key read from prose ("kb/sim/events.json streams: ...") keeps the old fallback to the whole file.
            return None, "%s#%s: the key resolves to nothing in the file (cite a key that exists, or a line range)" % (path, key)
    return text, None


def is_kb(path):
    return path.startswith(KB_PREFIXES)


def digest(root, sources, extra=""):
    """(sha16, errors, kb_count)."""
    h = hashlib.sha256(extra.encode("utf-8"))
    errors, kb = [], 0
    for path, spec in sources:
        text, err = passage(root, path, spec)
        if err:
            errors.append(err)
            continue
        kb += is_kb(path)
        shown = spec[1:] if isinstance(spec, str) and spec.startswith("#") else spec  # the marker is not part of the hash
        h.update(("\n@%s %s\n" % (path, shown)).encode("utf-8"))
        h.update(text.encode("utf-8"))
    return h.hexdigest()[:16], errors, kb


def anchor_problems(root, pid, sources, anchors):
    """UNANCHORED / MOVED for each cited line range of a generated file: the first line of the range must hold its key."""
    out = []
    for path, spec in sources:
        if path not in GENERATED or not isinstance(spec, list):
            continue
        try:
            lines = read_text(root, path).split("\n")
        except OSError:
            continue                      # digest() already reports the missing file
        for lo, _ in spec:
            ref = "%s:%d" % (path, lo)
            key = anchors.get(ref)
            if key is None:
                out.append("UNANCHORED %s: %s cites a line of a generated file with no key text. Add to \"anchors\" in %s"
                           " the text that line holds (the row's first cell)" % (pid, ref, LEDGER))
            elif lo > len(lines) or key not in lines[lo - 1]:
                out.append("MOVED %s: %s no longer holds %r (a regeneration shifted its rows): find the row, correct the"
                           " citation and its anchor, re-check the parameter" % (pid, ref, key))
    return out


def spec_text(path, spec):
    if isinstance(spec, list):
        return "%s:%s" % (path, ",".join(str(a) if a == b else "%d-%d" % (a, b) for a, b in spec))
    if isinstance(spec, str):
        return "%s#%s" % (path, spec[1:] if spec.startswith("#") else spec)
    return path


def parse_given(items):
    """The ledger's own form: 'path:3-5,9', 'path#key' or 'path'."""
    out = []
    for item in items:
        if "#" in item:
            path, key = item.split("#", 1)
            out.append((path, "#" + key))  # an explicit anchor: passage() refuses it when it resolves to nothing
        elif re.search(r":\d", item):
            path, rng = item.rsplit(":", 1)
            out.append((path, [(int(a), int(b or a)) for a, b in re.findall(r"(\d+)(?:-(\d+))?", rng)]))
        else:
            out.append((item, None))
    return out


# ---------------------------------------------------------------------------------------------
# The scan of the simulator files
# ---------------------------------------------------------------------------------------------


def _has_value(node, bools=False):
    """A number in the value (a bool counts only when bools: a flag in a dict of parameters, not a regex row's flag)."""
    for n in ast.walk(node):
        if isinstance(n, ast.Constant) and isinstance(n.value, (int, float)):
            if bools or not isinstance(n.value, bool):
                return True
    return False


def scan_py(text, prefix):
    out = []
    for node in ast.parse(text).body:
        if isinstance(node, ast.Assign):
            targets, value = node.targets, node.value
        elif isinstance(node, ast.AnnAssign) and node.value is not None:
            targets, value = [node.target], node.value
        else:
            continue
        names = []
        for t in targets:
            for n in ast.walk(t):
                if isinstance(n, ast.Name):
                    names.append(n.id)
        names = [n for n in names if n.isupper() and len(n) > 1]
        if not names or not _has_value(value):
            continue
        if isinstance(value, ast.Dict) and len(names) == 1:
            for k, v in zip(value.keys, value.values):
                if isinstance(k, ast.Constant) and _has_value(v, bools=True):
                    out.append("%s.%s.%s" % (prefix, names[0], k.value))
            continue
        out += ["%s.%s" % (prefix, n) for n in names]
    return out


LUA_CONST = re.compile(r"^(?:local\s+)?(?:[A-Za-z]\.)?([A-Z][A-Z0-9_]+)\s*=\s*([^=].*)$")


def scan_lua(text, prefix):
    out = []
    for line in text.split("\n"):
        m = LUA_CONST.match(line)
        if m and re.search(r"\d", m.group(2).split("--")[0]):
            out.append("%s.%s" % (prefix, m.group(1)))
    return out


def scan(root):
    found = []
    for path, prefix, kind in SCAN:
        text = read_text(root, path)
        found += scan_py(text, prefix) if kind == "py" else scan_lua(text, prefix)
    return found


# ---------------------------------------------------------------------------------------------
# The gate
# ---------------------------------------------------------------------------------------------


def load(root):
    with open(os.path.join(root, LEDGER), encoding="utf-8") as fh:
        ledger = json.load(fh)
    with open(os.path.join(root, RULES_HAND), encoding="utf-8") as fh:
        hand = json.load(fh)
    return ledger, hand


def parameters(root, ledger, hand):
    """Every parameter as {id, kind, sources, model, extra, site, anchor}."""
    overrides = ledger.get("overrides", {})
    out = []
    for r in hand["rules"]:
        pid = "rule:" + r["id"]
        ov = overrides.get(pid)
        sources = parse_given(ov["sources"]) if ov else parse_sources(r.get("source", ""))
        model = None
        if r.get("tag") in SOFT_TAGS and r.get("alt"):
            model = "%s, swept with its alternatives: %s" % (r["tag"], r.get("note") or "-")
        elif pid in ledger.get("rule_model", {}):
            model = ledger["rule_model"][pid]
        extra = json.dumps({"value": r.get("value"), "alt": r.get("alt"), "source": r.get("source")}, sort_keys=True)
        out.append({"id": pid, "kind": "rule", "sources": sources, "model": model, "extra": extra,
                    "site": RULES_HAND, "anchor": '"id": "%s"' % r["id"]})
    for p in ledger.get("params", []):
        out.append({"id": p["id"], "kind": "code", "sources": parse_given(p.get("sources", [])), "model": p.get("model"),
                    "extra": p["anchor"], "site": p["site"], "anchor": p["anchor"]})
    return out


def check(root, verbose=False):
    """-> (problems, counts, rows)."""
    ledger, hand = load(root)
    params = parameters(root, ledger, hand)
    stamps = ledger.get("stamps", {})
    problems, rows = [], []
    counts = {"sourced": 0, "model": 0, "unsourced": 0, "changed": 0, "rules": 0, "code": 0}
    ids = [p["id"] for p in params]
    for pid in sorted({i for i in ids if ids.count(i) > 1}):
        problems.append("DUPLICATE %s: two entries" % pid)
    site_text = {}
    for p in params:
        counts[p["kind"] + ("s" if p["kind"] == "rule" else "")] += 1
        if p["site"] not in site_text:
            try:
                site_text[p["site"]] = read_text(root, p["site"])
            except OSError:
                site_text[p["site"]] = None
        if site_text[p["site"]] is None or p["anchor"] not in site_text[p["site"]]:
            problems.append("GONE %s: the anchor %r is not in %s (a value changed, or the line moved to another file):"
                            " re-check it, then correct the entry in %s" % (p["id"], p["anchor"], p["site"], LEDGER))
        problems.extend(anchor_problems(root, p["id"], p["sources"], ledger.get("anchors", {})))
        sha, errors, kb = digest(root, p["sources"], p["extra"])
        for err in errors:
            problems.append("GONE %s: %s" % (p["id"], err))
        if kb:
            cls = "sourced"
        elif p["model"]:
            cls = "model"
        else:
            cls = "unsourced"
            problems.append("UNSOURCED %s: no kb source (%s) and not a model choice. Name the kb line it rests on, or"
                            " give the reason it is a model choice in %s" % (
                                p["id"], ", ".join(spec_text(*s) for s in p["sources"]) or "none", LEDGER))
        counts[cls] += 1
        st = stamps.get(p["id"])
        if not st:
            problems.append("CHANGED %s: never reviewed (no stamp). Read its sources, then --stamp it" % p["id"])
            counts["changed"] += 1
        elif st["sha"] != sha:
            counts["changed"] += 1
            problems.append("CHANGED %s: its sources or value changed since the review of %s by %s: %s. Re-check the"
                            " parameter against them, correct it if it is wrong, then: python -B tools/check_sim_sources.py"
                            " --stamp %s --by <you>" % (p["id"], st.get("reviewed"), st.get("by"),
                                                        "; ".join(spec_text(*s) for s in p["sources"]) or p["anchor"],
                                                        p["id"]))
        rows.append((p["id"], cls, sha, p["sources"], p["model"]))
    known = set(ids)
    for pid in scan(root):
        if pid not in known:
            problems.append("UNLISTED %s: a simulator constant with no entry in %s: add its site, anchor and sources"
                            " (or its reason as a model choice)" % (pid, LEDGER))
    for pid in sorted(set(stamps) - known):
        problems.append("STALE %s: a stamp for a parameter that is gone: remove it from %s" % (pid, LEDGER))
    return problems, counts, rows


def stamp(root, ids, by, changed_only=False):
    ledger, hand = load(root)
    params = {p["id"]: p for p in parameters(root, ledger, hand)}
    stamps = ledger.setdefault("stamps", {})
    if changed_only:
        ids = []
        for pid, p in params.items():
            sha = digest(root, p["sources"], p["extra"])[0]
            if stamps.get(pid, {}).get("sha") != sha:
                ids.append(pid)
    today = datetime.date.today().isoformat()
    done = []
    for pid in ids:
        if pid not in params:
            raise SystemExit("check_sim_sources: no parameter %r" % pid)
        sha, errors, _ = digest(root, params[pid]["sources"], params[pid]["extra"])
        if errors:
            raise SystemExit("check_sim_sources: %s: %s" % (pid, "; ".join(errors)))
        stamps[pid] = {"sha": sha, "reviewed": today, "by": by}
        done.append(pid)
    ledger["stamps"] = dict(sorted(stamps.items()))
    with open(os.path.join(root, LEDGER), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(json.dumps(ledger, indent=1, ensure_ascii=False) + "\n")
    return done


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--root", default=ROOT, help="the tree to check (default: this one)")
    ap.add_argument("--list", action="store_true", help="print every parameter")
    ap.add_argument("--stamp", nargs="+", metavar="ID", help="store the current hash: the parameter was re-checked")
    ap.add_argument("--stamp-changed", action="store_true", help="stamp every parameter whose hash changed")
    ap.add_argument("--by", help="who re-checked (required with --stamp)")
    args = ap.parse_args(argv)
    if args.stamp or args.stamp_changed:
        if not args.by:
            ap.error("--stamp needs --by: who read the passages")
        done = stamp(args.root, args.stamp or [], args.by, args.stamp_changed)
        print("check_sim_sources: stamped %d: %s" % (len(done), ", ".join(done) or "none"))
        return 0
    problems, counts, rows = check(args.root)
    if args.list:
        for pid, cls, sha, sources, model in rows:
            print("%-48s %-9s %s  %s" % (pid, cls, sha, "; ".join(spec_text(*s) for s in sources) or "-"))
            if cls == "model":
                print("%-48s           reason: %s" % ("", (model or "")[:160]))
    summary = ("%d parameters (%d rules, %d code): %d sourced in kb, %d model choices, %d unsourced, %d changed since"
               " review" % (counts["rules"] + counts["code"], counts["rules"], counts["code"], counts["sourced"],
                            counts["model"], counts["unsourced"], counts["changed"]))
    if problems:
        for line in problems:
            print("  " + line)
        print("check_sim_sources: FAIL, %d problems. %s" % (len(problems), summary))
        return 1
    print("check_sim_sources: OK. %s" % summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
