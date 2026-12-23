#!/usr/bin/env python3
"""Every alias, key and trigger of the package runs once without a Lua error.

    python -B tools/check_bodies.py                     # CI: the classes and states of RUNS
    python -B tools/check_bodies.py --all               # every class, with a player and with a denizen as target
    python -B tools/check_bodies.py --only Magi hunt    # one of them

Why. Mudlet shows a Lua error in a window that nobody reads in a fight, and it skips the rest of that body. In v4.7.805 about thirty bodies
stopped at their first line: `nt` until ENEMIES was typed, the warning of a druid's wind-up for each knight, every parry line for everybody.
The Lua tests load one file and make what it needs, so they cannot see a name that nothing makes.

How. The whole package loads in one Lua 5.1 state (tools/check_load.py's order and mock) with the fake client of tools/check_bodies.lua,
`atinstall`, `abinstall` and a login run, and then each body runs on a command or a line that is made from its own pattern: each
alternative, the optional parts in and out, a name for a free word. A trigger that needs several lines gets one for each pattern, and a
prompt trigger gets a prompt. In most worlds the bodies share one state, as in a session, and there a body can make the table that a later
one needs. In the worlds of COLD each body starts from the login: what it made is taken away again. A command that is sent with `nil` in
it counts as an error too.

NOT SEEN: a wrong result, a branch that the made line does not take, the callback of a temporary
trigger that a body makes (those of the load and the login run here, the others in tools/replay_fights.py) and, in the worlds of COLD, a timer that another timer starts, a real server answer, the mapper's own package, the server's own
order of lines (tools/replay_fights.py has those), the bodies of NO_RUN, and the state with no target at all (a new session, or after our
death): about 100 attack commands and lines join `target` to a text, stop there and send nothing (2026-12-22, left as it is). ALLOWED and ALLOWED_COLD hold the bodies that need a state which another line makes. A row
that no longer fails (or a NO_RUN row that runs now) is an error too.

Exit status: 0 = clean, 1 = an error or a stale row, 2 = NOT RUN (no lupa or no yaml).
"""
import concurrent.futures
import contextlib
import glob
import io
import os
import re
import sys
import warnings

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import check_alias_clash as cac  # noqa: E402

WORLD = os.path.join(HERE, "check_bodies.lua")
INSTALL = os.path.join(ROOT, "src_new", "aliases", "levi_ataxia", "for_levi", "levi_062424", "levi", "001_Install.lua")
CLASSES = ["Runewarden", "Infernal", "Paladin", "Unnamable", "Serpent", "Monk", "Magi", "Apostate", "Shaman", "Blademaster", "Bard", "Priest",
           "Druid", "Sentinel", "Sylvan", "Alchemist", "Jester", "Occultist", "Depthswalker", "Pariah", "Psion", "Red Dragon", "Black Dragon",
           "earth Elemental Lord", "fire Elemental Lord", "air Elemental Lord", "water Elemental Lord"]
STATES = ["pvp", "hunt"]  # a player as target, a denizen (a number) as target
RUNS = [("Runewarden", "pvp"), ("Runewarden", "hunt"), ("Magi", "hunt"), ("Shaman", "pvp"), ("Druid", "hunt"), ("earth Elemental Lord", "pvp")]
COLD = [("Runewarden", "pvp"), ("Runewarden", "hunt")]
# end of the path -> why the error is no fault
ALLOWED = {
}
ALLOWED_COLD = {
    "leviticus/734_Close_Capture.lua": "runs only while 732 holds the capture of the corpses open, and 732 makes the list",
    "leviticus/751_Get_Person_1.lua": "in the group that `whogroups` switches on after it made the table",
    "leviticus/754_Print_Results.lua": "the same group as 751",
    "clean-up/011_Capture_Credits.lua": "runs only while 010, the head of the credit list, holds the capture open",
    "clean-up/012_Stop_Capturing_Credits.lua": "the same capture as 011",
    "leviticus/406_Own_Starburst.lua": "our own death takes the target away, on purpose (ataxiaBasher_onDeath)",
    "leviticus/407_Player_Slain.lua": "the same as 406",
    "leviticus/747_Get_Person.lua": "runs only while 746, the head of the ranking, holds the capture open",
    "depthswalker/014_Each_person.lua": "runs only while 013, the head of the list, holds the capture open",
}
# end of the path -> why no line can be made for it
NO_RUN = {
    "wilderness_map/001_GMCP_Map_Catchers.lua": "its pattern is Lua code",
    "wilderness_map/002_GMCP_Rooms.lua": "its pattern is Lua code",
    "wilderness_map/003_GMCP_Wilderness.lua": "its pattern is Lua code",
    "wilderness_map/004_GMCP_Oceans.lua": "its pattern is Lua code",
}


def gen(seq, pick):
    """One text that the parsed pattern matches; `pick` chooses the alternative (1: the optional parts are left out)."""
    out = ""
    for op, arg in seq:
        op = str(op)
        if op == "LITERAL":
            out += chr(arg)
        elif op == "NOT_LITERAL":
            out += "x" if chr(arg) != "x" else "y"
        elif op == "ANY":
            out += "a"
        elif op == "IN":
            out += one_of(arg)
        elif op in ("MAX_REPEAT", "MIN_REPEAT", "POSSESSIVE_REPEAT"):
            low, high, inner = arg[0], int(arg[1]), arg[2]
            unit = gen(inner, pick)
            kind = str(inner[0][0]) if len(inner) == 1 else ""
            if high >= 3 and (kind == "ANY" or (kind == "IN" and unit == "b")):
                out += "" if low == 0 and pick == 1 else "Bob" if low <= 3 else "b" * low
            elif high >= 2 and kind == "IN" and unit == "7":
                out += "42" if low <= 2 else "4" * low
            else:
                out += unit * max(low, 0 if pick == 1 else min(high, 1))
        elif op == "SUBPATTERN":
            out += gen(arg[3], pick)
        elif op == "BRANCH":
            out += gen(arg[1][min(pick, len(arg[1]) - 1)], pick)
        elif op == "ATOMIC_GROUP":
            out += gen(arg, pick)
        elif op == "GROUPREF":
            out += "Bob"
    return out


def one_of(parts):
    kind, value = str(parts[0][0]), parts[0][1]
    if kind == "NEGATE":
        banned = {chr(v) for k, v in parts[1:] if str(k) == "LITERAL"}
        return next(c for c in "Xa 7" if c not in banned)
    if kind == "LITERAL":
        return chr(value)
    if kind == "RANGE":
        return chr(value[0])
    return {"CATEGORY_DIGIT": "7", "CATEGORY_SPACE": " ", "CATEGORY_NOT_WORD": " "}.get(str(value), "b")


def compiled(pattern):
    try:
        return re.compile(re.sub(r"\(\?<(?![=!])", "(?P<", pattern.replace("(?i)", "")))
    except re.error:
        return None


def texts(pattern):
    """Up to four texts that the regex matches."""
    out, rx = [], compiled(pattern)
    for pick in range(6) if rx else ():
        text = gen(cac.sre.parse(rx.pattern), pick)
        if text not in out and rx.search(text):
            out.append(text)
    return out[:4]


def taken(kind, pattern, text):
    """What Mudlet puts into `matches`: ([whole, captures...], {named captures}), or None."""
    if kind != "regex":
        return [pattern], {}
    m = compiled(pattern).search(text)
    if not m:
        return None
    whole = [m.group(0)] + ["" if g is None else g for g in m.groups()]
    return whole, {k: v for k, v in m.groupdict().items() if v is not None}


def bodies(kind):
    """[(path, code, muddler node)] of the active items of one kind."""
    from convert_to_muddler import MuddlerConverter
    conv = MuddlerConverter("src_new", "muddler_project", dry_run=True)
    with contextlib.redirect_stdout(io.StringIO()):
        files = conv._read_lua_files(kind)
        names = conv._build_name_map(kind, files)
        tree = conv._build_muddler_tree(kind, files, names)
    paths = {safe: os.path.relpath(p, ROOT).replace("\\", "/") for p, safe in names.items()}
    out = []

    def walk(nodes, on):
        for node in nodes:
            live = on and node.get("isActive", "yes") == "yes"
            code = node.get("_lua_code") or node.get("script")
            path = paths.get(node.get("_safe_name"), "group " + str(node.get("name")))
            if live and code and code.strip() and "mudlet-mapper" not in path:
                out.append((path, code, node))
            walk(node.get("children", []), live)
    walk(tree, True)
    return out


def is_multiline(path):
    if not path.endswith(".lua"):
        return False
    with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
        return "isMultiline: 'yes'" in handle.read().split("]]--")[0]


def plan():
    """[(path, code, text shown, [matches of each pattern])]: one entry for each run of a body."""
    out = []
    prompt = "5000h, 4000m, 20000e, 20000w cexkdb-"
    for path, code, node in bodies("aliases"):
        rx = compiled(node.get("regex") or "")
        if rx and rx.pattern:
            typed = [c for c in cac.commands(cac.sre.parse(rx.pattern)) if rx.search(c)][:14] + texts(node["regex"])
            for text in dict.fromkeys(typed):
                out.append((path, code, text, [taken("regex", node["regex"], text)]))
    for path, code, _ in bodies("keys"):
        out.append((path, code, "", [([""], {})]))
    for path, code, node in bodies("triggers"):
        rows = [(p.get("pattern") or "", str(p.get("type"))) for p in node.get("patterns") or [] if p.get("pattern") or p.get("type") == "prompt"]
        made = [[""] if kind == "spacer" else [prompt] if kind == "prompt" else texts(pat) if kind == "regex" else [pat] if kind in ("substring", "startOfLine", "exactMatch")
                else [] for pat, kind in rows]
        if is_multiline(path):
            if rows and all(made):
                sets = [([""], {}) if kind == "spacer" else ([prompt], {}) if kind == "prompt" else taken(kind, pat, m[0]) for (pat, kind), m in zip(rows, made)]
                out.append((path, code, " // ".join(m[0] for m in made), sets))
            continue
        if int(node.get("fireLength") or 0) > 0 and not node.get("children") and rows:
            out.append((path, code, "(the next line: a fire length runs the body again)", [([], {})]))
        for (pat, kind), lines in zip(rows, made):
            if kind != "spacer":
                out += [(path, code, text, [([prompt], {}) if kind == "prompt" else taken(kind, pat, text)]) for text in lines]
    return out


def without_run(entries):
    """The paths of the active bodies that no entry runs. A folder with no pattern of its own never runs in Mudlet either."""
    ran = {e[0] for e in entries}
    return sorted({path for kind in ("aliases", "keys", "triggers") for path, _, node in bodies(kind)
                   if path.endswith(".lua") or node.get("patterns") or node.get("regex")} - ran)


def reads_matches(code):
    """An AND trigger's body that reads the global `matches`, which Mudlet leaves empty for it: it does nothing and says nothing."""
    code = re.sub(r"--\[\[.*?\]\]|--[^\n]*", "", code, flags=re.S)
    return bool(re.search(r"(?<![\w.])matches\b", code)) and not re.search(r"local matches\b", code)


def handlers():
    """[(event, function)]: Mudlet calls the function with the name of the script for each event of its header."""
    import yaml
    out = []
    for path in sorted(glob.glob(os.path.join(ROOT, "src_new", "scripts", "**", "*.lua"), recursive=True)):
        with open(path, encoding="utf-8") as handle:
            head = handle.read().split("]]--")[0]
        if "eventHandlers:" in head and "mudlet-mapper" not in path:
            meta = yaml.safe_load(head.replace("--[[mudlet", "", 1)) or {}
            if (meta.get("attributes") or {}).get("isActive", "yes") == "yes":
                out += [(event, meta["name"]) for event in meta.get("eventHandlers") or []]
    return out


def world(cls, state, scripts=None):
    """(the Lua state with the package loaded and a made character logged in, {path: (error, "load" or "login")})."""
    warnings.simplefilter("ignore")
    os.chdir(ROOT)
    import check_load as cl
    from check_orphans import MUDLET_API
    from run_lua_tests import make_runtime
    lua = make_runtime()
    with open(cl.MOCK, encoding="utf-8") as handle:
        lua.execute(handle.read())
    lua.execute(cl.PRELUDE)
    missing = lua.eval("function(n) if _G[n] == nil then _G[n] = function() end end end")
    for name in sorted(MUDLET_API):
        missing(name)
    lua.execute("check_load_tables = {}")
    anything = lua.eval("function(n) _G[n] = check_load_anything() end")
    for name in cl.TABLES:
        anything(name)
    with open(WORLD, encoding="utf-8") as handle:
        lua.execute(handle.read())
    load = lua.eval("function(code, name) local f, e = loadstring(code, '=' .. name); if not f then return e end "
                    "local ok, why = pcall(f); if not ok then return tostring(why) end end")
    bad = {}
    for name, code, _ in cl.scripts() if scripts is None else scripts:
        err = load(code, name)
        if err:
            bad[name] = (err, "load")
    with open(INSTALL, encoding="utf-8") as handle:
        lua.globals().bodies_basher = lua.eval("function(c) return assert(loadstring(c, '=abinstall')) end")(handle.read().split("]]--", 1)[1])
    for event, function in handlers():
        lua.globals().registerAnonymousEventHandler(event, function)
    err = lua.globals().bodies_login(cls, state)
    if err:
        bad["login"] = (err, "login")
    return lua, bad


def temporaries(lua):
    """Runs, as in plan(), of the callback of each temporary trigger that is there after the login."""
    out, temps = [], lua.globals().bodies_temps
    for i in range(1, len(temps) + 1):
        kind, pattern, code = temps[i].kind, temps[i].pattern, temps[i].code
        if code is not None and kind != "line":
            for text in texts(pattern) if kind == "regex" else [pattern]:
                out.append(("temporary trigger " + pattern, code, text, [taken(kind, pattern, text)]))
    return out


def run(cls, state, cold=False, entries=None, scripts=None):
    """(number of runs, {path: (error, text)}) for one class with one kind of target."""
    lua, bad = world(cls, state, scripts)

    def table(values, named=()):
        out = lua.table()
        for i, value in enumerate(values):
            out[i + 1] = value
        for key in named:
            out[key] = named[key]
        return out
    entries = (plan() if entries is None else entries) + temporaries(lua)
    fire = lua.globals().bodies_fire_cold if cold else lua.globals().bodies_fire
    for path, code, text, sets in entries:
        # Mudlet fills `multimatches` for an AND trigger and leaves `matches` empty (TTrigger::execute, 4.19.1 and 5.1.2).
        several = len(sets) > 1 or os.path.isfile(path) and is_multiline(path)
        err = fire(code, path, table([]) if several else table(*sets[-1]), text.split(" // ")[-1], table([table(*s) for s in sets]))
        if err and path not in bad:
            bad[path] = (err, text)
    return len(entries), bad


def report(runs, results, allowed, every=True):
    """Prints the errors that are not allowed and the stale rows; returns the number of them. `every`: False when one world alone runs,
    where a row of another world cannot fail."""
    found, used = {}, set()
    for (cls, state, _), (_, bad) in zip(runs, results):
        for path, (err, text) in bad.items():
            row = next((r for r in allowed if path.endswith(r)), None)
            if row:
                used.add(row)
            else:
                found.setdefault((path, err), (text, []))[1].append("%s/%s" % (cls, state))
    for (path, err), (text, where) in sorted(found.items()):
        print("check_bodies: %s\n    on:    %s\n    error: %s\n    in:    %s" % (path, text[:200], err[:300], ", ".join(where[:6])))
    stale = [r for r in allowed if r not in used] if every else []
    for row in stale:
        print("check_bodies: the ALLOWED row %r no longer fails: delete it" % row)
    return len(found) + len(stale)


def main(argv):
    try:
        import lupa  # noqa: F401
        import yaml  # noqa: F401
    except ImportError as err:
        print("check_bodies: NOT RUN -- %s" % err)
        return 2
    runs = [(c, s, False) for c, s in RUNS] + [(c, s, True) for c, s in COLD]
    if "--all" in argv:
        runs = [(c, s, cold) for c in CLASSES for s in STATES for cold in (False, True)]
    elif "--only" in argv:
        at = argv.index("--only")
        runs = [(argv[at + 1], argv[at + 2], cold) for cold in (False, True)]
    with concurrent.futures.ProcessPoolExecutor(max_workers=min(len(runs), os.cpu_count() or 2, 12)) as pool:
        results = list(pool.map(run, *zip(*runs)))
    halves = [[(r, out) for r, out in zip(runs, results) if r[2] == cold] for cold in (False, True)]
    every = "--only" not in argv
    faults = report(*zip(*halves[0]), ALLOWED, every)
    print("-- each body from the login:")
    faults += report(*zip(*halves[1]), {**ALLOWED, **ALLOWED_COLD}, every)
    silent = without_run(plan())
    for path in silent:
        if not any(path.endswith(row) for row in NO_RUN):
            faults += 1
            print("check_bodies: %s has no run: make a line for it, or give it a row in NO_RUN with the reason" % path)
    for row in NO_RUN:
        if not any(path.endswith(row) for path in silent):
            faults += 1
            print("check_bodies: the NO_RUN row %r has a run now, or is gone: delete it" % row)
    for path, code, _ in bodies("triggers"):
        if is_multiline(path) and reads_matches(code):
            faults += 1
            print("check_bodies: %s needs several lines and reads `matches`, which is empty there: use multimatches[n][m]" % path)
    print("check_bodies: %s -- %d runs of a body in each of %d worlds, %d allowed, %d faults."
          % ("FAIL" if faults else "OK", results[0][0], len(runs), len(ALLOWED), faults))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
