"""What each class is good at, from our own records, and which class to play for the time we have.

The maintainer, 2026-12-20: "We need to track those measurements and metrics and keep it in our database. [...] If I
only have time to do X. Do it with this class because it is the most benefiticul to your time constraints."

Reads .wades/wades.db (the wade tracker's tables `wades`, `ripples` and the bashing table `visits`; tools/wade_db.py)
and keeps one row per class and measure in its table `class_metrics`, written again at each run (and at each
tools/wade_report.py run). Every number is OURS. A class with fewer samples than MIN_N is listed but never picked.

    python -B tools/class_metrics.py                       # the table
    python -B tools/class_metrics.py --minutes 60          # the best class for 60 minutes: wade depth, XP, gold
    python -B tools/class_metrics.py --minutes 30 --goal xp
"""
import argparse
import os
import sqlite3
import statistics
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

MIN_N = 10            # wades (depth) or bashing hours x10 (rates) before a class can be picked; a model choice
GOALS = ("depth", "xp", "gold")

SCHEMA = """CREATE TABLE IF NOT EXISTS class_metrics(class text, measure text, value real, n int, unit text,
  computed real, primary key(class, measure))"""


def compute(con):
    """Rows (class, measure, value, n, unit) from the tracker's tables."""
    rows = []
    depth = {}
    for cl, lr in con.execute("SELECT class, last_ripple FROM wades WHERE class IS NOT NULL AND last_ripple IS NOT NULL"):
        depth.setdefault(cl, []).append(lr)
    for cl, v in depth.items():
        rows.append((cl, "wade_ripple_avg", round(statistics.mean(v), 1), len(v), "last ripple reached, average"))
        rows.append((cl, "wade_ripple_median", float(statistics.median(v)), len(v), "last ripple reached, median"))
        rows.append((cl, "wade_ripple_best", float(max(v)), len(v), "last ripple reached, best"))
    q = """SELECT w.class, count(*), sum(r.sec), sum(r.deaths) FROM wades w JOIN ripples r ON r.wade = w.id
           WHERE w.class IS NOT NULL AND r.sec > 0 GROUP BY w.class"""
    for cl, n, sec, deaths in con.execute(q):
        rows.append((cl, "ripple_minutes", round(sec / 60.0 / n, 2), n, "minutes per timed ripple"))
        rows.append((cl, "deaths_per_10_ripples", round(10.0 * (deaths or 0) / n, 2), n, "deaths per 10 timed ripples"))
    q = "SELECT class, count(*), sum(sec), sum(xp), sum(gold), sum(kills) FROM visits WHERE class IS NOT NULL AND sec > 0 GROUP BY class"
    for cl, n, sec, xp, gold, kills in con.execute(q):
        h = sec / 3600.0
        tenths = int(round(h * 10))          # n of a rate = tenths of an hour bashed
        rows.append((cl, "bash_xp_per_hour", round((xp or 0) / h), tenths, "XP per hour bashing (tenths of an hour)"))
        rows.append((cl, "bash_gold_per_hour", round((gold or 0) / h), tenths, "gold per hour bashing (tenths of an hour)"))
        rows.append((cl, "bash_kills_per_hour", round((kills or 0) / h, 1), tenths, "kills per hour bashing (tenths of an hour)"))
    return rows


def store(con, rows, now=None):
    now = now or time.time()
    con.execute(SCHEMA)
    con.execute("DELETE FROM class_metrics")
    con.executemany("INSERT INTO class_metrics VALUES (?,?,?,?,?,?)", [r + (now,) for r in rows])
    con.commit()


def refresh(path):
    """Write class_metrics into the database at `path`; returns the rows. Called by tools/wade_report.py."""
    if not os.path.isfile(path):                 # never create a database: a missing one is a fault of the caller
        raise FileNotFoundError(path)
    con = sqlite3.connect(path)
    try:
        rows = compute(con)
        store(con, rows)
        return rows
    finally:
        con.close()


def _by(rows):
    t = {}
    for cl, m, v, n, _ in rows:
        t.setdefault(cl, {})[m] = (v, n)
    return t


def pick(rows, minutes, goal):
    """The best class for `minutes` and `goal`, with its expected result and why; None when no class has samples.
    depth: the ripples reachable in the time (minutes / minutes per ripple), capped by the class's median depth.
    xp, gold: the bashing rate times the time."""
    t = _by(rows)
    best = None
    for cl, m in t.items():
        if goal == "depth":
            if ("ripple_minutes" not in m or "wade_ripple_median" not in m or m["wade_ripple_median"][1] < MIN_N
                    or m["ripple_minutes"][1] < MIN_N):           # 10 wades AND 10 timed ripples
                continue
            per = m["ripple_minutes"][0]
            score = min(minutes / per, m["wade_ripple_median"][0]) if per > 0 else 0
            dead = m.get("deaths_per_10_ripples", (0, 0))[0]     # shown, not scored: the depth pick ignores the risk
            why = "%.1f min a ripple, median depth %g over %d wades, %g deaths per 10 ripples" % (
                per, m["wade_ripple_median"][0], m["wade_ripple_median"][1], dead)
        else:
            key = "bash_%s_per_hour" % goal
            if key not in m or m[key][1] < MIN_N:
                continue
            score = m[key][0] * minutes / 60.0
            why = "%d %s an hour over %.1f h bashed" % (m[key][0], goal.upper() if goal == "xp" else goal, m[key][1] / 10.0)
        if best is None or score > best[1]:
            best = (cl, score, why)
    return best


def table(rows):
    t = _by(rows)
    cols = [("wade_ripple_avg", "avg ripple"), ("wade_ripple_median", "median"), ("ripple_minutes", "min/ripple"),
            ("deaths_per_10_ripples", "deaths/10r"), ("bash_xp_per_hour", "XP/h"), ("bash_gold_per_hour", "gold/h")]
    out = ["%-14s %6s " % ("class", "wades") + " ".join("%11s" % c[1] for c in cols)]
    order = sorted(t, key=lambda c: -t[c].get("wade_ripple_avg", (0, 0))[0])
    for cl in order:
        m = t[cl]
        n = m.get("wade_ripple_avg", (None, 0))[1]
        cells = []
        for k, _ in cols:
            v = m.get(k)
            cells.append("%11s" % ("-" if v is None else ("%g" % v[0])))
        out.append("%-14s %6s " % (cl, n) + " ".join(cells))
    out.append("All numbers OURS (.wades/wades.db). A class needs %d wades, or %d h bashed, before it is picked." % (MIN_N, MIN_N // 10))
    return "\n".join(out)


def main(argv=None):
    import wade_db
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--db", default=os.path.join(wade_db.OUT, "wades.db"))
    ap.add_argument("--minutes", type=float)
    ap.add_argument("--goal", choices=GOALS)
    a = ap.parse_args(argv)
    if not os.path.exists(a.db):
        print("class_metrics: NOT RUN: no database at %s" % a.db)
        return 2
    rows = refresh(a.db)
    print(table(rows))
    if a.minutes:
        for g in ([a.goal] if a.goal else GOALS):
            b = pick(rows, a.minutes, g)
            if b is None:
                print("%s in %g min: no class has enough samples" % (g, a.minutes))
            else:
                unit = {"depth": "ripples", "xp": "XP", "gold": "gold"}[g]
                print("%s in %g min: %s, about %s %s (%s)" % (g, a.minutes, b[0], "%.0f" % b[1], unit, b[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
