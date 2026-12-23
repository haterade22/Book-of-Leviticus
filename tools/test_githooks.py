"""Tests for .githooks/pre-push: the pushes it must refuse and the pushes it must let go.

    python -B tools/test_githooks.py

Each test builds a scratch repository with a local bare remote in a temp folder, points
core.hooksPath at THIS tree's .githooks, and runs real `git push` commands. Nothing touches the
real remote. A refusal counts only when the hook's own text ("pre-push: REFUSED") is in the output,
so a push that git itself rejects cannot pass for the hook.
"""
import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOOKS = os.path.join(ROOT, ".githooks")
HOOK = os.path.join(HOOKS, "pre-push")


class Repo:
    """A work clone and its bare remote. commit() writes version.txt; push() returns (exit status, output)."""

    def __init__(self, base):
        self.remote = os.path.join(base, "remote.git")
        self.work = os.path.join(base, "work")
        self.git_in(base, "init", "--quiet", "--bare", "remote.git")
        self.git_in(base, "-c", "init.defaultBranch=main", "init", "--quiet", "work")
        for key, value in (("user.name", "Hook Test"), ("user.email", "hook-test@example.invalid"),
                           ("commit.gpgsign", "false"), ("tag.gpgsign", "false"), ("core.autocrlf", "false"),
                           ("core.hooksPath", HOOKS.replace(os.sep, "/"))):
            self.git("config", key, value)
        self.git("remote", "add", "origin", self.remote.replace(os.sep, "/"))
        self.git("checkout", "--quiet", "-B", "main")

    @staticmethod
    def git_in(folder, *args):
        done = subprocess.run(["git"] + list(args), cwd=folder, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
        return done.returncode, done.stdout

    def git(self, *args):
        status, out = self.git_in(self.work, *args)
        if status != 0:
            raise AssertionError("git %s failed in the scratch repository:\n%s" % (" ".join(args), out))
        return out.strip()

    def commit(self, version, note="change"):
        with open(os.path.join(self.work, "version.txt"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(version + "\n")
        with open(os.path.join(self.work, "notes.txt"), "a", encoding="utf-8", newline="\n") as fh:
            fh.write("%s %s\n" % (version, note))
        self.git("add", "version.txt", "notes.txt")
        self.git("commit", "--quiet", "-m", "v%s: %s" % (version, note))
        return self.git("rev-parse", "HEAD")

    def push(self, *args):
        return self.git_in(self.work, "push", *args)

    def remote_has(self, ref):
        status, _ = self.git_in(self.remote, "rev-parse", "--verify", "--quiet", ref)
        return status == 0


class Base(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        # The hook asks the task ledger for its status: point it, its backup, its view
        # and its transcripts at an empty scratch folder, never the real ones.
        for key, name in (("LEVI_TASKS", "ledger-data"), ("LEVI_TASKS_BACKUP", "ledger-backup"),
                          ("LEVI_TASKS_VIEW", "open-tasks.md"), ("CLAUDE_PROJECTS_DIR", "no-transcripts")):
            self.addCleanup(self.restore_env, key, os.environ.get(key))
            os.environ[key] = os.path.join(self.temp.name, name)
        self.repo = Repo(self.temp.name)
        self.repo.commit("1.0.0", "first")
        status, out = self.repo.push("origin", "main")
        self.assertEqual(status, 0, out)   # the first push of main, to an empty remote: allowed

    @staticmethod
    def restore_env(key, value):
        if value is None:
            os.environ.pop(key, None)
        else:
            os.environ[key] = value

    def refused(self, status, out, words):
        self.assertNotEqual(status, 0, out)
        self.assertIn("pre-push: REFUSED", out, "git refused the push, not the hook:\n" + out)
        self.assertIn(words, out)

    def allowed(self, status, out):
        self.assertEqual(status, 0, out)
        self.assertNotIn("REFUSED", out)


class PrePush(Base):
    # ---- the hook itself

    def test_the_hook_file_can_run_everywhere(self):
        with open(HOOK, "rb") as fh:
            body = fh.read()
        self.assertTrue(body.startswith(b"#!/bin/sh\n"), "POSIX sh, so it runs under Git for Windows and on Linux")
        self.assertNotIn(b"\r", body, "a CR in a hook breaks it on Linux")
        done = subprocess.run(["git", "-C", ROOT, "ls-files", "-s", ".githooks/pre-push"], stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, encoding="utf-8")
        if done.returncode == 0 and done.stdout.strip():   # tracked: git on Linux runs a hook only with the executable bit
            self.assertTrue(done.stdout.startswith("100755 "), "git update-index --chmod=+x .githooks/pre-push\n" + done.stdout)

    # ---- must let go

    def test_a_fast_forward_of_main_and_a_branch_push_pass(self):
        self.repo.commit("1.0.0", "docs")
        self.allowed(*self.repo.push("origin", "main"))
        self.repo.git("checkout", "--quiet", "-b", "feature")
        self.repo.commit("1.0.0", "work")
        self.allowed(*self.repo.push("origin", "feature"))
        self.allowed(*self.repo.push("origin", "HEAD:main"))   # the form the release flow uses

    def test_one_tag_that_names_the_version_on_main_passes(self):
        self.repo.commit("1.0.1", "release")
        self.allowed(*self.repo.push("origin", "main"))
        self.repo.git("tag", "v1.0.1")
        status, out = self.repo.push("origin", "v1.0.1")
        self.allowed(status, out)
        self.assertNotIn("WARNING", out)
        self.assertNotIn("NOT checked", out)
        self.assertTrue(self.repo.remote_has("refs/tags/v1.0.1"))

    def test_an_annotated_tag_passes(self):
        self.repo.commit("1.0.1", "release")
        self.allowed(*self.repo.push("origin", "main"))
        self.repo.git("tag", "-a", "v1.0.1", "-m", "release 1.0.1")
        self.allowed(*self.repo.push("origin", "v1.0.1"))

    def test_a_tag_on_a_later_commit_with_the_same_version_passes(self):
        self.repo.commit("1.0.1", "release")
        self.repo.commit("1.0.1", "docs after the bump")
        self.allowed(*self.repo.push("origin", "main"))
        self.repo.git("tag", "v1.0.1")
        self.allowed(*self.repo.push("origin", "v1.0.1"))

    def test_a_tag_delete_passes(self):
        self.repo.commit("1.0.1", "release")
        self.repo.push("origin", "main")
        self.repo.git("tag", "v1.0.1")
        self.repo.push("origin", "v1.0.1")
        status, out = self.repo.push("origin", ":refs/tags/v1.0.1")   # the recovery for a bad tag
        self.allowed(status, out)
        self.assertFalse(self.repo.remote_has("refs/tags/v1.0.1"))

    def test_a_mapper_tag_is_not_judged(self):
        self.repo.git("checkout", "--quiet", "-b", "side")
        self.repo.commit("1.0.0", "mapper work, not on main")
        self.repo.git("tag", "dmap-v1.2")
        status, out = self.repo.push("origin", "dmap-v1.2")
        self.allowed(status, out)
        self.assertNotIn("pre-push:", out)

    def test_a_lower_tag_is_a_warning_not_a_refusal(self):
        first = self.repo.commit("1.0.1", "release")
        self.repo.commit("1.0.2", "release")
        self.repo.push("origin", "main")
        self.repo.git("tag", "v1.0.2")
        self.repo.push("origin", "v1.0.2")
        self.repo.git("tag", "v1.0.1", first)      # the recovery case: an older tag pushed again while a newer one exists
        status, out = self.repo.push("origin", "v1.0.1")
        self.allowed(status, out)
        self.assertIn("pre-push: WARNING: v1.0.1 is below the highest local tag v1.0.2", out)

    def test_no_verify_is_the_stated_way_round(self):
        self.repo.git("tag", "v9.9.9")
        self.allowed(*self.repo.push("--no-verify", "origin", "v9.9.9"))

    # ---- must refuse

    def test_two_version_tags_in_one_push_are_refused(self):
        first = self.repo.commit("1.0.1", "release")
        self.repo.commit("1.0.2", "release")
        self.repo.push("origin", "main")
        self.repo.git("tag", "v1.0.1", first)
        self.repo.git("tag", "v1.0.2")
        self.refused(*self.repo.push("origin", "v1.0.1", "v1.0.2"), "carries 2 version tags")
        self.refused(*self.repo.push("--tags", "origin"), "Never git push --tags")
        self.assertFalse(self.repo.remote_has("refs/tags/v1.0.1"))
        self.assertFalse(self.repo.remote_has("refs/tags/v1.0.2"))

    def test_a_tag_that_is_not_the_version_is_refused(self):
        # v4.7.313: the tag went on the commit BEFORE the bump.
        self.repo.git("tag", "v1.0.1")              # HEAD still says 1.0.0
        self.refused(*self.repo.push("origin", "v1.0.1"), "version.txt says 1.0.0")
        self.assertFalse(self.repo.remote_has("refs/tags/v1.0.1"))

    def test_a_tag_on_a_commit_that_is_not_on_main_is_refused(self):
        # v4.7.448: released from an unmerged branch, so the next release from main dropped its fix.
        self.repo.git("checkout", "--quiet", "-b", "fix")
        self.repo.commit("1.0.1", "release from a branch")
        self.repo.push("origin", "fix")
        self.repo.git("tag", "v1.0.1")
        self.refused(*self.repo.push("origin", "v1.0.1"), "is not on origin/main")
        self.assertFalse(self.repo.remote_has("refs/tags/v1.0.1"))

    def test_a_rewrite_of_main_is_refused(self):
        self.repo.commit("1.0.0", "second")
        self.repo.push("origin", "main")
        self.repo.git("reset", "--quiet", "--hard", "HEAD~1")
        self.repo.commit("1.0.0", "another second")
        self.refused(*self.repo.push("--force", "origin", "main"), "would rewrite main")

    def test_a_refused_tag_does_not_stop_a_later_good_one(self):
        self.repo.git("tag", "v1.0.1")
        self.refused(*self.repo.push("origin", "v1.0.1"), "version.txt says 1.0.0")
        self.repo.git("tag", "-d", "v1.0.1")
        self.repo.commit("1.0.1", "the bump")
        self.repo.push("origin", "main")
        self.repo.git("tag", "v1.0.1")
        self.allowed(*self.repo.push("origin", "v1.0.1"))



LIVE = "## Open\n\n| # | Check | Where | Release | Filed by |\n|---|---|---|---|---|\n%s\n## Done\n\n| # | Check |\n|---|---|\n"


class BranchChecks(Base):
    """Checks 5 and 6 (debate A FINAL 2026-12-16): what a branch push ADDS, judged by this tree's tools/live_proof.py and check_doc_paths.py."""

    def write(self, rel, text):
        path = os.path.join(self.repo.work, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        self.repo.git("add", rel)

    def live(self, ids, manual):
        self.write("docs/live-checks.md", LIVE % "".join("| %d | check | line | v1.0.0 (x) | owner-%d |\n" % (i, i) for i in ids))
        self.write("docs/live-checks-proof.json", json.dumps({"rows": [], "manual": [{"id": i, "why": "unreleased"} for i in manual]}))
        self.repo.git("commit", "--quiet", "-m", "live checks %s" % ids)

    def test_a_new_live_check_row_without_proof_is_refused_and_with_it_passes(self):
        self.live([1], [1])
        self.allowed(*self.repo.push("origin", "main"))
        self.live([1, 2], [1])
        self.refused(*self.repo.push("origin", "main"), "open row 2 of docs/live-checks.md has no proof entry")
        self.assertNotIn("| 2 |", self.repo.git_in(self.repo.remote, "show", "main:docs/live-checks.md")[1], "the refused push did not land")
        self.live([1, 2], [1, 2])
        self.allowed(*self.repo.push("origin", "main"))

    def test_a_new_branch_is_judged_against_origin_main(self):
        self.live([1], [1])
        self.repo.push("origin", "main")
        self.repo.git("checkout", "--quiet", "-b", "feature")
        self.live([1, 3], [1])
        self.refused(*self.repo.push("origin", "feature"), "open row 3")

    def test_an_inherited_gap_is_reported_not_refused(self):
        self.live([1, 4], [1])
        self.allowed(*self.repo.push("--no-verify", "origin", "main"))
        self.live([1, 4, 5], [1, 5])
        status, out = self.repo.push("origin", "main")
        self.allowed(status, out)
        self.assertIn("inherited (not blocking): row 4", out)

    def test_a_doc_line_citing_a_missing_or_private_file_is_refused(self):
        self.write("docs/a.md", "see docs/a.md\n")
        self.repo.git("commit", "--quiet", "-m", "doc")
        self.allowed(*self.repo.push("origin", "main"))
        self.write("docs/a.md", "see docs/a.md\nand docs/gone.md\n")
        self.repo.git("commit", "--quiet", "-m", "doc")
        self.refused(*self.repo.push("origin", "main"), "MISSING docs/gone.md")
        self.write("docs/a.md", "see docs/a.md\nand the paste `.tmp/bp/fix.md`\n")
        self.repo.git("commit", "--quiet", "-m", "doc")
        self.refused(*self.repo.push("origin", "main"), "PRIVATE .tmp/bp/fix.md")

    def test_a_branch_that_merges_main_is_not_judged_on_mains_lines(self):
        # Review of 73dd5a25: base=$remote_sha with a two-dot diff judged the lines that the merge brought from main.
        self.repo.git("checkout", "--quiet", "-b", "feature")
        self.repo.commit("1.0.0", "branch work")
        self.allowed(*self.repo.push("origin", "feature"))
        self.repo.git("checkout", "--quiet", "main")
        self.write("docs/a.md", "and docs/gone.md\n")
        self.repo.git("commit", "--quiet", "-m", "a bad line that reached main round the hook")
        self.allowed(*self.repo.push("--no-verify", "origin", "main"))
        self.repo.git("checkout", "--quiet", "feature")
        self.repo.git("merge", "--quiet", "--no-edit", "main")
        self.repo.commit("1.0.0", "more branch work")
        self.allowed(*self.repo.push("origin", "feature"))
        self.write("docs/b.md", "and docs/also-gone.md\n")
        self.repo.git("commit", "--quiet", "-m", "the branch's own bad line")
        self.refused(*self.repo.push("origin", "feature"), "MISSING docs/also-gone.md")

    def test_a_hook_with_no_tools_beside_it_says_not_checked_and_lets_go(self):
        lone = os.path.join(self.temp.name, "lone-hooks")
        os.makedirs(lone)
        with open(HOOK, "rb") as src, open(os.path.join(lone, "pre-push"), "wb") as dst:
            dst.write(src.read())
        os.chmod(os.path.join(lone, "pre-push"), 0o755)
        self.repo.git("config", "core.hooksPath", lone.replace(os.sep, "/"))
        self.write("docs/a.md", "and docs/gone.md\n")
        self.repo.git("commit", "--quiet", "-m", "doc")
        status, out = self.repo.push("origin", "main")
        self.allowed(status, out)
        self.assertIn("NOT checked: a doc line that cites a missing or private file", out)

    def test_a_push_that_touches_neither_runs_no_tool(self):
        self.repo.commit("1.0.0", "code only")
        status, out = self.repo.push("origin", "main")
        self.allowed(status, out)
        self.assertNotIn("pre-push:", out)


class LedgerWarning(Base):
    """The task ledger's line (tools/task_ledger.py status): a WARNING with counts, never a refusal."""

    def run_with_ledger(self, make_note):
        if make_note:
            done = subprocess.run([sys.executable, "-B", os.path.join(ROOT, "tools", "task_ledger.py"), "note", "hook test note"],
                                  stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8")
            self.assertEqual(done.returncode, 0, done.stdout)
        self.repo.commit("1.0.0", "code only")
        return self.repo.push("origin", "main")

    def test_a_message_without_a_verdict_is_a_warning_and_the_push_goes(self):
        status, out = self.run_with_ledger(True)
        self.allowed(status, out)
        self.assertIn("pre-push: WARNING: task ledger: 1 message without a verdict", out)

    def test_an_empty_ledger_says_nothing(self):
        status, out = self.run_with_ledger(False)
        self.allowed(status, out)
        self.assertNotIn("task ledger", out)


if __name__ == "__main__":
    unittest.main(verbosity=1)
