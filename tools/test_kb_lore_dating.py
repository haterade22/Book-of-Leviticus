"""Tests for tools/kb_lore_dating.py: each gate fails on its own fault.

    python -B tools/test_kb_lore_dating.py
"""
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_lore_dating as kl  # noqa: E402


def write(d, name, text):
    p = os.path.join(d, name)
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return p


class Gates(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.tsv = open(kl.TSV, encoding="utf-8").read()
        self.readme = open(kl.README, encoding="utf-8").read()

    def run_with(self, tsv=None, readme=None):
        t = write(self.tmp.name, "t.tsv", self.tsv if tsv is None else tsv)
        r = write(self.tmp.name, "r.md", self.readme if readme is None else readme)
        return kl.problems(t, r)

    def test_the_real_files_pass(self):
        self.assertEqual(kl.problems(), [])

    def test_seconds_of_a_game_day_edited_in_the_readme(self):
        self.assertIn("3606.9", self.readme)
        bad = self.run_with(readme=self.readme.replace("3606.9", "3500.0", 1))
        self.assertTrue(any("per game day" in b for b in bad), bad)

    def test_days_of_an_af_year_edited_in_the_readme(self):
        bad = self.run_with(readme=self.readme.replace("12.52", "13.52"))
        self.assertTrue(any("per AF year" in b for b in bad), bad)

    def test_epoch_edited_in_the_readme(self):
        bad = self.run_with(readme=self.readme.replace("2026-03-16 04:28 UTC", "2026-03-17 04:28 UTC", 1))
        self.assertTrue(any("epoch" in b for b in bad), bad)

    def test_readme_without_the_formula_is_an_error(self):
        with self.assertRaises(ValueError):
            self.run_with(readme="no formula here\n")

    def test_no_group_b_row_fails(self):
        rows = [l for l in self.tsv.split("\n") if not l.startswith("B\t")]
        bad = self.run_with(tsv="\n".join(rows))
        self.assertTrue(any("no group B" in b for b in bad), bad)

    def test_group_b_row_off_the_formula_fails(self):
        rows = self.tsv.split("\n")
        i = next(n for n, l in enumerate(rows) if l.startswith("B\t"))
        f = rows[i].split("\t")
        f[2] = str(int(f[2]) + 40 * 86400)
        rows[i] = "\t".join(f)
        bad = self.run_with(tsv="\n".join(rows))
        self.assertTrue(any("group B" in b and "limit 20" in b for b in bad), bad)

    def test_group_a_source_that_is_a_path_fails(self):
        rows = self.tsv.split("\n")
        i = next(n for n, l in enumerate(rows) if l.startswith("A\t"))
        f = rows[i].split("\t")
        f[1] = "C:/Users/x/lv-news/.tmp/posts/announce_5852.json"
        rows[i] = "\t".join(f)
        bad = self.run_with(tsv="\n".join(rows))
        self.assertTrue(any("not <board>_<id>" in b for b in bad), bad)


if __name__ == "__main__":
    unittest.main()
