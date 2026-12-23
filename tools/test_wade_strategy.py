"""The strategy analyst (tools/wade_strategy.py): the candidates, the pick, the once-a-week run, the history and the mailbox call (mocked).

Run: python -B tools/test_wade_strategy.py

The statistics dict has the shape that tools/wade_stats.py `analyse` returns (only the keys that the analyst reads); the database has the real
schema (tools/wade_db.py SCHEMA) with the echoes of the stone lines as the client writes them (`stones: the Lessers stone is cast: ...`).
"""
import os
import shutil
import sqlite3
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wade_db
import wade_death
import wade_report
import wade_strategy as ws

NOW = time.mktime((2026, 12, 14, 12, 0, 0, 0, 0, -1))
DAY = 86400


def stats(cls_now="Serpent", sure=True, killers=(), kinds=(), boons=()):
    wades = [{"source": "log", "class": "Runewarden", "started": NOW - 20 * DAY, "id": 3},
             {"source": "log", "class": cls_now, "started": NOW - 3 * DAY, "id": 2}, {"source": "log", "class": cls_now, "started": NOW - 2 * DAY, "id": 1}]      # oldest first: the last wade is the class now
    return {"data": {"wades": wades},
            "classes": [{"class": "Runewarden", "n": 33, "fair": 32.0, "lo": 30.0 if sure else 22.0, "hi": 34.0, "best": 54},
                        {"class": cls_now, "n": 29, "fair": 23.0, "lo": 21.0, "hi": 26.0, "best": 50}],
            "killers": list(killers), "boons": list(boons), "boon_kinds": list(kinds), "fights": {"recorded": {"deaths": 40}}}


def kind(name="immunity to an affliction", verdict="bad", rr=1.24, z=5.0):
    return {"kind": name, "verdict": verdict, "rr": rr, "z": z, "recent": 1.19, "boons": ["a"] * 32}


def killer(name="a lesser fire elemental", n=4):
    return {"killer": name, "n": n, "ripples": [27, 27, 39, 39][:n], "kinds": ["fire", "asphyxiation"]}


def database(folder, with_stone=0, without=0, deep_with=40, deep_without=30):
    path = os.path.join(folder, "wades.db")
    if os.path.exists(path):
        os.remove(path)
    con = sqlite3.connect(path)
    con.executescript(wade_db.SCHEMA)
    n = 0
    for i in range(with_stone + without):
        n += 1
        con.execute("insert into wades(id, source, class, started, ended, end_reason, last_ripple) values (?, 'log', 'Serpent', ?, ?, 'slain', ?)",
                    (n, NOW - 5 * DAY + i, NOW - 5 * DAY + i + 100, (deep_with if i < with_stone else deep_without) + (i % 3)))
        if i < with_stone:
            con.execute("insert into echoes(wade, ripple, t, text, n, sec) values (?, 1, ?, '(MNEM): stones: the Lessers stone is cast: the next non-boss screen is tailored to Starter boons.', 1, 0)", (n, NOW))
    con.commit()
    con.close()
    return path


class Base(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="strategy_")
        self.out = os.path.join(self.dir, "out")
        os.makedirs(self.out)
        self.db = database(self.dir)
        self.posts = []

    def tearDown(self):
        shutil.rmtree(self.dir, ignore_errors=True)

    def poster(self, ok=True):
        def post(text):
            self.posts.append(text)
            return ok, "posted" if ok else "refused"
        return post

    def weekly(self, at=NOW):
        wade_death.state_set(self.out, weekly_at=at)

    def history(self):
        return wade_death.state_load(self.out).get("strategy_history", {})


class Candidates(Base):
    def test_the_class_gap_is_the_strongest_choice(self):
        a = stats(kinds=[kind()], killers=[killer()])
        c = ws.candidates(a, self.db, NOW)
        keys = {x["key"]: x for x in c}
        self.assertEqual(keys["class:Runewarden>Serpent"]["strength"], "strong")
        self.assertAlmostEqual(keys["class:Runewarden>Serpent"]["effect"], 9.0 / 23.0, places=3)
        self.assertEqual(ws.pick(c, {}, NOW)["key"], "class:Runewarden>Serpent")

    def test_overlapping_ranges_are_only_some(self):
        c = ws.candidates(stats(sure=False), self.db, NOW)
        self.assertEqual({x["key"]: x for x in c}["class:Runewarden>Serpent"]["strength"], "some")

    def test_no_class_candidate_when_the_gap_is_small_or_the_class_is_the_best(self):
        a = stats()
        a["classes"][0]["fair"] = 25.0
        self.assertEqual([x for x in ws.candidates(a, self.db, NOW) if x["kind"] == "class"], [])
        a = stats(cls_now="Runewarden")
        self.assertEqual([x for x in ws.candidates(a, self.db, NOW) if x["kind"] == "class"], [])

    def test_a_kind_without_a_verdict_is_no_candidate_and_z_decides_strong(self):
        c = ws.candidates(stats(kinds=[kind(verdict=None), kind("speed", "good", 0.8, 2.5)]), self.db, NOW)
        k = [x for x in c if x["kind"] == "boon-kind"]
        self.assertEqual([x["key"] for x in k], ["kind:speed:good"])
        self.assertEqual(k[0]["strength"], "some")

    def test_the_boon_rules_follow_the_advice_rules(self):
        boons = [{"boon": "Statuesque", "verdict": "bad", "rr": 1.19, "offered": 117, "taken": 49, "wades": 49},
                 {"boon": "Rare", "verdict": "bad", "rr": 1.3, "offered": 100, "taken": 5, "wades": 5},          # rarely taken: nothing to change
                 {"boon": "New", "verdict": "bad", "rr": 1.3, "offered": 10, "taken": 5, "wades": 5},            # too few offers
                 {"boon": "Acrobat", "verdict": "good", "rr": 0.85, "offered": 127, "taken": 65, "wades": 65},    # taken often already
                 {"boon": "Hidden", "verdict": "good", "rr": 0.8, "offered": 50, "taken": 5, "wades": 5}]
        keys = [x["key"] for x in ws.candidates(stats(boons=boons), self.db, NOW) if x["kind"] == "boon"]
        self.assertEqual(sorted(keys), ["boon:Hidden:take", "boon:Statuesque:drop"])

    def test_killers_need_two_deaths_and_three_make_them_strong(self):
        c = ws.candidates(stats(killers=[killer(n=3), killer("an imp", 2), killer("a rat", 1)]), self.db, NOW)
        k = {x["key"]: x for x in c if x["kind"] == "killer"}
        self.assertEqual(sorted(k), ["killer:a lesser fire elemental", "killer:an imp"])
        self.assertEqual((k["killer:a lesser fire elemental"]["strength"], k["killer:an imp"]["strength"]), ("strong", "some"))

    def test_stones_are_insufficient_until_ten_wades_each_side_and_are_never_picked(self):
        c = ws.candidates(stats(), self.db, NOW)
        s = next(x for x in c if x["kind"] == "stones")
        self.assertEqual(s["strength"], "insufficient")
        self.assertIsNone(ws.pick([s], {}, NOW))
        db = database(self.dir, with_stone=9, without=30)
        self.assertEqual(next(x for x in ws.candidates(stats(), db, NOW) if x["kind"] == "stones")["strength"], "insufficient")

    def test_stones_with_enough_wades_are_compared_by_depth(self):
        db = database(self.dir, with_stone=12, without=14, deep_with=45, deep_without=30)
        s = next(x for x in ws.candidates(stats(), db, NOW) if x["kind"] == "stones")
        self.assertEqual(s["strength"], "strong")
        self.assertEqual(s["head"], "Keep the wade stones on")
        self.assertGreater(s["effect"], 0.4)
        db = database(self.dir, with_stone=12, without=14, deep_with=30, deep_without=45)
        s = next(x for x in ws.candidates(stats(), db, NOW) if x["kind"] == "stones")
        self.assertEqual(s["head"], "Turn the wade stones off")

    def test_a_missing_database_is_insufficient_not_a_crash_and_is_logged(self):
        s = next(x for x in ws.candidates(stats(), os.path.join(self.dir, "none.db"), NOW, self.out) if x["kind"] == "stones")
        self.assertEqual(s["strength"], "insufficient")
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("strategy: the stones comparison could not read", f.read())


class Pick(Base):
    def test_acted_and_declined_choices_are_passed_over(self):
        a = stats(kinds=[kind()], killers=[killer()])
        c = ws.candidates(a, self.db, NOW)
        h = {"class:Runewarden>Serpent": {"status": "acted", "at": NOW}}
        self.assertEqual(ws.pick(c, h, NOW)["key"], "kind:immunity to an affliction:bad")
        h["kind:immunity to an affliction:bad"] = {"status": "declined", "at": NOW}
        self.assertEqual(ws.pick(c, h, NOW)["kind"], "killer")

    def test_an_advised_choice_waits_28_days_then_comes_again(self):
        c = ws.candidates(stats(kinds=[kind()]), self.db, NOW)
        h = {"class:Runewarden>Serpent": {"status": "advised", "at": NOW - 27 * DAY}}
        self.assertEqual(ws.pick(c, h, NOW)["kind"], "boon-kind")
        h = {"class:Runewarden>Serpent": {"status": "advised", "at": NOW - 29 * DAY}}
        self.assertEqual(ws.pick(c, h, NOW)["kind"], "class")

    def test_strength_decides_before_effect(self):
        big_some = kind("speed", "good", 0.5, 2.0)                 # a 50% effect but only some
        c = ws.candidates(stats(kinds=[big_some], killers=[killer()]), self.db, NOW)
        c = [x for x in c if x["kind"] != "class"]
        self.assertEqual(ws.pick(c, {}, NOW)["kind"], "killer", "a strong killer with a 10% share beats a 50% effect that is only some")

    def test_nothing_to_pick_says_so(self):
        c = ws.candidates(stats(cls_now="Runewarden"), self.db, NOW)
        self.assertIsNone(ws.pick(c, {}, NOW))
        text = ws.render(NOW, "2026-12-14", None, c)
        self.assertIn("Nothing to decide", text)


class WeeklyRun(Base):
    def test_one_run_for_each_weekly_page_and_one_post(self):
        self.weekly(NOW)
        a = stats(kinds=[kind()])
        r = ws.run(self.out, self.db, a, NOW, poster=self.poster())
        self.assertTrue(r["ran"])
        self.assertTrue(r["posted"])
        self.assertEqual(r["key"], "class:Runewarden>Serpent")
        self.assertEqual(len(self.posts), 1)
        self.assertIn("Evidence:", self.posts[0])
        self.assertIn("class:Runewarden>Serpent", self.posts[0])
        self.assertIn("advice only", self.posts[0])
        self.assertIsNone(__import__("re").search(r"(?i)\b(fail|failed|decision)\b", self.posts[0]), "the mailbox refuses those words")
        self.assertEqual(self.history()["class:Runewarden>Serpent"]["status"], "advised")
        with open(r["page"], encoding="utf-8") as f:
            page = f.read()
        self.assertIn("# Decision of the week 2026-12-14", page)
        self.assertIn("What would change it", page)
        self.assertIn("Cost of waiting", page)
        self.assertTrue(r["page"].endswith(os.path.join("weekly", "2026-12-14_strategy.md")))
        # the same weekly page: no second run
        self.assertFalse(ws.run(self.out, self.db, a, NOW + 900, poster=self.poster())["ran"])
        self.assertEqual(len(self.posts), 1)
        # the next weekly page: a new run, and the advised choice is passed over
        self.weekly(NOW + 7 * DAY)
        r2 = ws.run(self.out, self.db, a, NOW + 7 * DAY, poster=self.poster())
        self.assertTrue(r2["ran"])
        self.assertEqual(r2["key"], "kind:immunity to an affliction:bad")
        self.assertEqual(len(self.posts), 2)

    def test_no_weekly_page_no_run(self):
        self.assertFalse(ws.run(self.out, self.db, stats(), NOW, poster=self.poster())["ran"])
        self.assertEqual(self.posts, [])

    def test_the_state_is_written_before_the_post(self):
        self.weekly(NOW)

        def boom(text):
            raise RuntimeError("the mailbox call dies")
        with self.assertRaises(RuntimeError):
            ws.run(self.out, self.db, stats(), NOW, poster=boom)
        st = wade_death.state_load(self.out)
        self.assertEqual(st["strategy_for"], NOW, "the week is marked before the post")
        self.assertEqual(st["strategy_history"]["class:Runewarden>Serpent"]["status"], "advised")
        self.assertFalse(ws.run(self.out, self.db, stats(), NOW + 900, poster=self.poster())["ran"], "no second post for that weekly page")
        self.assertEqual(self.posts, [])

    def test_a_refused_post_is_retried_at_the_next_weekly_page_only(self):
        self.weekly(NOW)
        r = ws.run(self.out, self.db, stats(), NOW, poster=self.poster(ok=False))
        self.assertFalse(r["posted"])
        self.assertEqual(wade_death.state_load(self.out)["strategy_last"]["posted"], False)
        self.assertFalse(ws.run(self.out, self.db, stats(), NOW + 900, poster=self.poster())["ran"])
        self.weekly(NOW + 7 * DAY)
        r2 = ws.run(self.out, self.db, stats(), NOW + 7 * DAY, poster=self.poster())
        self.assertEqual((r2["key"], r2["posted"]), ("class:Runewarden>Serpent", True))

    def test_a_refused_post_is_not_recorded_as_advised(self):
        self.weekly(NOW)
        r = ws.run(self.out, self.db, stats(), NOW, poster=self.poster(ok=False))
        self.assertFalse(r["posted"])
        self.assertEqual(self.history(), {})
        self.assertTrue(os.path.exists(r["page"]), "the page is written anyway")

    def test_a_dry_run_posts_nothing_and_changes_no_history(self):
        r = ws.run(self.out, self.db, stats(), NOW, poster=None, force=True)
        self.assertTrue(r["ran"])
        self.assertEqual(self.posts, [])
        self.assertEqual(self.history(), {})

    def test_the_analyst_never_changes_anything_but_its_own_files(self):
        self.weekly(NOW)
        before = sorted(os.listdir(self.out))
        ws.run(self.out, self.db, stats(), NOW, poster=self.poster())
        self.assertEqual(sorted(set(os.listdir(self.out)) - set(before)), ["auto.log", "weekly"])

    def test_after_import_never_raises(self):
        self.weekly(NOW)
        self.assertIsNone(ws.after_import(self.out, self.db, {"broken": True}, NOW))
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("strategy: the strategy step broke", f.read())


class TheMaintainersWord(Base):
    def test_acted_declined_and_reopen(self):
        row = ws.set_status(self.out, "class:Runewarden>Serpent", "acted", "switched the main class in the tower")
        self.assertEqual(row["status"], "acted")
        self.assertEqual(self.history()["class:Runewarden>Serpent"]["note"], "switched the main class in the tower")
        ws.set_status(self.out, "class:Runewarden>Serpent", "reopen")
        self.assertEqual(self.history(), {})
        with self.assertRaises(ValueError):
            ws.set_status(self.out, "x", "declined", "  ")
        with self.assertRaises(ValueError):
            ws.set_status(self.out, "x", "maybe", "note")

    def test_the_command_of_wade_report(self):
        self.assertEqual(wade_report.main(["strategy", "declined", "kind:speed:good", "not", "now", "--out", self.out]), 0)
        self.assertEqual(self.history()["kind:speed:good"]["status"], "declined")
        with self.assertRaises(SystemExit):
            wade_report.main(["strategy", "declined", "kind:speed:good", "--out", self.out])        # no note


if __name__ == "__main__":
    unittest.main()
