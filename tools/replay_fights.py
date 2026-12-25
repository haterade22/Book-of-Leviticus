#!/usr/bin/env python3
"""Our recorded fights run again, line by line, through every trigger of the package.

    python -B tools/replay_fights.py                          # every log of kb/raw/logs/ours: the Lua errors
    python -B tools/replay_fights.py <log> ...                # these logs
    python -B tools/replay_fights.py --against <other tree>   # also: which commands does this tree send that the other one does not?
    python -B tools/replay_fights.py --jobs 2                 # two processes, about 100 MB each (default: up to 16)

Not a CI step (all logs: about a minute with --jobs 2): run it before a release that changes a trigger, a tracker or an offense, and read the answer.

Why. tools/check_bodies.py runs each body once on a made line. A fight has the game's own lines in the game's own order, with timers,
prompts and afflictions between them, so a value that is missing only then is found only here (2026-12-22: the venom lists of a dstab
typed by hand, in 23 of our Serpent fights). `--against` answers the question of a review: what else did the change do?

How. The world of tools/check_bodies.py with the class and the opponent of the log's head line; each game line goes through the trigger
tree as Mudlet does it (folders, chains and fire lengths, enableTrigger, several lines within a line delta, temporary triggers); `+aff`, `-aff`, `+def` and
`-def` rows become the GMCP events; the clock and the timers follow the log.

NOT SEEN: aliases and what the maintainer typed, the real vitals (a log has none: they are made), rooms and items, line breaks of a
narrow screen, colour triggers, and whether a command was RIGHT.

Exit status: 0 = no Lua error, 1 = an error, 2 = NOT RUN (no lupa or no yaml, or no log).
"""
import collections
import concurrent.futures
import glob
import io
import contextlib
import json
import os
import re
import subprocess
import sys
import warnings

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import check_bodies as cb  # noqa: E402

ROW = re.compile(r"^(\d\d):(\d\d):(\d\d\.\d+) (\S+) ?(.*)$")
DAY = 86400


class Item:
    """One trigger or folder of the tree."""

    def __init__(self, node, paths, by_name):
        self.path = paths.get(node.get("_safe_name"), "group " + str(node.get("name")))
        self.on = node.get("isActive", "yes") == "yes"
        code = node.get("_lua_code") or node.get("script") or ""
        self.code = code if code.strip() else ""
        self.patterns = []
        for p in node.get("patterns") or []:
            kind, text = str(p.get("type")), p.get("pattern") or ""
            rx = cb.compiled(text) if kind == "regex" else text
            if rx is not None:
                self.patterns.append((kind, rx))
        self.stay, self.open, self.waiting = int(node.get("fireLength") or 0), 0, []
        self.multi, self.delta = cb.is_multiline(self.path), 0
        if self.multi:
            with open(os.path.join(ROOT, self.path), encoding="utf-8") as handle:
                found = re.search(r"conditonLineDelta: (\d+)", handle.read())
            self.delta = int(found.group(1)) if found else 0
        by_name[node.get("name")].append(self)
        self.children = items(node.get("children") or [], paths, by_name)
        self.on_at_load, self.parent, self.index = self.on, None, 0
        for child in self.children:
            child.parent = self


def items(nodes, paths, by_name):
    return [Item(n, paths, by_name) for n in nodes if n.get("name") != "mudlet-mapper"]


def tree():
    """(the top items, {name: [items]})"""
    from convert_to_muddler import MuddlerConverter
    conv = MuddlerConverter("src_new", "muddler_project", dry_run=True)
    with contextlib.redirect_stdout(io.StringIO()):
        files = conv._read_lua_files("triggers")
        names = conv._build_name_map("triggers", files)
        nodes = conv._build_muddler_tree("triggers", files, names)
    paths = {safe: os.path.relpath(p, ROOT).replace("\\", "/") for p, safe in names.items()}
    by_name = collections.defaultdict(list)
    return items(nodes, paths, by_name), by_name


class Tree:
    """The trigger tree of one process, and which of its items a line can touch. A log repeats its lines (22,103 different ones in the
    200,290 of our 71 fights), so the patterns run once for each different text."""

    def __init__(self, top=None):
        self.top, self.by_name = (top, {}) if top else tree()
        self.every, self.always, self.prompts, self.seen = [], [], [], {}
        self.static = collections.defaultdict(list)  # the first letter that a pattern needs ("" = any) -> [(item, kind, pattern)]
        self.number(self.top)

    def number(self, nodes):
        for item in nodes:
            item.index = len(self.every)
            self.every.append(item)
            kinds = {kind for kind, _ in item.patterns}
            if "lua" in kinds:
                self.always.append(item)
            if "prompt" in kinds:
                self.prompts.append(item)
            for kind, pattern in item.patterns:
                if kind in ("regex", "substring", "startOfLine", "exactMatch"):
                    self.static[self.letter(kind, pattern)].append((item, kind, pattern))
            self.number(item.children)

    @staticmethod
    def letter(kind, pattern):
        if kind in ("startOfLine", "exactMatch"):
            return pattern[:1]
        if kind == "regex":
            first = re.match(r"\^([A-Za-z])(?![?*{|])", pattern.pattern)
            if first and "|" not in re.sub(r"\([^()]*\)", "", re.sub(r"\([^()]*\)", "", pattern.pattern)) and not pattern.flags & re.IGNORECASE:
                return first.group(1)
        return ""

    def fresh(self):
        for item in self.every:
            item.on, item.open, item.waiting = item.on_at_load, 0, []
        return self

    def hit(self, text):
        """The items with a pattern that takes this text."""
        got = self.seen.get(text)
        if got is None:
            got = self.seen[text] = {item for letter in {"", text[:1]} for item, kind, pattern in self.static.get(letter, ()) if (
                pattern.search(text) if kind == "regex" else pattern in text if kind == "substring"
                else text.startswith(pattern) if kind == "startOfLine" else text == pattern)}
        return got


TREE = None


class Fight:
    def __init__(self, log):
        global TREE
        warnings.simplefilter("ignore")
        os.chdir(ROOT)
        with open(log, encoding="utf-8", errors="replace") as handle:
            head, *self.rows = handle.read().split("\n")
        opponent, cls = re.search(r"opponent (\w+)", head), re.search(r"our class ([^|]+)", head)
        self.lua, _ = cb.world(cls.group(1).strip() if cls else "Runewarden", "pvp")
        with open(os.path.join(HERE, "replay_fights.lua"), encoding="utf-8") as handle:
            self.lua.execute(handle.read())
        self.g = self.lua.globals()
        TREE = self.tree = (TREE or Tree()).fresh()
        self.awake = set()  # the items that wait for a later line: a chain or a fire length that is open, an AND trigger under way
        self.lines, self.prompt, self.fired, self.errors = 0, False, 0, {}
        self.truth = self.lua.eval("function(c) local f = loadstring(c); if f then local ok, v = pcall(f); return ok and v and true or false end end")
        self.g.enableTrigger = lambda name=None, *_: self.switch(name, True)
        self.g.disableTrigger = lambda name=None, *_: self.switch(name, False)
        self.g.setTriggerStayOpen = self.stay_open
        self.temp, made = {}, self.g.bodies_temps
        self.last = len(made)
        for i in range(1, self.last + 1):  # those of the load and the login
            if made[i].code is not None and made[i].kind != "line":
                self.temporary(made[i].kind, made[i].pattern, made[i].code, made[i].left, i)
        for name, kind in (("tempRegexTrigger", "regex"), ("tempTrigger", "substring"), ("tempExactMatchTrigger", "exactMatch"),
                           ("tempBeginOfLineTrigger", "startOfLine")):
            self.g[name] = lambda pattern="", code=None, left=-1, *_, kind=kind: self.temporary(kind, pattern, code, left)
        self.g.tempLineTrigger = lambda start=1, lines=1, code=None, *_: self.temporary("line", (self.lines + int(start), int(lines)), code, -1)
        self.g.killTrigger = lambda key=None, *_: self.temp.pop(key, None) is not None
        self.g.replay_target(opponent.group(1) if opponent else "Foeman")
        self.take("the first target", "")

    def switch(self, name, on):
        for item in self.tree.by_name.get(name, []):
            item.on = on
        return True

    def stay_open(self, name=None, lines=0, *_):
        for item in self.tree.by_name.get(name, []):
            item.open = int(lines or 0)
            self.awake.add(item)

    def temporary(self, kind, pattern, code, left, key=None):
        self.last = max(self.last, key or self.last + 1)
        rx = cb.compiled(pattern) if kind == "regex" else pattern
        if rx is not None and code is not None:
            self.temp[key or self.last] = [kind, rx, code, int(left) if isinstance(left, (int, float)) and left > 0 else -1, self.lines]
        return key or self.last

    def temporaries(self, text):
        """The temporary triggers that were there before this line. `left`: how often one still fires."""
        for key, row in list(self.temp.items()):
            kind, pattern, code, left, made = row
            if key not in self.temp or made == self.lines:
                continue
            if kind == "line":
                got = ([text], {}) if pattern[0] <= self.lines < pattern[0] + pattern[1] else None
                if self.lines >= pattern[0] + pattern[1] - 1:
                    del self.temp[key]
            else:
                got = self.one(kind, pattern, text)
            if got:
                if left == 1:
                    self.temp.pop(key, None)
                row[3] = left - 1 if left > 1 else left
                self.fired += 1
                self.g.replay_call(code, self.table(*got), text)
                self.take("a temporary trigger", text)

    def table(self, values, named=()):
        out = self.lua.table()
        for i, value in enumerate(values):
            out[i + 1] = value
        for key in named:
            out[key] = named[key]
        return out

    def take(self, path, text):
        for err in filter(None, (self.g.replay_errors() or "").split("\1")):
            key = (path, re.sub(r"\d{5,}", "N", err))
            self.errors.setdefault(key, [0, text])[0] += 1

    def one(self, kind, pattern, text):
        """What one pattern takes from the line, as (matches, named), or None."""
        if kind == "regex":
            m = pattern.search(text)
            if m:
                return [m.group(0)] + ["" if x is None else x for x in m.groups()], {k: v for k, v in m.groupdict().items() if v is not None}
        elif kind == "prompt":
            return ([text], {}) if self.prompt else None
        elif (kind == "substring" and pattern in text) or (kind == "startOfLine" and text.startswith(pattern)) or (kind == "exactMatch" and text == pattern):
            return [pattern], {}
        elif kind == "lua" and self.truth(pattern):
            return [""], {}
        return None

    def fire(self, item, got, text, sets=None):
        if item.code:
            self.fired += 1
            self.g.replay_fire(item.code, item.path, self.table(*got), text, self.table([self.table(*s) for s in sets]) if sets else None)
            self.take(item.path, text)

    def several(self, item, text):
        """An AND trigger: each pattern in its turn, all of them within the line delta of the first."""
        hit, still = False, []
        for at, first, sets, ready in item.waiting + [(0, self.lines, [], self.lines)]:
            if at and self.lines - first > item.delta:
                continue
            while at < len(item.patterns):
                kind, pattern = item.patterns[at]
                if kind == "spacer":
                    ready = self.lines + (int(pattern) if str(pattern).isdigit() else 1)
                    sets = sets + [([""], {})]
                else:
                    got = self.one(kind, pattern, text) if self.lines >= ready else None
                    if not got:
                        break
                    sets = sets + [got]
                at += 1
            if at == len(item.patterns) and sets:
                hit = True
                self.fire(item, ([], {}), text, sets)  # Mudlet leaves `matches` empty here
            elif at:
                still.append((at, first, sets, ready))
        item.waiting = still[-6:]
        return hit

    def look(self, text):
        """One line through the tree: only the items that it can touch, with the folders and chains above them, in the order of the tree."""
        under, known = collections.defaultdict(list), set()
        for item in (*self.tree.hit(text), *self.tree.always, *(self.tree.prompts if self.prompt else ()), *self.awake):
            while item is not None and item not in known:
                known.add(item)
                under[item.parent].append(item)
                item = item.parent
        for nodes in under.values():
            nodes.sort(key=lambda item: item.index)
        self.awake = set()
        self.walk(under[None], text, under)
        self.awake.update(item for item in known if item.open > 0 or item.waiting)

    def walk(self, nodes, text, under):
        for item in nodes:
            if not item.on:
                continue
            if not item.patterns:
                self.walk(under[item], text, under)
                continue
            if item.multi:
                hit = self.several(item, text)
            else:
                hit = False
                for kind, pattern in item.patterns:
                    got = self.one(kind, pattern, text)
                    if got:
                        hit = True
                        self.fire(item, got, text)
                        break  # one run for each line, whichever pattern matched first
            if item.children and (hit or item.open > 0):
                item.open = max(item.open, item.stay) if hit else item.open - 1
                self.walk(under[item], text, under)
            elif not item.children:  # no chain: the fire length runs the body itself again, with nothing captured
                if not hit and item.open > 0:
                    self.fire(item, ([], {}), text)
                item.open = item.stay if hit else max(item.open - 1, 0)

    def play(self):
        start, before, days = None, None, 0
        for row in self.rows:
            m = ROW.match(row)
            if not m:
                continue
            at = int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])
            if before is not None and at < before - DAY / 2:
                days += 1
            before = at
            start = at if start is None else start
            kind, text = m[4], m[5]
            self.g.replay_until(1000000 + at + days * DAY - start)
            self.take("a timer", text)
            if kind in ("|", "P"):
                self.lines += 1
                self.prompt = kind == "P"
                if self.prompt:
                    self.g.replay_prompt(self.lines)
                    self.take("the vitals", text)
                self.g.line = text
                self.look(text)
                self.temporaries(text)
            elif kind[1:] in ("aff", "def") and kind[0] in "+-":
                self.g.replay_list("Afflictions" if kind[1:] == "aff" else "Defences", kind[0] == "+", text.strip())
                self.take("an event", row[13:])
        return self


def play(log):
    """(log, bodies run, commands sent, [[path, error, times, line]])"""
    fight = Fight(log).play()
    sent = fight.g.replay_sent
    return log, fight.fired, [sent[i + 1] for i in range(len(sent))], [[p, e, n, t] for (p, e), (n, t) in fight.errors.items()]


def play_all(logs, jobs=16, work=play):
    """`work` for each log, the largest first, so that no process ends with a long one alone."""
    with concurrent.futures.ProcessPoolExecutor(max(1, min(len(logs), os.cpu_count() or 2, jobs))) as pool:
        return sorted(pool.map(work, sorted(logs, key=lambda log: -os.path.getsize(log))))


def difference(mine, other):
    """[(command, how often more this tree sends it, a log)] over all logs, the largest first."""
    more, where = collections.Counter(), {}
    for (log, _, sent, _), (_, _, old, _) in zip(mine, other):
        here = collections.Counter(sent)
        here.subtract(old)
        for command, n in here.items():
            if n:
                more[command] += n
                where.setdefault(command, os.path.basename(log))
    return [(c, n, where[c]) for c, n in sorted(more.items(), key=lambda x: -abs(x[1])) if n]


def main(argv):
    try:
        import lupa  # noqa: F401
        import yaml  # noqa: F401
    except ImportError as err:
        print("replay_fights: NOT RUN -- %s" % err)
        return 2
    as_json, against = "--json" in argv, None
    if "--against" in argv:
        at = argv.index("--against")
        against = argv[at + 1]
        del argv[at:at + 2]
    jobs = 16
    if "--jobs" in argv:
        at = argv.index("--jobs")
        jobs = int(argv[at + 1])
        del argv[at:at + 2]
    logs = [os.path.abspath(a) for a in argv if not a.startswith("--")] or sorted(glob.glob(os.path.join(ROOT, "kb", "raw", "logs", "ours", "*.log")))
    if not logs:
        print("replay_fights: NOT RUN -- no log")
        return 2
    results = play_all(logs, jobs)
    if as_json:
        print(json.dumps(results))
        return 0
    faults = collections.OrderedDict()
    for log, _, _, errors in results:
        for path, err, times, text in errors:
            row = faults.setdefault((path, err), [0, text, []])
            row[0] += times
            row[2].append(os.path.basename(log))
    for (path, err), (times, text, where) in sorted(faults.items(), key=lambda x: -x[1][0]):
        print("replay_fights: %s\n    on:    %s\n    error: %s\n    in:    %d times in %d fights, %s" % (path, text[:160], err[:300], times, len(where), where[0]))
    if against:
        run = subprocess.run([sys.executable, "-B", os.path.join(against, "tools", "replay_fights.py"), "--json", *logs],
                             capture_output=True, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL, check=False)
        if run.returncode:
            print("replay_fights: the other tree did not run:\n" + (run.stderr or run.stdout)[-600:])
            return 2
        rows = difference(results, json.loads(run.stdout))
        print("Commands: %d differ (+ this tree sends it more often, - the other one)" % len(rows))
        for command, n, log in rows:
            print("  %+5d  %s   (%s)" % (n, command[:150], log))
    print("replay_fights: %s -- %d fights, %d runs of a body, %d different errors."
          % ("FAIL" if faults else "OK", len(results), sum(r[1] for r in results), len(faults)))
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
