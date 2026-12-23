"""Pair across herbs: the census of the static two-affliction pairs in our offence, and the gate on them.

The maintainer, 2026-12-17, after losing to Serpent rounds of kalmia + xentio: "asthma and clumsiness, they eat kelp, 50/50
to move onto the next logic... you should hit with paralysis and clumsiness and you KNOW they will eat paralysis." One eat
takes ONE held affliction of the eaten herb at random (kb/CONFLICTS.md #107). So a round never holds a lock piece beside
another affliction of its herb, in EITHER slot (a coin toss over which one stays; `kalmia xentio` is `xentio kalmia`); two
afflictions of one herb with no lock piece are a buffer and may go; paralysis as the second piece is never moved. The
FITNESS exception (asthma + weariness) needs the target's class, and the Serpent's stack around a lock piece (a lock piece
beside a non-lock piece of its herb while paralysis is held) needs the board: neither is a static fact, so this gate
applies the strict rule and a static pair of either kind fails here. The rule in the code: affliction_tracking_core/007 ataxia_herbPairOk; the dynamic second
slots (serpent/002 pickVenom, apostate/015 curse 2) ask it each round, and their tests run them (test_pair_herbs.lua,
test_serpent_adaptive.lua). This tool reads the pairs written into the code as literals, which no runtime rule sees:

  E1  `table.insert(envenomList, "v1")` and, within the next 8 lines, `table.insert(envenomListTwo, <expr>)`: each venom
      literal of <expr> is a second piece of v1.
  E2  a Lua table literal of exactly two venoms, or (Apostate files) of two curse words: { "v1", "v2" }.
  E3  two venom words in a row inside one string literal ("left leg gecko curare").
  E4  a function's two venom literals: `return "v1", "v2"` (dwc/003 runeGroupLock.selectVenoms).

Each pair is mapped venom -> affliction by the kb table (kb/classes/venom-gaps.md, "## The venoms": the game's Venom
records) and curse -> affliction by apostate/015's own CURSE_AFF (identity otherwise), then affliction -> herb by the
game's AFFLICTION SHOW records (kb/afflictions/afflictions.json, cure_options "eat <herb>"). Nothing is mapped by hand.
A word of one alias line (`dsl ... prefarar prefarar`) is one venom twice: the same piece, no pair.

Scope: src_new/scripts/levi_ataxia/levi/levi_scripts and ataxia/ataxia (the PvP offence and its engine) and
src_new/aliases. Not the basher (a denizen eats no herb) and not src_new/tests. A pair whose venom has no affliction of
ours (camus, loki, limb venoms) is skipped.

    python -B tools/check_herb_pairs.py            # the census: every static pair, its herbs and its verdict
    python -B tools/check_herb_pairs.py --check    # the gate: exit 1 on a coin-toss pair not in EXEMPT, or a stale EXEMPT row

EXEMPT holds the reviewed pairs (file, first, second) with the reason; a row that no longer matches a pair fails, so the
list stays true.

BLIND SPOTS (the review of 2026-12-17, finding 7; each is a pair this gate does not see):
  - every pair built at run time: a variable venom (`table.insert(envenomList, v1)`, `return lockVenom, "kalmia"`), a
    picker's order list, `envenomListTwo = { pickVenom(...) }`. The second slots of the Serpent, Apostate, Shaman, Pariah,
    Depthswalker and Psion ask the rule at run time; the other classes' do not, because the rule lost kills there in the
    simulators (kb/mechanics/foundations.md, "The census of the other classes");
  - a Sword and Shield pair, `slice gecko smash mid`: SMASH MID is no venom word (the old SNB aliases);
  - single-quoted strings and [[long strings]];
  - curse pairs in strings (E3) or returns (E4), and curse pairs outside the Apostate files;
  - a pair split across a table literal of more than two items, or a two-item table that is not a round;
  - a `--[[ ... ]]` block comment is not stripped, so a pair inside one is a false failure;
  - the basher and src_new/tests (out of scope).
"""
import argparse
import json
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src_new"
SCAN_DIRS = (SRC / "scripts" / "levi_ataxia" / "levi" / "levi_scripts",
             SRC / "scripts" / "levi_ataxia" / "levi" / "ataxia" / "ataxia",
             SRC / "aliases")
VENOM_TABLE = ROOT / "kb" / "classes" / "venom-gaps.md"
AFF_DB = ROOT / "kb" / "afflictions" / "afflictions.json"
APOSTATE = SRC / "scripts" / "levi_ataxia" / "levi" / "levi_scripts" / "apostate" / "015_CC_Apostate.lua"

# The herbs an eat uses (kb/afflictions/catalog.md, Herb column). A mineral is the same cure as its herb; the records
# name the herb first.
HERBS = ("kelp", "ginseng", "goldenseal", "lobelia", "ash", "bellwort", "bloodroot", "ginger", "pear")
# The lock pieces (affliction_tracking_core/007 ataxia_PAIR_LOCK).
LOCK = ("paralysis", "asthma", "slickness", "impatience", "anorexia")

# Reviewed pairs: (path relative to src_new, first, second) -> why it may stay. Each is a coin toss by the rule. Empty
# on 2026-12-17: the census found no static coin toss (the coin tosses were in the dynamic second slots; serpent/002 and
# apostate/015 now ask the rule each round).
EXEMPT = {}


def venom_affs(path=VENOM_TABLE):
    """venom -> [afflictions] from the kb table "## The venoms" (generated from the game's Venom records)."""
    out, on = {}, False
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            on = line.strip() == "## The venoms"
            continue
        if not on or not line.startswith("| ") or line.startswith("| Venom") or line.startswith("|---"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2:
            continue
        venom, gives = cells[0], cells[1]
        if gives.startswith("limbs:") or "no affliction" in gives or gives in ("-", ""):
            out[venom] = []
        else:
            out[venom] = [a.strip() for a in gives.split(",") if a.strip()]
    return out


def herb_of(path=AFF_DB):
    """affliction -> herb, from the game's AFFLICTION SHOW records (cure_options "eat <herb>")."""
    db = json.loads(path.read_text(encoding="utf-8"))
    out = {}
    for key, rec in db.items():
        for opt in rec.get("cure_options") or []:
            for item in opt:
                m = re.match(r"eat (\w+)$", item.strip())
                if m and m.group(1) in HERBS:
                    out.setdefault(key, m.group(1))
    return out


def curse_affs(path=APOSTATE):
    """Apostate curse word -> affliction: apostate.CURSE_AFF where the two differ, the word itself otherwise."""
    text = path.read_text(encoding="utf-8")
    m = re.search(r"apostate\.CURSE_AFF\s*=\s*\{(.*?)\}", text, re.S)
    out = {}
    if m:
        for k, v in re.findall(r"(\w+)\s*=\s*\"(\w+)\"", m.group(1)):
            out[k] = v
    words = set()
    m = re.search(r"apostate\.EVILEYES\s*=\s*\{(.*?)\}", text, re.S)
    if m:
        words = set(re.findall(r"(\w+)\s*=\s*true", m.group(1)))
    return {w: out.get(w, w) for w in words} if words else out


def verdict(a1, a2, herbs):
    """The runtime rule (ataxia_herbPairOk, with no class known) on two afflictions: cross, paralysis, buffer, same, or coin.
    Two-way: a lock piece in either slot beside another affliction of its herb is the coin toss."""
    if a1 == a2:
        return "same"
    if a2 == "paralysis":
        return "paralysis"
    h1, h2 = herbs.get(a1), herbs.get(a2)
    if not h1 or not h2 or h1 != h2:
        return "cross"
    return "coin" if (a1 in LOCK or a2 in LOCK) else "buffer"


def strip_comment(line):
    """The line without a trailing `--` comment (a `--` inside a string is kept: good enough for this code)."""
    out, quote = [], None
    i = 0
    while i < len(line):
        c = line[i]
        if quote:
            out.append(c)
            if c == "\\" and i + 1 < len(line):
                out.append(line[i + 1])
                i += 1
            elif c == quote:
                quote = None
        elif c in "\"'":
            quote = c
            out.append(c)
        elif line.startswith("--", i):
            break
        else:
            out.append(c)
        i += 1
    return "".join(out)


def body_lines(path):
    text = path.read_text(encoding="utf-8", errors="replace")
    m = re.search(r"\]\]--\r?\n", text) if text.startswith("--[[mudlet") else None
    start = text[:m.end()].count("\n") if m else 0
    lines = text.splitlines()
    return [(i + 1, strip_comment(lines[i])) for i in range(start, len(lines))]


def pairs_in(path, venoms, curses):
    """[(line, first, second, kind)] of one file; kind 'venom' or 'curse'."""
    rows = body_lines(path)
    out = []
    apostate = "apostate" in path.as_posix().lower()
    lit = re.compile(r"\"([a-z]+)\"")
    for idx, (ln, code) in enumerate(rows):
        # E1
        m = re.search(r"table\.insert\(\s*envenomList\s*,\s*\"([a-z]+)\"\s*\)", code)
        if m and m.group(1) in venoms:
            for ln2, code2 in rows[idx + 1: idx + 9]:
                if re.search(r"table\.insert\(\s*envenomList\s*,", code2):
                    break
                m2 = re.search(r"table\.insert\(\s*envenomListTwo\s*,(.*)$", code2)
                if m2:
                    tail = m2.group(1)
                    # A multi-line expression: read on to the closing parenthesis.
                    k = rows.index((ln2, code2))
                    while tail.count("(") + 1 > tail.count(")") and k + 1 < len(rows):
                        k += 1
                        tail += " " + rows[k][1]
                    for v in lit.findall(tail):
                        if v in venoms:
                            out.append((ln, m.group(1), v, "venom"))
                    break
        # E2
        for a, b in re.findall(r"\{\s*\"([a-z]+)\"\s*,\s*\"([a-z]+)\"\s*\}", code):
            if a in venoms and b in venoms:
                out.append((ln, a, b, "venom"))
            elif apostate and a in curses and b in curses:
                out.append((ln, a, b, "curse"))
        # E4
        for a, b in re.findall(r"\breturn\s+\"([a-z]+)\"\s*,\s*\"([a-z]+)\"", code):
            if a in venoms and b in venoms:
                out.append((ln, a, b, "venom"))
        # E3
        for s in re.findall(r"\"([^\"]*)\"", code):
            words = s.split()
            for i in range(len(words) - 1):
                if words[i] in venoms and words[i + 1] in venoms and words[i] != words[i + 1]:
                    out.append((ln, words[i], words[i + 1], "venom"))
    return out


def census(root=None, scan=None):
    root = root or SRC
    venoms = venom_affs()
    herbs = herb_of()
    curses = curse_affs()
    seen, rows = set(), []
    for d in (scan or SCAN_DIRS):
        for path in sorted(Path(d).rglob("*.lua")):
            rel = path.relative_to(root).as_posix()
            if "/basher/" in rel or rel.startswith("tests/"):
                continue
            for ln, a, b, kind in pairs_in(path, venoms, curses):
                table = venoms if kind == "venom" else {k: [v] for k, v in curses.items()}
                for a1 in table.get(a) or []:
                    for a2 in table.get(b) or []:
                        key = (rel, ln, a, b, a1, a2)
                        if key in seen:
                            continue
                        seen.add(key)
                        rows.append({"file": rel, "line": ln, "first": a, "second": b, "aff1": a1, "aff2": a2,
                                     "herb1": herbs.get(a1), "herb2": herbs.get(a2), "verdict": verdict(a1, a2, herbs)})
    return rows


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="exit 1 on a coin-toss pair not in EXEMPT, or a stale EXEMPT row")
    args = ap.parse_args(argv)
    rows = census()
    coins = [r for r in rows if r["verdict"] == "coin"]
    bad = [r for r in coins if (r["file"], r["first"], r["second"]) not in EXEMPT]
    used = {(r["file"], r["first"], r["second"]) for r in coins}
    stale = [k for k in EXEMPT if k not in used]
    if not args.check:
        for r in rows:
            print("%s:%d  %s + %s  (%s %s + %s %s)  %s" % (r["file"], r["line"], r["first"], r["second"], r["aff1"],
                  r["herb1"] or "-", r["aff2"], r["herb2"] or "-", r["verdict"]))
        print()
    for r in bad:
        lock = r["aff2"] if r["aff2"] in LOCK else r["aff1"]
        print("FAIL %s:%d: %s + %s is a coin toss: %s is a lock piece, and %s and %s share the herb %s (one eat takes one "
              "of the two). Pair across herbs (kb/mechanics/foundations.md), or add a reviewed row to EXEMPT in "
              "tools/check_herb_pairs.py" % (r["file"], r["line"], r["first"], r["second"], lock, r["aff1"], r["aff2"], r["herb1"]))
    for k in stale:
        print("FAIL stale EXEMPT row %s: %s + %s matches no coin-toss pair now; remove it" % k)
    n_by = {}
    for r in rows:
        n_by[r["verdict"]] = n_by.get(r["verdict"], 0) + 1
    print("check_herb_pairs: %d static pairs (%s); %d coin toss, %d exempt: %s" % (
        len(rows), ", ".join("%s %d" % kv for kv in sorted(n_by.items())), len(coins), len(coins) - len(bad),
        "FAIL" if (bad or stale) else "OK"))
    return 1 if (bad or stale) and args.check else 0


if __name__ == "__main__":
    sys.exit(main())
