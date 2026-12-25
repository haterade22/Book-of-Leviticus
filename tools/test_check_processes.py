#!/usr/bin/env python3
"""Tests of the decisions of tools/check_processes.py: each judge gets made-up evidence and must give the status a person expects."""
import ast
import io
import os
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_processes as cp  # noqa: E402

NOW = time.mktime(time.strptime("2026-12-07 09:30", "%Y-%m-%d %H:%M"))


class Judges(unittest.TestCase):
    def test_task(self):
        self.assertEqual(cp.judge_task({"found": True, "last": NOW - 600, "result": 0}, 900, NOW)[0], "OK")
        self.assertEqual(cp.judge_task({"found": True, "last": NOW - 3600, "result": 0}, 900, NOW)[0], "LATE", "two runs missed")
        self.assertEqual(cp.judge_task({"found": True, "last": NOW - 600, "result": 1}, 900, NOW)[0], "FAIL")
        self.assertEqual(cp.judge_task({"found": True, "last": NOW - 60, "result": 0x41301}, 900, NOW)[0], "OK", "it runs now")
        self.assertEqual(cp.judge_task({"found": False}, 900, NOW)[0], "FAIL")
        self.assertEqual(cp.judge_task({"found": True, "state": "Disabled", "result": 0}, 900, NOW)[0], "LATE")
        self.assertEqual(cp.judge_task(None, 900, NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_task({"found": True, "last": None, "result": 0x41303}, 900, NOW)[0], "LATE", "never ran yet")

    def test_refresh(self):
        log = ("--- 2026-12-04 05:20 run\nreview opened pull request 178\n"
               "--- 2026-12-07 05:20 run\nnot due: the last run was 2026-12-04, and 7 days lie between two runs\n")
        self.assertEqual(cp.judge_refresh(log, NOW), ("OK", "last run 2026-12-07; last review 2026-12-04"))
        self.assertEqual(cp.judge_refresh(log.replace("2026-12-07 05:20", "2026-12-03 05:20"), NOW)[0], "LATE", "no run for 4 days")
        old = "--- 2026-12-07 05:20 run\nnot due: the last run was 2026-11-20, and 7 days lie between two runs\n"
        self.assertEqual(cp.judge_refresh(old, NOW)[0], "LATE", "the weekly review is 17 days old")
        self.assertEqual(cp.judge_refresh("--- 2026-12-07 05:20 run\nTraceback (most recent call last):\n", NOW)[0], "FAIL")
        self.assertEqual(cp.judge_refresh(None, NOW)[0], "UNVERIFIED")

    def test_wade_rows(self):
        self.assertEqual(cp.judge_wade_report({"report_at": NOW - 3600}, NOW)[0], "OK")
        self.assertEqual(cp.judge_wade_report({"report_at": NOW - 30 * 3600}, NOW)[0], "LATE")
        behind = cp.judge_wade_report({"report_at": NOW - 3600, "left_alone": "99.1.0"}, NOW)
        self.assertEqual(behind[0], "LATE")
        self.assertIn("99.1.0", behind[1])
        self.assertEqual(cp.judge_wade_report({"report_at": NOW - 3600, "left_alone": None}, NOW)[0], "OK")
        self.assertEqual(cp.judge_deaths({"a": NOW - 7200, "b": NOW - 60}, {"a"}, NOW), ("OK", "2 deaths written, 1 explained"),
                         "b is a minute old: the task has an hour")
        self.assertEqual(cp.judge_deaths({"a": NOW - 7200}, set(), NOW)[0], "LATE")
        # a death outside the tower (020 slainOutside) is never explained (tools/wade_death.py logs()): it is not late
        self.assertEqual(cp.judge_deaths({"a": NOW - 7200, "out_2026-12-07_110001": NOW - 7200}, {"a"}, NOW),
                         ("OK", "1 deaths written, 1 explained"))
        self.assertEqual(cp.judge_fixes(["fix 2026-12-07_090217: waits, 3 fixes are ready and not released: x"])[0], "LATE")
        self.assertEqual(cp.judge_fixes(["fix a: made death/a", "other"])[0], "OK")
        self.assertEqual(cp.judge_fixes([])[0], "UNVERIFIED")
        # a death that a person closed (`wade_report.py done`) is OK though the automatic fix failed (issue 185, 2026-12-18)
        failed = ["fix a: failed tools/ci_local.py fails: x"]
        self.assertEqual(cp.judge_fixes(failed, {"a": {"fix": "failed"}})[0], "FAIL")
        self.assertEqual(cp.judge_fixes(failed, {"b": {"fix": "done", "title": "v1"}})[0], "FAIL", "another death was closed")
        self.assertEqual(cp.judge_fixes(failed, {"a": {"fix": "done", "title": "v1"}}), ("OK", "fix a closed: v1"))
        self.assertEqual(cp.judge_review(["review: no (0 new finished wades in the log, 3 are needed)"])[0], "OK")
        self.assertEqual(cp.judge_review(["review: failed: claude exited 1"])[0], "FAIL")

    def test_news_watch_row(self):
        self.assertEqual(cp.judge_news(None, NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_news({"ok_at": NOW - 3600}, NOW)[0], "OK")
        self.assertEqual(cp.judge_news({"ok_at": NOW - 30 * 3600, "errors": ["news.json: DNS"]}, NOW)[0], "LATE")
        self.assertEqual(cp.judge_news({"errors": ["news.json: DNS"]}, NOW)[0], "LATE")

    def test_the_raw_records(self):
        self.assertEqual(cp.judge_raw(None, 0, NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_raw({}, 3, NOW)[0], "OK")
        self.assertEqual(cp.judge_raw({"a.log": NOW - 600}, 3, NOW)[0], "OK")
        late = cp.judge_raw({"a.log": NOW - 2 * 3600}, 3, NOW)
        self.assertEqual(late[0], "LATE")
        self.assertIn("a.log", late[1])

    def test_the_fight_log_row_counts_what_is_not_filed(self):
        # 2026-12-24: two fights were not filed, and the row said UNVERIFIED for weeks.
        logs = ["p/2026-12-19_1_A.log", "p/2026-12-21_135420_Titonus.log", "p/2026-12-22_175548_Minkai.log"]
        self.assertEqual(cp.judge_fightlogs([], [])[0], "UNVERIFIED")
        self.assertEqual(cp.judge_fightlogs(logs, []), ("OK", "3 logs, 0 logs not filed; newest 2026-12-22"))
        late = cp.judge_fightlogs(logs, logs[1:])
        self.assertEqual(late[0], "LATE")
        self.assertIn("2 logs not filed: 2026-12-21_135420_Titonus.log, 2026-12-22_175548_Minkai.log", late[1])

    def test_the_row_reads_the_profile_through_the_importer(self):
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(os.path.join(d, "fightlogs"))
            with open(os.path.join(d, "fightlogs", "2026-12-22_1_B.log"), "w", encoding="utf-8") as f:
                f.write("# LEVI fight log | version 4.7.822\n")
            nothing = lambda *a, **k: (None, "not run in a test")
            with mock.patch.object(cp, "PROFILE", d), mock.patch.object(cp, "WADES", os.path.join(d, "w")), mock.patch.object(cp, "run", nothing), \
                    mock.patch.object(cp.wade_raw, "client_folder", return_value=os.path.join(d, "raw")):
                row = next(r for r in cp.rows() if r["id"] == "game-fightlog")
            self.assertEqual(row["status"], "LATE")
            self.assertIn("1 log not filed: 2026-12-22_1_B.log", row["evidence"])

    def test_one_fight_log_that_cannot_be_read_stops_no_other_row_and_a_copy_is_no_fight(self):
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(os.path.join(d, "fightlogs"))
            for name in ("2026-12-22_1_B.log", "2026-12-22_1_B-HOME_PC.log"):
                with open(os.path.join(d, "fightlogs", name), "w", encoding="utf-8") as f:
                    f.write("# LEVI fight log | version 4.7.822\n")
            nothing = lambda *a, **k: (None, "not run in a test")
            seen = []
            def locked(paths):
                seen.extend(os.path.basename(p) for p in paths)
                raise PermissionError(13, "Permission denied", paths[0])
            with mock.patch.object(cp, "PROFILE", d), mock.patch.object(cp, "WADES", os.path.join(d, "w")), mock.patch.object(cp, "run", nothing), \
                    mock.patch.object(cp.wade_raw, "client_folder", return_value=os.path.join(d, "raw")), \
                    mock.patch.object(cp.fightlog_import, "not_filed", locked), mock.patch.object(cp.sys, "stderr", io.StringIO()):
                rows = {r["id"]: r for r in cp.rows()}
            self.assertEqual(seen, ["2026-12-22_1_B.log"])
            self.assertEqual((rows["game-fightlog"]["status"], rows["game-fightlog"]["evidence"]), ("UNVERIFIED", "a fight log could not be read: 2026-12-22_1_B.log"))
            self.assertIn("timer-bard", rows)                       # a row that stands after it

    def test_live_proof_and_strategy_rows(self):
        ok = {"at": NOW - 3600, "rows": {"101": {"status": "PROVEN", "posted": {"ok": True, "tries": 1}}}}
        self.assertEqual(cp.judge_live_proof({"live_proof": ok}, NOW)[0], "OK")
        self.assertEqual(cp.judge_live_proof({"live_proof": dict(ok, at=NOW - 30 * 3600)}, NOW)[0], "LATE")
        self.assertEqual(cp.judge_live_proof({}, NOW)[0], "UNVERIFIED")
        refused = {"at": NOW, "rows": {"101": {"status": "PROVEN", "posted": {"ok": False, "tries": 3}}}}
        self.assertEqual(cp.judge_live_proof({"live_proof": refused}, NOW)[0], "FAIL")
        self.assertEqual(cp.judge_strategy({"strategy_at": NOW - 86400, "strategy_last": {"key": "k", "posted": True}}, NOW)[0], "OK")
        self.assertIn("NOT posted", cp.judge_strategy({"strategy_at": NOW - 86400, "strategy_last": {"key": "k", "posted": False}}, NOW)[1])
        self.assertEqual(cp.judge_strategy({"strategy_at": NOW - 9 * 86400}, NOW)[0], "LATE")
        self.assertEqual(cp.judge_strategy({}, NOW)[0], "UNVERIFIED")

    def test_the_python_stdin_hook_row(self):
        copy = {"hooks": {"PreToolUse": [{"matcher": "Bash|PowerShell", "hooks": [{"type": "command", "command": "x"}]}]}}
        installed = {"hooks": {"PreToolUse": copy["hooks"]["PreToolUse"] + [{"matcher": "Other"}]}}
        runs = [(NOW - 3600, "pass", "python-stdin: ls"), (NOW - 600, "block", "python-stdin: python -")]
        self.assertEqual(cp.judge_hook(installed, copy, runs, NOW, True), ("OK", "installed; 2 calls in 26 h, 1 blocked"))
        self.assertEqual(cp.judge_hook({}, copy, runs, NOW, True)[0], "FAIL", "not installed")
        changed = {"hooks": {"PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "x"}]}]}}
        self.assertEqual(cp.judge_hook(changed, copy, runs, NOW, True)[0], "FAIL", "the settings differ from the copy in git")
        self.assertEqual(cp.judge_hook(None, copy, runs, NOW, True)[0], "FAIL")
        self.assertEqual(cp.judge_hook(installed, copy, runs, NOW, False)[0], "FAIL", "the hook file is gone")
        self.assertEqual(cp.judge_hook(installed, copy, runs + [(NOW - 60, "error", "number-labels: ValueError")], NOW, True),
                         ("FAIL", "1 run lines say error in 26 h: the hook failed open (.wades/repeats/); last number-labels: ValueError"))
        self.assertEqual(cp.judge_hook(installed, copy, [(NOW - 30 * 3600, "pass", "python-stdin: ls")], NOW, True)[0], "LATE")
        self.assertEqual(cp.judge_hook(installed, {}, runs, NOW, True)[0], "FAIL", "no copy in git")

    def test_the_task_ledger_rows(self):
        hooks = {"hooks": {"SessionStart": [{"hooks": [{"command": "python tools/task_ledger.py session-start"}]}],
                           "Stop": [{"hooks": [{"command": "python tools/task_ledger.py stop"}]}]}}
        self.assertEqual(cp.judge_ledger_task({"found": False}, 1800, NOW)[0], "LATE", "not installed waits for the install")
        self.assertEqual(cp.judge_ledger_task({"found": True, "last": NOW - 600, "result": 0}, 1800, NOW)[0], "OK")
        self.assertEqual(cp.judge_ledger_task({"found": True, "last": NOW - 600, "result": 1}, 1800, NOW)[0], "FAIL")
        self.assertEqual(cp.judge_ledger_task(None, 1800, NOW)[0], "UNVERIFIED")
        ok = cp.judge_ledger_alarm(NOW - 600, NOW - 3600, NOW - 600, NOW)
        self.assertEqual(ok[0], "OK")
        # the second, independent age check: silence of 90 minutes alarms, 89 minutes does not
        self.assertEqual(cp.judge_ledger_alarm(NOW - 89 * 60, NOW - 600, NOW - 600, NOW)[0], "OK")
        late = cp.judge_ledger_alarm(NOW - 91 * 60, NOW - 600, NOW - 600, NOW)
        self.assertEqual(late[0], "FAIL")
        self.assertIn("audit", late[1])
        self.assertEqual(cp.judge_ledger_alarm(NOW - 600, NOW - 25 * 3600, NOW - 600, NOW)[0], "FAIL", "backup older than a day")
        self.assertEqual(cp.judge_ledger_alarm(NOW - 600, NOW - 600, NOW - 3 * 3600, NOW)[0], "FAIL", "board older than 2 h")
        self.assertEqual(cp.judge_ledger_alarm(NOW - 600, NOW - 600, None, NOW)[0], "FAIL", "no board page")
        self.assertEqual(cp.judge_ledger_alarm(None, None, None, NOW)[0], "UNVERIFIED", "nothing written yet")
        self.assertEqual(cp.judge_ledger_alarm(None, None, None, NOW, data_home=False)[0], "UNVERIFIED")
        failed = cp.judge_ledger_alarm(NOW - 600, NOW - 600, NOW - 600, NOW, backup_error="PermissionError: the folder is full")
        self.assertEqual(failed[0], "FAIL", "a failed last backup try is a FAIL at once, whatever the time of the last good one")
        self.assertIn("PermissionError", failed[1])
        runs = [(NOW - 600, "pass"), (NOW - 300, "block")]
        self.assertEqual(cp.judge_ledger_hooks(hooks, runs, NOW), ("OK", "installed; 2 runs in 26 h, 1 blocked a stop"))
        self.assertEqual(cp.judge_ledger_hooks({}, runs, NOW)[0], "LATE", "not installed")
        self.assertEqual(cp.judge_ledger_hooks(None, runs, NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_ledger_hooks(hooks, runs + [(NOW - 60, "error")], NOW)[0], "FAIL", "failed open")
        self.assertEqual(cp.judge_ledger_hooks(hooks, [], NOW)[0], "UNVERIFIED", "no run line ever")
        self.assertEqual(cp.judge_ledger_hooks(hooks, [(NOW - 30 * 3600, "pass")], NOW)[0], "LATE", "no run in 26 h")

    def test_the_ledger_evidence_reads_the_data_folder(self):
        old = {k: os.environ.get(k) for k in ("LEVI_TASKS", "LEVI_START_SETTINGS")}
        with tempfile.TemporaryDirectory() as d:
            try:
                os.environ["LEVI_TASKS"] = d
                os.environ["LEVI_START_SETTINGS"] = os.path.join(d, "none.json")
                self.assertEqual(cp.ledger_evidence()[:3], (None, None, None))
                with open(os.path.join(d, "audit-last.json"), "w") as f:
                    f.write('{"at": "2026-12-07T15:00:00Z"}')
                with open(os.path.join(d, "hook-runs.jsonl"), "w") as f:
                    f.write('{"hook": "stop", "result": "error", "at": "2026-12-07T15:01:00Z"}\nnot json\n')
                got = cp.ledger_evidence()
                self.assertEqual(got[0], cp.calendar.timegm((2026, 12, 7, 15, 0, 0)))
                self.assertEqual(got[3], [(cp.calendar.timegm((2026, 12, 7, 15, 1, 0)), "error")])
                self.assertIsNone(got[4], "no settings file")
                with open(os.path.join(d, "backup-last.json"), "w") as f:
                    f.write('{"at": "2026-12-07T16:00:00Z", "ok": false, "error": "PermissionError: x", "last_good": "2026-12-07T10:00:00Z"}')
                got = cp.ledger_evidence()
                self.assertEqual(got[1], cp.calendar.timegm((2026, 12, 7, 10, 0, 0)), "the check reads the last GOOD backup, not the last try")
                self.assertEqual(got[5], "PermissionError: x")
                with open(os.path.join(d, "backup-last.json"), "w") as f:
                    f.write('{"at": "2026-12-07T16:00:00Z", "ok": false, "error": "x"}')
                self.assertIsNone(cp.ledger_evidence()[1], "a failed try with no good one before it is no good backup")
            finally:
                for k, v in old.items():
                    if v is None:
                        os.environ.pop(k, None)
                    else:
                        os.environ[k] = v

    def test_the_delete_guard_runs_count_beside_the_other_two_controls(self):
        old = {k: os.environ.get(k) for k in ("LEVI_REPEATS", "LEVI_START_SETTINGS")}
        with tempfile.TemporaryDirectory() as d:
            try:
                os.environ["LEVI_REPEATS"] = d
                os.environ["LEVI_START_SETTINGS"] = os.path.join(d, "none.json")
                with open(os.path.join(d, "s.jsonl"), "w", encoding="utf-8") as f:
                    for control in ("python-stdin", "number-labels", "delete-guard", "other"):
                        f.write('{"kind": "run", "control": "%s", "result": "error", "detail": "x", "time": "2026-12-07T08:00:00"}\n' % control)
                runs = cp.hook_evidence()[2]
                self.assertEqual(sorted(r[2].split(":")[0] for r in runs), ["delete-guard", "number-labels", "python-stdin"])
            finally:
                for k, v in old.items():
                    if v is None:
                        os.environ.pop(k, None)
                    else:
                        os.environ[k] = v

    def test_the_weekly_sim_audit(self):
        self.assertEqual(cp.judge_sim_audit([], NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_sim_audit([(NOW - 86400, "pass")], NOW)[0], "OK")
        self.assertEqual(cp.judge_sim_audit([(NOW - 86400, "block")], NOW)[0], "FAIL")
        self.assertEqual(cp.judge_sim_audit([(NOW - 9 * 86400, "pass")], NOW)[0], "LATE", "a missed week")

    def test_the_weekly_repeats_read(self):
        self.assertEqual(cp.judge_repeats_read([], NOW)[0], "UNVERIFIED")
        self.assertEqual(cp.judge_repeats_read([(NOW - 86400, "5/5")], NOW)[0], "OK")
        self.assertEqual(cp.judge_repeats_read([(NOW - 86400, "3/5")], NOW)[0], "FAIL", "an uncalibrated read")
        self.assertEqual(cp.judge_repeats_read([(NOW - 9 * 86400, "5/5")], NOW)[0], "LATE")

    def test_update_and_written(self):
        self.assertEqual(cp.judge_update("4.7.614", "4.7.618")[0], "LATE")
        self.assertEqual(cp.judge_update("4.7.618", "4.7.618")[0], "OK")
        self.assertEqual(cp.judge_update("4.7.99", "4.7.100")[0], "LATE", "versions compare as numbers, not text")
        self.assertEqual(cp.judge_update(None, "4.7.618")[0], "UNVERIFIED")
        self.assertEqual(cp.judge_update("4.7.618", "dmap-v1.0.0")[0], "UNVERIFIED", "another release is no version")
        self.assertEqual(cp.judge_written(None, NOW, "x")[0], "FAIL")
        self.assertEqual(cp.judge_written(None, NOW, "x", home_seen=False)[0], "UNVERIFIED", "the profile is not on this machine")
        self.assertEqual(cp.judge_written(NOW - 3600, NOW, "x")[0], "OK")
        self.assertEqual(cp.judge_written(NOW - 3 * 86400, NOW, "x")[0], "LATE")
        self.assertEqual(cp.judge_written(None, NOW, "x")[0], "FAIL")
        self.assertEqual(cp.judge_written(NOW, None, "x")[0], "UNVERIFIED")

    def test_the_status_page_of_all_sessions_is_an_hour_behind_the_newest_chat_at_most(self):
        self.assertEqual(cp.judge_tracker(NOW - 1800, NOW)[0], "OK")
        self.assertEqual(cp.judge_tracker(NOW - 2 * 3600, NOW)[0], "LATE")
        self.assertEqual(cp.judge_tracker(NOW - 9 * 3600, NOW - 9 * 3600)[0], "OK", "nobody works: nobody writes the page")
        self.assertEqual(cp.judge_tracker(None, NOW)[0], "UNVERIFIED")

    def test_write_register_changes_only_the_last_two_cells(self):
        page = ("# t\n\n| Id | a | Status, last checked | Evidence |\n|---|---|---|---|\n"
                "| `gh-build` | the build | OK 2026-12-01 | old |\n| `other` | keep | OK 2026-12-01 | keep |\n")
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "p.md")
            with open(path, "w", encoding="utf-8") as f:
                f.write(page)
            before, cp.REGISTER = cp.REGISTER, path
            try:
                cp.write_register([{"id": "gh-build", "status": "FAIL", "evidence": "last x failure | y"}], "2026-12-07")
            finally:
                cp.REGISTER = before
            with open(path, encoding="utf-8") as f:
                out = f.read()
        self.assertIn("| `gh-build` | the build | FAIL 2026-12-07 | last x failure / y |", out)
        self.assertIn("| `other` | keep | OK 2026-12-01 | keep |", out)


class Issues(unittest.TestCase):
    """--issue: one open issue for each FAIL row, never a second one, and none when the open issues cannot be read."""

    def fake(self, listed, code=0):
        calls = []

        def runner(argv, timeout=60):
            calls.append(argv)
            if argv[:3] == ["gh", "issue", "list"]:
                return code, listed
            return 0, "https://github.com/x/y/issues/9\n"
        return runner, calls

    def test_one_issue_per_new_fail(self):
        rows = [{"id": "a", "status": "OK", "evidence": "e"}, {"id": "b", "status": "FAIL", "evidence": "broke"},
                {"id": "c", "status": "FAIL", "evidence": "broke too"}]
        runner, calls = self.fake('[{"title": "Process check FAIL: c"}]')
        lines = cp.open_issues(rows, runner)
        creates = [c for c in calls if c[:3] == ["gh", "issue", "create"]]
        self.assertEqual(len(creates), 1, "c has an open issue: only b gets one")
        self.assertIn("Process check FAIL: b", creates[0])
        self.assertIn("broke", creates[0][-1])
        self.assertEqual(lines, ["issue: b https://github.com/x/y/issues/9", "issue: c already has an open issue"])

    def test_no_fail_asks_nothing(self):
        runner, calls = self.fake("[]")
        self.assertEqual(cp.open_issues([{"id": "a", "status": "LATE", "evidence": "e"}], runner), [])
        self.assertEqual(calls, [], "LATE and UNVERIFIED open no issue")

    def test_unreadable_list_opens_none(self):
        runner, calls = self.fake("gh: not logged in", code=1)
        lines = cp.open_issues([{"id": "b", "status": "FAIL", "evidence": "e"}], runner)
        self.assertFalse([c for c in calls if c[:3] == ["gh", "issue", "create"]])
        self.assertIn("could not be read", lines[0])

    def test_issue_run_exits_0_so_the_task_row_stays_ok(self):
        saved = cp.rows, cp.open_issues
        cp.rows = lambda now=None: [{"id": "b", "status": "FAIL", "evidence": "e"}]
        cp.open_issues = lambda results, runner=None: ["issue: b opened"]
        try:
            self.assertEqual(cp.main(["--json"]), 1, "a plain run says FAIL by its exit code")
            self.assertEqual(cp.main(["--json", "--issue"]), 0, "the daily task: the issue is the alarm, not the exit code")
            with tempfile.TemporaryDirectory() as d:
                log = os.path.join(d, "new", "check.log")
                cp.main(["--json", "--issue", "--log", log])
                with open(log, encoding="utf-8") as f:
                    self.assertIn("issue: b opened", f.read(), "the folder is made and the issue line is logged")
        finally:
            cp.rows, cp.open_issues = saved


class NoWindow(unittest.TestCase):
    """A Windows task runs under pythonw.exe: a program that it starts without CREATE_NO_WINDOW opens a window on the screen."""
    ENTRY = ("check_processes", "review_refresh", "wade_report")  # what the LEVI tasks start (docs/processes.md)

    def reached(self):
        """The entry scripts and every module of tools/ that they import, also inside a function."""
        tools, todo, seen = os.path.dirname(os.path.abspath(cp.__file__)), list(self.ENTRY), {}
        while todo:
            name = todo.pop()
            path = os.path.join(tools, name + ".py")
            if name in seen or not os.path.exists(path):
                continue
            with open(path, encoding="utf-8") as f:
                seen[name] = ast.parse(f.read())
            for node in ast.walk(seen[name]):
                if isinstance(node, ast.Import):
                    todo += [a.name for a in node.names]
                elif isinstance(node, ast.ImportFrom) and node.module:
                    todo.append(node.module)
        return seen

    def test_each_program_that_a_task_starts_has_no_window(self):
        bad, calls = [], 0
        for name, tree in self.reached().items():
            for node in ast.walk(tree):
                f = getattr(node, "func", None)
                if not (isinstance(node, ast.Call) and isinstance(f, ast.Attribute) and isinstance(f.value, ast.Name)):
                    continue
                if f.value.id == "os" and f.attr in ("system", "popen"):
                    bad.append("%s.py:%d os.%s" % (name, node.lineno, f.attr))
                if f.value.id == "subprocess" and f.attr in ("run", "Popen", "call", "check_call", "check_output"):
                    calls += 1
                    if "creationflags" not in [k.arg for k in node.keywords]:
                        bad.append("%s.py:%d" % (name, node.lineno))
        self.assertGreater(calls, 5)
        self.assertEqual(bad, [])


if __name__ == "__main__":
    unittest.main()
