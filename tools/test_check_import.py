"""Tests for tools/check_import.py: it finds a handler and a trigger that an import adds again, a script that raises the second time, and
a typed setting that an import or a restart loses.

    python -B tools/test_check_import.py
"""
import os
import sys
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_import as ci  # noqa: E402
import check_load as cl  # noqa: E402

ROWS = list(cl.scripts())


def faults(code, rows=()):
    return ci.check(list(rows), ROWS + [("test/1.lua", code, False)])


class Import(unittest.TestCase):
    def test_a_handler_with_no_name_is_added_again_and_a_named_one_is_not(self):
        found = faults('registerAnonymousEventHandler("sysLoadEvent", function() end)')
        self.assertEqual(len(found), 1, found)
        self.assertIn("a second handler of sysLoadEvent from test/1.lua:1 (1, then 2)", found[0])
        self.assertEqual(faults('function namedOne() end registerAnonymousEventHandler("sysLoadEvent", "namedOne")'), [])
        self.assertEqual(faults('if keptId then killAnonymousEventHandler(keptId) end '
                                'keptId = registerAnonymousEventHandler("sysLoadEvent", function() end)'), [])

    def test_a_temporary_trigger_that_nobody_kills(self):
        found = faults('tempRegexTrigger("^made twice$", function() end)')
        self.assertEqual(len(found), 1, found)
        self.assertIn("a second temporary regex ^made twice$", found[0])

    def test_a_temporary_alias_that_nobody_kills(self):
        found = faults('tempAlias("^twice$", function() end) tempKey(1, function() end) tempPromptTrigger(function() end)')
        self.assertEqual(len(found), 3, found)
        self.assertIn("a second temporary alias ^twice$", found[0])
        self.assertEqual(faults('if madeId then killAlias(madeId) end madeId = tempAlias("^twice$", function() end)'), [])

    def test_a_script_that_raises_the_second_time(self):
        found = faults('if ranOnce then error("ran twice") end ranOnce = true')
        self.assertEqual(len(found), 1, found)
        self.assertIn("ran twice", found[0])

    def test_a_setting_with_no_row_and_a_row_with_no_setting(self):
        found = faults("", ["serpent.config.noSuchOption"])
        self.assertEqual(len(found), 1, found)
        self.assertIn("it has no row", found[0])

    def test_a_setting_that_nobody_puts_back(self):
        # The store as it is, but nothing listens to the two events.
        found = faults("ataxia_applyKept = function() return 0 end", ["serpent.config.autoEvade"])
        self.assertEqual(found, ["serpent.config.autoEvade: typed false, after an import true",
                                 "serpent.config.autoEvade: typed false, after a restart true"])

    def test_a_default_that_is_what_the_player_typed(self):
        # The script keeps its table over an import, and the row does not say the default.
        with open(ci.KEPT, encoding="utf-8") as handle:
            code = handle.read().split("]]--", 1)[1]
        code = code.replace('"mm adaptive", true}', '"mm adaptive"}')
        found = faults(code, ["magi.offense.config.adaptive"])
        self.assertEqual(found, ["magi.offense.config.adaptive: the script sets true, and after an import false counts as the default"])

    def test_an_option_with_its_own_file_that_the_script_sets_again(self):
        self.assertEqual(faults("ldm.enabled = true"), ["ldm.enabled: typed false, after an import true"])

    def test_the_rows_are_read_and_the_package_is_clean(self):
        rows = ci.paths()
        self.assertGreaterEqual(len(rows), 26)
        self.assertEqual(len(rows), len(set(rows)))
        self.assertEqual(ci.check(rows), [])


if __name__ == "__main__":
    unittest.main()
