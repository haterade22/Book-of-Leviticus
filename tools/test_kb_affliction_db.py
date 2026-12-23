"""Tests for tools/kb_affliction_db.py: the newest AFFLICTION SHOW capture of a name wins (2026-12-16).

The record text is the game's (kb/raw/live/affliction_show/generosity.txt and generosity@2026-12-16.txt).

    python -B tools/test_kb_affliction_db.py
"""
import json
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_affliction_db as kd  # noqa: E402

OLD = """# affliction show generosity  (2026-10-24T01:40:16Z)
Affliction:         Generosity
Diagnose:           extremely generous.
Cure(s):            Eat Bellwort / Eat Cuprum
Description:        Generosity causes you to give away your material possessions.
Accentato:          Yes
CadmusCurse:        No
"""
NEW = """# affliction show generosity  (2026-12-16, through Mudlet's MCP; PARTIAL CAPTURE: the last line)
Affliction:         Generosity
Diagnose:           extremely generous.
Cure(s):            Eat Bellwort / Eat Cuprum
Description:        Generosity causes your passive curing to be given to your allies in the room instead of yourself.
Accentato:          Yes
"""


def build(files):
    with tempfile.TemporaryDirectory() as d:
        for name, text in files.items():
            with open(os.path.join(d, name), "w", encoding="utf-8") as fh:
                fh.write(text)
        js, md, _ = kd.build(d)
    return json.loads(js), md


class NewestWins(unittest.TestCase):
    def test_the_dated_capture_is_in_force_and_the_old_one_is_history(self):
        newer = NEW.replace("instead of yourself", "instead of yourself, twice")
        db, md = build({"generosity.txt": OLD, "generosity@2026-12-16.txt": NEW, "generosity@2027-01-02.txt": newer})
        rec = db["generosity"]
        self.assertTrue(rec["description"].endswith("twice."))
        self.assertEqual(rec["source"], "kb/raw/live/affliction_show/generosity@2027-01-02.txt")
        self.assertEqual(rec["history"], ["kb/raw/live/affliction_show/generosity.txt",
                                          "kb/raw/live/affliction_show/generosity@2026-12-16.txt"])
        self.assertEqual(list(db), ["generosity"])  # one record per name, keyed without the date
        self.assertIn("[`generosity`](../raw/live/affliction_show/generosity@2027-01-02.txt) *partial* Generosity", md)

    def test_an_older_line_stays_matchable_for_older_logs(self):
        # Itching, 2026-12-16: "to itch yourself" became "to scratch yourself"; a log of October still shows the old one.
        old = OLD.replace("Diagnose:", "Afflicted msg:      A terrible urge to itch yourself bloody comes over you.\nDiagnose:")
        new = NEW.replace("Diagnose:", "Afflicted msg:      A terrible urge to scratch yourself bloody comes over you.\nDiagnose:")
        db, _ = build({"generosity.txt": old, "generosity@2026-12-16.txt": new})
        rec = db["generosity"]
        self.assertEqual(rec["afflicted_msg"], "A terrible urge to scratch yourself bloody comes over you.")
        self.assertEqual(rec["older_msgs"], {"afflicted_msg": ["A terrible urge to itch yourself bloody comes over you."]})
        db, _ = build({"generosity.txt": old, "generosity@2026-12-16.txt": old})
        self.assertNotIn("older_msgs", db["generosity"])  # the same line twice is no older line

    def test_a_single_full_capture_has_no_history_and_is_not_partial(self):
        db, md = build({"generosity.txt": OLD})
        self.assertNotIn("history", db["generosity"])
        self.assertNotIn("partial_capture", db["generosity"])
        self.assertIn("[`generosity`](../raw/live/affliction_show/generosity.txt) Generosity", md)

    def test_a_new_name_filed_with_a_date_alone(self):
        db, _ = build({"exhaustion@2026-12-16.txt": NEW.replace("Generosity", "Exhaustion")})
        self.assertEqual(db["exhaustion"]["name"], "Exhaustion")

    def test_the_header_and_blank_lines_are_no_change(self):
        self.assertTrue(kd.same_show(OLD, OLD.replace("2026-10-24T01:40:16Z", "2026-12-17T00:00:00Z") + "\n\n"))
        self.assertFalse(kd.same_show(OLD, NEW))

    def test_the_repo_uses_the_2026_12_16_records(self):
        db = json.load(open(kd.OUT_JSON, encoding="utf-8"))
        self.assertTrue(db["generosity"]["description"].startswith("Generosity causes your passive curing"))
        self.assertEqual(db["airfisted"]["description"], "A windy gale prevents parrying.")
        self.assertEqual(db["exhaustion"]["cures"], "Time")
        for key in ("ablaze", "airfisted", "burning", "generosity", "itching", "mycalium", "tenderskin"):
            self.assertTrue(db[key]["source"].endswith(f"{key}@2026-12-16.txt"), key)
            self.assertEqual(db[key]["history"], [f"kb/raw/live/affliction_show/{key}.txt"])

    def test_the_repo_pages_are_current(self):
        js, md, _ = kd.build()
        for path, text in ((kd.OUT_JSON, js), (kd.OUT_MD, md)):
            with open(path, encoding="utf-8") as fh:
                self.assertEqual(fh.read(), text, path)


if __name__ == "__main__":
    unittest.main(verbosity=1)
