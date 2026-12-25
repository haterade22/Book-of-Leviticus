#!/usr/bin/env python3
"""How often is our picture of the target wrong? Our fight logs run through every trigger of this tree, and each line of the game that
proves an affliction absent or present is compared with what the tracker believed just before it.

    python -B tools/tracker_truth.py                     # every log of kb/raw/logs/ours, the table
    python -B tools/tracker_truth.py <log> ...           # these logs
    python -B tools/tracker_truth.py --rows false/asthma # each fault of one kind, with the history of that affliction
    python -B tools/tracker_truth.py --own               # this tree alone: nothing from the log's rows but the calls of the group
    python -B tools/tracker_truth.py --calls             # was the hit that a call names in front of his last cure, or behind it?
    python -B tools/tracker_truth.py --save <file>       # keep the raw answer; --load <file> prints it again without a replay

tools/v3_replay_accuracy.py feeds the tracker from the log's `+tar` rows and scores one change of V3's weights. This tool runs the
TRIGGERS (tools/replay_fights.py), so a line that no trigger reads, or that one reads wrongly, shows.

ABSENT (an action that the affliction blocks: kb/afflictions/cure-channels.md): a smoke (asthma), an apply (slickness), a tree
(paralysis), a focus (impatience), an eat (anorexia), FITNESS (weariness). FALSE = the tracker said yes (30% or more, haveAff's rule).
PRESENT (he spent a cure, so he had something that it cures): an eat, a focus. MISSED = the tracker believed in none of what that cure
takes (the chance of any is under 30%). An eat can also be a habit, so a MISSED row is an upper limit. A smoke is no proof: most smokes
are for his rebounding.
ALONE = nobody else hit him in the 20 s before the proof: what we could know. In a group the others' venoms have no line that names them.

What the log cannot give is taken from its own rows: our target (`> settarget`), and what our offense had in mind when it struck (a
`+tar` row that our replay did not make on that line is given then, and counted as `given`). The log holds no chat, so a `+tar` row on a
prompt is taken for a call of the group and goes through paAff (not when a trigger of ours made it under ANSWER s before: nobody
calls that fast). One that stands TIMER s or more before the next line came from a timer.

WHAT IT CANNOT SEE. (1) Those rows are what LEVI of that day believed. They fill a hole in this tree's triggers, so a trigger that is
lost can score the same: --own leaves them out, and shows it. (2) FALSE is counted for each affliction, MISSED only when the tracker
believes in NONE of what the cure takes. So a change that takes beliefs away can lower FALSE and hide its cost: judge it by --calls or
by another proof, never by this table alone.

CALLS. A call whose hit line one trigger read, once, in the CALL_BACK s before it, and a cure of his that could take the affliction:
the order of the two is known. SHARE is the rule of ataxia_lateCallV3 (ataxia/001), compared with a fixed limit by its squared error,
also with each fight left out of the choice of the limit once.

CAUSES. A FALSE row takes the cause of the last give before it, or "a guess" when the tracker held it in some branches only (a cure
that could have taken one of several). A MISSED row within NEW s of a new target is the new target's; the others have no visible cause.

Exit status: 0, or 2 = NOT RUN (no lupa, no yaml or no log).
"""
import collections
import functools
import glob
import json
import os
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402
import replay_fights as rf  # noqa: E402

LATE = os.path.join(rf.ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "001_Miscellaneous_Aff_Tracking_Methods.lua")
YES = 0.3
NOBODY = {"You", "Your", "The", "Health", "Balance", "Equilibrium", "System", "Curing"}
ALONE = 20.0
NEW = 10.0
TIMER = 0.015
ANSWER = 0.03
CALL_BACK = 1.2
PROOF = {"smoke": "asthma", "apply": "slickness", "tree": "paralysis", "focus": "impatience", "eat": "anorexia", "fitness": "weariness"}
HERB = {"aurum": "kelp", "plumbum": "goldenseal", "argentum": "lobelia", "ferrum": "ginseng", "magnesium": "bloodroot",
        "stannum": "ash", "cuprum": "bellwort"}
FITNESS = r"^{T} draws a deep, measured breath\.$"
WATCH = r"""
truth_events, truth_where = {}, "?"
registerAnonymousEventHandler("tar afflicted", function(_, a)
  for _, x in ipairs(type(a) == "table" and a or { a }) do truth_events[#truth_events + 1] = "+" .. x .. "\2" .. truth_where end end)
registerAnonymousEventHandler("target cured aff", function(_, a) truth_events[#truth_events + 1] = "-" .. tostring(a) .. "\2" .. truth_where end)
local fire, call = replay_fire, replay_call
function replay_fire(code, name, ...) truth_where = name; return fire(code, name, ...) end
function replay_call(...) truth_where = "a temporary trigger"; return call(...) end
local untill = replay_until
function replay_until(t) truth_where = "a timer"; return untill(t) end
function truth_take() local all = table.concat(truth_events, "\1"); truth_events = {}; return all end
function truth_give(affs, where)
  truth_where = where
  for a in affs:gmatch("%S+") do
    if a == "nodeaf" then a = "sensitivity" end
    if where == "a call of the group" then paAff(a) else tarAffed(a) end
  end
end
--- The chance that he has at least one of these.
function truth_any(list)
  local want, p = {}, 0
  for a in list:gmatch("%S+") do want[a] = true; if simpleAffsV3[a] then return 1 end end
  for _, s in ipairs(afflictionStatesV3) do for a in pairs(want) do if s.affs[a] then p = p + s.prob; break end end end
  return p
end
function truth_curable(kind, herb)
  local t = kind == "smoke" and smokeCureTableV3 or kind == "focus" and focusCurableAffsV3 or (curingTable or {})[herb] or curingTableV3[herb] or {}
  local o = {}
  for k, v in pairs(t) do o[#o + 1] = type(k) == "number" and v or k end
  return table.concat(o, " ")
end
function truth_takes(kind, what)
  if kind == "tree" then return table.concat(treeCurableAffsV3, " ") end
  return (kind == "eat" or kind == "focus" or kind == "smoke") and what and truth_curable(kind, what) or ""
end
"""


CALL, OFFENSE, CLOCK = "a call of the group", "our offense (the log's +tar row)", "a timer (the log's +tar row)"


class Truth(rf.Fight):
    def __init__(self, log, own=False):
        super().__init__(log)
        self.own, self.hits, self.cures, self.calls = own, [], [], []
        self.name, self.log = None, os.path.basename(log)
        self.lua.execute(WATCH)
        self.cmap = om.CureMap()
        self.history, self.out, self.count = collections.deque(maxlen=600), [], collections.Counter()
        self.now, self.other, self.text, self.venoms = 0.0, -1e9, [], []
        # The players of this log: a capital word that starts a line and that also stands inside other lines.
        texts = [r.split(" ", 2)[2] for r in self.rows if r[12:15] == " | " and r.count(" ") > 2]
        inside = collections.Counter(w for t in set(texts) for w in set(re.findall(r"(?<=[a-z,] )[A-Z][a-z]{2,}\b", t)))
        self.people = {w for w in (re.match(r"[A-Z][a-z]{2,}\b", t) for t in set(texts)) if w for w in [w.group()] if inside[w] >= 3} - NOBODY
        self.aim(self.first() or self.g.target)

    def first(self):
        """Our target before the log's first `settarget`: the player that our commands name most (the head line names who attacked us)."""
        named = collections.Counter()
        for row in self.rows:
            if row[12:15] == " > ":
                if row[15:25].lower() == "settarget ":
                    break
                if not row[15:].startswith(("pt ", "tell ", "say ")):
                    named.update(w.title() for w in re.findall(r"[A-Za-z]+", row[15:]) if w.title() in self.people)
        return named.most_common(1)[0][0] if named else None

    def aim(self, name):
        if name == self.name:
            return
        if name != self.g.target:
            self.g.replay_target(name)
        self.name, self.since = name, self.now
        self.pats = [(ch, om._compile(tpl, name)) for ch, tpl, _ in om.UNIVERSAL_LINES if ch != "sip"] + [("fitness", om._compile(FITNESS, name))]
        self.history.clear()
        self.hits, self.cures = [], []
        self.other = -1e9

    def events(self):
        got = [tuple(e.split("\2")) for e in (self.g.truth_take() or "").split("\1") if e]
        self.history.extend((self.now, row, where, self.text[-1] if self.text else "") for row, where in got)
        self.hits = [h for h in self.hits if self.now - h[0] <= CALL_BACK]
        self.hits += [(self.now, row[1:]) for row, where in got if row[0] == "+" and where not in (CALL, OFFENSE, CLOCK, "a timer")]
        return got

    def proofs(self, row, text):
        """What this line proves, read against the belief before it."""
        for kind, pattern in self.pats:
            m = pattern.match(text)
            if not m:
                continue
            gone, alone = PROOF[kind], self.now - self.other > ALONE
            p = float(self.g.getAffProbabilityV3(gone))
            self.note("false" if p >= YES else "right", gone, kind, p, row, alone)
            takes = kind
            if kind in ("eat", "focus"):
                item = self.cmap.eat_item(m.group(1)) if kind == "eat" else kind
                takes = herb = HERB.get(item, item)
                affs = self.g.truth_curable(kind, herb) if item else ""
                if affs:
                    any_of = float(self.g.truth_any(affs))
                    self.note("missed" if any_of < YES else "known", herb, kind, any_of, row, alone)
            self.history.append((self.now, "=" + kind, "", text))
            took = (self.g.truth_takes(kind, takes) or "").split()
            if took:
                self.cures = [c for c in self.cures if self.now - c[0] <= CALL_BACK] + [(self.now, took)]
            return

    def note(self, verdict, what, kind, p, row, alone):
        past = []
        if verdict in ("false", "missed"):
            affs = {what} if verdict == "false" else set((self.g.truth_curable(kind, what) or "").split())
            past = [(round(self.now - t, 2), e, os.path.basename(w), x[:110]) for t, e, w, x in self.history if e[1:] in affs or e[0] == "="][-9:]
        self.out.append([self.log, row, round(self.now, 2), self.name, verdict, what, kind, round(p, 3), alone, past, list(self.text)[-6:], round(self.now - self.since, 2)])

    def give(self, affs, where):
        if where == CALL:
            affs = [a for a in affs if not any(a == h and self.now - t < ANSWER for t, h in self.hits)]
            for a in dict.fromkeys("sensitivity" if a == "nodeaf" else a for a in affs):
                hit = {round(self.now - t, 2) for t, h in self.hits if h == a}
                cure = [self.now - t for t, took in self.cures if a in took and round(self.now - t, 3) < CALL_BACK]
                if len(hit) == 1 and cure:
                    self.calls.append([self.log, a, round(min(cure), 3), int(min(self.now - t for t, h in self.hits if h == a) >= min(cure))])
        elif self.own:
            return
        self.count["given"] += len(affs)
        if affs:
            self.g.truth_give(" ".join(affs), where)
            self.events()

    def play(self):
        start, before, days, given, gave = None, None, 0, [], 0.0
        for number, row in enumerate(self.rows, 2):
            m = rf.ROW.match(row)
            if not m:
                continue
            at = int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3])
            days += before is not None and at < before - rf.DAY / 2
            before, start = at, at if start is None else start
            kind, text = m[4], m[5]
            self.now = at + days * rf.DAY - start
            self.g.replay_until(1000000 + self.now)
            self.events()
            if kind == ">" and text.lower().startswith("settarget "):
                self.aim(text.split()[1].title())
            elif kind == "+tar":
                given, gave = given + text.split(), self.now
            elif kind in ("|", "P"):
                if given and self.now - gave >= TIMER:
                    self.give(given, CLOCK)
                    given = []
                self.lines += 1
                self.prompt = kind == "P"
                if self.prompt:
                    self.g.replay_prompt(self.lines)
                else:
                    self.proofs(number, text)
                    first = re.match(r"[A-Z][a-z]+", text)
                    if first and first.group() != self.name and first.group() in self.people and self.name in text:
                        self.other = self.now
                    dirk = re.match(r"You secrete (\w+) and ", text)
                    if dirk:  # what our offense had put into its lists for this round
                        self.venoms = (self.venoms + [dirk.group(1)])[-2:]
                        self.lua.execute("envenomList, envenomListTwo = {%r}, {%s}" % (self.venoms[0], repr(self.venoms[1]) if len(self.venoms) > 1 else ""))
                    elif not text.startswith("You start") and len(self.venoms) > 1:
                        self.venoms = []
                    self.text = self.text[-7:] + [text]
                self.g.line = text
                self.look(text)
                self.temporaries(text)
                made = [e[1:] for e, _ in self.events() if e[0] == "+"]
                missing = [a for a in given if a not in made and a not in ("curseward", "rebounding", "shield")]
                self.count["made"] += len(made)
                for a in missing:
                    self.count["given %s | %s" % (a, re.sub(r"\b[A-Z][a-z]{2,}\b", "X", text)[:70])] += 1
                self.give(missing, CALL if self.prompt else OFFENSE)
                given = []
            elif kind[1:] in ("aff", "def") and kind[0] in "+-":
                self.g.replay_list("Afflictions" if kind[1:] == "aff" else "Defences", kind[0] == "+", text.strip())
            self.take("a line", text)
        return self


def play(log, own=False):
    fight = Truth(log, own).play()
    return fight.log, dict(fight.count), fight.out, [[p, e, n, t] for (p, e), (n, t) in fight.errors.items()], fight.calls


def order(results):
    """The table of --calls: [log, affliction, seconds from his cure to the call, 1 = the hit was in front of the cure]."""
    calls = [c for r in results for c in r[4]]
    print("tracker_truth --calls: %d calls in %d fights with one hit line and a cure of his that could take the affliction"
          % (len(calls), len({c[0] for c in calls})))
    for low, high in ((0, .05), (.05, .1), (.1, .2), (.2, .25), (.25, .4), (.4, CALL_BACK)):
        rows = [c[3] for c in calls if low <= c[2] < high]
        print("  cure %.2f to %.2f s before the call: the hit in front of it %3d of %3d" % (low, high, sum(rows), len(rows)))
    near = [c for c in calls if c[2] <= .6]
    if not near:
        return

    def error(rule, rows):
        return sum((rule(c[2]) - c[3]) ** 2 for c in rows)

    def limit(s):
        return lambda age: float(age < s)

    def share(s):
        return lambda age: max(0.0, 1 - age / s)
    late = float(re.search(r"^ataxia_CALL_LATE = ([\d.]+)", open(LATE, encoding="utf-8").read(), re.M).group(1)) if os.path.exists(LATE) else .48
    print("  squared error of the %d with a cure 0.6 s or less before: always behind the cure %.1f, SHARE to 0 at %.2f s %.1f"
          % (len(near), error(limit(0), near), late, error(share(late), near)))
    steps = [n / 100 for n in range(4, 62, 2)]
    for name, rule in (("a fixed limit", limit), ("a share", share)):
        left = sum(error(rule(min(steps, key=lambda s: error(rule(s), [c for c in near if c[0] != log]))), [c for c in near if c[0] == log])
                   for log in {c[0] for c in near})
        print("  %s, chosen without the fight that it is judged on: %.1f" % (name, left))


def cause(row):
    """Why the tracker was wrong here, as far as the replay can tell."""
    verdict, what, p, past, since = row[4], row[5], row[7], row[9], row[11]
    if verdict == "missed":
        return "a target taken under %d s ago" % NEW if since < NEW else "no visible cause"
    gives = [where for _, event, where, _ in past if event == "+" + what]
    if gives and gives[-1] == "a call of the group":
        return "a call of the group"
    if p < 0.95:
        return "a guess: a cure that could have taken one of several"
    return "a hit line, a timer or our offense" if gives else "given long before"


def table(results, rows=None):
    count = {who: collections.Counter() for who in ("all", "alone")}
    for _, _, out, *_ in results:
        for r in out:
            for who in ("all", "alone") if r[8] else ("all",):
                count[who][(r[6], r[5], r[4])] += 1
    made, given = (sum(c.get(k, 0) for _, c, *_ in results) for k in ("made", "given"))
    print("tracker_truth: %d logs; landings that the triggers made %d, taken from the log's rows %d; faults in Lua %d"
          % (len(results), made, given, sum(len(e) for _, _, _, e, *_ in results)))
    for title, bad, good in (("ABSENT by an action: the tracker still believed it (FALSE)", "false", "right"),
                             ("PRESENT by a cure he spent: the tracker believed in nothing it takes (MISSED)", "missed", "known")):
        print("\n%s\n  %-30s %18s %22s" % (title, "proof / affliction", "all", "alone with him"))
        keys = sorted({(k, a) for (k, a, v) in count["all"] if v in (bad, good)})
        total = collections.Counter()
        for k, a in keys:
            cells = []
            for who in ("all", "alone"):
                x, n = count[who][(k, a, bad)], count[who][(k, a, bad)] + count[who][(k, a, good)]
                total[who, 0] += x
                total[who, 1] += n
                cells.append("%5d of %5d" % (x, n))
            print("  %-30s %18s %22s" % ("%s / %s" % (k, a), *cells))
        print("  %-30s %18s %22s" % ("ALL", *("%5d of %5d" % (total[w, 0], total[w, 1]) for w in ("all", "alone"))))
        why = {who: collections.Counter(cause(r) for _, _, out, *_ in results for r in out if r[4] == bad and (r[8] or who == "all")) for who in count}
        print("  by cause:")
        for name, n in why["all"].most_common():
            print("  %-60s %5d, alone %d" % (name, n, why["alone"][name]))
    if rows:
        verdict, what = rows.split("/")
        for _, _, out, *_ in results:
            for r in out:
                if r[4] == verdict and what in (r[5], "*"):
                    print("\n%s:%d %s, %s proves %s %s, p %.2f%s" % (r[0], r[1], r[3], r[6], r[4], r[5], r[7], ", alone" if r[8] else ""))
                    for ago, event, where, text in r[9]:
                        print("    %7.2f s before  %-16s %s | %s" % (ago, event, where, text))


def main(argv):
    if "-h" in argv or "--help" in argv:
        print(__doc__)
        return 0
    try:
        import lupa  # noqa: F401
        import yaml  # noqa: F401
    except ImportError as err:
        print("tracker_truth: NOT RUN -- %s" % err)
        return 2
    own, calls = "--own" in argv, "--calls" in argv
    argv, opt = [a for a in argv if a not in ("--own", "--calls")], {}
    for name in ("--rows", "--save", "--load", "--jobs"):
        if name in argv:
            at = argv.index(name)
            opt[name] = argv[at + 1]
            del argv[at:at + 2]
    if "--load" in opt:
        with open(opt["--load"], encoding="utf-8") as handle:
            results = json.load(handle)
    else:
        logs = [os.path.abspath(a) for a in argv] or sorted(glob.glob(os.path.join(rf.ROOT, "kb", "raw", "logs", "ours", "*.log")))
        if not logs:
            print("tracker_truth: NOT RUN -- no log")
            return 2
        results = rf.play_all(logs, int(opt.get("--jobs", 2)), functools.partial(play, own=own))
    if "--save" in opt:
        with open(opt["--save"], "w", encoding="utf-8") as handle:
            json.dump(results, handle)
    if calls:
        order(results)
    else:
        table(results, opt.get("--rows"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
