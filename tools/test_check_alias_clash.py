"""Tests for tools/check_alias_clash.py: two aliases on one command fail, a look-ahead or an allowed pair passes.

    python -B tools/test_check_alias_clash.py
"""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_alias_clash as cac  # noqa: E402


def world(root, files):
    for name, regex, active in files:
        path = os.path.join(root, 'src_new', 'aliases', cac.OURS, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8') as handle:
            handle.write("--[[mudlet\ntype: alias\nhierarchy:\n- %s\nattributes:\n  isActive: '%s'\nregex: %s\n]]--\n"
                         % (os.path.dirname(name), active, regex))


class Clash(unittest.TestCase):
    def found(self, files, allowed=()):
        with tempfile.TemporaryDirectory() as root:
            world(root, files)
            aliases, bad = cac.read_aliases(root)
            self.assertEqual(bad, [])
            return cac.judge(cac.clashes(aliases), list(allowed))

    def test_one_file_name_in_two_class_folders(self):
        new, _ = self.found([('serpent/006_x.lua', '^srd$', 'yes'), ('shikudo/006_x.lua', '^srd$', 'yes')])
        self.assertEqual(list(new.values()), ['srd'])

    def test_the_command_that_broke(self):
        new, _ = self.found([('a.lua', '^tpr$', 'yes'), ('b.lua', r'^t?p(h|tt|rl|r)$', 'yes')])
        self.assertEqual(list(new.values()), ['tpr'])

    def test_the_fix_passes(self):
        new, _ = self.found([('a.lua', '^tpr$', 'yes'), ('b.lua', r'^(?!tpr$)t?p(h|tt|rl|r)$', 'yes')])
        self.assertEqual(new, {})

    def test_a_free_slot_meets_a_word(self):
        new, _ = self.found([('a.lua', r'^locate (\w+)$', 'yes'), ('b.lua', '^locate enemies$', 'yes')])
        self.assertEqual(len(new), 1)

    def test_quoted_and_case_blind(self):
        new, _ = self.found([('a.lua', "'^gu$'", 'yes'), ('b.lua', '"^(?i)gu$"', 'yes')])
        self.assertEqual(len(new), 1)

    def test_an_inactive_alias_does_not_count(self):
        new, _ = self.found([('a.lua', '^gu$', 'yes'), ('b.lua', '^gu$', 'no')])
        self.assertEqual(new, {})

    def test_an_allowed_pair_passes_and_a_stale_row_fails(self):
        pair = [('a.lua', '^gu$', 'yes'), ('b.lua', '^gu$', 'yes')]
        self.assertEqual(self.found(pair, [('b.lua', 'a.lua', 'why')]), ({}, []))
        self.assertEqual(len(self.found(pair[:1], [('b.lua', 'a.lua', 'why')])[1]), 1)

    def test_the_tree(self):
        aliases, _ = cac.read_aliases(cac.ROOT)
        self.assertGreater(len(aliases), 400)


if __name__ == '__main__':
    unittest.main()
