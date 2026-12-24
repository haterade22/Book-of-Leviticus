"""The news watcher: it keeps the game's news boards (Announce, Changes, Classleads) held on disk, and lists what is owed work.

    python -B tools/news_watch.py update --out <dir> [--force]        # new posts, write news.md (at most one call set an hour unless --force)
    python -B tools/news_watch.py update --out <dir> --backfill       # ALL posts of Changes (1-) and Classleads (1-), newest first, resumable
    python -B tools/news_watch.py status --out <dir>                  # one line
    python -B tools/news_watch.py find <words...> --out <dir>         # what did the developers change about X, and when (every held post, every line)
    python -B tools/news_watch.py settle announce <id> "<note>" --out <dir>
    python -B tools/news_watch.py settle changes|classleads <id> <line|3-5|1,4|all> "<verdict>: <note>" --out <dir>
    python -B tools/news_watch.py lines-md                            # the table of the judged lines (kb/changes/2026-12-15_news-since-october.md)
    python -B tools/news_watch.py noise --posts <folder>               # how often each vocabulary term hits

THE RULE  The maintainer, 2026-12-15: "Every post in changes and classleads will touch our system in some form or fashion. PvP or PvE." So Changes and
Classleads have NO relevance filter and no "no match" class: each post is owed work, settled LINE BY LINE. `news.md` lists every change line of a post
with its state (`[ ]` or the verdict), and a post is settled only when each of its lines has one verdict:
  code-wrong   our code does the wrong thing now (give file:line);
  code-right   our code already fits the change (give file:line);
  no-code      nothing of ours reads or sends it: say what it means for our play (PvP or PvE) or that no part of LEVI reads it, and name the grep that was run;
  check-live   only the live game can say (name the one thing to see).
The vocabulary match (below) is only a hint that marks and sorts lines; it is the triage for Announce only, where a post is settled by one note.
Posts from before the first judged post (changes 1-440, classleads 1-175) start as `old: not judged`: held, found by `find`, shown as one count line.

THE SOURCE  The public API, no login: https://api.achaea.com/news.json (each section's total) and
https://api.achaea.com/news/<section>/<id>.json (one post). A section's ids run 1..total. Polite: a generic User-Agent, a 15 s timeout, a pause of 0.5 s between
calls, at most 40 posts a run (the backfill: 1000), and at most one call set an hour when called from the 15-minute task.

THE PLACE  `<dir>/posts/<section>_<id>.json` is one post, written once and atomically (a temp file in the same folder, then a rename). The disk is the
place: an ordinary run asks for every id from the first judged post (announce 5852, changes 441, classleads 176) that is not held, so a lost state.json loses
no post. `<dir>/state.json` keeps the time of the last call set, the errors, `unread` (the posts of each section that are not read yet, when the
budget of a run ended first: tools/class_fresh.py says STALE while one stands), the holes, the ids that never existed (`gone`, only below the first judged post)
and the verdicts. A network error or an answer that is not a post is stated, the section stops there and the next run asks for the same id. A hole (the API says
"That article does not exist." for an id at or below the total, from the first judged post on) is stated and asked for again at each run (at most 5 a section).

THE VOCABULARY  OURS, read from the tree: the skills and abilities of the classes that have a script folder in src_new (kb/classes/<class>.md and
kb/classes/abilities.json), the boon names of mnemosyne/010_Boon_Seed.lua, and a word list (KEYWORDS). A single-word ability name matches only in capitals (the
game writes commands in capitals: FARSEE, DOUBLESTAB), a single-word boon name only as written; a term that hits more than NOISY_SHARE of the held posts is dropped.

THE VERDICTS  `<dir>/state.json`, and the tracked docs/news-settled.json (`posts`: Announce notes; `lines`: `<section>:<id>` -> {line: "<verdict>: <note>"}) that a session
has already judged: it counts in every copy, and `lines-md` turns it into the table of kb/changes/2026-12-15_news-since-october.md (a test keeps the page equal).

THE GO-LIVE TRACKER  The maintainer, 2026-12-17: "Classleads also get implemented so we need ensure we are kept up to date on when so we can change our systems
to what is in achaea in present time". A classlead report that we judged as coming (kb/classleads/findings.json, `verdicts`) is LIVE when its status turns Finalised OR
a line of a held Classleads or Changes post names it, as in `(Crystalism) (207): DESTABILISE now ...` (`went_live`). news.md, the status line and the weekly line then
print `WENT LIVE: #id skill ability, planned change: ...` until its verdict has a `done_in`. The owner of the shipping is the PM session (kb/classleads/README.md).

THE HOOK  tools/wade_report.py `auto` calls `after_import(out, now)` in its own try (the Windows task "LEVI wade analysis"); a line `news_watch: ...` in auto.log
says what it did. The weekly page (tools/wade_faults.py) has one line with the count not settled.
Tests: tools/test_news_watch.py (a fake fetcher; no network).
"""
import argparse
import glob
import http.client
import itertools
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://api.achaea.com"
SECTIONS = ("announce", "changes", "classleads")
LINE_BOARDS = ("changes", "classleads")       # judged line by line, with no relevance filter (the maintainer, 2026-12-15)
BACKFILL_MAX = 1000                           # posts of one `update --backfill` run
FIRST = {"announce": 5852, "changes": 441, "classleads": 176}
NAMES = {"announce": "Announce", "changes": "Changes", "classleads": "Classleads"}
USER_AGENT = "Mozilla/5.0 (compatible; news-reader)"
TIMEOUT = 15
PAUSE = 0.5
MAX_POSTS = 40
MAX_HOLES = 5
MAX_BYTES = 2 * 1024 * 1024         # a response body is cut here
MAX_TOTAL = 200000                  # a section total above this is not believed
HOOK_SECONDS = 90                   # the whole call of the hook in wade_report.py
INTERVAL = 3600
NOISY_SHARE = 0.35             # a term that hits more than this share of the held posts is noise (measured 2026-12-15: the most common term, Mnemosyne, hit 15% of 54 posts)
NOISY_MIN = 20                 # ... and only once this many posts are held
MAX_LINES = 14                 # touched lines shown for a post in news.md
SETTLED_FILE = os.path.join(ROOT, "docs", "news-settled.json")

# class folder of src_new/scripts/levi_ataxia/levi/levi_scripts -> the class page of kb/classes
CLASS_DIRS = {"apostate": "apostate", "bard": "bard", "blademaster": "blademaster", "depthswalker": "depthswalker", "mage": "magi", "pariah": "pariah",
              "psion": "psion", "rw_2h": "runewarden", "serpent": "serpent", "shaman": "shaman", "shikudo": "monk", "tekura": "monk"}
KEYWORDS = ["Mnemosyne", "wade", "denizen", "denizens", "battlerage", "curing", "serverside", "server-side", "gear", "queue", "GMCP", "CONFIG", "HONOURS",
            "balance", "equilibrium", "venom", "defence", "defense", "afflictions", "affliction", "classlead", "classleads", "ABADMIN", "COOLDOWNS",
            "CURING PRIORITY", "CURING STATUS", "rift", "stilled", "boon", "boons", "ripple", "tower", "parry", "shackle", "mass", "Elemental Lord",
            "Dragon", "Blademaster", "Tsol", "crit", "critical", "shield", "mount", "Deliverance", "canopic", "WADE STATUS", "IH DECAY", "ENEMY", "limb", "rebounding", "sileris", "paralysis", "prompt", "trigger", "GAG", "Serenade", "season", "rankings"]


class NetError(Exception):
    """The fetcher could not get an answer (timeout, DNS, a 5xx, a refusal without the API's own error body, a body that is too big): the place is kept and the next run asks again."""


class Missing(Exception):
    """The API answered with its OWN error body ("That article does not exist.", HTTP 403 or 404): a hole."""


class StateError(Exception):
    """state.json exists but cannot be read: it is never replaced by an empty one (it holds the verdicts)."""


def fetch_json(url):
    """The real fetcher: the parsed JSON, or Missing, or NetError. A fake fetcher in a test has the same contract.
    A 403 or 404 is Missing only when the body says "does not exist" (a firewall page or a server-wide 404 is a network error);
    the body is capped at MAX_BYTES; http.client errors (a cut connection, a bad status line) are network errors."""
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
            raw = r.read(MAX_BYTES + 1)
    except urllib.error.HTTPError as e:
        body = b""
        try:
            body = e.read(4096)
        except Exception:
            pass
        if e.code in (403, 404) and b"does not exist" in body:
            raise Missing("HTTP %d" % e.code)
        raise NetError("HTTP %d" % e.code)
    except (urllib.error.URLError, OSError, ValueError, http.client.HTTPException) as e:
        raise NetError("%s" % e)
    if len(raw) > MAX_BYTES:
        raise NetError("body too large")
    try:
        return json.loads(raw.decode("utf-8"))
    except ValueError:
        raise NetError("not JSON")


def atomic_write(path, text):
    """A temp file in the same folder, then a rename; on Windows a reader can hold the target for a moment, so the rename is tried again; a failed write leaves no temp file."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = "%s.tmp%d" % (path, os.getpid())
    try:
        with open(tmp, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
            f.flush()
            os.fsync(f.fileno())
        for attempt in range(6):
            try:
                os.replace(tmp, path)
                return
            except PermissionError:
                if attempt == 5:
                    raise
                time.sleep(0.05)
    except BaseException:
        try:
            os.remove(tmp)
        except OSError:
            pass
        raise


def load_json(path, default):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


_CACHE = {}


def load_json_cached(path, default):
    """For the read-only views: parsed once for each (modification time, size) of the file."""
    try:
        st = os.stat(path)
    except OSError:
        return default
    key = (st.st_mtime_ns, st.st_size)
    hit = _CACHE.get(path)
    if hit and hit[0] == key:
        return hit[1]
    val = load_json(path, default)
    _CACHE[path] = (key, val)
    return val


def state_path(out):
    return os.path.join(out, "state.json")


def load_state(out):
    """state.json for a WRITER: {} when there is none; StateError when it exists and does not read (it is never replaced by {})."""
    last = None
    for _attempt in range(4):
        try:
            with open(state_path(out), encoding="utf-8") as f:
                d = json.load(f)
        except FileNotFoundError:
            return {}
        except ValueError as e:
            raise StateError("state.json is not valid JSON (%s); it is left as it is" % e)
        except OSError as e:
            last = e
            time.sleep(0.05)
            continue
        if not isinstance(d, dict):
            raise StateError("state.json is not a JSON object; it is left as it is")
        return d
    raise StateError("state.json cannot be read (%s); it is left as it is" % last)


def state_view(out):
    """state.json for a READER (the page, find, status): {} when it does not read."""
    d = load_json_cached(state_path(out), {})
    return d if isinstance(d, dict) else {}


class Lock:
    """A lock file in the news folder around one read-modify-write of state.json (held for milliseconds, never during a request). A lock older than 120 s is stale."""

    def __init__(self, out, wait=5.0):
        self.path = os.path.join(out, ".lock")
        self.wait = wait

    def __enter__(self):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        end = time.time() + self.wait
        while True:
            try:
                fd = os.open(self.path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                os.close(fd)
                return self
            except FileExistsError:
                try:
                    if time.time() - os.path.getmtime(self.path) > 120:
                        os.remove(self.path)
                        continue
                except OSError:
                    pass
                if time.time() > end:
                    raise StateError("the news folder is locked by another run (%s)" % self.path)
                time.sleep(0.05)

    def __exit__(self, *a):
        try:
            os.remove(self.path)
        except OSError:
            pass


def modify_state(out, fn):
    """Under the lock: read state.json again (a settle may have written since), apply fn, write. Raises StateError rather than replace an unreadable file."""
    with Lock(out):
        st = load_state(out)
        fn(st)
        atomic_write(state_path(out), json.dumps(st, indent=1, sort_keys=True))
        return st


def post_path(out, section, pid):
    return os.path.join(out, "posts", "%s_%d.json" % (section, pid))


def held(out, section):
    """The ids held on disk for a section: a post file counts only when it reads back as a post (an empty or cut file is fetched again)."""
    ids = set()
    for p in glob.glob(os.path.join(out, "posts", section + "_*.json")):
        m = re.match(re.escape(section) + r"_(\d+)\.json$", os.path.basename(p))
        if m and read_post(out, section, int(m.group(1))) is not None:
            ids.add(int(m.group(1)))
    return ids


def read_post(out, section, pid):
    d = load_json(post_path(out, section, pid), None)
    if isinstance(d, dict) and isinstance(d.get("post"), dict):
        d = d["post"]
    return d if isinstance(d, dict) and "message" in d else None


def safe_int(v, default=0):
    try:
        return int(v)
    except (TypeError, ValueError, OverflowError):
        return default


def totals_of(obj):
    """{section key: total} from news.json (a list of {"total", "name"})."""
    res = {}
    for row in obj if isinstance(obj, list) else []:
        if isinstance(row, dict) and isinstance(row.get("total"), int):
            res[str(row.get("name", "")).lower()] = row["total"]
    return res


def update(out, now=None, fetcher=None, sleep=time.sleep, force=False, max_posts=None, backfill=False, deadline=None, clock=time.monotonic):
    """One run. Returns {"ran", "new": [(section, id)], "errors": [...], "holes": [...], "why"}. Never raises for a network fault.
    backfill: every post of Changes and Classleads from id 1 (newest first), the ones that never existed noted in `gone`; a manual run (it ignores the hour).
    deadline: seconds for the whole call (the hook in wade_report passes it); every request, a hit or a miss, spends the budget of max_posts."""
    now = time.time() if now is None else now
    fetcher = fetcher or fetch_json
    if max_posts is None:
        max_posts = BACKFILL_MAX if backfill else MAX_POSTS
    os.makedirs(os.path.join(out, "posts"), exist_ok=True)
    res = {"ran": False, "new": [], "errors": [], "holes": [], "why": ""}
    try:
        state = load_state(out)
    except StateError as e:
        res["errors"].append(str(e))
        res["why"] = "state.json does not read: nothing was fetched and nothing was written"
        return res
    if not force and not backfill and now - state.get("call_at", 0) < INTERVAL:
        res["why"] = "the last call set was %d min ago (one an hour)" % ((now - state.get("call_at", 0)) // 60)
        return res
    try:
        modify_state(out, lambda st: st.__setitem__("call_at", now))   # saved before the first request: a failing run is not repeated every 15 minutes
    except StateError as e:
        res["errors"].append(str(e))
        return res
    res["ran"] = True
    t0 = clock()
    holes = state.get("holes") or {}
    gone = state.get("gone") or {}
    prev_totals = state.get("totals") or {}
    totals_ok = dict(prev_totals)
    budget = max_posts
    calls = 0
    over = False
    totals = {}
    try:
        try:
            totals = totals_of(fetcher(API + "/news.json"))
            if not totals:
                res["errors"].append("news.json: no section totals")
        except (NetError, Missing) as e:
            totals = {}
            res["errors"].append("news.json: %s" % e)
        calls = 1                                  # the pause before the first post counts the news.json request
        for sec in (LINE_BOARDS if backfill else SECTIONS):
            if over or budget <= 0:
                break
            total = totals.get(sec)
            if total is None:
                if totals:
                    res["errors"].append("%s: no total in news.json" % sec)
                continue
            if isinstance(total, bool) or not isinstance(total, int) or total < 1 or total > MAX_TOTAL:
                res["errors"].append("%s: the total %r is not believable (1..%d)" % (sec, total, MAX_TOTAL))
                continue
            if total < safe_int(prev_totals.get(sec)):
                res["errors"].append("%s: the total shrank from %s to %d (a post was deleted or renumbered); not followed, look by hand" % (sec, prev_totals.get(sec), total))
                continue
            totals_ok[sec] = total
            have = held(out, sec)
            if backfill:
                skip = have | set(int(i) for i in gone.get(sec, []))
                want = (i for i in range(total, 0, -1) if i not in skip)
            else:
                known = set(int(i) for i in holes.get(sec, {}))
                # the holes in rotation: the fewest tries first, so a sixth hole is asked too
                retry = sorted((i for i in known if i <= total and i not in have and i >= FIRST[sec]), key=lambda i: (holes[sec].get(str(i), 0), i))[:MAX_HOLES]
                want = itertools.chain(retry, (i for i in range(FIRST[sec], total + 1) if i not in have and i not in known))
            for pid in want:
                if budget <= 0:
                    break
                if deadline is not None and clock() - t0 > deadline:
                    res["errors"].append("time limit of %d s reached; the next run goes on" % deadline)
                    over = True
                    break
                if calls:
                    sleep(PAUSE)
                calls += 1
                budget -= 1                         # every request spends the budget, a miss as well as a post
                try:
                    obj = fetcher("%s/news/%s/%d.json" % (API, sec, pid))
                except Missing:
                    if pid < FIRST[sec]:
                        gone.setdefault(sec, [])
                        if pid not in gone[sec]:
                            gone[sec].append(pid)
                        continue
                    h = holes.setdefault(sec, {})
                    h[str(pid)] = h.get(str(pid), 0) + 1
                    res["holes"].append("%s %d" % (sec, pid))
                    continue
                except NetError as e:
                    res["errors"].append("%s %d: %s" % (sec, pid, e))
                    break                                              # the section stops here; the next run asks for this id again
                post = obj.get("post") if isinstance(obj, dict) else None
                if not isinstance(post, dict) or "message" not in post:
                    res["errors"].append("%s %d: no post in the answer" % (sec, pid))
                    break
                post = dict(post)
                post.setdefault("section", sec)
                post.setdefault("id", pid)
                atomic_write(post_path(out, sec, pid), json.dumps(post, ensure_ascii=False, indent=1, sort_keys=True))
                holes.get(sec, {}).pop(str(pid), None)
                res["new"].append((sec, pid))
    except Exception as e:                          # whatever a fetcher raises: stated, never thrown at the caller
        res["errors"].append("unexpected: %s: %s" % (type(e).__name__, e))

    # What is not read yet, for each section, also one that this run never reached. It is no error: the next run goes on.
    unread = {}
    for sec in SECTIONS:
        total = totals.get(sec)
        if isinstance(total, bool) or not isinstance(total, int) or not 1 <= total <= MAX_TOTAL:
            total = safe_int(prev_totals.get(sec))
        if total >= FIRST[sec]:
            have = held(out, sec)
            n = sum(1 for i in range(FIRST[sec], total + 1) if i not in have and str(i) not in holes.get(sec, {}))
            if n:
                unread[sec] = n
    res["unread"] = unread

    def fin(st):
        st["unread"] = unread
        st["holes"] = {k: v for k, v in holes.items() if v}
        st["gone"] = {k: sorted(v) for k, v in gone.items() if v}
        st["errors"] = res["errors"]
        st["totals"] = totals_ok
        if res["new"]:
            st["last_new"] = [("%s %d" % n) for n in res["new"]][:40]
        if res["new"] or not res["errors"]:
            st["ok_at"] = now
    try:
        modify_state(out, fin)
    except StateError as e:
        res["errors"].append(str(e))
    if backfill:
        res["left"] = {s: sum(1 for i in range(1, totals_ok.get(s, 0) + 1) if i not in held(out, s) and i not in gone.get(s, [])) for s in LINE_BOARDS if s in totals_ok}
    render(out, now)
    return res


def read_text(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


_VOCAB = {}


def vocabulary(root=ROOT):
    if root not in _VOCAB:
        _VOCAB[root] = _vocabulary(root)
    return _VOCAB[root]


def _vocabulary(root=ROOT):
    """[(term, kind, compiled regex)] read from the tree. kind: skill, ability, boon, word."""
    terms = {}

    def add(term, kind, rx):
        terms.setdefault(term, (kind, re.compile(rx)))

    scripts = os.path.join(root, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts")
    pages = sorted({page for d, page in CLASS_DIRS.items() if os.path.isdir(os.path.join(scripts, d))})
    abil = load_json(os.path.join(root, "kb", "classes", "abilities.json"), {})
    skills = set()
    for page in pages:
        for m in re.finditer(r"^## ([A-Za-z]+) \(\d+ abilities\)", read_text(os.path.join(root, "kb", "classes", page + ".md")), re.M):
            skills.add(m.group(1))
    for sk in sorted(skills):
        add(sk, "skill", r"\b%s\b" % re.escape(sk))
        for a in (abil.get(sk) or {}).get("abilities", []):
            name = (a.get("skill") or "").strip()
            if len(name) < 4 or name in terms:
                continue
            if " " in name:
                add(name, "ability", r"(?i)\b%s\b" % re.escape(name))
            else:
                add(name, "ability", r"\b%s\b" % re.escape(name.upper()))
    seed = read_text(os.path.join(root, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "mnemosyne", "010_Boon_Seed.lua"))
    for m in re.finditer(r'^\s*\["([^"]+)"\]\s*=\s*\{\s*description', seed, re.M):
        name = m.group(1)
        if " " in name or "'" in name or "-" in name:
            add(name, "boon", r"(?i)\b%s\b" % re.escape(name))
        elif len(name) >= 5:
            add(name, "boon", r"\b%s\b" % re.escape(name))
    for w in KEYWORDS:
        if w not in terms:
            add(w, "word", (r"\b%s\b" % re.escape(w)) if w.isupper() else (r"(?i)\b%ss?\b" % re.escape(w)))
    return [(t, k, rx) for t, (k, rx) in sorted(terms.items())]


def lines_of(post):
    return [ln.strip() for ln in str(post.get("message", "")).replace("\r", "").split("\n") if ln.strip()]


def stats(posts, vocab):
    """{term: number of posts that it hits}"""
    hit = {}
    for p in posts:
        seen = set()
        for ln in lines_of(p):
            for t, _k, rx in vocab:
                if rx.search(ln):
                    seen.add(t)
        for t in seen:
            hit[t] = hit.get(t, 0) + 1
    return hit


def drop_noise(vocab, posts):
    if len(posts) < NOISY_MIN:
        return vocab
    hit = stats(posts, vocab)
    return [v for v in vocab if hit.get(v[0], 0) <= NOISY_SHARE * len(posts)]


def triage(post, vocab):
    """[(line, [terms])] for the lines that touch our vocabulary."""
    out = []
    for ln in lines_of(post):
        ts = [t for t, _k, rx in vocab if rx.search(ln)]
        if ts:
            out.append((ln, ts))
    return out


def all_posts(out):
    res = []
    for sec in SECTIONS:
        for pid in sorted(held(out, sec)):
            p = read_post(out, sec, pid)
            if p:
                res.append((sec, pid, p))
    return res


# --------------------------------------------------------------------------- the lines of a post, and their verdicts
# The maintainer, 2026-12-15: "Every post in changes and classleads will touch our system in some form or fashion. PvP or PvE."
# So a post of those two boards is owed work, line by line: no relevance filter, no "no match" class. Each change line gets one verdict.
VERDICTS = ("code-wrong", "code-right", "no-code", "check-live")
BOILER = [re.compile(p, re.I) for p in (
    r"^it is \w+, the \d+\w* of \w+, and the following changes have been implemented:?$", r"^published by my decree\b", r"^penned by my hand\b",
    r"^enjoy!?$", r"^more changes[.!]?$", r"^-{3,}$|^={3,}$")]


def items_of(post):
    """[(n, heading, text)]: the change lines of a post, numbered from 1. A line followed by a row of dashes is a heading (context, not an item);
    the framing lines (date line, `Published by`, `Penned by`, `Enjoy!`) are not items. A post with no item at all is one item (its whole text)."""
    raw = [ln.rstrip() for ln in str(post.get("message", "")).replace("\r", "").split("\n")]
    out, heading, i = [], "", 0
    lines = [ln.strip() for ln in raw]
    while i < len(lines):
        ln = lines[i]
        i += 1
        if not ln:
            continue
        nxt = lines[i] if i < len(lines) else ""
        if re.match(r"^-{3,}$", nxt) and not re.match(r"^[-*]", ln) and len(ln) <= 40 and not ln.endswith((".", ":", "!", "?")):
            heading = ln
            continue
        if any(b.match(ln) for b in BOILER):
            continue
        text = re.sub(r"^[-*\u2022]\s*", "", ln).strip()
        if text:
            out.append((len(out) + 1, heading, text))
    if not out:
        txt = " ".join(lines).strip()
        out = [(1, "", txt or "(empty post)")]
    return out


def seed_data():
    d = load_json_cached(SETTLED_FILE, {})
    return d if isinstance(d, dict) else {}


def parse_verdict(text):
    """'verdict: note' -> (verdict, note); ValueError when the verdict is not one of VERDICTS or the note is empty."""
    m = re.match(r"^\s*([a-z-]+)\s*:\s*(.+?)\s*$", str(text), re.S)
    if not m or m.group(1) not in VERDICTS:
        raise ValueError("the verdict must read `<verdict>: <note>` with the verdict one of %s" % ", ".join(VERDICTS))
    return m.group(1), m.group(2)


def line_verdicts(out, section, pid):
    """{n: (verdict, note, by)} from the tracked seed file, then the state of this folder (it wins)."""
    key = "%s:%d" % (section, pid)
    res = {}
    for n, text in ((seed_data().get("lines") or {}).get(key) or {}).items():
        try:
            v, note = parse_verdict(text)
            res[int(n)] = (v, note, "docs/news-settled.json")
        except ValueError:
            pass
    for n, rec in ((state_view(out).get("lines") or {}).get(key) or {}).items():
        if isinstance(rec, dict) and rec.get("v") in VERDICTS:
            res[int(n)] = (rec["v"], rec.get("note", ""), "state")
    return res


def post_settled(out, section, pid, post):
    """(settled, number of lines without a verdict). Announce: a post-level note. Changes and Classleads: every line has a verdict."""
    if section not in LINE_BOARDS:
        key = "%s:%d" % (section, pid)
        done = key in (seed_data().get("posts") or {}) or key in (state_view(out).get("settled") or {})
        return done, 0 if done else 1
    items = items_of(post)
    have = line_verdicts(out, section, pid)
    missing = sum(1 for n, _h, _t in items if n not in have)
    return missing == 0, missing


def is_old(section, pid):
    return section in LINE_BOARDS and pid < FIRST[section]


def unsettled(out, old=False):
    """[(section, id, post)] owed work: Announce not settled, Changes and Classleads with a line lacking a verdict. old=True: the posts from before FIRST[section]
    (they start as `old: not judged` and are only counted)."""
    res = []
    for s, i, p in all_posts(out):
        if is_old(s, i) != old:
            continue
        if not post_settled(out, s, i, p)[0]:
            res.append((s, i, p))
    return res


def oneline(x, n=300):
    """Game text in the page: one line, no code fence and no comment opener that could swallow the posts below it."""
    t = re.sub(r"\s+", " ", str(x)).strip().replace("```", "'" * 3).replace("<!--", "<!-")
    return t[:n]


def stamp(t):
    try:
        return time.strftime("%Y-%m-%d", time.gmtime(int(t)))
    except (TypeError, ValueError, OverflowError):
        return "?"


# --------------------------------------------------------------------------- the go-live tracker (classleads that were coming)
GOLIVE_NAME = re.compile(r"^\((\d+)\):")      # a change line of a post that names a classlead report: "(207): New ability: OVERLOAD."


def named_ids(out):
    """{report id: [("classleads 178 line 3", "2026-10-23"), ...]}: the change lines of the held Classleads and Changes posts that name a
    classlead report, with the day of the post ("" when the post has no readable date)."""
    named = {}
    for s, i, p in all_posts(out):
        if s not in LINE_BOARDS:
            continue
        day = stamp(p.get("date"))
        for n, _h, t in items_of(p):
            m = GOLIVE_NAME.match(t)
            if m:
                named.setdefault(int(m.group(1)), []).append(("%s %d line %d" % (s, i, n), "" if day == "?" else day))
    return named


def went_live(out, data=None):
    """[dict]: the classlead reports that we judged as pending, that are live (status Finalised, or named by a held post dated on or after
    the day we judged them) and have no done_in (kb_classleads.went_live). `data` is kb_classleads.load_all() (a test passes its own)."""
    import kb_classleads as kc
    return kc.went_live(data if data is not None else kc.load_all(), named_ids(out))


def golive_items(out):
    """The went_live dicts; None when the classlead data cannot be read (never raises)."""
    try:
        return went_live(out)
    except Exception:
        return None


def golive_lines(out):
    """The `WENT LIVE: ...` lines; None when the classlead data cannot be read."""
    items = golive_items(out)
    if items is None:
        return None
    import kb_classleads as kc
    return [kc.went_live_line(w) for w in items]


def golive_labels(items):
    import kb_classleads as kc
    return "; ".join(kc.went_live_label(w) for w in items)


def unread_text(state):
    """"15 posts of changes not read yet, ..." from state.json, or "" when every post is read."""
    rows = state.get("unread") if isinstance(state, dict) else None
    return ", ".join("%d post%s of %s not read yet" % (n, "" if n == 1 else "s", s) for s, n in sorted(rows.items()) if n) if isinstance(rows, dict) else ""


def render(out, now=None, vocab=None):
    """Write <out>/news.md. Returns the number of posts owed work."""
    now = time.time() if now is None else now
    posts = all_posts(out)
    vocab = vocab if vocab is not None else drop_noise(vocabulary(), [p for _s, _i, p in posts])
    todo = sorted(unsettled(out), key=lambda r: (-safe_int(r[2].get("date")), r[0], -r[1]))
    old = unsettled(out, old=True)
    state = state_view(out)
    owed = sum(post_settled(out, s, i, p)[1] for s, i, p in todo if s in LINE_BOARDS)
    lines = ["# Game news that is owed work (%d posts, %d change lines without a verdict)" % (len(todo), owed), "",
             "Written %s. Newest first. **Changes and Classleads: every post touches our system, PvP or PvE (the maintainer, 2026-12-15), so every line is judged, "
             "one verdict each:** `code-wrong`, `code-right`, `no-code` (the reason: what it means for our play, or that no part of LEVI reads it), `check-live`. "
             "`python -B tools/news_watch.py settle changes <id> <line|3-5|all> \"<verdict>: <note>\" --out <this folder>`. A post is settled when each line has one. "
             "Announce: one note for the post (`settle announce <id> \"<note>\"`); the vocabulary hints `[...]` are only a hint there and a sort cue on the lines." % time.strftime("%Y-%m-%d %H:%M", time.localtime(now)), ""]
    live = golive_lines(out)
    if live is None:
        lines += ["Classlead go-live: UNKNOWN (kb_classleads could not be read).", ""]
    elif live:
        lines += ["## Classlead reports that went live and are not shipped (%d)" % len(live), "",
                  "The PM session ships each one on its day (kb/classleads/README.md, `Shipping a coming change`); a verdict with `done_in` leaves this list.", ""]
        lines += ["- **%s**" % oneline(x, 900) for x in live] + [""]
    if old:
        lines += ["old: not judged: %d posts from before the first judged post (%s) are held and not listed." % (
            len(old), ", ".join("%s 1-%d" % (s, FIRST[s] - 1) for s in LINE_BOARDS)), ""]
    if state.get("errors"):
        lines += ["Last run, stated errors (the next run asks again): " + "; ".join(oneline(e, 200) for e in state["errors"][:6]), ""]
    if unread_text(state):
        lines += ["**%s** (the next run goes on)." % unread_text(state), ""]
    if state.get("holes"):
        lines += ["Holes (ids the API says do not exist, asked again each run): " + ", ".join(
            "%s %s (x%d)" % (s, i, n) for s, h in sorted(state["holes"].items()) for i, n in sorted(h.items())), ""]
    for s, i, p in todo:
        lines.append("## %s %d, %s: %s" % (s, i, stamp(p.get("date")), oneline(p.get("subject", ""), 160)))
        lines.append("")
        if s in LINE_BOARDS:
            have = line_verdicts(out, s, i)
            items = items_of(p)
            hinted = [n for n, _h, t in items if any(rx.search(t) for _t, _k, rx in vocab)]
            lines.append("%d lines, %d judged%s." % (len(items), len(have), ("; vocabulary hints on lines " + ", ".join(map(str, hinted))) if hinted else ""))
            lines.append("")
            for n, h, t in items:
                tag = "[%s]" % have[n][0] if n in have else "[ ]"
                hint = [x for x, _k, rx in vocab if rx.search(t)]
                lines.append("%d. %s %s%s%s" % (n, tag, ("(%s) " % oneline(h, 60)) if h else "", oneline(t, 300), ("  {%s}" % ", ".join(hint[:4])) if hint else ""))
            lines.append("")
        else:
            hits = triage(p, vocab)
            if not hits:
                lines += ["No line touches our vocabulary (a hint only).", ""]
                continue
            for ln, ts in hits[:MAX_LINES]:
                lines.append("- %s  [%s]" % (oneline(ln.lstrip("-* ").strip(), 240), ", ".join(ts[:4])))
            if len(hits) > MAX_LINES:
                lines.append("- (+%d more lines)" % (len(hits) - MAX_LINES))
            lines.append("")
    atomic_write(os.path.join(out, "news.md"), "\n".join(lines))
    return len(todo)


def expand_lines(spec, n_items):
    """'all', '3', '3-5', '1,4,7-8' -> sorted line numbers; ValueError for a number that the post does not have."""
    spec = str(spec).strip().lower()
    if spec == "all":
        return list(range(1, n_items + 1))
    res = set()
    for part in spec.split(","):
        m = re.match(r"^(\d+)(?:-(\d+))?$", part.strip())
        if not m:
            raise ValueError("a line is a number, a range 3-5, a list 1,4,7 or all")
        a, b = int(m.group(1)), int(m.group(2) or m.group(1))
        res.update(range(a, b + 1))
    if not res or min(res) < 1 or max(res) > n_items:
        raise ValueError("the post has lines 1-%d" % n_items)
    return sorted(res)


def settle(out, section, pid, *args, now=None):
    """Announce: settle(out, "announce", 5871, "<note>"). Changes and Classleads: settle(out, "changes", 463, "<line|3-5|all>", "<verdict>: <note>")."""
    if section not in SECTIONS:
        raise ValueError("section must be one of %s" % ", ".join(SECTIONS))
    post = read_post(out, section, pid)
    if not post:
        raise ValueError("%s %d is not held in %s" % (section, pid, out))
    at = time.time() if now is None else now
    if section in LINE_BOARDS:
        if len(args) != 2:
            raise ValueError('a line settle is: settle %s %d <line|3-5|all> "<verdict>: <note>"' % (section, pid))
        nums = expand_lines(args[0], len(items_of(post)))
        verdict, note = parse_verdict(args[1])

        def put(state):
            rows = state.setdefault("lines", {}).setdefault("%s:%d" % (section, pid), {})
            for n in nums:
                rows[str(n)] = {"v": verdict, "note": note, "at": at}
    else:
        if len(args) != 1 or not str(args[0]).strip():
            raise ValueError("a settle needs a note: what was decided or filed")

        def put(state):
            state.setdefault("settled", {})["%s:%d" % (section, pid)] = {"note": str(args[0]).strip(), "at": at}
    try:
        modify_state(out, put)       # under the lock, on a fresh read: a running update cannot overwrite it, and an unreadable state.json is not replaced
    except StateError as e:
        raise ValueError(str(e))
    return render(out)


# --------------------------------------------------------------------------- the older posts (before the first judged post), one verbatim file for each board and year
RAW_DIR = os.path.join(ROOT, "kb", "raw", "announcements")
POST_MARK = "=====POST "


def old_name(section, year):
    return "old_%s_%d.txt" % (section, year)


def old_text(section, year, posts):
    """The file of one board and year: three header lines, then for each post `=====POST <section> <id> <epoch> {json of from, to, subject}` and the message unedited
    (line ends as \\n, trailing blank lines cut). Posts by id."""
    head = ("# Source: the game's news board %s, public API https://api.achaea.com/news/%s/<id>.json (fetched 2026-12-15), the posts of %d that came before the first judged post (id below %d).\n"
            "# One block for each post: the line `%s<section> <id> <epoch seconds> {from, to, subject}`, then the message field unedited.\n"
            "# Written by `python -B tools/news_watch.py old-files --write`; `old-files` without --write checks the store against these files.\n\n") % (section, section, year, FIRST[section], POST_MARK)
    out = [head]
    for p in sorted(posts, key=lambda q: safe_int(q.get("id"))):
        msg = str(p.get("message", "")).replace("\r\n", "\n").replace("\r", "\n").rstrip("\n")
        for ln in msg.split("\n"):
            if ln.startswith(POST_MARK):
                raise ValueError("%s %s holds a line that starts like a block mark" % (section, p.get("id")))
        meta = json.dumps({"from": p.get("from", ""), "to": p.get("to", ""), "subject": p.get("subject", "")}, ensure_ascii=False, sort_keys=True)
        out.append("%s%s %d %d %s\n%s\n\n" % (POST_MARK, section, safe_int(p.get("id")), safe_int(p.get("date")), meta, msg))
    return "".join(out)


def parse_old_text(text):
    """[post dicts] from the text of one old file (the inverse of old_text)."""
    posts, cur = [], None
    for ln in text.replace("\r\n", "\n").split("\n"):
        if ln.startswith(POST_MARK):
            if cur:
                posts.append(cur)
            m = re.match(r"^=====POST (\w+) (\d+) (-?\d+) (\{.*\})$", ln)
            if not m:
                raise ValueError("a block mark that does not read: %s" % ln[:80])
            meta = json.loads(m.group(4))
            cur = {"section": m.group(1), "id": int(m.group(2)), "date": int(m.group(3)), "from": meta.get("from", ""), "to": meta.get("to", ""), "subject": meta.get("subject", ""), "_lines": []}
        elif cur is not None:
            cur["_lines"].append(ln)
    if cur:
        posts.append(cur)
    for p in posts:
        p["message"] = "\n".join(p.pop("_lines")).rstrip("\n")
    return posts


def old_posts(raw_dir=None):
    """{(section, id): post} from every old_*.txt of kb/raw/announcements: the older posts, with no store."""
    res = {}
    for path in sorted(glob.glob(os.path.join(raw_dir or RAW_DIR, "old_*_*.txt"))):
        with open(path, encoding="utf-8") as f:
            for p in parse_old_text(f.read()):
                res[(p["section"], p["id"])] = p
    return res


def old_files_from_store(out):
    """{file name: text} for the posts of the store that are older than the first judged post."""
    groups = {}
    for s, i, p in all_posts(out):
        if is_old(s, i):
            year = time.gmtime(safe_int(p.get("date"))).tm_year
            groups.setdefault((s, year), []).append(p)
    return {old_name(s, y): old_text(s, y, ps) for (s, y), ps in sorted(groups.items())}


def old_files_check(out, raw_dir=None, write=False):
    """[differences] between the store and the files; with write=True the files are written (and the list says what changed)."""
    raw_dir = raw_dir or RAW_DIR
    diffs = []
    want = old_files_from_store(out)
    for name, text in want.items():
        path = os.path.join(raw_dir, name)
        have = None
        if os.path.exists(path):
            with open(path, encoding="utf-8", newline="") as f:
                have = f.read().replace("\r\n", "\n")
        if have != text:
            diffs.append("%s %s" % (name, "is missing" if have is None else "differs from the store"))
            if write:
                atomic_write(path, text)
    on_disk = {os.path.basename(p) for p in glob.glob(os.path.join(raw_dir, "old_*_*.txt"))}
    for name in sorted(on_disk - set(want)):
        diffs.append("%s has no posts in the store" % name)
    return diffs


def find(out, words, limit=40, sections=SECTIONS):
    """What did the developers change about X, and when: every line (all held posts) that holds ALL the words (case-insensitive),
    newest first. Returns [(section, id, date, n, line, verdict or None)]."""
    ws = [w.lower() for w in words if w.strip()]
    res = []
    if not ws:
        return res
    posts = list(all_posts(out))
    seen = {(s, i) for s, i, _p in posts}
    posts += [(s, i, p) for (s, i), p in sorted(old_posts().items()) if (s, i) not in seen]        # the older posts need no store
    for s, i, p in posts:
        if s not in sections:
            continue
        have = line_verdicts(out, s, i) if s in LINE_BOARDS else {}
        subj = str(p.get("subject", "")).lower()
        for n, h, t in items_of(p):
            hay = ("%s %s %s" % (h, t, subj)).lower()
            if all(w in hay for w in ws):
                res.append((s, i, safe_int(p.get("date")), n, ("(%s) " % h if h else "") + t, have.get(n, (None,))[0]))
    res.sort(key=lambda r: (-r[2], r[0], -r[1], r[3]))
    return res[:limit] if limit else res


def raw_items(raw_dir, section, pid):
    """The items of the filed raw text kb/raw/announcements/<section>_<id>_<date>.txt (the header lines `# ...` and the blank line after them are not the message)."""
    for p in sorted(glob.glob(os.path.join(raw_dir, "%s_%d_*.txt" % (section, pid)))):
        with open(p, encoding="utf-8") as f:
            text = f.read().replace("\r\n", "\n")
        head, _, body = text.partition("\n\n")
        if not head.startswith("# Source:"):
            body = text
        return items_of({"message": body}), os.path.basename(p)
    return None, None


def cell(x, n=None):
    """A table cell: one line, `|` escaped, `<` and `>` as entities (the game's `<amount>` is not an HTML tag)."""
    t = oneline(x, 100000 if n is None else n)
    return t.replace("|", "\\|").replace("<", "&lt;").replace(">", "&gt;")


def lines_md(raw_dir=None, seed=None):
    """The table of every judged line, from the filed raw texts and docs/news-settled.json (the page kb/changes/2026-12-15_news-since-october.md holds it between two markers)."""
    raw_dir = raw_dir or os.path.join(ROOT, "kb", "raw", "announcements")
    seed = (seed if seed is not None else seed_data()).get("lines") or {}
    rows = ["| Post, line | The line (game text) | Verdict | Why |", "|---|---|---|---|"]
    for key in sorted(seed, key=lambda k: (k.split(":")[0], int(k.split(":")[1]))):
        sec, pid = key.split(":")[0], int(key.split(":")[1])
        items, _name = raw_items(raw_dir, sec, pid)
        for n, h, t in (items or []):
            text = seed[key].get(str(n))
            if text is None:
                rows.append("| %s %d #%d | %s | **MISSING** | |" % (sec, pid, n, cell(t, 110)))
                continue
            v, note = parse_verdict(text)
            rows.append("| %s %d #%d | %s | %s | %s |" % (sec, pid, n, cell(("(%s) " % h if h else "") + t, 110) + ("..." if len(t) > 110 else ""), v, cell(note)))
    return "\n".join(rows)


def status_line(out):
    state = state_view(out)
    have = {s: held(out, s) for s in SECTIONS}
    todo = unsettled(out)
    owed = sum(post_settled(out, s, i, p)[1] for s, i, p in todo if s in LINE_BOARDS)
    ok = state.get("ok_at")
    live = golive_items(out)
    return "news: %s; %d posts owed (%d change lines without a verdict); %d old not judged; last good run %s; %serrors: %s; holes: %s; WENT LIVE, not shipped: %s" % (
        ", ".join("%s %s" % (s, ("to %d (%d held)" % (max(v), len(v))) if v else "none") for s, v in have.items()), len(todo), owed, len(unsettled(out, old=True)),
        time.strftime("%Y-%m-%d %H:%M", time.localtime(ok)) if ok else "never",
        unread_text(state) + "; " if unread_text(state) else "", "; ".join(state.get("errors") or []) or "none", sum(len(v) for v in (state.get("holes") or {}).values()),
        "UNKNOWN" if live is None else ("%d (%s)" % (len(live), golive_labels(live)) if live else "0"))


def weekly_line(out):
    """One line for the weekly page; never raises."""
    try:
        if not os.path.isdir(out):
            return "News posts not settled: UNKNOWN (the news watcher has not run yet: no %s)." % out.replace("\\", "/")
        todo = unsettled(out)
        owed = sum(post_settled(out, s, i, p)[1] for s, i, p in todo if s in LINE_BOARDS)
        live = golive_items(out)
        tail = " Classleads that went live and are not shipped: UNKNOWN." if live is None else (
            " Classleads that went live and are not shipped: %d (%s)." % (len(live), golive_labels(live)) if live else " Classleads that went live and are not shipped: 0.")
        return "News posts not settled: %d (%d change lines without a verdict; %s)." % (len(todo), owed, os.path.join(out, "news.md").replace("\\", "/")) + tail
    except Exception:
        return "News posts not settled: UNKNOWN (the news folder could not be read)."


def log(out_root, text):
    try:
        with open(os.path.join(out_root, "auto.log"), "a", encoding="utf-8") as f:
            f.write("news_watch: %s\n" % re.sub(r"\s+", " ", text)[:400])
    except OSError:
        pass


def after_import(out_root, now=None, fetcher=None, sleep=time.sleep):
    """From wade_report.run and the light branch of `wade_report.py auto` (the 15-minute task), in its own try: never stops the report. The news live in <out_root>/news.
    The environment variable LEVI_NEWS_OFF=1 turns it off (the tests of the wade report set it: they must never call the API)."""
    if os.environ.get("LEVI_NEWS_OFF"):
        return None
    try:
        r = update(os.path.join(out_root, "news"), now=now, fetcher=fetcher, sleep=sleep, deadline=HOOK_SECONDS)
        if r["ran"]:
            log(out_root, "%d new posts%s%s%s" % (len(r["new"]), ("; holes " + ", ".join(r["holes"])) if r["holes"] else "",
                                                   ("; errors " + "; ".join(r["errors"][:3])) if r["errors"] else "",
                                                   "; " + unread_text(r) if unread_text(r) else ""))
        return r
    except Exception:
        import traceback
        log(out_root, "the news step broke: " + traceback.format_exc()[-500:])
        return None


def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")      # a Windows console is not UTF-8: a game word must not crash `find`
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", choices=["update", "status", "settle", "find", "noise", "lines-md", "old-files"])
    ap.add_argument("args", nargs="*")
    ap.add_argument("--out", required=False, help="the news folder (never the live .wades folder in a trial run)")
    ap.add_argument("--force", action="store_true", help="ignore the one-call-set-an-hour limit")
    ap.add_argument("--backfill", action="store_true", help="update: all posts of Changes and Classleads from id 1, resumable (about 0.5 s a post)")
    ap.add_argument("--posts", help="noise: a folder of <section>_<id>.json files")
    ap.add_argument("--limit", type=int, default=40, help="find: the most lines to print (0 = all)")
    ap.add_argument("--board", choices=SECTIONS, help="find: one board only")
    ap.add_argument("--write", action="store_true", help="old-files: write the files (without it: only compare the store with them)")
    a = ap.parse_args(argv)
    if a.command == "lines-md":
        print(lines_md())
        return 0
    if a.command == "noise":
        folder = a.posts or (os.path.join(a.out, "posts") if a.out else None)
        if not folder:
            ap.error("noise needs --posts <folder> or --out <dir>")
        posts = []
        for p in sorted(glob.glob(os.path.join(folder, "*.json"))):
            d = load_json(p, None)
            d = d.get("post", d) if isinstance(d, dict) else None
            if isinstance(d, dict) and "message" in d:
                posts.append(d)
        vocab = vocabulary()
        hit = stats(posts, vocab)
        limit = NOISY_SHARE * len(posts) if len(posts) >= NOISY_MIN else len(posts) + 1
        print("%d terms, %d posts; a term hitting more than %.0f posts is dropped" % (len(vocab), len(posts), limit))
        for t, n in sorted(hit.items(), key=lambda x: -x[1])[:40]:
            print("%3d %s%s" % (n, t, "   DROPPED" if n > limit else ""))
        return 0
    if not a.out and a.command != "find":
        ap.error("--out <dir> is required")
    if a.command == "find" and not a.out:
        a.out = os.path.join(ROOT, ".tmp", "no-store")          # no store: the older posts of kb/raw/announcements/old_*.txt are still searched
    if a.command == "update":
        r = update(a.out, force=a.force, backfill=a.backfill)
        print("ran: %s; new: %d; holes: %s; errors: %s%s%s" % (r["ran"], len(r["new"]), r["holes"] or "none", r["errors"] or "none",
                                                              ("; " + r["why"]) if r["why"] else "", ("; still to fetch: %s" % r["left"]) if "left" in r else ""))
        print(status_line(a.out))
        return 0
    if a.command == "status":
        print(status_line(a.out))
        return 0
    if a.command == "old-files":
        diffs = old_files_check(a.out, write=a.write)
        print("\n".join(diffs) if diffs else "the store and kb/raw/announcements/old_*.txt agree")
        return 1 if diffs and not a.write else 0
    if a.command == "find":
        if not a.args:
            ap.error("find <words...>")
        rows = find(a.out, a.args, limit=a.limit, sections=(a.board,) if a.board else SECTIONS)
        for s, i, d, n, t, v in rows:
            print("%s %d (%s) #%d [%s] %s" % (s, i, stamp(d), n, v or "-", t[:260]))
        print("%d lines" % len(rows))
        return 0
    try:
        if len(a.args) < 3:
            ap.error('settle announce <id> "<note>"   or   settle changes|classleads <id> <line|3-5|all> "<verdict>: <note>"')
        n = settle(a.out, a.args[0], int(a.args[1]), *a.args[2:])
    except ValueError as e:
        print("settle refused: %s" % e)
        return 2
    print("settled %s %s; %d posts still owed" % (a.args[0], a.args[1], n))
    return 0


if __name__ == "__main__":
    sys.exit(main())
