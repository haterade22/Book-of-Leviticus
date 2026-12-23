"""How much food our wades eat, and how hungry they got: per record.

    python -B tools/food_use.py              # the table, from the stored raw wade records

THE SOURCE: the raw wade records (tools/wade_raw.py), as tools/supply_use.py reads them. A food is counted on the game's own eat
line, never on our command:
  - bought or horn food: "You quickly devour X.", "You consume X leisurely, enjoying every bite.", "You eat X with gusto." (all
    four seen in one minute on 2026-12-16, 13:14:58-59, four loaves of waybread from "starving to death"), and a plain
    "You eat X." whose X is no curing herb or mineral (CURE_WORDS);
  - a corpse (the boon Obligate Carnivore): "With primal ferocity, you dig into the corpse of ...".
The hunger lines are the game's own, verbatim from the record of 2026-12-16 (kb/raw/live/2026-12-16_hunger-lines.txt), and the
STAT row "| Hunger  : <state>". A pass-out is "Your legs collapse from under you and consciousness leaves you as you pass out.".

NO NEED IS DERIVED (review 2026-12-16). The corpses were eaten under Obligate Carnivore (a boon's upkeep), and the only bought
food was eaten while starving, so neither measures how much bought food a wade needs; what one food restores is not measured
either (docs/live-checks.md, row 238). mnemosyne/025 rests the gowade rule on STAT and a small UNVERIFIED floor instead. The
table shows each record: what was eaten, the hunger lines, the pass-outs and the STAT words in order.

Reads only. Writes nothing.
"""
import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import supply_use  # noqa: E402
import wade_db     # noqa: E402

# The curing herbs and minerals (mnemosyne/025 SUP.HERBS and the minerals of SUP.NEED): "You eat a calamine crystal." is a cure.
CURE_WORDS = ("antimony argentum arsenic aurum calamine cuprum ferrum magnesium malachite plumbum potash quartz quicksilver "
              "realgar stannum bisemutum gypsum ash bayberry bellwort bloodroot cohosh elm ginger ginseng goldenseal hawthorn "
              "kelp kola lobelia skullcap valerian sileris irid pear moss").split()
FOOD_EAT = [
    re.compile(r"^You quickly devour (.+)\.$"),
    re.compile(r"^You consume (.+) leisurely, enjoying every bite\.$"),
    re.compile(r"^You eat (.+) with gusto\.$"),
]
PLAIN_EAT = re.compile(r"^You eat (.+)\.$")
CORPSE_EAT = re.compile(r"^With primal ferocity, you dig into the corpse of ")
PASS_OUT = "Your legs collapse from under you and consciousness leaves you as you pass out."
STAT_ROW = re.compile(r"^\|\s+Hunger\s+:\s+(.+?)(?:\s{2,}|\s*\|?\s*$)")
# The game's hunger lines, mildest first (the record of 2026-12-16; mnemosyne/025 SUP.HUNGER_LINES holds the same text).
HUNGER_LINES = [
    "Your stomach notifies you that it is beginning to feel hungry. Perhaps you should find yourself some food.",
    "Your need for sustenance is becoming serious. You must find food soon or you will begin to suffer harm.",
    "Your legs begin to tremble with weakness and you feel light-headed and dizzy. The thought of food looms foremost in your mind.",
    "Your mental equilibrium is disturbed by overpowering thoughts of food.",
    "You double over in pain as your stomach virtually collapses.",
]


def is_cure(item):
    words = re.findall(r"[a-z]+", item.lower())
    return any(w in CURE_WORDS for w in words)


def classify(text):
    """'food', 'corpse', 'passout', 'hunger', ('stat', state) or None, for one game line."""
    for p in FOOD_EAT:
        if p.match(text):
            return "food"
    if CORPSE_EAT.match(text):
        return "corpse"
    m = PLAIN_EAT.match(text)
    if m and not is_cure(m.group(1)):
        return "food"
    if text == PASS_OUT:
        return "passout"
    if text in HUNGER_LINES:
        return "hunger"
    m = STAT_ROW.match(text)
    if m:
        return ("stat", m.group(1).strip().lower())
    return None


def count(lines):
    """{food, corpse, passout, hunger, stats: [states]} for the game lines of one record."""
    c = {"food": 0, "corpse": 0, "passout": 0, "hunger": 0, "stats": []}
    for text in lines:
        k = classify(text)
        if isinstance(k, tuple):
            c["stats"].append(k[1])
        elif k:
            c[k] += 1
    return c


def record_lines(paths):
    import wade_raw
    first = last = None
    out = []
    for p in paths:
        for epoch, _, kind, text in wade_raw.rows(p):
            if kind == "head":
                continue
            first = epoch if first is None else first
            last = epoch
            if kind == "|":
                out.append(text)
    return out, (last - first) if first is not None else 0


def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=wade_db.OUT)
    a = ap.parse_args(argv)
    per = []
    for name, paths in supply_use.records(a.out):
        lines, secs = record_lines(paths)
        per.append((name, secs, count(lines)))
    if not per:
        print("no raw wade records")
        return 1
    print("%-32s %6s %5s %7s %7s %8s  %s" % ("record", "hours", "food", "corpse", "hunger", "passout", "STAT hunger, in order"))
    for name, secs, c in per:
        print("%-32s %6.2f %5d %7d %7d %8d  %s" % (name, secs / 3600.0, c["food"], c["corpse"], c["hunger"], c["passout"],
                                                 " > ".join(c["stats"]) or "-"))
    print("No food need is derived: corpses under Obligate Carnivore and food eaten while starving measure no bought food "
          "(live check 238 measures one food).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
