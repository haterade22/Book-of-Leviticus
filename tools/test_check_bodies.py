"""Tests for tools/check_bodies.py: a body that raises an error is found, and what the gate makes of a pattern is what Mudlet would take.

    python -B tools/test_check_bodies.py
"""
import contextlib
import io
import os
import sys
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_bodies as cb  # noqa: E402


class Bodies(unittest.TestCase):
    def test_a_made_text_fits_its_pattern(self):
        for pattern in (r"^(\w+) parries the attack\.$", r"^zz(?: (on|off))?$", r"^deal (?<amount>[\d.]+)% to (?<name>\w+)$", r"^(?!tpr$)t?p(la|ra)$"):
            made = cb.texts(pattern)
            self.assertTrue(made, pattern)
            for text in made:
                self.assertTrue(cb.compiled(pattern).search(text))
        self.assertEqual(sorted(cb.texts(r"^zz(?: (on|off))?$")), ["zz", "zz off", "zz on"])

    def test_the_captures(self):
        self.assertEqual(cb.taken("regex", r"^zz(?: (on|off))?$", "zz"), (["zz", ""], {}))
        self.assertEqual(cb.taken("regex", r"^to (?<name>\w+)$", "to Bob"), (["to Bob", "Bob"], {"name": "Bob"}))
        self.assertEqual(cb.taken("exactMatch", "A line.", "A line."), (["A line."], {}))

    def test_an_error_is_found_in_a_body_and_in_its_timer(self):
        def row(path, code, *names):
            return path, code, "x", [([*names], {})]
        rows = [row("good.lua", "local n = matches[2]:upper()", "x", "Bob"), row("nil.lua", "return no_such_table.x", "x"),
                row("timer.lua", "tempTimer(1, function() return no_such_table.x end)", "x"),
                row("syntax.lua", "if then", "x"), ("many.lua", "assert(multimatches[2][2] == 'Bob')", "a // b", [(["a"], {}), (["b", "Bob"], {})])]
        rows += [row("sends.lua", "send('enemy ' .. tostring(nil))", "x"), row("event.lua", "registerAnonymousEventHandler('made', function() return no_such_table.x end); raiseEvent('made')", "x"),
                 row("first.lua", "a_made_table = {}; ataxiaTemp.made = 1", "x"), row("second.lua", "return a_made_table.x, ataxiaTemp.made + 1", "x")]
        ran, bad = cb.run("Runewarden", "pvp", False, rows)
        self.assertGreater(ran, 9 + 20, "the temporary triggers of the login run too")
        self.assertEqual({p for p in bad if p.endswith(".lua")}, {"nil.lua", "syntax.lua", "timer.lua", "sends.lua", "event.lua"})
        cold = cb.run("Runewarden", "pvp", True, rows[-2:])[1]
        self.assertEqual({p for p in cold if p.endswith(".lua")}, {"second.lua"}, "each body starts from the login there")

    def test_an_and_trigger_has_no_matches(self):
        several = [("two.lua", "return matches[2]:upper()", "a // b", [(["a", "Bob"], {}), (["b", "Bob"], {})])]
        self.assertIn("two.lua", cb.run("Runewarden", "pvp", False, several)[1])
        self.assertTrue(cb.reads_matches("if matches[2] then end"))
        self.assertFalse(cb.reads_matches("local x = multimatches[1][2] -- not matches[2]"))

    def test_a_temporary_trigger_of_the_login_runs(self):
        lua, _ = cb.world("Runewarden", "pvp")
        lua.execute("bodies_temps = {}; tempRegexTrigger('^made (\\\\w+)$', function() return no_such_table.x end); killTrigger(tempTrigger('gone', 'x()'))")
        rows = cb.temporaries(lua)
        self.assertEqual([(r[0], r[3][0][0][0].split()[0]) for r in rows], [("temporary trigger ^made (\\w+)$", "made")])
        self.assertIn("no_such_table", lua.globals().bodies_fire(rows[0][1], "x", lua.table(), rows[0][2], None))

    def test_the_report_counts_errors_and_stale_rows(self):
        def count(bad, allowed):
            with contextlib.redirect_stdout(io.StringIO()):
                return cb.report([("Magi", "pvp", False)], [(1, bad)], allowed)
        self.assertEqual(count({}, {}), 0)
        self.assertEqual(count({"a/x.lua": ("nil", "x")}, {}), 1)
        self.assertEqual(count({"a/x.lua": ("nil", "x")}, {"a/x.lua": "why"}), 0)
        self.assertEqual(count({}, {"a/x.lua": "why"}), 1)

    def test_the_plan_reads_the_real_tree(self):
        plan = cb.plan()
        self.assertGreater(len(plan), 4000)
        self.assertTrue(any("fire length" in text for _, _, text, _ in plan), "a body with a fire length and no children runs again")
        self.assertTrue(any(path.endswith("318_Prompt_Trigger.lua") for path, *_ in plan), "a prompt trigger runs too")
        silent = cb.without_run(plan)
        self.assertEqual(len(silent), len(cb.NO_RUN))
        self.assertTrue(all(any(path.endswith(row) for row in cb.NO_RUN) for path in silent))
        self.assertIn(("gmcp.Char.Vitals", "ataxia_Vitals_Update"), cb.handlers())


if __name__ == "__main__":
    unittest.main()
