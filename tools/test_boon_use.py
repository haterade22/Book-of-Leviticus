#!/usr/bin/env python3
"""Tests of tools/boon_use.py: the gate that every boon of the seed has a row, the row checks, and the two copies."""
import contextlib
import io
import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import boon_use as bu  # noqa: E402

SEED = """M.BOON_SEED = {
  ["Adroit"] = { description = "x" },
  ["Baron's Bro"] = { description = "x" },
}
M.BOON_UNDESCRIBED = {
  "Vigorous", -- "Not A Boon"
}
for _, n in ipairs({
  "Flayer", "Way of The Empty Hand",
}) do SEASON2_NAMES[n] = true end
M.BOON_COMBO = {
  "Adroit",
}
M.BOON_COMBO_RECIPES = {
  ["Roth"] = {
    unlocksFrom = { "A", "B" },
  },
}
"""


def gap(**kw):
    r = {"boon": "Adroit", "kind": "COMMAND", "verdict": "GAP", "loss": "whole", "what": "WHISTLE", "when": "hurt", "cost": "1 s", "worth": "low"}
    r.update(kw)
    return r


class Gate(unittest.TestCase):
    def test_the_names_of_the_seed(self):
        self.assertEqual(bu.seed_names(SEED), {"Adroit", "Baron's Bro", "Vigorous", "Flayer", "Way of The Empty Hand", "Roth"})

    def test_a_boon_with_no_row_fails(self):
        out = bu.problems([gap()], {"Adroit", "Roth"})
        self.assertEqual(len(out), 1)
        self.assertIn("Roth is in 010_Boon_Seed.lua and has no row", out[0])

    def test_each_fault_is_named(self):
        for r, said in ((gap(kind="MAGIC"), "kind must be"), (gap(verdict="PASSIVE"), "cannot have the verdict PASSIVE"), (gap(what="x" * 71), "1 to 70"),
                        (gap(what='a "q"'), "1 to 70"), (gap(loss="some"), "needs loss"), (gap(when=""), "needs loss"), (gap(**{"def": "the Blur"}), "one defence"),
                        (gap(verdict="HANDLED", file="nope.lua", quote="x"), "no file src_new/nope.lua")):
            out = bu.problems([r], set())
            self.assertTrue(any(said in p for p in out), (r, out))
        self.assertTrue(any("second row" in p for p in bu.problems([gap(), gap()], set())))

    def test_a_second_copy_of_a_text_fails(self):
        seed = SEED.replace('  ["Baron\'s Bro"] = { description = "x" },\n', '  ["Bare"] = {\n    rarity = "rare",\n  },\n  ["Long"] = {\n    rarity = "rare",\n    description = \'y\',\n  },\n')
        seed = seed.replace('unlocksFrom = { "A", "B" },', 'unlocksFrom = { "A", "B" },\n    description = "z",')
        self.assertEqual(bu.described(seed), {"Adroit", "Long", "Roth"})
        self.assertIn("a second copy goes stale", bu.problems([gap(text="x")], set(), texts={"Adroit"})[0])
        self.assertEqual(bu.problems([gap(text="x")], set(), texts={"Long"}), [])

    def test_the_gate_itself_fails_for_a_second_copy_and_for_a_seed_that_it_cannot_read(self):
        keep = bu.DATA, bu.SEED
        def said(data=None, seed=None):
            with tempfile.TemporaryDirectory() as d:
                for name, text in (("DATA", data), ("SEED", seed)):
                    if text is not None:
                        path = os.path.join(d, name)
                        with open(path, "w", encoding="utf-8") as f:
                            f.write(text)
                        setattr(bu, name, path)
                out = io.StringIO()
                try:
                    with contextlib.redirect_stdout(out):
                        code = bu.main(["--check"])
                finally:
                    bu.DATA, bu.SEED = keep
                return code, out.getvalue()
        data = json.loads(bu.read(bu.DATA))
        row = next(r for r in data["rows"] if r["boon"] == "Insidious")
        row["text"] = "x"
        code, out = said(data=json.dumps(data))
        self.assertEqual(code, 1)
        self.assertIn("a second copy goes stale", out)
        code, out = said(seed=bu.read(bu.SEED).replace('\n  ["', '\n    ["'))
        self.assertEqual(code, 1)
        self.assertIn("no longer reads the seed", out)
        self.assertEqual(said()[0], 0)

    def test_a_use_whose_words_are_gone_fails(self):
        with tempfile.TemporaryDirectory() as root:
            os.mkdir(os.path.join(root, "src_new"))
            with open(os.path.join(root, "src_new", "a.lua"), "w", encoding="utf-8") as f:
                f.write("if mnemAdroit then send('x') end\n")
            good = gap(verdict="HANDLED", file="a.lua", quote="if mnemAdroit then")
            self.assertEqual(bu.problems([good], set(), root), [])
            self.assertIn("the quote is not in", bu.problems([dict(good, quote="if mnemGone then")], set(), root)[0])

    def test_the_lua_block(self):
        data = {"season": 2, "rows": [gap(), gap(boon="Baron's Bro", loss="part"), {"boon": "Roth", "kind": "BEHAVIOUR", "verdict": "HANDLED"},
                                      {"boon": "Z", "kind": "PASSIVE", "verdict": "UNKNOWN"}]}
        block = bu.lua_block(data)
        self.assertIn('["Adroit"] = "G", ["Baron\'s Bro"] = "g", ["Roth"] = "H", ["Z"] = "T",', block)
        self.assertIn('  ["Adroit"] = "WHISTLE",', block)
        self.assertNotIn('["Roth"] = "', block.split("U.GAP")[1])
        self.assertIn('U.DEF = {\n  ["Adroit"] = "blur",\n}', bu.lua_block({"season": 2, "rows": [gap(**{"def": "blur"})]}))

    def test_the_repository_is_in_step(self):
        self.assertEqual(bu.main(["--check"]), 0)


if __name__ == "__main__":
    unittest.main()
