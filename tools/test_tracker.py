"""Tests for tools/tracker.py: what the status page asks for, on made-up rows, and one real run in a temporary board folder.

    python -B tools/test_tracker.py
"""
import contextlib
import io
import os
import shutil
import sys
import tempfile
import unittest
from unittest import mock

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tracker as T  # noqa: E402

NOW = 1_800_000_000
MIN, HOUR = 60, 3600


def tree(branch, **more):
    row = {"name": "lv-" + branch, "path": "x", "branch": branch, "main": False, "head": branch, "ahead": 1, "behind": 0, "dirty": 0, "new_files": 0,
           "at": NOW - HOUR, "subject": "s", "files": set(), "commits": {branch}, "own": {}}
    row.update(more)
    return row


class Judges(unittest.TestCase):
    def sessions(self, quiet, file_age, **more):
        chat = dict({"id": "abcdefgh1", "title": "Boon news", "at": NOW - quiet}, **more)
        return T.judge_sessions([chat], {"boon.md": {"text": '# T1 (session "Boon news")', "at": NOW - file_age}}, NOW)

    def test_a_session_that_works_with_an_old_board_file_is_asked(self):
        self.assertEqual(self.sessions(1 * MIN, 10 * MIN)[1], [])
        self.assertIn("update .board/boon.md", self.sessions(1 * MIN, 50 * MIN)[1][0])
        self.assertEqual(self.sessions(1 * MIN, 50 * MIN, me=True)[1], [], "the session that runs the tool is not asked")

    def test_a_quiet_session_gets_the_next_row(self):
        rows, do = self.sessions(30 * MIN, 50 * MIN)
        self.assertEqual(rows[0]["file"], "boon.md")
        self.assertEqual(len(do), 1)
        self.assertIn("quiet for 30 min", do[0])

    def test_a_session_without_a_board_file_is_only_a_row(self):
        rows, do = T.judge_sessions([{"id": "abcdefgh1", "title": "", "at": NOW}], {"boon.md": {"text": "x", "at": NOW}}, NOW)
        self.assertEqual((rows[0]["title"], rows[0]["file"], do), ("abcdefgh", None, []))

    def test_the_trees(self):
        self.assertIn("5 commits behind", T.judge_trees([tree("main", main=True, behind=5)], NOW)[0])
        self.assertIn("can remove it", T.judge_trees([tree("a", ahead=0)], NOW)[0])
        self.assertEqual(T.judge_trees([tree("a", ahead=0, new_files=1)], NOW), [], "a new file that no commit has is work")
        self.assertEqual(T.judge_trees([tree("a", dirty=3)], NOW), [])
        self.assertIn("3 changed files", T.judge_trees([tree("a", dirty=3, at=NOW - 4 * HOUR)], NOW)[0])
        self.assertEqual(T.judge_trees([tree("a", dirty=3, at=NOW - 72 * 24 * HOUR)], NOW), [], "an old tree belongs to the ledger's audit")

    def test_two_branches_that_change_one_file(self):
        a, b = tree("a", files={"x.lua", "y.lua"}), tree("b", files={"y.lua"})
        self.assertEqual(T.overlaps([a, b]), {"y.lua": ["a", "b"]})
        self.assertEqual(T.overlaps([a, tree("m", main=True, files={"y.lua"})]), {}, "main is no open branch")

    def test_a_branch_on_top_of_another_is_no_overlap(self):
        a = tree("a", files={"y.lua"})
        b = tree("b", files={"y.lua", "z.lua"}, commits={"a", "b"})
        self.assertEqual(T.overlaps([a, b]), {})

    def test_a_shared_base_counts_only_what_each_added(self):
        a = tree("a", files={"base.lua", "y.lua"}, commits={"base", "a"}, own={"b": {"y.lua"}})
        b = tree("b", files={"base.lua", "y.lua"}, commits={"base", "b"}, own={"a": {"y.lua"}})
        self.assertEqual(T.overlaps([a, b]), {"y.lua": ["a", "b"]})

    def test_the_claims_and_the_queue(self):
        board = "## Who\n| x | y |\n## Queue (claim first)\n| Claim | Task |\n|---|---|\n| q1-tests | Make them stand alone |\n| q2-gaps | gaps |\n| q3-old | DONE 4.7.1 |\n"
        claims = [{"key": "q2-gaps", "owner": "o", "at": NOW, "waiters": ""}, {"key": "full-check", "owner": "o", "at": NOW - HOUR, "waiters": "w"},
                  {"key": "work", "owner": "p", "at": NOW - 4 * HOUR, "waiters": ""}]
        free, do = T.judge_claims(claims, board, NOW)
        self.assertEqual([n for n, _ in free], ["q1-tests"])
        self.assertIn("full-check has been held by o for 60 min, w waits", do[0])
        self.assertIn("claim work of p is 4.0 h old", do[1])
        self.assertEqual(len(do), 2)

    def test_a_queue_row_that_somebody_closed_is_not_free(self):
        rows = "## Queue\n| Claim | Task |\n|---|---|\n| q1-a | **DONE in 4.7.852.** x |\n| q2-b | **MEASURED, not built.** y |\n| q3-c | Measure z |\n| q4-d | **BUILT** on w |\n"
        self.assertEqual([n for n, _ in T.queue_rows(rows)], ["q3-c"])

    def test_the_tasks_and_messages(self):
        def task(**more):
            return dict({"id": "T1", "title": "t", "state": "running", "p": 2, "due": "", "next": ""}, **more)
        self.assertEqual(T.judge_tasks([task()], [], "2026-12-24"), [])
        self.assertIn("overdue", T.judge_tasks([task(due="2026-12-23")], [], "2026-12-24")[0])
        self.assertEqual(T.judge_tasks([task(due="2026-12-24")], [], "2026-12-24"), [], "due today is not overdue")
        self.assertIn("not started", T.judge_tasks([task(p=1, state="open")], [], "2026-12-24")[0])
        self.assertIn("M7, M8", T.judge_tasks([], ["M7", "M8"], "2026-12-24")[0])

    def test_the_versions_and_the_computer(self):
        self.assertEqual(T.judge_versions({"origin": "4.7.2", "build": "4.7.2", "installed": "4.7.2"}), [])
        self.assertIn("build it", T.judge_versions({"origin": "4.7.2", "build": "4.7.1", "installed": "4.7.1"})[0])
        self.assertIn("the maintainer imports it", T.judge_versions({"origin": "4.7.2", "build": "4.7.2", "installed": "4.7.1"})[0])
        self.assertEqual(T.judge_machine({"memory": 1.5, "disk": 400}), [])
        self.assertEqual(len(T.judge_machine({"memory": 0.4, "disk": 3})), 2)
        self.assertEqual(T.judge_machine({"memory": None, "disk": None}), [])

    def test_a_process_of_the_other_computer_is_no_work_here(self):
        rows = [{"id": "task-wade", "status": "FAIL", "evidence": "the task is not installed"}, {"id": "wade-import", "status": "LATE", "evidence": "the database is old"},
                {"id": "wade-raw", "status": "LATE", "evidence": "12 wait"}, {"id": "git-prepush", "status": "FAIL", "evidence": "None"},
                {"id": "c", "status": "UNVERIFIED", "evidence": "no run"}]
        self.assertEqual(T.judge_processes(rows), ["process wade-import LATE: the database is old"])
        self.assertEqual(len(T.judge_processes(rows[1:])), 2, "where the wade task runs, its late work is ours")

    def test_what_is_new(self):
        old = {"branches": {"a": "1", "b": "2"}, "claims": {}, "tasks": {}, "versions": {}}
        new = {"branches": {"a": "3"}, "claims": {"q": "me"}, "tasks": {}, "versions": {}}
        self.assertEqual(T.news(old, new), ["branch a: 1 -> 3", "branch b: 2 -> gone", "claim q: none -> me"])
        self.assertEqual(T.news(new, new), [])
        self.assertEqual(T.news(None, new), ["first page"])


class Run(unittest.TestCase):
    """The whole tool, with every source replaced or failing: nothing of this computer is read."""

    def setUp(self):
        self.board = tempfile.mkdtemp(prefix="tracker-test-")
        with open(os.path.join(self.board, "BOARD.md"), "w", encoding="utf-8") as fh:
            fh.write("## Queue\n| q9-x | text |\n")

    def tearDown(self):
        shutil.rmtree(self.board, ignore_errors=True)

    def go(self, **more):
        def fails(*_):
            raise OSError("no answer")
        good = {"read_sessions": lambda now, me=None: [{"id": "s1", "title": "One", "at": now, "me": True}],
                "read_trees": lambda missing: [tree("work", at=T.time.time(), files={"a|b.lua"})], "read_claims": lambda: [],
                "read_tasks": lambda now: ([{"id": "T5", "title": "a | b", "state": "open", "p": 1, "due": "2999-01-01", "next": "n"}], []),
                "read_versions": lambda main: {"origin": "4.7.2", "build": "4.7.2", "installed": None},
                "read_machine": lambda: {"memory": 2.0, "disk": 100.0}, "main_checkout": lambda: self.board}
        good.update({k: fails for k in more.get("dead", ())})
        out = io.StringIO()
        with mock.patch.multiple(T, **good), mock.patch.dict(os.environ, {"LEVI_BOARD": self.board}), contextlib.redirect_stdout(out):
            self.assertEqual(T.main(["--fast"]), 0)
        with open(os.path.join(self.board, "STATUS.md"), encoding="utf-8") as fh:
            return out.getvalue(), fh.read()

    def test_the_page_and_the_second_run(self):
        out, text = self.go()
        self.assertIn("first page", out)
        self.assertIn("free in the queue: q9-x", out)
        self.assertIn("| T5 | 1 | open | 2999-01-01 | a / b | n |", text, "a bar in a title does not break the table")
        self.assertNotIn("NOT READ", text)
        self.assertIn("NEW (0)", self.go()[0])

    def test_a_source_that_does_not_answer_is_named(self):
        out, text = self.go(dead=("read_claims", "read_machine", "read_tasks"))
        for name in ("claims", "machine", "work"):
            self.assertIn("NOT READ: %s: OSError: no answer" % name, out)
        self.assertIn("## NOT READ", text)
        self.assertIn("lv-work", text, "the other sources are still there")

    def test_a_source_that_does_not_answer_is_no_news(self):
        self.go()
        self.assertIn("NEW (0)", self.go(dead=("read_tasks", "read_trees"))[0])
        self.assertIn("NEW (0)", self.go()[0])

    def test_one_tree_that_goes_away_leaves_the_others(self):
        listing = "worktree x/main\nHEAD aaa\nbranch refs/heads/main\n\nworktree x/gone\nHEAD bbb\nbranch refs/heads/gone\n"

        def git(args, cwd=None):
            if args[0] == "worktree":
                return listing
            if cwd == "x/gone":
                raise OSError("not a git repository")
            return {"rev-list": "0\t0" if "--count" in args else "", "log": "1700000000 a subject"}.get(args[0], "")
        missing = []
        with mock.patch.object(T, "git", git):
            trees = T.read_trees(missing)
        self.assertEqual([(t["branch"], t["main"], t["subject"]) for t in trees], [("main", True, "a subject")])
        self.assertEqual(missing, ["tree gone (gone): not a git repository"])


if __name__ == "__main__":
    unittest.main()
