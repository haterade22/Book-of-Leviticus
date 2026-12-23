"""Tests for tools/kb_dossiers.py and tools/class_query.py: the class dossier index.

    python -B tools/test_kb_dossiers.py
"""
import json
import os
import sys
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import class_query as cq  # noqa: E402
import kb_dossiers as kd  # noqa: E402


class Build(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data, cls.problems = kd.build()
        cls.rows = cls.data["rows"]

    def test_one_record_per_matrix_row(self):
        m = json.loads(kd.read(kd.MATRIX))["rows"]
        self.assertEqual(list(m), list(self.rows))

    def test_files_current_and_no_problems(self):
        self.assertEqual(kd.check(self.data, self.problems, kd.read_or_empty(kd.OUT_JSON), kd.read_or_empty(kd.OUT_MD)), [])

    def test_every_record_has_the_schema(self):
        for k, r in self.rows.items():
            for f in ("our_offense_built", "kill_routes", "kill_limbs", "gives_pieces", "own_cures", "strengths", "weaknesses", "delays_it",
                      "knowledge", "log_evidence", "live_checks_open", "coming_classleads", "dossier_status"):
                self.assertIn(f, r, k)
            self.assertEqual(sorted(r["knowledge"]), ["believed", "known", "unknown"], k)

    def test_priority_classes_are_written_with_all_lists(self):
        for c in kd.PRIORITY:
            r = self.rows[c]
            self.assertEqual(r["dossier_status"], "written", c)
            for f in ("strengths", "weaknesses", "delays_it"):
                self.assertTrue(r[f], (c, f))
            for kind in ("known", "believed", "unknown"):
                self.assertTrue(r["knowledge"][kind], (c, kind))

    def test_believed_and_unknown_say_how_to_obtain(self):
        for k, r in self.rows.items():
            for kind in ("believed", "unknown"):
                for it in r["knowledge"][kind]:
                    self.assertRegex(it["how_to_obtain"], r"^(game|log|spar|maintainer):\S", (k, it["fact"]))

    def test_gives_comes_from_class_gives(self):
        self.assertIn("impatience", self.rows["Pariah"]["gives_pieces"]["pieces"])
        self.assertNotIn("impatience", self.rows["Bard"]["gives_pieces"]["pieces"])


class Parse(unittest.TestCase):
    def test_status_kind(self):
        self.assertEqual(kd.status_kind("**built** (wave B1)"), "built")
        self.assertEqual(kd.status_kind("**not built**: needs a simulation"), "not built")
        self.assertEqual(kd.status_kind("not a route: damage"), "not a route")

    def test_name_regex_lord_spelling(self):
        self.assertTrue(kd.name_regex("Earthlord").search("an Earth Lord"))
        self.assertIsNone(kd.name_regex("Monk").search("monkshood"))

    def test_missing_source_is_a_problem(self):
        self.assertFalse(kd.source_exists("kb/no/such/file.md:3"))
        self.assertTrue(kd.source_exists("kb/INDEX.md:1"))


class Query(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = cq.load()

    def run_q(self, *args):
        ns = cq.argparse.Namespace(cls=None, spec=None, gives=None, weak_to=None, strong=None, kill_limb=None, route=None, logs_min=None,
                                   open_checks=False, unknown=False, ask=None, built=None, text=None)
        for k, v in zip(args[::2], args[1::2]):
            setattr(ns, k, v)
        return [r["key"] for r in cq.select(self.rows, ns)]

    def test_filters(self):
        self.assertIn("Pariah", self.run_q("gives", "impatience"))
        self.assertNotIn("Bard", self.run_q("gives", "impatience"))
        self.assertIn("Pariah", self.run_q("weak_to", "shield"))
        self.assertIn("Monk", self.run_q("kill_limb", "head"))
        self.assertEqual(self.run_q("cls", "Serpent", "spec", None), ["Serpent"])
        self.assertTrue(all(self.rows[k]["log_evidence"]["total"] >= 3 for k in self.run_q("logs_min", 3)))

    def test_ask_lists_the_maintainer_questions(self):
        ns = cq.argparse.Namespace(unknown=False, ask="maintainer")
        text = cq.knowledge_lines([self.rows["Monk"], self.rows["Pariah"]], ns)
        self.assertIn("ASK: ", text)
        self.assertIn("Tekura", text)
        game = cq.knowledge_lines([self.rows["Serpent"]], cq.argparse.Namespace(unknown=False, ask="game"))
        self.assertIn("ASK: AB HYPNOSIS", game)


if __name__ == "__main__":
    unittest.main(verbosity=1)
