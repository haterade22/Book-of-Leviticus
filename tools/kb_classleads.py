#!/usr/bin/env python3
"""The classlead database: every classlead report, each change of it, and what it means for our systems.

A classlead is a player's request to change a skill, with the developers' decision. The problem text tells how a
class works today (a PLAYER's claim, often written to get a change). The decision text tells what the developers
intend (the strongest source there is about the future of a skill). The game answers `CLASSLEAD SHOW <n>`.

The text files in git are the source. The database is made from them, so a lost database loses nothing:

  kb/raw/classleads/reports/<n>.txt         the game's answer, verbatim. Line 1 is ours: the command and when we
                                            FIRST saw this text. A re-capture of the same text changes nothing.
  kb/raw/classleads/old/<n>_<stamp>.txt     the text that a newer capture replaced: the history of a report
  kb/raw/classleads/list.txt                CLASSLEAD LIST (reports per skill) and the time of the last capture
  kb/raw/classleads/discord/<date>_*.txt    pastes of the Discord channel (Bot'met), verbatim. They keep verdicts
                                            that the game later overwrites (#300 was approved, then rejected)
  kb/raw/announcements/classleads_*.txt     the change posts: "(207): ..." says that report 207 is live
  kb/classleads/findings.json               OUR analysis: `findings` (what a report means for our code, with an
                                            action and a state), `class_notes` (what helps a person who plays or
                                            fights the class), `doctrine` (how the developers think, with quotes)
                                            and `verdicts` (one row per report: what it changes, the stage when we
                                            judged it, code-wrong / code-right / no-code / plan / watch, and for a
                                            coming report the change that is ready for the day it goes live)

  <repo>/../.classleads/classleads.db       the SQLite database. It is beside the worktrees and outside git, so
                                            every session reads the same one (environment: LEVI_CLASSLEADS_DIR)
  <repo>/../.classleads/drafts/<n>.txt      reports with the status Unsubmitted: other players' drafts. HELP
                                            CLASSLEADS opens a report to everybody only after SUBMIT, and this
                                            repository is public, so a draft never goes into git.

Generated pages: kb/classleads/register.md, findings.md, class-notes.md, go-live.md and round-2026-12.md (CI: --check).

    python tools/kb_classleads.py build                 text files -> database + pages
    python tools/kb_classleads.py --check               exit 1 when a page is old or a finding is not valid
    python tools/kb_classleads.py find "focus lock" [--class Serpent] [--stage coming]
    python tools/kb_classleads.py show 51               the report, its history, its verdicts, our findings
    python tools/kb_classleads.py sql "SELECT ..."      any read-only query (tables: `sql .schema`)
    python tools/kb_classleads.py discord <file>        file a saved Discord paste, then say which ids to ask again
    python tools/kb_classleads.py refresh [<n> ...]     print the `kbcapture` line that asks the game again
    python tools/kb_classleads.py golive                the reports that went live and whose planned change is not shipped

To file a capture: python tools/kb_capture_import.py (it calls `route` and `file_route` here).
"""
import argparse
import contextlib
import glob
import json
import os
import re
import shutil
import sqlite3
import sys
import time
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "kb", "raw", "classleads")
POSTS = os.path.join(ROOT, "kb", "raw", "announcements")
OUT = os.path.join(ROOT, "kb", "classleads")
FINDINGS = os.path.join(OUT, "findings.json")
ENV = "LEVI_CLASSLEADS_DIR"
LOCAL = os.environ.get(ENV) or os.path.join(os.path.dirname(ROOT), ".classleads")

CMD = re.compile(r"^classlead show (\d+)$")
HEAD = re.compile(r"^Report #(\d+)\s*$")
RULE = re.compile(r"^-{70,}\s*$")
NONE = "That is not the numeric ID of a valid classlead report."
STAMP = re.compile(r"^# classlead (?:show \d+|list)  \((\S+)\)$")
SECTION = re.compile(r"^(Problem|Solution #([123])|Decision):\s*$")

# What a status means for us. "Finalised" = live in the game: each of the 27 reports that the change posts of
# 2026-10-23 name has it. "Approved" = the change is not in the game yet.
STAGES = {
    "Finalised": "live",
    "Approved": "coming",
    "Approved in Principle": "maybe",
    "Rejected": "rejected",
    "Archived": "closed",
    "Submitted": "waiting",
    "Unsubmitted": "draft",
}
STAGE_TEXT = {
    "coming": "approved, not in the game yet",
    "maybe": "approved in principle: the developers agree with the problem, the change is not decided",
    "waiting": "submitted, no decision",
    "live": "finalised: the change is in the game",
    "rejected": "rejected: the skill stays as it is, and the decision often says why",
    "closed": "archived with no change of its own (often answered by another report)",
    "draft": "not submitted (local only)",
}
# Skills that tools/kb_wiki_skills.py does not list under a class.
EXTRA_CLASSES = {
    "Dragoncraft": ["Dragon"],
    "Duress": ["Air Lord"],
    "Pervasion": ["Water Lord"],
    "Ignition": ["Fire Lord"],
    "Sculpting": ["Earth Lord"],
}
KINDS = ("offense", "defence", "curing", "tracking", "pve", "mechanic", "future", "doctrine")
BASES = ("dev", "player", "both")
VERDICTS = ("gap", "agrees", "conflict", "unknown")
VALUES = ("high", "medium", "low")
STATES = ("open", "done", "dropped")
# One row of `verdicts` per report (the maintainer, 2026-12-15 and 2026-12-17). code-wrong: the report is live and our code
# does the wrong thing. code-right: our code already fits it. no-code: nothing of ours reads or sends it (name the grep).
# plan: it is coming and touches our code: the change that is ready for the day it goes live. watch: not decided yet.
VERDICT_WORDS = ("code-wrong", "code-right", "no-code", "plan", "watch")
ROUND = "2026-12"                            # the verdicts of the re-capture of 2026-12-17; "backlog" = older coming or maybe reports
PENDING = ("coming", "maybe", "waiting")     # stages from which a report can go live
# The classes the maintainer plays, in his order. The summary page of a round lists them first.
PLAYED = ("Pariah", "Bard", "Magi", "Apostate", "Serpent", "Shaman", "Runewarden", "Blademaster", "Monk", "Psion",
          "Depthswalker", "Dragon", "Alchemist")


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def skill_classes():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import kb_wiki_skills
    out = {k: list(v) for k, v in EXTRA_CLASSES.items()}
    for cls, skills in kb_wiki_skills.CLASSES.items():
        for s in skills:
            out.setdefault(s, []).append(cls)
    return out


# ---------------------------------------------------------------------------------------------- the report text

def parse_report(body):
    """A CLASSLEAD SHOW answer -> dict. Text is kept as the game sent it; only empty edge lines go."""
    lines = body.splitlines()
    m = HEAD.match(lines[0]) if lines else None
    if not m:
        raise ValueError(f"not a classlead report: {lines[:1]}")
    r = {"id": int(m.group(1)), "submitted_by": "", "status": "", "archived": False, "original": "",
         "priority": None, "skill": "", "ability": "", "problem": "", "solution1": "", "solution2": "",
         "solution3": "", "decision": ""}
    key, buf = None, {}
    for line in lines[1:]:
        s = SECTION.match(line)
        if s:
            key = f"solution{s.group(2)}" if s.group(2) else s.group(1).lower()
            buf[key] = []
        elif RULE.match(line):
            continue
        elif key:
            buf[key].append(line)
        elif line.startswith("Submitted by:"):
            who, _, rest = line[len("Submitted by:"):].partition("Status")
            r["submitted_by"] = who.strip()
            parts = [p.strip() for p in re.split(r"\s{2,}", rest.lstrip(" :").strip()) if p.strip()]
            r["status"] = parts[0] if parts else ""
            for p in parts:
                if p == "Archived":
                    r["archived"] = True
                elif p.startswith("Original status:"):
                    r["original"] = p.split(":", 1)[1].strip()
                elif p.startswith("Priority"):
                    r["priority"] = int(p.split(":", 1)[1])
        elif line.startswith("Skill"):
            a = re.match(r"^Skill\s*:\s*(.*?)\s*Ability\s*:\s*(.*)$", line)
            if a:
                r["skill"], r["ability"] = a.group(1).strip(), a.group(2).strip()
    for k, v in buf.items():
        r[k] = "\n".join(v).strip()
    r["stage"] = STAGES.get(r["status"], "unknown")
    return r


def split_file(text):
    """A filed report -> (stamp, body)."""
    first, _, body = text.partition("\n")
    m = STAMP.match(first)
    if not m:
        raise ValueError(f"no capture stamp in the first line: {first[:80]}")
    return m.group(1), body.rstrip("\n")


def records(blocks):
    """{id: (stamp, body)} from `classlead show` blocks. Keyed by the id in the report's own first line, because
    a late answer lands in the next block. A report ends at its last rule of dashes: what follows is not ours."""
    out = {}
    for b in blocks:
        if not CMD.match(b["cmd"]):
            continue
        rec, starts = None, []
        for line in b["lines"]:
            m = HEAD.match(line)
            if m:
                rec = [line]
                starts.append((int(m.group(1)), rec))
            elif rec is not None:
                rec.append(line)
        for rid, rec in starts:
            while len(rec) > 1 and not RULE.match(rec[-1]):
                rec.pop()
            if len(rec) > 1:  # a report that was cut before its first rule is no answer
                out[rid] = (b["stamp"], "\n".join(rec))
    return out


def load_dir(folder):
    out = {}
    for p in glob.glob(os.path.join(folder, "*.txt")):
        stamp, body = split_file(read(p))
        out[int(re.match(r"(\d+)", os.path.basename(p)).group(1))] = (stamp, body)
    return out


def route(blocks, have):
    """Capture blocks + {id: (stamp, body)} already filed -> what to write.

    Returns {reports: {id: text}, old: {name: text}, drafts: {id: text}, list: text or None, free: [id],
    unanswered: [cmd], new: [id], changed: [id]}."""
    recs = records(blocks)
    r = {"reports": {}, "old": {}, "drafts": {}, "list": None, "free": [], "unanswered": [], "new": [], "changed": []}
    for rid in sorted(recs):
        stamp, body = recs[rid]
        text = f"# classlead show {rid}  ({stamp})\n{body}\n"
        if parse_report(body)["stage"] == "draft":
            r["drafts"][rid] = text
            continue
        if rid not in have:
            r["new"].append(rid)
        elif have[rid][1] == body:
            continue
        else:
            o_stamp, o_body = have[rid]
            r["old"][f"{rid}_{re.sub('[^0-9TZ]', '', o_stamp)}.txt"] = f"# classlead show {rid}  ({o_stamp})\n{o_body}\n"
            r["changed"].append(rid)
        r["reports"][rid] = text
    for b in blocks:
        m = CMD.match(b["cmd"])
        if b["cmd"] == "classlead list" and any(RULE.match(x) for x in b["lines"]):
            r["list"] = f"# classlead list  ({b['stamp']})\n" + "\n".join(b["lines"]) + "\n"
        elif m and int(m.group(1)) not in recs:
            if any(x.strip() == NONE for x in b["lines"]):
                r["free"].append(int(m.group(1)))
            else:
                r["unanswered"].append(b["cmd"])
    return r


def is_classlead(cmd):
    return cmd == "classlead list" or bool(CMD.match(cmd))


def file_route(blocks, dry=False):
    """Write what `route` found, rebuild, and return the lines to print. Called by kb_capture_import.py."""
    r = route(blocks, load_dir(os.path.join(RAW, "reports")))
    if not dry:
        for name, text in r["old"].items():
            write(os.path.join(RAW, "old", name), text)
        for rid, text in r["reports"].items():
            write(os.path.join(RAW, "reports", f"{rid}.txt"), text)
        for rid, text in r["drafts"].items():
            write(os.path.join(LOCAL, "drafts", f"{rid}.txt"), text)
        if r["list"]:
            write(os.path.join(RAW, "list.txt"), r["list"])
    out = [f"  CLASSLEAD SHOW: {len(r['new'])} new, {len(r['changed'])} changed -> kb/raw/classleads/reports/; "
           f"{len(r['drafts'])} draft(s) -> {os.path.join(LOCAL, 'drafts')} (not in git); {len(r['free'])} id(s) free"]
    if r["changed"]:
        out.append("  changed since the last capture: " + ", ".join(f"#{i}" for i in r["changed"]))
    if r["unanswered"]:
        out.append("  no answer, ask again: kbcapture " + " | ".join(r["unanswered"]))
    return out


# ----------------------------------------------------------------------------------- Discord, posts and findings

D_TIME = re.compile(r"^\[(\d{1,2}:\d\d [AP]M)\]")
D_STATUS = re.compile(r"Bot'met: Classlead #(\d+) (.*) status changed to (.+?)\.\s*$")
D_DECISION = re.compile(r"Bot'met: \(Classleads\): The decision for classlead #(\d+) \(.*\) is:\s*$")


def parse_discord(text):
    """A paste -> [{id, clock, kind, value}] in the order of the paste. Discord's copy has no day, only a time."""
    out, clock, cur = [], "", None
    for line in text.splitlines():
        t = D_TIME.match(line)
        if t:
            clock, cur = t.group(1), None
            continue
        s, d = D_STATUS.search(line), D_DECISION.search(line)
        if s:
            out.append({"id": int(s.group(1)), "clock": clock, "kind": "status", "value": s.group(3)})
            cur = None
        elif d:
            cur = {"id": int(d.group(1)), "clock": clock, "kind": "decision", "value": ""}
            out.append(cur)
        elif cur is not None and line.strip():
            cur["value"] = (cur["value"] + "\n" + line.strip()).strip()
    return out


def load_discord(folder=None):
    """Every paste in date order. A later paste can overlap an earlier one: a row that an earlier FILE already has
    is dropped; the same row twice in one file is real (the developers retracted #181 and set it again)."""
    rows, seen = [], set()
    for p in sorted(glob.glob(os.path.join(folder or os.path.join(RAW, "discord"), "*.txt"))):
        name, fresh = os.path.basename(p), []
        for r in parse_discord(read(p)):
            if (r["id"], r["clock"], r["kind"], r["value"]) not in seen:
                fresh.append(dict(r, source=name))
        seen |= {(r["id"], r["clock"], r["kind"], r["value"]) for r in fresh}
        rows += fresh
    return rows


def load_posts(folder=POSTS):
    """[{id, source, line, text, date}]: each "(207): ..." line of the change posts. The date is the one in the file name."""
    out = []
    for p in sorted(glob.glob(os.path.join(folder, "classleads_*.txt"))):
        for n, line in enumerate(read(p).splitlines(), 1):
            m = re.match(r"^\s*(?:[*-]\s*)?\((\d+)\):\s*(.+)$", line)
            if m:
                d = re.search(r"(\d{4}-\d\d-\d\d)", os.path.basename(p))
                out.append({"id": int(m.group(1)), "source": os.path.basename(p), "line": n, "text": m.group(2).strip(),
                            "date": d.group(1) if d else ""})
    return out


def load_analysis(path=FINDINGS):
    data = json.loads(read(path)) if os.path.exists(path) else {}
    return {k: data.get(k, []) for k in ("findings", "class_notes", "doctrine", "verdicts")}


def flat(s):
    """Text with one space between words, to compare a quote with a report."""
    return " ".join((s or "").split())


def analysis_errors(a, reports, root=ROOT):
    """finding_errors, and the faults of the notes and the doctrine. A doctrine quote must be in that report's
    decision, word for word: a principle that rests on a paraphrase is ours, not the developers'."""
    ids = set(reports)
    bad = finding_errors(a["findings"], ids, root)
    bad += verdict_errors(a.get("verdicts", []), reports, root)
    known = {c for cs in skill_classes().values() for c in cs} | {"General"}
    for n in a["class_notes"]:
        if n.get("class") not in known:
            bad.append(f"class note: class '{n.get('class')}' is not known")
        if not n.get("class") or not n.get("note") or n.get("basis") not in BASES or not n.get("reports"):
            bad.append(f"class note needs class, note, basis and reports: {cell(n.get('note'), 60)}")
        bad += [f"class note of {n.get('class')}: report #{i} is not filed" for i in n.get("reports", []) if i not in ids]
    for d in a["doctrine"]:
        name = cell(d.get("principle"), 60)
        if len({q.get("id") for q in d.get("quotes", [])}) < 2:
            bad.append(f"doctrine '{name}': it needs quotes from two reports")
        for q in d.get("quotes", []):
            r = reports.get(q.get("id"))
            if r is None or not q.get("quote") or flat(q["quote"]) not in flat(r["decision"]):
                bad.append(f"doctrine '{name}': the quote is not in the decision of #{q.get('id')}")
    return bad


def finding_errors(findings, ids, root=ROOT):
    """Every fault of findings.json. A finding must name real reports, allowed words and files that exist."""
    bad, keys = [], set()
    known = {c for cs in skill_classes().values() for c in cs}
    for f in findings:
        k = f.get("key", "?")
        if k in keys:
            bad.append(f"{k}: the key is used twice")
        keys.add(k)
        for field in ("key", "title", "claim", "action"):
            if not f.get(field):
                bad.append(f"{k}: '{field}' is empty")
        for field, allowed in (("kind", KINDS), ("basis", BASES), ("verdict", VERDICTS), ("value", VALUES),
                               ("state", STATES)):
            if f.get(field) not in allowed:
                bad.append(f"{k}: {field} '{f.get(field)}' is not one of {', '.join(allowed)}")
        if not f.get("reports"):
            bad.append(f"{k}: no report number")
        bad += [f"{k}: report #{i} is not filed" for i in f.get("reports", []) if i not in ids]
        bad += [f"{k}: class '{c}' is not known" for c in f.get("classes", []) if c not in known]
        for c in f.get("code", []) if f.get("state") == "open" else []:  # a file can move after the work is done
            path = re.sub(r":[\d,\- ]+$", "", c)
            if not os.path.exists(os.path.join(root, path)):
                bad.append(f"{k}: {path} does not exist")
        if f.get("state") == "done" and not f.get("done_in"):
            bad.append(f"{k}: state done needs 'done_in' (the version or commit)")
    return bad


def verdict_errors(verdicts, reports, root=ROOT):
    """Every fault of the `verdicts` rows. A verdict names a filed report once, a word of VERDICT_WORDS and the stage the report had
    when we judged it. Evidence is required: a no-code or code-right row names its grep or its file:line; a plan row names the
    file:line it will change and the change; a row that is not done must point at files that exist."""
    bad, seen = [], set()
    for x in verdicts:
        i = x.get("id")
        k = f"verdict #{i}"
        if i in seen:
            bad.append(f"{k}: used twice")
        seen.add(i)
        if i not in reports:
            bad.append(f"{k}: the report is not filed")
        if x.get("verdict") not in VERDICT_WORDS:
            bad.append(f"{k}: verdict '{x.get('verdict')}' is not one of {', '.join(VERDICT_WORDS)}")
        if x.get("stage") not in STAGE_TEXT or x.get("stage") == "draft":
            bad.append(f"{k}: stage '{x.get('stage')}' is not a stage of a filed report")
        if not x.get("what"):
            bad.append(f"{k}: 'what' is empty")
        if x.get("round") not in (ROUND, "backlog"):
            bad.append(f"{k}: round '{x.get('round')}' is not '{ROUND}' or 'backlog'")
        if not re.match(r"^\d{4}-\d\d-\d\d$", str(x.get("judged", ""))):
            bad.append(f"{k}: 'judged' must be the day we judged it, YYYY-MM-DD")
        w = x.get("verdict")
        if w in ("no-code", "code-right", "code-wrong") and not (x.get("grep") or x.get("refs")):
            bad.append(f"{k}: {w} needs the grep that was run, or a file:line")
        if w in ("plan", "code-wrong") and not (x.get("refs") and x.get("planned")):
            bad.append(f"{k}: {w} needs refs (file:line) and 'planned' (the change)")
        if w == "plan" and x.get("stage") not in ("coming", "maybe"):
            bad.append(f"{k}: a plan is for a coming or maybe report, not '{x.get('stage')}'")
        if w == "code-wrong" and x.get("stage") != "live":
            bad.append(f"{k}: code-wrong is for a live report")
        if x.get("done_in") is not None and not str(x.get("done_in")).strip():
            bad.append(f"{k}: done_in is empty")
        for c in x.get("refs", []) if not x.get("done_in") else []:
            path = re.sub(r":[\d,\- ]+$", "", c)
            if not os.path.exists(os.path.join(root, path)):
                bad.append(f"{k}: {path} does not exist")
    return bad


def verdict_map(data):
    return {x["id"]: x for x in data.get("verdicts", [])}


def went_live(data, named=None):
    """[{id, skill, ability, how, verdict, planned}]: the reports that were pending when we judged them (coming, maybe, waiting), are
    live now, and have no `done_in` yet. Two sources say that a report is live: its status is Finalised, or a post of the game's
    Classleads or Changes board names it ("(Crystalism) (207): ..."). A post counts only when it is dated on or after the day we judged
    the report (`judged`): an older post that names the same number was about a change we already know. `named` is
    {id: [(where, "YYYY-MM-DD")]} for the posts the caller holds beyond the ones in kb/raw/announcements; an empty date counts."""
    named = named or {}
    posts = {}
    for p in data.get("posts", []):
        posts.setdefault(p["id"], []).append((f"post {p['source']}:{p['line']}", p.get("date", "")))
    out = []
    for x in data.get("verdicts", []):
        i = x["id"]
        r = data["reports"].get(i)
        if x["stage"] not in PENDING or x.get("done_in") or not r:
            continue
        since = x.get("judged", "")
        late = [where for where, date in posts.get(i, []) + list(named.get(i, [])) if not date or not since or date >= since]
        how = (["status Finalised"] if r["stage"] == "live" else []) + late
        if how:
            out.append({"id": i, "skill": r["skill"], "ability": r["ability"], "how": how, "verdict": x["verdict"],
                        "planned": x.get("planned") or ("none: " + (x.get("grep") or x["what"])), "breaks": bool(x.get("breaks"))})
    return sorted(out, key=lambda w: (w["verdict"] != "plan", w["id"]))


def went_live_label(w):
    return f"#{w['id']} {w['skill'] or 'no skill'} {w['ability']}"


def went_live_line(w, limit=0):
    """The one line that every list prints: WENT LIVE: #id skill ability, planned change: ..."""
    planned = " ".join(w["planned"].split())
    if limit and len(planned) > limit:
        planned = planned[:limit].rsplit(" ", 1)[0] + " ..."
    return f"WENT LIVE: {went_live_label(w)}, planned change: {planned} [{'; '.join(w['how'])}]"


def unjudged(data):
    """[id]: the coming or maybe reports that have no VERDICT row. A finding does not count: went_live walks the verdicts only, so a
    report that only a finding names can go live unseen."""
    covered = {x["id"] for x in data.get("verdicts", [])}
    return sorted(i for i, r in data["reports"].items() if r["stage"] in ("coming", "maybe", "waiting") and i not in covered)


def stage_moves(data):
    """[(id, was, now)]: a pending report that did not go live but moved (coming -> rejected, waiting -> coming ...)."""
    out = []
    for x in data.get("verdicts", []):
        r = data["reports"].get(x["id"])
        if r and x["stage"] in PENDING and not x.get("done_in") and r["stage"] not in ("live", x["stage"]):
            out.append((x["id"], x["stage"], r["stage"]))
    return out


# ------------------------------------------------------------------------------------------------- the database

SCHEMA = """
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE report(id INTEGER PRIMARY KEY, skill TEXT, ability TEXT, status TEXT, stage TEXT, original TEXT,
  archived INTEGER, priority INTEGER, submitted_by TEXT, problem TEXT, solution1 TEXT, solution2 TEXT,
  solution3 TEXT, decision TEXT, since TEXT, published INTEGER);
CREATE TABLE report_class(id INTEGER, class TEXT, PRIMARY KEY(id, class));
CREATE TABLE revision(id INTEGER, since TEXT, status TEXT, priority INTEGER, decision TEXT, body TEXT,
  current INTEGER, PRIMARY KEY(id, since));
CREATE TABLE verdict(id INTEGER, seq INTEGER, source TEXT, clock TEXT, kind TEXT, value TEXT);
CREATE TABLE post(id INTEGER, source TEXT, line INTEGER, text TEXT);
CREATE TABLE finding(key TEXT PRIMARY KEY, title TEXT, kind TEXT, basis TEXT, verdict TEXT, value TEXT, state TEXT,
  claim TEXT, evidence TEXT, code TEXT, action TEXT, done_in TEXT);
CREATE TABLE finding_report(key TEXT, id INTEGER, PRIMARY KEY(key, id));
CREATE TABLE finding_class(key TEXT, class TEXT, PRIMARY KEY(key, class));
CREATE TABLE report_verdict(id INTEGER PRIMARY KEY, stage TEXT, verdict TEXT, what TEXT, refs TEXT, grep TEXT, planned TEXT,
  breaks INTEGER, done_in TEXT);
CREATE TABLE class_note(class TEXT, basis TEXT, note TEXT, reports TEXT);
CREATE TABLE doctrine(n INTEGER PRIMARY KEY, principle TEXT, use TEXT);
CREATE TABLE doctrine_quote(n INTEGER, id INTEGER, quote TEXT);
CREATE VIRTUAL TABLE report_text USING fts5(skill, ability, problem, solutions, decision, tokenize='porter');
"""


def load_all(raw=RAW, posts=POSTS, findings=FINDINGS):
    classes = skill_classes()
    cur = load_dir(os.path.join(raw, "reports"))
    reports = {}
    for rid, (stamp, body) in cur.items():
        r = parse_report(body)
        if r["id"] != rid:
            raise ValueError(f"reports/{rid}.txt holds report #{r['id']}")
        reports[rid] = dict(r, since=stamp, body=body, classes=classes.get(r["skill"], []))
    old = []
    for p in sorted(glob.glob(os.path.join(raw, "old", "*.txt"))):
        stamp, body = split_file(read(p))
        old.append(dict(parse_report(body), since=stamp, body=body))
    lst = os.path.join(raw, "list.txt")
    return {"reports": reports, "old": old, "discord": load_discord(os.path.join(raw, "discord")),
            "posts": load_posts(posts), **load_analysis(findings),
            "list": split_file(read(lst)) if os.path.exists(lst) else None}


def newest(data):
    stamps = [r["since"] for r in data["reports"].values()] + ([data["list"][0]] if data["list"] else [])
    return max(stamps, default="")


def db_path():
    return os.path.join(LOCAL, "classleads.db")


def connect():
    path = db_path()
    if not os.path.exists(path):
        sys.exit(f"{path} does not exist. Run: python tools/kb_classleads.py build")
    con = sqlite3.connect("file:" + path.replace("\\", "/") + "?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    return con


def build_db(data, path, drafts=None):
    """Write a whole new database beside the old one, then swap it in. A failure leaves the old one as it is."""
    tmp = path + ".new"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(tmp):
        os.remove(tmp)
    con = sqlite3.connect(tmp)
    con.executescript(SCHEMA)
    rows = [(r, 1) for r in data["reports"].values()]
    rows += [(r, 0) for i, r in (drafts or {}).items() if i not in data["reports"]]
    for r, public in rows:
        con.execute("INSERT INTO report VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)", (
            r["id"], r["skill"], r["ability"], r["status"], r["stage"], r["original"], int(r["archived"]), r["priority"],
            r["submitted_by"], r["problem"], r["solution1"], r["solution2"], r["solution3"], r["decision"], r["since"],
            public))
        con.executemany("INSERT INTO report_class VALUES(?,?)", [(r["id"], c) for c in r["classes"]])
        con.execute("INSERT INTO revision VALUES(?,?,?,?,?,?,1)",
                    (r["id"], r["since"], r["status"], r["priority"], r["decision"], r["body"]))
        con.execute("INSERT INTO report_text(rowid, skill, ability, problem, solutions, decision) VALUES(?,?,?,?,?,?)",
                    (r["id"], r["skill"], r["ability"], r["problem"],
                     "\n".join(r[f"solution{i}"] for i in (1, 2, 3)), r["decision"]))
    for r in data["old"]:
        con.execute("INSERT INTO revision VALUES(?,?,?,?,?,?,0)",
                    (r["id"], r["since"], r["status"], r["priority"], r["decision"], r["body"]))
    con.executemany("INSERT INTO verdict VALUES(?,?,?,?,?,?)",
                    [(d["id"], n, d["source"], d["clock"], d["kind"], d["value"]) for n, d in enumerate(data["discord"], 1)])
    con.executemany("INSERT INTO post VALUES(?,?,?,?)", [(p["id"], p["source"], p["line"], p["text"]) for p in data["posts"]])
    for f in data["findings"]:
        con.execute("INSERT INTO finding VALUES(?,?,?,?,?,?,?,?,?,?,?,?)", (
            f["key"], f["title"], f["kind"], f["basis"], f["verdict"], f["value"], f["state"], f["claim"],
            f.get("evidence", ""), "\n".join(f.get("code", [])), f["action"], f.get("done_in", "")))
        con.executemany("INSERT INTO finding_report VALUES(?,?)", [(f["key"], i) for i in f["reports"]])
        con.executemany("INSERT INTO finding_class VALUES(?,?)", [(f["key"], c) for c in f.get("classes", [])])
    con.executemany("INSERT INTO report_verdict VALUES(?,?,?,?,?,?,?,?,?)", [
        (x["id"], x["stage"], x["verdict"], x["what"], "\n".join(x.get("refs", [])), x.get("grep", ""), x.get("planned", ""),
         int(bool(x.get("breaks"))), x.get("done_in", "")) for x in data.get("verdicts", [])])
    con.executemany("INSERT INTO class_note VALUES(?,?,?,?)", [
        (n["class"], n["basis"], n["note"], " ".join(f"#{i}" for i in n["reports"])) for n in data["class_notes"]])
    for n, d in enumerate(data["doctrine"], 1):
        con.execute("INSERT INTO doctrine VALUES(?,?,?)", (n, d["principle"], d["use"]))
        con.executemany("INSERT INTO doctrine_quote VALUES(?,?,?)", [(n, q["id"], q["quote"]) for q in d["quotes"]])
    con.executemany("INSERT INTO meta VALUES(?,?)", [
        ("newest_capture", newest(data)), ("built_from", ROOT),
        ("built_at", time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()))])
    con.commit()
    con.close()
    try:
        os.replace(tmp, path)
    except PermissionError:
        sys.exit(f"{path} is open in another program. The new database is {tmp}. Close the program and run build again.")


def load_drafts():
    classes, out = skill_classes(), {}
    for rid, (stamp, body) in load_dir(os.path.join(LOCAL, "drafts")).items():
        r = parse_report(body)
        out[rid] = dict(r, since=stamp, body=body, classes=classes.get(r["skill"], []))
    return out


# ------------------------------------------------------------------------------------------- the generated pages

def cell(s, limit=0):
    s = " ".join((s or "").split()).replace("|", "\\|")
    if limit and len(s) > limit:
        s = s[:limit].rsplit(" ", 1)[0] + " ..."
    return s


def by_class(reports):
    """[(title, [report])]: each class, then each skill that belongs to no class. A shared skill (Weaponmastery,
    Metamorphosis, Tarot, Groves) gets one section of its own, so a report is in one place."""
    groups = {}
    for r in reports:
        c = r["classes"]
        title = c[0] if len(c) == 1 else (f"{r['skill']} ({', '.join(c)})" if c else f"General: {r['skill'] or 'no skill'}")
        groups.setdefault((2 if not c else 1 if len(c) > 1 else 0, title), []).append(r)
    return [(t, sorted(v, key=lambda r: (r["skill"], r["ability"], r["id"]))) for (_, t), v in sorted(groups.items())]


def link(rid):
    return f"[{rid}](../raw/classleads/reports/{rid}.txt)"


def render_register(data):
    reps = sorted(data["reports"].values(), key=lambda r: r["id"])
    stages = Counter(r["stage"] for r in reps)
    asof = data["list"][0] if data["list"] else newest(data)
    live_posts = {}
    for p in data["posts"]:
        live_posts.setdefault(p["id"], []).append(p)
    out = ["# Classlead register", "",
           "GENERATED by `tools/kb_classleads.py build` from `kb/raw/classleads/`. Do not edit: run the tool again.", "",
           f"{len(reps)} submitted reports, as the game showed them at {asof}. How to read them and how far to trust",
           "each part: [README.md](README.md). What they mean for our code: [findings.md](findings.md). Search the full",
           "text with `python tools/kb_classleads.py find \"<words>\"`.", "",
           "| Stage | Reports | Meaning |", "|---|---|---|"]
    out += [f"| {s} | {stages[s]} | {STAGE_TEXT[s]} |" for s in STAGE_TEXT if stages[s]]
    out += ["", "## What will change (approved, not live)", "",
            "Code that depends on one of these skills will need a change when the report becomes `live`.", "",
            "| # | Class | Skill: ability | Priority | Decision |", "|---|---|---|---|---|"]
    for r in sorted((r for r in reps if r["stage"] == "coming"), key=lambda r: (r["skill"], r["id"])):
        out.append(f"| {link(r['id'])} | {', '.join(r['classes']) or '-'} | {r['skill']}: {cell(r['ability'])} | "
                   f"{'' if r['priority'] is None else r['priority']} | {cell(r['decision'])} |")
    out += ["", "## What can change (approved in principle)", "",
            "| # | Class | Skill: ability | Decision |", "|---|---|---|---|"]
    for r in sorted((r for r in reps if r["stage"] == "maybe"), key=lambda r: (r["skill"], r["id"])):
        out.append(f"| {link(r['id'])} | {', '.join(r['classes']) or '-'} | {r['skill']}: {cell(r['ability'])} | "
                   f"{cell(r['decision'])} |")
    turned = {}
    for d in data["discord"]:
        if d["kind"] == "status":
            turned.setdefault(d["id"], []).append(d["value"])
    turned = {i: v for i, v in turned.items() if len(set(v) - {"?????"}) > 1}
    if turned:
        out += ["", "## Decisions that changed", "",
                "From the Discord channel. The game shows only the last decision.", "", "| # | Statuses in order |", "|---|---|"]
        out += [f"| {link(i) if i in data['reports'] else i} | {' -> '.join(v)} |" for i, v in sorted(turned.items())]
    out += ["", "# Every report, by class", ""]
    for title, rows in by_class(reps):
        out += ["", f"## {title}", "", "| # | Stage | Skill: ability | Problem (start) | Decision |", "|---|---|---|---|---|"]
        for r in rows:
            post = " ".join(f"**Posted:** {cell(p['text'], 160)}" for p in live_posts.get(r["id"], []))
            out.append(f"| {link(r['id'])} | {r['stage']} | {r['skill']}: {cell(r['ability'])} | {cell(r['problem'], 170)} | "
                       f"{cell(r['decision']) or '(none)'}{' ' + post if post else ''} |")
    return "\n".join(out) + "\n"


def render_findings(data):
    fs = data["findings"]
    order = {v: i for i, v in enumerate(VALUES)}
    out = ["# What the classleads mean for our systems", "",
           "GENERATED by `tools/kb_classleads.py build` from `findings.json`. Edit that file, then run the tool again.", "",
           "One row is one thing that a report tells us about our code. **Basis** says who said it: `dev` is a decision",
           "text, `player` is the problem text of an anonymous player who wants a change, `both` is a player's claim that",
           "the decision accepts. **Verdict** is our reading of the code: `gap` (the code does not do it), `agrees`,",
           "`conflict` (the code assumes something else; the live game decides), `unknown`. A `player` claim is not a fact",
           "until a log, an `AB` text or a decision supports it.", ""]
    n = Counter(f["state"] for f in fs)
    out += [f"{len(fs)} findings: {n['open']} open, {n['done']} done, {n['dropped']} dropped.", ""]
    for state, head in (("open", "Open"), ("done", "Done"), ("dropped", "Dropped")):
        rows = sorted((f for f in fs if f["state"] == state),
                      key=lambda f: (order.get(f["value"], 9), (f.get("classes") or ["~"])[0], f["key"]))
        if not rows:
            continue
        out += [f"## {head}", ""]
        if state == "open":
            out += ["| Value | Class | Finding | Kind | Verdict | Basis | Reports |", "|---|---|---|---|---|---|---|"]
            out += [f"| {f['value']} | {', '.join(f.get('classes') or ['all'])} | [{cell(f['title'])}](#{f['key']}) | {f['kind']} | "
                    f"{f['verdict']} | {f['basis']} | {', '.join(link(i) for i in f['reports'])} |" for f in rows]
            out.append("")
        for f in rows:
            out += [f"<a id=\"{f['key']}\"></a>", f"### {f['title']}", "",
                    f"`{f['key']}` · {', '.join(f.get('classes') or ['all classes'])} · {f['kind']} · value {f['value']} · "
                    f"verdict {f['verdict']} · basis {f['basis']} · reports {', '.join(link(i) for i in f['reports'])}"
                    + (f" · done in {f['done_in']}" if f.get("done_in") else ""), "",
                    f"- **Claim:** {f['claim']}"]
            if f.get("evidence"):
                out.append(f"- **What our side shows:** {f['evidence']}")
            if f.get("code"):
                out.append("- **Code:** " + ", ".join(f"`{c}`" for c in f["code"]))
            out += [f"- **Action:** {f['action']}", ""]
    return "\n".join(out).rstrip() + "\n"


def render_notes(data):
    out = ["# How the developers think, and notes for each class", "",
           "GENERATED by `tools/kb_classleads.py build` from `findings.json`. Edit that file, then run the tool again.", "",
           "## How the developers think", "",
           "A principle that repeats in the decisions, with the exact words. The text after \"Use\" is ours.", ""]
    for d in data["doctrine"]:
        out += [f"### {d['principle']}", ""]
        out += [f"- {link(q['id'])} ({data['reports'][q['id']]['skill'] or 'no skill'}): \"{flat(q['quote'])}\"" for q in d["quotes"]]
        out += [f"- **Use:** {d['use']}", ""]
    out += ["## Notes for each class", "",
            "No code depends on these. `dev` = a decision text, `player` = the claim of an anonymous player who wants a",
            "change, `both` = a player's claim that the decision accepts.", ""]
    for c in sorted({n["class"] for n in data["class_notes"]}):
        out += [f"### {c}", ""]
        out += [f"- ({n['basis']}, {', '.join(link(i) for i in n['reports'])}) {n['note']}"
                for n in data["class_notes"] if n["class"] == c]
        out.append("")
    return "\n".join(out).rstrip() + "\n"


def verdict_class(r):
    """The section of a report on the round page: the first class in the maintainer's order, else its classes, else General."""
    cs = r["classes"]
    for c in PLAYED:
        if c in cs:
            return c
    return " / ".join(sorted(cs)) if cs else "General"


def class_order(title):
    return (0, PLAYED.index(title), "") if title in PLAYED else ((2, 0, "") if title == "General" else (1, 0, title))


def render_golive(data):
    vs = data.get("verdicts", [])
    live = went_live(data)
    out = ["# Go-live tracker: from `coming` to the game", "",
           "GENERATED by `tools/kb_classleads.py build` from `findings.json` (`verdicts`) and `kb/raw/classleads/`. Edit the verdicts, run the tool.", "",
           "The maintainer, 2026-12-17: \"Classleads also get implemented so we need ensure we are kept up to date on when so we can change our",
           "systems to what is in achaea in present time\". A report is LIVE when either of two things happens: its `classlead show` status turns",
           "Finalised, or a post of the Classleads or Changes board names it (\"(Crystalism) (207): DESTABILISE now ...\"). The news watcher",
           "(`tools/news_watch.py`, `news.md`, the weekly page) reads the second source too; this page reads the status and the posts filed in",
           "`kb/raw/announcements`. How a change is shipped on its day, and who owns it: [README.md](README.md), \"Shipping a coming change\".", ""]
    out += ["## Went live, not shipped", ""]
    if live:
        out += [f"- **{went_live_line(w)}**" + (" **(our code breaks)**" if w["breaks"] else "") for w in live]
    else:
        out.append("None. Every report that we judged as pending is still pending, or its change is done.")
    moves = stage_moves(data)
    out += ["", "## Moved without going live", ""]
    if moves:
        out += [f"- #{i}: was {a}, is {b}. Read the decision again ({link(i)}); the planned change may be moot." for i, a, b in moves]
    else:
        out.append("None.")
    out += ["", "## Coming: the planned change, ready for its live day", "",
            "| # | Class | Skill: ability | Judged as | Verdict | Planned change | Code breaks |", "|---|---|---|---|---|---|---|"]
    for x in sorted(vs, key=lambda x: (x["verdict"] != "plan", x["id"])):
        r = data["reports"][x["id"]]
        if x["stage"] not in ("coming", "maybe") or x.get("done_in") or x["verdict"] in ("no-code",):
            continue
        out.append(f"| {link(x['id'])} | {verdict_class(r)} | {r['skill']}: {cell(r['ability'])} | {x['stage']} | {x['verdict']} | "
                   f"{cell(x.get('planned') or x['what'], 400)} | {'YES' if x.get('breaks') else ''} |")
    n = Counter(x["verdict"] for x in vs)
    out += ["", f"{len(vs)} verdicts: " + ", ".join(f"{n[w]} {w}" for w in VERDICT_WORDS if n[w]) + ".", ""]
    return "\n".join(out)


def class_tables(data, items):
    """The per-class tables of the round page: the played classes first (PLAYED), then the others, then General."""
    out, groups = [], {}
    for x in items:
        groups.setdefault(verdict_class(data["reports"][x["id"]]), []).append(x)
    for title in sorted(groups, key=class_order):
        out += ["", f"### {title}", "", "| # | Skill: ability | Stage | What changes | Our change |", "|---|---|---|---|---|"]
        for x in sorted(groups[title], key=lambda x: (data["reports"][x["id"]]["stage"] != "live", x["stage"] != "coming", x["id"])):
            r = data["reports"][x["id"]]
            what = cell(x["what"], 300)
            if x["verdict"] == "plan":
                ours = "**plan:** " + cell(x["planned"], 1000)
            elif x["verdict"] == "watch":
                ours = "watch: " + cell(x.get("planned") or "no decision yet", 300)
            else:
                ours = f"{x['verdict']}: " + cell(x.get("grep") or ", ".join(x.get("refs", [])), 300)
            out.append(f"| {link(x['id'])} | {r['skill']}: {cell(r['ability'])} | {r['stage']} | {what} | {ours} |")
    return out


def render_round(data):
    vs = [x for x in data.get("verdicts", []) if x.get("round") == ROUND]
    back = [x for x in data.get("verdicts", []) if x.get("round") == "backlog"]
    stages = Counter(x["stage"] for x in vs)
    asof = data["list"][0] if data["list"] else newest(data)
    out = ["# Classleads, the round of December 2026", "",
           "GENERATED by `tools/kb_classleads.py build` from `findings.json` (`verdicts`). Do not edit: change the verdicts, then run the tool.", "",
           f"The re-capture of {asof[:10]} filed {len(vs)} new or changed reports (#347-#395 and #398-#500, with #71, #198, #199, #204). Every one has a verdict",
           "(the maintainer, 2026-12-15: every report touches our system, PvP or PvE). The classes the maintainer plays come first. Reports are",
           "anonymous. `plan` is a change that is ready for the day the report goes live, `watch` is a report that has no decision,",
           "`no-code` names the grep that found nothing of ours, `code-right` says that our code already fits. [go-live.md](go-live.md) tracks which",
           "of them went live. A file name with no folder is under `src_new/scripts/levi_ataxia/levi/levi_scripts/` or `.../ataxia/`;",
           "`ataxia/<file>` is the second one.", "",
           "| Stage when judged | Reports |", "|---|---|"]
    out += [f"| {s} | {stages[s]} |" for s in STAGE_TEXT if stages[s]]
    breaks = [x for x in vs + back if x.get("breaks") and not x.get("done_in")]
    if breaks:
        out += ["", "## Our code breaks on the live day", ""]
        out += [f"- {link(x['id'])} {data['reports'][x['id']]['skill']}: {cell(x['planned'], 700)}" for x in breaks]
    out += ["", "## Coming, approved in principle, and live: by class", ""]
    out += class_tables(data, [x for x in vs if x["stage"] in ("coming", "maybe", "live")])
    rest = [x for x in vs if x["stage"] in ("waiting", "rejected")]
    out += ["", f"## Waiting and rejected ({len(rest)})", "",
            "No change is planned for these. Their verdicts are in `findings.json`; `kb_classleads.py show <n>` prints each one.", ""]
    if back:
        out += [f"## Older reports that were coming or maybe, judged in this round ({len(back)})", "",
                "They had no finding, so the go-live tracker did not know them. Same columns.", ""]
        out += class_tables(data, back) + [""]
    return "\n".join(out).rstrip() + "\n"


def pages(data):
    out = {os.path.join(OUT, "register.md"): render_register(data)}
    if data["findings"]:
        out[os.path.join(OUT, "findings.md")] = render_findings(data)
    if data["class_notes"] or data["doctrine"]:
        out[os.path.join(OUT, "class-notes.md")] = render_notes(data)
    if data.get("verdicts"):
        out[os.path.join(OUT, "go-live.md")] = render_golive(data)
        out[os.path.join(OUT, "round-2026-12.md")] = render_round(data)
    return out


# ------------------------------------------------------------------------------------------------- the commands

def check():
    data = load_all()
    bad = analysis_errors(data, data["reports"])
    bad += [f"reports/{i}.txt: status '{r['status']}' is not known (add it to STAGES)"
            for i, r in data["reports"].items() if r["stage"] == "unknown"]
    bad += [f"report #{i} is {data['reports'][i]['stage']} and has no verdict: add a row to `verdicts` in kb/classleads/findings.json "
            "(a finding does not count), or the go-live tracker cannot see it" for i in unjudged(data)]
    bad += [f"reports/{i}.txt is a draft: it must not be in git" for i, r in data["reports"].items() if r["stage"] == "draft"]
    bad += [f"{os.path.relpath(p, ROOT)} is out of date (run python tools/kb_classleads.py build)"
            for p, text in pages(data).items() if not os.path.exists(p) or read(p) != text]
    return bad


def build(force=False):
    data = load_all()
    errors = analysis_errors(data, data["reports"])
    if errors:
        sys.exit("findings.json:\n  " + "\n  ".join(errors))
    for p, text in pages(data).items():
        if not os.path.exists(p) or read(p) != text:
            write(p, text)
            print(f"wrote {os.path.relpath(p, ROOT)}")
    path = db_path()
    if os.path.exists(path) and not force:
        con = connect()
        have = con.execute("SELECT value FROM meta WHERE key='newest_capture'").fetchone()[0]
        con.close()
        if have > newest(data):
            sys.exit(f"{path} holds a newer capture ({have}) than this tree ({newest(data)}). Update the tree, or use --force.")
    drafts = load_drafts()
    build_db(data, path, drafts)
    print(f"{path}: {len(data['reports'])} reports, {len(drafts)} drafts, {len(data['old'])} older texts, "
          f"{len(data['discord'])} Discord rows, {len(data['posts'])} post lines, {len(data['findings'])} findings, "
          f"{len(data['class_notes'])} class notes, {len(data['doctrine'])} principles, {len(data.get('verdicts', []))} verdicts")


def cmd_find(con, args):
    words = re.findall(r"\w+", args.words)
    if not words:
        sys.exit("give at least one word")
    q = ["SELECT r.id, r.stage, r.skill, r.ability, snippet(report_text, -1, '[', ']', ' ... ', 24) AS hit FROM report_text"
         " JOIN report r ON r.id = report_text.rowid WHERE report_text MATCH ?"]
    p = [" OR ".join(words) if args.any else " ".join(words)]
    if args.cls:
        q.append("AND r.id IN (SELECT id FROM report_class WHERE class = ? COLLATE NOCASE)")
        p.append(args.cls)
    if args.stage:
        q.append("AND r.stage = ?")
        p.append(args.stage)
    q.append("ORDER BY bm25(report_text) LIMIT ?")
    p.append(args.limit)
    rows = con.execute(" ".join(q), p).fetchall()
    for r in rows:
        print(f"#{r['id']} [{r['stage']}] {r['skill']}: {r['ability']}\n    {' '.join(r['hit'].split())}")
    print(f"{len(rows)} report(s)" + (f", the limit of --limit {args.limit}" if len(rows) == args.limit else ""))


def cmd_show(con, args):
    for rid in args.ids:
        rev = con.execute("SELECT * FROM revision WHERE id = ? ORDER BY current DESC, since DESC", (rid,)).fetchall()
        if not rev:
            print(f"#{rid}: not in the database")
            continue
        print(rev[0]["body"])
        print(f"(this text since {rev[0]['since']})")
        for r in rev[1:]:
            print(f"earlier, since {r['since']}: {r['status']}; decision: {' '.join(r['decision'].split()) or '(none)'}")
        for r in con.execute("SELECT * FROM report_verdict WHERE id=?", (rid,)):
            print(f"Our verdict: {r['verdict']} (judged when {r['stage']}){' [done in ' + r['done_in'] + ']' if r['done_in'] else ''}: "
                  f"{' '.join(r['what'].split())}")
            if r["planned"]:
                print(f"Planned change: {' '.join(r['planned'].split())}")
        for title, sql in (("Discord", "SELECT source||' '||clock, kind||': '||value FROM verdict WHERE id=? ORDER BY seq"),
                           ("Change post", "SELECT source||':'||line, text FROM post WHERE id=?"),
                           ("Our finding", "SELECT f.key||' ('||f.state||', '||f.value||')', f.title||' -> '||f.action FROM"
                                           " finding f JOIN finding_report x ON x.key=f.key WHERE x.id=?")):
            for a, b in con.execute(sql, (rid,)):
                print(f"{title}: {a}: {' '.join(b.split())}")


def cmd_sql(con, args):
    if args.query == ".schema":
        print(SCHEMA.strip())
        return
    cur = con.execute(args.query)
    print("\t".join(c[0] for c in cur.description))
    for row in cur:
        print("\t".join("" if v is None else " ".join(str(v).split()) for v in row))


def cmd_golive(args):
    data = load_all()
    live = went_live(data)
    for w in live:
        print(went_live_line(w))
    for i, a, b in stage_moves(data):
        print(f"MOVED: #{i} was {a}, is {b}")
    print(f"{len(live)} report(s) went live and are not shipped" if live else "no report went live that is not shipped")


def capture_line(ids):
    return "kbcapture classlead list | " + " | ".join(f"classlead show {i}" for i in ids)


def cmd_refresh(args):
    data = load_all()
    ids = args.ids
    if not ids:  # what can still change, and the numbers after the last one we know
        known = set(data["reports"]) | set(load_drafts())
        top = max(known, default=0)
        ids = sorted(i for i, r in data["reports"].items() if not r["archived"]) + list(range(top + 1, top + 21))
    print(capture_line(ids))


def cmd_discord(args):
    rows = parse_discord(read(args.file))
    if not rows:
        sys.exit(f"{args.file}: no Bot'met classlead line in it")
    dest = os.path.join(RAW, "discord", f"{time.strftime('%Y-%m-%d')}_botmet.txt")
    n = 2
    while os.path.exists(dest):
        dest = os.path.join(RAW, "discord", f"{time.strftime('%Y-%m-%d')}_botmet_{n}.txt")
        n += 1
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    shutil.copyfile(args.file, dest)
    print(f"filed {os.path.relpath(dest, ROOT)}: {len(rows)} rows about {len({r['id'] for r in rows})} reports")
    print("Ask the game for their full text now. In Mudlet:\n" + capture_line(sorted({r["id"] for r in rows})))
    print("Then: python tools/kb_capture_import.py && python tools/kb_classleads.py build")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="exit 1 when a page is old or a finding is not valid")
    sub = ap.add_subparsers(dest="cmd")
    b = sub.add_parser("build", help="text files -> database + pages")
    b.add_argument("--force", action="store_true", help="also replace a database that holds a newer capture")
    f = sub.add_parser("find", help="full-text search")
    f.add_argument("words")
    f.add_argument("--class", dest="cls")
    f.add_argument("--stage", choices=sorted(STAGE_TEXT))
    f.add_argument("--any", action="store_true", help="any of the words, not all of them")
    f.add_argument("--limit", type=int, default=20)
    s = sub.add_parser("show", help="everything about one report")
    s.add_argument("ids", type=int, nargs="+")
    q = sub.add_parser("sql", help="a read-only query; .schema prints the tables")
    q.add_argument("query")
    d = sub.add_parser("discord", help="file a saved Discord paste")
    d.add_argument("file")
    sub.add_parser("golive", help="the reports that went live and whose planned change is not shipped")
    r = sub.add_parser("refresh", help="print the kbcapture line that asks the game again")
    r.add_argument("ids", type=int, nargs="*")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if args.check:
        bad = check()
        if bad:
            print("\n".join(bad))
            sys.exit(1)
        print("classleads: the pages match the raw text, and every finding is valid")
        for w in went_live(load_all()):  # a notice, never a failure: an unrelated push must not turn red for it
            print("NOTICE " + went_live_line(w, 200))
    elif args.cmd == "build":
        build(args.force)
    elif args.cmd:
        if args.cmd in ("find", "show", "sql"):
            with contextlib.closing(connect()) as con:  # an open file blocks the rebuild of another session on Windows
                {"find": cmd_find, "show": cmd_show, "sql": cmd_sql}[args.cmd](con, args)
        else:
            {"discord": cmd_discord, "refresh": cmd_refresh, "golive": cmd_golive}[args.cmd](args)
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
