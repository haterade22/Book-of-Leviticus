"""The live proof collector: it reads the client's own logs and says which open row of docs/live-checks.md the live game has proven.

Run by tools/wade_report.py `auto` (the Windows task "LEVI wade analysis", every 15 minutes), after the fault detectors. The proof of each
row is data: docs/live-checks-proof.json (the maintainer approved this role on 2026-12-14). The design, the rule for "after the release was
loaded" and the false-positive notes are in .claude/projects/mnemosyne/10-wade-log.md ("The live proof collector").

WHAT IT READS  `<profile>/decisions/*.log` (the decision logs: the `E` echoes and the `D` rows), `<profile>/wades/deaths/*.txt` (the death
texts: the game's own lines before a death), and, since v4.7.684, the RECORDS: the newest RAW_FILES closed wade records (tools/wade_raw.py) and the
newest FIGHT_FILES fight logs (`<profile>/fightlogs/*.log`). A record is read TOGETHER with the decision logs of its time: both stamp with the same
clock, so one stream holds the game's lines (`|`, `P`), our sends (`>`), the gmcp rows, our echoes (`E`) and our decisions (`D`). It never touches the game.

STEPS  A row with `steps` in place of `all` is proven by an ORDER of rows in one record. Each step is an object:
  re      a regex on the text of the row; `{name}` is what `(?P<name>...)` of an earlier step matched
  did     in place of `re`: a command of ours that RAN. Two things prove that: the game's own "[System]: Running queued free command: AURIFY X" (the
          name of one of our aliases stands for its body), or a raw send of which the game did not say within WAIT_WORD s that it waits in a queue or that we
          cannot do it. A line of the game that only begins like the command is none, and a raw send at the end of a file is none yet
  k       the kinds that count, a string of `|`, `P`, `>`, `E`, `D`, `V` ... or a list ("+aff"); default: the game's lines and our echoes
  after   at least this many seconds after the step before
  within  at most this many seconds after the step before (default STEP_GAP)
  not     no row between the step before and this one matches this regex
  absent  in place of `re`: for `within` seconds after the step before, no row matches it
  take    keep the next n game lines (within 5 s) as evidence: for a line of the game that nobody has seen yet
  talk    true: this step reads a line of talk (a party call), which no other step, pattern or `take` ever sees. Only the words that it names are kept

PRIVATE WORDS  A fight log holds what people said. The evidence goes to state.json, to the page and to the mailbox, so a line with a quote, with a
"(Channel): " in front, or in the shape of a tell is no evidence and is never taken (is_talk). A refusal of such a line costs a proof, never a word.

BETTER EVIDENCE  A row at LINES-SEEN waits for a person, who can find that the lines do not show it. So it is judged again: a newer record that has the lines
takes the place of the old one on the page, and it is posted again when it shows more lines than any post of the row did, or a day after the last post.

WHICH LINES COUNT  Only a line written after the row's release was LOADED in the client. The header of a decision log holds the version at the
START of the log, and the maintainer reimports during a session, so:
  1. the log header version is the row's release or higher: the whole log counts (rule "header");
  2. else the first line in the log that names a loaded version at or above the release counts from its own time: the note
     `# reloaded, version X` or the echo `System package vX has been successfully installed.` (rule "reload line");
  3. else only lines after the commit time of the git tag v<release> count (rule "tag time"); none when the tag does not exist.
A death text has the version of its death in its first line (`# ripple 40, slain by ..., Serpent, v4.7.675`): the whole text counts when that
is the release or higher, and none of it otherwise (rule "death header"). A death text with no version falls back to rule 3.

THE VERDICT of a row, by ONE log (scope): PROVEN = every `all` pattern and at least one `any` pattern match and no `none` pattern matches.
A row with a `human` part says LINES-SEEN instead: its lines are there and a person checks the rest. PARTIAL = some, not all, patterns in the
best log (what is missing is listed, and where else the missing line was seen). BLOCKED = all matched and a `none` pattern matched too.

ONCE ONLY  state.json `live_proof` keeps each row's status. A row is reported when it reaches PROVEN or LINES-SEEN (ONE mailbox RESULT to
"PM Achaea", with the evidence), and PARTIAL or BLOCKED once (in .wades/live_proof.md and auto.log, no post), and again only when it gets better. A
row is never downgraded: a log that scrolls away does not un-prove it. The tool NEVER edits docs/live-checks.md: the PM moves the row by hand,
because a false PROVEN is the harm to avoid. A row that is not in the Open table any more is skipped.

    python -B tools/live_proof.py scan --dry --out <folder>   # reads the real logs and a COPY of state.json, posts nothing, writes only into <folder>
    python -B tools/live_proof.py check                        # every Open row is under "rows" or "manual" of the JSON
    python -B tools/live_proof.py parked [--log FILE]          # the rows that wait for a fight with one class or for a wade, by class; with a fight log or a
                                                               # wade record: the ones that this play can answer
    python -B tools/live_proof.py missing [--base REV] [--head REV]   # only a NEW open row without a proof entry fails (quick CI, pre-push);
                                                               # an inherited one is reported with its owner. Default: the working tree
                                                               # against merge-base(origin/main, HEAD). Reads the commits with `git show`.
"""
import argparse
import collections
import glob
import hashlib
import json
import os
import re
import sys
import time
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decision_import as di
import wade_faults
import wade_raw
from player_import import CLASSES
from wade_death import plain, state_load, state_set, write_file

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPEC = os.path.join(ROOT, "docs", "live-checks-proof.json")
CHECKS = os.path.join(ROOT, "docs", "live-checks.md")
PAGE = "live_proof.md"
KEY = "live_proof"
OPEN_CAP = 130                  # the work-in-progress cap of docs/achaea-register.md ("while more than 130 live-check rows are open"); tools/test_live_proof.py compares the two
OVER_CAP_NOTE = "OVER THE CAP: no new feature or system starts (docs/achaea-register.md); exempt: death fixes, data-loss fixes, the maintainer's asks"
# Parked (PM Achaea, 2026-12-24): a row that only a fight with one class, or a wade, can show is not work in progress, so the cap does not count it. It keeps its
# number, its text and its place in the Open table; its class is the `when` of the list `needs`. A row that a command, a look or any fight can settle counts.
PARKED = re.compile(r"(?i)^a (?:wade|(?:wade as|fight as|fight against) (?:a )?(\w+))$")
CLASS_WORDS = frozenset(c.lower() for c in CLASSES) | {"dragon"}
PLAYED = re.compile(r"^# LEVI (fight|wade) (?:log|record)\b.*?\| our class ([^|]+?)\s*(?:\| attacked by ([A-Za-z][A-Za-z ]*?)\s*)?(?:\||$)")
PLAYED_FOR = 2 * 86400          # the page names the parked rows of a play for this long
RAW_FILES = 12                 # the newest closed parts; a proof stays in state.json, so an older one is never needed again
FIGHT_FILES = 30
TAKE_FOR = 5                    # seconds in which `take` collects
TAKE_AFTER = 0.04               # and it starts this long after a raw send: no answer in our logs came in under 0.045 s, so an earlier line is not one
QUIET = 60                      # an `absent` time counts only when the record goes on this soon after it: a long silence is no record
WAIT_WORD = 2                   # seconds in which the game says that a raw send waits, or is refused
QUEUED = re.compile(r"(?i)^(.+) was added to your [^.]+ queue\.")
# The refusals of our fight logs, by frequency (2026-12-15), and their general forms. In doubt a command did not run.
REFUSED = re.compile(r"^(You (must|cannot|can't|may not|do not|don't|are unable|are too|are far too|have no|have not|haven't|lack|need|find yourself unable)\b"
                     r"|You are (paralysed|stunned|asleep|unconscious|dead|bound|entangled|transfixed|impaled|not)\b|You are already\b|You already\b"
                     r"|You (detect nothing|try and fail|will have to|realise that there is nothing|hold no)\b|You concentrate, but|You have insomnia"
                     r"|Ahh, I am truly sorry|Now now, don't be so hasty|There (is|are) (no|already|nothing)\b|That (is|would|venom|ability|target)\b.*\b(not|no|already|wasted)\b"
                     r"|I (cannot|can't|do not|don't|see no)\b|I'm sorry|What do you|Who do you|Whom do you|Nothing (happens|here)|Your .*\b(not yet|cannot|have no power|too (tired|weary|constricted))\b|.*, to no effect\.$)")
# These answer one kind of command only: in a chain they say nothing about the others.
ONLY = ((re.compile(r"^You are not fallen or kneeling\."), re.compile(r"(?i)^stand\b")), (re.compile(r"^(You are already wielding|You have no .* in your hands)"), re.compile(r"(?i)^(re)?wield\b")),
        (re.compile(r"^(I see no |You hold no )"), re.compile(r"(?i)^(g|get|put|drop|open|close)\b")), (re.compile(r"^There are no venoms on that item"), re.compile(r"(?i)^wipe\b")),
        (re.compile(r"^You (are already following|may not set a priority)"), re.compile(r"(?i)^(follow|curing)\b")))
LIST_FOR = 5                    # 026 W.TALK_FOR
ANSWER = 0.6                    # seconds after a run line in which its refusal comes: it is in the same packet, or the next one
OURS_TAG = r"(?!MNEM\)|LEVI\)|BR\)|RIFT\)|mapper\))"          # our own echoes in a death text: "(MNEM): ..."
TALK = re.compile(r"\"|^\(%s[^)]*\): |^You tell |\btells? you\b|^[^.]*\b(says?|shouts?|yells?|whispers?|exclaims?|asks?)\b[^.]*,$" % OURS_TAG)
SPOKEN = re.compile(r"(?i)\b(tell|say|sayto|whisper|shout|yell|emote|reply|msg|message|pt|ct|clt\d*|ht|hts|hnt|gt|ot|partytell|contell|clantell|cltell)\b")
GONE = re.compile(r"^(link down|left\?|left:)|^\(LEVI\): Left Mnemosyne \(|\[explore\] off \(left Mnemosyne\)|^You have been slain by ")
RUNNING = re.compile(r"(?i)^\[System\]: Running queued .+? command: (.+)$")
NO_RUN = re.compile(r"(?i)^\s*(queue|setalias|clearqueue|cq)\b")       # what we send ABOUT commands is no command that ran
STEP_GAP = 600                  # seconds between two steps when a step names no `within`: later, the two have nothing to do with each other
MAX_RUNS = 12                   # half-done orders of one row that are followed at once
POST_TRIES = 3
AGAIN_AFTER = 86400             # a row that still waits for a person is posted again for a newer record at most once a day, or when it shows more
POSTS_PER_RUN = 3               # a mailbox that hangs costs its time out for each post, with the run lock held; the rest wait for the next run
RANK = {"NOT SEEN": 0, "BLOCKED": 1, "PARTIAL": 2, "LINES-SEEN": 3, "PROVEN": 3}
DONE = ("PROVEN", "LINES-SEEN")

STAMP = re.compile(r"^(\d\d):(\d\d):(\d\d)\.(\d\d\d) ?(.*)$")
VERSION = re.compile(r"\d+\.\d+\.\d+")
RELOAD_NOTE = re.compile(r"reloaded, version (\d+\.\d+\.\d+)")
INSTALLED = re.compile(r"System package v(\d+\.\d+\.\d+) has been successfully installed")
DEATH_HEAD = re.compile(r"^# ripple .*, v(\d+\.\d+\.\d+)\s*$")
DEATH_NAME = re.compile(r"(\d{4})-(\d\d)-(\d\d)_(\d\d)(\d\d)(\d\d)")


def log(out, text):
    try:
        with open(os.path.join(out, "auto.log"), "a", encoding="utf-8") as f:
            f.write("live_proof: %s\n" % plain(text, 400))
    except OSError:
        pass


def iso(t):
    return time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(t))


def vt(v):
    return tuple(int(x) for x in v.split("."))


# --------------------------------------------------------------------------- the rules of the rows
STEP_KEYS = {"re", "did", "k", "after", "within", "not", "absent", "take", "talk"}
DID = r"(?i)^(?:%s)"
RAN = ("ran", "ran raw")                                # the kinds that read_record() makes of what ran
FIELD = re.compile(r"\{([a-z]+)\}")                  # {name}, never a regex count like {2} or {1,3}


def step_of(rid, i, s):
    if set(s) - STEP_KEYS or sum(k in s for k in ("re", "did", "absent")) != 1:
        raise ValueError("row %s step %d: one of re, did, absent, and only the keys %s" % (rid, i + 1, sorted(STEP_KEYS)))
    if "absent" in s and (i == 0 or "within" not in s):
        raise ValueError("row %s step %d: `absent` needs a step before it and `within`" % (rid, i + 1))
    text = s.get("absent") or s.get("re") or DID % s["did"]
    if "did" in s and "k" in s:
        raise ValueError("row %s step %d: `did` has its own kinds" % (rid, i + 1))
    k = list(RAN) if "did" in s else s.get("k", ["|", "E"])
    if s.get("talk"):
        if "re" not in s or "k" in s or not re.search(r"\(\?P<", text):
            raise ValueError("row %s step %d: `talk` needs `re` with a (?P<name>...), and has its own kind" % (rid, i + 1))
        k = ["talk"]
    if i == 0 and FIELD.search(text):
        raise ValueError("row %s step 1: no step before it can fill a field" % rid)
    re.compile(FIELD.sub("x", text))
    re.compile(s.get("not", ""))
    return {"name": ("absent: " if "absent" in s else "") + (s.get("absent") or s.get("re") or "did: " + s["did"]), "text": text, "absent": "absent" in s,
            "k": frozenset(k if isinstance(k, list) else k), "within": s.get("within", STEP_GAP), "after": s.get("after", 0), "not": re.compile(s["not"]) if "not" in s else None,
            "take": int(s.get("take", 0)), "rx": None if FIELD.search(text) else re.compile(text)}


def load_spec(path=SPEC, text=None):
    """The rows of the JSON as dicts with compiled patterns. A bad row raises ValueError (the test and `check` say which).
    `text`: the JSON itself, read from a commit (`missing`), in place of the file."""
    if text is None:
        with open(path, encoding="utf-8") as f:
            raw = json.load(f)
    else:
        raw = json.loads(text)
    rows, seen = [], set()
    for r in raw.get("rows", []):
        if not isinstance(r.get("id"), int) or r["id"] in seen:
            raise ValueError("row id missing or twice: %r" % r.get("id"))
        seen.add(r["id"])
        if not VERSION.fullmatch(r.get("release", "")):
            raise ValueError("row %s: release must look like 4.7.664" % r["id"])
        if bool(r.get("all")) == bool(r.get("steps")):
            raise ValueError("row %s: needs at least one `all` pattern, or `steps` (not both)" % r["id"])
        row = {"id": r["id"], "release": r["release"], "human": r.get("human", ""), "scope": r.get("scope", "one log"),
               "sources": tuple(r.get("sources", ("record",) if r.get("steps") else ("decision", "death", "record"))),
               "steps": [step_of(r["id"], i, s) for i, s in enumerate(r.get("steps", []))]}
        if r.get("steps") and (r.get("any") or r.get("none")):
            raise ValueError("row %s: `steps` goes alone (use `not` and `absent`)" % r["id"])
        if row["scope"] != "one log":
            raise ValueError("row %s: only the scope `one log` is built" % r["id"])
        for k in ("all", "any", "none"):
            row[k] = [(p, re.compile(p)) for p in r.get(k, [])]
        if row["steps"]:
            row["all"] = [(s["name"], None) for s in row["steps"]]          # what judge() and the page count and name
        rows.append(row)
    manual = raw.get("manual", [])
    both = seen & {m["id"] for m in manual}
    if both:
        raise ValueError("under rows and manual: %s" % sorted(both))
    for m in manual:
        if not m.get("why"):
            raise ValueError("manual row %s has no reason" % m.get("id"))
    return {"rows": rows, "manual": manual, "needs": raw.get("needs")}      # not judged here: a help list must not stop `scan`, `check` or `missing`


def checked_needs(spec):
    """The list `needs` of the JSON (what an open row waits for, also a row that has a pattern), or ValueError with what is wrong in it."""
    needs, told = spec.get("needs") or [], set()
    if not isinstance(needs, list):
        raise ValueError("needs: not a list")
    for n in needs:
        if not isinstance(n, dict) or type(n.get("id")) is not int or not all(isinstance(n.get(k), str) and n[k] for k in ("when", "need")):
            raise ValueError("needs: an entry has no number `id`, or no text in `when` or `need`: %r" % (n,))
        if n["id"] in told:
            raise ValueError("needs: row %d is there twice" % n["id"])
        told.add(n["id"])
    return needs


def parks(when):
    """Does this situation park its row? A class must be one of the game's: a misspelled one would take the row out of the cap, and no play would bring it back."""
    m = PARKED.match(when)
    return bool(m) and (m.group(1) is None or m.group(1).lower() in CLASS_WORDS)


def parked_rows(spec, opened):
    """{id: the situation it waits for} of the open rows that are parked. A bad list `needs` raises ValueError."""
    return {n["id"]: n["when"] for n in checked_needs(spec) if n["id"] in opened and parks(n["when"])}


def class_word(name):
    """The last word of a situation for a class of the game: a dragon of any colour is `dragon`."""
    return "dragon" if "dragon" in name.lower() else name.lower()


def first_line(path):
    """The first line of a log, as the client wrote it or as the store keeps it (gzip: tools/wade_raw.py takes a closed record before this tool reads it)."""
    for _, line in wade_raw.lines_of(path):
        return line
    return ""


def situation_lines(rows):
    """{id: situation} as one line for each situation, the largest first."""
    groups = {}
    for i in sorted(rows):
        groups.setdefault(rows[i], []).append(i)
    return ["%4d  %s: %s" % (len(groups[k]), k, ", ".join(map(str, groups[k]))) for k in sorted(groups, key=lambda k: (-len(groups[k]), k))]


def parked_lines(spec, opened):
    parked = parked_rows(spec, opened)
    return situation_lines(parked) + ["%d rows of the Open table: %d count as open (cap %d), %d are parked. What each one needs: needs --when \"<situation>\"" % (
        len(opened), len(opened) - len(parked), OPEN_CAP, len(parked))]


def came_back(spec, opened, path):
    """The parked rows that this fight log or wade record can answer: {id: situation}. Its first line names our class, and the opponent's when the class detector started
    the log (`attacked by Magi`, misc_scripts/026_Fight_Log.lua; 38 of our 71 stored fights): then only the rows against that class come back, else each `against` row."""
    m = PLAYED.match(first_line(path))
    if not m:
        return {}
    kind, ours, foe = m.group(1), class_word(m.group(2)), class_word(m.group(3)) if m.group(3) else None
    out = {}
    for i, when in parked_rows(spec, opened).items():
        w = when.lower().split()
        if w[1] == kind and (len(w) == 2 or (foe in (None, w[-1]) if w[2] == "against" else w[-1] == ours)):
            out[i] = when
    return out


def came_back_lines(paths):
    """For tools/fightlog_import.py: the parked rows that these plays can answer, as lines. Never raises for a bad list."""
    try:
        spec = load_spec()
        with open(CHECKS, encoding="utf-8") as f:
            opened = open_rows(f.read())
        rows = {}
        for p in paths:
            rows.update(came_back(spec, opened, p))
    except (OSError, ValueError, EOFError, zlib.error) as e:
        return ["The parked live checks could not be read: %s" % e]
    if not rows:
        return []
    return ["Parked live checks that this play can answer (docs/live-checks.md; what each needs: tools/live_proof.py needs --when \"<situation>\"):"] + situation_lines(rows)


def needs_lines(spec, opened, when=None):
    """The open rows by the situation that would show them, the largest group first. `when`: only the groups whose name holds this text, with their rows."""
    groups = {}
    for n in checked_needs(spec):
        if n["id"] in opened:
            groups.setdefault(n["when"], []).append(n)
    if when:
        groups = {k: v for k, v in groups.items() if when.lower() in k.lower()}
        if not groups:
            return ["no situation holds %r; without --when the command lists them all" % when]
    out = []
    for k in sorted(groups, key=lambda k: (-len(groups[k]), k)):
        rows = sorted(groups[k], key=lambda n: n["id"])
        if when:
            out += ["%s (%d)" % (k, len(rows))] + ["  %d: %s" % (n["id"], n["need"]) for n in rows]
        else:
            out.append("%4d  %s: %s" % (len(rows), k, ", ".join(str(n["id"]) for n in rows)))
    told = {n["id"] for v in groups.values() for n in v}
    if not when:
        out.append("%d open rows, %d of them here; no situation yet: %s" % (len(opened), len(told), ", ".join(map(str, sorted(set(opened) - told))) or "none"))
    return out


def open_rows(text):
    """{id: first release in its Release cell or None} of the Open table of docs/live-checks.md."""
    out, inside = {}, False
    for line in text.splitlines():
        if line.startswith("## "):
            inside = line.strip() == "## Open"
            continue
        m = re.match(r"^\| (\d+) \|", line) if inside else None
        if m:
            cells = re.search(r"\| ([^|]*) \| ([^|]*) \|\s*$", line)
            rel = VERSION.search(cells.group(1)) if cells else None
            out[int(m.group(1))] = rel.group(0) if rel else None
    return out


def unclassified(spec, opened):
    """The Open rows that are neither under rows nor under manual, and the rows whose release differs from the table's."""
    known = {r["id"] for r in spec["rows"]} | {m["id"] for m in spec["manual"]}
    missing = sorted(i for i in opened if i not in known)
    wrong = sorted(r["id"] for r in spec["rows"] if r["id"] in opened and opened[r["id"]] not in (None, r["release"]))
    return missing, wrong


def owners(text):
    """{id: the Filed by cell} of the Open table."""
    out, inside = {}, False
    for line in text.splitlines():
        if line.startswith("## "):
            inside = line.strip() == "## Open"
            continue
        m = re.match(r"^\| (\d+) \|.*\| ([^|]*) \|\s*$", line) if inside else None
        if m:
            out[int(m.group(1))] = m.group(2).strip()
    return out


def git_text(rev, rel, cwd=None):
    """The text of `rel` at commit `rev` (None: the working tree), or None when the file is not there."""
    import subprocess
    if rev is None:
        try:
            with open(os.path.join(cwd or ROOT, rel), encoding="utf-8") as f:
                return f.read()
        except OSError:
            return None
    p = subprocess.run(["git", "show", "%s:%s" % (rev, rel)], cwd=cwd or ROOT, capture_output=True, stdin=subprocess.DEVNULL,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return p.stdout.decode("utf-8", "replace") if p.returncode == 0 else None


def merge_base(cwd=None):
    import subprocess
    p = subprocess.run(["git", "merge-base", "origin/main", "HEAD"], cwd=cwd or ROOT, capture_output=True, text=True, stdin=subprocess.DEVNULL,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return p.stdout.strip() if p.returncode == 0 and p.stdout.strip() else None


def count_line(base, head, cwd=None):
    """The finish line, one line: rows open, rows parked, rows the branch added since the merge base, rows it closed. Above OPEN_CAP the OVER THE CAP
    note follows. A count that cannot be read says UNKNOWN, never 0. A warning only: it never sets the exit status."""
    head_text = git_text(head, "docs/live-checks.md", cwd)
    if head_text is None:
        return "live checks: UNKNOWN open (cap %d): docs/live-checks.md not readable at %s" % (OPEN_CAP, head or "the working tree")
    now = set(open_rows(head_text))
    try:
        parked = len(parked_rows(load_spec(text=git_text(head, "docs/live-checks-proof.json", cwd) or "{}"), now))
    except ValueError:
        parked = 0                                    # a list that does not load parks nothing: every row counts
    base_text = git_text(base, "docs/live-checks.md", cwd) if base else None
    if base_text is None:
        added, closed = "UNKNOWN", "UNKNOWN"          # no merge base: nothing to compare with
    else:
        before = set(open_rows(base_text))
        added, closed = len(now - before), len(before - now)
    line = "live checks: %s open (cap %d), %d parked for a class or a wade, %s added since the merge base, %s closed" % (len(now) - parked, OPEN_CAP, parked, added, closed)
    if len(now) - parked > OPEN_CAP:
        line += ". " + OVER_CAP_NOTE
    return line


def gaps_of(spec_text, checks_text):
    """(missing, wrong, error) of one commit: the Open rows with no proof entry, the rows whose release differs, a spec that does not load."""
    if checks_text is None:
        return set(), set(), None
    opened = open_rows(checks_text)
    if spec_text is None:
        return set(opened), set(), None
    try:
        spec = load_spec(text=spec_text)
    except ValueError as e:
        return set(), set(), str(e)
    missing, wrong = unclassified(spec, opened)
    return set(missing), set(wrong), None


def missing_rows(base, head, cwd=None):
    """The classifier of the quick row, full CI and the pre-push hook (debate A FINAL 2026-12-16, section 4: a live-check row without a proof
    entry). Only a gap that the head has and the base has not BLOCKS; an inherited one is reported with its owner. head None = the working tree.
    Returns (lines, exit code)."""
    rel_c, rel_s = "docs/live-checks.md", "docs/live-checks-proof.json"
    head_checks = git_text(head, rel_c, cwd)
    h_missing, h_wrong, h_err = gaps_of(git_text(head, rel_s, cwd), head_checks)
    lines = []
    if h_err:
        return ["REFUSED: docs/live-checks-proof.json does not load at %s: %s" % (head or "the working tree", h_err)], 1
    if base is None:
        b_missing, b_wrong = set(), set()
        lines.append("NOT compared with a base (no merge-base with origin/main): every gap counts as new")
    else:
        b_missing, b_wrong, b_err = gaps_of(git_text(base, rel_s, cwd), git_text(base, rel_c, cwd))
        if b_err:
            lines.append("the base %s has a spec that does not load (%s): every gap counts as new" % (base[:10], b_err))
            b_missing, b_wrong = set(), set()
    who = owners(head_checks or "")
    new_m, new_w = sorted(h_missing - b_missing), sorted(h_wrong - b_wrong)
    old = sorted((h_missing & b_missing) | (h_wrong & b_wrong))
    for i in new_m:
        lines.append("REFUSED: open row %d of docs/live-checks.md has no proof entry: add it under `rows` (with its patterns) or under `manual` "
                     "(with its `why`; an unreleased row goes under manual) in docs/live-checks-proof.json" % i)
    for i in new_w:
        lines.append("REFUSED: open row %d: its release in docs/live-checks-proof.json differs from the table" % i)
    for i in old:
        lines.append("inherited (not blocking): row %d has no proof entry or a differing release; owner: %s" % (i, who.get(i) or "?"))
    lines.append("live-check proof entries: %d new gaps, %d inherited (base %s, head %s)" % (len(new_m) + len(new_w), len(old),
                                                                                           (base or "none")[:10], (head or "working tree")[:10]))
    return lines, 1 if new_m or new_w else 0


# --------------------------------------------------------------------------- the files
class Src:
    """One file: kind, the epoch of its start, the version at its start, version lines [(t, version)] and the lines [(t, n, body)]."""
    def __init__(self, path, kind):
        self.path, self.kind, self.start, self.version, self.notes, self.lines, self.kinds, self.end = path, kind, None, None, [], [], [], None


def read_decision(path):
    s = Src(path, "decision")
    try:
        f = open(path, encoding="utf-8", errors="replace")
    except OSError:
        return s
    day0, prev, day = None, None, 0
    with f:
        for n, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            if line.startswith("# LEVI decision log"):
                m = di.HEADER.match(line)
                if m:
                    try:
                        day0 = time.strptime(m.group(2).split()[0], "%Y-%m-%d")
                        started = time.mktime(time.strptime(m.group(2), "%Y-%m-%d %H:%M:%S"))
                    except (ValueError, OverflowError, OSError):
                        day0 = None
                        continue
                    prev, day = None, 0
                    if s.start is None:
                        s.start, s.version = started, m.group(1)
                continue
            m = di.ROW.match(line)
            if not m or day0 is None:
                continue                                     # before the first header: 034 writes the old day's rows there
            h, mi, sec, ms, kind, text = m.groups()
            if kind not in ("D", "E", "#"):
                continue
            seconds = di.seconds(h, mi, sec, ms)
            if prev is not None and seconds < prev - 43200:
                day += 1
            prev = seconds
            t = wade_raw.clock(day0, day, int(h), int(mi), int(sec) + int(ms) / 1000)
            if kind == "#":
                r = RELOAD_NOTE.search(text)
                if r:
                    s.notes.append((t, r.group(1)))
                continue
            if kind == "E":
                r = INSTALLED.search(text)
                if r:
                    s.notes.append((t, r.group(1)))
            s.lines.append((t, n, text))
            s.kinds.append(kind)
    return s


def read_death(path):
    s = Src(path, "death")
    m = DEATH_NAME.search(os.path.basename(path))
    try:
        s.start = time.mktime(tuple(int(x) for x in m.groups()) + (0, 0, -1)) if m else os.path.getmtime(path)
    except (ValueError, OverflowError, OSError):
        s.start = None
    try:
        f = open(path, encoding="utf-8", errors="replace")
    except OSError:
        return s
    with f:
        for n, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            if n == 1:
                h = DEATH_HEAD.match(line)
                s.version = h.group(1) if h else None
                continue
            m = STAMP.match(line)
            s.lines.append((s.start or 0, n, m.group(5) if m else line))      # the time of a death line is the time of the file (the stamp has no date)
    return s


def lua_set(name):
    """A word list of the recorder (misc_scripts/026), so that there is one list and not two."""
    path = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "misc_scripts", "026_Fight_Log.lua")
    with open(path, encoding="utf-8") as f:
        m = re.search(r"local %s = set\((?:\[\[|\")(.*?)(?:\]\]|\")\)" % name, f.read(), re.S)
    if not m:
        raise ValueError("no word list %s in %s" % (name, path))
    return frozenset(re.findall(r"[a-z]+", m.group(1)))


LISTS, OF_ORG, OLD = lua_set("LISTS"), lua_set("OF_ORG"), lua_set("OLD")


def lists_in(cmd):
    """Does this command, or one in it, print old talk? (026 listsIn)"""
    for piece in re.split(r"[;/]", cmd.lower()):
        piece = re.sub(r"^\s*(queue insert (\d+ \S+|\S+ \d+) |queue \S+ \S+ |setalias \S+ )*(\d+ )?", "", piece)
        words = re.findall(r"[a-z]+", piece)[:4]
        if words and (words[0] in LISTS or (words[0] in OF_ORG and any(w in OLD for w in words[1:]))):
            return True
    return False


def hide_talk(lines):
    """The rows of one record with each line of talk under the kind "talk". A fight log keeps what TELLS, MSG or HISTORY printed, with no quotes: from such
    a command on every line goes, up to the first prompt that comes LIST_FOR s or more later (the rule of 026)."""
    out, since, aliases = [], None, set()
    for t, n, text, kind in lines:
        if kind == ">":
            m = re.match(r"(?i)^\s*setalias (\S+) (.+)$", text)
            if m:
                (aliases.add if lists_in(m.group(2)) else aliases.discard)(m.group(1).lower())
            elif re.match(r"(?i)^\s*more\b", text) or (lists_in(text) and not re.match(r"(?i)^\s*queue ", text)) or text.strip().lower() in aliases:
                since = t
        elif kind == "|":
            m = RUNNING.match(text)
            if m and (lists_in(m.group(1)) or m.group(1).strip().lower() in aliases):
                since = t
            elif since is not None or is_talk(text):
                kind = "talk" if since is None else "list"
        elif kind == "P" and since is not None and t - since >= LIST_FOR:
            since = None
        out.append((t, n, text, kind))
    return out


def is_talk(text):
    """May this line of the game be somebody's words? Then it is no evidence."""
    if text.startswith("[System]: ") or text.endswith(" queue."):
        return bool(SPOKEN.search(text)) or '"' in text                # the game repeats a command of ours
    return bool(TALK.search(text))


def refused(cmd, text):
    for line, command in ONLY:
        if line.match(text):
            return bool(command.match(cmd))
    return bool(REFUSED.match(text))


def ran_rows(lines):
    """What we sent and what RAN of it, from the rows of one record: (t, n, the command, "ran" or "ran raw")."""
    out, aliases = [], {}
    for i, (t, n, text, kind) in enumerate(lines):
        if kind == "|":
            m = RUNNING.match(text)
            if m:
                cmd = m.group(1).strip()
                parts = [p.strip() for p in aliases.get(cmd.lower(), cmd).split("/") if p.strip()]
                answers = []
                for t2, _, other, k2 in lines[i + 1:]:
                    if t2 > t + ANSWER or (k2 == "|" and RUNNING.match(other)):
                        break
                    if k2 == "|":
                        answers.append(other)
                if not answers:
                    continue                                  # the end of the file, or no word of the game: nothing shows that it worked
                general = any(REFUSED.match(a) and not any(line.match(a) for line, _ in ONLY) for a in answers)
                out += [(t, n, p, "ran") for p in parts if not general and not any(refused(p, a) for a in answers)]
        elif kind == ">":
            m = re.match(r"(?i)^\s*setalias (\S+) (.+)$", text)
            if m:
                aliases[m.group(1).lower()] = m.group(2)
            if NO_RUN.match(text):
                continue
            for t2, _, other, k2 in lines[i + 1:]:
                if t2 > t + WAIT_WORD:                        # a row after the time is over: the end of the file proves nothing
                    out.append((t, n, text.strip(), "ran raw"))
                    break
                if k2 == "|" and t2 >= t + TAKE_AFTER:
                    m = QUEUED.match(other)
                    if refused(text.strip(), other) or (m and m.group(1).strip().lower() == text.strip().lower()):
                        break                                 # in a burst it can be the word for another one: in doubt it did not run
    return out


def read_record(path, decisions=()):
    """A wade record or a fight log, merged by time with the decision logs of its span. A line is (t, n, text, kind); n of a decision row names its file."""
    s = Src(path, "record")
    try:
        for t, n, kind, text in wade_raw.rows(path):
            if kind == "head":
                if s.start is None:
                    s.start, s.version = t, wade_raw.HEADER.match(text).group(2)
                continue
            if kind == "#":
                r = RELOAD_NOTE.search(text)
                if r:
                    s.notes.append((t, r.group(1)))
            s.lines.append((t, n, text, kind))
    except (OSError, EOFError, ValueError):
        return s
    if not s.lines:
        return s
    s.end = s.lines[-1][0]
    s.lines = hide_talk(s.lines) + ran_rows(s.lines)
    lo, hi = s.start, s.end
    for d in decisions:
        if d.start is None or d.start > hi or not d.lines or d.lines[-1][0] < lo:
            continue
        name = os.path.basename(d.path)
        s.lines += [(t, "(%s:%s)" % (name, n), text, kind) for (t, n, text), kind in zip(d.lines, d.kinds) if lo <= t <= hi]
        s.notes += [x for x in d.notes if lo <= x[0] <= hi]
    s.lines.sort(key=lambda x: x[0])                          # stable: rows of one millisecond keep the order of their file
    s.notes.sort()
    return s


def starts_of(src, rows):
    """{row id: [index of each line where its first step matches]}, in one pass: most lines match nothing."""
    out = {r["id"]: [] for r in rows}
    if not rows:
        return out
    alone = lambda i, text: re.sub(r"\(\?P(<|=)([a-z]+)", lambda m: "(?P%s%s%d" % (m.group(1), m.group(2), i), text.replace("(?i)", ""))      # a name of its own in each row
    plain_rx = re.compile("|".join("(?:%s)" % alone(i, r["steps"][0]["text"]) for i, r in enumerate(rows)), re.I)
    for i, x in enumerate(src.lines):
        if plain_rx.search(x[2]):
            for r in rows:
                if x[3] in r["steps"][0]["k"] and r["steps"][0]["rx"].search(x[2]):
                    out[r["id"]].append(i)
    return out


def follow(lines, row, starts):
    """The best order of one `steps` row in the lines: (how many steps, {step: line}, [lines taken]). `starts`: where its first step matches."""
    steps, runs, best = row["steps"], [], (0, {}, [])

    def better(run):
        nonlocal best
        if len(run["got"]) > best[0]:
            best = (len(run["got"]), run["got"], run["took"])

    def settle(run, t):
        """An `absent` step is done when its time is over."""
        while (len(run["got"]) < len(steps) and steps[len(run["got"])]["absent"]
               and run["t"] + steps[len(run["got"])]["within"] < t <= run["t"] + steps[len(run["got"])]["within"] + QUIET):
            run["got"] = {**run["got"], len(run["got"]): (run["t"], "-", "(not seen for %s s)" % steps[len(run["got"])]["within"])}
            better(run)

    def rx_of(step, run):
        return step["rx"] or re.compile(FIELD.sub(lambda m: re.escape(run["words"].get(m.group(1), "\x00")), step["text"]))

    queue, at = collections.deque(starts), 0
    while at < len(lines):
        if not runs:                                          # nothing is followed: go to the next start
            while queue and queue[0] < at:
                queue.popleft()
            if not queue:
                break
            at = queue[0]
        t, n, text, kind = lines[at]
        first = bool(queue) and queue[0] == at
        if first:
            queue.popleft()
        at += 1
        alive = []
        for run in runs:
            if run["left"] and kind == "|" and run["after"] <= t <= run["until"]:
                run["took"].append((t, n, text))
                run["left"] -= 1
            i = len(run["got"])
            if i < len(steps) and steps[i]["absent"] and (GONE.search(text) if kind in ("#", "|", "E") else False) and t <= run["t"] + steps[i]["within"]:
                continue                                      # we left, died or lost the link: that nothing came proves nothing
            settle(run, t)
            i = len(run["got"])
            if i == len(steps):
                if run["left"] and t <= run["until"]:
                    alive.append(run)
                    continue
                return best
            s = steps[i]
            if s["absent"]:
                if t > run["t"] + s["within"] + QUIET or (kind in s["k"] and rx_of(s, run).search(text)):
                    continue
            elif t - run["t"] > s["within"]:
                continue
            elif kind in s["k"] and t - run["t"] >= s["after"]:
                m = rx_of(s, run).search(text)
                if m:
                    advance(run, i, s, m, (t, n, text), kind)
                    better(run)
                elif s["not"] and s["not"].search(text):
                    continue
            elif s["not"] and s["not"].search(text):
                continue
            alive.append(run)
        runs = alive
        if first:
            s = steps[0]
            run = {"got": {}, "took": [], "words": {}, "t": t, "left": 0, "until": 0, "after": 0}
            advance(run, 0, s, s["rx"].search(text), (t, n, text), kind)
            better(run)
            runs.append(run)
            if len(runs) > MAX_RUNS:                          # the least advanced and oldest goes
                runs.remove(min(runs, key=lambda r: (len(r["got"]), r["t"])))
    for run in runs:
        settle(run, lines[-1][0] if lines else 0)
    return best


def advance(run, i, step, m, line, kind):
    if kind == "talk":                                        # the words stay here; what goes on is the name that the step asks for
        line = (line[0], line[1], "(a line of talk, not kept: %s)" % ", ".join("%s = %s" % x for x in m.groupdict().items() if x[1]))
    run["got"] = {**run["got"], i: line}
    run["t"] = line[0]
    run["words"] = dict(run["words"], **{k: v for k, v in m.groupdict().items() if v is not None})
    if step["take"]:
        run["left"], run["until"], run["after"] = step["take"], line[0] + TAKE_FOR, line[0] + (TAKE_AFTER if kind == "ran raw" else 0)


def lower_bound(src, release, tag_time):
    """(epoch from which lines count, the rule in words) or (None, why not)."""
    if src.kind == "death":
        if src.version:
            return (float("-inf"), "death header v%s" % src.version) if vt(src.version) >= vt(release) else (None, "death header v%s is before %s" % (src.version, release))
    elif src.version and vt(src.version) >= vt(release):
        return float("-inf"), "header v%s >= %s" % (src.version, release)
    for t, v in src.notes:
        if vt(v) >= vt(release):
            return t, "reload line v%s at %s" % (v, iso(t)[11:])
    tt = tag_time(release)
    if tt is None:
        return None, "no loaded-version line and no git tag v%s" % release
    return tt, "tag time of v%s (%s)" % (release, iso(tt))


def scan_source(src, rows, tag_time):
    """{row id: {"rule": ..., "hits": {("all"|"any"|"none", i): (t, n, text)}}}; the first matching line after the bound for each pattern."""
    plain_rows = [r for r in rows if not r["steps"]]
    big = re.compile("|".join("(?:%s)" % p for r in plain_rows for k in ("all", "any", "none") for p, _ in r[k]) or r"(?!)")
    todo = {}
    for r in rows:
        if src.kind not in r["sources"]:
            continue
        lo, rule = lower_bound(src, r["release"], tag_time)
        todo[r["id"]] = (r, lo, rule)
    out = {rid: {"rule": rule, "hits": {}, "usable": lo is not None} for rid, (r, lo, rule) in todo.items()}
    usable = [(r, lo) for r, lo, _ in todo.values() if lo is not None]
    if not usable:
        return out
    ordered = [(r, lo) for r, lo in usable if r["steps"]]
    starts = starts_of(src, [r for r, _ in ordered])
    for r, lo in ordered:
        _, got, took = follow(src.lines, r, [i for i in starts[r["id"]] if src.lines[i][0] >= lo])
        out[r["id"]]["hits"] = {("all", i): tuple(line) for i, line in got.items()}
        out[r["id"]]["took"] = [list(x) for x in took]
    for line in src.lines:
        t, n, body = line[:3]
        if src.kind == "death" and is_talk(body) and not body.startswith("#json "):    # our own row of what the client knew: its quotes are JSON's
            continue
        if len(line) > 3 and line[3] not in ("|", "E", "D"):     # our sends and the gmcp rows are for `steps`
            continue
        if not big.search(body):
            continue
        for r, lo in usable:
            if t < lo or r["steps"]:
                continue
            hits = out[r["id"]]["hits"]
            for k in ("all", "any", "none"):
                for i, (_, rx) in enumerate(r[k]):
                    if (k, i) not in hits and rx.search(body):
                        hits[(k, i)] = (t, n, body)
    return out


def judge(row, per_file):
    """per_file: [(src, scanned entry)] -> the verdict of one row: {status, file, rule, missing, hits, elsewhere}."""
    best, best_key = None, None
    for src, e in per_file:
        if not e["usable"]:
            continue
        hits = e["hits"]
        got_all = sum(("all", i) in hits for i in range(len(row["all"])))
        any_ok = not row["any"] or any(("any", i) in hits for i in range(len(row["any"])))
        none_hit = any(("none", i) in hits for i in range(len(row["none"])))
        score = got_all + sum(("any", i) in hits for i in range(len(row["any"])))
        complete = got_all == len(row["all"]) and any_ok
        if complete and not none_hit:
            status = "LINES-SEEN" if row["human"] else "PROVEN"
        elif complete and none_hit:
            status = "BLOCKED"
        elif score > 0:
            status = "PARTIAL"
        else:
            continue
        key = (RANK[status], score, src.start or 0)
        if best_key is None or key > best_key:
            best_key, best = key, (status, src, e, got_all)
    if best is None:
        return {"status": "NOT SEEN", "start": None, "file": None, "rule": "", "missing": [p for p, _ in row["all"]], "hits": [], "elsewhere": {}, "matched": 0}
    status, src, e, got_all = best
    missing = [p for i, (p, _) in enumerate(row["all"]) if ("all", i) not in e["hits"]]
    if row["any"] and not any(("any", i) in e["hits"] for i in range(len(row["any"]))):
        missing.append("one of: " + " | ".join(p for p, _ in row["any"]))
    hits = [{"pattern": row[k][i][0], "kind": k, "line": e["hits"][(k, i)]} for k in ("all", "any", "none") for i in range(len(row[k])) if (k, i) in e["hits"]]
    hits += [{"pattern": "(taken)", "kind": "take", "line": tuple(x)} for x in e.get("took", [])]
    elsewhere = {}
    for p in missing:
        for s2, e2 in per_file:
            if s2 is src or not e2["usable"]:
                continue
            for k in ("all", "any"):
                for i, (pp, _) in enumerate(row[k]):
                    if pp == p and (k, i) in e2["hits"] and (p not in elsewhere or e2["hits"][(k, i)][0] > elsewhere[p]["line"][0]):
                        elsewhere[p] = {"file": s2.path, "line": e2["hits"][(k, i)]}
    return {"status": status, "start": src.start, "file": src.path, "rule": e["rule"], "missing": missing, "hits": hits, "elsewhere": elsewhere,
            "matched": got_all + sum(("any", i) in e["hits"] for i in range(len(row["any"])))}


# --------------------------------------------------------------------------- the run
def records(profile, out):
    """The newest records: the CLOSED wades this computer can read (wade_raw.every_record) and the fight logs of the profile. A fight that still runs is read again when
    its file has grown; an `absent` step can not be met by the end of a file, so a half-written one proves nothing too early."""
    raw = list(wade_raw.every_record(profile, [out], closed_only=True).values())[-RAW_FILES:] if out else []
    fights = sorted(di.without_copies(glob.glob(os.path.join(profile or "", "fightlogs", "*.log"))), key=os.path.basename)[-FIGHT_FILES:]
    return [(p, "record") for p in raw + fights]


def source_files(profile, since=None, out=None):
    files = [(p, "decision") for p in di.logs_in(os.path.join(profile or "", "decisions"))]
    files += [(p, "death") for p in glob.glob(os.path.join(profile or "", "wades", "deaths", "*.txt"))]
    files += records(profile, out)
    if since is not None:
        files = [(p, k) for p, k in files if os.path.getmtime(p) >= since]
    return sorted(files)


def signature(files, spec_path, open_ids):
    h = hashlib.sha1()
    with open(spec_path, "rb") as f:
        h.update(f.read())
    h.update(repr(sorted(open_ids)).encode())
    for p, k in files:
        try:
            st = os.stat(p)
            h.update(("%s|%s|%d|%d\n" % (p, k, st.st_mtime_ns, st.st_size)).encode())
        except OSError:
            pass
    return h.hexdigest()


CACHE = "live_proof_cache.json"


def memo(fn):
    seen = {}
    return lambda x: seen[x] if x in seen else seen.setdefault(x, fn(x))


def spec_hash(spec_path):
    with open(spec_path, "rb") as f:
        return hashlib.sha1(f.read()).hexdigest()[:16]


def load_cache(out, shash):
    try:
        with open(os.path.join(out, CACHE), encoding="utf-8") as f:
            c = json.load(f)
        return c if c.get("spec") == shash else {"spec": shash, "files": {}}
    except (OSError, ValueError):
        return {"spec": shash, "files": {}}


def pack(res):
    return {str(rid): {"rule": e["rule"], "usable": e["usable"], "took": e.get("took", []), "hits": [[k, i] + list(h) for (k, i), h in e["hits"].items()]} for rid, e in res.items()}


def unpack(d):
    return {int(rid): {"rule": e["rule"], "usable": e["usable"], "took": e.get("took", []), "hits": {(k, i): (t, n, text) for k, i, t, n, text in e["hits"]}} for rid, e in d.items()}


def merged(files, start, end):
    """The state of the decision logs that can hold rows of the time start..end: name, size and time of the last write."""
    if start is None or end is None:
        return None
    out = []
    for path, kind in files:
        if kind == "decision":
            m = DEATH_NAME.search(os.path.basename(path))     # the same date in the name
            try:
                st = os.stat(path)
                begin = time.mktime(tuple(int(x) for x in m.groups()) + (0, 0, -1)) if m else 0
            except (OSError, ValueError, OverflowError):
                continue
            if begin - 5 <= end and st.st_mtime >= start:
                out.append("%s|%d|%d" % (os.path.basename(path), st.st_mtime_ns, st.st_size))
    return out


def scan(profile, spec, open_ids, tag_time, files=None, cache=None):
    """{row id: verdict} for the watched rows. `cache` ({"files": {path: {"sig", "res"}}}) saves the work for a file that did not change:
    every row of the JSON is scanned in a file, open or not, so the cache does not depend on the Open table."""
    rows = spec["rows"]
    tag_time = memo(tag_time)
    per = collections.defaultdict(list)
    cached = (cache or {}).get("files", {})
    keep = {}
    files = files if files is not None else source_files(profile)
    decisions = memo(lambda _: [read_decision(p) for p, k in files if k == "decision"])
    for path, kind in files:
        try:
            st = os.stat(path)
        except OSError:
            continue
        fsig = "%d|%d" % (st.st_mtime_ns, st.st_size)
        src = None
        hit = cached.get(path)
        if hit and kind == "record" and hit.get("merged") != merged(files, hit.get("start"), hit.get("end")):
            hit = None                                        # a decision log of its time was written after we read it
        if hit and hit.get("sig") == fsig:
            res = unpack(hit["res"])
            src = Src(path, kind)                     # the judge needs only its start time, version and file name
            src.start = hit["start"]
        else:
            src = read_decision(path) if kind == "decision" else read_death(path) if kind == "death" else read_record(path, decisions(0))
            res = scan_source(src, rows, tag_time) if src.lines else {}
            src.end = src.end if kind == "record" else None
        keep[path] = {"sig": fsig, "start": src.start, "res": pack(res)}
        if kind == "record":
            end = hit["end"] if hit and hit.get("sig") == fsig else src.end
            keep[path].update(end=end, merged=merged(files, src.start, end))
        for rid, e in res.items():
            per[rid].append((src, e))
    if cache is not None:
        cache["files"] = keep
    return {r["id"]: judge(r, per.get(r["id"], [])) for r in rows if open_ids is None or r["id"] in open_ids}


def evidence_lines(verdict):
    """The lines that prove a verdict, as plain dicts that state.json can keep."""
    return [{"kind": h["kind"], "pattern": h["pattern"], "file": verdict["file"], "n": h["line"][1], "t": h["line"][0], "text": h["line"][2][:300]}
            for h in verdict["hits"] if h["kind"] != "none"]


def render(spec_rows, rows_state, fresh, now, open_ids, rules_note, manual):
    """.wades/live_proof.md: every watched row with its verdict and the quoted lines."""
    by_id = {r["id"]: r for r in spec_rows}
    out = ["# Live proof %s" % iso(now), "",
           "Written by tools/live_proof.py. It reads the decision logs and the death texts only, and it NEVER edits docs/live-checks.md: the PM moves a row by hand "
           "after reading its lines. PROVEN = every pattern in ONE log, after the release was loaded. LINES-SEEN = the lines are there and the row has a part that needs a "
           "person. PARTIAL = some lines. A row that is not in the Open table is not listed.", "",
           "**Rule for a line to count (after the release was loaded):** %s" % rules_note, "",
           "| Row | Release | Status | Log | Rule |", "|---|---|---|---|---|"]
    ids = sorted(i for i in by_id if open_ids is None or i in open_ids)
    for i in ids:
        s = rows_state.get(str(i)) or {}
        v = fresh.get(i)
        status = s.get("status") if s.get("status") in DONE else (v["status"] if v else s.get("status", "NOT SEEN"))
        src = s if s.get("status") in DONE else (v or s)
        out.append("| %d | %s | %s | %s | %s |" % (i, by_id[i]["release"], status, os.path.basename(src.get("file") or "-"), src.get("rule") or "-"))
    out.append("")
    for i in ids:
        s = rows_state.get(str(i)) or {}
        v = fresh.get(i)
        done = s.get("status") in DONE
        status = s["status"] if done else (v["status"] if v else "NOT SEEN")
        if status == "NOT SEEN":
            continue
        row = by_id[i]
        out += ["## Row %d: %s (release %s)" % (i, status, row["release"]), ""]
        src = s if done else v
        out.append("Log: `%s`; rule: %s." % ((src.get("file") or "-").replace("\\", "/"), src.get("rule") or "-"))
        if row["human"]:
            out.append("Still to check by a person: %s." % row["human"])
        out.append("")
        lines = s.get("lines") if done else evidence_lines(v)
        for e in lines or []:
            out.append("- `%s:%s` %s: `%s`" % (os.path.basename(e["file"]), e["n"], iso(e["t"]), plain(e["text"], 300).replace("`", "'")))
        if not done and v and v["missing"]:
            out.append("")
            out.append("Missing in this log: " + "; ".join("`%s`" % m for m in v["missing"]))
            for p, w in v["elsewhere"].items():
                t, n, text = w["line"]
                out.append("- seen elsewhere (another log, so NOT proof): `%s` at %s:%s %s" % (p, os.path.basename(w["file"]), n, iso(t)))
        out.append("")
    out += ["## Rows that need a person (manual)", ""] + ["- %d: %s" % (m["id"], m["why"]) for m in sorted(manual, key=lambda m: m["id"]) if open_ids is None or m["id"] in open_ids] + [""]
    return "\n".join(out)


RULES_NOTE = ("a line counts only when written after the row's release was loaded: (1) the log header version is the release or higher: the whole log; "
              "(2) else the first `# reloaded, version X` or `System package vX has been successfully installed` line at or above it, from its time; "
              "(3) else only after the commit time of the git tag of the release. A death text counts when its own version (first line) is the release or higher. "
              "Each row names the rule used.")


def newer(old, v):
    """Does this verdict take the place of one that a row has? A proof stays. LINES-SEEN goes for a proof, and for the same lines in a newer record."""
    if old.get("status") == "PROVEN" or v["status"] not in DONE:
        return False
    if v["status"] == "PROVEN":
        return True
    start = old.get("start") or max([e.get("t") or 0 for e in old.get("lines") or []] or [0])
    return v["file"] != old.get("file") and (v["start"] or 0) > start


def mail_text(row, rid, st, path_md):
    heads = []
    for e in (st.get("lines") or [])[:4]:
        heads.append("%s:%s %s %s" % (os.path.basename(e["file"]), e["n"], iso(e["t"])[11:], plain(e["text"], 90)))
    word = "PROVEN" if st["status"] == "PROVEN" else "LINES-SEEN (a person still checks: %s)" % plain(row["human"], 200)
    if st.get("records", 1) > 1:
        word += ", a newer record (number %d with these lines)" % st["records"]
    return ("LIVE PROOF row %d %s (release %s, scope one log, rule: %s). Lines, reworded for the mailbox, verbatim in the page: %s. "
            "The tool does not edit docs/live-checks.md: read the lines, then move the row by hand. Evidence: %s"
            % (rid, word, row["release"], st.get("rule", "-"), " || ".join(heads), path_md.replace("\\", "/")))


def run(profile, out, now, poster=None, state_dir=None, dry=False, tag_time=None, spec_path=SPEC, checks_path=CHECKS, force=False):
    """One run. `out`: where state.json lives and the page is written. `poster(text) -> (ok, message)`; None posts nothing (a dry run).
    Returns {"proven": [...], "partial": [...], "blocked": [...], "posted": [...], "watched": n, "scanned": bool}."""
    tag_time = tag_time or wade_faults.git_tag_time
    spec = load_spec(spec_path)
    try:
        with open(checks_path, encoding="utf-8") as f:
            opened = open_rows(f.read())
    except OSError:
        opened = None
    open_ids = set(opened) if opened is not None else None
    if opened is not None:
        missing, wrong = unclassified(spec, opened)
        if missing or wrong:
            log(out, "%s%s" % (("open rows not in docs/live-checks-proof.json: %s. " % missing) if missing else "",
                               ("release differs from the table: %s" % wrong) if wrong else ""))
    state = state_load(out)
    mine = dict(state.get(KEY) or {})
    rows_state = dict(mine.get("rows") or {})
    files = source_files(profile, out=out)
    sig = signature(files, spec_path, open_ids or ())
    result = {"proven": [], "again": [], "partial": [], "blocked": [], "posted": [], "watched": 0, "scanned": False}
    by_id = {r["id"]: r for r in spec["rows"]}
    fresh = {}
    if force or sig != mine.get("sig"):
        cache = load_cache(out, spec_hash(spec_path))
        fresh = scan(profile, spec, open_ids, tag_time, files, cache)
        write_file(os.path.join(out, CACHE), json.dumps(cache))
        result["scanned"] = True
        for rid, v in sorted(fresh.items()):
            old = rows_state.get(str(rid)) or {}
            if old.get("status") in DONE and not newer(old, v):
                continue
            if v["status"] in DONE:
                lines = evidence_lines(v)
                posted = {"ok": False, "tries": 0}
                again = old.get("status") in DONE
                top = old.get("top") or len(old.get("lines") or [])          # the most lines of this row that a post has shown
                if again and v["status"] == old["status"] and len(lines) <= top:
                    posted = dict(old.get("posted") or posted)               # no better than what was posted: the page has it now, the post waits a day
                rows_state[str(rid)] = {"status": v["status"], "at": now, "start": v["start"], "file": v["file"], "rule": v["rule"], "lines": lines,
                                        "matched": v["matched"], "posted": posted, "records": old.get("records", 1) + 1 if again else 1}
                if again:
                    rows_state[str(rid)].update({"unposted": True, "top": top})
                result["again" if again else "proven"].append(rid)
            elif v["status"] in ("PARTIAL", "BLOCKED"):
                if old.get("status") != v["status"] or v["matched"] > old.get("matched", 0):
                    rows_state[str(rid)] = {"status": v["status"], "at": now, "file": v["file"], "rule": v["rule"], "matched": v["matched"],
                                            "missing": v["missing"]}
                    result["partial" if v["status"] == "PARTIAL" else "blocked"].append(rid)
        mine["sig"] = sig
    back = {}                                                   # by the client's name: the same record is read as `.log` and, once it is stored, as `.log.gz`
    for p in [p for p, k in files if k == "record" and now - os.path.getmtime(p) < PLAYED_FOR]:
        name = os.path.basename(p)
        try:
            back[name[:-3] if name.endswith(".gz") else name] = situation_lines(came_back(spec, opened or {}, p))
        except (OSError, EOFError, zlib.error) as e:            # one record that cannot be read hides no other
            log(out, "%s: the parked rows that it can answer are not known: %s" % (name, plain(str(e), 200)))
        except ValueError as e:                                 # a bad help list stops no scan
            log(out, "the parked rows could not be read: %s" % plain(str(e), 200))
            break
    told = mine.get("back") or []
    for name in sorted(n for n in back if back[n] and n not in told):
        log(out, "parked rows that %s can answer: %s" % (name, "; ".join(" ".join(x.split()[1:]) for x in back[name])))
    mine["back"] = sorted(n for n in back)
    result["watched"] = len([r for r in spec["rows"] if open_ids is None or r["id"] in open_ids])
    md = os.path.join(out, PAGE)
    if result["scanned"] or not os.path.exists(md):
        text = render(spec["rows"], rows_state, fresh, now, open_ids, RULES_NOTE, spec["manual"])
        if any(back.values()):
            text += "\n## Parked rows that a play of the last two days can answer\n\n" + "".join(
                "`%s`\n\n%s\n\n" % (n, "\n".join("- " + " ".join(x.split()[1:]) for x in back[n])) for n in sorted(back) if back[n])
        write_file(md, text)
    for rid in result["partial"]:
        st = rows_state[str(rid)]
        log(out, "row %d PARTIAL (%s): %d matched, missing %s" % (rid, os.path.basename(st["file"] or "-"), st["matched"], "; ".join(st["missing"])[:200]))
    for rid in result["blocked"]:
        log(out, "row %d BLOCKED: all lines seen and a `none` line too (%s)" % (rid, os.path.basename(rows_state[str(rid)]["file"] or "-")))
    # the post: one RESULT for each row that reached PROVEN or LINES-SEEN; a refused post is tried again, POST_TRIES at most
    n_tried = 0
    for sid, st in sorted(rows_state.items(), key=lambda kv: int(kv[0])):
        posted = st.get("posted") or {}
        if posted.get("ok") and st.get("unposted") and now - posted.get("at", 0) >= AGAIN_AFTER:
            posted = st["posted"] = {"ok": False, "tries": 0}
        if st.get("status") not in DONE or posted.get("ok") or posted.get("tries", 0) >= POST_TRIES:
            continue
        if open_ids is not None and int(sid) not in open_ids:
            continue
        if poster is None:
            log(out, "row %s %s: would post (dry run, nothing sent)" % (sid, st["status"]))
            continue
        if int(sid) not in by_id:
            log(out, "row %s %s is in the state but not in docs/live-checks-proof.json any more: skipped, not posted" % (sid, st["status"]))
            continue
        if n_tried >= POSTS_PER_RUN:
            break
        n_tried += 1
        ok, msg = poster(wade_faults.sanitize(mail_text(by_id[int(sid)], int(sid), st, md)))
        p = st.setdefault("posted", {"ok": False, "tries": 0})
        p.update({"ok": bool(ok), "tries": p.get("tries", 0) + 1, "last": plain(msg, 200), "at": now})
        log(out, "row %s %s: %s" % (sid, st["status"], "posted to the PM" if ok else "NOT posted (try %d of %d): %s" % (p["tries"], POST_TRIES, plain(msg, 160))))
        if ok:
            st.pop("unposted", None)
            st["top"] = max(st.get("top", 0), len(st.get("lines") or []))
            result["posted"].append(int(sid))
        mine["rows"], mine["at"] = rows_state, now
        try:                                                    # saved at once: a later fault must not make this post go out again
            state_set(out, **{KEY: mine})
        except OSError as e:
            log(out, "the state could not be saved after the post of row %s (%s): the posts of this run stop here" % (sid, e))
            return result
    mine["rows"], mine["at"] = rows_state, now
    state_set(out, **{KEY: mine})
    if result["scanned"] or result["posted"]:                  # one line a run that did something: a run with no new log says nothing
        log(out, "%d rows watched, scanned; PROVEN or LINES-SEEN now: %s; new partial: %s%s" % (
            result["watched"], ",".join(str(i) for i in result["proven"]) or "none",
            ",".join(str(i) for i in result["partial"]) or "none", "; posted %s" % result["posted"] if result["posted"] else ""))
    return result


def retry(out, row):
    """`wade_report.py liveproof retry <row>`: a proven row whose post was refused POST_TRIES times gets its tries back (the caller holds the run Lock).
    Returns True when a row was reset."""
    mine = dict(state_load(out).get(KEY) or {})
    st = (mine.get("rows") or {}).get(str(row))
    if not st or st.get("status") not in DONE or (st.get("posted") or {}).get("ok"):
        return False
    st["posted"] = {"ok": False, "tries": 0, "last": "reset by retry"}
    state_set(out, **{KEY: mine})
    log(out, "row %s: the post is tried again (retry)" % row)
    return True


def after_import(profile, out, now):
    """From wade_report.run, after the fault step. Never stops the report; one line in auto.log says what it did."""
    try:
        if not profile:
            return None
        return run(profile, out, now, poster=wade_faults.post, spec_path=SPEC, checks_path=CHECKS)
    except Exception:
        import traceback
        log(out, "the live proof step broke: " + plain(traceback.format_exc()[-600:], 600))
        return None


def main(argv=None):
    import wade_db
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", choices=["scan", "check", "missing", "needs", "parked"])
    ap.add_argument("--log", help="parked: a fight log or a wade record; only the rows that this play can answer")
    ap.add_argument("--when", help="needs: only the situations whose name holds this text, with what to do for each row")
    ap.add_argument("--base", help="missing: the commit to compare with (default: merge-base origin/main HEAD)")
    ap.add_argument("--head", help="missing: the commit to judge (default: the working tree)")
    ap.add_argument("--dry", action="store_true", help="post nothing; write only into --out, from a COPY of state.json")
    ap.add_argument("--profile")
    ap.add_argument("--out", help="with --dry: the folder for the page, the state copy and auto.log (required)")
    ap.add_argument("--state", help="with --dry: the state.json to copy (default: the real one)")
    a = ap.parse_args(argv)
    if a.command == "missing":
        base = a.base or merge_base(os.getcwd())
        lines, code = missing_rows(base, a.head, os.getcwd())
        lines.append(count_line(base, a.head, os.getcwd()))
        print("\n".join(lines))
        return code
    if a.command == "check":
        spec = load_spec()
        with open(CHECKS, encoding="utf-8") as f:
            opened = open_rows(f.read())
        missing, wrong = unclassified(spec, opened)
        try:                                                    # the help list never decides this command's exit status
            waits = {n["id"] for n in checked_needs(spec)}
            told = "%d of them parked; no situation in the list `needs`: %s" % (len(parked_rows(spec, opened)), sorted(set(opened) - waits) or "none")
            odd = sorted({n["when"] for n in checked_needs(spec) if n["id"] in opened and PARKED.match(n["when"]) and not parks(n["when"])})
            told += "; no class of the game, so not parked: %s" % ", ".join(odd) if odd else ""
        except ValueError as e:
            told = "the parked ones cannot be told (%s)" % e
        print("%d open rows, %s" % (len(opened), told))
        print("%d with proof patterns, %d manual; not classified: %s; release differs: %s" % (
            sum(r["id"] in opened for r in spec["rows"]), sum(m["id"] in opened for m in spec["manual"]), missing or "none", wrong or "none"))
        return 1 if missing or wrong else 0
    if a.command == "needs":
        with open(CHECKS, encoding="utf-8") as f:
            print("\n".join(needs_lines(load_spec(), open_rows(f.read()), a.when)))
        return 0
    if a.command == "parked":
        with open(CHECKS, encoding="utf-8") as f:
            opened = open_rows(f.read())
        spec = load_spec()
        lines = situation_lines(came_back(spec, opened, a.log)) or ["no parked row waits for this play"] if a.log else parked_lines(spec, opened)
        print("\n".join(lines))
        return 0
    if not a.dry:
        ap.error("scan needs --dry: the real run is made by `wade_report.py auto`, under its lock")
    if not a.out:
        ap.error("--dry needs --out <folder>")
    profile = a.profile or wade_db.find_profile()
    if not profile:
        print("no Mudlet profile")
        return 2
    out = a.out
    os.makedirs(out, exist_ok=True)
    src = a.state or os.path.join(wade_db.OUT, "state.json")
    if os.path.exists(src):
        with open(src, encoding="utf-8") as f:
            write_file(os.path.join(out, "state.json"), f.read())
    r = run(profile, out, time.time(), poster=None, force=True)
    print(json.dumps(r))
    print("page: " + os.path.join(out, PAGE))
    return 0


if __name__ == "__main__":
    sys.exit(main())
