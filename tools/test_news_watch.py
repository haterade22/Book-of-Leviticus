"""The news watcher (tools/news_watch.py): offline, with a fake fetcher. No test calls the network.

Run: python -B tools/test_news_watch.py
"""
import http.client
import io
import json
import os
import re
import shutil
import socket
import sys
import tempfile
import time
import unittest
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kb_classleads as kc
import news_watch as nw
from unittest import mock

REAL_RAW = nw.RAW_DIR
REAL_SEED = nw.SETTLED_FILE            # the tracked docs/news-settled.json; every other test uses an empty one
T0 = 1797000000.0
HOUR = 3600


def post(sec, pid, subject="Updates", message="a line", date=1797004380):
    return {"id": pid, "section": sec, "date": date, "from": "The Coder Team", "to": "Everyone", "subject": subject, "message": message}


class Fake:
    """The API: totals, posts, ids that do not exist (holes), ids that fail with a network error."""

    def __init__(self, totals, messages=None):
        self.totals = totals
        self.messages = messages or {}
        self.holes = set()
        self.fail = set()
        self.calls = []

    def __call__(self, url):
        self.calls.append(url)
        if url.endswith("/news.json"):
            return [{"total": t, "name": n.capitalize()} for n, t in self.totals.items()]
        m = re.search(r"/news/(\w+)/(\d+)\.json$", url)
        sec, pid = m.group(1), int(m.group(2))
        if (sec, pid) in self.holes:
            raise nw.Missing("HTTP 403")
        if (sec, pid) in self.fail:
            raise nw.NetError("timed out")
        return {"post": post(sec, pid, "Post %d" % pid, self.messages.get((sec, pid), "a line"))}


class Base(unittest.TestCase):
    @staticmethod
    def slurp(path):
        with open(path, encoding="utf-8") as f:
            return f.read()

    def page(self):
        with open(os.path.join(self.out, "news.md"), encoding="utf-8") as f:
            return f.read()

    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="newswatch_")
        self.out = os.path.join(self.dir, "news")
        self.sleeps = []
        nw.SETTLED_FILE = os.path.join(self.dir, "no-seed.json")
        nw.RAW_DIR = os.path.join(self.dir, "no-raw")           # `find` also reads the committed old files: not in these tests
        self._urlopen = urllib.request.urlopen

        def no_net(*a, **k):
            raise AssertionError("a test reached the network")
        urllib.request.urlopen = no_net

    def tearDown(self):
        nw.SETTLED_FILE = REAL_SEED
        nw.RAW_DIR = REAL_RAW
        urllib.request.urlopen = self._urlopen
        shutil.rmtree(self.dir, ignore_errors=True)

    def run_update(self, fake, now=T0, **kw):
        return nw.update(self.out, now=now, fetcher=fake, sleep=self.sleeps.append, **kw)


class Fetch(Base):
    def test_first_run_starts_at_the_named_ids(self):
        fake = Fake({"announce": 5853, "changes": 442, "classleads": 176})
        r = self.run_update(fake)
        self.assertEqual(r["errors"], [])
        self.assertEqual(sorted(r["new"]), [("announce", 5852), ("announce", 5853), ("changes", 441), ("changes", 442), ("classleads", 176)])
        self.assertTrue(os.path.exists(nw.post_path(self.out, "announce", 5852)))
        self.assertFalse(os.path.exists(nw.post_path(self.out, "announce", 5851)))
        self.assertTrue(self.sleeps and all(s == nw.PAUSE for s in self.sleeps), "a pause between calls")
        self.assertEqual(len(self.sleeps), len(fake.calls) - 1, "a pause before each post request, also the first (after news.json)")

    def test_the_place_is_the_disk(self):
        fake = Fake({"announce": 5853, "changes": 441, "classleads": 176})
        self.run_update(fake)
        os.remove(nw.state_path(self.out))                    # a lost state.json loses no post and no place
        fake.totals["announce"] = 5855
        fake.calls.clear()
        r = self.run_update(fake, now=T0 + 10)
        self.assertEqual(r["new"], [("announce", 5854), ("announce", 5855)])
        self.assertFalse(any("/5852.json" in c for c in fake.calls))

    def test_at_most_forty_posts_a_run(self):
        fake = Fake({"announce": 5852 + 99, "changes": 441, "classleads": 176})
        r = self.run_update(fake)
        self.assertEqual(len(r["new"]), 40)
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertEqual(len(nw.held(self.out, "announce")), 80)

    def test_one_call_set_an_hour(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.run_update(fake)
        fake.calls.clear()
        r = self.run_update(fake, now=T0 + 15 * 60)
        self.assertFalse(r["ran"])
        self.assertEqual(fake.calls, [], "the 15-minute task makes no call inside the hour")
        r = self.run_update(fake, now=T0 + 15 * 60, force=True)
        self.assertTrue(r["ran"])
        r = self.run_update(fake, now=T0 + HOUR + 5)                  # 50 minutes after the forced run: a forced run stamps the hour too
        self.assertFalse(r["ran"])
        r = self.run_update(fake, now=T0 + 15 * 60 + HOUR + 60)
        self.assertTrue(r["ran"])

    def test_a_network_error_keeps_the_place_and_never_raises(self):
        fake = Fake({"announce": 5855, "changes": 441, "classleads": 176})
        fake.fail = {("announce", 5854)}
        r = self.run_update(fake)
        self.assertTrue(r["errors"] and "announce 5854" in r["errors"][0])
        self.assertEqual(nw.held(self.out, "announce"), {5852, 5853})
        self.assertIn("announce 5854", nw.status_line(self.out))
        fake.fail = set()
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertEqual(r["new"], [("announce", 5854), ("announce", 5855)])
        self.assertEqual(r["errors"], [])

    def test_news_json_down_is_stated(self):
        def down(url):
            raise nw.NetError("DNS")
        r = nw.update(self.out, now=T0, fetcher=down, sleep=lambda s: None)
        self.assertEqual(r["new"], [])
        self.assertIn("news.json", r["errors"][0])
        self.assertTrue(os.path.exists(os.path.join(self.out, "news.md")))

    def test_a_hole_is_stated_retried_and_never_blocks(self):
        fake = Fake({"announce": 5855, "changes": 441, "classleads": 176})
        fake.holes = {("announce", 5853)}
        r = self.run_update(fake)
        self.assertEqual(r["holes"], ["announce 5853"])
        self.assertEqual(nw.held(self.out, "announce"), {5852, 5854, 5855})
        self.assertIn("announce 5853", self.page())
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertEqual(r["holes"], ["announce 5853"], "asked again")
        fake.holes = set()
        r = self.run_update(fake, now=T0 + 4 * HOUR)
        self.assertEqual(r["new"], [("announce", 5853)])
        self.assertEqual(nw.load_json(nw.state_path(self.out), {}).get("holes"), {})

    def test_a_post_is_written_once_and_atomically(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.run_update(fake)
        path = nw.post_path(self.out, "announce", 5852)
        with open(path, "w", encoding="utf-8") as f:
            f.write(json.dumps(post("announce", 5852, "kept")))
        fake.totals["announce"] = 5853
        self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertIn("kept", Base.slurp(path), "a held post is not rewritten")
        self.assertEqual([f for f in os.listdir(os.path.join(self.out, "posts")) if ".tmp" in f], [])

    def test_the_api_wrapper_and_the_flat_form_both_read(self):
        os.makedirs(os.path.join(self.out, "posts"))
        with open(nw.post_path(self.out, "changes", 441), "w", encoding="utf-8") as f:
            json.dump({"post": post("changes", 441)}, f)
        with open(nw.post_path(self.out, "changes", 442), "w", encoding="utf-8") as f:
            json.dump(post("changes", 442), f)
        self.assertEqual(nw.read_post(self.out, "changes", 441)["id"], 441)
        self.assertEqual(nw.read_post(self.out, "changes", 442)["id"], 442)


class Page(Base):
    def fill(self, messages, totals=None):
        fake = Fake(totals or {"announce": 5852, "changes": 442, "classleads": 176}, messages)
        self.run_update(fake)
        return fake

    def test_announce_is_settled_by_one_note(self):
        self.fill({})
        self.assertIn("announce 5852", self.page())
        n = nw.settle(self.out, "announce", 5852, "filed: kb/changes/x.md")
        self.assertNotIn("announce 5852", self.page())
        self.assertEqual(n, 3)
        with self.assertRaises(ValueError):
            nw.settle(self.out, "announce", 5852, "  ")

    def test_every_line_of_changes_is_listed_and_a_post_is_settled_line_by_line(self):
        msg = "It is Sunday, the 13th of December, and the following changes have been implemented:\n\n - A city got a fountain.\n\n - DOUBLESTAB now prefers envenoming.\n\n - Ships log more.\n\nPublished by my decree on the 19th of Phaestian, in the year 1021 AF."
        self.fill({("changes", 442): msg})
        text = self.page()
        block = text.split("## changes 442")[1].split("## ")[0]
        self.assertIn("1. [ ] A city got a fountain.", block, "no relevance filter: a line with no hint is listed too")
        self.assertIn("2. [ ] DOUBLESTAB now prefers", block)
        self.assertIn("3. [ ] Ships log more.", block)
        self.assertNotIn("Published by", block, "the framing lines are not change lines")
        self.assertIn("3 lines, 0 judged", block)
        nw.settle(self.out, "changes", 442, "1", "no-code: a city fountain; grep 'fountain': 0")
        nw.settle(self.out, "changes", 442, "2-3", "check-live: one DSTAB")
        self.assertEqual(nw.post_settled(self.out, "changes", 442, nw.read_post(self.out, "changes", 442))[1], 0)
        self.assertNotIn("changes 442", self.page(), "settled when each line has a verdict")

    def test_a_post_with_one_line_missing_stays_owed(self):
        self.fill({("changes", 442): " - one\n\n - two\n\n - three"})
        nw.settle(self.out, "changes", 442, "1,3", "code-right: x")
        block = self.page().split("## changes 442")[1].split("## ")[0]
        self.assertIn("2. [ ] two", block)
        self.assertIn("1. [code-right] one", block)
        self.assertIn("3 lines, 2 judged", block)
        self.assertIn("3 change lines without a verdict", self.page().split("\n")[0])

    def test_settle_refuses_what_it_cannot_settle(self):
        self.fill({("changes", 442): " - one\n\n - two"})
        bad = [("changes", 999, "all", "no-code: x"), ("poetry", 1, "x"), ("changes", 442, "all", "maybe: x"), ("changes", 442, "all", "no-code:"),
               ("changes", 442, "all", "no-code"), ("changes", 442, "3", "no-code: x"), ("changes", 442, "x", "no-code: x"), ("changes", 442, "no-code: x")]
        for args in bad:
            with self.assertRaises(ValueError, msg=str(args)):
                nw.settle(self.out, *args)

    def test_a_verdict_must_be_one_of_the_four(self):
        for v in nw.VERDICTS:
            self.assertEqual(nw.parse_verdict("%s: because" % v), (v, "because"))
        self.assertEqual(nw.VERDICTS, ("code-wrong", "code-right", "no-code", "check-live"))

    def test_items_of_reads_headings_bullets_and_dashes(self):
        post = {"message": "More changes!\n\nBladedance\n---------\n* (265): New tempo: VIVACE.\n\nSubterfuge\n----------\n* (Admin): The snake\n- On morphing\nNote: my goal\n\nEnjoy!"}
        self.assertEqual(nw.items_of(post), [(1, "Bladedance", "(265): New tempo: VIVACE."), (2, "Subterfuge", "(Admin): The snake"), (3, "Subterfuge", "On morphing"), (4, "Subterfuge", "Note: my goal")])
        self.assertEqual(nw.items_of({"message": "just text"}), [(1, "", "just text")])

    def test_the_vocabulary_is_a_hint_only(self):
        self.fill({("changes", 442): " - DOUBLESTAB now prefers envenoming your wielded weapon\n\n - The doublestab is lowercase here\n\n - A city got a fountain."})
        block = self.page().split("## changes 442")[1].split("## ")[0]
        self.assertIn("vocabulary hints on lines 1", block)
        self.assertNotIn("vocabulary hints on lines 1, 2", block, "a one-word ability matches in capitals only")
        self.assertIn("3. [ ] A city got a fountain.", block)

    def test_announce_keeps_the_vocabulary_triage(self):
        self.fill({("announce", 5852): "- DOUBLESTAB now prefers envenoming.\n- A city got a fountain.", ("announce", 5853): "Nothing here about anything at all."},
                  {"announce": 5853, "changes": 441, "classleads": 176})
        block = self.page().split("## announce 5852")[1].split("## ")[0]
        self.assertIn("DOUBLESTAB now prefers", block)
        self.assertNotIn("fountain", block)
        self.assertIn("No line touches our vocabulary", self.page().split("## announce 5853")[1].split("## ")[0])

    def test_old_posts_are_one_count_line(self):
        os.makedirs(os.path.join(self.out, "posts"))
        for pid in (3, 4, 440):
            with open(nw.post_path(self.out, "changes", pid), "w", encoding="utf-8") as f:
                json.dump(post("changes", pid, message=" - an old line"), f)
        page_before = nw.render(self.out)
        text = self.page()
        self.assertIn("old: not judged: 3 posts", text)
        self.assertNotIn("an old line", text)
        self.assertEqual(page_before, 0)
        self.assertIn("3 old not judged", nw.status_line(self.out))
        nw.settle(self.out, "changes", 440, "all", "no-code: x")
        self.assertIn("old: not judged: 2 posts", self.page())

    def test_find_asks_the_whole_store(self):
        self.fill({("changes", 441): " - Shikudo combos ignore shields.\n\n - Ships log more.", ("changes", 442): " - Shikudo gets a new form."})
        nw.settle(self.out, "changes", 441, "1", "code-right: x")
        rows = nw.find(self.out, ["shikudo"])
        self.assertEqual([(r[0], r[1], r[3], r[5]) for r in rows], [("changes", 442, 1, None), ("changes", 441, 1, "code-right")])
        self.assertEqual(nw.find(self.out, ["shikudo", "ships"]), [])
        self.assertEqual(nw.find(self.out, ["SHIKUDO"], limit=1)[0][1], 442)
        self.assertEqual(nw.find(self.out, []), [])

    def test_the_vocabulary_is_read_from_the_tree(self):
        terms = {t: k for t, k, _r in nw.vocabulary()}
        self.assertEqual(terms.get("Shikudo"), "skill")
        self.assertEqual(terms.get("Hammer and Anvil"), "boon")
        self.assertEqual(terms.get("Mnemosyne"), "word")
        self.assertGreater(len(terms), 300)

    def test_a_term_that_hits_most_posts_is_dropped(self):
        vocab = [("Mnemosyne", "word", re.compile(r"(?i)\bMnemosyne\b")), ("Shikudo", "skill", re.compile(r"\bShikudo\b"))]
        posts = [post("changes", i, message="Mnemosyne line" + (" Shikudo" if i == 0 else "")) for i in range(nw.NOISY_MIN)]
        self.assertEqual([t for t, _k, _r in nw.drop_noise(vocab, posts)], ["Shikudo"])
        self.assertEqual(len(nw.drop_noise(vocab, posts[:5])), 2, "too few posts to call a term noise")

    def test_the_seed_file_judges_every_line_of_the_first_batch(self):
        nw.SETTLED_FILE = REAL_SEED
        seed = nw.load_json(nw.SETTLED_FILE, None)
        self.assertIsInstance(seed.get("posts"), dict)
        for k, v in seed["posts"].items():
            self.assertRegex(k, r"^announce:\d+$")
            self.assertTrue(isinstance(v, str) and v.strip(), k)
        raw = os.path.join(nw.ROOT, "kb", "raw", "announcements")
        bare = []
        for sec, lo, hi in (("changes", 441, 465), ("classleads", 176, 178)):
            for pid in range(lo, hi + 1):
                items, name = nw.raw_items(raw, sec, pid)
                self.assertIsNotNone(items, "%s %d is not filed in kb/raw/announcements" % (sec, pid))
                have = seed["lines"].get("%s:%d" % (sec, pid)) or {}
                self.assertEqual(sorted(int(n) for n in have), [n for n, _h, _t in items], "%s %d: a verdict for each line, no more" % (sec, pid))
                for n, text in have.items():
                    v, note = nw.parse_verdict(text)
                    if v == "no-code" and not re.search(r"grep|see #\d|same|as #\d|refers to|cosmetic|out of game|no code\.|the object of|reason of|help text|admin tool", note):
                        bare.append("%s %d #%s" % (sec, pid, n))
        self.assertEqual(bare, [], "a no-code row names its search (grep ...) or says why none is needed")

    def test_the_curated_page_holds_the_generated_table(self):
        nw.SETTLED_FILE = REAL_SEED
        page = os.path.join(nw.ROOT, "kb", "changes", "2026-12-15_news-since-october.md")
        with open(page, encoding="utf-8") as f:
            text = f.read().replace("\r\n", "\n")
        a, b = "<!-- news-lines:begin -->\n", "\n<!-- news-lines:end -->"
        self.assertIn(a, text)
        self.assertEqual(text.split(a)[1].split(b)[0], nw.lines_md(), "regenerate: python -B tools/news_watch.py lines-md")
        self.assertNotIn("MISSING", nw.lines_md())


class Backfill(Base):
    def test_backfill_gets_every_post_of_both_boards_newest_first_and_resumes(self):
        fake = Fake({"announce": 5852, "changes": 12, "classleads": 5})
        fake.holes = {("changes", 7)}
        r = self.run_update(fake, backfill=True, max_posts=7)       # the miss on 7 spends one too
        self.assertEqual(r["new"], [("changes", 12), ("changes", 11), ("changes", 10), ("changes", 9), ("changes", 8), ("changes", 6)])
        self.assertFalse(any("/announce/" in c for c in fake.calls), "announce is not backfilled")
        r = self.run_update(fake, backfill=True)
        self.assertEqual(len(nw.held(self.out, "changes")), 11)
        self.assertEqual(len(nw.held(self.out, "classleads")), 5)
        self.assertEqual(r["left"], {"changes": 0, "classleads": 0})
        self.assertEqual(nw.load_json(nw.state_path(self.out), {})["gone"], {"changes": [7]})
        fake.calls.clear()
        self.run_update(fake, backfill=True)
        self.assertFalse(any("/7.json" in c for c in fake.calls), "an id that never existed is not asked again")

    def test_backfill_ignores_the_hour_and_a_network_error_keeps_the_place(self):
        fake = Fake({"announce": 5852, "changes": 6, "classleads": 1})
        fake.fail = {("changes", 3)}
        self.run_update(fake, backfill=True)
        self.assertEqual(nw.held(self.out, "changes"), {4, 5, 6})
        fake.fail = set()
        r = self.run_update(fake, now=T0 + 5, backfill=True)
        self.assertTrue(r["ran"])
        self.assertEqual(nw.held(self.out, "changes"), {1, 2, 3, 4, 5, 6})

    def test_the_ordinary_run_does_not_wait_for_the_old_posts(self):
        fake = Fake({"announce": 5852, "changes": 445, "classleads": 176})
        self.run_update(fake, backfill=True, max_posts=3)
        fake.calls.clear()
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertEqual([p for p in r["new"] if p[0] == "changes"], [("changes", 441), ("changes", 442)])


class Hardening(Base):
    """The review of Gemini (2026-12-15), each must-fix with a test that fails on the code before it."""

    @staticmethod
    def urlopen_returning(body=b"{}", status=200, raises=None, read_limit_check=None):
        class Resp:
            def __init__(self):
                self.n = None

            def __enter__(self):
                return self

            def __exit__(self, *a):
                return False

            def read(self, n=-1):
                if raises:
                    raise raises
                return body if n is None or n < 0 else body[:n]

        def fake(req, timeout=None):
            if status != 200:
                raise urllib.error.HTTPError(req.full_url, status, "x", {}, io.BytesIO(body))
            return Resp()
        return fake

    def fetch(self, **kw):
        urllib.request.urlopen = self.urlopen_returning(**kw)
        return nw.fetch_json("https://api.achaea.com/news/changes/1.json")

    def test_only_the_apis_own_body_makes_a_403_or_404_a_hole(self):
        own = b'{"error":{"code":403,"message":"That article does not exist."}}'
        with self.assertRaises(nw.Missing):
            self.fetch(body=own, status=403)
        with self.assertRaises(nw.Missing):
            self.fetch(body=own, status=404)
        for body, status in ((b"<html>Access denied by the firewall</html>", 403), (b"", 404), (b"Not Found", 404), (b"{}", 500)):
            with self.assertRaises(nw.NetError, msg="%s %r" % (status, body)):
                self.fetch(body=body, status=status)

    def test_a_cut_connection_a_bad_status_a_huge_or_a_broken_body_are_network_errors(self):
        for exc in (http.client.IncompleteRead(b"ab"), http.client.BadStatusLine("x"), http.client.RemoteDisconnected("x"), OSError("reset"), socket.timeout("t")):
            with self.assertRaises(nw.NetError, msg=repr(exc)):
                self.fetch(raises=exc)
        with self.assertRaises(nw.NetError):
            self.fetch(body=b"x" * (nw.MAX_BYTES + 5))
        with self.assertRaises(nw.NetError):
            self.fetch(body=b"not json")
        self.assertEqual(self.fetch(body=b'{"post": {"message": "m"}}')["post"]["message"], "m")

    def test_a_budget_that_ends_early_says_what_is_not_read_yet(self):
        """2026-12-24: the first run took 26 Announce and 14 Changes posts. 15 Changes and 4 Classleads were never read, with no error and ok_at set."""
        fake = Fake({"announce": 5852 + 25, "changes": 469, "classleads": 179})
        r = self.run_update(fake)
        st = nw.load_state(self.out)
        self.assertEqual((len(r["new"]), r["errors"], st["ok_at"]), (40, [], T0))
        self.assertEqual(st["unread"], {"changes": 15, "classleads": 4}, "also a section that was never reached")
        text = "15 posts of changes not read yet, 4 posts of classleads not read yet"
        self.assertEqual(nw.unread_text(st), text)
        self.assertIn(text, nw.status_line(self.out))
        with open(os.path.join(self.out, "news.md"), encoding="utf-8") as f:
            self.assertIn(text, f.read())
        self.run_update(fake, now=T0 + nw.INTERVAL + 1)
        self.assertEqual(nw.load_state(self.out)["unread"], {})
        self.assertNotIn("not read yet", nw.status_line(self.out))

    def test_a_run_with_no_totals_keeps_what_is_not_read_and_a_hole_is_no_unread_post(self):
        fake = Fake({"announce": 5852, "changes": 441 + 45, "classleads": 176})
        fake.holes = {("changes", 441)}
        self.run_update(fake)
        self.assertEqual(nw.load_state(self.out)["unread"], {"changes": 7, "classleads": 1})

        def down(url):
            raise nw.NetError("no net")
        nw.update(self.out, now=T0 + nw.INTERVAL + 1, fetcher=down, sleep=lambda s: None)
        self.assertEqual(nw.load_state(self.out)["unread"]["changes"], 7)

    def test_every_request_spends_the_budget_also_a_miss(self):
        fake = Fake({"announce": 5852 + 500, "changes": 441, "classleads": 176})
        fake.holes = {("announce", i) for i in range(5852, 5852 + 501)}
        r = self.run_update(fake)
        self.assertLessEqual(len(fake.calls), nw.MAX_POSTS + 1, "a refusal storm makes at most MAX_POSTS requests")
        self.assertEqual(r["new"], [])

    def test_a_firewall_page_is_an_error_not_a_hole_and_not_an_ok(self):
        def refused(url):
            if url.endswith("/news.json"):
                return [{"total": 5853, "name": "Announce"}, {"total": 441, "name": "Changes"}, {"total": 176, "name": "Classleads"}]
            raise nw.NetError("HTTP 403")
        r = nw.update(self.out, now=T0, fetcher=refused, sleep=lambda s: None)
        st = nw.load_state(self.out)
        self.assertTrue(r["errors"])
        self.assertNotIn("holes", {k for k, v in st.items() if v})
        self.assertNotIn("ok_at", st, "a run that got no post and had errors is not OK")

    def test_holes_are_asked_in_rotation_so_a_sixth_hole_is_not_starved(self):
        os.makedirs(self.out)
        holes = {str(5853 + i): 9 for i in range(5)}
        holes["5900"] = 1
        with open(nw.state_path(self.out), "w", encoding="utf-8") as f:
            json.dump({"holes": {"announce": holes}}, f)
        fake = Fake({"announce": 5900, "changes": 441, "classleads": 176})
        fake.holes = {("announce", i) for i in range(5853, 5901)}
        self.run_update(fake)
        asked = [c for c in fake.calls if "/announce/" in c]
        self.assertTrue(any(c.endswith("/5900.json") for c in asked[:6]), "the hole with the fewest tries goes first")

    def test_a_settle_during_an_update_is_not_overwritten(self):
        fake = Fake({"announce": 5852, "changes": 442, "classleads": 176})
        self.run_update(fake)
        settled = []

        class Slow(Fake):
            def __call__(inner, url):
                if not settled and "/news/" in url:
                    nw.settle(self.out, "changes", 441, "all", "no-code: a verdict written while the update runs; grep 'x': 0")
                    settled.append(1)
                return Fake.__call__(inner, url)
        slow = Slow({"announce": 5852, "changes": 443, "classleads": 176})
        self.run_update(slow, now=T0 + 2 * HOUR)
        self.assertTrue(settled)
        self.assertEqual(nw.line_verdicts(self.out, "changes", 441)[1][0], "no-code", "the verdict survived the end of the update")

    def test_an_unreadable_state_file_is_never_replaced_by_an_empty_one(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.run_update(fake)
        with open(nw.state_path(self.out), "w", encoding="utf-8") as f:
            f.write("{ this is not json")
        fake.calls.clear()
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertFalse(r["ran"])
        self.assertTrue(r["errors"] and "state.json" in r["errors"][0])
        self.assertEqual(fake.calls, [], "no request when the state is unreadable")
        with self.assertRaises(ValueError):
            nw.settle(self.out, "announce", 5852, "a note")
        self.assertEqual(Base.slurp(nw.state_path(self.out)), "{ this is not json")

    def test_call_at_is_saved_before_the_first_request(self):
        seen = {}

        def probe(url):
            if "/news/" in url and "call_at" not in seen:
                seen["call_at"] = nw.load_state(self.out).get("call_at")
            return Fake({"announce": 5852, "changes": 441, "classleads": 176})(url)
        nw.update(self.out, now=T0, fetcher=probe, sleep=lambda s: None)
        self.assertEqual(seen["call_at"], T0)

    def test_an_exception_of_the_fetcher_is_stated_and_the_hour_still_holds(self):
        def broken(url):
            raise http.client.HTTPException("a cut answer")
        r = nw.update(self.out, now=T0, fetcher=broken, sleep=lambda s: None)
        self.assertTrue(r["errors"])
        self.assertEqual(nw.load_state(self.out)["call_at"], T0)
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.assertFalse(self.run_update(fake, now=T0 + 900)["ran"], "a failed run is not repeated at the next 15 minutes")

    def test_the_whole_call_has_a_time_limit(self):
        fake = Fake({"announce": 5852 + 99, "changes": 441, "classleads": 176})
        ticks = iter(range(0, 100000, 40))
        r = nw.update(self.out, now=T0, fetcher=fake, sleep=lambda s: None, deadline=100, clock=lambda: next(ticks))
        self.assertLess(len(r["new"]), 10)
        self.assertTrue(any("time limit" in e for e in r["errors"]))

    def test_the_hook_gives_the_whole_call_a_time_limit(self):
        seen = {}
        real = nw.update
        nw.update = lambda out, **kw: seen.update(kw) or {"ran": False, "new": [], "errors": [], "holes": [], "why": ""}
        try:
            nw.after_import(self.dir, now=T0)
        finally:
            nw.update = real
        self.assertEqual(seen["deadline"], nw.HOOK_SECONDS)

    def test_a_post_file_counts_as_held_only_when_it_reads_back(self):
        os.makedirs(os.path.join(self.out, "posts"))
        for name, text in (("changes_441.json", ""), ("changes_442.json", '{"id": 442, "mess')):
            with open(os.path.join(self.out, "posts", name), "w", encoding="utf-8") as f:
                f.write(text)
        self.assertEqual(nw.held(self.out, "changes"), set())
        fake = Fake({"announce": 5852, "changes": 442, "classleads": 176})
        r = self.run_update(fake)
        self.assertIn(("changes", 441), r["new"])
        self.assertEqual(nw.held(self.out, "changes"), {441, 442})
        self.assertEqual(nw.read_post(self.out, "changes", 442)["id"], 442)

    def test_no_totals_a_huge_total_and_a_shrinking_total_are_errors_not_ok(self):
        r = nw.update(self.out, now=T0, fetcher=lambda url: [], sleep=lambda s: None)
        self.assertTrue(any("no section totals" in e for e in r["errors"]))
        self.assertNotIn("ok_at", nw.load_state(self.out))
        fake = Fake({"announce": 10 ** 9, "changes": True, "classleads": -3})
        r = self.run_update(fake, now=T0 + 2 * HOUR)
        self.assertEqual(len([c for c in fake.calls if "/news/" in c]), 0, "no post is asked for under a total that is not believed")
        self.assertEqual(len(r["errors"]), 3)
        fake = Fake({"announce": 5852, "changes": 442, "classleads": 176})
        self.run_update(fake, now=T0 + 4 * HOUR)
        fake.totals["changes"] = 441
        r = self.run_update(fake, now=T0 + 6 * HOUR)
        self.assertTrue(any("shrank" in e for e in r["errors"]))

    def test_one_post_with_a_bad_date_stops_nothing(self):
        os.makedirs(os.path.join(self.out, "posts"))
        for pid, date in ((441, "2026-12-15"), (442, {"x": 1}), (443, None)):
            with open(nw.post_path(self.out, "changes", pid), "w", encoding="utf-8") as f:
                json.dump(post("changes", pid, message=" - Shikudo line", date=date), f)
        self.assertEqual(nw.render(self.out), 3)
        self.assertEqual(len(nw.find(self.out, ["shikudo"])), 3)
        nw.settle(self.out, "changes", 441, "all", "no-code: grep 'x': 0")
        self.assertEqual(nw.stamp("2026-12-15"), "?")

    def test_the_hook_runs_in_the_light_branch_of_every_15_minute_run(self):
        import wade_report as wr
        calls = []
        prof = os.path.join(self.dir, "profile")
        os.makedirs(prof)
        saved = (wr.news_watch.after_import, wr.report_due, wr.fresh_due, wr.wade_db.find_profile, wr.wade_death.due, wr.wade_faults.light)
        wr.news_watch.after_import = lambda out, now=None, **kw: calls.append(out)
        wr.report_due, wr.fresh_due, wr.wade_death.due = (lambda *a: False), (lambda *a: False), (lambda *a: False)
        wr.wade_db.find_profile = lambda: prof
        wr.wade_faults.light = lambda *a: None
        try:
            self.assertEqual(wr.main(["auto", "--out", self.dir]), 0)
            self.assertEqual(calls, [self.dir], "no wade is due and the watcher still ran")
            self.assertEqual(wr.main(["auto", "--out", self.dir, "--offline"]), 0)
            self.assertEqual(calls, [self.dir], "--offline makes no call")
        finally:
            (wr.news_watch.after_import, wr.report_due, wr.fresh_due, wr.wade_db.find_profile, wr.wade_death.due, wr.wade_faults.light) = saved

    def test_a_failed_rename_leaves_no_temp_file_and_a_busy_one_is_tried_again(self):
        real = os.replace
        path = os.path.join(self.out, "x.json")
        os.makedirs(self.out)
        try:
            os.replace = lambda a, b: (_ for _ in ()).throw(PermissionError("busy"))
            with self.assertRaises(PermissionError):
                nw.atomic_write(path, "{}")
            self.assertEqual([f for f in os.listdir(self.out) if ".tmp" in f], [])
            n = {"n": 0}

            def flaky(a, b):
                n["n"] += 1
                if n["n"] < 3:
                    raise PermissionError("busy")
                return real(a, b)
            os.replace = flaky
            nw.atomic_write(path, "{}")
            self.assertEqual(Base.slurp(path), "{}")
        finally:
            os.replace = real

    def test_game_text_cannot_break_the_page(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176}, {("changes", 441): " - a ``` fence <!-- and\n\n - second"})
        self.run_update(fake)
        with open(nw.post_path(self.out, "changes", 441), encoding="utf-8") as f:
            d = json.load(f)
        d["subject"] = "Updates\n## Evil heading"
        with open(nw.post_path(self.out, "changes", 441), "w", encoding="utf-8") as f:
            json.dump(d, f)
        nw.render(self.out)
        text = self.page()
        self.assertNotIn("\n## Evil", text)
        self.assertNotIn("```", text)
        self.assertNotIn("<!--", text)
        self.assertIn("| a \\| b |", "| " + nw.cell("a | b") + " |")
        self.assertEqual(nw.cell("<amount> GOLD"), "&lt;amount&gt; GOLD")

    def test_a_change_line_before_a_dashed_row_is_not_swallowed_as_a_heading(self):
        post_ = {"message": "Bladedance\n----------\n* (1): one\n\nThe whole sentence of a change that ends here.\n----------\n* (2): two"}
        texts = [t for _n, _h, t in nw.items_of(post_)]
        self.assertIn("The whole sentence of a change that ends here.", texts)

    def test_the_weekly_line_is_unknown_before_the_first_run_and_counts_after(self):
        self.assertIn("UNKNOWN", nw.weekly_line(os.path.join(self.dir, "none")))
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.run_update(fake)
        self.assertIn("News posts not settled: 3 (2 change lines without a verdict", nw.weekly_line(self.out))

    def test_the_pause_also_follows_the_news_json_request(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        self.run_update(fake)
        self.assertEqual(len(self.sleeps), len(fake.calls) - 1)


class GoLive(Base):
    """The go-live tracker (the maintainer, 2026-12-17): a classlead report that was coming and is named by a post of the Classleads or Changes board."""
    POST = "More changes!\n\nHypnosis\n--------\n* (406): The SUGGEST message now names the suggestion.\n* A note (12): not a report.\n\nSurvival\n--------\n* (443): Curing commands ignore stun."

    @staticmethod
    def classleads(judged="coming", done_in=None, judged_on="2026-12-01"):
        r = dict(kc.parse_report(
            "Report #406\n" + "-" * 79 + "\nSubmitted by: Anonymous      Status      : Approved\nSkill       : Hypnosis       Ability     : Hypnotise\n"
            + "-" * 79 + "\nProblem:\np\n" + "-" * 79 + "\nSolution #1:\ns\nSolution #2:\nSolution #3:\n" + "-" * 79 + "\nDecision:\nSolution 1\n" + "-" * 79), classes=["Serpent"])
        v = {"id": 406, "stage": judged, "judged": judged_on, "verdict": "plan", "what": "w", "refs": ["tools/kb_classleads.py:1"], "planned": "widen the suggestGiven pattern"}
        if done_in:
            v["done_in"] = done_in
        return {"reports": {406: r}, "verdicts": [v], "posts": [], "findings": [], "list": None}

    def held(self, message=None):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 177},
                    {("classleads", 176): message or self.POST, ("announce", 5852): "News.\n- (406): an Announce line is no classlead post."})
        self.run_update(fake)

    def test_named_ids_reads_only_the_bracket_that_opens_a_line(self):
        self.held()
        self.assertEqual(nw.named_ids(self.out), {406: [("classleads 176 line 1", nw.stamp(1797004380))], 443: [("classleads 176 line 3", nw.stamp(1797004380))]})

    def test_a_named_coming_report_is_listed_in_the_page_the_status_and_the_weekly_line(self):
        self.held()
        with mock.patch.object(kc, "load_all", return_value=self.classleads()):
            nw.render(self.out, now=T0)
            page, status, weekly = self.page(), nw.status_line(self.out), nw.weekly_line(self.out)
        self.assertIn("WENT LIVE: #406 Hypnosis Hypnotise, planned change: widen the suggestGiven pattern [classleads 176 line 1]", page)
        self.assertIn("WENT LIVE, not shipped: 1 (#406 Hypnosis Hypnotise)", status)
        self.assertIn("went live and are not shipped: 1 (#406 Hypnosis Hypnotise)", weekly)

    def test_nothing_is_listed_when_nothing_went_live_or_the_change_is_shipped(self):
        self.held()
        with mock.patch.object(kc, "load_all", return_value=self.classleads(done_in="v4.7.800")):
            nw.render(self.out, now=T0)
            self.assertNotIn("WENT LIVE: #", self.page())
            self.assertIn("WENT LIVE, not shipped: 0", nw.status_line(self.out))
        with mock.patch.object(kc, "load_all", return_value=self.classleads(judged="live")):
            self.assertIn("are not shipped: 0.", nw.weekly_line(self.out))

    def test_a_post_from_before_the_judgement_does_not_make_the_report_live(self):
        self.held()
        day = nw.stamp(1797004380)
        with mock.patch.object(kc, "load_all", return_value=self.classleads(judged_on=day)):
            self.assertEqual(len(nw.went_live(self.out)), 1, "the day of the post counts")
        with mock.patch.object(kc, "load_all", return_value=self.classleads(judged_on="2099-01-01")):
            self.assertEqual(nw.went_live(self.out), [])
            self.assertIn("are not shipped: 0.", nw.weekly_line(self.out))

    def test_a_label_with_a_comma_is_not_cut_in_the_status_and_weekly_lines(self):
        self.held()
        data = self.classleads()
        data["reports"][406]["ability"] = "Hypnotise, deep"
        with mock.patch.object(kc, "load_all", return_value=data):
            self.assertIn("(#406 Hypnosis Hypnotise, deep)", nw.status_line(self.out))
            self.assertIn("(#406 Hypnosis Hypnotise, deep)", nw.weekly_line(self.out))

    def test_a_post_that_names_another_report_does_not_make_this_one_live(self):
        self.held("More changes!\n\nSurvival\n--------\n* (443): Curing commands ignore stun.")
        with mock.patch.object(kc, "load_all", return_value=self.classleads()):
            self.assertEqual(nw.went_live(self.out), [])

    def test_an_unreadable_classlead_database_is_unknown_and_never_stops_the_page(self):
        self.held()
        with mock.patch.object(kc, "load_all", side_effect=OSError("gone")):
            nw.render(self.out, now=T0)
            self.assertIn("go-live: UNKNOWN", self.page())
            self.assertIn("WENT LIVE, not shipped: UNKNOWN", nw.status_line(self.out))
            self.assertIn("not shipped: UNKNOWN", nw.weekly_line(self.out))


class OldFiles(Base):
    def make_store(self):
        os.makedirs(os.path.join(self.out, "posts"))
        for sec, pid, date, msg in (("changes", 5, 1577880000, " - Old one.\n\n - Old two."), ("changes", 6, 1609459200, " - Newer."), ("classleads", 2, 1500000000, "Group\n-----\n* (1): x")):
            with open(nw.post_path(self.out, sec, pid), "w", encoding="utf-8") as f:
                json.dump(post(sec, pid, "T | with pipe", msg, date), f)

    def test_the_files_roundtrip_and_agree_with_the_store(self):
        self.make_store()
        raw = os.path.join(self.dir, "raw")
        os.makedirs(raw)
        self.assertEqual(len(nw.old_files_check(self.out, raw)), 3, "three board-years are missing")
        nw.old_files_check(self.out, raw, write=True)
        self.assertEqual(nw.old_files_check(self.out, raw), [])
        self.assertEqual(sorted(f for f in os.listdir(raw)), ["old_changes_2020.txt", "old_changes_2021.txt", "old_classleads_2017.txt"])
        posts = nw.old_posts(raw)
        self.assertEqual(posts[("changes", 5)]["message"], " - Old one.\n\n - Old two.")
        self.assertEqual(posts[("changes", 5)]["subject"], "T | with pipe")
        with open(nw.post_path(self.out, "changes", 5), "w", encoding="utf-8") as f:
            json.dump(post("changes", 5, "T | with pipe", " - CHANGED", 1577880000), f)
        self.assertEqual(nw.old_files_check(self.out, raw), ["old_changes_2020.txt differs from the store"])

    def test_find_reads_the_files_when_there_is_no_store(self):
        self.make_store()
        raw = os.path.join(self.dir, "raw")
        os.makedirs(raw)
        nw.old_files_check(self.out, raw, write=True)
        real = nw.RAW_DIR
        nw.RAW_DIR = raw
        try:
            rows = nw.find(os.path.join(self.dir, "nostore"), ["old", "two"])
        finally:
            nw.RAW_DIR = real
        self.assertEqual([(r[0], r[1], r[3]) for r in rows], [("changes", 5, 2)])

    def test_the_committed_files_parse_and_are_what_old_text_writes(self):
        nw.RAW_DIR = REAL_RAW
        names = sorted(f for f in os.listdir(nw.RAW_DIR) if f.startswith("old_") and f.endswith(".txt"))
        self.assertGreaterEqual(len(names), 17)
        total = 0
        for name in names:
            sec, year = name[4:-4].rsplit("_", 1)
            with open(os.path.join(nw.RAW_DIR, name), encoding="utf-8", newline="") as f:
                text = f.read().replace("\r\n", "\n")
            posts = nw.parse_old_text(text)
            total += len(posts)
            self.assertEqual(nw.old_text(sec, int(year), posts), text, name)
            for p in posts:
                self.assertEqual(p["section"], sec)
                self.assertLess(p["id"], nw.FIRST[sec], "an old file holds only posts before the first judged one")
                self.assertEqual(time.gmtime(p["date"]).tm_year, int(year))
        self.assertEqual(total, 615, "changes 1-440 and classleads 1-175, less the ids that never existed")


class Hook(Base):
    def test_after_import_never_raises_and_says_so(self):
        def boom(url):
            raise RuntimeError("an unexpected fault")
        r = nw.after_import(self.dir, now=T0, fetcher=boom, sleep=lambda s: None)
        self.assertIn("unexpected: RuntimeError", r["errors"][0], "a fetcher fault is stated in the result")
        self.assertIn("errors unexpected", Base.slurp(os.path.join(self.dir, "auto.log")))
        real = nw.update
        nw.update = lambda *a, **k: (_ for _ in ()).throw(RuntimeError("the step itself"))
        try:
            self.assertIsNone(nw.after_import(self.dir, now=T0))
        finally:
            nw.update = real
        self.assertIn("news_watch: the news step broke", Base.slurp(os.path.join(self.dir, "auto.log")))

    def test_the_switch_LEVI_NEWS_OFF_makes_no_call(self):
        os.environ["LEVI_NEWS_OFF"] = "1"
        try:
            fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
            self.assertIsNone(nw.after_import(self.dir, now=T0, fetcher=fake, sleep=lambda s: None))
            self.assertEqual(fake.calls, [])
        finally:
            del os.environ["LEVI_NEWS_OFF"]

    def test_after_import_writes_into_the_news_folder_and_one_log_line(self):
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        r = nw.after_import(self.dir, now=T0, fetcher=fake, sleep=lambda s: None)
        self.assertEqual(len(r["new"]), 3)
        self.assertTrue(os.path.exists(os.path.join(self.dir, "news", "news.md")))
        self.assertEqual(Base.slurp(os.path.join(self.dir, "auto.log")).count("news_watch:"), 1)
        fake.calls.clear()
        nw.after_import(self.dir, now=T0 + 900, fetcher=fake, sleep=lambda s: None)
        self.assertEqual(fake.calls, [])
        self.assertEqual(Base.slurp(os.path.join(self.dir, "auto.log")).count("news_watch:"), 1, "a quiet run writes no line")

    def test_weekly_line_counts_and_survives_a_missing_folder(self):
        self.assertIn("UNKNOWN", nw.weekly_line(os.path.join(self.dir, "none")))
        fake = Fake({"announce": 5852, "changes": 441, "classleads": 176})
        nw.update(self.out, now=T0, fetcher=fake, sleep=lambda s: None)
        self.assertIn("News posts not settled: 3 (2 change lines without a verdict", nw.weekly_line(self.out))


if __name__ == "__main__":
    unittest.main(verbosity=1)
