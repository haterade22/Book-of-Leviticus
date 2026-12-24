#!/usr/bin/env python3
"""tools/player_import.py: a stranger's file is checked line by line, one sender stays one sender, and nothing of it is trusted."""
import contextlib
import io
import json
import os
import sys
import tempfile
import unittest

import lupa.lua51 as lupa

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import player_import as pi  # noqa: E402

NOW = 1798070000
WHO = {"class": "Serpent", "race": "Human", "lvl": 101.5, "mhp": 9000}


def start(t, **more):
    return dict({"e": "start", "t": t, "who": dict(WHO)}, **more)


def rip(t, n, **more):
    return dict({"e": "rip", "t": t, "n": n, "sec": 90, "nk": 8, "minhp": 70}, **more)


class Import(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.store = os.path.join(self.tmp.name, "players")

    def file(self, rows, head=None, name="f.txt"):
        path = os.path.join(self.tmp.name, name)
        with open(path, "w", encoding="utf-8") as fh:
            for r in [head or {"e": "share", "v": 1, "ver": "4.7.841", "files": 1}] + rows:
                fh.write((r if isinstance(r, str) else json.dumps(r)) + "\n")
        return path

    def test_the_lists_are_those_of_the_shipped_script(self):
        kinds, who = pi.lists()
        self.assertEqual(who["class"], "string")
        self.assertEqual(who["mhp"], "number")
        self.assertIn("end", kinds)
        self.assertIn("waves", kinds["rip"])       # the second string of a list in two parts
        self.assertNotIn("room", kinds["death"])
        self.assertNotIn("log", kinds["death"])

    def test_a_field_that_levi_share_does_not_write_is_dropped(self):
        rows, bad, _ = pi.read_file(self.file([start(NOW - 90, room="x"), rip(NOW, 3, gold=5),
                                            dict(start(NOW), who=dict(WHO, name="Someone", lvl="high"))]), NOW)
        self.assertEqual(bad, 0)
        self.assertNotIn("room", rows[0])
        self.assertNotIn("gold", rows[1])
        self.assertEqual(rows[2]["who"], {"class": "Serpent", "race": "Human", "mhp": 9000})

    def test_a_bad_row_is_dropped(self):
        good = [start(NOW - 900)] + [rip(NOW - 800 + i, 1 + i % 50) for i in range(600)]
        deep = {"a": {"a": {"a": {"a": {"a": {"a": {"a": 1}}}}}}}
        bad = [rip(NOW, 5000), rip(NOW, 3, aff="x" * 500), rip(NOW, 3, boss="<script>"), rip(NOW, 3, hit=deep), rip(5, 3),
               {"e": "chat", "t": NOW}, "[1,2]", '{"e":"rip","t":%d,"n":3,"din":NaN' % NOW, start(NOW, who={"class": "Someone"})]
        rows, dropped, _ = pi.read_file(self.file(good + bad), NOW)
        self.assertEqual((len(rows), dropped), (601, len(bad)))

    def test_a_number_that_is_no_number_does_not_come_in(self):
        self.assertFalse(pi.value(float("inf")))
        self.assertFalse(pi.value({"x": 1e300}))
        rows, dropped, _ = pi.read_file(self.file([start(NOW), '{"e":"rip","t":%d,"n":3,"din":Infinity}' % NOW]), NOW)
        self.assertEqual((rows[1].get("din"), dropped), (None, 0))

    def test_rows_of_a_wrong_type(self):
        rows = [dict(rip(NOW, 3), n=2.5), dict(rip(NOW, 3), n=None), dict(rip(NOW, 3), n=True), {"e": "held", "t": NOW, "n": 3, "b": [["a", 10 ** 11, "r"]]},
                {"e": "held", "t": NOW, "n": 3, "b": [["a", "text", "r"]]}, {"e": "held", "t": NOW, "n": 3, "b": 5},
                {"e": "held", "t": NOW, "n": 3, "b": [["boon %d" % i, 100, "r"] for i in range(11)]},
                '{"e":"rip","t":%d,"n":3,"din":1%s}' % (NOW, "0" * 400), {"e": ["rip"], "t": NOW}, rip(NOW + 10 ** 6, 3), dict(rip(NOW, 3), hit=[0] * 3000)]
        good = [start(NOW - 900)] + [rip(NOW - 800 + i, 1 + i % 50) for i in range(600)]
        got, dropped, _ = pi.read_file(self.file(good + rows + [dict(rip(NOW, 4), n=4.0)]), NOW)
        self.assertEqual((len(got), dropped), (602, len(rows)))
        self.assertEqual(repr(got[-1]["n"]), "4")

    def test_what_cannot_be_read_as_wades_is_not_stored(self):
        for row in (dict(rip(NOW, 4), kills="x"), dict(rip(NOW, 4), cbt="x"), {"e": "status", "t": NOW, "n": 3, "affixes": 5}):
            with self.assertRaisesRegex(pi.Refused, "cannot be read"):
                pi.add(self.store, self.file([start(NOW - 9), row]), NOW)
        self.assertEqual(pi.senders(self.store), {})
        # A stored row of an older version of the tool costs that sender's line only.
        pi.write(self.store, "0" * 12, [start(NOW - 9), dict(rip(NOW, 4), kills="x")])
        pi.add(self.store, self.file([start(NOW - 5), rip(NOW, 3)]), NOW)
        lines = pi.report(self.store)
        self.assertEqual((len(lines), lines[0]), (3, "0" * 12 + "  its rows cannot be read"))

    def test_a_file_saved_again_with_a_byte_order_mark(self):
        path = self.file([start(NOW)])
        with open(path, "rb") as fh:
            data = fh.read()
        with open(path, "wb") as fh:
            fh.write(b"\xef\xbb\xbf" + data)
        self.assertEqual(len(pi.read_file(path, NOW)[0]), 1)

    def test_each_class_of_the_game(self):
        for name in ("Golden Dragon", "Red Dragon", "Earth Elemental", "Fire Lord", "Runewarden", "Unnamable"):
            self.assertEqual(pi.known_class(name), name)
        for name in ("Gold Dragon", "Someone", "Runewarden Someone", 5, None):
            self.assertIsNone(pi.known_class(name))

    def test_a_file_of_the_shipped_levi_share_comes_in_whole(self):
        lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        base = "/".join((pi.ROOT.replace(os.sep, "/"), "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/"))
        lua.execute("""function getMudletHomeDir() return "P" end function registerAnonymousEventHandler() return 1 end
            function killAnonymousEventHandler() end function tempTimer() return 1 end
            ataxia = { settings = {}, mnemosyne = { knownBoon = function() return true end } } ataxiaTemp = {} gmcp = {}""")
        for name in ("053_Fight_Share.lua", "061_Share_Data.lua"):
            lua.execute("dofile('%s')" % (base + name))
        rows = lua.eval("""(function(t) local out = {}
            for _, r in ipairs({ { e = "open", ver = "x", name = "Someone" }, { e = "start", paused = false, who = { class = "Golden Dragon", lvl = 101.5, mhp = 9000 } },
              { e = "status", n = 5, affixes = { "Prey" }, lives = 3, run = 12 }, { e = "offer", n = 5, at = 5, b = { { "Acrobat", "common" } } },
              { e = "claim", n = 5, at = 5, b = "Acrobat", ok = true }, { e = "held", n = 5, b = { { "Acrobat", 1, "common" } } },
              { e = "rip", n = 5, sec = 90.5, nk = 8, minhp = 70, kills = { ["fire wyrm"] = 2 }, hit = { { "fire wyrm", "fire", 3, 900, 400 } }, aff = {}, dodge = {} },
              { e = "death", n = 6, lives = 2, killer = "a fire wyrm", den = { ["fire wyrm"] = 2 }, hits = { { -2, 900, "fire", "fire wyrm", "x" } }, tac = { { -5, "a", "b" } } },
              { e = "left", n = 6 }, { e = "end", n = 6, threads = 20 } }) do
              r.t = t + #out + 0.123; out[#out + 1] = ataxiaFightShare.enc(ataxiaShare.clean(r)) end
            return table.concat(out, string.char(10)) end)(%d)""" % (NOW - 100))
        got, dropped, _ = pi.read_file(self.file(rows.split("\n")), NOW)
        self.assertEqual((len(got), dropped), (10, 0))
        self.assertNotIn("Someone", json.dumps(got))
        pi.add(self.store, self.file(rows.split("\n")), NOW)
        self.assertIn("1 wades, deepest ripple 6, 1 deaths  (Golden Dragon 1)", pi.report(self.store)[0])

    def test_a_whole_file_is_refused(self):
        many = [start(NOW)] + ["junk"] * 5 + [rip(NOW, 3)] * 5
        for rows, head in ((many, None), ([rip(NOW, 3)], None), ([start(NOW)], {"e": "share", "v": 2}), ([start(NOW)], {"e": "open", "v": 1})):
            with self.assertRaises(pi.Refused):
                pi.read_file(self.file(rows, head), NOW)
        big, pi.MAX_BYTES = pi.MAX_BYTES, 50
        try:
            with self.assertRaisesRegex(pi.Refused, "larger than"):
                pi.read_file(self.file([start(NOW)]), NOW)
        finally:
            pi.MAX_BYTES = big

    def test_the_next_file_of_a_sender_adds_only_its_new_rows(self):
        first = [start(NOW - 900), rip(NOW - 800, 1), rip(NOW - 800, 1), rip(NOW - 700, 2)]
        one = pi.add(self.store, self.file(first), NOW)
        self.assertEqual(one[1:], (4, 0, True))                    # two equal rows are two rows
        self.assertEqual(pi.add(self.store, self.file(first), NOW), (one[0], 0, 0, False))
        # We hold two equal rows and the file has three: one is new.
        self.assertEqual(pi.add(self.store, self.file(first + [rip(NOW - 800, 1)]), NOW)[1], 1)
        # A denizen that was "?" has a name in the next file: the same row.
        self.assertEqual(pi.add(self.store, self.file([start(NOW - 900), rip(NOW - 700, 2, boss="Beck")]), NOW)[1], 0)
        # A later version writes one field more into the start row: still the same sender.
        again = pi.add(self.store, self.file([start(NOW - 900, coin=1)] + first[1:] + [start(NOW - 90), rip(NOW, 9)]), NOW)
        self.assertEqual((again[0], again[1], again[3]), (one[0], 2, False))
        other = pi.add(self.store, self.file([start(NOW - 5), rip(NOW, 3)]), NOW)
        self.assertNotEqual(other[0], one[0])
        self.assertTrue(other[3])
        lines = pi.report(self.store)
        self.assertEqual(len(lines), 3)
        self.assertTrue(any("deepest ripple 9, 0 deaths  (Serpent 2)" in x for x in lines), lines)

    def test_the_random_number_ties_files_that_share_no_row(self):
        def head(number):
            return {"e": "share", "v": 1, "ver": "4.7.843", "files": 1, "id": number}
        a, b = "0123456789ab", "ba9876543210"
        one = pi.add(self.store, self.file([start(NOW - 900)], head(a)), NOW)[0]
        self.assertEqual(pi.add(self.store, self.file([start(NOW - 90)], head(a)), NOW), (one, 1, 0, False))
        self.assertNotEqual(pi.add(self.store, self.file([start(NOW - 80)], head(b)), NOW)[0], one)
        # `levi share off` and on again: a new number, but a row that we have. Both numbers are this sender's from then on.
        c = "c" * 12
        self.assertEqual(pi.add(self.store, self.file([start(NOW - 90)], head(c)), NOW), (one, 0, 0, False))
        self.assertEqual(pi.add(self.store, self.file([start(NOW - 70)], head(c)), NOW)[0], one)
        self.assertEqual(pi.add(self.store, self.file([start(NOW - 60)], head(a)), NOW)[0], one)
        # The number of one sender and a row of another: a person looks at it.
        with self.assertRaisesRegex(pi.Refused, "matches 2 senders"):
            pi.add(self.store, self.file([start(NOW - 80)], head(a)), NOW)
        # A broken list of numbers stops nobody: the rows still tell who it is.
        for broken in ("", "[", "null", "5"):
            with open(os.path.join(self.store, one, "numbers.json"), "w", encoding="utf-8") as fh:
                fh.write(broken)
            self.assertEqual(pi.add(self.store, self.file([start(NOW - 90)], head(a)), NOW), (one, 0, 0, False), broken)
        self.assertEqual(pi.numbers(self.store, one), [a])
        # What is no such number is no number, and it ties nothing.
        for i, wrong in enumerate(("../../x", "0123456789AB", 5, ["a"], a + "\n", None)):
            for t in (NOW - 50 + i, NOW - 40 + i):
                self.assertTrue(pi.add(self.store, self.file([start(t)], head(wrong)), NOW)[3], wrong)

    def test_no_text_of_a_file_is_printed(self):
        path = self.file(["Someone says, hello"] * 9, name="Someone.txt")
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            code = pi.main(["--store", self.store, "add", path, os.path.join(self.tmp.name, "none.txt")])
        self.assertEqual(code, 1)
        self.assertNotIn("Someone", out.getvalue())
        self.assertEqual(out.getvalue().count("REFUSED"), 2)


if __name__ == "__main__":
    unittest.main()
