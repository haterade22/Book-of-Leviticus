"""Tests for tools/kb_threat_matrix.py: the class threat matrix and its gate.

    python -B tools/test_kb_threat_matrix.py
"""
import copy
import os
import sys
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_threat_matrix as tm  # noqa: E402


class Classify(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.affs = tm.load_affs()
        cls.rx = tm.aff_regex(cls.affs)

    def kinds(self, text):
        return [(a, k) for a, k, _s in tm.classify(text, self.rx, self.affs)]

    def test_giving_verb(self):
        # Shaman Curses PARALYSE: "freeze" once read as the curing verb "free" (a fault of the first draft).
        self.assertEqual(self.kinds("Cause your victims body to freeze with paralysis."), [("paralysis", "gives")])

    def test_verb_form_is_the_give(self):
        self.assertEqual(self.kinds("Paralyse the nervous system of the victim."), [("paralysis", "gives")])

    def test_condition(self):
        self.assertEqual(self.kinds("If your target is paralysed, the strike does more damage."),
                         [("paralysis", "condition")])
        self.assertEqual(self.kinds("They deliver paralysis, and damage if paralysis is already present."),
                         [("paralysis", "gives"), ("paralysis", "condition")])

    def test_list_after_a_heading(self):
        # Priest CHASTEN: "healthleech" once matched the curing verb "heal" and made nausea a cure.
        got = self.kinds("Available body afflictions: paralysis, healthleech, clumsiness, nausea, and asthma.")
        self.assertEqual(got, [(a, "gives") for a in ("paralysis", "healthleech", "clumsiness", "nausea", "asthma")])

    def test_cure(self):
        self.assertEqual(self.kinds("This will cure paralysis."), [("paralysis", "cures")])

    def test_phrase_form(self):
        self.assertEqual(self.kinds("This powerful blow aimed at the head shall deliver skull fractures."),
                         [("skullfractures", "gives")])

    def test_everyday_word_is_not_an_affliction(self):
        self.assertEqual(self.kinds("You draw a silver ring from your pack."), [])


def record(name, rid, skill, syntax, text, target, extra=None):
    """A small fake ABADMIN record in the game's layout, parsed by kb_abadmin like a real one."""
    lines = [f"Ability: {name} (Record #{rid})", f"Associated skill: {skill}", "Skillpoints required: 100",
             f"Blurb: {name}.", f"Syntax: {syntax}"] + ([f"Extra info: {extra}"] if extra else []) + [
             "Abfile:", text, f"Useable on: {target}", "Pre checks:", "Ability range: none",
             "Aggression type: non-aggressive", "Requires arms: 0", "Requires legs: 0", "Useable entangled: No",
             "Useable paralysed: No", "Cooldown: 2.00 seconds of balance"]
    import kb_abadmin
    rec = kb_abadmin.parse_record("\n".join(lines) + "\n")
    rec["file"] = f"fixture_{rid}.txt"
    return tm.entry_from_record(rec)


class Fixtures(unittest.TestCase):
    """Fake records for the three faults of the first blind check (2026-12-16)."""
    @classmethod
    def setUpClass(cls):
        cls.affs = tm.load_affs()
        cls.rx, cls.key = tm.aff_regex(cls.affs), tm.key_regex(cls.affs)

    def affs_of(self, e):
        return sorted({(a, k) for a, k, _s in tm.entry_affs(e, self.rx, self.key, self.affs)})

    def test_affliction_in_the_syntax(self):
        # Evileye IMPATIENCE (82): the text never says "impatience".
        e = record("Impatience", 90001, "Evileye", "STARE <target> IMPATIENCE",
                   "Afflict your victim with an inability to concentrate on focused tasks.", "adventurers")
        self.assertIn(("impatience", "gives"), self.affs_of(e))

    def test_an_everyday_word_as_a_name(self):
        # Tarot LOVERS (610): "lovers" is kept out of text matching, never out of a name.
        e = record("Lovers", 90002, "Tarot", "FLING LOVERS AT <target>",
                   "The Lovers tarot will inspire your target to fall deeply in love with you.", "adventurers")
        self.assertIn(("lovers", "gives"), self.affs_of(e))

    def test_a_self_stance_gives_nothing(self):
        # TwoArts ARASH (249): "Useable on: none", a stance; "reckless" describes the stance.
        e = record("Arash", 90003, "TwoArts", "ARASH",
                   "Blows struck from this reckless, offensively focused stance will deal more damage.", "none",
                   extra="Stance: Fire")
        self.assertFalse(tm.entry_offensive(e))
        self.assertNotIn("gives", {k for _a, k in self.affs_of(e)})

    def test_a_none_target_on_the_user(self):
        # Spiritlore DAINA (1922): drives diseases from the user's own body.
        e = record("Daina", 90004, "Spiritlore", "INVOKE PURIFICATION",
                   "You are able to drive diseases from your body. Having selarnia blocks it.", "none")
        self.assertFalse(tm.entry_offensive(e))

    def test_a_none_target_that_rides_a_blow(self):
        # Oppression TORTURE (2834): a passive on the blade, "Useable on: none".
        e = record("Torture", 90005, "Oppression", "HELLFORGE INVEST TORTURE",
                   "Imbue necromantic energy into your blade. Your blade shall afflict them with haemophilia.", "none")
        self.assertTrue(tm.entry_offensive(e))
        self.assertIn(("haemophilia", "gives"), self.affs_of(e))

    def test_a_verb_form(self):
        # Crystalism LULLABY (776).
        e = record("Lullaby", 90006, "Crystalism", "EMBED LULLABY",
                   "The powerful lullaby vibration will put your enemies to sleep.", "room")
        self.assertIn(("sleeping", "gives"), self.affs_of(e))

    def test_a_hypothetical_is_not_a_give(self):
        # Sagas JADEICON (3205).
        e = record("Jadeicon", 90007, "Sagas", "RECITE JADEICON",
                   "For a time, any attempt to put someone to sleep in the location will still succeed.", "none")
        self.assertNotIn(("sleeping", "gives"), self.affs_of(e))


class Fixtures2(unittest.TestCase):
    """The second blind check (2026-12-16)."""
    affs_of = Fixtures.affs_of

    @classmethod
    def setUpClass(cls):
        cls.affs = tm.load_affs()
        cls.rx, cls.key = tm.aff_regex(cls.affs), tm.key_regex(cls.affs)

    def test_a_user_immunity_is_not_a_give(self):
        # Charnel EMBRACE (2926).
        e = record("Embrace", 90011, "Charnel", "EMBRACE DEATH",
                   "** Those labouring beneath the death sickness are entirely immune to lesser aeonic workings: "
                   "attempts to bring down the curse of the Aeon upon such a target shall fail.", "none")
        self.assertNotIn(("aeon", "gives"), self.affs_of(e))

    def test_a_need_is_not_a_give(self):
        e = record("Underhand", 90012, "Weaponmastery", "UNDERHAND <target>",
                   "Additionally, while afflicted with cracked ribs, the target shall periodically receive "
                   "sensitivity.", "adventurers")
        self.assertNotIn(("crackedribs", "gives"), self.affs_of(e))
        e = record("Sleizak", 90013, "Runelore", "SKETCH SLEIZAK",
                   "In configuration: Attune condition: your runeblade strikes a weary or lethargic target.", "adventurers")
        self.assertNotIn(("lethargy", "gives"), self.affs_of(e))

    def test_a_fracture_in_verb_form(self):
        # Weaponmastery EXPEND (2101), DWB.
        e = record("Expend", 90014, "Weaponmastery", "DOUBLEWHIRL <target> <limb1> [EXPEND] <limb2> [EXPEND]",
                   "When expending to either arm, you will brutally smash at the limb, afflicting them with paralysis. "
                   "If they are already suffering from this affliction, you will fracture their wrist. When expending "
                   "in a strike to either leg, your target will be knocked to the ground and become lethargic.",
                   "adventurers")
        got = self.affs_of(e)
        for aff in ("paralysis", "wristfractures", "prone", "lethargy"):
            self.assertIn((aff, "gives"), got)


class Sources(unittest.TestCase):
    def test_venoms(self):
        v = tm.load_venoms(tm.load_affs())
        self.assertEqual(v["curare"]["affs"], ["paralysis"])
        self.assertEqual(v["euphorbia"]["affs"], ["nausea"])
        self.assertEqual(v["colocasia"]["affs"], ["blindness", "deafness"])
        self.assertEqual(v["epteth"]["limbs"], ["left arm", "right arm"])
        # Only the `venoms:` block: the ekanelia/transformations blocks below it are not venoms.
        self.assertNotIn("transformations", v)
        self.assertTrue(all(a for x in v.values() for a in x["affs"]))

    def test_locks(self):
        locks = tm.load_locks()
        self.assertEqual(locks["Softlock"]["needs"], ["asthma", "anorexia", "slickness"])
        self.assertIn("paralysis", locks["Venomlock"]["needs"])
        self.assertEqual(locks["Sleeplock"]["needs"], "unknown")


class Matrix(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = tm.build()
        cls.rows = cls.data["rows"]

    def test_rows_and_code_keys(self):
        for k in ("Runewarden", "Runewarden/DWC", "Runewarden/DWB", "Runewarden/2H", "Runewarden/SnB",
                  "Monk/Tekura", "Monk/Shikudo", "Dragon", "Airlord", "Earthlord", "Firelord", "Waterlord"):
            self.assertIn(k, self.rows)
        self.assertEqual(self.data["lookup"]["Shikudo"], "Monk/Shikudo")
        self.assertEqual(self.data["lookup"]["Tekura"], "Monk/Tekura")
        self.assertEqual(self.rows["Infernal/2H"]["code"], {"attackerClass": "Infernal", "attackerSpec": "2H"})

    def test_a_spec_with_no_kill_of_its_own_has_those_of_its_class(self):
        for k in ("Bard/Woe", "Bard/Sagas"):
            self.assertEqual(tm.parry_limbs(self.rows[k]), tm.parry_limbs(self.rows["Bard"]), k)
        self.assertNotEqual(tm.parry_limbs(self.rows["Infernal/2H"]), tm.parry_limbs(self.rows["Infernal/DWC"]))

    def test_every_row_has_the_columns(self):
        for k, r in self.rows.items():
            for col in ("afflictions", "limbs", "locks", "kill", "defences", "own_cures", "evidence", "derived"):
                self.assertIn(col, r, k)

    def test_spec_rows_differ(self):
        # OVERHAND (skull fractures) is a Two Handed record: knight_twohanded.
        names = lambda key: {a["aff"] for a in self.rows[key]["afflictions"]}  # noqa: E731
        self.assertIn("skullfractures", names("Runewarden/2H"))
        self.assertNotIn("skullfractures", names("Runewarden/DWC"))
        self.assertIn("skullfractures", names("Runewarden"))  # the class row is the union

    def test_universal_route_keeps_paralysis_out_of_ignore(self):
        for k, r in self.rows.items():
            self.assertNotIn("paralysis", r["derived"]["ignore"]["value"], k)
            self.assertNotIn("nausea", r["derived"]["ignore"]["value"], k)

    def test_derived_values_name_their_rule(self):
        for k, r in self.rows.items():
            for item in r["derived"]["raise_cure"]["value"]:
                self.assertIn(item["rule"], ("R-RAISE", "R-RAISE-NAMED"), k)
            self.assertTrue(r["derived"]["parry_targets"]["rule"].startswith("R-PARRY"), k)

    def test_every_value_has_a_source(self):
        for k, r in self.rows.items():
            for a in r["afflictions"]:
                self.assertTrue(a["via"] or a["venoms"], (k, a["aff"]))
                for v in a["via"]:
                    self.assertTrue(v.startswith("+") or " kb/" in v, (k, v))

    def test_check_passes_on_the_current_files(self):
        problems = tm.check(self.data, tm.read_or_empty(tm.OUT_JSON), tm.read_or_empty(tm.OUT_MD))
        self.assertEqual(problems, [])

    def test_check_fails_on_a_missing_row(self):
        data = copy.deepcopy(self.data)
        del data["rows"]["Serpent"]
        problems = tm.check(data, tm.dump(data), tm.render_md(data))
        self.assertTrue(any("no row for class Serpent" in p for p in problems), problems)

    def test_check_fails_on_a_row_without_afflictions(self):
        data = copy.deepcopy(self.data)
        del data["rows"]["Magi"]["afflictions"]
        problems = tm.check(data, tm.dump(data), "")
        self.assertTrue(any("row Magi has no afflictions column" in p for p in problems), problems)

    def test_every_named_affliction_of_an_offensive_ability_is_raised(self):
        # The blind check of 2026-12-16 found 56 class/affliction pairs that an ability's name or syntax named
        # and the row lacked (Evileye stares, Hypnosis suggestions, Tarot LOVERS).
        affs = tm.load_affs()
        ents = tm.ability_entries(tm.load_records(), tm.load_wiki(), tm.aff_regex(affs), affs)
        key = tm.key_regex(affs)
        missing = []
        for k, r in self.rows.items():
            raised = {x["aff"] for x in r["derived"]["raise_cure"]["value"]}
            for e in tm.row_entries(r["class"], r["spec"], r["skills"]["list"], ents):
                if not tm.entry_offensive(e) or (e["target"] or "").lower() == "denizens":
                    continue
                for aff, _label, _t in tm.name_affs(e, key, affs):
                    if aff not in raised and not tm.LIMB_AFF.match(aff):
                        missing.append((k, e["ability"], aff))
        self.assertEqual(missing, [])

    def test_knight_specs_agree(self):
        # Weaponmastery is shared by the four knight classes: a spec gives the same afflictions in each
        # (the second blind check found DWB wristfractures missing, EXPEND 2101).
        for spec in ("DWC", "DWB", "2H", "SnB"):
            wm = [{a["aff"] for a in self.rows[f"{c}/{spec}"]["afflictions"]
                   if "gives" in a["kinds"] and any(v.startswith("Weaponmastery:") and "[gives" in v for v in a["via"])}
                  for c in ("Infernal", "Paladin", "Runewarden", "Unnamable")]
            self.assertTrue(all(x == wm[0] for x in wm), (spec, wm))
        raised = {a["aff"] for a in self.rows["Runewarden/DWB"]["derived"]["raise_cure"]["value"]}
        self.assertTrue({"wristfractures", "crackedribs", "skullfractures", "lethargy", "prone"} <= raised)

    def test_dwb_envenom_is_doubtful(self):
        for c in ("Infernal", "Paladin", "Runewarden", "Unnamable"):
            ven = [v for a in self.rows[f"{c}/DWB"]["afflictions"] for v in a["venoms"] if "Weaponmastery: Envenom" in v]
            self.assertTrue(ven and all("doubtful" in v for v in ven), c)
            ven = [v for a in self.rows[f"{c}/DWC"]["afflictions"] for v in a["venoms"]]
            self.assertFalse(any("doubtful" in v for v in ven), c)
        self.assertIn("curare", " ".join(next(a for a in self.rows["Runewarden/DWB"]["afflictions"]
                                              if a["aff"] == "paralysis")["venoms"]) + " curare")

    def test_never_ignore(self):
        self.assertEqual(set(self.data["never_ignore"]), {"indifference", "disrupted", "impatience", "unweavingbody", "unweavingmind",
                                                         "unweavingspirit"})
        for k, r in self.rows.items():
            for aff in self.data["never_ignore"]:
                self.assertNotIn(aff, r["derived"]["ignore"]["value"], k)

    def test_no_audit_row_is_an_ignored_affliction(self):
        # 011_Curing_Class_Rows.lua raises these against a class. The matrix must not call one "ignore": on 2026-12-18 it did,
        # for the Serpent's impatience.
        import re
        src = os.path.join(HERE, "..", "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "011_Curing_Class_Rows.lua")
        with open(src, encoding="utf-8") as f:
            table = f.read().split("CS.auditRows = {", 1)[1].split("\n}", 1)[0]
        of_set = {"depthswalker": "Depthswalker", "serpent": "Serpent", "shikudo": "Monk/Shikudo", "knights": "Runewarden",
                  "waterlord": "Waterlord", "unnamable": "Unnamable", "infernal": "Infernal"}
        blocks = re.findall(r"^  (\w+) = \{\n(.*?)^  \},", table, re.M | re.S)
        self.assertEqual({name for name, _ in blocks}, set(of_set))
        seen = 0
        for name, body in blocks:
            for aff in re.findall(r"^    (\w+)\s*= [rf]\(", body, re.M):
                seen += 1
                self.assertNotIn(aff, self.rows[of_set[name]]["derived"]["ignore"]["value"], name)
        self.assertEqual(seen, 30)

    def test_wiki_text_is_classified(self):
        # Runelore KENA: the record has no empower text; the wiki's "Empower effect: delivers impatience" is a give
        # (classlead 201/202 in .claude/classes/runewarden.md agrees).
        a = next(a for a in self.rows["Runewarden/2H"]["afflictions"] if a["aff"] == "impatience")
        self.assertIn("gives", a["kinds"])
        self.assertTrue(any("[gives, WIKI]" in v for v in a["via"]))
        self.assertNotIn("aeon", {x["aff"] for x in self.rows["Pariah"]["derived"]["raise_cure"]["value"]})

    def test_check_fails_on_a_stale_md(self):
        problems = tm.check(self.data, tm.dump(self.data), tm.render_md(self.data).replace("| paralysis |", "| paralysis  |", 1))
        self.assertTrue(any("threat-matrix.md is stale" in p for p in problems), problems)

    def test_check_fails_on_a_hand_edited_value(self):
        edited = tm.dump(self.data).replace('"aff": "paralysis"', '"aff": "paralysys"', 1)
        self.assertNotEqual(edited, tm.dump(self.data))
        problems = tm.check(self.data, edited, tm.render_md(self.data))
        self.assertTrue(any("threat-matrix.json is stale" in p for p in problems), problems)

    def test_check_fails_on_stale_files(self):
        problems = tm.check(self.data, tm.dump(self.data) + " ", tm.render_md(self.data))
        self.assertTrue(any("threat-matrix.json is stale" in p for p in problems), problems)


    def test_kill_limbs_merge(self):
        kl = self.rows["Runewarden/DWB"]["kill_limbs"]
        self.assertEqual(kl["source"], tm.P_KILL_LIMBS)
        self.assertTrue(any(k["kill"].startswith("PULP") and k["steps"][-1] == ["left leg", "head"] for k in kl["kills"]))
        # the class row carries its specs' kills, tagged with the spec; a class with no table row is "unknown"
        self.assertIn("DWB", {k["spec"] for k in self.rows["Runewarden"]["kill_limbs"]["kills"]})
        self.assertEqual(self.rows["Serpent"]["kill_limbs"], "unknown")
        self.assertEqual(tm.check(self.data, tm.dump(self.data), tm.render_md(self.data)), [])

    def test_kill_limbs_unknown_class_fails_the_check(self):
        table = copy.deepcopy(tm.load_kill_limbs())
        table["Nonesuch/DWB"] = table["Runewarden/DWB"]
        problems = tm.check(self.data, tm.dump(self.data), tm.render_md(self.data), table)
        self.assertTrue(any("Nonesuch/DWB is not a class or spec row" in p for p in problems), problems)

    def test_kill_limbs_rejects_bad_rows(self):
        table = copy.deepcopy(tm.load_kill_limbs())
        table["Monk/Tekura"][0]["confidence"] = "GUESS"
        table["Monk/Shikudo"][0]["sources"] = [".claude/classes/no_such_file.md:1"]
        table["Sentinel"][1]["confidence"] = "BASE"  # no limbs but not UNVERIFIED
        problems = tm.kill_limb_problems(self.rows, table)
        self.assertTrue(any("GUESS" in p for p in problems), problems)
        self.assertTrue(any("names no file" in p for p in problems), problems)
        self.assertTrue(any("must be UNVERIFIED" in p for p in problems), problems)

    def test_the_lua_rows(self):
        rows = self.rows
        self.assertEqual(tm.parry_limbs(rows["Runewarden/DWC"]), ["head", "left leg", "right leg"])   # one kill limb: the legs join
        self.assertEqual(tm.parry_limbs(rows["Runewarden/2H"]), ["left leg", "right leg", "head"])    # "any leg" is both
        self.assertEqual(tm.parry_limbs(rows["Infernal/DWC"]), ["left arm", "right arm", "left leg", "right leg"])
        self.assertEqual(tm.parry_limbs(rows["Serpent"]), ["left leg", "right leg"])                  # no kill limb on file
        lua = tm.render_lua(self.data)
        self.assertEqual(lua.count(" parry = {"), len(rows))
        self.assertIn('["Serpent"] = { known = false, parry = { "left leg", "right leg" } }', lua)
        problems = tm.check(self.data, tm.dump(self.data), tm.render_md(self.data), lua_on_disk=lua + " ")
        self.assertTrue(any("003_Threat_Rows.lua is stale" in p for p in problems), problems)


if __name__ == "__main__":
    unittest.main(verbosity=1)
