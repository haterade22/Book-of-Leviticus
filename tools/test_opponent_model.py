#!/usr/bin/env python3
"""Tests for tools/opponent_model.py: the layers, the learner, the action accounting, the
deliveries and the replay simulator, on small synthetic logs.

    python -B tools/test_opponent_model.py
"""
import io
import json
import re
import os
import shutil
import sys
import tempfile
import unittest
from contextlib import redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402

LAYERS = om.Layers()

HEAD = "# LEVI fight log | version 4.7.698 | started 2026-12-16 08:59:48 | opponent Bob | our class Apostate | attacked by Runewarden | rounds raw\n"
HEAD_SERP = "# LEVI fight log | version 4.7.478 | started 2026-11-11 10:05:48 | opponent Bob | our class Serpent | attacked by Magi | rounds raw\n"


def curse(t, c):
    return f"{t} | Summoning up the curse of {c}, you stare at Bob, giving him the evil eye."


def log(*rows, head=HEAD):
    return om.parse_log(io.StringIO(head + "\n".join(rows) + "\n"))


def learn(*rows, head=HEAD):
    meta, r = log(*rows, head=head)
    return om.learn_opponent([(meta, r)], LAYERS)


class Layers(unittest.TestCase):
    def test_universal_blockers_come_from_the_kb_table(self):
        u = LAYERS.universal
        self.assertEqual(u["eat"]["blocker"], "anorexia")
        self.assertEqual(u["smoke"]["blocker"], "asthma")
        self.assertEqual(u["apply"]["blocker"], "slickness")
        self.assertEqual(u["focus"]["blocker"], "impatience")
        self.assertEqual(u["tree"]["blocker"], "paralysis")
        self.assertIsNone(u["sip"]["blocker"])
        self.assertTrue(u["eat"]["clock"][1].startswith("POOLED"))

    def test_class_layer_is_generated_from_class_cures(self):
        rows = {r["name"]: r for r in LAYERS.rows_for("Runewarden")}
        self.assertIn("Fitness", rows)
        self.assertIn("Dagaz", rows)
        self.assertEqual(rows["Fitness"]["specific"], ["asthma"])
        self.assertEqual(rows["Fitness"]["blockers"], ["weariness"])
        self.assertTrue(rows["Fitness"]["cooldown"][1].startswith("POOLED"))
        self.assertEqual(rows["Dagaz"]["kind"], "passive")
        self.assertIn("voyria", rows["Dagaz"]["first"])
        self.assertRegex("Bob draws a deep, measured breath.", om._compile(rows["Fitness"]["line"], "Bob"))
        # A skill named in the class cell resolves through the class pages (Weaponmastery).
        self.assertIn("Continuation", rows)

    def test_tool_names_no_player_and_no_class_in_a_rule(self):
        with open(om.__file__, encoding="utf-8") as f:
            src = f.read()
        self.assertNotIn("Arcturus", src)
        self.assertNotIn("Runewarden", src)

    def test_gaps_name_who_can_answer(self):
        gaps = om.data_gaps(LAYERS.class_rows, LAYERS.universal)
        rage = [g for g in gaps if g["ability"] == "Rage" and g["missing"] == "blocker"]
        self.assertTrue(rage and "AB RAGE" in rage[0]["who"])
        self.assertTrue(any(g["missing"] == "third-person line" and "spar" in g["who"] for g in gaps))


class Learning(unittest.TestCase):
    def test_header_and_times(self):
        meta, rows = log("08:59:48.140 | a", "23:59:59.900 | b", "00:00:00.100 | c")
        self.assertEqual(meta["opponent"], "Bob")
        self.assertEqual(meta["attacked_by"], "Runewarden")
        self.assertGreater(rows[2][1], rows[1][1])          # midnight wraps forward

    def test_the_result_row_names_his_class_when_nothing_better_does(self):
        # The Veera spars (kb/raw/logs/ours/2026-12-17_200723_Veera.log, the last rows): the header says "our attack", she
        # never used a class cure, and the recorder's "# result L | name ... | oppclass Psion" row was read by nobody, so
        # the scorecard and the learner had no class for two of the three fights.
        ours = "# LEVI fight log | version 4.7.737 | started 2026-12-17 20:07:23 | opponent Bob | our class Serpent | our attack | rounds raw\n"
        tail = "# result L | name Us | oppclass Psion\n# stopped: we died | 2 rows | 1.0 s\n"
        meta, rows = om.parse_log(io.StringIO(ours + "20:07:23.719 | a\n" + tail))
        self.assertEqual(meta["result_class"], "Psion")
        self.assertEqual(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills), ("Psion", "result row"))
        # "?" is no class.
        meta, rows = om.parse_log(io.StringIO(ours + "20:07:23.719 | a\n" + tail.replace("Psion", "?")))
        self.assertIsNone(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills)[0])
        # The header's "attacked by" and a class-cure line of the game outrank the recorder's belief.
        meta, rows = om.parse_log(io.StringIO(HEAD + "09:00:00.000 | a\n" + tail))
        self.assertEqual(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills), ("Runewarden", "header"))
        meta, rows = om.parse_log(io.StringIO(ours + "20:07:24.000 | A look of relief comes over Bob as she grows less pale.\n" + tail))
        self.assertEqual(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills), ("Depthswalker", "class-cure lines"))
        # Review 740 (B-6): with several candidates from the cure lines, the result row counts only when it is one of them.
        fit = "20:07:24.000 | Bob draws a deep, measured breath.\n"  # FITNESS: a knight, a Monk, a Blademaster, ...
        meta, rows = om.parse_log(io.StringIO(ours + fit + tail))
        self.assertIsNone(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills)[0])
        meta, rows = om.parse_log(io.StringIO(ours + fit + tail.replace("Psion", "Monk")))
        self.assertEqual(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills), ("Monk", "result row"))
        # A class name of two words stays whole (and a class the cure lines do not know is none).
        meta, rows = om.parse_log(io.StringIO(ours + "20:07:23.719 | a\n" + tail.replace("Psion", "Earth Lord")))
        self.assertEqual(meta["result_class"], "Earth Lord")
        meta, rows = om.parse_log(io.StringIO(ours + "20:07:23.719 | a\n" + tail.replace("Psion", "No Such")))
        self.assertIsNone(om.detect_class(meta, rows, LAYERS.class_rows, LAYERS.class_skills)[0])

    def test_single_candidate_cure_gives_a_life(self):
        m = learn(curse("09:00:00.000", "paralysis"), "09:00:00.700 | Bob eats a magnesium chip.")
        self.assertEqual(m["lives"]["paralysis"]["eat"]["median"], 0.7)

    def test_smoke_after_aurum_resolves_asthma_as_a_draw_not_a_vote(self):
        # Inside one herb the cure is random (kb/CONFLICTS.md #107): the resolved eat is a draw.
        m = learn(curse("09:00:00.000", "asthma"), curse("09:00:00.000", "weariness"),
                  "09:00:01.000 | Bob eats an aurum flake.",
                  "09:00:01.500 | Bob takes a long drag off his pipe.")
        self.assertEqual(m["votes"]["strong"].get("eat", {}), {})
        self.assertEqual(m["draws"]["eat"], {"asthma": 1})
        self.assertEqual(m["lives"]["asthma"]["eat"]["n"], 1)
        self.assertEqual(m["violations"], {})

    def test_no_evidence_stays_ambiguous(self):
        m = learn(curse("09:00:00.000", "asthma"), curse("09:00:00.000", "weariness"),
                  "09:00:01.000 | Bob eats an aurum flake.")
        self.assertEqual(m["votes"]["strong"].get("eat", {}), {})
        self.assertEqual(len(m["ambiguous"]), 1)
        self.assertEqual(m["ambiguous"][0]["candidates"], ["asthma", "weariness"])

    def test_cure_through_a_certain_blocker_is_a_contradiction(self):
        m = learn(curse("09:00:00.000", "asthma"), "09:00:00.500 | Bob takes a long drag off his pipe.")
        self.assertEqual(list(m["violations"]), ["smoke while asthma"])

    def test_cross_herb_vote(self):
        m = learn(curse("09:00:00.000", "asthma"), curse("09:00:00.000", "paralysis"),
                  "09:00:01.000 | Bob eats a magnesium chip.")
        self.assertEqual(m["votes"]["strong"]["eat"]["paralysis>asthma"]["n"], 1)
        self.assertEqual(m["orders"]["eat"][0], "paralysis")

    def test_fitness_is_a_class_cure_and_proves_no_weariness(self):
        m = learn(curse("09:00:00.000", "asthma"), curse("09:00:00.000", "weariness"),
                  "09:00:01.000 | Bob eats an aurum flake.",
                  "09:00:01.300 | Bob draws a deep, measured breath.")
        # FITNESS means weariness was gone: the aurum took weariness (a draw), FITNESS took asthma.
        self.assertEqual(m["votes"]["strong"].get("eat", {}), {})
        self.assertEqual(m["draws"]["eat"], {"weariness": 1})
        self.assertEqual(m["class_cures"]["Fitness"]["uses"], 1)

    def test_a_resolved_draw_casts_no_cross_herb_vote_a_single_candidate_eat_does(self):
        # aurum over asthma + weariness while paralysis (magnesium) is on: the herb was picked by
        # asthma OR weariness, unknown which, so no pair vote; the draw is counted.
        m = learn(curse("09:00:00.000", "asthma"), curse("09:00:00.000", "weariness"),
                  curse("09:00:00.000", "paralysis"),
                  "09:00:01.000 | Bob eats an aurum flake.",
                  "09:00:01.500 | Bob takes a long drag off his pipe.")
        self.assertEqual(m["draws"]["eat"], {"asthma": 1})
        self.assertEqual(m["votes"]["strong"].get("eat", {}), {})
        # One aurum candidate (weariness) while paralysis is on: weariness picked the herb, a vote.
        m = learn(curse("09:00:00.000", "weariness"), curse("09:00:00.000", "paralysis"),
                  "09:00:01.000 | Bob eats an aurum flake.")
        self.assertEqual(m["votes"]["strong"]["eat"]["weariness>paralysis"]["n"], 1)

    def test_simulated_eat_takes_a_random_one_of_the_chosen_herb(self):
        import random
        spec = {"channels": [{"name": "eat", "cures": {"asthma", "weariness", "paralysis"},
                              "order": ["asthma", "paralysis", "weariness"],
                              "groups": [frozenset({"asthma", "weariness"}), frozenset({"paralysis"})],
                              "random": False, "first": [], "n": 1, "blockers": [], "mode": "any",
                              "interval": 1.0, "passive": False}],
                "react": (0.0, "test"), "prio": {}}
        taken = {}
        for seed in range(200):
            o = om.Opponent(spec, random.Random(seed))
            o.on = {"asthma": 0.0, "weariness": 0.0, "paralysis": 0.0}
            o._fire(spec["channels"][0], 1.0, True)
            taken[o.cured[0][0]] = taken.get(o.cured[0][0], 0) + 1
        self.assertEqual(set(taken), {"asthma", "weariness"})      # never paralysis: the order picked aurum
        self.assertTrue(70 <= taken["asthma"] <= 130)             # about half each

    def _smoke_over(self, *affs):
        L = om.Learner(LAYERS.cmap, LAYERS.universal, [])
        for i, a in enumerate(affs):
            L.give({"t": 0.0, "row": i + 1, "type": "give", "aff": a})
        L.cure({"type": "cure", "channel": "smoke", "item": None, "t": 1.0, "row": 10})
        return L

    def test_smoke_pipe_choice_is_a_vote_inside_a_pipe_a_draw(self):
        # aeon (elm) + disloyalty (valerian): he chose the valerian pipe, an order vote.
        L = self._smoke_over("aeon", "disloyalty")
        L.resolve(L.held["aeon"]["gid"], "disloyalty", 20, "strong")
        self.assertEqual(L.votes["strong"]["smoke"][("disloyalty", "aeon")]["n"], 1)
        self.assertEqual(L.draws, {})
        # aeon + dazed (both elm) + disloyalty: the elm pipe was chosen, but which elm one is random.
        L = self._smoke_over("aeon", "dazed", "disloyalty")
        L.resolve(L.held["aeon"]["gid"], "aeon", 20, "strong")
        self.assertEqual(L.votes["strong"].get("smoke", {}), {})
        self.assertEqual(L.draws, {"smoke": {"aeon": 1}})

    def test_a_tar_row_with_several_afflictions_gives_each(self):
        # 026_Fight_Log writes one "tar afflicted" event as one row: "+tar asthma weariness".
        head = HEAD.replace("our class Apostate", "our class Monk")
        meta, rows = log("09:00:00.000 +tar asthma weariness", "09:00:00.500 +tar curseward paralysis", head=head)
        ex = om.extract_events(meta, rows, LAYERS.cmap, [], None)
        self.assertEqual([e["aff"] for e in ex["events"]], ["asthma", "weariness", "paralysis"])
        self.assertEqual(ex["give_source"], "tar")

    def test_learned_order_counts_pairs_not_volume(self):
        votes = {"strong": {"eat": {("p", "i"): {"n": 50}, ("i", "s"): {"n": 1}}}, "weak": {}}
        self.assertEqual(om.learned_order(votes, {}, "eat", ["i", "p", "s"]), ["p", "i", "s"])


class Accounting(unittest.TestCase):
    ROWS = [
        "09:00:00.000 | Bob slashes into you with a scimitar.",
        "09:00:00.000 | Health lost: 500 (physical cutting).",
        "09:00:00.000 | A prickly stinging overcomes your body, fading away into numbness.",
        "09:00:00.001 | As Bob carves into you, you perceive that he has dealt 8.0% damage to your head.",
        "09:00:00.002 P H: Full",
        "09:00:02.000 | Bob razes your aura of rebounding with a scimitar.",
        "09:00:02.000 | Bob swings a scimitar at you with all his might.",
        "09:00:02.000 | Health lost: 300 (physical cutting).",
        "09:00:02.001 P H: Full",
        "09:00:04.000 | Bob swings a scimitar at you with all his might.",
        "09:00:04.000 | The attack rebounds back onto Bob!",
        "09:00:04.000 | Bob slashes into you with a scimitar.",
        "09:00:04.000 | Your shield completely absorbs the damage.",
        "09:00:04.000 | A duskflight falcon dives at you, raking your face with its talons.",
        "09:00:04.000 | Health lost: 90 (physical cutting).",
        "09:00:04.001 P H: Full",
    ]

    def test_each_axis_and_the_denied_table(self):
        meta, rows = log(*self.ROWS)
        A = om.account_actions(meta, rows, LAYERS.cmap, [])
        self.assertEqual(A["landed"], 2)
        self.assertEqual(A["per_blade"]["affs"], {"paralysis": 1})
        self.assertEqual(A["reached"], 3)                         # 2 hits + 1 held-shield block
        self.assertAlmostEqual(A["per_reached_blade_health"], 800 / 3, places=1)
        self.assertEqual(A["denied"]["rebounding"]["blades"], 2)  # the raze and the rebound
        self.assertEqual(A["denied"]["held shield"]["health"], 400)  # mean hit 400
        self.assertEqual(A["others"]["health"], 90)               # the falcon is not his blade
        self.assertEqual(A["totals"]["health"], 800)
        self.assertEqual(A["opponent_rows"], 7)

    def test_no_row_names_him_reports_not_measured(self):
        meta, rows = log("09:00:00.000 P H: Full", "09:00:01.000 | You bleed 20 health.")
        m = om.learn_opponent([(meta, rows)], LAYERS)
        self.assertEqual(m["actions"][0]["opponent_rows"], 0)
        txt = om.report(m, None)
        self.assertIn("HIS ACTIONS (OURS, log 1): not measured", txt)
        self.assertNotIn("0 blades in 0 attacks", txt)


class Deliveries(unittest.TestCase):
    def test_apostate_current_policy_port(self):
        d = LAYERS.delivery_for("Apostate", clock=(2.0, "t"))
        self.assertEqual(d.current_policy(set(), {"class": "Runewarden"}), ["clumsy", "paralysis"])
        self.assertEqual(d.current_policy({"asthma"}, {"class": "Runewarden"}), ["manaleech", "paralysis"])
        self.assertEqual(d.options(set())["sicken"], "manaleech")
        self.assertEqual(d.options({"manaleech"})["sicken"], "slickness")

    def test_serpent_venoms_and_port(self):
        d = LAYERS.delivery_for("Serpent", clock=(2.0, "t"))
        self.assertEqual(d.v2a["kalmia"], "asthma")
        self.assertEqual(d.v2a["slike"], "anorexia")
        # No class venom for a Magi since 2026-12-17: notechis cannot envenom a weapon (kb/raw/abadmin/venom_notechis_1299.txt).
        self.assertEqual(d.current_policy(set(), {"class": "Magi"}), ["curare", "kalmia"])
        # Clumsiness-immune class (Magi): asthma before weariness, no xentio.
        self.assertEqual(d.current_policy({"paralysis", "haemophilia"}, {"class": "Magi"}), ["kalmia", "vernalius"])

    def test_serpent_gives_drop_a_resisted_venom(self):
        meta, rows = log("10:00:00.000 > dstab Bob curare gecko",
                         "10:00:00.100 | You quickly prick Bob with your dirk.",
                         "10:00:00.101 | Gritting his teeth, Bob drives off the attempt to afflict him with paralysis.",
                         head=HEAD_SERP)
        gives, casts = LAYERS.delivery_for("Serpent", clock=(2.0, "t")).gives(meta, rows)
        self.assertEqual([g["aff"] for g in gives], ["slickness"])
        self.assertEqual(len(casts), 1)


class Replay(unittest.TestCase):
    def model(self):
        rows = []
        for i in range(10):
            s = 10 * i
            rows += [curse(f"09:00:{s:02d}.000", "paralysis"), f"09:00:{s:02d}.050 | Bob eats a magnesium chip.",
                     curse(f"09:00:{s:02d}.100", "asthma"), f"09:00:{s + 2:02d}.000 | Bob eats an aurum flake."]
        meta, r = log(*rows)
        return om.learn_opponent([(meta, r)], LAYERS)

    def test_deterministic_and_fitness_makes_weariness_a_shield(self):
        m = self.model()
        d = LAYERS.delivery_for("Apostate", clock=(2.0, "t"))
        spec = om.build_opponent_spec(m, LAYERS)
        self.assertIn("weariness", om.shields_of(spec))          # from FITNESS's blocker, not a rule
        a = om.simulate(spec, d, "model", 3, 20.0, "Runewarden")
        b = om.simulate(spec, d, "model", 3, 20.0, "Runewarden")
        self.assertEqual(a, b)

    def test_weariness_before_asthma_falls_out_of_fitness(self):
        m = self.model()
        d = LAYERS.delivery_for("Apostate", clock=(2.0, "t"))
        spec = om.build_opponent_spec(m, LAYERS)
        import random
        opp = om.Opponent(spec, random.Random(1))
        opp.on = {"anorexia": -5.0, "slickness": -5.0, "impatience": -5.0}
        picks = om.policy_model(opp, d, {"t": 0.0}, spec, om.shields_of(spec))
        self.assertEqual(sorted(picks), ["asthma", "weariness"])
        # Without FITNESS in his class layer, weariness is no shield and is not picked.
        spec2 = dict(spec, channels=[c for c in spec["channels"] if c["name"] != "class:Fitness"])
        opp2 = om.Opponent(spec2, random.Random(1))
        opp2.on = dict(opp.on)
        self.assertNotIn("weariness", om.policy_model(opp2, d, {"t": 0.0}, spec2, om.shields_of(spec2)))

    def test_cli_json(self):
        d = tempfile.mkdtemp(prefix="om_cli_")
        path = os.path.join(d, "om_test_cli.log")
        with open(path, "w", encoding="utf-8") as f:
            f.write(HEAD + curse("09:00:00.000", "paralysis") + "\n09:00:00.700 | Bob eats a magnesium chip.\n")
        try:
            buf = io.StringIO()
            with redirect_stdout(buf):
                rc = om.main([path, "--json", "--seeds", "2", "--horizon", "6", "--gaps"])
            self.assertEqual(rc, 0)
            out = json.loads(buf.getvalue())
            self.assertEqual(out["opponents"][0]["opponent"], "Bob")
            self.assertIn("replay", out["opponents"][0])
            self.assertTrue(out["gaps"])
        finally:
            shutil.rmtree(d)


def head_vs(cls):
    return ("# LEVI fight log | version 4.7.700 | started 2026-12-17 09:00:00 | opponent Bob | our class Serpent | "
            f"attacked by {cls} | rounds raw\n")


def held_for(cls, affs, secs=40):
    """Bob holds `affs` from 09:00:00 and gets the same landing again every 5 s: the class cure rows accrue chances."""
    rows = [f"09:00:{i * 5:02d}.000 +tar {' '.join(affs)}" for i in range(secs // 5 + 1)]
    return learn(*rows, head=head_vs(cls))


class ReviewOfOvInt(unittest.TestCase):
    """The deep review of ov-int (docs/reviews/rca-overnight-adaptive-2026-12-17.md); each test was broken back."""

    def test_smoke_off_any_pipe_is_a_smoke(self):
        # HIGH 1. Captured spellings: kb/raw/logs/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_FceAmb0o.txt:540,
        # 2026-11-03_shikudo-group-alias-2.txt:592, ours/2026-11-03_081532_Tabethys.log:10453,
        # ours/2026-11-02_135608_Mystor.log:78. A smoke while asthma is certainly on is the learner's contradiction.
        for pipe in ("an enamel bubble pipe", "a stitched corpse-head pipe", "a ruby-studded pipe", "faes pipe", "his pipe"):
            m = learn("09:00:00.000 +tar asthma", f"09:00:00.500 | Bob takes a long drag off {pipe}.")
            self.assertEqual(list(m["violations"]), ["smoke while asthma"], pipe)

    def test_a_class_cure_line_with_any_pronoun_is_his_cure(self):
        # HIGH 2, and the maintainer (2026-12-17): any pronoun. "A look of relief comes over Akri as she grows less pale."
        # (kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt:2599); the they-lines are UNCAPTURED, written by analogy.
        rows = {r["name"]: r for r in LAYERS.class_rows}
        for line in ("A look of relief comes over Bob as he grows less pale.",
                     "A look of relief comes over Bob as she grows less pale.",
                     "A look of relief comes over Bob as they grow less pale."):
            self.assertRegex(line, om._compile(rows["Accelerate"]["line"], "Bob"))
        for line in ("Bob hunches his shoulders and lets out a soft hiss.", "Bob hunches their shoulders and lets out a soft hiss."):
            self.assertRegex(line, om._compile(rows["Shrugging"]["line"], "Bob"))
        self.assertRegex("Something pulses from within the chest of Bob, and they seem more vital.",
                         om._compile(rows["Leech"]["line"], "Bob"))
        # The words around the slot stay specific.
        self.assertNotRegex("A look of relief comes over Bob as she grows less pale!", om._compile(rows["Accelerate"]["line"], "Bob"))
        # The nausea bypass line of the parry parser: any pronoun too.
        self.assertTrue(any(re.match(tpl.replace("{T}", "Bob"), "Bob bats your weak attempt to defend against their attack aside.")
                            for tpl, _, _ in om.BYPASS_LINES))
        m = learn("09:00:00.000 +tar asthma", "09:00:01.000 | A look of relief comes over Bob as she grows less pale.",
                  head=head_vs("Depthswalker"))
        self.assertEqual(m["class_cures"]["Accelerate"]["uses"], 1)

    def test_class_cure_rows_follow_class_cures_md(self):
        rows = {r["name"]: r for r in LAYERS.class_rows}
        # Prone blocks only the boost of Accelerate, not the cure.
        self.assertEqual(rows["Accelerate"]["blockers"], ["recklessness"])
        # Bloodboil: haemophilia, or both arms broken (together).
        self.assertEqual(rows["Bloodboil"]["blockers"], ["haemophilia"])
        self.assertEqual(rows["Bloodboil"]["block_groups"], [["brokenleftarm", "brokenrightarm"]])
        # Expunge: a mental (what focus cures), blocked by confusion and by a mangled head (classlead #79).
        self.assertEqual(rows["Expunge"]["blockers"], ["confusion", "mangledhead"])
        self.assertEqual(rows["Expunge"]["pool"], sorted(LAYERS.cmap.focus))
        # Purify: the captured line (kb/raw/logs/ours/2026-11-23_083421_Xylarys.log:351).
        self.assertRegex("The amorphous form of Bob trembles, some of the liquid composing it falling away from the greater whole.",
                         om._compile(rows["Purify"]["line"], "Bob"))

    def test_blocked_class_cures_accrue_no_chances(self):
        # Dragonheal is blocked by weariness AND recklessness together ("all"); Bloodboil by both arms broken.
        self.assertEqual(held_for("Dragon", ["weariness", "recklessness", "asthma"])["class_cures"]["Dragonheal"]["opportunity_s"], 0)
        self.assertGreater(held_for("Dragon", ["weariness", "asthma"])["class_cures"]["Dragonheal"]["opportunity_s"], 30)
        self.assertEqual(held_for("Magi", ["brokenleftarm", "brokenrightarm", "asthma"])["class_cures"]["Bloodboil"]["opportunity_s"], 0)
        self.assertGreater(held_for("Magi", ["brokenleftarm", "asthma"])["class_cures"]["Bloodboil"]["opportunity_s"], 30)
        # Prone does not block Accelerate; a mangled head blocks Expunge; Expunge has no chance without a mental.
        self.assertGreater(held_for("Depthswalker", ["prone", "asthma"])["class_cures"]["Accelerate"]["opportunity_s"], 30)
        self.assertEqual(held_for("Psion", ["mangledhead", "paranoia"])["class_cures"]["Expunge"]["opportunity_s"], 0)
        self.assertEqual(held_for("Psion", ["asthma"])["class_cures"]["Expunge"]["opportunity_s"], 0)
        self.assertGreater(held_for("Psion", ["paranoia"])["class_cures"]["Expunge"]["opportunity_s"], 30)

    def test_a_shikudo_or_tekura_is_a_monk_for_the_class_cures(self):
        self.assertIn("Fitness", [r["name"] for r in LAYERS.rows_for("Shikudo")])
        m = learn("09:00:00.000 +tar asthma", "09:00:01.000 | Bob draws a deep, measured breath.", head=head_vs("Tekura"))
        self.assertEqual(m["class_cures"]["Fitness"]["uses"], 1)

    def test_torso_is_its_own_salve_spot(self):
        # APPLY HEALTH TO TORSO cures crackedribs and grievouswounds (afflictions.json); body is another spot.
        s = LAYERS.cmap.curable("apply", "torso")
        self.assertIn("crackedribs", s)
        self.assertNotIn("anorexia", s)


if __name__ == "__main__":
    unittest.main(verbosity=1)
