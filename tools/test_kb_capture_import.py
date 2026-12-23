"""Tests for tools/kb_capture_import.py: the ABADMIN SHOW and ARTEFACT POWER routes (v4.7.494, v4.7.496).

The record text is the game's, from the first live run (2026-11-13, kb/raw/live/captures/).

    python -B tools/test_kb_capture_import.py
"""
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_capture_import as ki  # noqa: E402

OBLIVIATE = """Ability: Obliviate (Record #2115)
Associated skill: Attainment
Skillpoints required: 38999
Blurb: Induce forgetfulness in your target.
Syntax: OBLIVIATE <target>
Extra info: Gives denizen affliction: Amnesia
Abfile:
Use a minor hypnosis technique to cause your target to forget what it was doing, giving it amnesia for a few seconds.
Useable on: denizens
Pre checks:
Ability range: none
Aggression type: non-aggressive
Requires arms: 0
Requires legs: 0
Useable entangled: No
Useable paralysed: No
Cooldown: 41.00 seconds
Resource: 28 rage
Skill specialisation: br_serpent"""

FISTSIGIL = """Ability: Fistsigil (Record #46)
Associated skill: Conjuration
Maps to record 785 (FIST)."""

# An empty slot, from the full run (2026-11-13): no name, no skill.
EMPTY = """Ability:  (Record #3293)
Associated skill:
Skillpoints required: 0
Blurb:
Syntax:
Abfile:

Useable on: none
Pre checks:
Ability range: none
Aggression type: non-aggressive
Requires arms: 0
Requires legs: 0
Useable entangled: No
Useable paralysed: No"""

ROOM = "The seethe and churn of magma writes an ashen end for Kalys, Ashtan's molten embrace marking his smouldering epitaph."

LIST = """Item ID       Item Name                           Power                Level
-------------------------------------------------------------------------------
385702        an Aldar Diadem                     faster_eq              2
-------------------------------------------------------------------------------"""

FASTER_EQ = """The faster_eq artefact power:
--------------------------------------------------------------------------------
Levels:                  2
Owner only:              No
Must be worn:            Yes
Owned:                   an Aldar Diadem (385702), level 2
--------------------------------------------------------------------------------"""


def capture(*blocks):
    """A kb_capture.txt text from (cmd, body, timeout) triples."""
    out = []
    for cmd, body, *rest in blocks:
        tail = " | TIMEOUT" if rest and rest[0] else ""
        out += [f"##### KBCAPTURE 2026-11-13T12:00:00Z | {cmd}{tail}", body, "##### END"]
    return "\n".join(out) + "\n"


def ab_path(name):
    return os.path.join("kb", "raw", "abadmin", name)


class AbadminRoute(unittest.TestCase):
    def test_a_record_is_filed_by_skill_ability_and_id(self):
        blocks = ki.parse(capture(("abadmin show 2115", OBLIVIATE)))
        files, stale, free, unanswered = ki.route_abadmin(blocks, {})
        path = ab_path("attainment_obliviate_2115.txt")
        self.assertEqual(list(files), [path])
        self.assertEqual(files[path], OBLIVIATE + "\n")
        self.assertEqual((stale, free, unanswered), ([], [], []))

    def test_the_ab_commands_header_is_not_a_record(self):
        # v4.7.494 looked for this line, which ABADMIN SHOW never prints.
        blocks = ki.parse(capture(("abadmin show 2115", "Obliviate (Attainment)  ABADMIN ID: 2115      Known: Yes")))
        files, _, free, unanswered = ki.route_abadmin(blocks, {})
        self.assertEqual((files, free), ({}, []))
        self.assertEqual([c for c, _ in unanswered], ["abadmin show 2115"])

    def test_a_pointer_record_is_a_record(self):
        files, *_ = ki.route_abadmin(ki.parse(capture(("abadmin show 46", FISTSIGIL))), {})
        self.assertEqual(files, {ab_path("conjuration_fistsigil_46.txt"): FISTSIGIL + "\n"})

    def test_an_empty_slot_is_a_record(self):
        # v4.7.496 read "(.+)" as the name, so ids 3293-3296 read as no answer.
        files, _, free, unanswered = ki.route_abadmin(ki.parse(capture(("abadmin show 3293", EMPTY))), {})
        self.assertEqual(files, {ab_path("unknown_unnamed_3293.txt"): EMPTY + "\n"})
        self.assertEqual((free, unanswered), ([], []))

    def test_a_room_line_before_the_record_is_not_part_of_it(self):
        files, *_ = ki.route_abadmin(ki.parse(capture(("abadmin show 46", ROOM + "\n" + FISTSIGIL))), {})
        self.assertEqual(files[ab_path("conjuration_fistsigil_46.txt")], FISTSIGIL + "\n")

    def test_a_late_answer_is_filed_by_its_own_first_line(self):
        # 2115 timed out empty and its record landed in the block of 2116.
        blocks = ki.parse(capture(("abadmin show 2115", "", True), ("abadmin show 2116", OBLIVIATE)))
        files, _, _, unanswered = ki.route_abadmin(blocks, {})
        self.assertEqual(list(files), [ab_path("attainment_obliviate_2115.txt")])
        self.assertEqual([c for c, _ in unanswered], ["abadmin show 2116"])

    def test_no_such_record_is_a_free_id_and_a_room_line_alone_is_no_answer(self):
        # Id 73 of the first run: a room line and its prompt closed the block before the game answered.
        blocks = ki.parse(capture(("abadmin show 44", "No such record."), ("abadmin show 73", ROOM)))
        files, _, free, unanswered = ki.route_abadmin(blocks, {})
        self.assertEqual((files, free), ({}, [44]))
        self.assertEqual(unanswered, [("abadmin show 73", ROOM)])

    def test_an_unchanged_record_writes_nothing(self):
        # The capture through Mudlet's MCP drops blank lines: that is no change (kb_abadmin.same_record).
        blocks = ki.parse(capture(("abadmin show 2115", OBLIVIATE)))
        filed = OBLIVIATE.replace("Abfile:\n", "Abfile:\n\n") + "\n"
        files, kept, _, _ = ki.route_abadmin(blocks, {2115: "attainment_obliviate_2115.txt"}, read=lambda n: filed)
        self.assertEqual((files, kept), ({}, []))

    def test_a_changed_record_is_filed_with_the_date_and_the_old_file_stays(self):
        # kb/raw/abadmin/README.md: a raw file is never edited or removed; the generators read the dated file.
        blocks = ki.parse(capture(("abadmin show 2115", OBLIVIATE)))
        older = OBLIVIATE.replace("38999", "39999")
        files, kept, _, _ = ki.route_abadmin(blocks, {2115: "attainment_obliviate_2115.txt"}, read=lambda n: older)
        self.assertEqual(files, {ab_path("attainment_obliviate_2115@2026-11-13.txt"): OBLIVIATE + "\n"})
        self.assertEqual(kept, [ab_path("attainment_obliviate_2115.txt")])
        # A renamed ability is a change too; the old name stays as history.
        files, kept, _, _ = ki.route_abadmin(blocks, {2115: "serpent_obliviate_2115.txt"},
                                             read=lambda n: OBLIVIATE.replace("Attainment", "Serpent"))
        self.assertEqual(list(files), [ab_path("attainment_obliviate_2115@2026-11-13.txt")])
        self.assertEqual(kept, [ab_path("serpent_obliviate_2115.txt")])

    def test_ab_ids_reads_the_first_line_of_each_file(self):
        with tempfile.TemporaryDirectory() as d:
            with open(os.path.join(d, "attainment_obliviate_2115.txt"), "w", encoding="utf-8") as fh:
                fh.write(OBLIVIATE + "\n")
            with open(os.path.join(d, "notes.txt"), "w", encoding="utf-8") as fh:
                fh.write("Obliviate (Attainment)  ABADMIN ID: 2115      Known: Yes\n")
            self.assertEqual(ki.ab_ids(d), {2115: "attainment_obliviate_2115.txt"})
            with open(os.path.join(d, "attainment_obliviate_2115@2026-12-16.txt"), "w", encoding="utf-8") as fh:
                fh.write(OBLIVIATE + "\n")
            self.assertEqual(ki.ab_ids(d), {2115: "attainment_obliviate_2115@2026-12-16.txt"})

    def test_every_repo_file_is_named_by_its_own_id(self):
        have = ki.ab_ids(os.path.join(ki.ROOT, ki.AB_DIR))
        for ab_id, name in have.items():
            self.assertRegex(name, r"_%d(@\d{4}-\d{2}-\d{2})?\.txt$" % ab_id)


class ShowRoute(unittest.TestCase):
    """AFFLICTION SHOW answers: a raw file is never overwritten (kb/raw/live/affliction_show/README.md)."""
    GEN = ["Affliction:         Generosity", "Description:        Generosity causes you to give away your material possessions."]

    def rel(self, name):
        return os.path.join("kb", "raw", "live", "affliction_show", name)

    def test_a_new_name_an_unchanged_answer_and_a_changed_one(self):
        rec = {"generosity": ("2026-12-16T02:00:00Z", "affliction show generosity", self.GEN)}
        self.assertEqual(list(ki.route_shows(rec, {}, read=None)), [self.rel("generosity.txt")])
        filed = "# affliction show generosity  (2026-10-24T01:40:16Z)\n" + "\n".join(self.GEN) + "\n"
        self.assertEqual(ki.route_shows(rec, {"generosity": ["generosity.txt"]}, read=lambda n: filed), {})
        changed = {"generosity": ("2026-12-16T02:00:00Z", "affliction show generosity",
                                  [self.GEN[0], "Description:        Generosity causes your passive curing to be given away."])}
        out = ki.route_shows(changed, {"generosity": ["generosity.txt"]}, read=lambda n: filed)
        self.assertEqual(list(out), [self.rel("generosity@2026-12-16.txt")])


class ArtefactRoute(unittest.TestCase):
    def test_the_list_and_each_power(self):
        blocks = ki.parse(capture(("artefact power list owned", LIST),
                                  ("artefact power show faster_eq", FASTER_EQ),
                                  ("artefact power show tuning", "")))
        files, silent = ki.route_artefacts(blocks)
        lst = os.path.join("kb", "raw", "live", "artefact_power_list_owned.txt")
        show = os.path.join("kb", "raw", "artefacts", "faster_eq.txt")
        self.assertEqual(sorted(files), sorted([lst, show]))
        self.assertIn("385702        an Aldar Diadem", files[lst])
        self.assertTrue(files[show].startswith("# artefact power show faster_eq  (2026-11-13T12:00:00Z)\n"))
        self.assertIn("Must be worn:            Yes", files[show])
        self.assertEqual(silent, ["artefact power show tuning"])

    def test_routed_commands_do_not_also_go_to_other(self):
        for cmd in ("abadmin show 12", "artefact power list owned", "artefact power show tuning", "help cures", "help 13.7.8"):
            self.assertTrue(ki.is_routed(cmd), cmd)  # HELP goes to tools/kb_help.py
        for cmd in ("helper", "abadmin", "artefact list"):
            self.assertFalse(ki.is_routed(cmd), cmd)

    def test_help_blocks_are_not_in_the_whole_copy(self):
        head = "##### KBCAPTURE 2026-12-15T11:00:00Z | "
        text = head + "help 4.6\n4.6 X\n##### END\n" + head + "affliction list\nparalysis\n##### END\n"
        self.assertEqual(ki.without_classleads(text), head + "affliction list\nparalysis\n##### END\n")
        self.assertEqual(ki.without_classleads(head + "help 4.6\n4.6 X\n##### END\n"), "")


    def test_abadmin_blocks_are_not_in_the_whole_copy(self):
        head = "##### KBCAPTURE 2026-12-20T05:00:00Z | "
        text = head + "abadmin show 12\nAbility: X (Record #12)\n##### END\n" + head + "affliction list\nparalysis\n##### END\n"
        self.assertEqual(ki.without_classleads(text), head + "affliction list\nparalysis\n##### END\n")
        self.assertEqual(ki.without_classleads(head + "abadmin show 13\nNo such record.\n##### END\n"), "")


class Whole(unittest.TestCase):
    """A run of main() on a temporary tree."""

    def setUp(self):
        import shutil
        import subprocess
        self.tmp = tempfile.mkdtemp(prefix="ki_")
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.saved = (ki.ROOT, ki.LIVE, subprocess.run, sys.argv)
        ki.ROOT, ki.LIVE = self.tmp, os.path.join(self.tmp, "kb", "raw", "live")
        subprocess.run = lambda *a, **k: None
        self.addCleanup(self.restore)
        self.profile = os.path.join(self.tmp, "profile")
        os.makedirs(self.profile)
        for rel in (("kb", "raw", "live", "affliction_show"), ("kb", "raw", "abadmin")):
            os.makedirs(os.path.join(self.tmp, *rel))

    def restore(self):
        import subprocess
        ki.ROOT, ki.LIVE, subprocess.run, sys.argv = self.saved

    def run_main(self, text):
        src = os.path.join(self.profile, "kb_capture.txt")
        with open(src, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        sys.argv = ["kb_capture_import.py", "--file", src]
        import contextlib
        import io
        with contextlib.redirect_stdout(io.StringIO()) as out:
            ki.main()
        return out.getvalue()

    def captures(self):
        d = os.path.join(ki.LIVE, "captures")
        return sorted(os.listdir(d)) if os.path.isdir(d) else []

    def test_a_capture_of_only_abadmin_blocks_writes_no_capture_copy_but_files_the_record(self):
        self.run_main(capture(("abadmin show 2115", OBLIVIATE), ("abadmin show 2116", "No such record.")))
        self.assertEqual(self.captures(), [])
        self.assertTrue(os.path.exists(os.path.join(ki.ROOT, "kb", "raw", "abadmin", "attainment_obliviate_2115.txt")))

    def test_a_capture_with_another_block_still_writes_the_copy_without_the_abadmin_ones(self):
        head = "##### KBCAPTURE 2026-12-20T05:00:00Z | "
        self.run_main(head + "abadmin show 2116\nNo such record.\n##### END\n" + head + "affliction list\nparalysis\n##### END\n")
        files = self.captures()
        self.assertEqual(len(files), 1)
        body = open(os.path.join(ki.LIVE, "captures", files[0]), encoding="utf-8").read()
        self.assertIn("affliction list", body)
        self.assertNotIn("abadmin show", body)

    def test_an_import_file_older_than_a_week_is_deleted_and_the_new_one_stays(self):
        import time
        old = os.path.join(self.profile, "kb_capture.imported-2026-12-01_050000.txt")
        keep = os.path.join(self.profile, "kb_capture.imported-2026-12-18_050000.txt")
        other = os.path.join(self.profile, "notes.txt")
        for p in (old, keep, other):
            open(p, "w").write("x")
        t = time.time()
        os.utime(old, (t - 9 * 86400, t - 9 * 86400))
        os.utime(keep, (t - 2 * 86400, t - 2 * 86400))
        os.utime(other, (t - 30 * 86400, t - 30 * 86400))
        self.assertEqual(ki.prune_imported(self.profile, t), ["kb_capture.imported-2026-12-01_050000.txt"])
        self.assertFalse(os.path.exists(old))
        self.assertTrue(os.path.exists(keep) and os.path.exists(other))

    def test_the_file_just_renamed_is_never_pruned_even_when_its_source_was_old(self):
        import time
        head = "##### KBCAPTURE 2026-12-20T05:00:00Z | "
        src = os.path.join(self.profile, "kb_capture.txt")
        with open(src, "w", encoding="utf-8", newline="\n") as f:
            f.write(head + "abadmin show 2116\nNo such record.\n##### END\n")
        t = time.time()
        os.utime(src, (t - 30 * 86400, t - 30 * 86400))               # the capture sat in the profile for a month; a rename keeps this mtime
        import io, contextlib
        sys.argv = ["kb_capture_import.py", "--file", src]
        with contextlib.redirect_stdout(io.StringIO()):
            ki.main()
        left = os.listdir(self.profile)
        self.assertEqual(len(left), 1)
        self.assertTrue(left[0].startswith("kb_capture.imported-"))
        self.assertEqual(ki.prune_imported(self.profile, t), [left[0]])    # without `keep` it would go

    def test_main_prunes_after_a_successful_import_and_keeps_the_fresh_file(self):
        import time
        old = os.path.join(self.profile, "kb_capture.imported-2026-12-01_050000.txt")
        open(old, "w").write("x")
        t = time.time()
        os.utime(old, (t - 9 * 86400, t - 9 * 86400))
        head = "##### KBCAPTURE 2026-12-20T05:00:00Z | "
        self.run_main(head + "abadmin show 2116\nNo such record.\n##### END\n")
        left = sorted(os.listdir(self.profile))
        self.assertEqual(len(left), 1)
        self.assertTrue(left[0].startswith("kb_capture.imported-") and "2026-12-01" not in left[0])


if __name__ == "__main__":
    unittest.main()
