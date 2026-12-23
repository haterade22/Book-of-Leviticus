"""Tests for tools/chat_filter.py, tools/check_chat_in_raw.py and the filing step of tools/fightlog_import.py.

The chat cases are those of src_new/tests/test_fight_share.lua (the Share cleaner's), so the two filters stay in step.
    python -B tools/test_chat_filter.py
"""
import importlib.util
import os
import tempfile
import unittest

import chat_filter as cf
import check_chat_in_raw as gate

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("fightlog_import", os.path.join(HERE, "fightlog_import.py"))
fli = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fli)

HEAD = ["# LEVI fight log | version 4.7.450 | started 2026-10-27 11:27:17 | opponent X | our class Monk | attacked by Magi",
        "# rows: <time> <kind> <text>. kinds: | line, P prompt, > we sent"]


def rows(texts, kind="|"):
    return ["10:00:%02d.000 %s %s" % (i + 1, kind, x) for i, x in enumerate(texts)]


def kept(texts, kind="|"):
    return cf.filter_lines(rows(texts, kind))[0]


def dropped(text):
    return len(kept([text])) == 0


CHAT = [  # the CHAT list of test_fight_share.lua
    '(Party): You say, "Sadey: Resonance Earth (broken right leg)."',
    '(Party): Dame Sadey says, "SECRETPARTY call"',
    'Zorvek tells you, "SECRETTELL meet me"',
    'You tell Zorvek, "SECRETTELL2 ok"',
    '(City): Someone shouts, "SECRETCITY hello"',
    '(Web): Another says, "SECRETWEB hi"',
    'You say, "SECRETSAY words"',
    "(Order): Mara asks, SECRETORDER where",
]


class Rules(unittest.TestCase):
    def test_channels_tells_says_go(self):
        for t in CHAT:
            self.assertTrue(dropped(t), t)

    def test_clean_cases_of_the_lua_suite(self):
        texts = ["Agathon bites you.", "(Clan): Mara: hi", "(Web): x", "(City): x", "You say, hello", "Mara emotes SECRETEMOTE",
                 "Mara says hello there", "You are afraid.", "Zorvek tells you in a distorted voice,", "words with no quote", "more words"]
        k = kept(texts)
        self.assertEqual([r.split(" ", 2)[2] for r in k], ["Agathon bites you.", "You are afraid."])   # the emote went as the wrapped speaker of the row after it

    def test_words_after_a_comma_go_to_a_prompt(self):
        r = rows(["Zorvek tells you in a distorted voice,", "words with no quote"]) + ["10:00:03.000 P 100h, 100m ex-"] + \
            ["10:00:04.000 | Next game line."]
        self.assertEqual(cf.filter_lines(r)[0], ["10:00:03.000 P 100h, 100m ex-", "10:00:04.000 | Next game line."])

    def test_comma_words_run_comma_max_rows(self):
        texts = ["Zorvek tells you in a distorted voice,"] + ["SECRETC%d more words" % i for i in range(cf.COMMA_MAX)] + ["A plain game line."]
        self.assertEqual(len(kept(texts)), 1)

    def test_any_quote_goes(self):
        self.assertTrue(dropped('The sign reads "SECRETSIGN".'))
        self.assertEqual(len(kept(['The sign reads "SECRETSIGN".', "A plain line."])), 1)

    def test_open_quote_goes_to_its_close_with_a_prompt_between(self):
        texts = ['Sadey shouts, "SECRETW1'] + ["SECRETW%d words of the long quote" % i for i in range(2, 21)]
        r = rows(texts)
        r.insert(11, "10:00:12.500 P 3900h, 3000m ex-")
        r += ['10:00:40.000 | and the end of it." ', "10:00:41.000 | A plain game line."]
        k = cf.filter_lines(r)[0]
        self.assertEqual(len(k), 2)
        self.assertIn("3900h", k[0])
        self.assertIn("A plain game line.", k[1])

    def test_the_wrapped_speaker_goes(self):
        k = kept(["Dame Ysolde, the old speaker", "whispers to you, SECRETWRAP", "A plain game line."])
        self.assertEqual(len(k), 1)

    def test_a_system_row_is_not_the_speaker(self):
        # as in the Lua, [Curing] rows are gone before the speaker test: the row before the chat row is "Agathon bites you"
        k = kept(["Agathon bites you", "[Curing]: TOUGHNESS", 'Mara says, "hi"'])
        self.assertEqual(len(k), 1)
        self.assertIn("[Curing]: TOUGHNESS", k[0])

    def test_blanks_and_ansi_do_not_hide_a_row(self):
        for t in ["  (Party): Sadey: hold", "\t(City): x", "\x1b[31m(City)\x1b[0m: x", "\xa0 (Clan): x"]:
            self.assertTrue(dropped(t), t)
        self.assertEqual(kept(["\x1b[31m  You are hit.\x1b[0m"]), ["10:00:01.000 | \x1b[31m  You are hit.\x1b[0m"])

    def test_bracket_tags(self):
        for t in ["[Levi] hello", "[LEVI] x", "[V3] x", "[Mnem] x", "[Ada]: hi there", "[Whatever]"]:
            self.assertTrue(dropped(t), t)
        keep = ["[Rage]: +0.2. Total: 0.2", "[Type MORE if you wish to continue reading. (50% shown)]", "[File continued via MORE]",
                "[System]: Running queued free command: E", "[Curing]: SIP HEALTH"]
        self.assertEqual(len(kept(keep)), len(keep))

    def test_curly_and_full_width_quotes_and_verbs(self):
        for t in ["He \u2018SECRETQ1\u2019", "She says \uff02SECRETQ2\uff02", "It \uff07SECRETQ3\uff07", "Ficus utters, SECRETQ4",
                  "Ada murmurs something", "Ada hisses at you", "Ada rasps SECRETQ5"]:
            self.assertTrue(dropped(t), t)

    def test_name_colon_words(self):
        for t in ["Ada1: x", "ada: SECRETN1", "Mara.K: x", "Sadey the Bold: hold the gate", "x2: hello", "Sadey: hold the gate"]:
            self.assertTrue(dropped(t), t)
        stay = ["Balance used: 2.0s.", "Slot 10:                 Apostate", "Health lost: 5 (raw).", "Equilibrium used: 3.00s.",
                "Syntax: SKETCH <rune> ON <ground/player>", "3: a crucious paragon (paragon514466)     critical level",
                "Your target is now: Akri (an adventurer)", "You may eat another plant or mineral.", "Agathon bites you."]
        self.assertEqual(len(kept(stay)), len(stay))

    def test_a_prompt_is_never_judged(self):
        self.assertEqual(len(kept(["H: Full, M: High, E: Full, W: High cxkdb-", "3900h, 3000m ex-"], "P")), 2)

    def test_other_kinds_are_not_chat(self):
        r = ["10:00:01.000 > say hello there", "10:00:02.000 +aff asthma", "10:00:03.000 # note: says"]
        self.assertEqual(cf.filter_lines(r)[0], r)

    def test_the_gmcp_mark_drops_the_next_row_and_itself(self):
        r = ["10:00:01.000 | Agathon bites you.", "10:00:02.000 C party", "10:00:02.001 | Resonance earth over the gate.",
             "10:00:03.000 | You are afraid."]
        k, n, rules = cf.filter_lines(r)
        self.assertEqual(k, [r[0], r[3]])
        self.assertEqual(n, 2)
        # a marked prompt row goes too
        k2 = cf.filter_lines(["10:00:01.000 C tell", "10:00:01.001 P 100h ex-", "10:00:02.000 | ok."])[0]
        self.assertEqual(k2, ["10:00:02.000 | ok."])


class Text(unittest.TestCase):
    def log(self, eol):
        body = HEAD + rows(["Agathon bites you.", '(Party): Sadey says, "hold"', "You are afraid."]) + ["10:00:09.000 +aff asthma"]
        return eol.join(body) + eol

    def test_only_rows_go_and_the_header_note_is_added(self):
        for eol in ("\r\n", "\n"):
            text = self.log(eol)
            new, n, _ = cf.filter_text(text)
            self.assertEqual(n, 1)
            old_lines, new_lines = text.split(eol), new.split(eol)
            self.assertEqual(new_lines[2].rstrip("\r"), "# chat rows removed: 1")
            rest = [x for x in new_lines if not x.startswith("# chat rows removed")]
            self.assertEqual(rest, [x for x in old_lines if "Sadey says" not in x])

    def test_a_second_pass_changes_nothing(self):
        new, n, _ = cf.filter_text(self.log("\r\n"))
        again, n2, _ = cf.filter_text(new)
        self.assertEqual(n2, 0)
        self.assertEqual(again, new)

    def test_a_log_with_no_chat_is_byte_identical(self):
        text = "\r\n".join(HEAD + rows(["Agathon bites you."])) + "\r\n"
        self.assertEqual(cf.filter_text(text), (text, 0, {}))

    def test_the_note_keeps_the_log_line_end(self):
        new, _, _ = cf.filter_text(self.log("\r\n"))
        self.assertIn("# chat rows removed: 1\r\n", new)

    def test_the_words_are_never_in_the_output(self):
        new, _, _ = cf.filter_text(self.log("\n"))
        self.assertNotIn("hold", new)


class Gate(unittest.TestCase):
    def test_gate_passes_clean_and_fails_a_seeded_breach(self):
        with tempfile.TemporaryDirectory() as d:
            clean = "\n".join(HEAD + rows(["Agathon bites you."])) + "\n"
            with open(os.path.join(d, "a.log"), "w", newline="") as fh:
                fh.write(clean)
            self.assertEqual(gate.breaches(d), [])
            with open(os.path.join(d, "b.log"), "w", newline="") as fh:
                fh.write(clean + '10:00:05.000 | (Party): Sadey says, "x"\n')
            self.assertEqual(gate.breaches(d), [("b.log", 1)])
            new, _, _ = cf.filter_text(clean + '10:00:05.000 | (Party): Sadey says, "x"\n')
            with open(os.path.join(d, "b.log"), "w", newline="") as fh:
                fh.write(new)
            self.assertEqual(gate.breaches(d), [])


class Importer(unittest.TestCase):
    def test_filed_text_has_no_chat_and_a_count(self):
        with tempfile.TemporaryDirectory() as d:
            src = os.path.join(d, "2026-12-17_100000_X.log")
            with open(src, "w", newline="") as fh:
                fh.write("\n".join(HEAD + rows(["Agathon bites you.", '(Party): Sadey says, "SECRETWORDS"'])) + "\n")
            text, removed = fli.filed_text(src)
            self.assertEqual(removed, 1)
            self.assertNotIn("SECRETWORDS", text)
            self.assertIn("# chat rows removed: 1", text)


if __name__ == "__main__":
    unittest.main()
