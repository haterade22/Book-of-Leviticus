"""Tests for tools/fightlog_import.py. The Lua suite cannot reach this Python reader.

    python -B tools/test_fightlog_import.py
"""
import contextlib
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("fightlog_import", os.path.join(HERE, "fightlog_import.py"))
fightlog_import = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fightlog_import)
sys.path.insert(0, HERE)
import live_proof  # noqa: E402  (the module that main() imports)
commands = fightlog_import.commands


class NotFiled(unittest.TestCase):
    """What tools/check_processes.py counts for its row game-fightlog is what --dry-run counts."""
    def test_the_logs_that_an_import_would_copy(self):
        with tempfile.TemporaryDirectory() as d:
            game, dest = os.path.join(d, "P", "fightlogs"), os.path.join(d, "ours")
            os.makedirs(game)
            for name, head in (("2026-12-19_1_A.log", "fight log"), ("2026-12-21_2_B.log", "fight log"), ("2026-12-22_3_C.log", "wade record")):
                with open(os.path.join(game, name), "w", encoding="utf-8", newline="\n") as f:
                    f.write("# LEVI %s | version 4.7.822 | started 2026-12-22 17:55:48 | opponent B | our class Runewarden | our attack\n17:55:48.741 > stand\n" % head)
            with open(os.path.join(game, "2026-12-21_2_B-HOME_PC.log"), "w", encoding="utf-8") as f:
                f.write("a OneDrive conflict copy: no fight of its own")
            with contextlib.redirect_stderr(io.StringIO()):
                logs = fightlog_import.find_logs(d)
            with mock.patch.object(fightlog_import, "DEST", dest), contextlib.redirect_stdout(io.StringIO()):
                with mock.patch.object(sys, "argv", ["x", logs[0]]), mock.patch.object(fightlog_import.os.path, "relpath", return_value="ours"):
                    fightlog_import.main()
                self.assertEqual([os.path.basename(p) for p in fightlog_import.not_filed(logs)], ["2026-12-21_2_B.log"], "one is filed, and a wade record never is")
                with open(logs[0], "a", encoding="utf-8", newline="\n") as f:
                    f.write("17:55:50.000 > touch tree\n")
                self.assertEqual(len(fightlog_import.not_filed(logs)), 2, "a log that grew since is not filed")


class ParkedChecks(unittest.TestCase):
    """A new fight says which parked live checks it can answer; one that is filed already says nothing."""
    def test_a_new_fight_names_the_parked_rows_of_its_class_once(self):
        with tempfile.TemporaryDirectory() as d:
            log, dest = os.path.join(d, "2026-12-19_1_A.log"), os.path.join(d, "ours")
            with open(log, "w", encoding="utf-8", newline="\n") as f:
                f.write("# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent B | our class Monk | our attack\n17:55:48.741 > stand\n")

            spec, md = os.path.join(d, "spec.json"), os.path.join(d, "live-checks.md")       # its own list: the rows of the real one get closed
            with open(spec, "w", encoding="utf-8") as f:
                json.dump({"rows": [], "manual": [{"id": 1, "why": "y"}, {"id": 2, "why": "y"}],
                           "needs": [{"id": 1, "when": "a fight as Monk", "need": "n"}, {"id": 2, "when": "a fight as Magi", "need": "n"}]}, f)
            with open(md, "w", encoding="utf-8") as f:
                f.write("## Open\n\n| # | Check | Where | Release | Filed by |\n|---|---|---|---|---|\n| 1 | c | w | v4.7.600 | x |\n| 2 | c | w | v4.7.600 | x |\n")

            def run(*args):
                out = io.StringIO()
                with mock.patch.object(fightlog_import, "DEST", dest), mock.patch.object(sys, "argv", ["x", log, *args]), \
                        mock.patch.object(live_proof.load_spec, "__defaults__", (spec, None)), mock.patch.object(live_proof, "CHECKS", md), \
                        mock.patch.object(fightlog_import.os.path, "relpath", return_value="ours"), contextlib.redirect_stdout(out):
                    fightlog_import.main()
                return out.getvalue()
            self.assertRegex(run("--dry-run"), r"Parked live checks that this play can answer[^\n]*\n +1  a fight as Monk: 1\n")
            self.assertNotIn("a fight as Magi", run())
            self.assertNotIn("Parked live checks", run())


class Commands(unittest.TestCase):
    def test_a_raw_chain_counts_each_command(self):
        self.assertEqual(commands("queue addclear free stand;combo Sadey a"), ["stand", "combo"])

    def test_a_plain_line_counts_itself(self):
        self.assertEqual(commands("touch shield"), ["touch"])

    def test_an_alias_rewrite_counts_the_commands_in_its_text(self):
        self.assertEqual(commands("setalias lvfree stand/g body/combo Sadey a"), ["stand", "g", "combo"])

    def test_the_queue_line_that_names_the_alias_counts_nothing(self):
        self.assertEqual(commands("queue addclear free lvfree"), [])
        self.assertEqual(commands("queue addclearfull freestand LVFREESTAND"), [])

    def test_the_bash_alias_is_a_round(self):
        # The basher's round alias (ataxia/003 ataxiaBasher_bashRound, docs/plans/alias-bash-round.md), as
        # tools/kb_timing.py ROUND_ALIAS counts it. No lvbash row is captured yet: modelled on the lvfree rows of
        # kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1832-1836.
        self.assertEqual(commands("setalias lvbash stand/kill 1"), ["stand", "kill"])
        self.assertEqual(commands("queue add free lvbash"), [])
        self.assertEqual(commands("setalias lvbash echo lvbash idle"), ["echo"])

    def test_a_test_alias_is_not_a_round(self):
        self.assertEqual(commands("setalias lvprobe say one/say two"), ["setalias"])
        self.assertEqual(commands("queue addclear free lvprobe"), ["lvprobe"])


if __name__ == "__main__":
    unittest.main()
