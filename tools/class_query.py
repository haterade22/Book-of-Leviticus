"""Filter the class dossier index (kb/classes/dossiers.json) and print a compact table with homes.

    python -B tools/class_query.py --class Pariah                  # one class (and its specs)
    python -B tools/class_query.py --gives impatience              # classes that give a truelock piece
    python -B tools/class_query.py --weak-to shield                # text in weaknesses / delays_it
    python -B tools/class_query.py --kill-limb head                # kill limbs (kb/classes/kill-limbs.json)
    python -B tools/class_query.py --logs-min 3 --open-checks      # at least 3 logs, and open live checks
    python -B tools/class_query.py --unknown                       # what we do not know, with how to obtain it
    python -B tools/class_query.py --ask maintainer                # the questions for the maintainer
    python -B tools/class_query.py --ask game                      # ask-only game commands to run (HELP, AB, ...)

Filters combine (AND). --json prints the matching records. Read-only: it never asks the game. Schema: kb/classes/dossiers.md.
"""
import argparse
import json
import os
import re
import sys

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = "kb/classes/dossiers.json"


def load(path=None):
    with open(path or os.path.join(ROOT, DATA), encoding="utf-8") as fh:
        return json.load(fh)["rows"]


def has(text, needle):
    return needle.lower() in text.lower()


def hits(rec, field, needle):
    return [x for x in rec[field] if has(x["text"], needle)]


def kill_limbs(rec):
    v = rec["kill_limbs"]["value"]
    if not isinstance(v, dict):
        return set()
    return {l for k in v.get("kills", []) for step in k.get("steps", []) for l in step}


def knowledge_items(rec, kinds=("known", "believed", "unknown")):
    for kind in kinds:
        for it in rec["knowledge"][kind]:
            yield kind, it


def select(rows, a):
    out = []
    for key, r in rows.items():
        if a.cls and r["class"].lower() != a.cls.lower():
            continue
        if a.spec and (r["spec"] or "").lower() != a.spec.lower():
            continue
        if a.gives and not (isinstance(r["gives_pieces"]["pieces"], list) and a.gives.lower() in r["gives_pieces"]["pieces"]):
            continue
        if a.weak_to and not (hits(r, "weaknesses", a.weak_to) or hits(r, "delays_it", a.weak_to)):
            continue
        if a.strong and not hits(r, "strengths", a.strong):
            continue
        if a.kill_limb and a.kill_limb.lower() not in {l.lower() for l in kill_limbs(r)}:
            continue
        if a.route and not any(has(x["name"] + " " + x["condition"], a.route) for x in r["kill_routes"]):
            continue
        if a.logs_min is not None and r["log_evidence"]["total"] < a.logs_min:
            continue
        if a.open_checks and not r["live_checks_open"]:
            continue
        if a.unknown and not r["knowledge"]["unknown"]:
            continue
        if a.built is not None and bool(r["our_offense_built"]["value"]) != a.built:
            continue
        if a.text and not has(json.dumps(r), a.text):
            continue
        out.append(r)
    return out


def table(recs):
    rows = [("row", "built", "gives", "logs o/ot/ag", "checks", "leads", "S/W/D", "home (doc)")]
    for r in recs:
        g = r["gives_pieces"]["pieces"]
        le = r["log_evidence"]
        sw = "/".join(str(len(r[f])) for f in ("strengths", "weaknesses", "delays_it")) if r["dossier_status"] == "written" else r["dossier_status"]
        rows.append((r["key"], "yes" if r["our_offense_built"]["value"] else "no", str(len(g)) if isinstance(g, list) else "?",
                     f"{le['ours']}/{le['others']}/{le['against']}", str(len(r["live_checks_open"])), str(len(r["coming_classleads"])), sw, r["doc"] or "-"))
    w = [max(len(x[i]) for x in rows) for i in range(len(rows[0]))]
    return "\n".join("  ".join(c.ljust(w[i]) for i, c in enumerate(x)).rstrip() for x in rows)


def detail(recs, a):
    lines = []
    for r in recs:
        if a.gives:
            lines.append(f"  {r['key']}: gives {','.join(r['gives_pieces']['pieces'])}  [{r['gives_pieces']['home']}]")
        for f, needle in (("weaknesses", a.weak_to), ("delays_it", a.weak_to), ("strengths", a.strong)):
            for x in (hits(r, f, needle) if needle else []):
                lines.append(f"  {r['key']} {f}: {x['text']}  [{x['home']}]")
        if a.kill_limb:
            for k in r["kill_limbs"]["value"]["kills"]:
                if any(a.kill_limb.lower() in l.lower() for s in k["steps"] for l in s):
                    lines.append(f"  {r['key']} kill {k['kill']}: {k['steps']}  [{r['kill_limbs']['home']}]")
        if a.route:
            for x in r["kill_routes"]:
                if has(x["name"] + " " + x["condition"], a.route):
                    lines.append(f"  {r['key']} route {x['name']} [{x['status_kind']}]: {x['condition']}  [{x['home']}]")
        if a.open_checks:
            for x in r["live_checks_open"]:
                lines.append(f"  {r['key']} check {x['id']}: {x['check']}  [{x['home']}]")
    return "\n".join(lines)


def knowledge_lines(recs, a):
    """--unknown and --ask: one line per item with its confidence, how to obtain it and its home."""
    out = []
    for r in recs:
        for kind, it in knowledge_items(r, ("unknown",) if a.unknown and not a.ask else ("believed", "unknown")):
            how = it["how_to_obtain"] or ""
            if a.ask and not how.startswith(a.ask + ":"):
                continue
            ask = how.split(":", 1)[1] if a.ask else how
            if a.ask == "game":
                ask = re.split(r"\s+[(\-]", ask, maxsplit=1)[0].strip()
            out.append(f"{r['key']} [{kind}, {it['confidence']}] {it['fact']}\n    {'ASK' if a.ask else 'how'}: {ask}\n    home: {it['home']}")
    return "\n".join(out)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--class", dest="cls")
    ap.add_argument("--spec")
    ap.add_argument("--gives", help="a truelock piece the class gives (CLASS_GIVES)")
    ap.add_argument("--weak-to", help="text in weaknesses or delays_it")
    ap.add_argument("--strong", help="text in strengths")
    ap.add_argument("--kill-limb", help="a limb its kill needs")
    ap.add_argument("--route", help="text in a kill route name or condition")
    ap.add_argument("--logs-min", type=int, help="at least N logs and fights")
    ap.add_argument("--open-checks", action="store_true")
    ap.add_argument("--unknown", action="store_true", help="rows with open questions, listed with how to obtain them")
    ap.add_argument("--ask", choices=["maintainer", "game", "log", "spar"], help="list believed and unknown items by how to obtain them")
    ap.add_argument("--built", dest="built", action="store_true", default=None)
    ap.add_argument("--unbuilt", dest="built", action="store_false")
    ap.add_argument("--text", help="any text in the record")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--data", help="another dossiers.json")
    a = ap.parse_args(argv)
    recs = select(load(a.data), a)
    if a.json:
        print(json.dumps(recs, indent=1))
        return 0
    if a.unknown or a.ask:
        text = knowledge_lines(recs, a)
        print(text or "(nothing matches)")
        return 0
    print(table(recs) if recs else "(nothing matches)")
    d = detail(recs, a)
    if d:
        print("\n" + d)
    return 0


if __name__ == "__main__":
    sys.exit(main())
