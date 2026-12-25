#!/usr/bin/env python3
"""tools/publish_public.py: the public commit carries the files and none of our history."""
import os
import subprocess
import sys
import tempfile
import types
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import publish_public as P


def git(cwd, *a):
    return subprocess.run(["git", "-c", "user.name=a", "-c", "user.email=t@example.invalid", *a], cwd=cwd, check=True, capture_output=True,
                          text=True, stdin=subprocess.DEVNULL).stdout.strip()


class Snapshot(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.src, self.pub = os.path.join(self.tmp.name, "src"), os.path.join(self.tmp.name, "pub.git")
        os.mkdir(self.src)
        git(self.src, "init", "-q", "-b", "main")
        git(self.tmp.name, "init", "-q", "--bare", "-b", "main", self.pub)
        self.old, P.ROOT = P.ROOT, self.src
        self.addCleanup(setattr, P, "ROOT", self.old)
        self.commit("private", "old secret")
        self.commit("private", None)
        self.commit("a.txt", "one")

    def commit(self, name, text):
        p = os.path.join(self.src, name)
        if text is None:
            os.remove(p)
        else:
            with open(p, "w") as f:
                f.write(text)
        git(self.src, "add", "-A")
        git(self.src, "commit", "-q", "-m", "x")

    def publish(self):
        c, parent = P.snapshot("HEAD", self.pub, "t")
        git(self.src, "push", "-q", self.pub, c + ":refs/heads/main")
        return c, parent

    def test_no_history_and_one_commit_each_time(self):
        first, parent = self.publish()
        self.assertIsNone(parent)
        self.assertEqual(git(self.pub, "rev-list", "--all", "--count"), "1")
        objects = git(self.pub, "cat-file", "--batch-check=%(objecttype)", "--batch-all-objects").split()
        self.assertEqual(sorted(objects), ["blob", "commit", "tree"])  # not the old file, not our commits
        self.assertEqual(git(self.pub, "log", "-1", "--format=%an <%ae>"), "haterade22 <36387120+haterade22@%s>" % "users.noreply.github.com")
        self.assertEqual(self.publish(), (first, None))  # the same files: no new commit
        self.commit("a.txt", "two")
        self.assertEqual(self.publish()[1], first)
        self.assertEqual(git(self.pub, "rev-list", "--all", "--count"), "2")


class Notes(unittest.TestCase):
    """The public can jump over versions (4.7.849 to 4.7.859 on 2026-12-24): the release names each one that it brings."""

    LOG = ("# Changelog\n\n## 2026-12-24 - v1.0.4: the fourth\n\n- **New.** A.\n- B.\n\n**How:** code.\n- not this\n\n## 2026-12-24 - v1.0.3: the third: with a colon\n\n- C.\n\n"
           "## 2026-12-23 - v1.0.2: the second\n\n- D.\n\n## 2026-12-23 - v1.0.1: the first\n\n- E.\n")

    def notes(self, *a):
        with tempfile.TemporaryDirectory() as root, mock.patch.object(P, "ROOT", root):
            with open(os.path.join(root, "CHANGELOG.md"), "w", encoding="utf-8") as f:
                f.write(self.LOG)
            return P.notes(*a)

    def test_the_versions_between_are_named_and_no_older_one(self):
        self.assertEqual(self.notes("1.0.4", "v1.0.2"), "- **New.** A.\n- B.\n\n**Also new since v1.0.2** (the details are in CHANGELOG.md):\n- v1.0.3: the third: with a colon")
        self.assertEqual(self.notes("1.0.4", "v1.0.1").count("\n- v"), 2)

    def test_nothing_between_or_an_unknown_last_release_adds_nothing(self):
        for last in ("v1.0.3", "v1.0.4", "v0.9", ""):
            with self.subTest(last):
                self.assertEqual(self.notes("1.0.4", last), "- **New.** A.\n- B.")

    def test_a_version_without_an_entry(self):
        self.assertEqual(self.notes("1.0.9", ""), "See CHANGELOG.md.")


class Refusals(unittest.TestCase):
    """main() with each command answered by a table: which state stops it, and that nothing is sent before every check is passed."""

    # Whole command lines (the second review, 2026-12-24): a part of one also fits a command that asks another repository or another folder.
    LINES = {"fetch": "git fetch -q origin", "head": "git rev-parse HEAD", "main": "git rev-parse origin/main", "changed": "git status --porcelain -uno",
             "untracked": "git status --porcelain --untracked-files=all --ignored -- src_new",
             "secrets": "%s -B %s" % (sys.executable, os.path.join("tools", "check_secrets.py")), "config": "unzip -p %s config.lua" % P.PACKAGE,
             "time": "git log -1 --format=%ct", "visible": "gh api repos/haterade22/Book-of-Leviticus --jq .visibility",
             "actions": "gh api repos/haterade22/Book-of-Leviticus/actions/permissions --jq .enabled", "files": "git ls-tree -r --name-only HEAD",
             "last": "gh release list -R haterade22/Book-of-Leviticus --limit 1 --json tagName --jq .[].tagName",
             "release": "gh release view v9.9.9 -R haterade22/Book-of-Leviticus"}
    GOOD = {"fetch": "", "head": "c1", "main": "c1", "changed": "", "untracked": "", "secrets": 0, "config": "version = [[9.9.9]]", "time": "100",
            "visible": "public", "actions": "false", "files": "a\nb", "last": "v9.9.7", "release": 1}

    def go(self, argv=("--go",), age=200, **bad):
        good = dict(self.GOOD, **bad)
        self.assertEqual(set(good), set(self.LINES))
        answers, sent, self.asked = {self.LINES[k]: v for k, v in good.items()}, [], []

        def run(args, env=None, ok=False):
            line = " ".join(args)
            if any(w in line for w in ("push", "release create", "release upload")):
                sent.append(line)
                if "-F" in args:  # the notes: gh reads them from a file while it runs
                    with open(args[args.index("-F") + 1], encoding="utf-8") as f:
                        sent.append(f.read())
                return types.SimpleNamespace(returncode=0) if ok else ""
            self.assertIn(line, answers, "a command that this test does not know")
            self.asked.append(line)
            return types.SimpleNamespace(returncode=answers[line]) if ok else answers[line]

        with tempfile.TemporaryDirectory() as root:
            with open(os.path.join(root, "version.txt"), "w") as f:
                f.write("9.9.9\n")
            with mock.patch.multiple(P, run=run, ROOT=root, snapshot=lambda *a: ("c2" * 5, "c0"), notes=lambda v, last: "n since " + last), \
                    mock.patch.object(os.path, "getmtime", lambda p: age), mock.patch.object(sys, "argv", ["publish_public.py", *argv]), \
                    mock.patch("builtins.print"):
                try:
                    P.main()
                    return None, sent
                except SystemExit as e:
                    return str(e.code), sent

    def test_a_command_that_fails_stops_it(self):
        with self.assertRaises(SystemExit) as e:
            P.run([sys.executable, "-c", "import sys; sys.exit('no rights')"])
        self.assertIn("no rights", str(e.exception.code))

    def test_all_good_sends_the_files_and_the_release(self):
        why, sent = self.go()
        self.assertIsNone(why)
        self.assertEqual(self.asked[0], self.LINES["fetch"])  # else HEAD is compared with an old origin/main
        self.assertEqual(sorted(self.asked), sorted(self.LINES.values()))
        self.assertEqual(len(sent), 3)
        self.assertIn(":refs/heads/main", sent[0])
        self.assertIn("release create v9.9.9", sent[1])
        self.assertEqual(sent[2], "n since v9.9.7")
        self.assertNotIn("n since", sent[1])  # Windows cuts a command at 32,767 characters, and the push went before

    def test_without_go_nothing_is_sent(self):
        self.assertEqual(self.go(argv=()), (None, []))

    def test_each_bad_state_stops_it_before_anything_is_sent(self):
        for name, bad, word in (
                ("not on origin/main", {"head": "c9"}, "clean tree"),
                ("a changed file", {"changed": " M a.lua"}, "clean tree"),
                ("an untracked script", {"untracked": "?? src_new/x.lua"}, "untracked file in src_new"),
                ("a secret", {"secrets": 1}, "check_secrets.py does not pass"),
                ("a package of another version", {"config": "version = [[9.9.8]]"}, "the built package is not v9.9.9"),
                ("a package whose version only starts with ours", {"config": "version = [[9.9.91]]"}, "the built package is not v9.9.9"),
                ("a package whose version only ends with ours", {"config": "version = [[19.9.9]]"}, "the built package is not v9.9.9"),
                ("a private repository", {"visible": "private"}, "is private"),
                ("workflows on", {"actions": "true"}, "workflows enabled: true")):
            with self.subTest(name):
                why, sent = self.go(**bad)
                self.assertIn(word, why or "it was not stopped")
                self.assertEqual(sent, [])

    def test_a_package_older_than_the_commit_stops_it(self):
        why, sent = self.go(age=99)
        self.assertIn("the built package is not v9.9.9 of this commit", why or "it was not stopped")
        self.assertEqual(sent, [])


if __name__ == "__main__":
    unittest.main()
