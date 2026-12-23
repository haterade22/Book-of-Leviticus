#!/usr/bin/env python3
"""Tests of tools/check_secrets.py. Every secret here is FAKE and built at run time, so this file itself holds no scannable secret."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_secrets as c  # noqa: E402

D = "ab" * 20  # 40 filler characters
FAKE = {
    "pem": "-----BEGIN " + "RSA PRIVATE KEY-----",
    "aws": "key = AK" + "IA" + "ABCDEFGHIJKLMNOP",
    "github": "t = gh" + "p_" + D,
    "google": "k = AI" + "za" + "A" * 35,
    "openai": "k = sk" + "-" + "proj-" + D,
    "slack": "t = xo" + "xb-" + "1234567890-abcdefghij",
    "discord": "u = https://discord.com/api/web" + "hooks/123456789012345678/" + "AbCdEf_gh-" + D[:20],
    "password": 'password = "' + "hunter2hunter2" + '"',
    "mnemosyne-token": 'ataxia.settings.reporting.token = "' + D[:24] + '"',
    "token-assign": 'token: "' + D[:30] + '"',
    "email": "write to jane.doe" + "@gmail.com now",
    "login-host": "Your last login was from domain" + ": pool-1-2-3-4.example.net.",
    "inbox": "|    15" + "01      Someone 2025/4/17/2  I got your letter. |",
    "own-name": "- **Why.** Mi" + "ke asked for it.",
    "user-path": "open C:\\Users\\" + "jdoe" + "\\file.txt",
}
CLEAN = [
    'password = "<your password>"',
    'ataxia.settings.reporting = { enabled = true, token = "T" }',
    "token = nil",
    "reporting.token = ''",
    "file woodlore_darts_1204@2026-12-16.txt",
    "noreply@anthropic.com",
    "C:\\Users\\<you>\\x and /home/levi/x",
    "see sk-learn and task-force",
    "Your last login was from domain" + ": [removed].",
    "- pattern: Your last login was from domain",
    "| (removed: a private message)            |",
    "|   MSG#      From        Date      Summary |",
    "The maintainer asked the Magi to make a mile; Mick and Mikael did not.",
]
ALLOW = {"entries": [], "emails": [{"address": "noreply@anthropic.com", "reason": "r"}]}


class Lines(unittest.TestCase):
    def test_the_own_name_is_found_in_every_form_and_in_a_path_slug(self):
        for text in ("mi" + "ke's wade", "FOR-MI" + "KE.md", "c--Users-mi" + "kew-source", "Project Lead: Mich" + "ael", "waiting-mi" + "ke"):
            with self.subTest(text=text):
                self.assertEqual(c.scan_line("docs/a.md", text, ALLOW), ["own-name"])

    def test_each_secret_kind_fails(self):
        for kind, text in FAKE.items():
            with self.subTest(kind=kind):
                self.assertIn(kind, c.scan_line("tools/x.py", text, ALLOW))

    def test_clean_lines_pass(self):
        for text in CLEAN:
            with self.subTest(text=text):
                self.assertEqual(c.scan_line("tools/x.py", text, ALLOW), [], text)

    def test_allowlist_needs_exact_path_kind_and_pattern(self):
        text = FAKE["user-path"]
        allow = {"entries": [{"path": "tools/x.py", "kind": "user-path", "pattern": "jdoe", "reason": "r"}], "emails": []}
        self.assertEqual(c.scan_line("tools/x.py", text, allow), [])
        self.assertEqual(c.scan_line("tools/y.py", text, allow), ["user-path"])

    def test_docs_user_path_is_left_to_check_doc_paths(self):
        self.assertEqual(c.scan_line("docs/a.md", FAKE["user-path"], ALLOW), [])

    def test_broad_allowlist_rows_are_refused(self):
        d = tempfile.mkdtemp(prefix="secrets-")
        self.addCleanup(shutil.rmtree, d, True)
        p = os.path.join(d, "a.json")
        for row in ({"path": "tools/*", "kind": "email", "pattern": "x", "reason": "r"}, {"path": "a", "kind": "email", "pattern": ".*", "reason": "r"},
                    {"path": "a", "kind": "email", "pattern": "x", "reason": ""}):
            with open(p, "w") as f:
                json.dump({"entries": [row]}, f)
            with self.assertRaises(ValueError):
                c.load_allowlist(p)

    def test_output_never_holds_the_value(self):
        out = []
        found, _ = c.scan([("a.txt", 1, FAKE["github"])], ALLOW)
        out.append(str(found))
        self.assertNotIn(D, " ".join(out))


class Repo(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="secrets-")
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.git("init", "--quiet")
        for k, v in (("user.name", "t"), ("user.email", "t@example.invalid"), ("commit.gpgsign", "false")):
            self.git("config", k, v)
        self.put("a.txt", "fine\n")
        self.git("add", "a.txt")
        self.git("commit", "-q", "-m", "base")
        self.base = self.git("rev-parse", "HEAD")

    def git(self, *a):
        p = subprocess.run(["git"] + list(a), cwd=self.dir, capture_output=True, text=True, stdin=subprocess.DEVNULL)
        self.assertEqual(p.returncode, 0, p.stderr)
        return p.stdout.strip()

    def put(self, rel, text):
        with open(os.path.join(self.dir, rel), "w", newline="\n") as f:
            f.write(text)

    def commit(self, rel, text):
        self.put(rel, text)
        self.git("add", rel)
        self.git("commit", "-q", "-m", "c")
        return self.git("rev-parse", "HEAD")

    def test_push_scan_judges_added_lines_only(self):
        head = self.commit("b.txt", "ok\n" + FAKE["github"] + "\n")
        found, _ = c.scan(c.added_lines(self.base, head, self.dir), {"entries": [], "emails": []})
        self.assertEqual([(p, n, k) for p, n, k in found], [("b.txt", 2, "github")])

    def test_push_scan_passes_a_clean_commit(self):
        head = self.commit("b.txt", "nothing here\n")
        found, _ = c.scan(c.added_lines(self.base, head, self.dir), {"entries": [], "emails": []})
        self.assertEqual(found, [])

    def test_full_scan_reads_tracked_files(self):
        self.commit("b.txt", FAKE["pem"] + "\n")
        found, _ = c.scan(c.tracked_lines(self.dir), {"entries": [], "emails": []})
        self.assertEqual([(p, k) for p, _, k in found], [("b.txt", "pem")])

    def test_stale_allowlist_rows_are_found(self):
        allow = {"entries": [{"path": "a.txt", "kind": "email", "pattern": "x", "reason": "r"}], "emails": []}
        _, used = c.scan(c.tracked_lines(self.dir), allow)
        self.assertEqual(c.stale(allow, used), [("entry", 0)])


if __name__ == "__main__":
    unittest.main()
