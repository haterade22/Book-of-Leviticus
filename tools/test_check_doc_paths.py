#!/usr/bin/env python3
"""Tests for tools/check_doc_paths.py: a doc line must cite a file that exists, and never a private place.

    python -B tools/test_check_doc_paths.py

Both ways: the cited forms that must pass, the ones that must fail (MISSING and PRIVATE), and a scratch git repository judged by commits
(the pre-push form) and by the working tree (the quick form). The violation cases are the real ones of 2026-12 (`git log`, kb/raw/logs/ours/...).
"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_doc_paths as c  # noqa: E402

def remove_tree(path):
    """shutil.rmtree that also removes git's read-only object files (Windows), so a test leaves no folder behind."""
    import stat

    def again(func, p, _exc):
        os.chmod(p, stat.S_IWRITE)
        func(p)
    if sys.version_info >= (3, 12):
        shutil.rmtree(path, onexc=again)
    else:
        shutil.rmtree(path, onerror=again)


HAVE = {"tools", "tools/live_proof.py", "docs", "docs/processes.md", "docs/reference", "docs/reference/harness-facts.md", "kb", "kb/raw",
        "kb/raw/logs", "src_new", "src_new/aliases", "src_new/aliases/154_Group_(All_Classes).lua", ".claude", ".claude/AGENTS.md"}
TOPS = {"tools", "docs", "kb", "src_new", ".claude"}

PASS = [
    "See `tools/live_proof.py:188-214` and `docs/processes.md#the-register`.",
    "The table (`src_new/aliases/154_Group_(All_Classes).lua:132`, `:134`).",
    "Read [the facts](reference/harness-facts.md) first.",
    "Read [the facts](../docs/processes.md).",
    "The decision logs `<profile>/decisions/*.log` and `src_new/**/*.lua`.",
    "Outside git: `../.wades/wades.db`, beside the worktrees.",
    "https://github.com/x/y/blob/main/tools/nothere.py is a link.",
    "and/or, w/o, 1/6/3, TCP/IP and Book_of_Leviticus/config.lua in the profile",
    "the folder `tools/` and the file `.claude/AGENTS.md`.",
    "src_new/scripts/.../legend_deck (an elided path)",
    "`<start folder>/.claude/settings.json` and `lv-<name>/` and `lv-*` worktrees",
    "kb/items/x.md::Time is not judged when x.md exists",
]

FAIL = [
    ("The log is `kb/raw/logs/ours/2026-12-16_085948_Arcturus.log`.", "MISSING"),
    ("in kb/raw/help/13.7.8 until the HELP of 2026", "MISSING"),
    ("See tools/no_such_tool.py:12.", "MISSING"),
    ("Read [the plan](plans/none.md).", "MISSING"),
    ("Kept at `C:/Users/someone/source/repos/Achaea/boon-review/debate/`.", "PRIVATE"),
    ("The paste (`.tmp/bp/fix_gw.md`, TASK).", "PRIVATE"),
    ("its log /c/Users/x/AppData/Local/LEVI/a.log", "PRIVATE"),
    ("the file `lv-steer/tools/x.py` in that worktree", "PRIVATE"),
    ("the profile E:/OneDrive/mudlet/profiles/Leviticus/ataxia", "PRIVATE"),
    ("~/notes/today.md", "PRIVATE"),
]


class Lines(unittest.TestCase):
    def test_the_compliant_forms_pass(self):
        for text in PASS:
            with self.subTest(text=text):
                doc = "docs/x.md"
                have = HAVE | {"docs/reference/harness-facts.md", "kb/items", "kb/items/x.md"}
                self.assertEqual(c.judge_line(doc, text, have, TOPS | {"kb"}), [], text)

    def test_the_violations_fail(self):
        for text, kind in FAIL:
            with self.subTest(text=text):
                found = c.judge_line("docs/x.md", text, HAVE, TOPS)
                self.assertTrue(found, "must fail: %r" % text)
                self.assertEqual(found[0][0], kind, found)


class Repo(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="docpaths-")
        self.addCleanup(remove_tree, self.dir)
        self.git("init", "--quiet")
        for k, v in (("user.name", "t"), ("user.email", "t@example.invalid"), ("commit.gpgsign", "false"), ("core.autocrlf", "false")):
            self.git("config", k, v)
        self.write("tools/real.py", "x\n")
        self.write("docs/a.md", "old line cites tools/gone.py\n")          # an inherited breach: not an added line
        self.base = self.commit()

    def git(self, *args):
        p = subprocess.run(["git"] + list(args), cwd=self.dir, capture_output=True, text=True, stdin=subprocess.DEVNULL)
        self.assertEqual(p.returncode, 0, p.stderr)
        return p.stdout.strip()

    def write(self, rel, text, mode="w"):
        path = os.path.join(self.dir, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, mode, encoding="utf-8", newline="\n") as f:
            f.write(text)

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "--quiet", "-m", "c")
        return self.git("rev-parse", "HEAD")

    def test_an_added_line_with_a_missing_file_fails_and_an_old_one_does_not(self):
        self.write("docs/a.md", "new line cites tools/real.py\n", "a")
        ok = self.commit()
        self.assertEqual(c.check(self.base, ok, self.dir)[0], [], "the inherited line is not judged")
        self.write("docs/a.md", "and tools/missing.py\n", "a")
        bad = self.commit()
        found, _n = c.check(ok, bad, self.dir)
        self.assertEqual(len(found), 1, found)
        self.assertIn("docs/a.md:3: MISSING tools/missing.py", found[0])

    def test_kb_raw_and_other_folders_are_not_judged(self):
        self.write("kb/raw/x.txt", "tools/missing.py\n")
        self.write("src_new/x.lua", "-- tools/missing.py\n")
        head = self.commit()
        self.assertEqual(c.check(self.base, head, self.dir)[0], [])

    def test_the_working_tree_with_a_new_untracked_file(self):
        self.write(".claude/new.md", "see `.tmp/scratch/a.log`\n")
        found, _n = c.check(self.base, None, self.dir)
        self.assertEqual(len(found), 1, found)
        self.assertIn("PRIVATE", found[0])

    def test_a_file_deleted_in_the_head_is_missing(self):
        self.git("rm", "--quiet", "tools/real.py")
        self.write("docs/b.md", "cites tools/real.py\n")
        head = self.commit()
        self.assertEqual(len(c.check(self.base, head, self.dir)[0]), 1)

    def test_a_build_product_that_gitignore_names_is_not_judged(self):
        self.write(".gitignore", "tools/gen/\n")
        self.write("docs/b.md", "the package `tools/gen/out.mpackage`\n")
        head = self.commit()
        self.assertEqual(c.check(self.base, head, self.dir)[0], [])

    def test_main_exit_codes(self):
        self.write("docs/b.md", "cites tools/real.py\n")
        head = self.commit()
        self.assertEqual(c.main(["--base", self.base, "--head", head, "--cwd", self.dir]), 0)
        self.write("docs/b.md", "cites tools/nope.py\n", "a")
        head2 = self.commit()
        self.assertEqual(c.main(["--base", self.base, "--head", head2, "--cwd", self.dir]), 1)
        self.assertEqual(c.main(["--cwd", self.dir]), 0, "no origin/main: NOT checked, exit 0")


if __name__ == "__main__":
    unittest.main()
