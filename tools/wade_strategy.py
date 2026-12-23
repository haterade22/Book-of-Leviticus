"""The strategy analyst: once a week it picks ONE choice for the maintainer from the wade statistics, and says how sure it is.

Run by tools/wade_report.py `auto` (the Windows task "LEVI wade analysis"), right after the weekly outcome check of tools/wade_faults.py, so it
runs on the same day as `.wades/weekly/<date>.md`: the weekly page sets state.json `weekly_at`, and this runs once for each value of it
(state.json `strategy_for`). It writes `.wades/weekly/<date>_strategy.md` (a page beside the weekly one) and posts ONE RESULT to the mailbox
"PM Achaea", so that the PM gives the maintainer the choice with a recommendation and a prediction. It is ADVICE ONLY: it never changes the
client, the code or any setting. The design is in .claude/projects/mnemosyne/10-wade-log.md ("The strategy analyst").

THE CANDIDATES, each with its evidence strength, effect, sample, and whether the maintainer already acted on it:
    class       the class that goes deepest against the one of the last wade (wade_report.advice: "<A> goes deeper for you than <B>")
    boon-kind   a boon kind whose held boons go with more or fewer wade ends (wade_stats.kind_table, verdict and z)
    boon        a boon to think twice about or to take more often (wade_stats boon table, verdict, offered 20+)
    stones      wades with a mnemosyne stone cast against wades without, by depth (the echoes table; kb/mechanics/wade-stones.md). Stones
                are new (v4.7.670): until 10 wades each side exist it says INSUFFICIENT and is never picked.
    killer      the denizens that killed us (wade_stats.killers; 2+ deaths)
Evidence strength: strong (class ranges apart, |z| >= 3.5, 3+ deaths of one killer), some (the other verdicts), insufficient (never picked).
The effect is a relative change in depth or in wade ends, or a share of the deaths: not strictly comparable, so the strength decides first, then
the effect, then the sample.

THE PICK is the strongest candidate with the largest effect that is not acted on. State key `strategy_history`: {key: {status, at, note}}.
`advised`: this tool picked it; it is passed over for 28 days (the next-best is the choice of the next week), then it can come again.
`acted` and `declined` (the maintainer's or the PM's word: `wade_report.py strategy acted|declined <key> <note...>`): never again until
`strategy reopen <key>`. A candidate that was picked and that the PM did not answer is not "acted on": the tool never assumes it.

    python -B tools/wade_strategy.py run --dry --out <folder>    # the real database, a COPY of state.json, posts nothing, writes only into <folder>
"""
import argparse
import math
import os
import sqlite3
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wade_faults
from wade_death import plain, state_load, state_set, write_file

WEEK = 7 * 86400
PASS_OVER = 28 * 86400                 # a choice that was advised is not advised again for this long
MIN_CLASS = 8                          # as wade_report.MIN_CLASS
BOON_OFFERED = 20                      # as the "Take more often" / "Think twice" rules of wade_report.advice
STONE_MIN = 10                         # wades with and without a stone before the stone comparison says anything
STONE_Z = 3.5
RANK = {"strong": 2, "some": 1, "insufficient": 0}
STATUSES = ("acted", "declined", "reopen")


def log(out, text):
    try:
        with open(os.path.join(out, "auto.log"), "a", encoding="utf-8") as f:
            f.write("strategy: %s\n" % plain(text, 400))
    except OSError:
        pass


def date(t):
    return time.strftime("%Y-%m-%d", time.localtime(t))


def cand(key, kind, strength, effect, sample, head, numbers, change, waiting, how):
    return {"key": key, "kind": kind, "strength": strength, "effect": effect, "sample": sample, "head": head, "numbers": numbers,
            "change": change, "waiting": waiting, "how": how}


# --------------------------------------------------------------------------- the candidates
def week_wades(a, now, cls=None):
    return sum(1 for w in a["data"]["wades"] if w.get("source") == "log" and w.get("started") and now - WEEK <= w["started"] <= now
               and (cls is None or w.get("class") == cls))


def class_candidates(a, now):
    wades = [w for w in a["data"]["wades"] if w.get("class")]
    if not wades or not a["classes"]:
        return []
    cur = wades[-1]["class"]
    now_row = next((c for c in a["classes"] if c["class"] == cur), None)
    best = next((c for c in a["classes"] if c["n"] >= MIN_CLASS), None)
    if not (now_row and best and best["class"] != cur and best["fair"] - now_row["fair"] >= 3):
        return []
    sure = best["lo"] > now_row["hi"]
    gap = best["fair"] - now_row["fair"]
    per_week = week_wades(a, now, cur)
    return [cand(
        "class:%s>%s" % (best["class"], cur), "class", "strong" if sure else "some", gap / now_row["fair"], min(best["n"], now_row["n"]),
        "Play %s in the tower instead of %s" % (best["class"], cur),
        "%s reaches about ripple %d (%d wades, best %d, range %d-%d); %s about ripple %d (%d wades, best %d, range %d-%d). Both corrected for the trend over time. "
        "The gap is %.1f ripples, %.0f%% of %s's depth." % (best["class"], best["fair"], best["n"], best["best"], best["lo"], best["hi"], cur,
                                                           now_row["fair"], now_row["n"], now_row["best"], now_row["lo"], now_row["hi"], gap, 100 * gap / now_row["fair"], cur),
        "the two ranges overlap (today they %s); fewer than %d wades of either class; a gear or boon change that is specific to one class (the numbers are of past wades, not of "
        "today's build); the trend correction moving the gap under 3 ripples." % ("do not overlap" if sure else "DO overlap", MIN_CLASS),
        "%d wade%s as %s in the last 7 days: about %.0f ripples of depth not reached a week (INFERRED: the gap times the wades)." % (
            per_week, "" if per_week == 1 else "s", cur, per_week * gap),
        "advice rule: `class goes deeper` of tools/wade_report.py")]


def kind_candidates(a, now):
    out = []
    n_w = len(a["data"]["wades"])
    for k in a["boon_kinds"]:
        if not k["verdict"]:
            continue
        good = k["verdict"] == "good"
        eff = abs(k["rr"] - 1)
        recent = "" if not k["recent"] else " In the last 50 wades: %+d%%." % round(100 * (k["recent"] - 1))
        out.append(cand(
            "kind:%s:%s" % (k["kind"], k["verdict"]), "boon-kind", "strong" if abs(k["z"]) >= 3.5 else "some", eff, n_w,
            ("Prefer boons of the kind \"%s\" when the other options are close" if good else "Pick boons of the kind \"%s\" last when the other options are close") % k["kind"],
            "Each boon of this kind that you hold goes with %d%% %s wade ends at the same class and ripple (%d boons, %d wades, z = %.1f).%s A link, not a proof: "
            "each pick is also a pick that was not something else." % (round(100 * eff), "fewer" if good else "more", len(k["boons"]), n_w, k["z"], recent),
            "|z| falling under 2; the recent 50 wades pointing the other way; a season change that edits these boons (`mnem season`).",
            "one boon screen a ripple: each screen where the advisor and this link disagree is a pick that costs about %d%% of a wade end." % round(100 * eff),
            "boon kind table of tools/wade_stats.py"))
    return out


def boon_candidates(a, now):
    out = []
    for b in a["boons"]:
        if b["offered"] < BOON_OFFERED or not b["verdict"]:
            continue
        bad = b["verdict"] == "bad"
        if bad and b["taken"] / b["offered"] < 0.25:
            continue                               # rarely taken: nothing to change (as the advice rule)
        if not bad and b["taken"] / b["offered"] >= 0.35:
            continue                               # already taken often
        eff = abs(b["rr"] - 1)
        out.append(cand(
            "boon:%s:%s" % (b["boon"], "drop" if bad else "take"), "boon", "some", eff, b["offered"],
            ("Think twice before taking %s" if bad else "Take %s more often") % b["boon"],
            "At the same class and depth %d%% %s wades end while you hold %s (taken %d of %d offers, held in %d wades)." % (
                round(100 * eff), "more" if bad else "fewer", b["boon"], b["taken"], b["offered"], b["wades"]),
            "the verdict falling under the 90% sure line; more wades with the boon showing a smaller effect; a new season that edits the boon.",
            "each offer of %s costs about %d%% of a wade end (%d offers so far)." % (b["boon"], round(100 * eff), b["offered"]),
            "boon table of tools/wade_stats.py"))
    return out


def killer_candidates(a, now):
    dead = a["fights"]["recorded"]["deaths"]
    out = []
    for k in a["killers"]:
        if k["n"] < 2 or not dead:
            continue
        weeks = max(1.0, (now - min((w["started"] for w in a["data"]["wades"] if w.get("started")), default=now)) / WEEK)
        out.append(cand(
            "killer:%s" % k["killer"], "killer", "strong" if k["n"] >= 3 else "some", k["n"] / dead, dead,
            "Build an answer to %s" % k["killer"],
            "%d of %d recorded deaths, at ripple %s; the damage before it was mostly %s." % (
                k["n"], dead, ", ".join(str(r) for r in k["ripples"]), " and ".join(k["kinds"][:2]) or "not typed"),
            "a fix of its own (a death record that explains it and that was released); fewer than 3 deaths in the next 20; the deaths being one wade's repeats.",
            "about %.1f death%s a week from it at this rate (INFERRED: its deaths over the weeks of recorded wades)." % (k["n"] / weeks, "" if k["n"] / weeks == 1 else "s"),
            "killer table of tools/wade_stats.py"))
    return out


def welch(xs, ys):
    def mv(v):
        m = sum(v) / len(v)
        return m, sum((x - m) ** 2 for x in v) / (len(v) - 1)
    (ma, va), (mb, vb) = mv(xs), mv(ys)
    se = math.sqrt(va / len(xs) + vb / len(ys))
    return ma, mb, ((ma - mb) / se if se else 0.0)


def stone_candidates(db_path, a, now, out=None):
    """Wades of the log with a stone cast (an echo `stones: the <pool> stone is cast`) against wades without, by the last ripple."""
    try:
        con = sqlite3.connect("file:%s?mode=ro" % db_path.replace("\\", "/"), uri=True)
        try:
            rows = con.execute("select w.id, w.last_ripple, exists(select 1 from echoes e where e.wade = w.id and e.text like '%stones: the % stone is cast%') "
                               "from wades w where w.source = 'log' and coalesce(w.end_reason, '') != 'open' and w.last_ripple is not null").fetchall()
        finally:
            con.close()
    except sqlite3.Error as e:
        rows = []
        if out:
            log(out, "the stones comparison could not read %s: %s" % (db_path, plain(e, 200)))
    yes = [r[1] for r in rows if r[2]]
    no = [r[1] for r in rows if not r[2]]
    key = "stones:cast-vs-none"
    if len(yes) < STONE_MIN or len(no) < STONE_MIN:
        return [cand(key, "stones", "insufficient", 0.0, len(yes),
                     "Keep the wade stones on",
                     "%d finished wades with a stone cast, %d without: too few to compare their depth (%d are needed on each side)." % (len(yes), len(no), STONE_MIN),
                     "10 finished wades with a stone cast, and a z of 3.5 on the depth.",
                     "unknown until the comparison exists; a stone costs threads (kb/mechanics/wade-stones.md).", "echoes table, kb/mechanics/wade-stones.md")]
    my, mn, z = welch(yes, no)
    eff = (my - mn) / mn if mn else 0.0
    return [cand(key, "stones", "strong" if abs(z) >= STONE_Z else "some", abs(eff), len(yes),
                 "Keep the wade stones on" if eff >= 0 else "Turn the wade stones off",
                 "Wades with a stone cast end at ripple %.1f on average (%d wades), wades without at %.1f (%d wades): %+.0f%%, z = %.1f. Stones were used in the newer "
                 "wades only, so the comparison is also a comparison of newer against older clients." % (my, len(yes), mn, len(no), 100 * eff, z),
                 "a z under 2; the same comparison within the wades of one client version.", "each wade without a stone gives up the gap above, if it is real.",
                 "echoes table, kb/mechanics/wade-stones.md")]


def candidates(a, db_path, now, out=None):
    return (class_candidates(a, now) + kind_candidates(a, now) + boon_candidates(a, now) + stone_candidates(db_path, a, now, out) + killer_candidates(a, now))


# --------------------------------------------------------------------------- the pick
def history(state):
    h = state.get("strategy_history")
    return h if isinstance(h, dict) else {}


def acted_on(h, key, now):
    """'acted' | 'declined' | 'advised' (inside the pass-over time) | None."""
    row = h.get(key)
    if not isinstance(row, dict):
        return None
    st = row.get("status")
    if st in ("acted", "declined"):
        return st
    if st == "advised" and now - row.get("at", 0) < PASS_OVER:
        return "advised"
    return None


def pick(cands, h, now):
    """The strongest candidate with the largest effect that is not acted on, or None."""
    for c in cands:
        c["acted"] = acted_on(h, c["key"], now)
    open_ = [c for c in cands if c["strength"] != "insufficient" and not c["acted"]]
    open_.sort(key=lambda c: (-RANK[c["strength"]], -c["effect"], -c["sample"]))
    return open_[0] if open_ else None


def set_status(out, key, status, note=""):
    """`wade_report.py strategy acted|declined|reopen <key> <note>`; the caller holds the run Lock. Returns the new row or None."""
    if status not in STATUSES:
        raise ValueError("status must be one of %s" % ", ".join(STATUSES))
    if status != "reopen" and not note.strip():
        raise ValueError("%s needs a note: what was done, or why not" % status)
    h = dict(history(state_load(out)))
    if status == "reopen":
        h.pop(key, None)
        row = None
    else:
        h[key] = row = {"status": status, "at": time.time(), "note": note.strip()}
    state_set(out, strategy_history=h)
    log(out, "%s %s%s" % (key, status, ": " + note.strip() if note.strip() else ""))
    return row


# --------------------------------------------------------------------------- the page and the post
def render(now, week_date, chosen, cands):
    mark = {"acted": "acted on", "declined": "declined", "advised": "advised in the last 28 days", None: "open"}
    lines = ["# Decision of the week %s" % week_date, "",
             "ADVICE ONLY. This page changes nothing in the client, the code or any setting. The PM gives the choice to the maintainer with a recommendation and a prediction; "
             "the maintainer's word records it (`wade_report.py strategy acted|declined <key> <note>`). Written %s." % time.strftime("%Y-%m-%d %H:%M", time.localtime(now)), ""]
    if chosen is None:
        lines += ["## The choice", "", "No candidate has enough evidence this week, or each strong one was acted on or advised in the last 28 days. Nothing to decide.", ""]
    else:
        lines += ["## The choice: %s" % chosen["head"], "",
                  "- **Numbers:** %s" % chosen["numbers"],
                  "- **Confidence:** %s evidence (effect %.0f%%, sample %d). %s" % (
                      chosen["strength"], 100 * chosen["effect"], chosen["sample"],
                      "Ranges or z apart enough to rule out chance at the 90% line." if chosen["strength"] == "strong" else "A verdict at the 90% line or a small count: a link, not a proof."),
                  "- **What would change it:** %s" % chosen["change"],
                  "- **Cost of waiting:** %s" % chosen["waiting"],
                  "- **Key:** `%s` (source: %s)" % (chosen["key"], chosen["how"]), ""]
    lines += ["## All candidates", "", "| Key | Evidence | Effect | Sample | Acted on |", "|---|---|---|---|---|"]
    for c in sorted(cands, key=lambda c: (-RANK[c["strength"]], -c["effect"])):
        lines.append("| `%s` | %s | %.0f%% | %d | %s |" % (c["key"], c["strength"], 100 * c["effect"], c["sample"], mark.get(c.get("acted"), "open")))
    lines += ["", "Effect is a relative change in depth or in wade ends, or a share of the deaths: not strictly comparable between rows, so the strength decides first. "
              "A row marked `insufficient` is never picked.", ""]
    return "\n".join(lines)


def mail_text(chosen, week_date, path):
    return ("STRATEGY ADVICE of the week %s (advice only, nothing was changed): %s. Numbers: %s Confidence: %s evidence, effect %.0f%%, sample %d. "
            "What would change it: %s Cost of waiting: %s Key: %s. Please give the maintainer your recommendation and your prediction; "
            "record his word with: wade_report.py strategy acted|declined %s <note>. Evidence: %s"
            % (week_date, chosen["head"], plain(chosen["numbers"], 420), chosen["strength"], 100 * chosen["effect"], chosen["sample"],
               plain(chosen["change"], 260), plain(chosen["waiting"], 200), chosen["key"], chosen["key"], path.replace("\\", "/")))


def due(state):
    """Once for each weekly page: the weekly check sets weekly_at; this runs when strategy_for is not that value."""
    return bool(state.get("weekly_at")) and state.get("strategy_for") != state.get("weekly_at")


def run(out, db_path, a, now, poster=None, force=False):
    """One weekly run (or a forced one). Returns {"page": path, "key": chosen key or None, "posted": bool, "ran": bool}."""
    state = state_load(out)
    if not force and not due(state):
        return {"ran": False, "page": None, "key": None, "posted": False}
    h = history(state)
    cands = candidates(a, db_path, now, out)
    chosen = pick(cands, h, now)
    wk = state.get("weekly_at") or now
    wdate = date(wk)
    path = os.path.join(out, "weekly", "%s_strategy.md" % wdate)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    write_file(path, render(now, wdate, chosen, cands))
    posted = False
    # Written BEFORE the post: a refused write or a crash after the post must not make the next run post again.
    h = dict(h)
    if chosen is not None and poster is not None:
        h[chosen["key"]] = {"status": "advised", "at": now, "note": "picked for the week of %s" % wdate}
    last = {"key": chosen["key"] if chosen else None, "posted": False, "page": path}
    state_set(out, strategy_history=h, strategy_for=wk, strategy_at=now, strategy_last=last)
    if chosen is not None and poster is not None:
        ok, msg = poster(wade_faults.sanitize(mail_text(chosen, wdate, path)))
        posted = bool(ok)
        log(out, "%s: %s" % (chosen["key"], "posted to the PM" if ok else "NOT posted: " + plain(msg, 160)))
        last["posted"] = posted
        if not ok:
            h.pop(chosen["key"], None)                       # not advised: the next weekly page may pick it again (one retry a week)
        state_set(out, strategy_history=h, strategy_last=last)
    log(out, "week %s: %d candidates, choice %s%s" % (wdate, len(cands), chosen["key"] if chosen else "none", "" if poster is None else ("; posted" if posted else "; not posted")))
    return {"ran": True, "page": path, "key": chosen["key"] if chosen else None, "posted": posted}


def after_import(out, db_path, a, now):
    """From wade_report.run, after the weekly check. Never stops the report; a line in auto.log says what it did."""
    try:
        return run(out, db_path, a, now, poster=wade_faults.post)
    except Exception:
        import traceback
        log(out, "the strategy step broke: " + plain(traceback.format_exc()[-600:], 600))
        return None


def main(argv=None):
    import wade_db
    import wade_stats
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", choices=["run"])
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--out", help="the folder for the page, the state copy and auto.log (required)")
    ap.add_argument("--state", help="the state.json to copy (default: the real one)")
    ap.add_argument("--db", help="the wade database (default: the real one)")
    a = ap.parse_args(argv)
    if not a.dry:
        ap.error("run needs --dry: the real run is made by `wade_report.py auto`, under its lock")
    if not a.out:
        ap.error("--dry needs --out <folder>")
    os.makedirs(a.out, exist_ok=True)
    src = a.state or os.path.join(wade_db.OUT, "state.json")
    if os.path.exists(src):
        with open(src, encoding="utf-8") as f:
            write_file(os.path.join(a.out, "state.json"), f.read())
    db_path = a.db or os.path.join(wade_db.OUT, "wades.db")
    stats = wade_stats.analyse(db_path)
    r = run(a.out, db_path, stats, time.time(), poster=None, force=True)
    print(r["page"])
    with open(r["page"], encoding="utf-8") as f:
        print(f.read())
    return 0


if __name__ == "__main__":
    sys.exit(main())
