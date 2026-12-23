"""Tests for tools/check_herb_pairs.py: a static coin-toss pair fails, a buffer and a pair across herbs pass, an EXEMPT row
passes its pair, and a stale EXEMPT row fails.

    python -B tools/test_check_herb_pairs.py
"""
import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import check_herb_pairs as ch  # noqa: E402

HEADER = "--[[mudlet\ntype: script\nname: x\n]]--\n"


class CheckHerbPairs(unittest.TestCase):
    def run_check(self, code, exempt=None):
        """(exit status, what it said) for one script file holding `code`."""
        with tempfile.TemporaryDirectory() as root:
            d = Path(root) / "scripts" / "serpent"
            d.mkdir(parents=True)
            (d / "001_x.lua").write_text(HEADER + code, encoding="utf-8")
            with mock.patch.object(ch, "SRC", Path(root)), mock.patch.object(ch, "SCAN_DIRS", (Path(root) / "scripts",)), \
                    mock.patch.object(ch, "EXEMPT", exempt or {}), contextlib.redirect_stdout(io.StringIO()) as out:
                status = ch.main(["--check"])
            return status, out.getvalue()

    def test_the_lost_round_fails(self):
        # kalmia beside xentio: asthma is a lock piece of clumsiness's herb (kelp).
        status, said = self.run_check('table.insert(envenomList, "xentio")\ntable.insert(envenomListTwo, "kalmia")\n')
        self.assertEqual(status, 1, said)
        self.assertIn("xentio + kalmia is a coin toss", said)

    def test_the_lost_round_the_other_way_round_fails(self):
        # kalmia first, xentio second: the same pair on the target (the review of 2026-12-17, finding 7).
        status, said = self.run_check('send("dstab Bob kalmia xentio")\n')
        self.assertEqual(status, 1, said)
        self.assertIn("kalmia + xentio is a coin toss: asthma is a lock piece", said)
        self.assertEqual(self.run_check('table.insert(envenomList, "kalmia")\ntable.insert(envenomListTwo, "vernalius")\n')[0], 1)

    def test_a_returned_pair_and_a_string_pair_fail(self):
        self.assertEqual(self.run_check('local function f() return "vernalius", "kalmia" end\n')[0], 1)
        self.assertEqual(self.run_check('send("dstab Bob xentio kalmia")\n')[0], 1)

    def test_buffer_cross_and_paralysis_pass(self):
        code = ('table.insert(envenomList, "xentio")\ntable.insert(envenomListTwo, "vernalius")\n'   # buffer
                'local p = { "curare", "xentio" }\n'                                                # cross
                'local q = { "gecko", "curare" }\n'                                                 # paralysis
                '-- table.insert(envenomList, "xentio") table.insert(envenomListTwo, "kalmia")\n')  # a comment
        status, said = self.run_check(code)
        self.assertEqual(status, 0, said)
        self.assertIn("0 coin toss", said)

    def test_exempt_row_passes_and_a_stale_one_fails(self):
        code = 'table.insert(envenomList, "xentio")\ntable.insert(envenomListTwo, "kalmia")\n'
        key = ("scripts/serpent/001_x.lua", "xentio", "kalmia")
        self.assertEqual(self.run_check(code, {key: "reviewed"})[0], 0)
        status, said = self.run_check('local p = { "curare", "xentio" }\n', {key: "reviewed"})
        self.assertEqual(status, 1, said)
        self.assertIn("stale EXEMPT row", said)

    def test_maps_come_from_kb(self):
        self.assertEqual(ch.venom_affs()["kalmia"], ["asthma"])
        self.assertEqual(ch.herb_of()["clumsiness"], "kelp")
        self.assertNotIn("anorexia", ch.herb_of())
        self.assertEqual(ch.curse_affs()["clumsy"], "clumsiness")


if __name__ == "__main__":
    unittest.main()
