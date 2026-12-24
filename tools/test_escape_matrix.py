"""Tests for tools/escape_matrix.py: the comparison itself, and one real run in which an escape is broken on purpose.

    python -B tools/test_escape_matrix.py
"""
import contextlib
import io
import os
import shutil
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import escape_matrix as em  # noqa: E402

SWARM = os.path.join("src_new", "scripts", "levi_ataxia", "levi", "ataxia", "mnemosyne", "009_Swarm_Tactics.lua")


def quiet(fn, *args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = fn(*args)
    return code, out.getvalue()


SEQ = ("~soon,xoff", "29")


class Compare(unittest.TestCase):
    OLD = {("", "2000"): ("stand/tumble e", "wait", ""), ("legs", "2000d"): ("-+shield", "wait", ""), ("spent", "2000"): ("-", "attack", ""),
           SEQ: ("tumble e", "4.6", "")}

    def judge(self, state, row, old=None):
        new = dict(self.OLD)
        new[state] = row
        return quiet(em.report, old or self.OLD, new, "x")

    def test_the_same_is_a_pass(self):
        self.assertEqual(quiet(em.report, self.OLD, dict(self.OLD), "x")[0], 0)

    def test_another_move_is_shown_and_passes(self):
        code, out = self.judge(("", "2000"), ("stand/e", "wait", ""))
        self.assertEqual(code, 0)
        self.assertIn("stand/tumble e (wait) -> stand/e (wait)", out)

    def test_a_lost_way_out_fails(self):
        code, out = self.judge(("", "2000"), ("-", "wait", ""))
        self.assertEqual(code, 1)
        self.assertIn("1 states lost their way out", out)

    def test_a_shield_is_not_a_way_out_and_a_lost_shield_fails_too(self):
        self.assertEqual(self.judge(("", "2000"), ("-+shield", "wait", ""))[0], 1)
        self.assertEqual(self.judge(("legs", "2000d"), ("-", "wait", ""))[0], 1)

    def test_an_error_in_the_new_version_fails_also_where_nothing_went_before(self):
        self.assertEqual(self.judge(("spent", "2000"), ("-", "attack", "nil value"))[0], 1)

    def test_an_error_in_the_base_is_no_answer(self):
        with self.assertRaises(em.CannotRun):
            em.compare({("", "2000"): ("-", "nil", "base blew up")}, {("", "2000"): ("-", "wait", "")})

    def test_a_sequence_that_waits_beside_him_fails_and_a_second_tumble_does_not(self):
        self.assertEqual(self.judge(SEQ, ("walk e", "19.7", ""))[0], 1)
        self.assertEqual(self.judge(SEQ, ("-", "4.6", ""))[0], 1)
        code, out = self.judge(SEQ, ("walk e tumble w", "9.4", ""))
        self.assertEqual(code, 0)
        self.assertIn("+4.8 s  soon,xoff", out)

    def test_answers_that_prove_nothing_are_no_answer(self):
        row = ("stand/e", "wait", "")
        full = {(str(i), "1"): row for i in range(em.STATES)}
        full.update({("~%d" % i, "29"): ("walk e", "1.0", "") for i in range(em.SEQUENCES)})
        em.check(full, dict(full))
        still = {k: ("-",) + v[1:] for k, v in full.items()}
        short = dict(list(full.items())[1:])
        for old, new in ((still, still), (short, short), (full, short), ({}, {})):
            with self.assertRaises(em.CannotRun):
                em.check(old, new)

    def test_a_run_that_stopped_is_no_answer(self):
        with self.assertRaises(em.CannotRun):
            em.parse("|2000|stand/e|wait|\nBROKEN||||attempt to index a nil value\n")

    def test_an_unknown_base_or_the_same_scripts_are_not_a_pass(self):
        code, out = quiet(em.main, ["--base", "no-such-commit"])
        self.assertEqual(code, 2)
        self.assertIn("NOT RUN", out)
        extract = em.extract
        em.extract = lambda rev, into: shutil.copytree(os.path.join(em.ROOT, "src_new", "scripts"), os.path.join(into, "src_new", "scripts"))
        try:
            code, out = quiet(em.main, [])
        finally:
            em.extract = extract
        self.assertEqual(code, 2)
        self.assertIn("nothing to compare", out)


class RealRun(unittest.TestCase):
    def test_a_broken_escape_is_seen(self):
        work = tempfile.mkdtemp(prefix="levi-escape-matrix-test-")
        try:
            tree = os.path.join(work, "tree")
            for part in ("src_new", "tools"):
                shutil.copytree(os.path.join(em.ROOT, part), os.path.join(tree, part), ignore=shutil.ignore_patterns("__pycache__"))
            with open(os.path.join(tree, SWARM), "a", encoding="utf-8", newline="") as fh:
                fh.write("\nataxia.mnemosyne.swarm._shedCmd = function() return nil end\n")
            old, new = em.run_tree(em.ROOT, work, "old"), em.run_tree(tree, work, "new")
        finally:
            shutil.rmtree(work, ignore_errors=True)
        em.check(old, old)
        self.assertEqual([s for s, row in old.items() if row[2]], [])
        self.assertGreater(sum(1 for row in old.values() if row[0] == "stand/tumble e"), 1000)
        _, _, lost, errors, _ = em.compare(old, new)
        self.assertGreater(len(lost) + len(errors), 100)


if __name__ == "__main__":
    unittest.main()
