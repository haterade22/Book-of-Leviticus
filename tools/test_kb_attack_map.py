"""Tests for tools/kb_attack_map.py: the line -> ability index, the grades, the class inference and the --check gate.

Fixtures only: no test reads kb/raw/logs. The game lines below are copied from the filed logs named beside each one.

    python -B tools/test_kb_attack_map.py
"""
import os
import re
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_attack_map as am  # noqa: E402

SENTINEL_GRAB = """--[[mudlet
type: trigger
name: Sentinel Class Grab
hierarchy:
- Levi_Ataxia
- Determine Class
attributes:
  isActive: 'yes'
patterns:
- pattern: ^(\\w+) cocks back \\w+ arm and throws .+ at your
  type: 1
- pattern: ^(\\w+) swiftly sweeps your feet out from beneath you with
  type: 1
]]--

classDetect.setAttackerClass(matches[2], "Sentinel")
"""
# A class folder with no setAttackerClass: only a pattern where the actor acts on us counts.
PRIEST_FOLDER = """--[[mudlet
type: trigger
name: Priest Smite
hierarchy:
- Levi_Ataxia
- attacks
patterns:
- pattern: ^(\\w+) utters a prayer and smites your (.+) with
  type: 1
- pattern: ^(\\w+) suddenly appears tired
  type: 1
]]--
echo("x")
"""
KNIGHT = """--[[mudlet
type: trigger
name: Knight DWC Class Grab
hierarchy:
- Determine Class
patterns:
- pattern: ^(\\w+) swings .+ at you with all (?:his|her) might
  type: 1
]]--
classDetect.setAttackerClass(attacker, knownClass)
"""


def captured_index(tmp):
    os.makedirs(os.path.join(tmp, "determine_class"))
    os.makedirs(os.path.join(tmp, "priest"))
    for rel_path, text in (("determine_class/022_Sentinel_Class_Grab.lua", SENTINEL_GRAB),
                           ("priest/009_Priest_Smite.lua", PRIEST_FOLDER),
                           ("determine_class/011_Knight_DWC_Class_Grab.lua", KNIGHT)):
        with open(os.path.join(tmp, rel_path), "w", encoding="utf-8") as fh:
            fh.write(text)
    return am.load_captured(tmp)


class TestIndex(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.captured, self.census = captured_index(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_trigger_classes(self):
        by_class = {tuple(e["classes"]): e for e in self.captured}
        self.assertIn(("Sentinel",), by_class)
        self.assertIn(("Priest",), by_class)
        self.assertIn(tuple(sorted(am.KNIGHTS)), by_class)
        self.assertEqual(by_class[("Sentinel",)]["ability"], "(class signature)")
        self.assertEqual(by_class[("Priest",)]["ability"], "Smite")

    def test_reaction_pattern_in_class_folder_is_skipped(self):
        # "^(\w+) suddenly appears tired" is OUR target reacting to OUR attack: it must not vote for the folder's class.
        self.assertFalse(any("appears tired" in e["rx"].pattern for e in self.captured))
        self.assertEqual(self.census["skipped (not actor-on-us)"], 1)

    def test_grades(self):
        idx = am.Index(source=[], captured=self.captured, names={
            "gouge": [("NAME", ("Sentinel",), "Gouge", "kb/raw/abadmin/skirmishing_gouge_1.txt:1")]})
        # 0qM6svmi:4551
        g, c = idx.match("Haeron cocks back his arm and throws an Axe of Gaian Fury at your left arm.", "Haeron")
        self.assertEqual((g, c[0]["classes"]), ("MEDIUM", ["Sentinel"]))
        # A pattern of four knight classes names several classes: LOW.
        g, _ = idx.match("Voth swings a broadsword at you with all his might.", "Voth")
        self.assertEqual(g, "LOW")
        # 0qM6svmi:8675, no captured pattern: the ability name as a word is LOW.
        g, c = idx.match("Haeron viciously gouges your left leg with a Stormspear.", "Haeron")
        self.assertEqual((g, c[0]["tier"], c[0]["ability"]), ("LOW", "NAME", "Gouge"))
        g, c = idx.match("Haeron lashes out wildly at you with a Stormspear.", "Haeron")
        self.assertEqual((g, c), ("UNKNOWN", []))

    def test_generic_text_demotes_a_class_pattern(self):
        # The real line (Vr.NkCGD row 69) matches the Pariah grab `^(\w+) raises \w+ right hand, and snaps \w+ fingers`.
        log = os.path.join(am.LOGS, "2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt")
        if os.path.exists(log):
            with open(log, encoding="utf-8") as fh:
                self.assertEqual(fh.read().split("\n")[68].strip(), am.GENERIC_SAMPLES[0][0])
        rx = re.compile(r"^(\w+) raises \w+ right hand, and snaps \w+ fingers")
        entry = {"tier": "CAPTURED", "classes": ["Pariah"], "ability": "(class signature)", "origin": "p.lua:40",
                 "rx": rx, "lit": "right hand", "demoted": "a gesture"}
        idx = am.Index(source=[], captured=[entry], names={})
        g, c = idx.match("Talo raises his right hand, and snaps his fingers.", "Talo")
        self.assertEqual((g, c[0]["ability"]), ("LOW", "(demoted: class only)"))

    def test_captured_pattern_must_name_the_actor(self):
        idx = am.Index(source=[], captured=self.captured, names={})
        # The pattern's group is Zed, the line's actor is Haeron: not his attack.
        g, _ = idx.match("Zed cocks back his arm and throws an axe at your left arm.", "Haeron")
        self.assertEqual(g, "UNKNOWN")

    def test_source_unique_is_high_shared_is_medium(self):
        one = {"tier": "SOURCE", "classes": ["Bard"], "ability": "Slith", "origin": "x:1",
               "rx": re.compile(r"^(\w+) finishes the tale\.$"), "lit": ""}
        two = dict(one, ability="Other")
        idx = am.Index(source=[one], captured=[], names={})
        self.assertEqual(idx.match("Salisa finishes the tale.", "Salisa")[0], "HIGH")
        idx = am.Index(source=[one, two], captured=[], names={})
        self.assertEqual(idx.match("Salisa finishes the tale.", "Salisa")[0], "MEDIUM")
        idx = am.Index(source=[one, dict(two, classes=["Priest"])], captured=[], names={})
        self.assertEqual(idx.match("Salisa finishes the tale.", "Salisa")[0], "LOW")


class TestCommands(unittest.TestCase):
    """MIND SAPIENCE shows the opponent's typed command (Mystor's logs, `--> Agathon: quash Mystor`)."""

    def setUp(self):
        self.saved = set(am.GENERAL_KEYS)
        am.GENERAL_KEYS.clear()
        am.GENERAL_KEYS.add(("RESTORE",))
        self.idx = am.Index(source=[], captured=[], names={})
        src = lambda cls, ab, dispatch=False: {"tier": "SOURCE", "classes": [cls], "ability": ab,  # noqa: E731
                                               "record": ab, "dispatch": dispatch, "origin": "f"}
        self.idx.commands = {("QUASH",): [src("Infernal", "Quash")],
                             ("DSL",): [dict(src("Infernal", "Duality"), classes=list(am.KNIGHTS))],
                             ("DAEGGER", "HUNT"): [src("Apostate", "Hunt")],
                             ("RESTORE",): [src("Monk", "Restoration")],
                             ("INVOKE",): [src("Occultist", "Invoke", dispatch=True)],
                             ("CHRONO", "LOOP"): [src("Depthswalker", "Loop")]}

    def tearDown(self):
        am.GENERAL_KEYS.clear()
        am.GENERAL_KEYS.update(self.saved)

    def test_commands(self):
        self.assertEqual(self.idx.command("quash Mystor")[0], "HIGH")
        self.assertEqual(self.idx.command("daegger hunt Mystor")[0], "HIGH")
        self.assertEqual(self.idx.command("dsl Mystor")[0], "LOW")        # one ability, four classes
        self.assertEqual(self.idx.command("restore")[0], "generic")       # Survival has RESTORE too
        self.assertEqual(self.idx.command("stand")[0], "generic")
        self.assertEqual(self.idx.command("frobnicate Mystor")[0], "UNKNOWN")
        # A dispatcher head (INVOKE <ability>) proves the class, not the ability.
        g, c = self.idx.command("invoke pentagram Mystor")
        self.assertEqual(g, "MEDIUM")
        self.assertTrue(c[0]["ability"].startswith("(class only"))
        # No shorter fallback: CHRONO alone is no head, so an unknown CHRONO word is UNKNOWN, never Loop.
        self.assertEqual(self.idx.command("chrono frobnicate")[0], "UNKNOWN")

    def test_real_sapience_line_and_record(self):
        # EveP2TVe row 56 is `--> Belaziel: chrono assert`; record 2422 (Loop) lists CHRONO ASSERT as its second syntax.
        log = os.path.join(am.LOGS, "2026-10-11_mystor_shikudo-vs-depthswalker_loss_EveP2TVe.txt")
        loop = os.path.join(am.P_ABADMIN, "aeonics_loop_2422.txt")
        if not (os.path.exists(log) and os.path.exists(am.P_ABADMIN_JSON) and os.path.exists(loop)):
            self.skipTest("kb/raw not present")
        with open(log, encoding="utf-8") as fh:
            row = fh.read().split("\n")[55].strip()
        m = am.SAPIENCE.match(row)
        self.assertEqual(m.group(1), "Belaziel")
        am.GENERAL_KEYS.clear()
        idx = am.Index(source=[], captured=[], names={})
        idx.commands = am.load_commands()
        g, c = idx.command(m.group(2))
        self.assertEqual((g, c[0]["ability"], c[0]["classes"]), ("HIGH", "Loop [CHRONO ASSERT]", ["Depthswalker"]))
        with open(loop, encoding="utf-8") as fh:
            self.assertIn("CHRONO ASSERT", fh.read())

    def test_syntax_keys(self):
        self.assertEqual(am.syntax_keys("DSL|DOUBLESLASH <target> [limb] [venom1]"), [("DSL",), ("DOUBLESLASH",)])
        self.assertEqual(am.syntax_keys("CAST MUDSLIDE AT <target>"), [("CAST", "MUDSLIDE", "AT")])
        self.assertEqual(am.syntax_keys("CHRONO MEMORY / CHRONO RETURN"), [("CHRONO", "MEMORY"), ("CHRONO", "RETURN")])


class TestLines(unittest.TestCase):
    NAMES = {"Haeron", "Atalkez", "Agathon", "Salisa"}

    def test_actor(self):
        f = lambda t: am.actor_of(t, self.NAMES)  # noqa: E731
        self.assertEqual(f("Turning with the motion of his strike, Haeron comes back around to slam the haft."), "Haeron")
        self.assertEqual(f("Salisa's paean slams into you with all the weight of history's greatest triumphs."), "Salisa")
        self.assertEqual(f("With a flourish of an oceanic rapier wreathed in an azurite storm Salisa steps in close."),
                         "Salisa")
        # Sm5kTj7i:732: Haeron is the object, the mace is Atalkez's but follows "by".
        self.assertIsNone(f("A dark bolt of energy erupts from the mace held by Atalkez, afflicting Haeron with a chastening magic."))
        # LcJC-rJ5:570 and :868: OUR attack landing on him is not his act.
        self.assertIsNone(f("The staff connects to the side of Agathon's head with a resounding crack."))
        self.assertIsNone(f("The breath of Agathon leaves him in an explosive gasp as the end of the staff smashes home."))
        self.assertIsNone(f("You slash Haeron."))

    def test_read_log_joins_wraps_not_tables(self):
        rows = ["6280h, 6685m cexkdb-",
                "Haeron the Unyielding, Nature's Blade is here, a mask of lifevision beneath the raised hood of a",
                "miner's cloak laden with silver beads.",
                "Citizen                                                   Rank CT  Class",
                "Holocaust King Aegoth Aristata, the Dread Hand              6  On  Magi",
                "Legendary 'SB' Sprucebruce, Jagganeth of His Legion         3  On  Apostate",
                "[Curing]: SMOKE MALACHITE",
                "Atalkez stands up."]
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "x.txt")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("\n".join(rows) + "\n")
            _, lines = am.read_log(path)
        texts = [t for _, t in lines]
        self.assertIn("Haeron the Unyielding, Nature's Blade is here, a mask of lifevision beneath the raised hood of a "
                      "miner's cloak laden with silver beads.", texts)
        self.assertIn(rows[4], texts)
        self.assertIn(rows[5], texts)
        self.assertNotIn("[Curing]: SMOKE MALACHITE", texts)
        stated = am.stated_classes(lines, {"Aegoth"})
        self.assertEqual(stated["Aegoth"], [(5, "Magi")])
        self.assertEqual(stated["Sprucebruce"], [(6, "Apostate")])

    def test_read_ours(self):
        rows = ["# LEVI fight log | version 4.7.554 | started 2026-12-02 10:59:32 | opponent Aegoth | our class Magi"
                " | attacked by Magi | rounds raw",
                "10:59:32.752 | Aegoth weaves fire and earth in a complex pattern.",
                "10:59:32.752 +tar brokenleftleg",
                "10:59:32.753 > pt Ryssa: Resonance Earth"]
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "x.log")
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("\n".join(rows) + "\n")
            meta, lines = am.read_log(path)
        self.assertEqual((meta["opponent"], meta["attacked_by"]), ("Aegoth", "Magi"))
        self.assertEqual(lines, [(2, "Aegoth weaves fire and earth in a complex pattern.")])


def rec(row, grade, classes, origin="o", ability="a"):
    return {"row": row, "grade": grade, "text": "t",
            "cands": [{"tier": "CAPTURED", "classes": classes, "ability": ability, "origin": origin}] if classes else []}


class TestInfer(unittest.TestCase):
    def test_high_beats_any_number_of_low(self):
        lines = [rec(1, "HIGH", ["Infernal"]), rec(2, "HIGH", ["Infernal"])] + [rec(i, "LOW", ["Monk"]) for i in range(3, 40)]
        inf = am.infer(lines, None, None)
        self.assertEqual((inf["class"], inf["confidence"]), ("Infernal", "HIGH"))

    def test_high_floor(self):
        one = [rec(1, "HIGH", ["Infernal"])]
        self.assertEqual(am.infer(one, None, None)["confidence"], "MEDIUM")          # under the floor
        agree = one + [rec(2, "MEDIUM", ["Infernal"])]
        self.assertEqual(am.infer(agree, None, None)["confidence"], "HIGH")
        against = one + [rec(i, "MEDIUM", ["Priest"], origin="p%d" % i) for i in range(2, 5)]
        inf = am.infer(against, None, None)
        self.assertEqual((inf["confidence"], inf["class"]), ("CONFLICT", "Infernal|Priest"))
        self.assertEqual(am.verdict("Priest", inf), "CONTESTED")
        two = [rec(1, "HIGH", ["Infernal"]), rec(2, "HIGH", ["Infernal"]),
               rec(3, "HIGH", ["Priest"]), rec(4, "HIGH", ["Priest"])]
        self.assertEqual(am.infer(two, None, None)["confidence"], "CONFLICT")

    def test_medium_needs_two_patterns(self):
        one = [rec(i, "MEDIUM", ["Sentinel"], origin="a.lua:1") for i in range(10)]
        self.assertEqual(am.infer(one, None, None)["confidence"], "LOW")
        two = one + [rec(20, "MEDIUM", ["Sentinel"], origin="a.lua:2")]
        self.assertEqual(am.infer(two, None, None)["confidence"], "MEDIUM")

    def test_only_low(self):
        inf = am.infer([rec(1, "LOW", ["Druid", "Sentinel"])], None, None)
        self.assertEqual(inf["confidence"], "LOW")
        self.assertEqual(am.infer([rec(1, "UNKNOWN", [])], None, None)["confidence"], "UNKNOWN")

    def test_stated_is_time_local(self):
        # Ab~4gsWF: Aegoth's rows say Magi (151), Apostate (772), Shaman (915).
        stated = [(151, "Magi"), (772, "Apostate"), (915, "Shaman")]
        inf = am.infer([rec(800, "LOW", ["Monk"]), rec(810, "LOW", ["Monk"])], stated, None)
        self.assertEqual((inf["class"], inf["confidence"]), ("Apostate", "HIGH"))
        self.assertIn("CHANGES", inf["why"])

    def test_verdict(self):
        self.assertEqual(am.verdict("Sentinel", {"class": "Sentinel", "confidence": "MEDIUM"}), "AGREE")
        self.assertEqual(am.verdict("Sentinel", {"class": "Sentinel", "confidence": "LOW"}), "AGREE-LOW")
        self.assertEqual(am.verdict("Shaman", {"class": "Apostate", "confidence": "HIGH"}), "CONFLICT")
        self.assertEqual(am.verdict("Shaman", {"class": "Druid", "confidence": "LOW"}), "DISAGREE-LOW")
        self.assertEqual(am.verdict("Shaman", {"class": None, "confidence": "UNKNOWN"}), "UNSUPPORTED")

    def test_filename_claims(self):
        self.assertEqual(am.filename_claims("2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi"),
                         ("Tabethys", "Infernal", "Sentinel"))
        self.assertEqual(am.filename_claims("2026-10-11_mystor_shikudo-vs-infernal-dwc_win_FceAmb0o")[2], "Infernal")
        self.assertEqual(am.filename_claims("2026-12-16_tabethys_magi-vs-misadventure_loss_x")[2], None)


QUOTE_OR_CHANNEL = re.compile(r'["\u201c\u201d]|\([A-Z][\w ]{0,30}\):')


def strings(obj):
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, dict):
        for k, v in obj.items():
            yield k
            yield from strings(v)
    elif isinstance(obj, list):
        for v in obj:
            yield from strings(v)


class TestAbadminHistory(unittest.TestCase):
    """An ABADMIN record the game changed is filed again with a date; only the newest file of an id is read
    (kb/raw/abadmin/README.md). Ids 3293-3296 were empty slots and hold new abilities since 2026-12-16."""

    def test_only_the_record_in_force_names_an_ability(self):
        old = "Ability: Gouge (Record #1)\nAssociated skill: Skirmishing\nAbfile:\nOld text.\nUseable on: none\n"
        new = old.replace("Gouge", "Gorge")
        with tempfile.TemporaryDirectory() as tmp:
            for name, text in (("skirmishing_gouge_1.txt", old), ("skirmishing_gorge_1@2026-12-16.txt", new)):
                with open(os.path.join(tmp, name), "w", encoding="utf-8") as fh:
                    fh.write(text)
            names = am.ability_names(abadmin_dir=tmp, wiki=os.path.join(tmp, "none.json"))
            entries, fields = am.load_source(dirs=(tmp,))
        self.assertIn("gorge", names)
        self.assertNotIn("gouge", names)
        self.assertEqual((entries, fields["Ability"]), ([], 1))  # the old file is not read


class TestPrivacy(unittest.TestCase):
    """Other players' words never reach git: no output holds a quote mark or a channel prefix."""

    def test_chat_is_skipped_and_no_words_are_stored(self):
        with tempfile.TemporaryDirectory() as tmp:
            log = os.path.join(tmp, "2026-12-16_tabethys_infernal-vs-sentinel_loss_abc123XY.txt")
            with open(log, "w", encoding="utf-8") as fh:
                fh.write("\n".join([
                    "Haeron cocks back his arm and throws an Axe of Gaian Fury at your left arm.",
                    "(Party): Haeron says, \"Zorblax secret plan.\"",
                    "(Holocaust Inc): Haeron says, \"Zorblax again.\"",
                    "Haeron says, \"Zorblax in the room.\"",
                    "Haeron grins and whispers to you, \"Zorblax.\"",
                    "Haeron tells you, \"Zorblax tell.\"",
                    "A wolf snarls at Haeron.",
                    "Haeron lashes out wildly at you with a Stormspear.",
                    "Haeron lashes out wildly at you with a Stormspear."]) + "\n")
            trig = os.path.join(tmp, "trig")
            os.makedirs(trig)
            idx = am.Index(source=[], captured=captured_index(trig)[0], names={})
            files, maps = am.build_all(idx, [log])
            m = maps[am.out_name(log)]
            self.assertEqual(m["counts"]["chat"], 5)
            self.assertEqual(m["counts"]["MEDIUM"], 1)
            for name, text in files.items():
                self.assertNotIn("Zorblax", text, name)
                self.assertNotIn("Stormspear", text, name)
            for s in strings(m):
                self.assertIsNone(QUOTE_OR_CHANNEL.search(s), s)
            self.assertIsNone(QUOTE_OR_CHANNEL.search(files["README.md"]))

    def test_committed_outputs_hold_no_words(self):
        """The generated files in kb/combat/attack-map: no quote mark, no channel prefix, no line text."""
        import glob
        import json
        paths = sorted(glob.glob(os.path.join(am.OUT, "*.json")))
        if not paths:
            self.skipTest("no outputs")
        for path in paths:
            with open(path, encoding="utf-8") as fh:
                data = json.load(fh)
            for s in strings(data):
                self.assertIsNone(QUOTE_OR_CHANNEL.search(s), "%s: %s" % (os.path.basename(path), s))
            for line in data["lines"]:
                self.assertEqual(len(line), 4, os.path.basename(path))
        with open(os.path.join(am.OUT, "README.md"), encoding="utf-8") as fh:
            self.assertIsNone(QUOTE_OR_CHANNEL.search(fh.read()))


class TestEndToEnd(unittest.TestCase):
    def test_map_and_check(self):
        with tempfile.TemporaryDirectory() as tmp:
            trig = os.path.join(tmp, "trig")
            os.makedirs(trig)
            captured, _ = captured_index(trig)
            idx = am.Index(source=[], captured=captured, names={})
            log = os.path.join(tmp, "2026-12-16_tabethys_infernal-vs-shaman_loss_abc123XY.txt")
            with open(log, "w", encoding="utf-8") as fh:
                fh.write("\n".join([
                    "Haeron cocks back his arm and throws an Axe of Gaian Fury at your left arm.",
                    "6280h, 6685m cexkdb-",
                    "Haeron swiftly sweeps your feet out from beneath you with a Stormspear before driving it in.",
                    "Haeron arrives from the south.",
                    "Haeron lashes out wildly at you with a Stormspear.",
                    "You slash at Haeron."]) + "\n")
            m = am.map_log(log, idx)
            self.assertEqual(m["counts"]["MEDIUM"], 2)
            self.assertEqual(m["counts"]["UNKNOWN"], 1)
            self.assertEqual(m["counts"]["generic"], 1)
            a = m["actors"][0]
            self.assertEqual((a["name"], a["inferred"]["class"], a["inferred"]["confidence"]),
                             ("Haeron", "Sentinel", "MEDIUM"))
            self.assertEqual(a["claims"][0]["verdict"], "CONFLICT")   # the file name says Shaman
            out = os.path.join(tmp, "out")
            files, _ = am.build_all(idx, [log])
            self.assertTrue(any("missing" in b for b in am.check(files, out)))
            am.write(files, out)
            self.assertEqual(am.check(files, out), [])
            with open(os.path.join(out, am.out_name(log)), "a", encoding="utf-8") as fh:
                fh.write(" ")
            self.assertTrue(any("stale" in b for b in am.check(files, out)))
            self.assertIn("CONFLICT", files["README.md"])


if __name__ == "__main__":
    result = unittest.main(exit=False, verbosity=1).result
    sys.exit(0 if result.wasSuccessful() else 1)
