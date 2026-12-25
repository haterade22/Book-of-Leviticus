"""Tests for tools/replay_fights.py: lines reach the triggers as in Mudlet, and an error or another command is reported.

    python -B tools/test_replay_fights.py
"""
import collections
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import replay_fights as rf  # noqa: E402

LOG = """# opponent Foeman | our class Runewarden | made by a test
23:59:58.000 | first
23:59:59.000 | second
00:00:01.000 | nothing
00:00:01.500 | first
00:00:02.000 | nothing
00:00:02.500 | second
00:00:03.000 P H: Full, M: Full, E: Full, W: Full cexkdb-
00:00:04.000 +aff asthma
"""


def item(name, code, *patterns, multi=False, delta=0, on=True, stay=0):
    out = rf.Item({"name": name, "script": code, "isActive": "yes" if on else "no", "fireLength": stay,
                   "patterns": [{"type": k, "pattern": p} for k, p in patterns]}, {}, collections.defaultdict(list))
    out.path, out.multi, out.delta = name, multi, delta
    return out


def chest(name, *children, on=True):
    out = item(name, "", on=on)
    out.children = list(children)
    for child in children:
        child.parent = out
    return out


class Replay(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "made.log")
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(LOG)
            fight = rf.Fight(path)
        timer = "tempTimer(1, function() send('timer at ' .. (getEpoch() - 1000000)) end)"
        fight.tree = rf.Tree([item("one", "send('one ' .. matches[2])", ("regex", r"^(f\w+)t$")), item("late", timer, ("exactMatch", "first")),
                     item("both", "send('both ' .. multimatches[2][1])", ("substring", "first"), ("substring", "second"), multi=True, delta=1),
                     item("off", "send('off')", ("substring", "first"), on=False), item("prompt", "send('prompt')", ("prompt", "")),
                     item("bad", "return no_such_table.x", ("startOfLine", "sec")), item("nil", "send('look ' .. tostring(nil))", ("prompt", "")),
                     item("or", "send('or')", ("substring", "first"), ("regex", "^first$")),
                     item("empty", "send('several ' .. #matches)", ("substring", "first"), ("substring", "second"), multi=True, delta=1),
                     item("again", "send('again ' .. #matches)", ("exactMatch", "first"), stay=1),
                     item("temp", "tempRegexTrigger('^(sec)ond$', function() send('temp ' .. matches[2]) end, 1)", ("exactMatch", "first")),
                     chest("open", item("inside", "send('inside')", ("substring", "first"))), chest("shut", item("never", "send('never')", ("substring", "first")), on=False)])
        fight.g.replay_sent = fight.lua.table()
        fight.errors.clear()
        fight.play()
        cls.fight, cls.sent = fight, [fight.g.replay_sent[i + 1] for i in range(len(fight.g.replay_sent))]

    def test_each_kind_of_pattern_and_a_trigger_that_is_off(self):
        self.assertEqual((self.sent.count("one firs"), self.sent.count("off"), self.sent.count("prompt")), (2, 0, 1))
        self.assertEqual((self.sent.count("inside"), self.sent.count("never")), (2, 0), "a folder that is off keeps its triggers off")

    def test_the_rules_of_mudlet_for_a_run(self):
        self.assertEqual(self.sent.count("or"), 2, "one run for a line that two patterns match")
        self.assertEqual((self.sent.count("several 0"), self.sent.count("several 1")), (1, 0), "an AND trigger has no matches")
        self.assertEqual((self.sent.count("again 1"), self.sent.count("again 0")), (2, 2), "the fire length runs the body again, with nothing captured")
        self.assertEqual(self.sent.count("temp sec"), 2, "a temporary trigger fires on a later line, once")

    def test_two_lines_match_inside_the_line_delta_only(self):
        self.assertEqual(self.sent.count("both second"), 1)

    def test_a_timer_follows_the_clock_of_the_log_past_midnight(self):
        self.assertEqual([s for s in self.sent if s.startswith("timer")], ["timer at 1", "timer at 4.5"])

    def test_errors_and_a_command_with_nil_are_reported(self):
        found = {path: times for (path, _), (times, _) in self.fight.errors.items() if path in ("bad", "nil")}
        self.assertEqual(found, {"bad": 2, "nil": 1})

    def test_the_difference_of_two_versions(self):
        mine, other = [("a.log", 1, ["x", "x", "y"], [])], [("a.log", 1, ["x", "y", "z"], [])]
        self.assertEqual(sorted(rf.difference(mine, other)), [("x", 1, "a.log"), ("z", -1, "a.log")])


if __name__ == "__main__":
    unittest.main()
