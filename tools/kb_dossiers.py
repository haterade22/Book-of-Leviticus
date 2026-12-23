"""Class dossier index: one filterable record per class and spec (kb/classes/dossiers.json).

    python -B tools/kb_dossiers.py            # write kb/classes/dossiers.json and dossiers.md
    python -B tools/kb_dossiers.py --check    # fail when they are stale or a dossier bullet has no source

The index COPIES NO FACT. Each value is a pointer or a short extract and carries `home` (file:line or file#key), the one place
that states it (CLAUDE.md, "one home per fact"). Inputs, all read from disk:
  kb/classes/threat-matrix.json   own cures and blockers, kill limbs, log evidence, kill routes when a class doc has no table
  kb/classes/kill-limbs.json      (through the matrix field kill_limbs)
  ataxia/012_Group_Lock_Engine.lua CLASS_GIVES: the truelock pieces a class gives
  .claude/classes/<class>.md      the "Kill routes" tables (Route / Status columns) and the hand-kept "## Dossier" section
  docs/live-checks.md             open rows that name the class
  kb/classleads/findings.json     open findings that name the class
Strengths, weaknesses and delays_it are the only hand-kept text: the LAST section of each class doc, "## Dossier", three
"###" lists of one-line bullets "- [Spec] text (source: path:line; path)". `delays_it` says what DELAYS the class, never what
"stops" it (the maintainer's rule). Query it with tools/class_query.py.
"""
import argparse
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

OUT_JSON = "kb/classes/dossiers.json"
OUT_MD = "kb/classes/dossiers.md"
MATRIX = "kb/classes/threat-matrix.json"
GIVES_LUA = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua"
LIVE_CHECKS = "docs/live-checks.md"
FINDINGS = "kb/classleads/findings.json"
CLASS_DOCS = ".claude/classes"
LEVI = "src_new/scripts/levi_ataxia/levi/"
# The maintainer's priority classes (2026-12-17): their Dossier section must be written, not "not yet".
PRIORITY = ["Pariah", "Bard", "Serpent", "Monk", "Apostate"]
# Our offense code, by folder. Hand-kept; every path is checked to exist. A class with no folder here has none in
# src_new/scripts (scope of that search), and says so.
CODE = {
    "Apostate": ["levi_scripts/apostate"], "Bard": ["levi_scripts/bard"], "Blademaster": ["levi_scripts/blademaster"],
    "Depthswalker": ["levi_scripts/depthswalker"], "Dragon": ["levi_scripts/dragon"], "Magi": ["levi_scripts/mage"],
    "Monk": ["ataxia/monk", "levi_scripts/tekura", "levi_scripts/shikudo"], "Pariah": ["levi_scripts/pariah"],
    "Psion": ["levi_scripts/psion"], "Serpent": ["levi_scripts/serpent"], "Shaman": ["levi_scripts/shaman"],
    "Runewarden": ["levi_scripts/dwc_runie", "levi_scripts/dwb_runie", "levi_scripts/rw_2h"],
    "Infernal": ["levi_scripts/dwc"],
}
CODE_SPEC = {("Monk", "Tekura"): ["levi_scripts/tekura"], ("Monk", "Shikudo"): ["levi_scripts/shikudo"],
             ("Runewarden", "DWC"): ["levi_scripts/dwc_runie"], ("Runewarden", "DWB"): ["levi_scripts/dwb_runie"],
             ("Runewarden", "2H"): ["levi_scripts/rw_2h"], ("Infernal", "DWC"): ["levi_scripts/dwc"]}
SECTIONS = {"strengths": "Strengths", "weaknesses": "Weaknesses", "delays_it": "Delays it"}
KNOW = {"known": "Known", "believed": "Believed", "unknown": "Unknown"}
CONF = ("BASE", "OURS", "ANOTHER PLAYER", "WIKI", "MAINTAINER", "MODEL", "SINGLE", "CORROBORATED", "SOURCE", "UNVERIFIED", "NONE")
ASK_RX = re.compile(r"^(game|log|spar|maintainer):\S.*")


def read(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as fh:
        return fh.read()


def read_or_empty(p):
    try:
        return read(p)
    except OSError:
        return ""


def norm(name):
    return re.sub(r"\s+", "", name).lower()


def name_regex(name):
    """A class or spec name as a word, with the 'Earth Lord' spelling allowed."""
    pat = re.escape(name)
    pat = re.sub(r"(?i)lord$", r"\\s?[Ll]ord", pat) if name.lower().endswith("lord") else pat
    return re.compile(r"\b" + pat + r"\b", re.I)


def clean(cell):
    return re.sub(r"\s+", " ", cell.replace("**", "").replace("`", "")).strip()


def short(text, n=170):
    if len(text) <= n:
        return text
    cut = text[: n - 3]
    if not text[n - 3].isspace() and " " in cut:  # never cut inside a word or a path
        cut = cut[: cut.rindex(" ")]
    return cut.rstrip() + "..."


# ---------------------------------------------------------------- class docs
def status_kind(text):
    t = text.lower()
    if re.search(r"not (a )?(fight |kill )?route|not ours|not a fight", t):
        return "not a route"
    if re.search(r"not built|not yet|not simulated", t):
        return "not built"
    if re.search(r"planned|waiting|coming", t):
        return "planned"
    if "simulated" in t:
        return "simulated"
    if "built" in t:
        return "built"
    return "other"


def parse_routes(doc):
    """Every table whose first header cell is 'Route': [{name, spec, condition, status, status_kind, home}]."""
    path = f"{CLASS_DOCS}/{doc}.md"
    lines = read_or_empty(path).splitlines()
    out, hdr = [], None
    for i, line in enumerate(lines, 1):
        if not line.startswith("|"):
            hdr = None
            continue
        cells = [clean(c) for c in line.strip().strip("|").split("|")]
        if cells and cells[0].lower() == "route":
            hdr = [c.lower() for c in cells]
            continue
        if hdr is None or set("".join(cells)) <= set("-: "):
            continue
        def col(*names):
            for n in names:
                if n in hdr and hdr.index(n) < len(cells):
                    return cells[hdr.index(n)]
            return ""
        status = col("status", "where built")
        out.append({"name": short(cells[0], 80), "spec": col("spec") or None, "condition": short(col("kill condition"), 200),
                    "status": short(status, 160), "status_kind": status_kind(status) if status else "other",
                    "home": f"{path}:{i}"})
    return out


def parse_dossier(doc):
    """The hand-kept last section: {status, lists: {field: [{text, spec, sources, home}]}, problems}."""
    path = f"{CLASS_DOCS}/{doc}.md"
    lines = read_or_empty(path).splitlines()
    start = next((i for i, l in enumerate(lines) if l.strip() == "## Dossier"), None)
    res = {"status": "missing", "lists": {k: [] for k in list(SECTIONS) + list(KNOW)}, "problems": []}
    if start is None:
        return res
    if any(l.startswith("## ") for l in lines[start + 1:]):
        res["problems"].append(f"{path}: '## Dossier' is not the LAST '## ' section (line anchors above it would move)")
    cur, written = None, False
    heads = {v: k for k, v in list(SECTIONS.items()) + list(KNOW.items())}
    i = start + 1
    while i < len(lines):
        line = lines[i]
        m = re.match(r"###\s+(.*?)\s*$", line)
        if m:
            cur = heads.get(m.group(1))
            if cur is None:
                res["problems"].append(f"{path}:{i + 1}: unknown Dossier list '{m.group(1)}'")
        elif line.startswith("- ") and cur:
            first = i + 1
            text = line[2:].strip()
            while i + 1 < len(lines) and lines[i + 1].startswith("  ") and lines[i + 1].strip():
                i += 1
                text += " " + lines[i].strip()
            spec = re.match(r"\[([^\]]+)\]\s*", text)
            meta = {}
            if cur in KNOW:
                mm = re.search(r"\(((?:conf|confidence):[^()]*(?:\([^)]*\)[^()]*)*)\)\s*$", text)
                body = (text[spec.end():] if spec else text)
                if mm:
                    body = body[: body.rfind("(" + mm.group(1))].strip()
                    for part in mm.group(1).split(" | "):
                        k, _, v = part.partition(":")
                        meta[k.strip()] = v.strip()
                srcs = [x.strip() for x in meta.get("source", "").split(";") if x.strip()]
                conf = meta.get("conf") or meta.get("confidence") or ""
                ask = meta.get("ask", "")
                if not mm or not any(conf == c or conf.startswith(c + " ") for c in CONF):
                    res["problems"].append(f"{path}:{first}: knowledge bullet needs '(conf: <label> | [ask: <how> |] source: <path>)', label one of {', '.join(CONF)}")
                if cur != "known" and not ASK_RX.match(ask):
                    res["problems"].append(f"{path}:{first}: a {cur} item needs 'ask: game:|log:|spar:|maintainer:<what>'")
                if not srcs:
                    res["problems"].append(f"{path}:{first}: knowledge bullet has no source")
                res["lists"][cur].append({"fact": body.strip(), "spec": spec.group(1) if spec else None, "confidence": conf,
                                          "how_to_obtain": ask or None, "sources": srcs, "home": f"{path}:{first}"})
                written = True
                i += 1
                continue
            sm = re.search(r"\(source:\s*([^)]*(?:\([^)]*\)[^)]*)*)\)\s*$", text)
            body = text[spec.end():] if spec else text
            if sm:
                body = body[: body.rfind("(source:")].strip()
            srcs = [s.strip() for s in sm.group(1).split(";") if s.strip()] if sm else []
            if not srcs:
                res["problems"].append(f"{path}:{first}: bullet has no '(source: ...)'")
            res["lists"][cur].append({"text": body, "spec": spec.group(1) if spec else None, "sources": srcs,
                                      "home": f"{path}:{first}"})
            written = True
        i += 1
    res["status"] = "written" if written else "not yet"
    return res


def source_exists(src):
    p = re.split(r"[:#]", src.strip().split(" ")[0], maxsplit=1)[0]
    return bool(p) and os.path.exists(os.path.join(ROOT, p))


# ------------------------------------------------------------------- inputs
def load_gives():
    out = {}
    for i, line in enumerate(read(GIVES_LUA).splitlines(), 1):
        m = re.match(r"^\s{2}(\w+)\s*=\s*\{\s*pieces\s*=\s*\{([^}]*)\}", line)
        if m:
            out[m.group(1)] = {"pieces": re.findall(r'"(\w+)"', m.group(2)), "home": f"{GIVES_LUA}:{i}"}
    return out


def load_live_checks():
    rows, in_open = [], False
    for i, line in enumerate(read(LIVE_CHECKS).splitlines(), 1):
        if line.startswith("## "):
            in_open = line.strip() == "## Open"
        elif in_open and re.match(r"\|\s*\d+\s*\|", line):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            rows.append({"id": int(cells[0]), "text": " ".join(cells[1:3]), "check": short(clean(cells[1]), 150),
                         "home": f"{LIVE_CHECKS}:{i}"})
    return rows


def load_findings():
    return json.loads(read(FINDINGS))["findings"]


def log_counts(evidence):
    """ours = our own logs; others = a player of this class logged; against = the class was the opponent."""
    seen, c = set(), {"ours": 0, "others": 0, "against": 0, "cited": 0, "fights": 0}
    for e in evidence:
        p = e["path"]
        if p in seen:
            continue
        seen.add(p)
        if p.startswith("kb/combat/fights/"):
            c["fights"] += 1
        elif "/logs/ours/" in p or "_leviticus_" in os.path.basename(p):
            c["ours"] += 1
        elif e["side"] == "logger":
            c["others"] += 1
        elif e["side"] == "opponent":
            c["against"] += 1
        else:
            c["cited"] += 1
    c["total"] = sum(c[k] for k in ("ours", "others", "against", "cited", "fights"))
    return c


# -------------------------------------------------------------------- build
def build():
    matrix = json.loads(read(MATRIX))["rows"]
    gives, checks, finds = load_gives(), load_live_checks(), load_findings()
    docs, cache = {}, {}
    rows = {}
    for key, r in matrix.items():
        cls, spec = r["class"], r["spec"]
        doc = norm(cls)
        if doc not in cache:
            has = os.path.exists(os.path.join(ROOT, f"{CLASS_DOCS}/{doc}.md"))
            cache[doc] = {"routes": parse_routes(doc) if has else [], "dossier": parse_dossier(doc) if has else None, "has": has}
        c = cache[doc]
        rec = {"key": key, "class": cls, "spec": spec, "doc": f"{CLASS_DOCS}/{doc}.md" if c["has"] else None}
        # our offense
        dirs = CODE_SPEC.get((cls, spec)) if spec else None
        dirs = dirs or CODE.get(cls, [])
        dirs = [d for d in dirs if os.path.isdir(os.path.join(ROOT, LEVI + d))]
        if dirs:
            rec["our_offense_built"] = {"value": True, "home": [LEVI + d for d in dirs]}
        else:
            why = "no class folder in src_new/scripts"
            rec["our_offense_built"] = {"value": False, "note": why + ("; a CLASS_GIVES row only (group model)" if cls in gives else ""),
                                        "home": gives[cls]["home"] if cls in gives else None}
        # kill routes
        routes = c["routes"]
        if spec:
            routes = [x for x in routes if x["spec"] and re.search(re.escape(spec), x["spec"], re.I) or x["spec"] and "both" in x["spec"].lower()]
        if routes:
            rec["kill_routes"] = routes
        elif not spec:
            rec["kill_routes"] = [{"name": x["title"], "spec": None, "condition": short(x["summary"], 200), "status": "unknown (no status table in the class doc)",
                                   "status_kind": "unknown", "home": x["source"]} for x in (r["kill"].get("routes") if isinstance(r["kill"].get("routes"), list) else [])]
        else:
            rec["kill_routes"] = []
        rec["kill_limbs"] = {"value": r["kill_limbs"], "home": f"kb/classes/kill-limbs.json (matrix row {key})"} if r["kill_limbs"] != "unknown" \
            else {"value": "unknown", "home": "kb/classes/kill-limbs.json"}
        rec["gives_pieces"] = gives.get(cls) or {"pieces": "unknown", "home": GIVES_LUA}
        rec["own_cures"] = [{"cure": x["cure"], "kind": x["kind"], "blocked_by": x.get("blocked_by"), "home": f"{MATRIX} (row {key}: own_cures)"}
                            for x in r.get("own_cures", [])]
        rec["blockers"] = sorted({str(x.get("blocked_by")) for x in r.get("own_cures", []) if x.get("blocked_by")})
        # hand-kept lists
        d = c["dossier"]
        for f in SECTIONS:
            items = [] if d is None else [x for x in d["lists"][f] if x["spec"] is None or (spec and norm(x["spec"]) == norm(spec))]
            if spec:
                items = [x for x in items if x["spec"]]
            rec[f] = items
        rec["dossier_status"] = "no class doc" if d is None else d["status"]
        rec["log_evidence"] = dict(log_counts(r["evidence"]), home=f"{MATRIX} (row {key}: evidence)")
        rx = name_regex(spec or cls)
        rec["live_checks_open"] = [{"id": x["id"], "check": x["check"], "home": x["home"]} for x in checks if rx.search(x["text"])]
        if spec:
            rec["coming_classleads"] = []
        else:
            rec["coming_classleads"] = [{"key": f["key"], "reports": f["reports"], "verdict": f["verdict"], "value": f["value"], "title": short(f["title"], 100),
                                         "home": f"{FINDINGS}#{f['key']}"} for f in finds
                                        if f["state"] == "open" and norm(cls) in [norm(x) for x in f["classes"]]]
        kn = {}
        for f in KNOW:
            kn[f] = [] if d is None else [x for x in d["lists"][f] if x["spec"] is None and not spec or (spec and x["spec"] and norm(x["spec"]) == norm(spec))]
        for x in rec["live_checks_open"]:
            kn["unknown"].append({"fact": "live check " + str(x["id"]) + ": " + x["check"], "spec": spec, "confidence": "NONE", "how_to_obtain":
                                  "log:the game line or echo the row names (docs/live-checks.md row " + str(x["id"]) + ")", "sources": [x["home"]], "home": x["home"]})
        rec["knowledge"] = kn
        rows[key] = rec
        docs[doc] = c
    problems = []
    for doc, c in docs.items():
        if c["dossier"]:
            problems += c["dossier"]["problems"]
            for f, items in c["dossier"]["lists"].items():
                for it in items:
                    for s in it["sources"]:
                        if not source_exists(s):
                            problems.append(f"{it['home']}: source '{s}' does not exist")
    for cls in PRIORITY:
        c = cache.get(norm(cls))
        if not c or not c["dossier"] or c["dossier"]["status"] != "written":
            problems.append(f"{cls}: a priority class needs a written '## Dossier' section")
    return {"about": "GENERATED by tools/kb_dossiers.py. Do not edit: re-run the tool. Copies no fact: each value carries `home`. "
                     "Query: tools/class_query.py. Hand-kept part: the '## Dossier' section at the end of each .claude/classes/<class>.md.",
            "inputs": [MATRIX, "kb/classes/kill-limbs.json", GIVES_LUA, f"{CLASS_DOCS}/<class>.md", LIVE_CHECKS, FINDINGS],
            "fields": {
                "our_offense_built": "{value, home} true when a class folder exists in src_new/scripts (CODE in the generator)",
                "kill_routes": "[{name, spec, condition, status, status_kind, home}] from the class doc's Route tables; else the matrix's dossier routes with status unknown",
                "kill_limbs": "{value, home} the matrix field from kb/classes/kill-limbs.json",
                "gives_pieces": "{pieces, home} CLASS_GIVES: the truelock pieces the class gives (class-wide, spec-blind)",
                "own_cures / blockers": "the class's own active cures and what blocks them (matrix)",
                "strengths / weaknesses / delays_it": "[{text, spec, sources, home}] from the class doc's '## Dossier'; delays_it = what DELAYS it, never 'stops'",
                "knowledge": "{known, believed, unknown}: [{fact, spec, confidence, how_to_obtain, sources, home}]. known = BASE record or OURS log; believed = ANOTHER PLAYER, WIKI, MAINTAINER, MODEL or a single observation; unknown = open question (confidence NONE; open live-check rows are added automatically). how_to_obtain is game:<ask-only command> | log:<what to look for> | spar:<what to test> | maintainer:<the question>",
                "log_evidence": "{ours, others (a player of the class logged), against (the class was the opponent), cited, fights, total}",
                "live_checks_open": "[{id, check, home}] open rows of docs/live-checks.md that name the class (a text match)",
                "coming_classleads": "[{key, reports, verdict, value, home}] open findings of kb/classleads/findings.json (class rows only)"},
            "rows": rows}, problems


def dump(data):
    return json.dumps(data, indent=1, ensure_ascii=True) + "\n"


def render_md(data):
    L = ["# Class dossiers (generated)", "",
         "GENERATED by `tools/kb_dossiers.py` from `kb/classes/dossiers.json`. Do not edit. It copies no fact: open the `home` of a "
         "value in the JSON, or the class doc named in the first column. Filter with `tools/class_query.py` "
         "(`--gives impatience`, `--weak-to shield`, `--kill-limb head`, `--logs-min 3`, `--open-checks`, `--unknown`, "
         "`--ask maintainer`, `--ask game`).", "",
         "## How to read and regenerate (any reader, any model)", "",
         "- `kb/classes/dossiers.json` is plain JSON: `{about, inputs, fields, rows}`; `rows` maps a key (`Monk`, `Monk/Shikudo`) to one record. "
         "`fields` in the file explains each field. No tool is needed to read it.",
         "- Every value is a pointer or a short extract with `home` (`path:line`, `path#key` or a list of folders). Open the home for the fact; "
         "this index is never the source.",
         "- `knowledge` has three lists. `known`: BASE (the game's own record) or OURS (our log). `believed`: ANOTHER PLAYER, WIKI, MAINTAINER, "
         "MODEL or one observation, each with a `confidence` label and `how_to_obtain`. `unknown`: an open question (`confidence` NONE). "
         "`how_to_obtain` is `game:<ask-only command>`, `log:<what to look for>`, `spar:<what to test>` or `maintainer:<the question>`. "
         "`strengths`, `weaknesses` and `delays_it` (what DELAYS the class, never what stops it) are bullets from the class doc.",
         "- Hand-kept part: the `## Dossier` section at the END of `.claude/classes/<class>.md` (`### Strengths`, `### Weaknesses`, `### Delays it`, "
         "`### Known`, `### Believed`, `### Unknown`). A bullet is `- [Spec] text (source: path; path)`; a knowledge bullet is "
         "`- [Spec] text (conf: LABEL | ask: how | source: path)`. Edit there, then run `python -B tools/kb_dossiers.py`. "
         "`--check` fails on stale files, a bullet without an existing source, a Dossier that is not the last section, or a priority class not written.",
         "- Query without code: `python -B tools/class_query.py --help`. Everything is also a plain text search over the JSON.", "",
         "| Row | Doc | Our offense | Routes (built/all) | Gives | Kill limbs | Logs (ours/others/against) | Open checks | Open leads | S/W/D |",
         "|---|---|---|---|---|---|---|---|---|---|"]
    for key, r in data["rows"].items():
        rt = r["kill_routes"]
        built = sum(1 for x in rt if x["status_kind"] == "built")
        g = r["gives_pieces"]["pieces"]
        kl = r["kill_limbs"]["value"]
        klt = "unknown" if kl == "unknown" else str(len(kl.get("kills", []))) + " kill(s)" if isinstance(kl, dict) else "?"
        le = r["log_evidence"]
        sw = "/".join(str(len(r[f])) for f in SECTIONS) if r["dossier_status"] == "written" else r["dossier_status"]
        doc = f"[{os.path.basename(r['doc'])}](../../{r['doc']})" if r["doc"] else "-"
        L.append(f"| {key} | {doc} | {'yes' if r['our_offense_built']['value'] else 'no'} | {built}/{len(rt)} | "
                 f"{len(g) if isinstance(g, list) else '?'} | {klt} | {le['ours']}/{le['others']}/{le['against']} | "
                 f"{len(r['live_checks_open'])} | {len(r['coming_classleads'])} | {sw} |")
    L += ["", "S/W/D = the counts of strengths, weaknesses and delays in the class doc's `## Dossier`; `not yet` = nothing written "
          "there yet (nothing is invented). Priority classes: " + ", ".join(PRIORITY) + ".", ""]
    return "\n".join(L)


def check(data, problems, json_disk, md_disk):
    out = list(problems)
    if json_disk != dump(data):
        out.append(f"{OUT_JSON} is stale: run python -B tools/kb_dossiers.py")
    if md_disk != render_md(data):
        out.append(f"{OUT_MD} is stale: run python -B tools/kb_dossiers.py")
    return out


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="fail when the files are stale or a dossier bullet has no source")
    args = ap.parse_args(argv)
    data, problems = build()
    if args.check:
        bad = check(data, problems, read_or_empty(OUT_JSON), read_or_empty(OUT_MD))
        for p in bad:
            print("FAIL:", p)
        if bad:
            return 1
        print(f"OK: {len(data['rows'])} rows; {OUT_JSON} and {OUT_MD} are current; every dossier bullet has an existing source")
        return 0
    for p in problems:
        print("FAIL:", p)
    if problems:
        return 1
    for p, text in ((OUT_JSON, dump(data)), (OUT_MD, render_md(data))):
        with open(os.path.join(ROOT, p), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    notyet = sorted({r["class"] for r in data["rows"].values() if r["dossier_status"] != "written"})
    print(f"{len(data['rows'])} rows -> {OUT_JSON} + {OUT_MD}; Dossier not yet written: {', '.join(notyet) or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
