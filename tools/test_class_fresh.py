"""The live-first gate (tools/class_fresh.py): offline, on a small fake tree. Run: python -B tools/test_class_fresh.py"""
import io
import json
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import class_fresh as cf

DAY = 86400
T = {"2026-12-10": 1796860800, "2026-12-16": 1797379200, "2026-12-17": 1797465600}   # midnight UTC


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


class Tree(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="cf_root_")
        self.out = tempfile.mkdtemp(prefix="cf_news_")
        self.addCleanup(shutil.rmtree, self.root, True)
        self.addCleanup(shutil.rmtree, self.out, True)
        write(os.path.join(self.root, "kb/classes/pariah.md"), "# Pariah\n\n## Memorium (2 abilities)\n\ntext\n\n## Charnel (1 abilities)\n")
        write(os.path.join(self.root, "kb/classes/serpent.md"), "# Serpent\n\n## Venom (1 abilities)\n")
        write(os.path.join(self.root, "kb/classes/abilities.json"), json.dumps({
            "Memorium": {"abilities": [{"skill": "Epitaph"}, {"skill": "Wrack"}]},
            "Charnel": {"abilities": [{"skill": "Rot"}]},
            "Venom": {"abilities": [{"skill": "Bite"}]}}))
        self.rows([("Memorium", "memorium_epitaph_1.txt"), ("Memorium", "memorium_wrack_2.txt"), ("Charnel", "charnel_rot_3.txt"), ("Venom", "venom_bite_4@2026-12-16.txt")])
        write(os.path.join(self.root, cf.SWEEPS), "# comment\n2026-12-10  a sweep\n")

    def rows(self, items):
        write(os.path.join(self.root, "kb/classes/abadmin.json"), json.dumps({"abilities": [{"skill": s, "file": f} for s, f in items]}))

    def post(self, sec, pid, day, message):
        write(os.path.join(self.out, "posts", "%s_%d.json" % (sec, pid)), json.dumps({"id": pid, "section": sec, "date": T[day], "message": message}))

    def ok_at(self, day):
        write(os.path.join(self.out, "state.json"), json.dumps({"ok_at": T[day] + 3600}))


class Parts(Tree):
    def test_skills_come_from_the_headings(self):
        self.assertEqual(cf.skills_of("pariah", self.root), ["Memorium", "Charnel"])
        self.assertEqual(cf.skills_of("nobody", self.root), [])
        # Dragon has no wiki page: its skill comes from SKILLS_WITHOUT_PAGE (2026-12-17, the gate said "no class page").
        self.assertEqual(cf.skills_of("dragon", self.root), ["Dragoncraft"])
        self.assertEqual(cf.skills_of("Dragonform", self.root), ["Dragoncraft"])

    def test_a_class_name_maps_to_its_page(self):
        self.assertEqual(cf.page_name("Mage"), "magi")
        self.assertEqual(cf.page_name("tekura"), "monk")

    def test_the_newest_dated_record_file_is_found_and_undated_ones_are_not_dates(self):
        self.assertEqual(cf.record_dates("Memorium", self.root), (2, None))
        self.rows([("Memorium", "memorium_epitaph_1@2026-12-10.txt"), ("Memorium", "memorium_wrack_2@2026-12-16.txt")])
        self.assertEqual(cf.record_dates("Memorium", self.root), (2, "2026-12-16"))
        self.assertEqual(cf.record_dates("memorium", self.root)[0], 2)

    def test_the_capture_date_is_the_newest_of_sweep_and_dated_record(self):
        self.assertEqual(cf.capture_date(["Memorium"], self.root), "2026-12-10")          # the sweep only
        self.assertEqual(cf.capture_date(["Venom"], self.root), "2026-12-16")            # a dated record is newer
        os.remove(os.path.join(self.root, cf.SWEEPS))
        self.assertIsNone(cf.capture_date(["Memorium"], self.root))                       # nothing known

    def test_the_sweep_file_skips_comments(self):
        self.assertEqual(cf.sweep_dates(self.root), ["2026-12-10"])

    def test_note_sweep_appends_once(self):
        self.assertTrue(cf.note_sweep("2026-12-17", "nightly", self.root, today="2026-12-17")[1])
        self.assertEqual(cf.sweep_dates(self.root), ["2026-12-10", "2026-12-17"])
        self.assertFalse(cf.note_sweep("2026-12-17", "nightly", self.root, today="2026-12-17")[1])      # the same line again: nothing
        self.assertEqual(cf.sweep_dates(self.root), ["2026-12-10", "2026-12-17"])
        self.assertTrue(cf.note_sweep("2026-12-17", "a second sweep", self.root, today="2026-12-17")[1])  # another note is another line

    def test_note_sweep_refuses_a_bad_a_non_calendar_or_a_future_date(self):
        for bad in ("17-12-2026", "2026-13-40", "2026-02-30", "2026-1-5", "", "2026-12-17T05:00", "tomorrow", "20261217", "2026-W51-3"):
            with self.assertRaises(ValueError, msg=bad):
                cf.note_sweep(bad, "x", self.root, today="2026-12-20")
        with self.assertRaises(ValueError):
            cf.note_sweep("2026-12-21", "x", self.root, today="2026-12-20")
        self.assertEqual(cf.sweep_dates(self.root), ["2026-12-10"])
        self.assertTrue(cf.note_sweep("2026-12-20", "today", self.root, today="2026-12-20")[1])      # today itself is allowed

    def test_main_passes_the_abadmin_limit_through(self):
        import io
        out = []
        for limit in ("250", "1"):
            buf, old = io.StringIO(), sys.stdout
            sys.stdout = buf
            try:
                cf.main(["pariah", "--out", os.path.join(self.out, "nowhere"), "--today", "2027-06-01", "--max-abadmin-age", limit])
            finally:
                sys.stdout = old
            out.append(buf.getvalue())
        self.assertNotIn("ABADMIN capture is", out[0])      # the real capture of the class is at most 250 days old on that day
        self.assertIn("ABADMIN capture is", out[1])

    def test_main_note_sweep_reports_a_refusal_with_exit_2(self):
        import io
        buf, old = io.StringIO(), sys.stdout
        sys.stdout = buf
        try:
            code = cf.main(["--note-sweep", "2026-02-30", "x", "--today", "2026-12-20"])
        finally:
            sys.stdout = old
        self.assertEqual(code, 2)
        self.assertIn("refused", buf.getvalue())

    def test_open_reports_are_the_class_skills_and_not_archived(self):
        reps = [{"id": 5, "skill": "Memorium", "archived": False}, {"id": 4, "skill": "Memorium", "archived": True},
                {"id": 3, "skill": "Venom", "archived": False}, {"id": 2, "skill": "charnel", "archived": False}]
        self.assertEqual([r["id"] for r in cf.open_reports(["Memorium", "Charnel"], reps)], [2, 5])

    def test_the_capture_line_asks_ab_class_commands_and_open_reports(self):
        reps = [{"id": 5, "skill": "Memorium", "archived": False}]
        line = cf.kbcapture_line(["Memorium", "Charnel"], "pariah", reps)
        self.assertEqual(line, "kbcapture ab memorium | ab charnel | epitaph | swarms | classlead show 5")
        self.assertEqual(cf.kbcapture_line(["Venom"], "serpent", []), "kbcapture ab venom")     # no table row: no extra command

    def test_every_class_command_is_named_by_a_record_of_the_class(self):
        raw = os.path.join(cf.ROOT, "kb", "raw", "abadmin")
        text = " ".join(open(os.path.join(raw, f), encoding="utf-8", errors="replace").read() for f in os.listdir(raw) if f.endswith(".txt")).upper()
        for cls, cmds in cf.CLASS_COMMANDS.items():
            for c in cmds:
                self.assertIn(c.upper(), text, "%s: no ABADMIN record names %s" % (cls, c))


class News(Tree):
    def test_a_line_naming_a_skill_or_ability_is_found_and_another_class_is_not(self):
        self.post("changes", 1, "2026-12-16", "Changes\n - EPITAPH now costs less.\n - WRACK is faster.\n - Something about BITE.\n - Unrelated.")
        got = cf.news_lines(["Memorium", "Charnel"], None, self.out, self.root)
        self.assertEqual([(g[3], g[6]) for g in got], [(2, ["Epitaph"]), (3, ["Wrack"])])

    def test_a_heading_that_names_the_skill_matches_its_lines(self):
        self.post("classleads", 2, "2026-12-16", "More changes!\n\nMemorium\n--------\n* (9): a new thing.")
        got = cf.news_lines(["Memorium"], None, self.out, self.root)
        self.assertEqual(len(got), 1)
        self.assertEqual(got[0][4], "Memorium")

    def test_since_excludes_the_day_itself_and_earlier(self):
        self.post("changes", 1, "2026-12-10", "x\n - EPITAPH one")
        self.post("changes", 2, "2026-12-16", "x\n - EPITAPH two")
        self.post("changes", 3, "2026-12-17", "x\n - EPITAPH three")
        got = cf.news_lines(["Memorium"], "2026-12-16", self.out, self.root)
        self.assertEqual([g[1] for g in got], [3])
        self.assertEqual([g[1] for g in cf.news_lines(["Memorium"], None, self.out, self.root)], [1, 2, 3])

    def test_announce_is_not_read(self):
        self.post("announce", 9, "2026-12-17", "EPITAPH")
        self.assertEqual(cf.news_lines(["Memorium"], None, self.out, self.root), [])


class Verdict(unittest.TestCase):
    base = dict(cap="2026-12-16", today="2026-12-17", max_age=2, news_day="2026-12-17", n_news=0, list_day="2026-12-17", news_present=True)

    def v(self, **kw):
        a = dict(self.base)
        a.update(kw)
        return cf.verdict(**a)

    def test_fresh(self):
        good, text = self.v()
        self.assertTrue(good)
        self.assertTrue(text.startswith("FRESH"))

    def test_each_reason_makes_it_stale_and_is_named(self):
        for kw, word in [({"cap": None}, "no capture date"), ({"cap": "2026-12-08"}, "ABADMIN capture"), ({"news_present": False}, "news store is missing"),
                         ({"news_day": None}, "no good run"), ({"news_day": "2026-12-10"}, "last updated"), ({"n_news": 2}, "2 news line"),
                         ({"list_day": None}, "no classlead list"), ({"list_day": "2026-12-10"}, "classlead list was captured")]:
            good, text = self.v(**kw)
            self.assertFalse(good, kw)
            self.assertTrue(text.startswith("STALE"), kw)
            self.assertIn(word, text, kw)

    def test_the_limit_itself_is_fresh(self):
        self.assertTrue(self.v(cap="2026-12-09")[0])          # 8 days: ABADMIN is swept once a week
        self.assertFalse(self.v(cap="2026-12-08")[0])
        self.assertTrue(self.v(list_day="2026-12-15")[0])     # 2 days: the classleads are asked each night
        self.assertFalse(self.v(list_day="2026-12-14")[0])

    def test_reasons_add_up(self):
        good, text = self.v(cap="2026-12-01", n_news=1)
        self.assertEqual(text.count(";"), 1)


class Whole(Tree):
    def go(self, **kw):
        a = dict(since=None, out=self.out, max_age=2, today="2026-12-17", root=self.root, reports=[], list_stamp="2026-12-17T05:34:21Z")
        a.update(kw)
        return cf.report("pariah", **a)

    def test_fresh_when_the_capture_is_recent_and_no_line_followed_it(self):
        write(os.path.join(self.root, cf.SWEEPS), "2026-12-16  sweep\n")
        self.post("changes", 1, "2026-12-16", "x\n - EPITAPH on the day of the capture")
        self.ok_at("2026-12-17")
        good, lines = self.go()
        self.assertTrue(good, "\n".join(lines))
        self.assertIn("FRESH", lines[-1])

    def test_posts_that_are_not_read_yet_make_it_stale(self):
        write(os.path.join(self.root, cf.SWEEPS), "2026-12-16  sweep\n")
        self.post("changes", 1, "2026-12-16", "x\n - EPITAPH on the day of the capture")
        for unread, fresh in (({"changes": 15, "classleads": 4}, False), ({}, True)):
            write(os.path.join(self.out, "state.json"), json.dumps({"ok_at": T["2026-12-17"] + 3600, "unread": unread}))
            good, lines = self.go()
            self.assertEqual(good, fresh, lines[-1])
        write(os.path.join(self.out, "state.json"), json.dumps({"ok_at": T["2026-12-17"] + 3600, "unread": {"changes": 1}}))
        self.assertIn("STALE: the news store is behind: 1 post of changes not read yet", self.go()[1][-1])

    def test_a_line_after_the_capture_makes_it_stale_and_is_printed(self):
        write(os.path.join(self.root, cf.SWEEPS), "2026-12-16  sweep\n")
        self.post("changes", 1, "2026-12-17", "x\n - EPITAPH changed today")
        self.ok_at("2026-12-17")
        good, lines = self.go()
        self.assertFalse(good)
        self.assertIn("EPITAPH changed today", "\n".join(lines))
        self.assertIn("STALE", lines[-1])
        self.assertIn("1 news line", lines[-1])

    def test_a_missing_news_store_is_stale_never_fresh(self):
        write(os.path.join(self.root, cf.SWEEPS), "2026-12-16  sweep\n")
        good, lines = self.go(out=os.path.join(self.out, "nowhere"))
        self.assertFalse(good)
        self.assertIn("news store is missing", lines[-1])

    def test_an_unknown_class_is_reported(self):
        good, lines = cf.report("nobody", None, self.out, 2, "2026-12-17", root=self.root)
        self.assertIsNone(good)
        self.assertIn("no class page", lines[0])

    def test_the_output_has_the_capture_line_and_the_sweep_date(self):
        write(os.path.join(self.root, cf.SWEEPS), "2026-12-16  sweep\n")
        good, lines = self.go(reports=[{"id": 7, "skill": "Charnel", "archived": False}])
        text = "\n".join(lines)
        self.assertIn("kbcapture ab memorium | ab charnel | epitaph | swarms | classlead show 7", text)
        self.assertIn("newest full sweep: 2026-12-16", text)

    def test_main_exit_code_follows_the_verdict(self):
        buf = io.StringIO()
        old = sys.stdout
        sys.stdout = buf
        try:
            code = cf.main(["pariah", "--out", os.path.join(self.out, "nowhere"), "--today", "2026-12-17"])
        finally:
            sys.stdout = old
        self.assertEqual(code, 1)
        self.assertIn("STALE", buf.getvalue())


if __name__ == "__main__":
    unittest.main(verbosity=1)
