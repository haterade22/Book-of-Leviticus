#!/usr/bin/env python3
"""Every Lua test file must pass when it is the only one that runs.

    python -B tools/lua_tests_alone.py                 # all of them, each in a Lua state of its own
    python -B tools/lua_tests_alone.py --part 2/4      # the second quarter of them
    python -B tools/lua_tests_alone.py test_x.lua ...  # these

WHY. The suite runs all files in ONE Lua state (tools/run_lua_tests.py), so a file can use a function that an earlier file left behind. It passes in the suite,
and it fails when somebody runs it alone to prove a fix, or when the earlier file is changed: until 2026-12-24 28 of the 421 files were like that.

A file that loads what it needs, and puts back what it replaced, passes in both. Exit 0 = each file passed alone, 1 = a file failed or ran no test,
2 = NOT RUN (no lupa, or no file to run).
"""
import argparse
import contextlib
import glob
import io
import os
import re
import shutil
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_lua_tests as R  # noqa: E402

TESTS = "src_new/tests"


class Done(Exception):
    """The runner called os.exit."""


def alone(path):
    """(exit code, what the runner printed) of one test file in a fresh Lua state."""
    lua, said = R.make_runtime(), []
    lua.globals().ONLY_TEST_FILE = path.replace("\\", "/")
    lua.eval("function(say) print = function(...) local t = {...}; for i = 1, select('#', ...) do t[i] = tostring(t[i]) end; say(table.concat(t, '\\t')) end end")(said.append)
    lua.eval("function(say) io.write = function(...) for i = 1, select('#', ...) do say(tostring((select(i, ...)))) end return io.stdout end end")(said.append)
    lua.execute(R.ONLY_ONE)
    lua.execute("os.exit = function(code) TEST_EXIT = code == true and 0 or code or 0; error('TEST_EXIT', 0) end")
    try:
        lua.execute('dofile("src_new/tests/test_runner.lua")')
    except Exception as e:                                     # the runner always ends with os.exit
        if "TEST_EXIT" not in str(e):
            return 1, "%s\n%s" % ("\n".join(said), e)
    code = lua.globals().TEST_EXIT
    return (1 if code is None else int(code)), "\n".join(said)


def empty(folder):
    """No file finds what the one before it wrote. The folder stays: the C library keeps its name for io.tmpfile. Only a folder of own_temp is emptied."""
    if not os.path.basename(folder).startswith(R.TEMP_PREFIX):
        raise ValueError("not a folder of ours: " + folder)
    for name in os.listdir(folder):
        path = os.path.join(folder, name)
        if os.path.isdir(path):
            shutil.rmtree(path, ignore_errors=True)
        else:
            with contextlib.suppress(OSError):               # a file that the Lua state still holds open
                os.remove(path)


def part_of(files, part):
    """The k-th of n parts, dealt out one by one, so the slow files of one subject do not come together."""
    k, n = (int(x) for x in part.split("/"))
    if not 1 <= k <= n:
        raise SystemExit("--part K/N needs 1 <= K <= N")
    return files[k - 1::n]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("files", nargs="*")
    ap.add_argument("--part", default="1/1")
    ap.add_argument("--times", action="store_true", help="name the ten slowest")
    a = ap.parse_args(argv)
    os.chdir(R.ROOT)
    files = [f if "/" in f.replace("\\", "/") else TESTS + "/" + f for f in a.files] or sorted(p.replace("\\", "/") for p in glob.glob(TESTS + "/test_*.lua"))
    files = part_of([f for f in files if os.path.basename(f) != "test_runner.lua"], a.part)
    if not files:
        print("lua_tests_alone: NOT RUN -- no test file")
        return 2
    clean, bad, took = R.own_temp(), [], []
    for f in files:
        t = time.time()
        code, said = alone(f)
        empty(clean.folder)
        took.append((time.time() - t, f))
        m = re.search(r"^Passed: (\d+)\s+Failed: (\d+).*$", said, re.M)
        if code or not m or m.group(1) == "0":                 # no test ran: that is no pass
            bad.append(f)
            print("%s: %s" % (os.path.basename(f), m.group(0) if m else "no result"))
            print("\n".join("   " + x[:230] for x in said[said.rfind("Failures:"):].split("\n")[1:6] if x.strip()) if "Failures:" in said else "   " + said[-300:])
    clean()
    if a.times:
        print("\n".join("%.1f s  %s" % x for x in sorted(took, reverse=True)[:10]))
    print("lua_tests_alone: %s -- %d of %d files pass alone (%.0f s)" % ("FAIL" if bad else "OK", len(files) - len(bad), len(files), sum(t for t, _ in took)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
