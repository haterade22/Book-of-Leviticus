"""Compare the escape decisions of two versions, state by state: did the change take a way out away?

    python -B tools/escape_matrix.py                  # this tree against origin/main
    python -B tools/escape_matrix.py --base d65fd3f55 # against another commit

Why (docs/reviews/rca-lone-boss-848-2026-12-24.md): the first cut of a rule for a boss alone took the Roll Hide tumble
away and named another way out in its place. In five states that other way did not exist and nothing was sent at 29%
health. The tests passed: they held the states that the author had thought of. This tool asks all of them.

It runs the real scripts of both versions (tools/run_lua_tests.py) through tools/escape_matrix.lua:
  - 21,504 states, the FIRST decision: a boss, with or without company; followed, shield breaker, no way back, retreat
    used, explorer off, legs broken, health and so on;
  - 896 sequences of 20 s with a clock, a queue and a boss who comes along or not, the NEXT decisions: how long we stand
    beside him without a shield that holds him. The seconds are the simulator's, for a comparison only.
It prints each kind of difference with examples. It takes 5 to 40 s, by the load of the machine.

Exit 0: no way out was lost. Exit 1: a state or a sequence in which the base moves and this tree does not, a sequence
that keeps us beside him more than SLOWER s longer, or an error in this tree. Exit 2: it could not run, or there was
nothing to compare. A difference is not a fault: read the list and say why each is meant.

What it does not cover: no Roll Hide, Prey, Terror of the Skies, more than two denizens, a hit and run, a kite, ice, our
walls, a mount, the sky, LEAP off, a shield already up. Those are the tests'.
"""
import argparse
import collections
import hashlib
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
WORLD = os.path.join(ROOT, "src_new", "tests", "test_first_swing_2026_12_24.lua")
BODY = os.path.join(HERE, "escape_matrix.lua")
WORLD_ENDS = "local ok, err = pcall(function()"
LIMIT = 170  # seconds for one version
STATES, SEQUENCES = 21504, 896  # what tools/escape_matrix.lua writes
MOVING = 5000  # with fewer states that move, the world no longer works and equal answers mean nothing (18,944 today)
SLOWER = 7.0  # a second tumble costs 4 s and the way to it: more than this is waiting, not leaving


class CannotRun(Exception):
    pass


def script(outfile, trace=""):
    """The Lua file that one version runs: the world of the test file (its part before the tests), then the states."""
    with open(WORLD, encoding="utf-8") as fh:
        world = fh.read()
    if world.count(WORLD_ENDS) != 1:
        raise CannotRun("%s no longer holds the line %r once" % (os.path.basename(WORLD), WORLD_ENDS))
    with open(BODY, encoding="utf-8") as fh:
        body = fh.read()
    return 'local OUTFILE, TRACE = "%s", "%s"\n%s%s' % (outfile.replace("\\", "/"), re.sub(r"[^\w,]", "", trace), world.split(WORLD_ENDS)[0], body)


def parse(text):
    """{(state, health): (move, danger level, error)}"""
    rows = {}
    for line in text.splitlines():
        part = line.split("|")
        if part[0] == "BROKEN":
            raise CannotRun("the states stopped: " + part[-1])
        if len(part) == 5:
            rows[part[0], part[1]] = tuple(part[2:])
    return rows


def run_tree(tree, work, name, trace=""):
    """The rows of the version in `tree`; `work` is a folder of ours for the script and its output."""
    out, test = os.path.join(work, name + ".txt"), os.path.join(work, "test_escape_matrix_%s.lua" % name)
    with open(test, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(script(out, trace))
    try:
        r = subprocess.run([sys.executable, "-B", os.path.join(tree, "tools", "run_lua_tests.py"), test], cwd=tree,
                           stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8", errors="replace",
                           timeout=LIMIT)
    except subprocess.TimeoutExpired:
        raise CannotRun("%s: no answer in %d s" % (name, LIMIT))
    if not os.path.isfile(out):
        raise CannotRun("%s: no rows. %s" % (name, (r.stdout + r.stderr)[-600:]))
    with open(out, encoding="utf-8") as fh:
        text = fh.read()
    rows = parse(text)
    if trace:
        print("%s:\n%s" % (name, "\n".join(l for l in text.splitlines() if l.startswith("#")) or "  no such sequence: " + trace))
    if not re.search(r"Passed: 2\s+Failed: 0", r.stdout):
        raise CannotRun("%s: the run did not end. %s" % (name, r.stdout[-600:]))
    return rows


def extract(rev, into):
    r = subprocess.run(["git", "-C", ROOT, "archive", rev, "src_new", "tools"], stdin=subprocess.DEVNULL,
                       capture_output=True, timeout=60)
    if r.returncode:
        raise CannotRun("git archive %s: %s" % (rev, r.stderr.decode("utf-8", "replace").strip()))
    with tarfile.open(fileobj=io.BytesIO(r.stdout)) as tar:
        tar.extractall(into, filter="data")


def digest(tree):
    """One value for all scripts of a version."""
    h = hashlib.sha256()
    top = os.path.join(tree, "src_new", "scripts")
    for folder, dirs, files in os.walk(top):
        dirs.sort()
        for name in sorted(files):
            path = os.path.join(folder, name)
            with open(path, "rb") as fh:
                h.update(os.path.relpath(path, top).encode() + fh.read().replace(b"\r\n", b"\n"))
    return h.hexdigest()


def is_sequence(state):
    return state[0].startswith("~")


def move(row):
    return row[0].replace("+shield", "")


def check(old, new):
    """Raises CannotRun when equal answers would prove nothing."""
    if set(old) != set(new):
        raise CannotRun("the two versions did not answer the same states (%d and %d)" % (len(old), len(new)))
    seqs = sum(1 for s in old if is_sequence(s))
    if (len(old) - seqs, seqs) != (STATES, SEQUENCES):
        raise CannotRun("%d states and %d sequences, not %d and %d" % (len(old) - seqs, seqs, STATES, SEQUENCES))
    moving = sum(1 for s, row in old.items() if not is_sequence(s) and move(row) != "-")
    if moving < MOVING:
        raise CannotRun("only %d states of the base move at all: the test world no longer works" % moving)


def compare(old, new):
    """(same, {(old row, new row): [states]}, states that lost their way out, states with an error in the new version,
    [(seconds longer, sequence)]). An error in the base is no answer."""
    broken = [s for s, row in old.items() if row[2]]
    if broken:
        raise CannotRun("the base raises an error in %d states, e.g. %s: %s" % (len(broken), label(broken[0]), old[broken[0]][2]))
    same, kinds, lost, errors, slower = 0, collections.defaultdict(list), [], [], []
    for state, was in old.items():
        now = new[state]
        if now[2]:
            errors.append((state, now[2]))
        if move(was) != "-" and move(now) == "-" or was[0] != "-" and now[0] == "-":
            lost.append(state)
        if is_sequence(state):
            slower.append((round(float(now[1]) - float(was[1]), 1), state))
        elif was == now:
            same += 1
        else:
            kinds[was, now].append(state)
    return same, dict(kinds), lost, errors, sorted(slower, key=lambda x: (-x[0], x[1]))


def label(state):
    if is_sequence(state):
        return state[0][1:]
    return "%s at %s health%s" % (state[0] or "nothing special", state[1].rstrip("d"), ", dying fast" if state[1].endswith("d") else "")


def report(old, new, base):
    same, kinds, lost, errors, slower = compare(old, new)
    states = sum(1 for s in old if not is_sequence(s))
    print("escape_matrix: %d states, %d the same as in %s, %d different" % (states, same, base, states - same))
    for (was, now), at in sorted(kinds.items(), key=lambda kv: -len(kv[1])):
        print("  %6d  %s (%s) -> %s (%s)   e.g. %s" % (len(at), was[0], was[1], now[0], now[1],
                                                      "; ".join(label(s) for s in at[:3])))
    if slower:
        print("%d sequences: %d leave him more than 1.5 s earlier, %d more than 1.5 s later"
              % (len(slower), sum(d < -1.5 for d, _ in slower), sum(d > 1.5 for d, _ in slower)))
        for d, s in [x for x in slower if x[0] > 1.5][:8]:
            print("  %+5.1f s  %s: %s (%s s beside him) -> %s (%s s)" % (d, label(s), old[s][0], old[s][1], new[s][0], new[s][1]))
    for state, err in errors[:5]:
        print("  ERROR in %s: %s" % (label(state), err))
    if lost:
        print("FAIL: %d states lost their way out (the base moves, this tree does not), e.g. %s"
              % (len(lost), "; ".join(label(s) for s in lost[:6])))
    stuck = [x for x in slower if x[0] > SLOWER]
    if stuck:
        print("FAIL: %d sequences keep us beside him more than %g s longer" % (len(stuck), SLOWER))
    if errors:
        print("FAIL: %d states raise an error" % len(errors))
    if not (lost or stuck or errors):
        print("PASS: no way out was lost")
    return 1 if lost or stuck or errors else 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--base", default="origin/main", help="the commit to compare with (default: origin/main)")
    ap.add_argument("--tree", default=ROOT, help="the tree to judge (default: this one)")
    ap.add_argument("--trace", default="", metavar="NAME,NAME", help="print what one sequence does in both versions, e.g. soon,xoff")
    a = ap.parse_args(argv)
    work = tempfile.mkdtemp(prefix="levi-escape-matrix-")
    try:
        base = os.path.join(work, "base")
        os.makedirs(base)
        extract(a.base, base)
        tree = os.path.abspath(a.tree)
        if digest(base) == digest(tree):
            raise CannotRun("%s has the same scripts as this tree: nothing to compare (name an older --base)" % a.base)
        with ThreadPoolExecutor(2) as pool:
            jobs = [pool.submit(run_tree, base, work, "old", a.trace), pool.submit(run_tree, tree, work, "new", a.trace)]
            old, new = (j.result() for j in jobs)
        check(old, new)
        return report(old, new, a.base)
    except CannotRun as exc:
        print("escape_matrix: NOT RUN -- %s" % exc)
        return 2
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
