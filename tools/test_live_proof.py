"""The live proof collector (tools/live_proof.py).

Run: python -B tools/test_live_proof.py

The line shapes are the real ones of `<profile>/decisions/2026-12-14_115251_Serpent.log` (the header, `# reloaded, version X`, `E (MNEM): ...`)
and of the death texts (`# ripple 40, slain by ..., Serpent, v4.7.675`, then `HH:MM:SS.mmm text`). The mailbox is mocked; the git tag time is a function.
"""
import contextlib
import gzip
import io
import json
import re
import os
import shutil
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["LEVI_WADE_SHARED"] = os.path.join(tempfile.gettempdir(), "no-shared-records-lv")     # wade_raw.shared_folder: never the real one
import live_proof as lp
import wade_death

T0 = time.mktime((2026, 12, 14, 10, 0, 0, 0, 0, -1))
BOON = "(MNEM): [explore] boon screen up -- ripple swept. Pick a boon and wade; basher stays on (mnem explore on to resume, off to stop)."
RECOMMEND = "(MNEM): RECOMMEND Toxicologist -- fits serpent: Same venom bite round (ahead of Flayer by 30)."
SWEPT = "(MNEM): [explore] swept (nowhere left to patrol) -- the basher stays on and fights what comes; patrolling again in 30 s (4 left)."
LEFT = "(MNEM): [explore] off (left Mnemosyne)."
BAD = "(MNEM): [explore] off (nowhere left to patrol)."
OPEN = "## Open\n\n| # | Check | Where | Release | Filed |\n|---|---|---|---|---|\n%s\n## Done\n\n| # | Check |\n|---|---|\n"


def clock(sec):
    t = time.localtime(T0 + sec)
    return "%02d:%02d:%02d.%03d" % (t.tm_hour, t.tm_min, t.tm_sec, 0)


def header(version):
    return "# LEVI decision log | version %s | started %s | class Serpent\n# rows: D record, R repeat run, E echo, e echo repeat run, # note.\n" % (
        version, time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(T0)))


class Fixture(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="liveproof_")
        self.profile = os.path.join(self.dir, "profile")
        self.out = os.path.join(self.dir, "out")
        os.makedirs(os.path.join(self.profile, "decisions"))
        os.makedirs(os.path.join(self.profile, "wades", "deaths"))
        os.makedirs(self.out)
        self.posts = []
        self.tag = {"4.7.664": T0 - 1000, "4.7.665": T0 + 100}
        self.write_spec()
        self.write_checks([101, 102, 103])

    def tearDown(self):
        shutil.rmtree(self.dir, ignore_errors=True)

    def write_spec(self, rows=None):
        rows = rows if rows is not None else [
            {"id": 101, "release": "4.7.664", "all": ["\\[explore\\] boon screen up -- ripple swept", "\\(MNEM\\): RECOMMEND "],
             "none": ["\\[explore\\] off \\(nowhere left to patrol\\)"]},
            {"id": 102, "release": "4.7.665", "all": ["\\[explore\\] boon screen up -- ripple swept", "\\[explore\\] swept \\(nowhere left to patrol\\) -- the basher stays on",
                                                     "\\[explore\\] off \\(left Mnemosyne\\)"], "human": "the armour swap after leaving"},
            {"id": 103, "release": "4.7.665", "all": ["alpha"], "any": ["beta", "gamma"]}]
        self.spec = os.path.join(self.dir, "proof.json")
        with open(self.spec, "w", encoding="utf-8") as f:
            json.dump({"rows": rows, "manual": [{"id": 1, "why": "x"}]}, f)

    def write_checks(self, ids):
        self.checks = os.path.join(self.dir, "live-checks.md")
        with open(self.checks, "w", encoding="utf-8") as f:
            f.write(OPEN % "".join("| %d | a check | line | v4.7.66%d (x) | PM |\n" % (i, 4 if i == 101 else 5) for i in ids))

    def log(self, name, version, rows, notes=()):
        """rows: (seconds after T0, "E"|"D", text); notes: (seconds, text) written as `# ...` rows."""
        lines = [(s, "E" if k == "E" else k, t) for s, k, t in rows] + [(s, "#", t) for s, t in notes]
        path = os.path.join(self.profile, "decisions", name)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(header(version))
            for s, k, t in sorted(lines, key=lambda x: x[0]):
                f.write("%s %s %s\n" % (clock(s), k, t))
        return path

    def poster(self, ok=True):
        def post(text):
            self.posts.append(text)
            return ok, "posted" if ok else "refused"
        return post

    def run_once(self, now=None, ok=True, poster="default", **kw):
        return lp.run(self.profile, self.out, now or T0 + 5000, poster=self.poster(ok) if poster == "default" else poster,
                      tag_time=lambda r: self.tag.get(r), spec_path=self.spec, checks_path=self.checks, **kw)

    def state(self):
        return wade_death.state_load(self.out)[lp.KEY]["rows"]

    def page(self):
        with open(os.path.join(self.out, lp.PAGE), encoding="utf-8") as f:
            return f.read()


class Verdicts(Fixture):
    def test_proven_posts_one_result_with_the_evidence(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        r = self.run_once()
        self.assertEqual(r["proven"], [101])
        self.assertEqual(self.state()["101"]["status"], "PROVEN")
        self.assertEqual(len(self.posts), 1)
        self.assertIn("row 101 PROVEN", self.posts[0])
        self.assertIn("Evidence:", self.posts[0])
        self.assertIn("2026-12-14_100000_Serpent.log:3", self.posts[0])
        self.assertIsNone(__import__("re").search(r"(?i)\bfail", self.posts[0]), "the mailbox refuses 'fail'")
        self.assertIn("boon screen up -- ripple swept", self.page())
        self.assertIn("rule: header v4.7.670 >= 4.7.664", self.page())

    def test_partial_is_reported_once_and_lists_what_is_missing(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", SWEPT)])
        r = self.run_once()
        self.assertEqual(r["partial"], [101, 102], "row 101 has its boon-screen line and no RECOMMEND")
        self.assertEqual(self.state()["102"]["status"], "PARTIAL")
        self.assertEqual(self.posts, [], "a partial match is not posted")
        self.assertIn("Missing in this log: `\\[explore\\] off \\(left Mnemosyne\\)`", self.page())
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertEqual(f.read().count("row 102 PARTIAL"), 1)
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", SWEPT)], notes=[(30, "touched")])
        self.assertEqual(self.run_once()["partial"], [], "the same partial is not reported again")
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", SWEPT), (30, "E", LEFT)])
        r = self.run_once()
        self.assertEqual(r["proven"], [102])
        self.assertEqual(self.state()["102"]["status"], "LINES-SEEN", "row 102 has a human part: lines seen, never PROVEN")
        self.assertIn("LINES-SEEN", self.posts[0])
        self.assertIn("the armour swap after leaving", self.posts[0])

    def test_a_none_pattern_blocks_the_proof(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND), (30, "E", BAD)])
        r = self.run_once()
        self.assertEqual(r["proven"], [])
        self.assertEqual(r["blocked"], [101])
        self.assertEqual(self.posts, [])
        self.assertNotIn(101, [int(k) for k, v in self.state().items() if v["status"] == "PROVEN"])

    def test_any_needs_one_match(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", "(MNEM): alpha seen")])
        self.assertEqual(self.run_once()["proven"], [])
        self.assertEqual(self.state()["103"]["status"], "PARTIAL")
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", "(MNEM): alpha seen"), (20, "E", "(MNEM): gamma seen")])
        self.assertEqual(self.run_once()["proven"], [103])

    def test_the_scope_is_one_log(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON)])
        self.log("2026-12-14_110000_Serpent.log", "4.7.670", [(20, "E", RECOMMEND)])
        r = self.run_once()
        self.assertEqual(r["proven"], [])
        self.assertEqual(self.state()["101"]["status"], "PARTIAL")
        self.assertIn("seen elsewhere (another log, so NOT proof)", self.page())

    def test_a_row_that_left_the_open_table_is_skipped(self):
        self.write_checks([102, 103])
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        self.assertEqual(self.run_once()["proven"], [])
        self.assertNotIn("101", self.state())

    def test_death_texts_count_by_their_own_version(self):
        path = os.path.join(self.profile, "wades", "deaths", "2026-12-14_100500.txt")
        with open(path, "w", encoding="utf-8") as f:
            f.write("# ripple 40, slain by a manifested nightmare, Serpent, v4.7.675\n10:04:21.098 %s\n10:04:22.098 %s\n" % (BOON, RECOMMEND))
        self.assertEqual(self.run_once()["proven"], [101])
        self.assertIn("death header v4.7.675", self.page())
        with open(path, "w", encoding="utf-8") as f:
            f.write("# ripple 40, slain by a manifested nightmare, Serpent, v4.7.660\n10:04:21.098 %s\n10:04:22.098 %s\n" % (BOON, RECOMMEND))
        out2 = tempfile.mkdtemp(prefix="liveproof2_")
        try:
            r = lp.run(self.profile, out2, T0 + 5000, poster=None, tag_time=lambda r: None, spec_path=self.spec, checks_path=self.checks)
            self.assertEqual(r["proven"], [], "a death of a client before the release proves nothing")
        finally:
            shutil.rmtree(out2, ignore_errors=True)


    def test_the_json_row_of_a_death_is_evidence_and_a_quote_is_not(self):
        """Row 15: the row that the client writes is full of quotes, and is_talk took it for somebody's words."""
        self.write_spec([{"id": 101, "release": "4.7.664", "all": ["^#json \\{.*\"killer\":"], "human": "the report lists it", "sources": ["death"]},
                         {"id": 102, "release": "4.7.664", "all": ["quokka"], "sources": ["death"]}])
        self.write_checks([101, 102])
        with open(os.path.join(self.profile, "wades", "deaths", "out_2026-12-14_100500.txt"), "w", encoding="utf-8") as f:
            f.write("# outside the tower, slain by Akri, Magi, v4.7.675\n"
                    '#json {"area":"Aetherwood","class":"Magi","killer":"Akri","maxhp":8915,"t":1796641000,"version":"4.7.675"}\n'
                    '10:04:21.098 Akri says, "quokka #json {."\n')
        self.run_once()
        self.assertEqual(self.state()["101"]["status"], "LINES-SEEN")
        self.assertNotIn("102", self.state(), "somebody's words stay no evidence")


class AfterTheRelease(Fixture):
    def test_a_line_before_the_reload_line_is_ignored(self):
        # the log started on v4.7.600; the client was reimported to v4.7.665 at +100 s; the two lines at +10 and +20 are the old client's
        self.log("2026-12-14_100000_Serpent.log", "4.7.600", [(10, "E", BOON), (20, "E", RECOMMEND), (200, "E", BOON), (210, "E", RECOMMEND)],
                 notes=[(100, "reloaded, version 4.7.665")])
        r = self.run_once()
        self.assertEqual(r["proven"], [101])
        ev = self.state()["101"]
        self.assertEqual([e["n"] for e in ev["lines"]], [6, 7], "the lines after the reload only (rows 6 and 7 of the file)")
        self.assertIn("reload line v4.7.665", ev["rule"])

    def test_only_lines_before_the_reload_prove_nothing(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.600", [(10, "E", BOON), (20, "E", RECOMMEND)], notes=[(100, "reloaded, version 4.7.665")])
        self.assertEqual(self.run_once()["proven"], [])
        self.assertEqual(self.posts, [])

    def test_the_installed_echo_is_a_loaded_version_line_too(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.600", [(10, "E", BOON), (20, "E", RECOMMEND), (100, "E", "(LEVI): System package v4.7.664 has been successfully installed."),
                                                              (200, "E", BOON), (210, "E", RECOMMEND)])
        self.assertEqual(self.run_once()["proven"], [101])
        self.assertIn("reload line v4.7.664", self.state()["101"]["rule"])

    def test_no_version_line_falls_back_to_the_tag_time(self):
        # v4.7.664 was tagged at T0 - 1000, so the whole log is after it; v4.7.665 at T0 + 100: only lines after +100 count
        self.write_checks([101, 102])
        self.log("2026-12-14_100000_Serpent.log", "4.7.600", [(10, "E", BOON), (20, "E", SWEPT), (30, "E", LEFT), (200, "E", RECOMMEND), (210, "E", "x")])
        r = self.run_once()
        self.assertEqual(r["proven"], [101])
        self.assertIn("tag time of v4.7.664", self.state()["101"]["rule"])
        self.assertNotIn("102", self.state(), "every line of row 102 is before the tag time of v4.7.665")

    def test_no_tag_and_no_version_line_counts_nothing(self):
        self.tag = {}
        self.log("2026-12-14_100000_Serpent.log", "4.7.600", [(10, "E", BOON), (20, "E", RECOMMEND)])
        self.assertEqual(self.run_once()["proven"], [])


class OnceOnly(Fixture):
    def test_each_row_is_posted_once_and_never_downgraded(self):
        path = self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        self.run_once()
        self.run_once(force=True)
        self.assertEqual(len(self.posts), 1)
        os.remove(path)                                   # the log scrolls away: the row stays proven
        self.run_once(now=T0 + 9000)
        self.assertEqual(len(self.posts), 1)
        self.assertEqual(self.state()["101"]["status"], "PROVEN")
        self.assertEqual(self.state()["101"]["posted"]["ok"], True)

    def test_a_refused_post_is_tried_again_three_times(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        for i in range(5):
            self.run_once(ok=False, now=T0 + 5000 + i)
        self.assertEqual(len(self.posts), lp.POST_TRIES)
        self.assertEqual(self.state()["101"]["posted"]["ok"], False)
        self.run_once(ok=True, now=T0 + 6000)
        self.assertEqual(len(self.posts), lp.POST_TRIES, "after three tries it is left alone")

    def test_a_refused_post_then_a_good_one(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        self.run_once(ok=False)
        r = self.run_once(ok=True, now=T0 + 6000)
        self.assertEqual(r["posted"], [101])
        self.assertEqual(self.state()["101"]["posted"]["ok"], True)

    def test_a_dry_run_posts_nothing(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        r = self.run_once(poster=None)
        self.assertEqual(r["proven"], [101])
        self.assertEqual(self.posts, [])
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("would post (dry run, nothing sent)", f.read())

    def test_an_unchanged_profile_is_not_scanned_again(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON)])
        self.assertTrue(self.run_once()["scanned"])
        self.assertFalse(self.run_once()["scanned"])
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        r = self.run_once()
        self.assertTrue(r["scanned"])
        self.assertEqual(r["proven"], [101])

    def test_at_most_a_few_posts_a_run_and_the_rest_the_next_time(self):
        self.write_spec([{"id": 200 + i, "release": "4.7.665", "all": ["word%d" % i]} for i in range(5)])
        self.write_checks([200 + i for i in range(5)])
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10 + i, "E", "(MNEM): word%d here" % i) for i in range(5)])
        self.assertEqual(len(self.run_once()["posted"]), lp.POSTS_PER_RUN)
        self.assertEqual(len(self.run_once(now=T0 + 6000)["posted"]), 5 - lp.POSTS_PER_RUN)
        self.assertEqual(len(self.posts), 5)
        self.assertEqual(self.run_once(now=T0 + 7000)["posted"], [])

    def test_a_row_gone_from_the_json_is_skipped_not_a_crash(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        self.run_once()
        import wade_death as wd
        st = wd.state_load(self.out)
        st[lp.KEY]["rows"]["999"] = {"status": "PROVEN", "file": "x", "rule": "r", "lines": [], "posted": {"ok": False, "tries": 0}}
        wd.state_set(self.out, **st)
        self.write_checks([101, 102, 103, 999])
        r = self.run_once(now=T0 + 6000, force=True)
        self.assertEqual(r["posted"], [])
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("row 999 PROVEN is in the state but not in docs/live-checks-proof.json", f.read())

    def test_each_post_is_saved_before_the_next_one(self):
        self.write_spec([{"id": 200 + i, "release": "4.7.665", "all": ["word%d" % i]} for i in range(3)])
        self.write_checks([200, 201, 202])
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10 + i, "E", "(MNEM): word%d here" % i) for i in range(3)])
        calls = []

        def post(text):
            calls.append(text)
            if len(calls) == 2:
                raise RuntimeError("the second post blows up")
            return True, "ok"
        with self.assertRaises(RuntimeError):
            self.run_once(poster=post)
        rows = self.state()
        self.assertTrue(rows["200"]["posted"]["ok"], "the first post is on disk although the run died")
        calls.clear()
        self.run_once(now=T0 + 6000, poster=lambda t: (calls.append(t) or True, "ok"))
        self.assertEqual(len(calls), 2, "the first row is not posted again")

    def test_a_stored_wade_record_brings_its_rows_back_and_its_second_name_is_no_second_play(self):
        """tools/wade_report.py packs a closed record into <out>/raw/<name>.log.gz before the proof runs, so this is the form that the tool meets."""
        with open(self.spec, encoding="utf-8") as f:
            spec = json.load(f)
        spec["manual"] += [{"id": 301, "why": "x"}, {"id": 302, "why": "x"}]
        spec["needs"] = [{"id": 301, "when": "a wade as Monk", "need": "x"}, {"id": 302, "when": "a wade as Magi", "need": "x"}]
        with open(self.spec, "w", encoding="utf-8") as f:
            json.dump(spec, f)
        self.write_checks([101, 301, 302])
        text = "# LEVI wade record | version 4.7.670 | started 2026-12-14 10:00:00 | epoch %d | our class Monk | part 1 | wade started\n10:00:01.000 | x\n# stopped: left | 1 rows\n" % T0
        name = "2026-12-14_100000_Monk.log"
        os.makedirs(os.path.join(self.out, "raw"))
        stored, broken = os.path.join(self.out, "raw", name + ".gz"), os.path.join(self.out, "raw", "2026-12-14_110000_Monk.log.gz")
        plain_one = os.path.join(self.out, "raw", name)
        for path, data in ((plain_one, text.encode()), (broken, gzip.compress(text.encode() * 50)[:30])):
            with open(path, "wb") as f:
                f.write(data)
            os.utime(path, (T0, T0))
        self.run_once(now=T0 + 5000)                                                        # the client's own file first ...
        os.remove(plain_one)
        with open(stored, "wb") as f:
            f.write(gzip.compress(text.encode()))
        os.utime(stored, (T0, T0))
        self.run_once(now=T0 + 6000, force=True)                                            # ... then only the stored one
        self.assertIn("`%s`\n\n- a wade as Monk: 301\n" % name, self.page())
        self.assertNotIn("a wade as Magi: 302", self.page())
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            said = f.read()
        self.assertEqual(said.count("can answer: a wade as Monk: 301"), 1)
        self.assertIn("2026-12-14_110000_Monk.log.gz: the parked rows that it can answer are not known", said)

    def test_a_new_fight_puts_its_parked_rows_on_the_page_and_into_the_log_once(self):
        with open(self.spec, encoding="utf-8") as f:
            spec = json.load(f)
        spec["manual"] += [{"id": 301, "why": "x"}, {"id": 302, "why": "x"}]
        spec["needs"] = [{"id": 301, "when": "a fight as Monk", "need": "x"}, {"id": 302, "when": "a fight as Magi", "need": "x"}]
        with open(self.spec, "w", encoding="utf-8") as f:
            json.dump(spec, f)
        self.write_checks([101, 301, 302])
        os.makedirs(os.path.join(self.profile, "fightlogs"))
        path = os.path.join(self.profile, "fightlogs", "2026-12-14_100000_Xanthe.log")
        with open(path, "w", encoding="utf-8") as f:
            f.write("# LEVI fight log | version 4.7.670 | started 2026-12-14 10:00:00 | opponent Xanthe | our class Monk | our attack\n")
        os.utime(path, (T0, T0))
        self.run_once(now=T0 + 5000)
        self.assertIn("`2026-12-14_100000_Xanthe.log`\n\n- a fight as Monk: 301\n", self.page())
        self.run_once(now=T0 + 6000, force=True)
        self.assertIn("a fight as Monk: 301", self.page())
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertEqual(f.read().count("parked rows that 2026-12-14_100000_Xanthe.log can answer: a fight as Monk: 301"), 1)
        self.run_once(now=T0 + lp.PLAYED_FOR + 1, force=True)
        self.assertNotIn("Parked rows that a play", self.page())
        spec["needs"].append({"id": 301})                                             # a bad help list stops no scan
        with open(self.spec, "w", encoding="utf-8") as f:
            json.dump(spec, f)
        self.assertTrue(self.run_once(now=T0 + 7000)["scanned"])

    def test_retry_gives_a_refused_row_its_tries_back(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        for i in range(4):
            self.run_once(ok=False, now=T0 + 5000 + i)
        self.assertEqual(len(self.posts), lp.POST_TRIES)
        self.assertFalse(lp.retry(self.out, 999))
        self.assertTrue(lp.retry(self.out, 101))
        self.run_once(ok=True, now=T0 + 7000)
        self.assertEqual(len(self.posts), lp.POST_TRIES + 1)
        self.assertTrue(self.state()["101"]["posted"]["ok"])
        self.assertFalse(lp.retry(self.out, 101), "a posted row has nothing to retry")

    def test_the_tool_never_edits_the_checks_file(self):
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", BOON), (20, "E", RECOMMEND)])
        with open(self.checks, "rb") as f:
            before = f.read()
        self.run_once()
        with open(self.checks, "rb") as f:
            self.assertEqual(f.read(), before)

    def test_after_import_never_raises(self):
        with open(self.spec, "w", encoding="utf-8") as f:
            f.write("{not json")
        real = lp.SPEC
        lp.SPEC = self.spec
        try:
            self.assertIsNone(lp.after_import(self.profile, self.out, T0))
        finally:
            lp.SPEC = real
        with open(os.path.join(self.out, "auto.log"), encoding="utf-8") as f:
            self.assertIn("live_proof: the live proof step broke", f.read())


class StepsBase(Fixture):
    """A row that is an order of rows in one record. The lines are real: the fight of 2026-12-09 (Desitru), the wades of 2026-12-14."""
    def record(self, rows, version="4.7.682", stopped=True, name="2026-12-14_100000_Agathon.log"):
        """A fight log in the profile: (seconds after T0, kind, text)."""
        folder = os.path.join(self.profile, "fightlogs")
        os.makedirs(folder, exist_ok=True)
        at = lambda s: time.strftime("%H:%M:%S", time.localtime(T0 + s)) + ".%03d" % round((s % 1) * 1000)
        with open(os.path.join(folder, name), "w", encoding="utf-8", newline="\n") as f:
            f.write("# LEVI fight log | version %s | started %s | opponent Agathon | our class Runewarden | test | rounds raw\n"
                    % (version, time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(T0))))
            f.writelines("%s %s %s\n" % (at(s), k, t) for s, k, t in rows)

    def status(self, *steps, human="", release="4.7.664"):
        self.write_spec([{"id": 101, "release": release, "human": human, "steps": list(steps)}, {"id": 102, "release": "4.7.665", "all": ["never"]},
                         {"id": 103, "release": "4.7.665", "all": ["never"]}])
        self.run_once(force=True)
        return (self.state().get("101") or {}).get("status", "NOT SEEN")



class Steps(StepsBase):
    IMPALE = ({"re": "deep into the body of (?P<who>\\w+) impaling"}, {"re": "(?i)^pt {who}: impaled", "k": ">", "within": 2})

    def test_a_game_line_and_then_our_send_with_the_same_name(self):
        hit = "You draw your blade back and plunge it deep into the body of Dunn impaling him to the hilt."
        self.record([(1, "|", hit), (1.2, ">", "pt Eoka: impaled")])
        self.assertEqual(self.status(*self.IMPALE), "PARTIAL", "another name is no proof")
        self.record([(1, "|", hit), (4, ">", "pt Dunn: impaled")])
        self.assertEqual(self.status(*self.IMPALE), "PARTIAL", "too late")
        self.record([(1, ">", "pt Dunn: impaled"), (2, "|", hit)])
        self.assertEqual(self.status(*self.IMPALE), "PARTIAL", "the wrong order")
        self.record([(1, "|", hit), (1.2, "|", "pt Dunn: impaled")])
        self.assertEqual(self.status(*self.IMPALE), "PARTIAL", "the wrong kind")
        self.record([(1, "|", hit), (1.2, ">", "pt Dunn: impaled")])
        self.assertEqual(self.status(*self.IMPALE), "PROVEN")

    def test_a_send_that_the_game_put_in_a_queue_did_not_run(self):
        step = {"did": "overhand \\w+", "take": 3}
        self.record([(1, ">", "overhand eoka"), (1.1, "|", "You must regain balance first."), (1.101, "|", "overhand eoka was added to your balance queue."), (9, "|", "x")])
        self.assertEqual(self.status(step), "NOT SEEN")
        self.record([(1, ">", "overhand eoka"), (1.1, "|", "overhand eoka was added to your balance queue."),
                     (3, "|", "[System]: Running queued balance command: OVERHAND EOKA"), (3.001, "|", "Balance used: 2.7s.")])
        self.assertEqual(self.status(step, human="read the answer"), "LINES-SEEN")
        self.assertIn("Balance used: 2.7s.", self.page())
        self.assertNotIn("was added to your balance queue", self.page())

    def test_the_lines_taken_start_after_the_shortest_answer_we_know(self):
        self.record([(1, ">", "aurify eoka"), (1.005, "|", "Titonus takes a drink from a ruby vial."), (1.06, "|", "the answer of the game"), (9, "|", "much later")])
        self.assertEqual(self.status({"did": "aurify \\w+", "take": 5}, human="which line"), "LINES-SEEN")
        self.assertIn("the answer of the game", self.page())
        self.assertNotIn("ruby vial", self.page())
        self.assertNotIn("much later", self.page())

    def test_absent_needs_the_whole_time_and_a_row_that_came_breaks_it(self):
        steps = ({"re": "^You splash", "k": "|"}, {"absent": "^You continue to struggle", "within": 5})
        self.record([(1, "|", "You splash into boiling lava!"), (3, "|", "x")])
        self.assertEqual(self.status(*steps), "PARTIAL", "the record ends before the time is over")
        self.record([(1, "|", "You splash into boiling lava!"), (3, "|", "You continue to struggle in the boiling grasp of the lava"), (9, "|", "x")])
        self.assertEqual(self.status(*steps), "PARTIAL")
        self.record([(1, "|", "You splash into boiling lava!"), (9, "|", "x")])
        self.assertEqual(self.status(*steps), "PROVEN")

    def test_not_between_two_steps(self):
        steps = ({"re": "^one"}, {"re": "^two", "not": "^You must regain"})
        self.record([(1, "|", "one"), (2, "|", "You must regain balance first."), (3, "|", "two")])
        self.assertEqual(self.status(*steps), "PARTIAL")
        self.record([(1, "|", "one"), (2, "|", "You must regain balance first."), (3, "|", "one"), (4, "|", "two")])
        self.assertEqual(self.status(*steps), "PROVEN", "a later start can still be the proof")

    def test_a_onedrive_copy_of_a_fight_log_is_no_second_record(self):
        rows = [(1, "|", "one"), (9, "|", "x")]
        self.record(rows)
        self.record(rows, name="2026-12-14_100000_Agathon-HOME_PC.log")
        self.assertEqual([os.path.basename(p) for p, _ in lp.records(self.profile, None)], ["2026-12-14_100000_Agathon.log"])

    def test_the_decision_log_of_the_same_time_is_in_the_stream(self):
        steps = ({"re": "glance \\w+: LAVA", "k": "E"}, {"re": "^You splash into boiling lava", "within": 30})
        self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(10, "E", "(MNEM): [explore] glance w: LAVA -- entering and passing through by nw.")])
        self.record([(5, "|", "x"), (12, "|", "You splash into boiling lava!")])
        self.assertEqual(self.status(*steps), "PROVEN")
        self.assertIn("2026-12-14_100000_Serpent.log:3", self.page())

    def test_a_decision_row_that_is_written_later_is_read_again(self):
        steps = ({"re": "glance \\w+: LAVA", "k": "E"}, {"re": "^You splash into boiling lava", "within": 30})
        path = self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(9, "E", "(MNEM): x")])
        os.utime(path, (T0 + 9, T0 + 9))
        self.record([(5, "|", "x"), (12, "|", "You splash into boiling lava!"), (13, "|", "x")])
        self.assertEqual(self.status(*steps), "NOT SEEN")
        path = self.log("2026-12-14_100000_Serpent.log", "4.7.670", [(9, "E", "(MNEM): x"), (10, "E", "(MNEM): [explore] glance w: LAVA -- entering")])
        os.utime(path, (T0 + 11, T0 + 11))
        self.assertEqual(self.status(*steps), "PROVEN")

    def test_a_line_of_the_game_that_begins_like_the_command_is_no_command(self):
        self.record([(1, "|", "Virulence spreads through the room."), (2, ">", "queue add free virulence"), (9, "|", "x")])
        self.assertEqual(self.status({"did": "(virulence|queue)"}), "NOT SEEN")

    def test_a_refused_send_and_one_at_the_end_of_the_file_did_not_run(self):
        self.record([(1, ">", "aurify eoka"), (1.1, "|", "You must regain equilibrium first."), (9, "|", "x")])
        self.assertEqual(self.status({"did": "aurify"}), "NOT SEEN")
        self.record([(1, ">", "aurify eoka"), (2, "|", "x")])
        self.assertEqual(self.status({"did": "aurify"}), "NOT SEEN", "the game still has time to say that it waits")
        self.record([(1, ">", "aurify eoka"), (1.1, "|", "aurify eoka was added to your class balance queue."), (9, "|", "x")])
        self.assertEqual(self.status({"did": "aurify"}), "NOT SEEN", "a queue with a name of two words")
        self.record([(1, ">", "aurify eoka"), (9, "|", "x")])
        self.assertEqual(self.status({"did": "aurify"}), "PROVEN")

    def test_an_alias_that_ran_is_its_body_as_it_was_then(self):
        self.record([(1, ">", "setalias lvfree wipe dirk/dsl eoka curare gecko"), (2, "|", "[System]: Running queued free command: LVFREE"), (2.001, "|", "You slash into Eoka."),
                     (3, ">", "setalias lvfree stand"), (9, "|", "x")])
        self.assertEqual(self.status({"did": "wipe \\w+"}, {"did": "dsl \\w+ \\w+ \\w+", "within": 1}), "PROVEN")

    # Every word and name is invented. "quokka" may be in nothing that this tool writes.
    def written(self):
        out = self.page() + "".join(self.posts) + json.dumps(wade_death.state_load(self.out))
        with open(os.path.join(self.out, lp.CACHE), encoding="utf-8") as f:
            return out + f.read()

    def test_no_words_of_anybody_in_the_evidence(self):
        talk = ['(Party): Zorvek says, "the quokka waits"', "(Party): Zorvek shows the quokka.", 'Zorvek tells you, "the quokka waits"', '"The quokka!" Zorvek exclaims.',
                'You tell Zorvek, "quokka"', "Zorvek tells you in a low voice about a quokka", "Dame Zorvek says in a cold, quokka voice,",
                "[System]: Added TELL ZORVEK QUOKKA to your free queue.", "tell zorvek quokka was added to your balance queue."]
        rows = [(1, ">", "aurify eoka"), (1.06, "|", "the answer of the game")] + [(1.1 + i / 100, "|", t) for i, t in enumerate(talk)] + [(9, "|", "x")]
        self.record(rows)
        self.assertEqual(self.status({"did": "aurify \\w+", "take": 20}, human="read it"), "LINES-SEEN")
        self.assertIn("the answer of the game", self.page())
        self.assertNotIn("quokka", self.written().lower())
        self.assertEqual(self.status({"re": "(?i)quokka"}, human="x"), "LINES-SEEN", "the row before is still there")
        self.assertNotIn("quokka", self.written().lower().replace("(?i)quokka", ""), "a pattern cannot fetch such a line either")

    def test_a_list_of_old_tells_in_a_fight_log_is_not_taken(self):
        for cmd, run in (("tells", None), ("stand;msg read 5", None), ("house logs", None), ("queue add free rn", "RN"), ("more", None)):
            rows = [(1, ">", "aurify eoka"), (1.01, ">", cmd)] + ([(1.05, "|", "[System]: Running queued free command: " + run)] if run else [])
            rows += [(1.06, "|", "Titonus rakes you."), (1.061, "P", "100h"), (1.1, "|", "12/14 10:02  Zorvek  the quokka waits"), (1.11, "P", "100h"),
                     (1.2, "|", "the quokka, page two"), (1.21, "P", "100h"), (9, "|", "x"), (9.1, "P", "100h")]
            self.record(rows)
            self.status({"did": "aurify \\w+", "take": 20}, human="read it")
            self.assertNotIn("quokka", self.written().lower(), cmd)

    def test_a_party_call_gives_its_name_and_not_its_words(self):
        steps = ({"did": "battlefury perceive (?P<old>\\w+)"}, {"re": "^\\(Party\\): \\w+ says, \"target (?P<new>\\w+)", "talk": True, "within": 10},
                 {"did": "battlefury perceive {new}", "within": 5})
        self.record([(1, ">", "battlefury perceive eoka"), (2, "|", '(Party): Quokka says, "target dunn my quokkas"'), (4, ">", "battlefury perceive dunn"), (9, "|", "x")])
        self.assertEqual(self.status(*steps, human="x"), "LINES-SEEN")
        self.assertIn("new = dunn", self.page())
        self.assertNotIn("quokka", self.written().lower())

    def test_a_refusal_of_the_logs_means_that_it_did_not_run(self):
        for cmd, line in (("leap ne", "There is no exit in that direction."), ("aurify eoka", "You detect nothing here by that name."),
                          ("aurify eoka", "You cannot see that being here."), ("aurify eoka", "Ahh, I am truly sorry, but I do not see anyone by that name here."),
                          ("stand", "You are not fallen or kneeling."), ("wield left lyre", "You are already wielding that."), ("wipe dirk", "There are no venoms on that item at present."),
                          ("aurify eoka", "You are too tangled up to do that."), ("aurify eoka", "Now now, don't be so hasty!"), ("aurify eoka", "Your mental abilities have no power over the dead.")):
            for raw in (True, False):
                ran = (1, ">", cmd) if raw else (1, "|", "[System]: Running queued free command: " + cmd.upper())
                self.record([ran, (1.05, "|", line), (9, "|", "x")])
                self.assertEqual(lp.ran_rows([(T0 + t, i, x, k) for i, (t, k, x) in enumerate([ran, (1.05, "|", line), (9, "|", "x")])]), [], (cmd, line, raw))
        chain = [(1, 0, "aurify eoka", ">"), (1.05, 1, "You are not fallen or kneeling.", "|"), (1.06, 2, "You are already wielding that.", "|"), (9, 3, "x", "|")]
        self.assertEqual([r[2] for r in lp.ran_rows(chain)], ["aurify eoka"], "the answer to another command of the chain")
        self.assertEqual(lp.ran_rows([(1, 0, "[System]: Running queued free command: AURIFY EOKA", "|")]), [], "no word of the game after it")

    def test_absent_is_no_proof_when_we_left_or_the_record_stops_talking(self):
        steps = ({"re": "^airborne"}, {"absent": "^fly", "within": 60})
        self.record([(1, "|", "airborne"), (70, "|", "x")])
        self.assertEqual(self.status(*steps), "PROVEN")
        for k, gone in (("#", "link down"), ("#", "left? (no SURVEY reply)"), ("|", "You have been slain by a manifested nightmare.")):
            self.tearDown(); self.setUp()
            self.record([(1, "|", "airborne"), (20, k, gone), (70, "|", "x")])
            self.assertEqual(self.status(*steps), "PARTIAL", gone)
        self.record([(1, "|", "airborne"), (400, "|", "x")])
        self.assertEqual(self.status(*steps), "PARTIAL", "nothing was written for minutes")

    def test_at_least_so_long_after(self):
        steps = ({"re": "^Added"}, {"re": "^Running", "after": 0.3})
        self.record([(1, "|", "Added"), (1.1, "|", "Running")])
        self.assertEqual(self.status(*steps), "PARTIAL")
        self.record([(1, "|", "Added"), (1.4, "|", "Running")])
        self.assertEqual(self.status(*steps), "PROVEN")

    def test_only_rows_after_the_release_was_loaded(self):
        rows = [(1, "|", "alpha"), (50, "#", "reloaded, version 4.7.682"), (60, "|", "beta")]
        self.record(rows, version="4.7.600")
        self.assertEqual(self.status({"re": "alpha"}, release="4.7.664"), "NOT SEEN")
        self.assertEqual(self.status({"re": "beta"}, release="4.7.664"), "PROVEN")

    def test_a_bad_row_says_what_is_wrong(self):
        for steps in ([{"re": "a", "did": "b"}], [{"absent": "a", "within": 2}], [{"re": "a"}, {"absent": "b"}], [{"re": "{who}"}], [{"re": "a", "wihtin": 2}], [{"did": "a", "k": ">"}]):
            with self.assertRaises(ValueError):
                self.write_spec([{"id": 101, "release": "4.7.664", "steps": steps}])
                lp.load_spec(self.spec)


class ConflictCopy(Fixture):
    def test_a_conflict_copy_of_a_decision_log_is_no_source(self):
        for name in ("2026-12-14_100000_Serpent.log", "2026-12-14_100000_Serpent-HOME_PC.log"):
            with open(os.path.join(self.profile, "decisions", name), "w", encoding="utf-8") as f:
                f.write(header("4.7.665"))
        self.assertEqual([os.path.basename(p) for p, k in lp.source_files(self.profile) if k == "decision"], ["2026-12-14_100000_Serpent.log"])


class BetterRecord(StepsBase):
    """LINES-SEEN waits for a person, so a newer record is judged; PROVEN stays."""
    STEP = {"did": "aurify \\w+", "take": 3}

    def second(self, rows, now, human="read it", start=3600):
        head = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(T0 + start))
        path = os.path.join(self.profile, "fightlogs", "2026-12-14_%s_Agathon.log" % time.strftime("%H%M%S", time.localtime(T0 + start)))
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write("# LEVI fight log | version 4.7.682 | started %s | opponent Agathon | our class Alchemist | test | rounds raw\n" % head)
            for s, k, t in rows:
                f.write("%s.%03d %s %s\n" % (time.strftime("%H:%M:%S", time.localtime(T0 + start + s)), round((s % 1) * 1000), k, t))
        return self.run_once(now=now, force=True)

    def test_more_lines_are_posted_at_once(self):
        self.record([(1, ">", "aurify eoka"), (1.1, "|", "the first answer"), (9, "|", "x")])
        self.assertEqual(self.status(self.STEP, human="read it"), "LINES-SEEN")
        self.assertEqual(len(self.posts), 1)
        r = self.second([(1, ">", "aurify dunn"), (1.1, "|", "the second answer"), (1.2, "|", "and more"), (9, "|", "x")], T0 + 6000)
        self.assertEqual((r["proven"], r["again"], len(self.posts)), ([], [101], 2))
        self.assertIn("the second answer", self.page())
        self.assertIn("a newer record (number 2", self.posts[1])

    def test_as_many_lines_are_on_the_page_at_once_and_posted_a_day_later(self):
        self.record([(1, ">", "aurify eoka"), (1.1, "|", "the first answer"), (9, "|", "x")])
        self.status(self.STEP, human="read it")
        rows = [(1, ">", "aurify dunn"), (1.1, "|", "the second answer"), (9, "|", "x")]
        self.second(rows, T0 + 6000)
        self.assertEqual(len(self.posts), 1)
        self.assertIn("the second answer", self.page())
        self.run_once(now=T0 + 7000)
        self.assertEqual(len(self.posts), 1)
        self.run_once(now=T0 + 5000 + lp.AGAIN_AFTER + 10)
        self.assertEqual(len(self.posts), 2)
        self.run_once(now=T0 + 5000 + 3 * lp.AGAIN_AFTER)
        self.assertEqual(len(self.posts), 2, "nothing new came")

    def test_fewer_lines_and_then_as_many_as_before_is_no_second_post(self):
        """3 lines posted, then a record with 1, then one with 2: more than the LAST record, not more than the post."""
        def rows(n):
            return [(1, ">", "aurify dunn")] + [(1.1 + i / 10, "|", "answer %d" % i) for i in range(n)] + [(9, "|", "x")]
        self.record(rows(3))
        self.status({"did": "aurify \\w+", "take": 8}, human="read it")
        shown = len(self.state()["101"]["lines"])
        self.assertEqual(len(self.posts), 1)
        self.second(rows(1), T0 + 6000)
        self.assertLess(len(self.state()["101"]["lines"]), shown)
        self.second(rows(2), T0 + 6100, start=7200)
        self.assertEqual((self.state()["101"]["top"], len(self.posts)), (shown, 1))
        self.assertLess(len(self.state()["101"]["lines"]), shown, "the page has the newest record")
        for i, (n, posts) in enumerate([(5, 2), (2, 2), (5, 2)]):          # a post of 5 lines is the new measure
            self.second(rows(n), T0 + 6200 + i, start=9000 + 600 * i)
            self.assertEqual(len(self.posts), posts, "record of %d lines" % n)

    def test_a_proof_is_not_judged_again(self):
        self.record([(1, ">", "aurify eoka"), (1.1, "|", "the first answer"), (9, "|", "x")])
        self.assertEqual(self.status(self.STEP), "PROVEN")
        r = self.second([(1, ">", "aurify dunn"), (1.1, "|", "the second answer"), (9, "|", "x")], T0 + 6000)
        self.assertEqual((r["proven"], r["again"], len(self.posts)), ([], [], 1))


class TheRealSpec(unittest.TestCase):
    def test_the_json_compiles_and_matches_the_table(self):
        spec = lp.load_spec()
        with open(lp.CHECKS, encoding="utf-8") as f:
            opened = lp.open_rows(f.read())
        watched = [r for r in spec["rows"] if r["id"] in opened]
        self.assertTrue(watched or not opened, "no open row has proof patterns")          # any open row: the PM moves rows to Done
        for r in watched:
            self.assertIn(opened[r["id"]], (None, r["release"]), "None: the table names no release yet (row 1)")
        missing, wrong = lp.unclassified(spec, opened)
        self.assertEqual(wrong, [], "a row's release in the JSON differs from docs/live-checks.md")
        self.assertTrue(all(r["all"] for r in spec["rows"]))
        self.assertEqual([r["id"] for r in spec["rows"] for x in r["steps"] if x["k"] == frozenset(["talk"])], [36], "only the party call may read a line of talk")
        self.assertEqual([r["id"] for r in spec["rows"] if r["steps"] and not r["human"]], [], "an order of rows is evidence for a person, never a proof alone")

    def test_row_109_needs_three_denizens(self):
        r = next(x for x in lp.load_spec()["rows"] if x["id"] == 109)
        rx = r["all"][0][1]
        self.assertIsNone(rx.search("[swarm] HIT AND RUN -- 2 denizens here (the count rule: 3 or more from wade 20)"))
        self.assertTrue(rx.search("[swarm] HIT AND RUN -- 3 denizens here (the count rule: 3 or more from wade 20)"))
        self.assertTrue(rx.search("[swarm] HIT AND RUN -- 12 denizens here (the count rule: 3 or more from wade 20)"))
        self.assertTrue(r["human"], "the outcome (step out, heal, back in) is for a person")

    def test_an_unclassified_row_is_found(self):
        spec = {"rows": [{"id": 1, "release": "4.7.1"}], "manual": [{"id": 2, "why": "x"}]}
        self.assertEqual(lp.unclassified(spec, {1: None, 2: None, 3: None}), ([3], []))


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


class Missing(unittest.TestCase):
    """`missing`: only a NEW open row without a proof entry fails; an inherited one is reported with its owner (debate A FINAL 2026-12-16)."""

    def setUp(self):
        import subprocess
        self.sp = subprocess
        self.dir = tempfile.mkdtemp(prefix="liveproof_missing_")
        self.addCleanup(remove_tree, self.dir)
        os.makedirs(os.path.join(self.dir, "docs"))
        self.git("init", "--quiet")
        for k, v in (("user.name", "t"), ("user.email", "t@example.invalid"), ("commit.gpgsign", "false"), ("core.autocrlf", "false")):
            self.git("config", k, v)

    def git(self, *args):
        p = self.sp.run(["git"] + list(args), cwd=self.dir, capture_output=True, text=True, stdin=self.sp.DEVNULL)
        self.assertEqual(p.returncode, 0, p.stderr)
        return p.stdout.strip()

    def write(self, ids, rows, manual, spec_text=None):
        with open(os.path.join(self.dir, "docs", "live-checks.md"), "w", encoding="utf-8", newline="\n") as f:
            f.write(OPEN % "".join("| %d | a check | line | v4.7.700 (x) | owner-%d |\n" % (i, i) for i in ids))
        with open(os.path.join(self.dir, "docs", "live-checks-proof.json"), "w", encoding="utf-8", newline="\n") as f:
            f.write(spec_text if spec_text is not None else json.dumps({
                "rows": [{"id": i, "release": "4.7.700", "all": ["x"]} for i in rows], "manual": [{"id": i, "why": "unreleased"} for i in manual]}))

    def commit(self):
        self.git("add", "docs")
        self.git("commit", "--quiet", "-m", "c")
        return self.git("rev-parse", "HEAD")

    def test_a_new_row_without_proof_is_refused(self):
        self.write([1, 2], [1], [2])
        base = self.commit()
        self.write([1, 2, 3], [1], [2])
        head = self.commit()
        lines, code = lp.missing_rows(base, head, self.dir)
        self.assertEqual(code, 1, lines)
        self.assertTrue(any(l.startswith("REFUSED: open row 3 ") for l in lines), lines)

    def test_the_same_row_with_a_manual_entry_passes(self):
        self.write([1, 2], [1], [2])
        base = self.commit()
        self.write([1, 2, 3], [1], [2, 3])
        head = self.commit()
        self.assertEqual(lp.missing_rows(base, head, self.dir)[1], 0)

    def test_an_inherited_gap_is_reported_with_its_owner_and_does_not_block(self):
        self.write([1, 4], [1], [])
        base = self.commit()
        self.write([1, 4, 5], [1], [5])
        head = self.commit()
        lines, code = lp.missing_rows(base, head, self.dir)
        self.assertEqual(code, 0, lines)
        self.assertIn("inherited (not blocking): row 4 has no proof entry or a differing release; owner: owner-4", lines)

    def test_the_working_tree_is_judged_when_no_head_is_named(self):
        self.write([1], [1], [])
        base = self.commit()
        self.write([1, 6], [1], [])
        self.assertEqual(lp.missing_rows(base, None, self.dir)[1], 1)

    def test_a_spec_that_does_not_load_is_refused(self):
        self.write([1], [1], [])
        base = self.commit()
        self.write([1], [1], [], spec_text='{"rows": [{"id": 1, "release": "x", "all": ["a"]}]}')
        head = self.commit()
        lines, code = lp.missing_rows(base, head, self.dir)
        self.assertEqual(code, 1)
        self.assertIn("does not load", lines[0])

    def test_no_base_counts_every_gap_as_new(self):
        self.write([1, 7], [1], [])
        head = self.commit()
        self.assertEqual(lp.missing_rows(None, head, self.dir)[1], 1)

    def test_the_real_tree_has_no_new_gap(self):
        lines, code = lp.missing_rows(lp.merge_base(), None)
        self.assertEqual(code, 0, lines)

    # --- the finish line (taom-lessons-review row 4)
    def test_the_count_line_counts_open_added_and_closed(self):
        self.write([1, 2, 3], [], [1, 2, 3])
        base = self.commit()
        self.write([2, 3, 4, 5], [], [2, 3, 4, 5])
        head = self.commit()
        self.assertEqual(lp.count_line(base, head, self.dir), "live checks: 4 open (cap %d), 0 parked for a class or a wade, 2 added since the merge base, 1 closed" % lp.OPEN_CAP)

    def test_a_parked_row_leaves_the_cap_but_not_the_line(self):
        n = lp.OPEN_CAP + 2
        spec = {"rows": [], "manual": [{"id": i, "why": "x"} for i in range(1, n + 1)], "needs": [{"id": 1, "when": "a wade", "need": "x"}, {"id": 2, "when": "a fight as Monk", "need": "x"}]}
        self.write(range(1, n + 1), [], [], spec_text=json.dumps(spec))
        head = self.commit()
        line = lp.count_line(head, head, self.dir)
        self.assertTrue(line.startswith("live checks: %d open (cap %d), 2 parked" % (lp.OPEN_CAP, lp.OPEN_CAP)), line)
        self.assertNotIn("OVER THE CAP", line)
        spec["needs"].append({"id": 1, "when": "a wade", "need": "twice"})          # a list that does not load parks nothing
        self.write(range(1, n + 1), [], [], spec_text=json.dumps(spec))
        head = self.commit()
        self.assertTrue(lp.count_line(head, head, self.dir).startswith("live checks: %d open (cap %d), 0 parked" % (n, lp.OPEN_CAP)))

    def test_above_the_cap_the_line_says_over_the_cap_and_below_it_does_not(self):
        self.write(range(1, lp.OPEN_CAP + 1), [], [])
        at_cap = self.commit()
        self.assertNotIn("OVER THE CAP", lp.count_line(at_cap, at_cap, self.dir))
        self.write(range(1, lp.OPEN_CAP + 2), [], [])
        over = self.commit()
        line = lp.count_line(at_cap, over, self.dir)
        self.assertIn("OVER THE CAP: no new feature or system starts (docs/achaea-register.md); exempt: death fixes, data-loss fixes, the maintainer's asks", line)

    def test_no_base_or_no_file_says_unknown_never_zero(self):
        self.write([1], [], [])
        head = self.commit()
        line = lp.count_line(None, head, self.dir)
        self.assertIn("UNKNOWN added", line.replace("1 open (cap %d), " % lp.OPEN_CAP, ""))
        self.assertIn("UNKNOWN closed", line)
        self.assertTrue(lp.count_line(None, "0" * 40, self.dir).startswith("live checks: UNKNOWN open"))

    def test_the_missing_command_prints_the_line_and_stays_exit_0_over_the_cap(self):
        out = self.sp.run([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(__file__)), "live_proof.py"), "missing",
                           "--base", "HEAD", "--head", "HEAD"], cwd=self.dir, capture_output=True, text=True, stdin=self.sp.DEVNULL, timeout=60) \
            if self._seeded() else None
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("live checks: %d open (cap %d)" % (lp.OPEN_CAP + 1, lp.OPEN_CAP), out.stdout)
        self.assertIn("OVER THE CAP", out.stdout)

    def _seeded(self):
        self.write(range(1, lp.OPEN_CAP + 2), [], list(range(1, lp.OPEN_CAP + 2)))
        self.commit()
        return True

    def test_the_cap_is_the_number_the_register_states(self):
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        with open(os.path.join(root, "docs", "achaea-register.md"), encoding="utf-8") as f:
            text = f.read()
        m = re.search(r"while more than (\d+) live-check rows are open", text)
        self.assertIsNotNone(m, "docs/achaea-register.md no longer states the cap in the words the test reads")
        self.assertEqual(int(m.group(1)), lp.OPEN_CAP)


class Needs(unittest.TestCase):
    """What would show an open row (2026-12-24): grouped by the situation, open rows only."""
    SPEC = {"rows": [], "needs": [{"id": 2, "when": "a hunt", "need": "II VIAL"}, {"id": 9, "when": "any wade", "need": "a Famine ripple"},
                                  {"id": 5, "when": "any wade", "need": "hold Star of Winter"}, {"id": 7, "when": "any wade", "need": "closed since"}]}
    BAD = ([1], None, [{"id": "1", "when": "a", "need": "b"}], [{"when": "a", "need": "b"}], [{"id": 1, "need": "x"}], [{"id": 1, "when": 5, "need": "x"}],
           [{"id": 1, "when": "a", "need": ""}], [{"id": 1, "when": "a", "need": "b"}] * 2, {"id": 1})

    def test_the_groups_hold_only_open_rows_and_the_largest_comes_first(self):
        out = lp.needs_lines(self.SPEC, {2: None, 5: None, 9: None, 11: None})
        self.assertEqual(out[0].strip(), "2  any wade: 5, 9")
        self.assertEqual(out[1].strip(), "1  a hunt: 2")
        self.assertEqual(out[2], "4 open rows, 3 of them here; no situation yet: 11")
        self.assertTrue(lp.needs_lines(self.SPEC, {2: None})[-1].endswith("no situation yet: none"))

    def test_when_prints_what_to_do_and_an_unknown_one_says_so(self):
        self.assertEqual(lp.needs_lines(self.SPEC, {2: None, 5: None}, "HUNT"), ["a hunt (1)", "  2: II VIAL"])
        self.assertIn("no situation holds", lp.needs_lines(self.SPEC, {2: None}, "sailing")[0])

    def test_a_bad_list_stops_the_command_and_nothing_else(self):
        rows = [{"id": 3, "release": "4.7.600", "all": ["x"]}]
        for bad in self.BAD:
            spec = lp.load_spec(text=json.dumps({"rows": rows, "manual": [], "needs": bad}))      # what scan, check and missing load
            self.assertEqual([r["id"] for r in spec["rows"]], [3])
            if bad is None:
                self.assertEqual(lp.checked_needs(spec), [])
                continue
            with self.assertRaises(ValueError, msg=repr(bad)):
                lp.needs_lines(spec, {1: None})

    def test_a_row_with_a_pattern_has_its_situation_too_and_is_parked_by_it(self):
        spec = lp.load_spec(text=json.dumps({"rows": [{"id": 3, "release": "4.7.600", "all": ["x"]}], "manual": [], "needs": [{"id": 3, "when": "a wade", "need": "b"}]}))
        self.assertEqual(lp.parked_rows(spec, {3: None}), {3: "a wade"})

    def test_check_names_the_rows_without_a_situation_and_a_bad_list_does_not_fail_it(self):
        def check(needs):
            with tempfile.TemporaryDirectory() as d:
                spec, md, out = os.path.join(d, "spec.json"), os.path.join(d, "live-checks.md"), io.StringIO()
                with open(spec, "w", encoding="utf-8") as f:
                    json.dump({"rows": [{"id": 1, "release": "4.7.600", "all": ["x"]}], "manual": [{"id": 2, "why": "y"}, {"id": 3, "why": "y"}], "needs": needs}, f)
                with open(md, "w", encoding="utf-8") as f:
                    f.write("## Open\n\n| # | Check | Where | Release | Filed by |\n|---|---|---|---|---|\n" + "".join("| %d | c | w | v4.7.600 | x |\n" % i for i in (1, 2, 3)))
                with mock.patch.object(lp.load_spec, "__defaults__", (spec, None)), mock.patch.object(lp, "CHECKS", md), contextlib.redirect_stdout(out):
                    return lp.main(["check"]), out.getvalue()
        code, text = check([{"id": 1, "when": "a wade", "need": "n"}, {"id": 2, "when": "by hand, alone", "need": "n"}])
        self.assertEqual(code, 0, text)
        self.assertIn("3 open rows, 1 of them parked; no situation in the list `needs`: [3]", text)
        self.assertNotIn("no class of the game", text)
        code, text = check([{"id": 1, "when": "a fight as Serpant", "need": "n"}, {"id": 2, "when": "a wade", "need": "n"}])
        self.assertEqual(code, 0, text)
        self.assertIn("3 open rows, 1 of them parked; no situation in the list `needs`: [3]; no class of the game, so not parked: a fight as Serpant", text)
        code, text = check([{"id": 1}])
        self.assertEqual(code, 0, text)
        self.assertIn("the parked ones cannot be told", text)

    # --- parked rows (PM Achaea, 2026-12-24)
    PARK = {"rows": [], "needs": [dict(n, need="x") for n in (
        {"id": 1, "when": "a wade"}, {"id": 2, "when": "a wade as Monk"}, {"id": 3, "when": "a fight as Monk"}, {"id": 4, "when": "a fight against Monk"},
        {"id": 5, "when": "a fight as a dragon"}, {"id": 6, "when": "any fight"}, {"id": 7, "when": "by hand, alone"}, {"id": 8, "when": "a look at the screen"},
        {"id": 9, "when": "a hunt outside the tower"}, {"id": 10, "when": "a fight as Monk"}, {"id": 11, "when": "a fight as Serpent"})]}

    def test_only_a_class_or_a_wade_parks_a_row(self):
        opened = dict.fromkeys(range(1, 11))                                         # 11 is not open, 10 is
        self.assertEqual(sorted(lp.parked_rows(self.PARK, opened)), [1, 2, 3, 4, 5, 10])
        lines = lp.parked_lines(self.PARK, opened)
        self.assertEqual(lines[0].strip(), "2  a fight as Monk: 3, 10")
        self.assertTrue(lines[-1].startswith("10 rows of the Open table: 4 count as open (cap %d), 6 are parked" % lp.OPEN_CAP), lines[-1])

    def test_a_play_brings_its_own_rows_back(self):
        opened = dict.fromkeys(range(1, 12))
        heads = {"# LEVI wade record | version 4.7.854 | started 2026-12-24 19:19:46 | epoch 1798161586.155 | our class Monk | part 1 | wade started | rounds alias": [1, 2],
                 "# LEVI wade record | version 4.7.854 | started 2026-12-24 19:19:46 | epoch 1798161586.155 | our class Blademaster | part 1 | wade started": [1],
                 "# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent Xanthe | our class Monk | our attack": [3, 4, 10],
                 "# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent Xanthe | our class Black Dragon | our attack": [4, 5],
                 "# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent Xanthe | our class Serpent | attacked by Monk | serpent attackfirst off | rounds raw": [4, 11],
                 "# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent Xanthe | our class Serpent | attacked by Depthswalker | rounds raw": [11],
                 "# LEVI fight log | version 4.7.450 | started 2026-10-27 11:27:17 | opponent Xanthe | our class Monk | attacked by Magi": [3, 10],
                 "# LEVI fight log | version 4.7.822 | started 2026-12-22 17:55:48 | opponent Xanthe | our class Serpent | attacked by ? | rounds raw": [4, 11],
                 "17:55:48.741 | a line of some other file": []}
        with tempfile.TemporaryDirectory() as d:
            for head, want in heads.items():
                p = os.path.join(d, "x.log")
                with open(p, "w", encoding="utf-8") as f:
                    f.write(head + "\n17:55:48.741 > stand\n")
                self.assertEqual(sorted(lp.came_back(self.PARK, opened, p)), want, head)
                with gzip.open(p + ".gz", "wt", encoding="utf-8") as f:                     # as the store keeps it (tools/wade_raw.py)
                    f.write(head + "\n17:55:48.741 > stand\n")
                self.assertEqual(sorted(lp.came_back(self.PARK, opened, p + ".gz")), want, head)

    def test_a_class_that_the_game_does_not_have_parks_nothing(self):
        for when in ("a fight as Serpant", "a wade as any", "a fight against Mage", "a fight as Red Dragon", "a wade as"):
            self.assertFalse(lp.parks(when), when)
        for when in ("a wade", "A wade as Monk", "a fight as Unnamable", "a fight against dragon", "a fight as a dragon"):
            self.assertTrue(lp.parks(when), when)
        odd = {n["when"] for n in lp.checked_needs(lp.load_spec()) if n["when"].lower().startswith(("a wade", "a fight")) and not lp.parks(n["when"])}
        self.assertEqual(odd, set())                                                        # the real list

    def test_the_importer_gets_lines_and_never_an_error(self):
        with tempfile.TemporaryDirectory() as d:
            p, bad = os.path.join(d, "x.log"), os.path.join(d, "spec.json")
            with open(p, "w", encoding="utf-8") as f:
                f.write("# LEVI wade record | our class Nobody\n")
            good, md = os.path.join(d, "good.json"), os.path.join(d, "live-checks.md")
            with open(good, "w", encoding="utf-8") as f:
                json.dump({"rows": [], "manual": [{"id": 1, "why": "y"}], "needs": [{"id": 1, "when": "a wade", "need": "n"}]}, f)
            with open(md, "w", encoding="utf-8") as f:
                f.write("## Open\n\n| # | Check | Where | Release | Filed by |\n|---|---|---|---|---|\n| 1 | c | w | v4.7.600 | x |\n")
            with mock.patch.object(lp.load_spec, "__defaults__", (good, None)), mock.patch.object(lp, "CHECKS", md):
                self.assertEqual(lp.came_back_lines([p])[1:], ["   1  a wade: 1"])
            self.assertEqual(lp.came_back_lines([]), [])
            with open(p + ".gz", "wb") as f:                                                 # a stored record that was cut off
                f.write(gzip.compress(b"# LEVI wade record | our class Nobody\n" * 50)[:30])
            self.assertIn("could not be read", lp.came_back_lines([p + ".gz"])[0])
            with open(bad, "w", encoding="utf-8") as f:
                f.write('{"rows": [], "manual": [], "needs": [{"id": 1}]}')
            with mock.patch.object(lp.load_spec, "__defaults__", (bad, None)):
                self.assertIn("could not be read", lp.came_back_lines([p])[0])

    def test_the_real_list_is_sound_and_the_command_prints_it(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(lp.main(["needs"]), 0)
        self.assertRegex(out.getvalue(), r"\d+ open rows, \d+ of them here")
        with contextlib.redirect_stdout(out):
            self.assertEqual(lp.main(["needs", "--when", "no such situation"]), 0)
            self.assertEqual(lp.main(["parked"]), 0)
        self.assertRegex(out.getvalue(), r"\d+ rows of the Open table: \d+ count as open")
        self.assertIn("no situation holds 'no such situation'", out.getvalue())


if __name__ == "__main__":
    unittest.main()
