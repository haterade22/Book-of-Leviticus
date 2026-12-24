"""The live-first gate of a class job: is what we hold about this class current, and what must the game be asked?

    python -B tools/class_fresh.py <class> [--since YYYY-MM-DD] [--out <news dir>] [--max-age DAYS] [--max-abadmin-age DAYS] [--today YYYY-MM-DD]

Rule (the maintainer, 2026-12-17): "We shouldve updated that graph with live data since you had the mcp ... You shouldve search for any
changes to the class you were working on, immediately fixes immediately and keep ongoing". Every class job starts here, before it reads
kb/classes/<class>.md for a decision. It prints four things:

  (a) the class's skills (the `## <Skill> (N abilities)` headings of kb/classes/<class>.md), each with the date of the newest ABADMIN record
      file we hold for it (`..._<id>@YYYY-MM-DD.txt` names a record the game CHANGED on that day; a record with no date was unchanged since the
      first capture), and the date of the newest full sweep (kb/classes/abadmin-sweeps.txt);
  (b) one `kbcapture ...` line, commands separated by ` | `: `ab <skill>` for each skill, the class's own list commands (CLASS_COMMANDS: only
      ones that a record of the class names), and `classlead show <n>` for each report of the class that is not archived. Run it in Mudlet,
      with the basher off; then `python tools/kb_capture_import.py`;
  (c) every Changes and Classleads news line since a date (--since; default: the newest capture of the class) that names a skill or an
      ability of the class, read from the news store that tools/news_watch.py keeps (--out; default <workspace>/.wades/news);
  (d) one verdict line: FRESH, or STALE with each reason.

STALE when: no capture date is known; the newest ABADMIN capture is older than --max-abadmin-age days (default 8: the nightly refresh,
misc_scripts/052, sweeps the ABADMIN records once a week and the PM session imports it; the maintainer, 2026-12-17); the news store is missing, empty
or has not had a good run within --max-age days (default 2); state.json says that posts are not read yet (`unread`); a news line since the capture names the class (a post of the day of the capture
counts as covered; a later day does not); the classlead list is older than --max-age days (the classleads are asked each night).
Missing evidence is never FRESH.

`--note-sweep YYYY-MM-DD "<note>"` appends a full sweep to kb/classes/abadmin-sweeps.txt (the PM session does it after it imports a nightly
sweep: an unchanged record leaves no dated file, so without this line a sweep that found nothing new would leave no trace).
Tests: tools/test_class_fresh.py.
"""
import argparse
import datetime
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import news_watch as nw  # noqa: E402

DEFAULT_NEWS = os.path.normpath(os.path.join(ROOT, "..", ".wades", "news"))
MAX_AGE = 2             # the news store and the classlead list
MAX_ABADMIN_AGE = 8     # the ABADMIN records: one sweep a week
SWEEPS = os.path.join("kb", "classes", "abadmin-sweeps.txt")
DATED = re.compile(r"@(\d{4}-\d\d-\d\d)\.txt$")
DATE = re.compile(r"^(\d{4}-\d\d-\d\d)\b")

# The class's own list commands that `AB <skill>` does not show: only a command that a record of the class names
# (Pariah: Enthrall names SWARMS, Epitaph names EPITAPH; kb/raw/abadmin/pestilence_enthrall_2878.txt, kb/classes/pariah.md). Add a class only with
# the record that names the command.
CLASS_COMMANDS = {"pariah": ["epitaph", "swarms"]}

# Names a player may give a class, and the page of kb/classes that holds it.
ALIASES = {"mage": "magi", "rw": "runewarden", "rw_2h": "runewarden", "shikudo": "monk", "tekura": "monk", "depths": "depthswalker",
           "blademaster": "blademaster", "bm": "blademaster", "dragonform": "dragon"}

# A class with no page of kb/classes (the wiki generator kb_wiki_skills.py has no Dragon page): its skills by their name in
# kb/classes/abadmin.json (46 Dragoncraft records, the sweep of 2026-12-16).
SKILLS_WITHOUT_PAGE = {"dragon": ["Dragoncraft"]}


def read_text(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


def load_json(path, default):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def page_name(cls):
    c = cls.strip().lower()
    return ALIASES.get(c, c)


def skills_of(cls, root=ROOT):
    """[skill] from the `## <Skill> (N abilities)` headings of the class page; [] when the page is missing."""
    text = read_text(os.path.join(root, "kb", "classes", page_name(cls) + ".md"))
    found = [m.group(1) for m in re.finditer(r"^## ([A-Za-z]+) \(\d+ abilities\)", text, re.M)]
    return found or list(SKILLS_WITHOUT_PAGE.get(page_name(cls), []))


def ability_names(skill, root=ROOT):
    abil = load_json(os.path.join(root, "kb", "classes", "abilities.json"), {})
    return [(a.get("skill") or "").strip() for a in (abil.get(skill) or {}).get("abilities", [])]


def record_dates(skill, root=ROOT):
    """(number of records, newest dated record file or None) of one skill, from the record files in force (kb/classes/abadmin.json)."""
    rows = load_json(os.path.join(root, "kb", "classes", "abadmin.json"), {}).get("abilities", [])
    mine = [r for r in rows if str(r.get("skill", "")).lower() == skill.lower()]
    dates = [m.group(1) for m in (DATED.search(str(r.get("file", ""))) for r in mine) if m]
    return len(mine), (max(dates) if dates else None)


def sweep_dates(root=ROOT):
    """The dates of the full ABADMIN sweeps in kb/classes/abadmin-sweeps.txt (one `YYYY-MM-DD note` per line)."""
    out = []
    for ln in read_text(os.path.join(root, SWEEPS)).splitlines():
        m = DATE.match(ln.strip())
        if m:
            out.append(m.group(1))
    return sorted(out)


def capture_date(skills, root=ROOT):
    """The newest capture of the class: the newest full sweep or the newest dated record of one of its skills. None when neither exists."""
    cands = list(sweep_dates(root))
    for sk in skills:
        d = record_dates(sk, root)[1]
        if d:
            cands.append(d)
    return max(cands) if cands else None


def open_reports(skills, reports):
    """The reports of the class's skills that are not archived: they can still change."""
    mine = {s.lower() for s in skills}
    return sorted((r for r in reports if str(r.get("skill", "")).lower() in mine and not r.get("archived")), key=lambda r: r["id"])


def kbcapture_line(skills, cls, reports):
    cmds = ["ab " + s.lower() for s in skills]
    cmds += CLASS_COMMANDS.get(page_name(cls), [])
    cmds += ["classlead show %d" % r["id"] for r in reports]
    return "kbcapture " + " | ".join(cmds) if cmds else ""


def terms_of(skills, root=ROOT):
    """[(term, regex)]: each skill, and each ability name of 4 or more letters (a one-word name matches in capitals, as the game writes a command)."""
    terms = {}
    for sk in skills:
        terms.setdefault(sk, re.compile(r"\b%s\b" % re.escape(sk)))
        for name in ability_names(sk, root):
            if len(name) < 4 or name in terms:
                continue
            terms[name] = re.compile((r"(?i)\b%s\b" if " " in name else r"\b%s\b") % re.escape(name if " " in name else name.upper()))
    return sorted(terms.items())


def day_of(epoch):
    return datetime.datetime.fromtimestamp(float(epoch), datetime.timezone.utc).strftime("%Y-%m-%d")


def news_lines(skills, since, out, root=ROOT):
    """[(section, id, day, n, heading, text, [terms])]: change lines that name the class, from posts dated after `since` (a day string; None = all)."""
    terms = terms_of(skills, root)
    res = []
    for sec in nw.LINE_BOARDS:
        for pid in sorted(nw.held(out, sec)):
            p = nw.read_post(out, sec, pid)
            if not p:
                continue
            day = day_of(p.get("date") or 0)
            if since and day <= since:
                continue
            for n, heading, text in nw.items_of(p):
                hit = [t for t, rx in terms if rx.search(heading) or rx.search(text)]
                if hit:
                    res.append((sec, pid, day, n, heading, text, hit))
    return res


def news_ok_at(out):
    """The epoch of the last good run of the news watcher, or None."""
    st = load_json(os.path.join(out, "state.json"), {})
    v = st.get("ok_at") if isinstance(st, dict) else None
    return float(v) if isinstance(v, (int, float)) else None


def news_unread(out):
    """What the news watcher has not read yet ("15 posts of changes not read yet"), or ""."""
    return nw.unread_text(load_json(os.path.join(out, "state.json"), {}))


def days_between(a, b):
    return (datetime.date.fromisoformat(b) - datetime.date.fromisoformat(a)).days


def verdict(cap, today, max_age, news_day, n_news, list_day, news_present, max_abadmin=MAX_ABADMIN_AGE, unread=""):
    """(True, 'FRESH ...') or (False, 'STALE: reasons')."""
    why = []
    if cap is None:
        why.append("no capture date is known for this class (no sweep, no dated record)")
    elif days_between(cap, today) > max_abadmin:
        why.append("the newest ABADMIN capture is %s, %d days old (limit %d)" % (cap, days_between(cap, today), max_abadmin))
    if not news_present:
        why.append("the news store is missing or empty: Changes and Classleads were not read")
    elif news_day is None:
        why.append("the news watcher has no good run on record")
    elif days_between(news_day, today) > max_age:
        why.append("the news store was last updated %s (%d days ago, limit %d)" % (news_day, days_between(news_day, today), max_age))
    if unread:
        why.append("the news store is behind: %s (run tools/news_watch.py update again)" % unread)
    if n_news:
        why.append("%d news line(s) name the class since %s: capture again and give each a verdict" % (n_news, cap or "the start"))
    if list_day is None:
        why.append("no classlead list capture is held")
    elif days_between(list_day, today) > max_age:
        why.append("the classlead list was captured %s (%d days ago, limit %d)" % (list_day, days_between(list_day, today), max_age))
    if why:
        return False, "STALE: " + "; ".join(why)
    return True, "FRESH: capture %s, news read %s, no news line since, classleads %s" % (cap, news_day, list_day)


def note_sweep(day, note, root=ROOT, today=None):
    """Append `YYYY-MM-DD  note` to the sweep file. Returns (path, written). A date that is not a real calendar day, or that is after today, is
    refused (ValueError); a line that is already there is not written twice (written is False)."""
    try:
        d = datetime.date.fromisoformat(day)
    except (TypeError, ValueError):
        raise ValueError("the sweep date must be a real day, YYYY-MM-DD: %r" % (day,))
    if day != d.isoformat():
        raise ValueError("the sweep date must be YYYY-MM-DD: %r" % (day,))
    if d > datetime.date.fromisoformat(today or datetime.date.today().isoformat()):
        raise ValueError("the sweep date %s is in the future" % day)
    path = os.path.join(root, SWEEPS)
    line = "%s  %s" % (day, note.strip() or "full sweep")
    if line in [ln.rstrip() for ln in read_text(path).splitlines()]:
        return path, False
    with open(path, "a", encoding="utf-8", newline="\n") as f:
        f.write(line + "\n")
    return path, True


def report(cls, since, out, max_age, today, root=ROOT, reports=None, list_stamp=None, max_abadmin=MAX_ABADMIN_AGE):
    skills = skills_of(cls, root)
    if not skills:
        return None, ["no class page kb/classes/%s.md (or it has no skill heading)" % page_name(cls)]
    lines = []
    sweeps = sweep_dates(root)
    lines.append("== %s: skills, and the newest ABADMIN record we hold ==" % page_name(cls))
    for sk in skills:
        n, d = record_dates(sk, root)
        lines.append("  %-14s %3d records; newest dated record file %s" % (sk, n, d or "none (unchanged since the first capture)"))
    lines.append("  newest full sweep: %s" % (sweeps[-1] if sweeps else "none on record"))
    cap = capture_date(skills, root)
    lines.append("  newest capture of the class: %s" % (cap or "UNKNOWN"))
    reps = open_reports(skills, reports or [])
    lines.append("== the game, asked again (run in Mudlet with the basher off, then tools/kb_capture_import.py) ==")
    lines.append(kbcapture_line(skills, cls, reps))
    lines.append("  (%d open classlead report(s) of the class: %s)" % (len(reps), ", ".join("#%d" % r["id"] for r in reps) or "none"))
    since_day = since or cap
    nl = news_lines(skills, since_day, out, root) if os.path.isdir(out) else []
    lines.append("== news lines naming the class since %s ==" % (since_day or "the start"))
    for sec, pid, day, n, heading, text, hit in nl:
        lines.append("  %s %d (%s) line %d%s: %s  [%s]" % (sec, pid, day, n, " [" + heading + "]" if heading else "", nw.oneline(text, 220), ", ".join(hit)))
    if not nl:
        lines.append("  none")
    ok_at = news_ok_at(out) if os.path.isdir(out) else None
    news_day = day_of(ok_at) if ok_at else None
    present = os.path.isdir(out) and any(nw.held(out, s) for s in nw.LINE_BOARDS)
    list_day = list_stamp[:10] if list_stamp else None
    good, v = verdict(cap, today, max_age, news_day, len(news_lines(skills, cap, out, root)) if present else 0, list_day, present, max_abadmin, news_unread(out))
    lines.append("== verdict ==")
    lines.append(v)
    return good, lines


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("cls", nargs="?", help="a class page of kb/classes (pariah, serpent, magi, ...)")
    ap.add_argument("--since", help="news lines after this day (default: the newest capture of the class)")
    ap.add_argument("--out", default=DEFAULT_NEWS, help="the news store of tools/news_watch.py")
    ap.add_argument("--max-age", type=int, default=MAX_AGE, help="days: the news store and the classlead list")
    ap.add_argument("--max-abadmin-age", type=int, default=MAX_ABADMIN_AGE, help="days: the ABADMIN records")
    ap.add_argument("--today", default=datetime.date.today().isoformat())
    ap.add_argument("--note-sweep", nargs=2, metavar=("DATE", "NOTE"))
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if args.note_sweep:
        try:
            path, written = note_sweep(args.note_sweep[0], args.note_sweep[1], today=args.today)
        except ValueError as e:
            print("refused: %s" % e)
            return 2
        print(("appended to " if written else "already there, nothing written: ") + path)
        return 0
    if not args.cls:
        ap.print_help()
        return 2
    import kb_classleads as kc
    data = kc.load_all()
    good, lines = report(args.cls, args.since, args.out, args.max_age, args.today, reports=list(data["reports"].values()),
                         list_stamp=data["list"][0] if data.get("list") else None, max_abadmin=args.max_abadmin_age)
    print("\n".join(lines))
    return 0 if good else 1


if __name__ == "__main__":
    sys.exit(main())
