"""Run CI's validate job on this machine: one verdict for each step, PASS, FAIL or NOT RUN.

    python -B tools/ci_local.py            # every step (some minutes). The check before a push to main.
    python -B tools/ci_local.py --quick    # every step that takes under 5 s alone, and the Lua suite and its neighbours
    python -B tools/ci_local.py --jobs 1   # one step after another (the older behaviour); the default is min(8, cores // 2) at a time
    python -B tools/ci_local.py --only rules unit
    python -B tools/ci_local.py --list     # the steps and what each one proves

Since 2026-11-11 work goes straight to main with no pull request, so this run is the ONLY check
before main. v4.7.484 was stopped on its pull request by a stale generated page after a partial
local run; with no pull request that failure lands on main and holds the release tag. The step
list lives in tools/ci_steps.json; tools/test_ci_local.py fails when a step of build.yml's
validate job has no row there, or a row has no step.

Verdicts. PASS: the step ran and exited 0. FAIL: it ran and found a problem. NOT RUN: a selected
step could not run (this interpreter lacks lupa or yaml, or the step exited 2). A step that did
not run is never counted as a pass. --quick and --only leave steps out; the run names them.

Parallel run. The steps run in worker threads that start the same subprocesses as a serial run; rows are printed in table
order, each held until the rows before it are out; a row's "secs" (ci_steps.json) starts the slowest first; the built-in steps
run in the main thread (lua_syntax sets the locale of the whole process); a row with "alone": true runs after all others, with
nothing beside it. A step that raises, runs over its time limit (900 s, or the row's "timeout") or is killed is a FAIL row. Ctrl-C
stops every child with its own children and ends the run without a verdict. No step needed "alone" when the table was made
(2026-12-18: no step writes a tracked or ignored file of the tree, and 3 full runs under --jobs 8 gave the verdicts of --jobs 1).

Exit status: 1 if a selected step FAILED, else 2 if a selected step could NOT RUN, else 0.
"Ready to push: YES" needs a full run (no --quick, no --only), every step PASS, and a working
tree equal to HEAD: the run tests the files on disk, and a push carries only what is committed.
The row "Review: ..." names the deep review that the branch owes; no step runs it. The row "live checks: N open (cap 130) ..." is the finish
line (tools/live_proof.py count_line); it warns above the cap and never changes the verdict.

Use the interpreter that has lupa (Lua 5.1) and pyyaml. Every step runs with that same interpreter.
This run does not cover: Linux path behaviour, CI's own Python and Lua binaries, the live game,
and the CI run on main itself.
"""
import argparse
import glob
import json
import locale
import os
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STEPS_FILE = os.path.join(ROOT, "tools", "ci_steps.json")
PASS, FAIL, NOT_RUN = "PASS", "FAIL", "NOT RUN"
TAIL = 25          # rows of a step's output shown when it did not pass
REMOTE_WAIT = 20   # seconds for the one network read (the tags on origin)
STEP_LIMIT = 900    # seconds a step may run before it is killed and is a FAIL (a row may name its own "timeout")
BEAT = 60          # seconds between the "still running" rows of a parallel run (on stderr)
CI_PYTHON = (3, 12)   # ubuntu-latest's python3 when this was written; a newer local Python gets a note


def load_table(path=STEPS_FILE):
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def can_import(name):
    """Whether THIS interpreter has the module. lupa means lupa with Lua 5.1, which is what Mudlet runs."""
    try:
        if name == "lupa":
            import lupa.lua51  # noqa: F401
        else:
            __import__(name)
        return True
    except ImportError:
        return False


# ---------------------------------------------------------------------------------------------
# Built-in steps. Each returns (verdict, one line; more rows may follow after a newline).
# ---------------------------------------------------------------------------------------------


def lua_files(root):
    """What CI's `find src_new -name '*.lua' -type f` lists. A walk, so a '[' in the tree's path cannot hide files."""
    return sorted(os.path.join(folder, name) for folder, _, names in os.walk(os.path.join(root, "src_new"))
                  for name in names if name.endswith(".lua"))


def lua_syntax(root):
    """CI runs `luac5.1 -p` on each file. loadstring in lupa's Lua 5.1 compiles the same chunk without running it.

    Lua 5.1's lexer asks the C library which bytes are letters. luac5.1 runs in the C locale; Python starts in the
    user's, where a byte such as 0xE9 is a letter and would compile as part of a name. So the scan runs in the C locale.
    """
    import lupa.lua51 as lupa
    files = lua_files(root)
    if not files:
        return NOT_RUN, "no .lua file under src_new"
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    # The message can hold a raw byte of the file (a BOM, a smart quote); make it ASCII in Lua, or lupa cannot hand it over.
    compile_only = lua.eval(r"function(source, name) local fn, err = loadstring(source, name) "
                            r"return err and (err:gsub('[\128-\255]', '?')) end")
    bad = []
    before = locale.setlocale(locale.LC_CTYPE)
    locale.setlocale(locale.LC_CTYPE, "C")
    try:
        for path in files:
            with open(path, "rb") as fh:
                err = compile_only(fh.read(), "@" + os.path.relpath(path, root).replace(os.sep, "/"))
            if err:
                bad.append(err if isinstance(err, str) else err.decode("ascii", "replace"))
    finally:
        locale.setlocale(locale.LC_CTYPE, before)
    if bad:
        return FAIL, "%d of %d files have a syntax error:\n%s" % (len(bad), len(files), "\n".join(bad[:TAIL]))
    return PASS, "%d files" % len(files)


def read_versions(root):
    """The three places the version lives, and whether CHANGELOG.md has a heading for it."""
    with open(os.path.join(root, "version.txt"), encoding="utf-8") as fh:
        v_txt = fh.read().strip()
    with open(os.path.join(root, "muddler_project", "mfile"), encoding="utf-8") as fh:
        v_mfile = str(json.load(fh).get("version", "")).strip()
    with open(os.path.join(root, "src_new", "scripts", "_groups.yaml"), encoding="utf-8") as fh:
        # Every match, as CI's grep takes them: two assignments are a mismatch there, so they are one here.
        v_yaml = " and ".join(re.findall(r'ataxiaVersion = \\"([0-9][0-9.]*)', fh.read()))
    with open(os.path.join(root, "CHANGELOG.md"), encoding="utf-8") as fh:
        heading = re.search(r"^## \d{4}-\d{2}-\d{2} - v%s[: ]" % re.escape(v_txt), fh.read(), re.M)
    return v_txt, v_mfile, v_yaml, bool(heading)


def version(root):
    v_txt, v_mfile, v_yaml, heading = read_versions(root)
    line = "version.txt %s, mfile %s, _groups.yaml %s" % (v_txt or "?", v_mfile or "?", v_yaml or "?")
    if not v_txt or v_txt != v_mfile or v_txt != v_yaml:
        return FAIL, line + ": the three must match"
    if not heading:
        return FAIL, line + "; CHANGELOG.md has no heading '## <date> - v%s: <title>'" % v_txt
    return PASS, line + ", CHANGELOG heading present"


def yaml_files(root):
    import yaml
    files = sorted(glob.glob(os.path.join(glob.escape(root), "src_new", "**", "_groups.yaml"), recursive=True))
    if not files:
        return NOT_RUN, "no _groups.yaml under src_new"
    bad = []
    for path in files:
        try:
            with open(path, encoding="utf-8") as fh:
                yaml.safe_load(fh)
        except yaml.YAMLError as exc:
            bad.append("%s: %s" % (os.path.relpath(path, root), exc))
    if bad:
        return FAIL, "\n".join(bad)
    return PASS, "%d files" % len(files)


BUILTINS = {"lua_syntax": lua_syntax, "version": version, "yaml": yaml_files}


# ---------------------------------------------------------------------------------------------
# One step
# ---------------------------------------------------------------------------------------------


CHILDREN = set()          # the running step processes, so that Ctrl-C and a time limit can stop each with its own children
CHILDREN_LOCK = threading.Lock()
NEW_GROUP = {} if os.name == "nt" else {"start_new_session": True}


def kill_tree(proc):
    """Stop a step process and every process it started. A step runs python, which may run git or another python."""
    try:
        if os.name == "nt":
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], stdin=subprocess.DEVNULL,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30)
        else:
            os.killpg(proc.pid, signal.SIGKILL)
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        proc.kill()
    except OSError:
        pass


def kill_children():
    with CHILDREN_LOCK:
        running = list(CHILDREN)
    for proc in running:
        kill_tree(proc)


def last_line(text):
    rows = [row for row in text.splitlines() if row.strip()]
    return rows[-1].strip() if rows else ""


def run_step(step, root=ROOT, python=sys.executable, importable=can_import):
    """(verdict, one line, full output). Never raises: a step that blows up here is a FAIL of that step."""
    lacking = [name for name in step.get("needs", []) if not importable(name)]
    if lacking:
        return NOT_RUN, "needs %s, which %s cannot import" % (" and ".join(lacking), python), ""
    if "builtin" in step:
        try:
            verdict, line = BUILTINS[step["builtin"]](root)
        except Exception as exc:  # a missing file, a bad JSON, a wrong encoding: report it against this step
            return FAIL, "%s: %s" % (type(exc).__name__, exc), ""
        first, _, rest = line.partition("\n")
        return verdict, first, rest
    env = dict(os.environ, PYTHONIOENCODING="utf-8")
    limit = step.get("timeout", STEP_LIMIT)
    try:
        proc = subprocess.Popen([python, "-B"] + list(step["argv"]), cwd=root, env=env, stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace",
                                **NEW_GROUP)
    except OSError as exc:
        return NOT_RUN, "could not start: %s" % exc, ""
    with CHILDREN_LOCK:
        CHILDREN.add(proc)
    try:
        try:
            text, _ = proc.communicate(timeout=limit)
        except subprocess.TimeoutExpired:
            kill_tree(proc)
            try:
                text, _ = proc.communicate(timeout=10)
            except (subprocess.TimeoutExpired, OSError, ValueError):
                text = ""
            return FAIL, "timed out after %d s and was killed" % limit, text or ""
        except BaseException:   # Ctrl-C or a fault of this runner: the child must not outlive it
            kill_tree(proc)
            raise
    finally:
        with CHILDREN_LOCK:
            CHILDREN.discard(proc)
    if proc.returncode == 0:
        return PASS, last_line(text), text
    if proc.returncode == 2:   # the tools' contract: 2 = could not run (no lupa, nothing to check)
        return NOT_RUN, "exit 2: " + last_line(text), text
    return FAIL, "exit %d: %s" % (proc.returncode, last_line(text)), text


def select(steps, quick=False, only=None):
    """[(step, reason it is left out or None)] in table order."""
    chosen = []
    for step in steps:
        if only is not None:
            chosen.append((step, None if step["id"] in only else "not named by --only"))
        elif quick and not step.get("quick"):
            chosen.append((step, "not part of --quick"))
        else:
            chosen.append((step, None))
    return chosen


def run_one(step, root, python, importable):
    """(verdict, one line, output, seconds). Never raises: a step that blows up here is a FAIL of that step."""
    began = time.time()
    try:
        verdict, line, output = run_step(step, root, python, importable)
    except Exception as exc:  # noqa: BLE001 -- run_step does not raise; if it ever does, this is silence turned into a row
        verdict, line, output = FAIL, "the runner failed on this step: %s: %s" % (type(exc).__name__, exc), ""
    return verdict, line, output, time.time() - began


def row_text(step, verdict, line, secs):
    return "%-8s %-17s %5.1fs  %s" % (verdict, step["id"], secs, line[:150])


def jobs_default():
    """Other sessions use this machine too: at most 8 steps at a time, and at most half of the cores."""
    return max(1, min(8, (os.cpu_count() or 2) // 2))


def run_all(chosen, root=ROOT, python=sys.executable, importable=can_import, out=print, jobs=1, times=None, beat=BEAT):
    """Run every selected step; never stop at the first failure. Returns [(step, verdict, line, left_out)] in table order.

    jobs 1 runs one step after another. More: that many steps at the same time, in worker threads. Rows are printed in
    table order, each held until the rows before it are out. Order of work: the built-in steps in this (main) thread, since
    lua_syntax sets the locale of the whole process; the other steps in the workers, slowest first (a row's "secs");
    last the "alone" steps, one at a time with nothing else running. times: a dict that receives {id: seconds}.
    """
    results = [None] * len(chosen)
    outcome = {}
    lock = threading.Lock()
    state = {"next": 0}
    running = {}

    def flush():
        """Print every row whose turn has come (the caller holds the lock)."""
        while state["next"] < len(chosen):
            i = state["next"]
            if chosen[i][1]:
                results[i] = (chosen[i][0], NOT_RUN, chosen[i][1], True)
            elif i in outcome:
                st, vd, ln, op, sc = outcome[i]
                out(row_text(st, vd, ln, sc))
                if vd != PASS and op.strip():
                    for text in op.rstrip().splitlines()[-TAIL:]:
                        out("         | " + text)
                results[i] = (st, vd, ln, False)
            else:
                break
            state["next"] += 1

    def do(index):
        step = chosen[index][0]
        with lock:
            running[index] = time.time()
        verdict, line, output, secs = run_one(step, root, python, importable)
        with lock:
            outcome[index] = (step, verdict, line, output, secs)
            running.pop(index, None)
            if times is not None:
                times[step["id"]] = secs
            flush()

    todo = [i for i, (_, left_out) in enumerate(chosen) if not left_out]
    if jobs <= 1:
        for i in todo:
            do(i)
        with lock:
            flush()
        return results

    builtin = [i for i in todo if "builtin" in chosen[i][0]]
    alone = [i for i in todo if "builtin" not in chosen[i][0] and chosen[i][0].get("alone")]
    pool = sorted((i for i in todo if i not in builtin and i not in alone), key=lambda i: -chosen[i][0].get("secs", 0))
    queue = list(pool)
    stop = threading.Event()

    def worker():
        while not stop.is_set():
            with lock:
                if not queue:
                    return
                index = queue.pop(0)
            do(index)

    workers = [threading.Thread(target=worker, daemon=True, name="ci-worker-%d" % n) for n in range(min(jobs, len(pool)))]
    ticker = None
    if beat and beat > 0:
        def tick():
            while not stop.wait(beat):
                with lock:
                    names = ["%s (%.0f s)" % (chosen[i][0]["id"], time.time() - at) for i, at in sorted(running.items())]
                    waiting = chosen[state["next"]][0]["id"] if state["next"] < len(chosen) else "-"
                print("ci_local: still running: %s; the next row to print is %s" % (", ".join(names) or "none", waiting),
                      file=sys.stderr, flush=True)
        ticker = threading.Thread(target=tick, daemon=True, name="ci-beat")
        ticker.start()
    try:
        for w in workers:
            w.start()
        for i in builtin:
            do(i)
        for w in workers:
            w.join()
        for i in alone:
            do(i)
    except BaseException:
        stop.set()
        kill_children()
        raise
    finally:
        stop.set()
    with lock:
        for i in todo:   # a step that has no outcome here lost its worker: a row of silence is a FAIL
            if i not in outcome:
                outcome[i] = (chosen[i][0], FAIL, "the runner lost this step", "", 0.0)
        flush()
    return results


def exit_status(results):
    """1 if a selected step failed, else 2 if a selected step could not run, else 0. Left-out steps do not count."""
    ran = [verdict for _, verdict, _, left_out in results if not left_out]
    if FAIL in ran:
        return 1
    if NOT_RUN in ran or not ran:
        return 2
    return 0


def ready(results):
    """Every step of the table ran and passed. (main() also wants the working tree to equal HEAD.)"""
    return bool(results) and all(verdict == PASS and not left_out for _, verdict, _, left_out in results)


def ready_line(results, dirty):
    """The last verdict row. dirty: the rows of `git status --porcelain`, or None when git could not say."""
    if not ready(results):
        ran = [verdict for _, verdict, _, left_out in results if not left_out]
        why = "a step failed" if FAIL in ran else "a step could not run" if NOT_RUN in ran else "this was not a full run"
        return "Ready to push: NO (%s)" % why
    if dirty is None:
        return "Ready to push: NO (every step passed, but git could not say whether the tree equals HEAD)"
    if dirty:
        return ("Ready to push: NOT YET (every step passed on the files on disk, but %d differ from HEAD or are untracked. "
                "A push carries only what is committed: commit them, then check that no new file is left out)" % len(dirty))
    return "Ready to push: YES"


def review_line(root=ROOT):
    """The review that this branch owes (tools/review_scope.py). It never changes the verdict: the review is the session's duty, not a step."""
    try:
        import review_scope
        return review_scope.branch_line(root)
    except Exception as exc:  # noqa: BLE001 -- a fault in that tool must not end this run after the verdict
        return "Review: cannot tell which one is owed (%s)." % exc


def live_line(root=ROOT):
    """The finish line: open live-check rows against the cap (tools/live_proof.py count_line). Printed whether the steps pass or fail, like the
    Review row. It never changes the verdict."""
    try:
        import live_proof
        return live_proof.count_line(live_proof.merge_base(root), None, root)
    except Exception as exc:  # noqa: BLE001 -- a fault in that tool must not end this run after the verdict
        return "live checks: UNKNOWN (%s)" % exc


# ---------------------------------------------------------------------------------------------
# The header: where this run is, and whether the version is behind the remote
# ---------------------------------------------------------------------------------------------


def git_run(root, *args, wait=None):
    """(exit status, stdout) of a git command, or (None, "") when it could not run or ran out of time.

    stdout goes to a file, not a pipe: Git for Windows' `cmd\\git.exe` is a wrapper, and a pipe held open by the
    real git under it would make the time limit wait for the whole command.
    """
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0")
    try:
        with tempfile.TemporaryFile() as out:
            proc = subprocess.Popen(["git", "-C", root] + list(args), stdin=subprocess.DEVNULL, stdout=out,
                                    stderr=subprocess.DEVNULL, env=env)
            try:
                status = proc.wait(timeout=wait)
            except subprocess.TimeoutExpired:
                proc.kill()
                return None, ""
            out.seek(0)
            return status, out.read().decode("utf-8", "replace")
    except OSError:
        return None, ""


def git(root, *args, wait=None):
    """The command's output, stripped at the right, or None when it failed."""
    status, text = git_run(root, *args, wait=wait)
    return text.rstrip() if status == 0 else None


def tree_state(root):
    """The rows of `git status --porcelain` (untracked files included, ignored ones not), or None when git cannot say."""
    text = git(root, "status", "--porcelain")
    return None if text is None else [row for row in text.splitlines() if row.strip()]


def version_key(text):
    """'v4.7.500' or '4.7.500' -> (4, 7, 500); None when it is not a version."""
    found = re.fullmatch(r"v?(\d+(?:\.\d+)*)", (text or "").strip())
    return tuple(int(part) for part in found.group(1).split(".")) if found else None


def top_tag(ls_remote_text):
    """The highest v tag in `git ls-remote --tags` output, as text, or None."""
    best = None
    for row in (ls_remote_text or "").splitlines():
        found = re.search(r"refs/tags/(v\d+(?:\.\d+)*)(?:\^\{\})?$", row.strip())
        if found and (best is None or version_key(found.group(1)) > version_key(best)):
            best = found.group(1)
    return best


def tag_commit(ls_remote_text, tag):
    """The commit a tag names in `git ls-remote --tags` output: the peeled ^{} row of an annotated tag when there is one."""
    plain = peeled = None
    for row in (ls_remote_text or "").splitlines():
        parts = row.split()
        if len(parts) == 2 and parts[1] == "refs/tags/%s^{}" % tag:
            peeled = parts[0]
        elif len(parts) == 2 and parts[1] == "refs/tags/" + tag:
            plain = parts[0]
    return peeled or plain


def version_notes(local, tag, main, tag_in_tree=None, main_in_tree=None):
    """Warnings for the header. Releases have lost their number to another session (2026-10-23, 11-03, 11-11, 11-13).

    tag_in_tree / main_in_tree: whether the top tag's commit / origin/main is an ancestor of HEAD (None = not known).
    """
    notes = []
    here = version_key(local)
    if here is None:
        return ["WARNING: version.txt does not hold a version"]
    if tag and version_key(tag) > here:
        notes.append("WARNING: origin has tag %s, above this tree's version.txt (%s). Rebase before a release." % (tag, local))
    elif tag and version_key(tag) == here and tag_in_tree is False:
        notes.append("WARNING: origin has tag %s on a commit that is not in this tree. If this tree bumped to %s, "
                     "that number is taken: rebase and take the next one." % (tag, local))
    if main and version_key(main) and version_key(main) > here:
        notes.append("WARNING: origin/main (as last fetched) is at %s, above this tree (%s). Fetch and rebase." % (main, local))
    elif main and main_in_tree is False:
        notes.append("NOTE: origin/main (as last fetched) has commits this tree does not have. Rebase before the push; "
                     "if this tree bumps the version, check that the number is still free.")
    return notes


def push_hook_line(hooks_path, has_file):
    """Whether `git push` from this tree runs .githooks/pre-push. A worktree on an older branch has no such file."""
    if not has_file:
        return "NOT ACTIVE: this tree has no .githooks/pre-push (a branch cut before 2026-11-13); no push check runs here"
    if (hooks_path or "").replace("\\", "/").rstrip("/") != ".githooks":
        return "NOT ACTIVE: run `git config core.hooksPath .githooks` once in the main checkout"
    return "ACTIVE: .githooks/pre-push checks every git push from this tree"


def is_ancestor(root, commit):
    """True / False, or None when there is nothing to compare. An unknown commit is not in this tree: False."""
    if not commit:
        return None
    status, _ = git_run(root, "merge-base", "--is-ancestor", commit, "HEAD")
    if status is None:
        return None
    return status == 0


def header(root, python, remote=True, dirty=None, out=print, jobs=None):
    out("tree        %s" % root)
    out("branch      %s @ %s" % (git(root, "rev-parse", "--abbrev-ref", "HEAD") or "?",
                                 git(root, "rev-parse", "--short", "HEAD") or "?"))
    if dirty is None:
        out("git         NOT checked (git could not report the state of this tree)")
    elif dirty:
        out("git         %d files differ from HEAD or are untracked; the steps test the files on disk" % len(dirty))
    else:
        out("git         clean: the files on disk are the commit")
    out("python      %s %d.%d (lupa/Lua 5.1: %s, yaml: %s)" % (python, sys.version_info[0], sys.version_info[1],
                                                               "yes" if can_import("lupa") else "NO",
                                                               "yes" if can_import("yaml") else "NO"))
    if sys.version_info[:2] > CI_PYTHON:
        out("            NOTE: CI runs python3 %d.%d. A feature newer than that in tools/*.py passes here and fails there."
            % CI_PYTHON)
    if jobs is not None:
        out("jobs        %d at the same time (--jobs 1: one after another)" % jobs)
    out("push hook   %s" % push_hook_line(git(root, "config", "core.hooksPath"),
                                          os.path.isfile(os.path.join(root, ".githooks", "pre-push"))))
    try:
        with open(os.path.join(root, "version.txt"), encoding="utf-8") as fh:
            local = fh.read().strip()
    except (OSError, UnicodeError):
        local = ""
    listing = git(root, "ls-remote", "--tags", "origin", "refs/tags/v*", wait=REMOTE_WAIT) if remote else None
    tag = top_tag(listing)
    main = git(root, "show", "origin/main:version.txt")
    main = main.strip() if main else main
    out("version     this tree %s | top tag on origin %s | origin/main as last fetched %s" % (
        local or "?", tag or ("NOT checked" if remote else "not asked"), main or "NOT checked"))
    tag_in_tree = is_ancestor(root, tag_commit(listing, tag)) if tag else None
    main_in_tree = is_ancestor(root, "refs/remotes/origin/main") if main else None
    for note in version_notes(local, tag, main, tag_in_tree, main_in_tree):
        out(note)
    out("")


# ---------------------------------------------------------------------------------------------


def list_steps(table, out=print):
    for step in table["steps"]:
        how = " ".join(step["argv"]) if "argv" in step else "(built in: %s)" % step["builtin"]
        needs = ", needs " + " and ".join(step["needs"]) if step.get("needs") else ""
        out("%-17s %s%s\n%19s%s%s" % (step["id"], "quick  " if step.get("quick") else "       ", step["what"], "", how, needs))
    out("\nNot in CI, by decision:")
    for path, why in sorted(table.get("not_in_ci", {}).items()):
        out("  %s: %s" % (path, why))


def main(argv=None):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--quick", action="store_true", help="the fast steps only")
    ap.add_argument("--only", nargs="+", metavar="ID", help="these steps only")
    ap.add_argument("--list", action="store_true", help="print the steps and stop")
    ap.add_argument("--no-remote", action="store_true", help="do not read the tags on origin")
    ap.add_argument("--jobs", type=int, default=jobs_default(), metavar="N",
                    help="steps at the same time (default %d: min(8, half the cores)); 1 runs one after another" % jobs_default())
    args = ap.parse_args(argv)
    if args.jobs < 1:
        ap.error("--jobs must be 1 or more")
    try:
        table = load_table()
    except (OSError, ValueError) as exc:
        print("ci_local: NOT RUN -- cannot read tools/ci_steps.json: %s" % exc)
        return 2
    if args.list:
        list_steps(table)
        return 0
    ids = [step["id"] for step in table["steps"]]
    if args.only:
        unknown = [name for name in args.only if name not in ids]
        if unknown:
            print("ci_local: no step named %s. Steps: %s" % (", ".join(unknown), ", ".join(ids)))
            return 2
    dirty = tree_state(ROOT)
    header(ROOT, sys.executable, remote=not args.no_remote, dirty=dirty, jobs=args.jobs)
    began = time.time()
    times = {}
    try:
        results = run_all(select(table["steps"], args.quick, set(args.only) if args.only else None), jobs=args.jobs, times=times)
    except KeyboardInterrupt:
        kill_children()
        print("\nci_local: interrupted. The steps that were running have been stopped. This run is NOT a verdict.")
        return 1
    left = [step["id"] for step, _, _, left_out in results if left_out]
    count = {verdict: sum(1 for _, v, _, left_out in results if v == verdict and not left_out) for verdict in (PASS, FAIL, NOT_RUN)}
    print("\n%d PASS, %d FAIL, %d NOT RUN in %.0f s wall time (--jobs %d; the steps' own times add up to %.0f s)"
          % (count[PASS], count[FAIL], count[NOT_RUN], time.time() - began, args.jobs, sum(times.values())))
    if left:
        print("Left out: %s" % ", ".join(left))
    print(ready_line(results, dirty))
    if dirty and ready(results):
        for row in dirty[:12]:
            print("    " + row)
        if len(dirty) > 12:
            print("    ... and %d more" % (len(dirty) - 12))
    print(review_line())
    print(live_line())
    print("Not covered by this run: Linux path behaviour, CI's own Python and Lua binaries, the live game, the CI run on main.")
    return exit_status(results)


if __name__ == "__main__":
    sys.exit(main())
