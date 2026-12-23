"""Check the AF calendar formula in kb/lore/README.md against kb/lore/dating-points.tsv.

The game calendar: 12 months of 25 days (300 days a year). The tool fits the real seconds of one
game day to the dated posts of group A (2026) by least squares, then checks
  1. the fit reproduces group A (rms under 0.6 game days),
  2. group B (events posts of 2002-2005, not fitted) lies within 20 real days: a posting delay,
     not a fault of the rate; a TSV with no group B row FAILS,
  3. every group A source names a post as <board>_<id> (announce_5852), never a path,
  4. the numbers that kb/lore/README.md states (seconds of a game day, days of an AF year, the
     epoch of 1000 AF) equal the fit: an edit of the README alone FAILS.

  python -B tools/kb_lore_dating.py --check      # CI step "lore-dating"
  python -B tools/kb_lore_dating.py --year 1000  # real time at which a year starts (UTC)
  python -B tools/kb_lore_dating.py --when 2026-12-15   # the AF date of a real day (UTC)
Writes nothing. Test: tools/test_kb_lore_dating.py.
"""
import argparse, datetime as dt, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
TSV = os.path.join(HERE, "..", "kb", "lore", "dating-points.tsv")
README = os.path.join(HERE, "..", "kb", "lore", "README.md")
MONTHS = ["Sarapin", "Daedalan", "Aeguary", "Miraman", "Scarlatan", "Ero",
          "Valnuary", "Lupar", "Phaestian", "Chronos", "Glacian", "Mayan"]
DPM = 25
SOURCE = re.compile(r"^(announce|changes|events|classleads)_\d+$")


def load(path=TSV):
    a, b = [], []
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("#") or not line.strip():
                continue
            g, src, t, y, mo, d = line.rstrip("\n").split("\t")
            idx = (int(y) * 12 + MONTHS.index(mo)) * DPM + int(d)
            (a if g == "A" else b).append((src, int(t), idx))
    return a, b


def fit(pts):
    n = len(pts)
    mx = sum(p[1] for p in pts) / n
    my = sum(p[2] for p in pts) / n
    slope = sum((p[1] - mx) * (p[2] - my) for p in pts) / sum((p[1] - mx) ** 2 for p in pts)
    return my - slope * mx, slope          # game-day index = a + slope * unix_time


def readme_claims(path=README):
    """(seconds of a game day, real days of an AF year, epoch of 1 Sarapin 1000 AF as unix time) as the README states them."""
    t = open(path, encoding="utf-8").read()
    sec = re.search(r"One game day is ([0-9.]+) real seconds", t)
    yr = re.search(r"one AF year is ([0-9.]+) real days", t)
    ep = re.search(r"AF year = 1000 \+ \(t - (\d{4}-\d\d-\d\d \d\d:\d\d) UTC\)", t)
    if not (sec and yr and ep):
        raise ValueError("kb/lore/README.md no longer states the formula in the expected words")
    epoch = dt.datetime.strptime(ep.group(1), "%Y-%m-%d %H:%M").replace(tzinfo=dt.timezone.utc).timestamp()
    return float(sec.group(1)), float(yr.group(1)), epoch


def problems(tsv=TSV, readme=README):
    """The list of faults; empty when the formula, the TSV and the README agree."""
    out = []
    a_pts, b_pts = load(tsv)
    if len(a_pts) < 10:
        return ["group A has %d rows, fewer than 10" % len(a_pts)]
    if not b_pts:
        out.append("the TSV has no group B row (the 2002-2005 check is gone)")
    for src, _t, _i in a_pts:
        if not SOURCE.match(src):
            out.append("group A source %r is not <board>_<id>" % src)
    a, s = fit(a_pts)
    sec = 1 / s
    res = [p[2] - (a + s * p[1]) for p in a_pts]
    rms = (sum(r * r for r in res) / len(res)) ** 0.5
    if rms >= 0.6:
        out.append("fit rms %.2f game days (limit 0.6)" % rms)
    for src, t, idx in b_pts:
        diff = (t - (idx - a) / s) / 86400
        if abs(diff) > 20:
            out.append("group B %s is %.1f real days from the formula (limit 20)" % (src, diff))
    r_sec, r_yr, r_epoch = readme_claims(readme)
    epoch = (1000 * 300 + 1 - a) / s
    if abs(r_sec - sec) > 0.06:
        out.append("README says %s s per game day, the fit gives %.1f" % (r_sec, sec))
    if abs(r_yr - 300 * sec / 86400) > 0.006:
        out.append("README says %s days per AF year, the fit gives %.2f" % (r_yr, 300 * sec / 86400))
    if abs(r_epoch - epoch) > 120:
        out.append("README epoch of 1000 AF is %.0f s from the fit" % (r_epoch - epoch))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--year", type=int)
    ap.add_argument("--when")
    args = ap.parse_args()
    a_pts, b_pts = load()
    a, s = fit(a_pts)
    sec = 1 / s
    res = [p[2] - (a + s * p[1]) for p in a_pts]
    rms = (sum(r * r for r in res) / len(res)) ** 0.5
    year_start = lambda y: (y * 300 + 1 - a) / s
    iso = lambda t: dt.datetime.fromtimestamp(t, dt.timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    print("points: %d fitted, %d checked" % (len(a_pts), len(b_pts)))
    print("one game day = %.1f real seconds; one AF year = %.2f real days" % (sec, 300 * sec / 86400))
    print("fit rms %.2f game days, worst %.2f" % (rms, max(abs(r) for r in res)))
    for y in (1000, 1021, 1022):
        print("1 Sarapin %d AF = %s" % (y, iso(year_start(y))))
    for src, t, idx in b_pts:
        print("check %s: posted %.1f real days from the formula" % (src, (t - (idx - a) / s) / 86400))
    if args.year:
        print("1 Sarapin %d AF = %s" % (args.year, iso(year_start(args.year))))
    if args.when:
        t = dt.datetime.strptime(args.when, "%Y-%m-%d").replace(tzinfo=dt.timezone.utc).timestamp()
        idx = int(a + s * t) - 1
        y, r = divmod(idx, 300)
        print("%s = %d of %s, %d AF" % (args.when, r % DPM + 1, MONTHS[r // DPM], y))
    if args.check:
        bad = problems()
        for b in bad:
            print("FAIL: " + b)
        print("lore-dating: %s" % ("OK" if not bad else "FAIL"))
        return 1 if bad else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
