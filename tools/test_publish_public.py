#!/usr/bin/env python3
"""tools/publish_public.py: the public commit carries the files and none of our history."""
import os
import subprocess
import sys
import tempfile
import unittest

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


if __name__ == "__main__":
    unittest.main()
