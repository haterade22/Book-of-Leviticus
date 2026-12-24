"""The blocked-hit census: every place that counts an affliction or a hit as LANDED, and every block line of our attack.

The maintainer, 2026-12-17: "That needs a whole system fix to not count shield or rebounding or barrier hits or
reflections or parried." A blocked attack is neither landed nor cured; the game's block line is the authority
(src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua, "A BLOCKED ATTACK IS ITS OWN STATE";
.claude/projects/affliction-tracking-v3/README.md, "A blocked attack").

Three tables, re-found from the code on every run:
  1. BLOCK LINES: each row of ataxia_BLOCK_LINES (017): its captured instance in kb/raw (the row's `src`, checked), the
     live triggers whose real pattern matches that instance, and whether a trigger stamps it (ataxia_attackBlocked).
     A line that names us ("you", "your") must be stamped by its own trigger; a parry, a dodge or a reflection is
     stamped by 017's next-line link after our own give (an ally's attack prints the same line).
  2. GIVES: every call that records an affliction GIVEN to the target, by kind. tarAffed and its siblings run the link.
  3. COUNTERS: every consumer that counts a landing, a charge, a cure, a waste, a stall or a refusal, with its verdict
     (VERDICTS below): what it did with a blocked attack before 2026-12-18, and what it does now.

Usage:
  python -B tools/blocked_hits_census.py            the three tables
  python -B tools/blocked_hits_census.py --check    exit 1 when a block line that names us has no stamping trigger, a
                                                    row's src does not hold its line, or a counter has no verdict
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import check_cure_lines as C  # noqa: E402  (the folder tree, a trigger's patterns, Mudlet's match types)

SRC = os.path.join(ROOT, "src_new")
TRIG = os.path.join(SRC, "triggers")
API = os.path.join(SRC, "scripts", "levi_ataxia", "levi", "ataxia", "017_Affliction_Management.lua")
NAME = "Agathon"   # a stand-in name for a row that has no capture
CONTROL = "Agathon whistles a jaunty tune."   # a pattern that matches this too is a catch-all ("^.*$"), not a reader

ROW = re.compile(r'\{\s*kind\s*=\s*"(\w+)",\s*ours\s*=\s*(true|false),\s*(?:inplace\s*=\s*(true|false),\s*)?'
                 r'text\s*=\s*"((?:[^"\\]|\\.)*)"'
                 r'(?:,\s*src\s*=\s*"([^"]+)")?\s*\}', re.S)


def rel(p):
    return os.path.relpath(p, ROOT).replace("\\", "/")


def short(p):
    return rel(p).replace("src_new/triggers/levi_ataxia/for_levi/leviticus/", "triggers/")


def block_rows(path=API):
    with open(path, encoding="utf-8") as f:
        src = f.read()
    m = re.search(r"ataxia_BLOCK_LINES = \{(.*?)\n\}", src, re.S)
    return [{"kind": k, "ours": o == "true", "inplace": i == "true", "text": t, "src": s}
            for k, o, i, t, s in ROW.findall(m.group(1) if m else "")]


def template_re(text):
    out = re.escape(text)
    out = out.replace(re.escape("{T}"), r"(?P<T>[A-Z][\w' -]*?)").replace(re.escape("{P}"), r"\w+")
    return re.compile(r"(?:^|\| )" + out.replace(re.escape("{W}"), ".+") + r"\s*$")


def instance(row):
    """The captured line of a row's src, or None. Returns (line, error)."""
    if not row["src"]:
        return None, None
    path, _, num = row["src"].rpartition(":")
    full = os.path.join(ROOT, path)
    if not os.path.isfile(full):
        return None, f"src {row['src']}: no such file"
    with open(full, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    n = int(num)
    if n < 1 or n > len(lines):
        return None, f"src {row['src']}: no line {n}"
    m = template_re(row["text"]).search(lines[n - 1])
    if not m:
        return None, f"src {row['src']}: the line is not \"{row['text']}\""
    text = lines[n - 1]
    text = text[text.index("| ") + 2:] if "| " in text else text
    return text.strip(), None


def triggers():
    tree = C.folders(TRIG)
    out = []
    for path in sorted(glob.glob(os.path.join(TRIG, "**", "*.lua"), recursive=True)):
        head, body = C.read(path)
        if head is None:
            continue
        out.append({"path": path, "head": head, "body": body or "", "live": C.live(head, tree),
                    "pats": [(p, t) for p, t in C.patterns(head) if t not in (5, 7)]})
    return out


def code_only(body):
    return "\n".join(l for l in body.splitlines() if not l.strip().startswith("--"))


def block_table(trigs):
    rows, faults = [], []
    found = block_rows()
    if not found:
        faults.append("no row of ataxia_BLOCK_LINES was read from " + rel(API) + " (the table moved or its shape changed)")
    for row in found:
        line, err = instance(row)
        if err:
            faults.append(err)
        probe = line or row["text"].replace("{T}", NAME).replace("{P}", "he").replace("{W}", "a dirk")
        hits = [t for t in trigs if t["live"] and any(C.matches(p, ty, probe) and not C.matches(p, ty, CONTROL)
                                                      for p, ty in t["pats"])]
        stamps = [short(t["path"]) for t in hits if "ataxia_attackBlocked" in code_only(t["body"])]
        if row["ours"]:
            how = ("stamped by " + ", ".join(stamps)) if stamps else "NOT STAMPED"
            if not stamps:
                faults.append(f"block line names us but no live trigger stamps it: {row['text']}")
        else:
            how = "the next-line link (ataxia/017)" + ("; also " + ", ".join(stamps) if stamps else "")
        if row.get("inplace"):
            how += "; replaces the attack line (in place): stamps, takes nothing back"
        rows.append({"kind": row["kind"], "text": row["text"], "captured": row["src"] or "UNCAPTURED (live check)",
                     "readers": [short(t["path"]) for t in hits], "how": how})
    return rows, faults


GIVE_FNS = ["tarAffed", "tarSingleAff", "tarDoubleAff", "tarTripleAff", "addAffList", "ataxia_tarAffTimed",
            "tarBonusAff", "tarZealHit"]
GIVE_RE = re.compile(r"\b(" + "|".join(GIVE_FNS) + r"|applyAffV3|paAff|tarAffedGuess)\s*\(")
OWN_CHECK = re.compile(r"rebounds back onto you|reflection|parries the attack|dodges|but miss|magical shield|is warded")
CORE = {"017_Affliction_Management.lua", "007_Branching_State_Tracker.lua", "008_V3_Integration.lua",
        "001_Miscellaneous_Aff_Tracking_Methods.lua", "014_Opponent_Model.lua"}


# A give from a script: where its call comes from. Each one is a game line (so it runs the link), a guess, or a belief
# that no attack carries. A new one fails --check until it is decided here.
SCRIPT_GIVES = {
    ("ataxia/016_Targeting_Functions.lua", "tarAffed"): "ataxia_sleizakHit, from the sleizak hit lines (194, double_slash/012): link",
    ("levi_scripts/apostate/015_CC_Apostate.lua", "tarAffed"):
        "the trample's own limb line (trigger apostate/029): link; SHRIVEL's cost line (curing_bals/014): not when a block line came since its run line (ataxia_blockedSince)",
    ("ataxia/ataxia/005_Affliction_Relapses_for_Two-handed.lua", "tarAffedGuess"): "guess (a relapse timer): no link",
    ("ataxia/ataxia/005_Affliction_Relapses_for_Two-handed.lua", "tarAffed"): "inside the guess wrapper: no link",
    ("ataxia/limb_management/007_Target_Applied_Somewhere.lua", "applyAffV3"):
        "his restoration line leaves a limb level: no attack of ours",
    ("levi_scripts/dragon/002_Dragon_Offense.lua", "tarAffed"): "the rend's hit line (triggers 817, 554, 556): link",
    ("levi_scripts/dwc/004_Infernal_Prefarar.lua", "applyAffV3"): "the deafness a new target is assumed to have: no attack",
    ("levi_scripts/mage/004_Magi_Offense.lua", "tarAffed"): "freezeLevel, from the freeze line (general/021, 024): link",
    ("levi_scripts/serpent/002_Serpent_Offense.lua", "tarAffed"): "the snap line (fratricide): link",
    ("levi_scripts/shikudo/010_Shikudo_Strike_Ledger.lua", "tarAffed"): "the strike's own line in the ledger: link",
    ("ataxia/affliction_tracking_core/009_Test_Scenario.lua", "applyAffV3"): "the V3 self test (a command), no fight",
}


def give_table(trigs):
    counts = {}
    odd = []
    for t in trigs:
        code = code_only(t["body"])
        kinds = set(GIVE_RE.findall(code))
        if not kinds:
            continue
        state = "live" if t["live"] else "off"
        multi = "isMultiline: 'yes'" in t["head"]
        own = bool(OWN_CHECK.search(code))
        for k in kinds:
            if k in GIVE_FNS:
                cat = "link" + (" + own block check" if own else "")
            elif k == "applyAffV3":
                cat = "applyAffV3 direct: NO LINK"
            elif k == "paAff":
                cat = "party call: no link (no hit line)"
            else:
                cat = "guess: no link (no hit line)"
            key = (state, "multiline" if multi else "one line", cat)
            counts[key] = counts.get(key, 0) + 1
            if t["live"] and k == "applyAffV3":
                odd.append((short(t["path"]), k))
    scripts = []
    for path in sorted(glob.glob(os.path.join(SRC, "scripts", "**", "*.lua"), recursive=True)
                       + glob.glob(os.path.join(SRC, "aliases", "**", "*.lua"), recursive=True)):
        if os.path.basename(path) in CORE:
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()
        for i, l in enumerate(lines, 1):
            if l.strip().startswith("--"):
                continue
            for k in GIVE_RE.findall(l):
                r = os.path.relpath(path, os.path.join(SRC, "scripts", "levi_ataxia", "levi")).replace("\\", "/")
                scripts.append((rel(path), i, k, SCRIPT_GIVES.get((r, k))))
    return counts, odd, scripts


# ---------------------------------------------------------------------------------------------------------------------
# COUNTERS. A site is (file, kind). Its verdict: what a blocked attack did to it before 2026-12-18 -> what it does now.
# A new site with no verdict fails --check: decide it, and write it here.
# ---------------------------------------------------------------------------------------------------------------------
COUNTER_RES = [
    ("engine charge", re.compile(r"\b(?:ataxiaGroupLock|G)\.(?:charge|chargeIfSent)\s*\(")),
    ("landing listener", re.compile(r"(?:registerAnonymousEventHandler|\bon|\brec)\(\s*\"tar afflicted\"|event == \"tar afflicted\"")),
    ("cure listener", re.compile(r"(?:registerAnonymousEventHandler|\bon|\brec)\(\s*\"target cured aff\"")),
    ("block listener", re.compile(r"(?:registerAnonymousEventHandler|\bon|\brec)\(\s*\"tar blocked\"")),
    ("landing stamp read", re.compile(r"affLastConfirmedV3\s*\[[^]]*\](?!\s*=[^=])")),
    ("count by line", re.compile(r"\b\w*(?:[Ww]aste|[Ss]tall|[Rr]efus|[Ll]anding|[Mm]isses)\w*\s*=\s*\(?[\w.\[\]\"]+\s*(?:or 0\)?)?\s*\+\s*1")),
]
ENGINE_AFTER = ("block-aware through the engine: G.onBlocked takes back a landing the block undid and does not count the "
                "blocked send toward REPEAT_LIMIT (a rest it started is lifted)")
VERDICTS = {
    # The engine and its class callers (one charge rule for all classes on it).
    ("ataxia/ataxia/012_Group_Lock_Engine.lua", "engine charge"):
        ("a blocked send counted as a send with no landing: 4 in a row rested the piece 8 s", ENGINE_AFTER),
    ("ataxia/ataxia/012_Group_Lock_Engine.lua", "landing listener"):
        ("a hit-line give that rebounded/was parried right after counted as landed (landedAt)", ENGINE_AFTER),
    ("ataxia/ataxia/012_Group_Lock_Engine.lua", "block listener"): ("(new)", "G.onBlocked"),
    ("ataxia/class_things/006_Alchemist_Group.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("ataxia/monk/005_Monk_Group_Lock.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/bard/002_Bard_Group.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/blademaster/005_CC_BM_Ice.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/depthswalker/016_DW_Group.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/dragon/002_Dragon_Offense.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/dwc_runie/009_Runewarden_Group_Lock.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/mage/004_Magi_Offense.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/psion/003_Psion_Group_Lock.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/rw_2h/001_RW_2H_Logic.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/serpent/002_Serpent_Offense.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    ("levi_scripts/shaman/028_Shaman_Offense.lua", "engine charge"): ("as the engine", ENGINE_AFTER),
    # The opponent model.
    ("ataxia/ataxia/014_Opponent_Model.lua", "landing listener"):
        ("a hit-line give taken back by a block counted as his landing; rebounding and shield (274, 275) counted as "
         "afflictions he holds", "O.onBlocked takes the landing back; DEFENCES (curseward, rebounding, shield) are no landing"),
    ("ataxia/ataxia/014_Opponent_Model.lua", "block listener"):
        ("(new)", "O.onBlocked: the landing taken back, and habit(name, 'blocked:<kind>') counts his blocks per minute"),
    # The fight log.
    ("ataxia/misc_scripts/026_Fight_Log.lua", "landing listener"): ("+tar row", "+tar row; a block writes a !tar row"),
    ("ataxia/misc_scripts/026_Fight_Log.lua", "cure listener"): ("-tar row", "unchanged: a block raises no cure"),
    ("ataxia/misc_scripts/026_Fight_Log.lua", "block listener"): ("(new)", "!tar <kind> <afflictions taken back>"),
    # Display and echo listeners: they show what the tracker holds; a block takes the give back before the prompt.
    ("ataxia/ataxia/004_Firelord_Stuff.lua", "landing listener"):
        ("Firelord display of a give", "unchanged (display only)"),
    ("levi_scripts/shikudo/012_Shikudo_Combo_Echo.lua", "landing listener"):
        ("the [SK] line lists a give", "unchanged (display only)"),
    # Class listeners of a landing.
    ("levi_scripts/dwc_runie/007_Runewarden_Dual_Cutting_Group.lua", "landing listener"):
        ("(new, 2026-12-21)", "counts nothing: a line showed the new target's rebounding or shield, as the Serpent's reboundingSeen"),
    ("levi_scripts/serpent/002_Serpent_Offense.lua", "landing listener"):
        ("reboundingSeen from tarAffed('rebounding')", "unchanged: the rebound line still gives rebounding after the stamp"),
    ("levi_scripts/serpent/002_Serpent_Offense.lua", "landing stamp read"):
        ("the waste counter judged 'landed' from affLastConfirmedV3[aff] >= sentAt: a venom that a rebound or shield took back "
         "still counted as landed, so the class venom looked wasted",
         "asks ataxia_landed(target, aff, sentAt) (a give taken back is no landing); the stamp read stays as the fallback "
         "when ataxia_landed is not loaded"),
    # Counters of something else (a capture's unanswered probes, the decision log's frames): no attack of ours.
    ("ataxia/misc_scripts/025_KB_Capture.lua", "count by line"): ("probes with no answer", "not a hit: unchanged"),
    ("ataxia/misc_scripts/034_Decision_Log.lua", "count by line"): ("refused log frames", "not a hit: unchanged"),
    # Class counters that count a game line, not an absence.
    ("levi_scripts/shikudo/010_Shikudo_Strike_Ledger.lua", "count by line"):
        ("refusals counted on the game's refusal line", "unchanged: a refusal is its own line, not a block"),
    ("levi_scripts/apostate/015_CC_Apostate.lua", "count by line"):
        ("opener refusals on the refusal line", "unchanged: a refusal line, not an absence"),
}


def counter_table():
    root = os.path.join(SRC, "scripts", "levi_ataxia", "levi")
    rows, faults = [], []
    files = sorted(glob.glob(os.path.join(SRC, "scripts", "**", "*.lua"), recursive=True)
                   + glob.glob(os.path.join(TRIG, "**", "*.lua"), recursive=True))
    for path in files:
        if "mudlet-mapper" in path or os.path.basename(path) in ("017_Affliction_Management.lua",
                                                                 "007_Branching_State_Tracker.lua"):
            continue   # the tracker and the block API themselves (their listeners: VERDICTS by hand, below)
        r = os.path.relpath(path, root).replace("\\", "/")
        with open(path, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()
        seen = set()
        for i, l in enumerate(lines, 1):
            s = l.strip()
            if s.startswith("--"):
                continue
            for kind, rx in COUNTER_RES:
                if rx.search(l) and (r, kind) not in seen:
                    if "/basher/" in r or "/mnemosyne/" in r or "/gear" in r:
                        continue   # PvE and inventory: no target of ours fights back with a shield there
                    if re.search(r"\bfunction\s+G\.(charge|chargeIfSent)\b", l):
                        continue
                    seen.add((r, kind))
                    v = VERDICTS.get((r, kind))
                    if not v:
                        faults.append(f"no verdict: {r}:{i} {kind}")
                        v = ("NEW", "NO VERDICT: decide it and add it to VERDICTS")
                    rows.append({"site": f"{r}:{i}", "kind": kind, "before": v[0], "after": v[1]})
    stale = [k for k in VERDICTS if not any(row["site"].startswith(k[0] + ":") and row["kind"] == k[1] for row in rows)]
    for k in stale:
        faults.append(f"verdict with no site (moved or gone): {k[0]} {k[1]}")
    return rows, faults


# A multiline trigger whose LAST pattern is the hit line gives on the hit line: the next-line link must run (re-review N1,
# composition/009 and misc/006). It says so with this comment.
HIT_LAST = "-- blocked-hits: gives on its hit line"
STAMP_KIND = re.compile(r'ataxia_attackBlocked\(\s*[^,]*,\s*"(\w+)"')


def stamp_table(trigs):
    """Every live trigger that stamps (ataxia_attackBlocked) or reads its outcome line (ataxia_outcomeLine): the kinds it
    names must be kinds of ataxia_BLOCK_LINES. And every live MULTILINE trigger that gives must read its outcome line
    (review HIGH 1 (a), 2026-12-17: it gives on line 2, so a link would watch line 3, the next attack's)."""
    kinds = {r["kind"] for r in block_rows()}
    rows, faults = [], []
    for t in trigs:
        if not t["live"]:
            continue
        code = code_only(t["body"])
        named = sorted(set(STAMP_KIND.findall(code)))
        outcome = "ataxia_outcomeLine" in code
        if named or outcome:
            rows.append((short(t["path"]), named, outcome))
        for k in named:
            if k not in kinds:
                faults.append(f"{short(t['path'])} stamps the kind {k}, which no row of ataxia_BLOCK_LINES has")
        hit_last = HIT_LAST in t["body"]
        if hit_last and outcome:
            faults.append(f"{short(t['path'])}: marked as giving on its hit line, but calls ataxia_outcomeLine (then no "
                          "link checks the line after its hit: re-review N1)")
        if "isMultiline: 'yes'" in t["head"] and GIVE_RE.search(code) and not outcome and not hit_last:
            faults.append(f"{short(t['path'])}: a multiline trigger gives on its outcome line without ataxia_outcomeLine "
                          f"(or, when its last pattern is the hit line, the marker '{HIT_LAST}')")
    return rows, faults


COUNTER = os.path.join(TRIG, "levi_ataxia", "for_levi", "leviticus", "game_line_counter", "001_Game_Line_Counter.lua")


def counter_check(groups=os.path.join(TRIG, "_groups.yaml"), counter=COUNTER, trig=TRIG):
    """The line key of ataxia/017 reads ataxiaTemp.gameLine, which ONE catch-all trigger advances once per game line. It
    must run before every other trigger of the package: its folder is the FIRST child of the root (Muddler emits child
    folders before items, in _groups.yaml order), it is on, its pattern matches every line, and its body counts."""
    faults = []
    first = None
    with open(groups, encoding="utf-8") as f:
        for raw in f:
            m = re.match(r"^  - name: (.*?)\s*$", raw.rstrip("\r\n"))
            if m:
                first = m.group(1).strip("'\"")
                break
    if first != "Game Line Counter":
        faults.append(f"the first folder of the trigger tree is {first!r}, not 'Game Line Counter' (ataxia/017's line key)")
    if not os.path.isfile(counter):
        faults.append("the game line counter trigger is missing: " + rel(counter))
        return faults
    head, body = C.read(counter)
    tree = C.folders(os.path.dirname(groups))
    if head is None or not C.live(head, tree):
        faults.append("the game line counter trigger is off")
    else:
        # Its own hierarchy must put it in that folder (fourth review R4-3), alone, and it must read one line.
        hm = re.search(r"hierarchy:\r?\n(.*?)\r?\n[A-Za-z]", head, re.S)
        parts = [p for p in re.findall(r"- ([^\r\n]+)", hm.group(1) if hm else "") if p not in C.DISSOLVED]
        if parts != ["Levi_Ataxia", "Game Line Counter"]:
            faults.append(f"the game line counter's hierarchy resolves to {'/'.join(parts)!r}, not 'Levi_Ataxia/Game Line Counter'")
        if "isMultiline: 'no'" not in head:
            faults.append("the game line counter is not a single-line trigger")
        others = []
        for path in glob.glob(os.path.join(trig, "**", "*.lua"), recursive=True):
            if os.path.abspath(path) == os.path.abspath(counter):
                continue
            h2, _ = C.read(path)
            hm2 = re.search(r"hierarchy:\r?\n(.*?)\r?\n[A-Za-z]", h2 or "", re.S)
            p2 = [p for p in re.findall(r"- ([^\r\n]+)", hm2.group(1) if hm2 else "") if p not in C.DISSOLVED]
            if p2[:2] == ["Levi_Ataxia", "Game Line Counter"]:
                others.append(os.path.basename(path))
        if others:
            faults.append("the game line counter's folder holds other items: " + ", ".join(sorted(others)))
        if not any(C.matches(p, t, CONTROL) and C.matches(p, t, "") for p, t in C.patterns(head)):
            faults.append("the game line counter's pattern does not match every line")
    if "ataxiaTemp.gameLine = (ataxiaTemp.gameLine or 0) + 1" not in code_only(body or ""):
        faults.append("the game line counter's body does not advance ataxiaTemp.gameLine")
    return faults


def main(argv):
    check = "--check" in argv
    trigs = triggers()
    brows, bf = block_table(trigs)
    counts, odd, scripts = give_table(trigs)
    crows, cf = counter_table()
    srows, sf = stamp_table(trigs)
    if not check:
        print("BLOCK LINES (kind | line | captured | how it is stamped | live triggers that read it)")
        for r in brows:
            print(f"  {r['kind']:<10} | {r['text']} | {r['captured']} | {r['how']} | {', '.join(r['readers']) or '-'}")
        print("\nGIVES in triggers (state, shape, block handling): count")
        for k in sorted(counts):
            print(f"  {k[0]:<4} {k[1]:<9} {k[2]}: {counts[k]}")
        for f, k in odd:
            print(f"  live trigger with {k}: {f}")
        print("\nGIVES in scripts and aliases (outside the tracker): file:line call")
        for f, i, k, v in scripts:
            print(f"  {f}:{i} {k}: {v or 'NO VERDICT'}")
        print("\nSTAMPS (live trigger | kinds it stamps | reads its outcome line)")
        for f, named, outcome in srows:
            print(f"  {f} | {', '.join(named) or '-'} | {'yes' if outcome else 'no'}")
        print("\nCOUNTERS (site | kind | before | after)")
        for r in crows:
            print(f"  {r['site']} | {r['kind']} | {r['before']} | {r['after']}")
    faults = bf + cf + sf + counter_check() + [f"no verdict for a script give: {f}:{i} {k}" for f, i, k, v in scripts if not v]
    for f in faults:
        print("FAULT: " + f)
    print(f"blocked_hits_census: {len(brows)} block lines, {sum(counts.values())} trigger give sites, "
          f"{len(scripts)} script give sites, {len(srows)} stamping triggers, {len(crows)} counters, {len(faults)} faults")
    return 1 if (check and faults) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
