"""How many curing supplies our wades use: per wade, per hour, and for one long wade.

    python -B tools/supply_use.py                 # the table, from every closed raw wade record (the client's, the stored, the other computer's)
    python -B tools/supply_use.py --lua           # also the Lua table for SUP.NEED in mnemosyne/025_Supplies.lua
    python -B tools/supply_use.py --out DIR --last 10

THE SOURCE. The raw wade records (tools/wade_raw.py, every_record) hold every game line of a wade, and SSC prints a
row for each cure it sends: `[Curing]: RIFTEAT AURUM`, `[Curing]: SIP HEALTH`, `[Curing]: OUTR QUICKSILVER` ... (kb/curing/
server-side-curing.md, "Where SSC eats from"). This tool counts those rows. The parts of one record (`_part2`) are one wade.

WHAT ONE ROW COSTS (our reading of the rows, checked on the records of 2026-12-15):
  - a herb or a mineral: RIFTEAT takes one from the rift. OUTR / OUTRIFT takes one out, and the EAT, APPLY or PUT (a pipe) that
    follows uses it. An EAT with no OUTR before it eats one that was out already. So the use is RIFTEAT + max(OUTR, EAT + APPLY).
  - an elixir or a salve: SIP / APPLY takes one sip from a vial. An empty vial refills itself from the rift (the game's
    line, 16 times in our records of 2026-12-21 to 23), so a wade lives on its vials and the rift. Addiction doubles a sip (HELP: AFFLICTION SHOW addiction); not counted.
  The rows are the cures SSC SENT. A cure that the game refused is counted too, so the numbers are a little high: safe for a target.

ONE LONG WADE. The raw records are new (since v4.7.686, 2026-12-15) and cover only part of the last wades, so the use per hour comes
from them, and the length of a long wade from wades.db: the longest of the last N wades, from its first ripple's start to its last
ripple's end, without each pause of more than GAP between two ripples. (Until 2026-12-24 a wade with such a pause was left out, and with it
the longest that we have: number 213, ripples 1 to 76, played on three days.)
The need of one long wade = the highest use per hour of any record x those hours. The rate is the highest, not the mean, because the
check does not know which class the next wade is in. mnemosyne/025_Supplies.lua stops `gowade` below 1 x the need, and calls
2 x the need the target.
--lua keeps the rate that ships where it is higher than what the records of this computer show: the records behind it can be on another
computer or gone. A rate goes down by hand only, with its reason beside it.

Reads only. Writes nothing.
"""
import argparse
import math
import os
import re
import sqlite3
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wade_db   # noqa: E402
import wade_raw  # noqa: E402

GAP = 3600
SHIPPED = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "src_new", "scripts", "levi_ataxia", "levi", "ataxia",
                       "mnemosyne", "025_Supplies.lua")
CURING = re.compile(r"^\[Curing\]: (RIFTEAT|EAT|OUTR|OUTRIFT|SIP|APPLY|PUT) (\S+)")
FOOT = re.compile(r"^# stopped: .*\| ([\d.]+) s")
# The fluids in a vial (HELP 7.14: "2000 sips of health and mana, 1000 sips of most curatives").
ELIXIRS = {"health", "mana", "immunity", "speed", "frost", "levitation", "venom"}
SALVES = {"mending", "caloric", "epidermal", "restoration", "mass"}


def counts_of(paths):
    """{item: {verb: n}} and the seconds that the record covers, for the parts of one record."""
    c, secs, first, last = {}, 0.0, None, None
    for p in paths:
        footer = None
        for epoch, _, kind, text in wade_raw.rows(p):
            if kind == "head":
                continue
            first = epoch if first is None else first
            last = epoch
            m = CURING.match(text) if kind == "|" else None
            if m:
                item = m.group(2).lower()
                d = c.setdefault(item, {})
                d[m.group(1)] = d.get(m.group(1), 0) + 1
        for _, line in wade_raw.lines_of(p):
            f = FOOT.match(line)
            if f:
                footer = float(f.group(1))
        if footer:
            secs = footer       # the footer of the last part counts the whole record
    if not secs and first is not None:
        secs = last - first
    return c, secs


def use_of(item, verbs):
    """Units that left our stock: sips for a fluid, items for a herb or a mineral."""
    g = verbs.get
    if item in ELIXIRS or item in SALVES:
        return g("SIP", 0) + g("APPLY", 0)
    out = g("OUTR", 0) + g("OUTRIFT", 0)
    return g("RIFTEAT", 0) + max(out, g("EAT", 0) + g("APPLY", 0))


def records(out, profile=None):
    """(record, its parts). The default folder means every CLOSED record this computer can read (the client's folder and the other computer's too);
    with another --out only the records in it, and those of `profile` when it is given."""
    live = os.path.normcase(os.path.realpath(out)) == os.path.normcase(os.path.realpath(wade_db.OUT))
    groups = {}
    for p in wade_raw.every_record(profile or (wade_db.find_profile() if live else None), [out], shared=live, closed_only=True).values():
        groups.setdefault(wade_raw.key(p)[0], []).append(p)
    for name in sorted(groups):
        yield name, sorted(groups[name], key=wade_raw.key)


def long_wade(out, last):
    """(hours, wade id, ripples, what was left out and why) from wades.db. A pause of more than GAP is no time of the wade."""
    db = os.path.join(out, "wades.db")
    if not os.path.exists(db):
        return None, None, None, ["no wades.db in %s" % out]
    c = sqlite3.connect("file:%s?mode=ro" % db.replace("\\", "/"), uri=True)
    best, skipped = (0.0, None, None), []
    for wid, cls in c.execute("select id, class from wades order by started desc limit ?", (last,)).fetchall():
        rows = c.execute("select ripple, started, sec from ripples where wade=? and started is not null order by started", (wid,)).fetchall()
        if not rows:
            skipped.append("%d: no ripples" % wid)
            continue
        pauses = [p for p in (b[1] - (a[1] + (a[2] or 0)) for a, b in zip(rows, rows[1:])) if p > GAP]
        if pauses:
            skipped.append("%d (%s): %d pause(s) between ripples, %.1f h, not counted" % (wid, cls, len(pauses), sum(pauses) / 3600))
        h = (rows[-1][1] + (rows[-1][2] or 0) - rows[0][1] - sum(pauses)) / 3600
        if h > best[0]:
            best = (h, wid, "%s, ripples %d-%d" % (cls, rows[0][0], rows[-1][0]))
    return best[0], best[1], best[2], skipped


def shipped(path=SHIPPED):
    """{item: the use an hour that SUP.NEED and SUP.LONG_HOURS ship}."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    hours = float(re.search(r"^SUP\.LONG_HOURS = ([\d.]+)", text, re.M).group(1))
    body = re.search(r"^SUP\.NEED = \{(.*?)^\}", text, re.M | re.S).group(1)
    return {i: int(n) / hours for i, n in re.findall(r"(\w+) = (\d+)", body)}


def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=wade_db.OUT)
    ap.add_argument("--last", type=int, default=10)
    ap.add_argument("--lua", action="store_true")
    a = ap.parse_args(argv)

    per = []
    for name, paths in records(a.out):
        c, secs = counts_of(paths)
        per.append((name, secs, {i: use_of(i, v) for i, v in c.items() if use_of(i, v) > 0}))
    if not per:
        print("no closed raw wade record in %s, and none in the client's or the shared folder" % wade_raw.folder(a.out))
        return 1
    hours, wid, what, skipped = long_wade(a.out, a.last)

    timed = [(n, s, u) for n, s, u in per if s > 0]
    for n, s, _ in per:
        if s <= 0:
            print("  left out: %s has no length (no footer and no rows)" % n)
    if not timed:
        print("no raw wade record has a length")
        return 1

    def rate_of(i):
        return max(u.get(i, 0) * 3600 / s for _, s, u in timed)

    items = sorted({i for _, _, u in per for i in u}, key=lambda i: -rate_of(i))
    print("Records: " + "; ".join("%s %.2f h" % (n, s / 3600) for n, s, _ in per))
    if hours:
        print("Long wade: %.2f h (wade %s, %s; the longest of the last %d in wades.db)" % (hours, wid, what, a.last))
    for s in skipped:
        print("  left out: " + s)
    head = "%-12s" % "item" + "".join("%10s" % ("wade %d" % (k + 1)) for k in range(len(per))) + "%10s%10s%10s" % ("max/h", "1 long", "2 long")
    print(head)
    need = {}
    for i in items:
        rate = rate_of(i)
        one = int(math.ceil(rate * (hours or 0)))
        need[i] = one
        print("%-12s" % i + "".join("%10d" % u.get(i, 0) for _, _, u in per) + "%10.1f%10d%10d" % (rate, one, 2 * one))
    if a.lua and not hours:
        print("no table: without the length of a long wade each need would be 0")
        return 1
    if a.lua:
        hours = round(hours, 2)                                    # what the table says: else a second run over its own output moves the numbers
        need = {i: int(math.ceil(rate_of(i) * hours)) for i in items}
        old = {i: int(math.ceil(r * hours - 1e-6)) for i, r in shipped().items()}
        kept = sorted(i for i in old if old[i] > need.get(i, 0))
        need.update((i, old[i]) for i in kept)
        print("SUP.LONG_HOURS = %.2f" % hours)
        print("SUP.NEED = {   -- tools/supply_use.py: one long wade at the highest rate per hour")
        print("  " + ", ".join("%s = %d" % (i, need[i]) for i in sorted(need)) + ",")
        print("}")
        print("-- the shipped rate is higher than these records and stays: " + (", ".join(kept) or "none"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
