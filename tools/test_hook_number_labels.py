#!/usr/bin/env python3
"""Tests for tools/hook_number_labels.py (the Stop hook that blocks an unlabeled quantitative claim).

    python -B tools/test_hook_number_labels.py

Both ways: an unlabeled claim blocks, the same claim with a label passes, the exemptions pass, stop_hook_active allows, a broken
transcript allows and logs an error. Run lines go to a temp folder (LEVI_REPEATS), never into the real record.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import hook_number_labels as h          # noqa: E402

HOOK = os.path.join(TOOLS, "hook_number_labels.py")


class Claims(unittest.TestCase):
    def test_violation(self):
        self.assertTrue(h.claims("Aurum took weariness 10 of 15 times."))
        self.assertTrue(h.claims("Berkana is wasted in 40% of wades."))
        self.assertTrue(h.claims("We see 3 per wade of these."))
        self.assertTrue(h.claims("Hit rate was 7/9 here."))

    def test_compliance(self):
        for label in ("UNCHECKED", "UNVERIFIED", "OURS", "BASE", "ANOTHER PLAYER", "[checked: r-20261216-ab12]", "kb/mechanics/x.md",
                      "tools/foo.py:12"):
            self.assertEqual(h.claims("Aurum took weariness 10 of 15 times (%s)." % label), [], label)

    def test_exemptions(self):
        for text in ("Passed: 40  Failed: 0", "12 PASS, 0 FAIL", "Ready to push: YES", "The full CI passed 75 of 75.",
                     "v4.7.646 shipped", "Seen on 2026-12-16 at 10:30", "See C:/a/b/1/2/file", "3 of 4 tests ran", "We made 16 tests",
                     "Aurum ran\n```\n9 of 12 in code 50%\n```", "> you hit him 10 of 15", "Use `10 of 15` as text"):
            self.assertEqual(h.claims(text), [], text)

    def test_label_covers_only_its_sentence(self):
        self.assertEqual(len(h.claims("Weariness 10 of 15 (UNCHECKED). Berkana is 40% wasted.")), 1)

    def test_bullet_unit(self):
        self.assertEqual(h.claims("- a: 10 of 15\n- b: 4 of 9 [checked: r-1]"), ["- a: 10 of 15"])


class Run(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="numlabels-", dir=os.environ.get("TEMP"))
        self.env = dict(os.environ, LEVI_REPEATS=self.d)

    def tearDown(self):
        shutil.rmtree(self.d, ignore_errors=True)

    def transcript(self, text):
        p = os.path.join(self.d, "t.jsonl")
        with open(p, "w", encoding="utf-8") as f:
            f.write(json.dumps({"type": "user", "message": {"role": "user", "content": "hi"}}) + "\n")
            f.write(json.dumps({"type": "assistant", "message": {"id": "m1", "content": [{"type": "text", "text": text}]}}) + "\n")
        return p

    def run_hook(self, payload):
        r = subprocess.run([sys.executable, "-B", HOOK], input=json.dumps(payload), capture_output=True, text=True, env=self.env, timeout=30)
        runs = []
        f = os.path.join(self.d, "hook-number-labels.jsonl")
        if os.path.exists(f):
            runs = [json.loads(x) for x in open(f, encoding="utf-8")]
        return r, runs

    def test_block(self):
        r, runs = self.run_hook({"session_id": "s", "transcript_path": self.transcript("aurum took weariness 10 of 15"), "stop_hook_active": False})
        self.assertEqual(r.returncode, 0)
        out = json.loads(r.stdout)
        self.assertEqual(out["decision"], "block")
        self.assertIn("10 of 15", out["reason"])
        self.assertEqual([x["result"] for x in runs], ["block"])
        self.assertEqual(runs[0]["control"], "number-labels")

    def test_pass_labeled(self):
        r, runs = self.run_hook({"session_id": "s", "transcript_path": self.transcript("aurum took weariness 10 of 15 UNCHECKED"), "stop_hook_active": False})
        self.assertEqual(r.stdout, "")
        self.assertEqual([x["result"] for x in runs], ["pass"])

    def test_last_assistant_message_wins_over_the_transcript(self):
        # The transcript may still end with the previous reply (Stop docs): the field is the reply being checked.
        r, runs = self.run_hook({"session_id": "s", "transcript_path": self.transcript("all labeled, UNCHECKED 3 of 4"),
                                 "last_assistant_message": "aurum took weariness 10 of 15", "stop_hook_active": False})
        self.assertIn('"decision": "block"', r.stdout)
        r, runs = self.run_hook({"session_id": "s", "transcript_path": self.transcript("aurum took weariness 10 of 15"),
                                 "last_assistant_message": "aurum took weariness 10 of 15 UNCHECKED", "stop_hook_active": False})
        self.assertNotIn("block", r.stdout)

    def test_stop_hook_active_allows(self):
        r, runs = self.run_hook({"session_id": "s", "transcript_path": self.transcript("aurum took weariness 10 of 15"), "stop_hook_active": True})
        self.assertEqual((r.returncode, r.stdout), (0, ""))
        self.assertEqual([x["result"] for x in runs], ["pass"])

    def test_broken_transcript_allows_and_logs_error(self):
        p = os.path.join(self.d, "bad.jsonl")
        open(p, "w").write("not json\n{{{\n")
        for payload in ({"session_id": "s", "transcript_path": p}, {"session_id": "s", "transcript_path": os.path.join(self.d, "none")},
                        {"session_id": "s"}):
            r, runs = self.run_hook(payload)
            self.assertEqual((r.returncode, r.stdout), (0, ""))
        self.assertEqual(sum(x["result"] == "error" for x in runs), 2)       # the unparsable file has no assistant text: a pass

    def test_garbage_stdin_allows(self):
        r = subprocess.run([sys.executable, "-B", HOOK], input="}{", capture_output=True, text=True, env=self.env, timeout=30)
        self.assertEqual((r.returncode, r.stdout), (0, ""))


if __name__ == "__main__":
    unittest.main(verbosity=1)
