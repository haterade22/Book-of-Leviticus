#!/usr/bin/env python3
"""One page of everything that is going on: sessions, branches, claims, tasks, processes, versions and this computer.

The maintainer, 2026-12-24: "ensure you are tracking all systems, sessions, etc. Implement immediately and keep ongoing to ensure
we continue work as effectively and efficently as we can."

Each fact keeps its own home (the ledger, the claims, the board files, git, the process register). This tool reads them all, writes
one page, <board>/STATUS.md, and prints what needs a hand (DO) and what changed since the last run (NEW). It changes nothing else.

    python -B tools/tracker.py             write the page, print DO and NEW
    python -B tools/tracker.py --fast      the same without the process register (that part takes about 10 s)
    python -B tools/tracker.py --print     print the whole page too

Where it is described: docs/processes.md, row `tracker`. Folders: LEVI_BOARD (default: .board beside the main checkout).
A source that does not answer is a line "NOT READ", never an empty list.
"""
import argparse
import concurrent.futures
import datetime as dt
import glob
import json
import os
import re
import subprocess
import sys
import time

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import claim                                               # standard library only, like this file
import task_ledger

MINUTE, HOUR, DAY = 60, 3600, 86400
STALE_BOARD = 45 * MINUTE                                  # a session that works writes its board file at each milestone
STALE_CLAIM = 3 * HOUR
LOCK_LIMIT = 40 * MINUTE                                   # one full check and its review; a release holds both locks
LOCKS = ("full-check", "release")
IDLE = 20 * MINUTE                                         # no line in a session's transcript for this long
SEEN = 8 * HOUR                                            # a transcript older than this is no session of today
LOW_MEMORY = 1.0                                           # GB free: under it no second heavy command
LOW_DISK = 10.0
OLD_TREE = 7 * DAY                                         # an older worktree is no work of today: the ledger's audit names it
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)
NOT_SESSIONS = ("BOARD.md", "STATUS.md")
TITLE = re.compile(r'"(customTitle|aiTitle)":"((?:[^"\\]|\\.)*)"')
OF_THE_WADE_TASK = ("wade-deaths", "wade-flags", "wade-raw", "wade-weekly", "wade-strategy", "live-proof")   # `wade_report.py auto` alone does these


# ------------------------------------------------------------------------------------------------------------- the judges
def ago(seconds):
    if seconds < 90 * MINUTE:
        return "%d min" % max(0, seconds // MINUTE)
    return "%.1f h" % (seconds / HOUR) if seconds < 2 * DAY else "%d d" % (seconds // DAY)


def judge_sessions(sessions, boards, now):
    """sessions: [{id, title, at}]; boards: {file: {text, at}}. Rows and what to do."""
    rows, do = [], []
    for s in sorted(sessions, key=lambda s: -s["at"]):
        name = next((n for n, b in boards.items() if s["title"] and s["title"].lower() in b["text"].lower()), None)
        quiet = now - s["at"]
        rows.append({"title": s["title"] or s["id"][:8], "quiet": quiet, "file": name, "file_age": now - boards[name]["at"] if name else None})
        if s.get("me"):
            continue
        if name and quiet < IDLE and now - boards[name]["at"] > STALE_BOARD:
            do.append("ask \"%s\" to update .board/%s (%s old, the session works)" % (s["title"], name, ago(now - boards[name]["at"])))
        if name and quiet >= IDLE:
            do.append("\"%s\" has been quiet for %s: read .board/%s, then give it the next free row of the queue" % (s["title"], ago(quiet), name))
    return rows, do


def judge_trees(trees, now):
    """trees: [{name, branch, head, ahead, behind, dirty, new_files, at}]; `ahead` counts the commits that origin/main does not have."""
    do = []
    for t in trees:
        if t.get("main"):
            if t["behind"]:
                do.append("the main checkout is %d commits behind origin/main: fast-forward and build" % t["behind"])
            continue
        if now - t["at"] > OLD_TREE:
            continue
        if t["ahead"] == 0 and not t["dirty"] and not t["new_files"]:
            do.append("%s (%s) has nothing that main does not have: its owner can remove it" % (t["name"], t["branch"]))
        elif t["dirty"] and now - t["at"] > 3 * HOUR:
            do.append("%s (%s) has %d changed files and no commit for %s: commit or drop" % (t["name"], t["branch"], t["dirty"], ago(now - t["at"])))
    return do


def overlaps(trees):
    """{file: [branches]} for each file that two unmerged branches change where neither branch contains the other."""
    out = {}
    live = [t for t in trees if not t.get("main") and t["ahead"]]
    for i, a in enumerate(live):
        for b in live[i + 1:]:
            if a["head"] in b["commits"] or b["head"] in a["commits"]:
                continue
            own_a = a["own"].get(b["branch"], a["files"])
            own_b = b["own"].get(a["branch"], b["files"])
            for f in own_a & own_b:
                out.setdefault(f, set()).update((a["branch"], b["branch"]))
    return {f: sorted(b) for f, b in out.items()}


CLOSED = ("done", "~~", "built", "measured", "taken")


def queue_rows(board_text):
    """[(claim name, first words)] of the free rows of the board's queue table. A row that begins with one of CLOSED is not free."""
    part = board_text.split("## Queue", 1)[1] if "## Queue" in board_text else ""
    out = []
    for name, text in re.findall(r"^\| *([a-z0-9][a-z0-9_-]*) *\| *(.+?) *\|\s*$", part, re.M):
        if text.lower().lstrip("*").startswith(CLOSED):
            continue
        out.append((name, text))
    return out


def judge_claims(claims, board_text, now):
    do = []
    held = {c["key"] for c in claims}
    free = [(n, t) for n, t in queue_rows(board_text) if n not in held]
    for c in claims:
        old = now - c["at"]
        if c["key"] in LOCKS and old > LOCK_LIMIT:
            do.append("the lock %s has been held by %s for %s%s: is its run still going?"
                      % (c["key"], c["owner"], ago(old), ", %s waits" % c["waiters"] if c["waiters"] else ""))
        elif c["key"] not in LOCKS and old > STALE_CLAIM:
            do.append("claim %s of %s is %s old: still worked on?" % (c["key"], c["owner"], ago(old)))
    return free, do


def judge_tasks(tasks, messages, today):
    """tasks: [{id, title, state, p, due, next}]; messages: ids without a verdict."""
    do = []
    if messages:
        do.append("%d message(s) of the maintainer without a verdict: %s" % (len(messages), ", ".join(messages[:8])))
    for t in tasks:
        if t["due"] and t["due"] < today:
            do.append("%s is overdue since %s: %s" % (t["id"], t["due"], t["title"][:90]))
        elif t["p"] <= 1 and t["state"] == "open":
            do.append("%s (P%d) is not started: %s" % (t["id"], t["p"], t["title"][:90]))
    return do


def judge_versions(v):
    do = []
    if v["origin"] and v["build"] and v["build"] != v["origin"]:
        do.append("the local package is %s, main is %s: build it in the main checkout" % (v["build"], v["origin"]))
    elif v["build"] and v["installed"] and v["installed"] != v["build"]:
        do.append("%s is built and Mudlet still has %s: the maintainer imports it" % (v["build"], v["installed"]))
    return do


def judge_machine(m):
    do = []
    if m["memory"] is not None and m["memory"] < LOW_MEMORY:
        do.append("%.1f GB memory free: no second full check, two test files at a time" % m["memory"])
    if m["disk"] is not None and m["disk"] < LOW_DISK:
        do.append("%.0f GB disk free on C: remove old worktrees and scratch files" % m["disk"])
    return do


def judge_processes(rows):
    """What a session here can do. The page's table has every row; three kinds are no work of ours: a Windows task that the other
    computer runs (and what that task writes), a setting that only the maintainer changes, and the import (judge_versions says it)."""
    absent = {r["id"] for r in rows if "not installed" in r["evidence"]}
    skip = absent | {"game-update", "git-prepush", "hook-python-stdin"} | (set(OF_THE_WADE_TASK) if "task-wade" in absent else set())
    return ["process %s %s: %s" % (r["id"], r["status"], r["evidence"][:140]) for r in rows if r["status"] in ("FAIL", "LATE") and r["id"] not in skip]


def news(before, after):
    """What changed since the last page, as short lines. A source that did not answer keeps its old value (main), so it is no news."""
    if not before:
        return ["first page"]
    out = []
    for key, word in (("branches", "branch"), ("claims", "claim"), ("tasks", "task"), ("versions", "version")):
        old, new = before.get(key) or {}, after.get(key) or {}
        for name in sorted(set(old) | set(new)):
            if old.get(name) != new.get(name):
                out.append("%s %s: %s -> %s" % (word, name, old.get(name, "none"), new.get(name, "gone")))
    return out


# ------------------------------------------------------------------------------------------------------------ the sources
def git(args, cwd=None):
    code, out, err = task_ledger.git(args, cwd=cwd)
    if code != 0:
        raise OSError("git %s: %s" % (args[0], err[:120]))
    return out


def main_checkout():
    """The first worktree of the list is the main checkout, wherever this file runs from."""
    return git(["worktree", "list", "--porcelain"], cwd=claim.ROOT).splitlines()[0][len("worktree "):]


def read(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def read_boards(folder):
    out = {}
    for path in glob.glob(os.path.join(glob.escape(folder), "*.md")):
        if os.path.basename(path) not in NOT_SESSIONS:
            out[os.path.basename(path)] = {"text": read(path), "at": os.path.getmtime(path)}
    return out


def read_sessions(now, me=None):
    """The chats of this project that wrote a line today, with the name that Claude Code shows for them."""
    out = []
    for path in task_ledger.transcript_files():
        at = os.path.getmtime(path)
        if now - at > SEEN:
            continue
        with open(path, "rb") as fh:
            fh.seek(max(0, os.path.getsize(path) - 600000))
            tail = fh.read().decode("utf-8", "replace")
        found = TITLE.findall(tail)
        own = [t for kind, t in found if kind == "customTitle"] or [t for kind, t in found]
        sid = os.path.basename(path)[:-6]
        out.append({"id": sid, "title": own[-1] if own else "", "at": at, "me": sid == me})
    return out


def read_tree(t):
    behind, ahead = git(["rev-list", "--left-right", "--count", "origin/main...HEAD"], cwd=t["path"]).split()
    t["ahead"], t["behind"] = int(ahead), int(behind)
    t["commits"] = set(git(["rev-list", "origin/main..HEAD"], cwd=t["path"]).split())
    t["files"] = set(git(["diff", "--name-only", "origin/main...HEAD"], cwd=t["path"]).splitlines())
    state = git(["status", "--porcelain"], cwd=t["path"]).splitlines()
    t["new_files"] = sum(line.startswith("??") for line in state)
    t["dirty"] = len(state) - t["new_files"]
    when, t["subject"] = git(["log", "-1", "--format=%ct %s"], cwd=t["path"]).split(" ", 1)
    t["at"] = int(when)
    return t


def read_trees(missing):
    """Every worktree. One that another session removes at this moment is named in `missing`; the others still come."""
    trees, row = [], {}
    for line in git(["worktree", "list", "--porcelain"], cwd=claim.ROOT).splitlines() + [""]:
        if not line and row:
            trees.append(row)
            row = {}
        elif line.startswith("worktree "):
            row = {"path": line[9:], "name": os.path.basename(line[9:]), "branch": "(detached)", "main": not trees}
        elif line.startswith("HEAD "):
            row["head"] = line[5:]
        elif line.startswith("branch "):
            row["branch"] = line[7:].replace("refs/heads/", "")
    good = []
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for t, job in [(t, pool.submit(read_tree, t)) for t in trees]:
            try:
                good.append(job.result())
            except (OSError, ValueError) as err:
                missing.append("tree %s (%s): %s" % (t["name"], t["branch"], str(err)[:120]))
    trees = good
    live = [t for t in trees if not t["main"] and t["ahead"]]
    for a in live:                                                         # the part of A that B does not share
        a["own"] = {}
        for b in live:
            if a is not b and a["commits"] & b["commits"]:
                a["own"][b["branch"]] = set(git(["diff", "--name-only", "%s...%s" % (b["head"], a["head"])], cwd=a["path"]).splitlines())
    return trees


def read_claims():
    out = []
    for c in claim.claims_now(claim.claims_root()):
        when = dt.datetime.strptime(c["time"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)
        out.append({"key": c["key"], "owner": c["owner"], "work": c["work"], "waiters": c["waiters"], "at": when.timestamp()})
    return out


def read_tasks(now):
    state = task_ledger.replay()
    if not state.tasks:
        raise OSError("the ledger in %s has no task" % task_ledger.data_dir())
    when = dt.datetime.fromtimestamp(now, dt.timezone.utc)
    tasks = [{"id": tid, "title": t["title"], "state": t["state"], "p": t.get("p", 2), "due": t.get("due") or "", "next": t.get("next") or ""}
             for tid, t in state.tasks.items() if task_ledger.is_open_work(t, when)]
    open_messages = [mid for mid, m in state.msgs.items() if not m["verdict"]]
    return tasks, open_messages


def version_in(text):
    m = re.search(r"\d+\.\d+\.\d+", text or "")
    return m.group(0) if m else None


def read_versions(main):
    import check_processes
    build = None
    try:
        import zipfile
        with zipfile.ZipFile(os.path.join(main, "muddler_project", "build", "Book_of_Leviticus.mpackage")) as z:
            build = version_in(z.read("config.lua").decode("utf-8", "replace"))
    except (OSError, KeyError, ValueError):
        pass
    return {"origin": version_in(git(["show", "origin/main:version.txt"], cwd=main)), "build": build,
            "installed": check_processes.installed_version()}


def read_machine():
    memory = None
    if os.name == "nt":
        import ctypes

        class Status(ctypes.Structure):
            _fields_ = [("length", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [
                (n, ctypes.c_ulonglong) for n in ("total", "avail", "page_total", "page_avail", "virt_total", "virt_avail", "ext")]
        s = Status()
        s.length = ctypes.sizeof(Status)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(s)):
            memory = s.avail / 2 ** 30
    import shutil
    return {"memory": memory, "disk": shutil.disk_usage(os.path.expanduser("~")).free / 2 ** 30}


# --------------------------------------------------------------------------------------------------------------- the page
def cell(text, width=110):
    return re.sub(r"\s+", " ", str(text)).replace("|", "/")[:width]


def page(now, d, do, new):
    clock = time.strftime("%Y-%m-%d %H:%M", time.localtime(now))
    out = ["# Status, %s" % clock, "", "Written by `tools/tracker.py`. Do not edit: the next run replaces it. The orders are in `BOARD.md`.", "",
           "## Do now (%d)" % len(do)] + ["- " + x for x in do or ["nothing"]] + ["", "## New since the last page"] + ["- " + x for x in new or ["nothing"]]
    v, m = d["versions"], d["machine"]
    out += ["", "## Versions and computer", "", "main %s, local package %s, in Mudlet %s. Memory free %s, disk free %.0f GB."
            % (v["origin"], v["build"], v["installed"], "%.1f GB" % m["memory"] if m["memory"] is not None else "not known", m["disk"])]
    out += ["", "## Sessions", "", "| Session | Last line | Board file | Written |", "|---|---|---|---|"]
    out += ["| %s | %s ago | %s | %s |" % (cell(s["title"]), ago(s["quiet"]), s["file"] or "-", ago(s["file_age"]) + " ago" if s["file"] else "-") for s in d["sessions"]]
    out += ["", "## Branches (against origin/main)", "", "| Tree | Branch | Commit | Ahead / behind | Not committed (new) | Last commit | Subject |", "|---|---|---|---|---|---|---|"]
    out += ["| %s | %s | %s | %d / %d | %d (%d) | %s ago | %s |" % (t["name"], t["branch"], t["head"][:9], t["ahead"], t["behind"], t["dirty"], t["new_files"],
                                                                     ago(now - t["at"]), cell(t["subject"], 90))
            for t in d["trees"]]
    both = d["overlaps"]
    out += ["", "**Files that more than one open branch changes (%d): the later one rebases.**" % len(both), ""]
    out += ["- `%s`: %s" % (f, ", ".join(b)) for f, b in sorted(both.items(), key=lambda x: (-len(x[1]), x[0]))[:25]]
    out += ["", "## Claims", "", "| Claim | Owner | Held for | Waits | Work |", "|---|---|---|---|---|"]
    out += ["| %s | %s | %s | %s | %s |" % (c["key"], c["owner"], ago(now - c["at"]), c["waiters"] or "-", cell(c["work"])) for c in d["claims"]]
    out += ["", "**Free rows of the queue:** " + (", ".join(n for n, _ in d["free"]) or "none")]
    out += ["", "## Tasks (%d open)" % len(d["tasks"]), "", "| Task | P | State | Due | Title | Next |", "|---|---|---|---|---|---|"]
    out += ["| %s | %d | %s | %s | %s | %s |" % (t["id"], t["p"], t["state"], t["due"] or "-", cell(t["title"], 80), cell(t["next"], 120))
            for t in sorted(d["tasks"], key=lambda t: (t["p"], t["due"] or "9", int(t["id"][1:])))]
    out += ["", "## Processes", ""]
    if d["processes"] is None:
        out += ["not asked in this run (--fast)"]
    else:
        out += ["| Process | Status | Evidence |", "|---|---|---|"]
        out += ["| %s | %s | %s |" % (r["id"], r["status"], cell(r["evidence"], 160)) for r in d["processes"]]
    if d["not_read"]:
        out += ["", "## NOT READ", ""] + ["- " + x for x in d["not_read"]]
    return "\n".join(out) + "\n"


def write(path, text):
    part = path + ".part"
    with open(part, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    os.replace(part, path)


def gather(folder, main, now, fast, me):
    d, missing = {}, []

    def take(name, empty, fn):
        try:
            d[name] = fn()
        except Exception as err:                                           # one source that fails must not hide the others
            d[name] = empty
            missing.append("%s: %s: %s" % (name, type(err).__name__, str(err)[:160]))
    take("boards", {}, lambda: read_boards(folder))
    take("board_text", "", lambda: read(os.path.join(folder, "BOARD.md")))
    take("raw_sessions", [], lambda: read_sessions(now, me))
    take("trees", [], lambda: read_trees(missing))
    take("claims", [], read_claims)
    take("work", ([], []), lambda: read_tasks(now))
    take("versions", {"origin": None, "build": None, "installed": None}, lambda: read_versions(main))
    take("machine", {"memory": None, "disk": 0.0}, read_machine)
    d["processes"] = None
    if not fast:
        import check_processes
        take("processes", [], lambda: check_processes.rows(now))
    d["not_read"] = missing
    return d


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--fast", action="store_true", help="without the process register")
    ap.add_argument("--print", action="store_true", dest="show", help="print the whole page")
    ap.add_argument("--me", default=os.environ.get("CLAUDE_CODE_SESSION_ID"), help="the session that runs this: it is not asked to update a board file")
    a = ap.parse_args(argv)
    now = time.time()
    root = main_checkout()
    folder = os.environ.get("LEVI_BOARD") or os.path.join(os.path.dirname(root), ".board")
    os.makedirs(folder, exist_ok=True)
    d = gather(folder, root, now, a.fast, a.me)
    d["sessions"], do = judge_sessions(d["raw_sessions"], d["boards"], now)
    d["free"], more = judge_claims(d["claims"], d["board_text"], now)
    d["tasks"], messages = d["work"]
    d["overlaps"] = overlaps(d["trees"])
    do = (judge_tasks(d["tasks"], messages, time.strftime("%Y-%m-%d", time.localtime(now))) + judge_versions(d["versions"]) + more + do
          + judge_trees(d["trees"], now) + judge_machine(d["machine"]) + judge_processes(d["processes"] or []))
    if d["free"]:
        do.append("free in the queue: " + ", ".join(n for n, _ in d["free"]))
    do += ["NOT READ: " + x for x in d["not_read"]]
    after = {"branches": {t["branch"]: t["head"][:9] for t in d["trees"]}, "claims": {c["key"]: c["owner"] for c in d["claims"]},
             "tasks": {t["id"]: t["state"] for t in d["tasks"]}, "versions": {k: v or "none" for k, v in d["versions"].items()}}
    state = os.path.join(folder, "status.json")
    try:
        before = json.loads(read(state))
    except (OSError, ValueError):
        before = None
    for key, source in (("branches", "tree"), ("claims", "claims:"), ("tasks", "work:"), ("versions", "versions:")):
        if before and any(x.startswith(source) for x in d["not_read"]):
            after[key] = dict(before.get(key) or {}, **{k: v for k, v in after[key].items() if v != "none"})
    new = news(before, after)
    text = page(now, d, do, new)
    write(os.path.join(folder, "STATUS.md"), text)
    write(state, json.dumps(after, indent=1, sort_keys=True))
    print(text if a.show else "DO (%d)\n%s\nNEW (%d)\n%s\npage: %s" % (
        len(do), "\n".join("  " + x for x in do), len(new), "\n".join("  " + x for x in new[:30]), os.path.join(folder, "STATUS.md").replace("\\", "/")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
