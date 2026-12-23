"""Tests for tools/check_pronouns.py: a slot that names he/she only fails, the fae form passes.

    python -B tools/test_check_pronouns.py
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
import check_pronouns as cp  # noqa: E402

HEADER = "--[[mudlet\ntype: trigger\nname: x\nattributes:\n  isActive: 'yes'\npatterns:\n%s]]--\n%s\n"


class CheckPronouns(unittest.TestCase):
    def run_check(self, patterns=(), code="echo('x')", exempt=None):
        """(exit status, what it said) for one trigger file: patterns are (YAML text, type) rows."""
        with tempfile.TemporaryDirectory() as root:
            trig = Path(root) / 'triggers'
            trig.mkdir()
            rows = "".join("- pattern: %s\n  type: %d\n" % row for row in patterns)
            (trig / '1.lua').write_text(HEADER % (rows, code), encoding='utf-8')
            (Path(root) / 'scripts').mkdir()
            with mock.patch.object(cp, 'SRC', Path(root)), mock.patch.object(cp, 'SCAN_DIRS', (trig, Path(root) / 'scripts')), \
                    mock.patch.object(cp, 'EXEMPT', exempt or {}), contextlib.redirect_stdout(io.StringIO()) as out:
                return cp.main(['--check']), out.getvalue()

    def test_gendered_only_slots_fail(self):
        for pat in (r"^(\w+) clenches (his|her) fists\.$", r"^(\w+) is hit, but (he|she) ducks\.$",
                    r"^(\w+) hits (?:him|her)\.$", r"^(\w+) frees (himself|herself)\.$", r"^(\w+) swings h(?:is|er) head\.$",
                    r"^(\w+) falls as s?he sleeps\.$", r"^(\w+) kicks his leg\.$", r"^(His|Her) health is at 5\.$",
                    r"^(?:He|She|It|They) has 5% health\.$"):
            status, said = self.run_check([(pat, 1)])
            self.assertEqual(status, 1, pat)
            self.assertIn("FAIL", said)

    def test_the_fae_form_passes(self):
        for pat in (r"^(\w+) clenches (his|her|faes) fists\.$", r"^(\w+) is hit, but (he|she|fae) ducks\.$",
                    r"^(\w+) hits (?:him|her|faen)\.$", r"^(\w+) frees (himself|herself|faenself)\.$",
                    r"^(\w+) swings (?:h(?:is|er)|faes) head\.$", r"^(\w+) falls as (?:s?he|fae) sleeps\.$",
                    r"^(\w+) kicks (?:his|her|faes) leg\.$", r"^(His|Her|Faes) health is at 5\.$",
                    r"^(?:He|She|It|They|Fae) has 5% health\.$"):
            status, said = self.run_check([(pat, 1)])
            self.assertEqual((status, "OK" in said), (0, True), pat)

    def test_fixed_text_is_not_a_player_line(self):
        # a denizen (no player slot) and plain text (it cannot hold a name) are counted, never flagged
        self.assertEqual(self.run_check([(r"^A daemonic hyena snarls as she hurls herself at you,", 1)])[0], 0)
        self.assertEqual(self.run_check([("A moon bear rears onto his back paws.", 3)])[0], 0)
        self.assertEqual(self.run_check([("reaches into her robes", 0)])[0], 0)

    def test_a_lua_literal_that_is_compared_or_matched(self):
        bad = 'if line == person .. " twists his body out of harm\'s way." then end'
        status, said = self.run_check(code=bad)
        self.assertEqual((status, "lua literal" in said), (1, True))
        self.assertEqual(self.run_check(code='if x:match("^(%a+) clenches her fists") then end')[0], 1)
        good = 'if tostring(line):match("^" .. person .. " twists %a+ body out of harm\'s way%.$") then end'
        self.assertEqual(self.run_check(code=good)[0], 0)
        # an echo or a comment that says "his" is not a line match
        self.assertEqual(self.run_check(code='echo("his order") -- x == "his"')[0], 0)

    def test_exempt_row_must_name_a_real_line(self):
        pat = [(r"^(\w+) clenches (his|her) fists\.$", 1)]
        key = ('triggers/1.lua', r"^(\w+) clenches (his|her) fists\.$")
        self.assertEqual(self.run_check(pat, exempt={key: 'reviewed'})[0], 0)
        status, said = self.run_check([(r"^(\w+) clenches (his|her|faes) fists\.$", 1)], exempt={key: 'reviewed'})
        self.assertEqual((status, "no such line" in said), (1, True))

    def test_the_tree_is_clean(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            status = cp.main(['--check'])
        self.assertEqual(status, 0, out.getvalue())


if __name__ == '__main__':
    unittest.main()
