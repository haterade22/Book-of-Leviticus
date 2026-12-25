"""Tests of tools/minmax_db.py with a small invented record."""
import json
import math
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["LEVI_WADE_SHARED"] = os.path.join(tempfile.gettempdir(), "no-shared-records-lv")     # wade_raw.shared_folder: never the real one
import minmax_db as M

CARRY = "The coalescence of power suffusing you empowers your blow."


def record(*lines):
    """(epoch, n, kind, text) rows, one a tenth of a second."""
    return [(1000 + i / 10, i, k, t) for i, (k, t) in enumerate(lines)]


def bite(damage, *extra):
    return [("|", "You sink your fangs into a test denizen, injecting just the proper amount of camus.")] + list(extra) + [
        ("|", "Damage dealt: %d (unblockable)." % damage), ("|", "Balance used: 2.0s."), ("P", "prompt")]


class Parse(unittest.TestCase):
    def test_criticals_are_divided_and_the_carry_is_marked(self):
        damage, attacks, span = M.parse_record(record(*(
            bite(1000) + bite(4000, ("|", "You have scored a CRUSHING CRITICAL hit!"), ("|", "Your deadly prowess nourishes your body."))
            + bite(30000, ("|", CARRY)))))
        self.assertEqual([d[1] for d in damage], [1000, 1000, 30000])
        self.assertEqual([d[3] for d in damage], [False, False, True])
        self.assertEqual([a["bal"] for a in attacks], [2.0, 2.0, 2.0])
        self.assertEqual(attacks[0]["attack"], "bite")
        self.assertEqual(span, (1000, 1000 + 14 / 10))

    def test_attack_rows_count_a_critical_as_a_plain_row_of_its_source(self):
        _, attacks, _ = M.parse_record(record(*(bite(1000) + bite(200, ("|", "You have scored a CRUSHING CRITICAL hit!"))
                                                + bite(9000, ("|", CARRY)))))
        row = M.attack_rows("w", 1, {"class": "Serpent"}, attacks, [], ["Serpent's Maw"], {})[0]
        self.assertEqual(row["dmg_plain"], 3000)          # 1000, the cut critical as 1000, the carry as 1000
        self.assertEqual(row["dmg"], 2050)                # divided only: 1000 + 50 + 1000
        self.assertEqual((row["hit_n"], row["hit_sum"]), (1, 1000))
        self.assertEqual(row["mods"], ["Serpent's Maw"])

    def test_an_infused_draw_is_an_attack_of_its_own(self):
        # the rows of 2026-12-24 19:31:33 and 19:25:12 (ours), shortened
        draw = [("|", "With expert precision, you draw a test blade from its scabbard and unleash a vicious slash towards a test denizen."),
                ("|", "Damage dealt: 564 (physical cutting)."), ("|", "Balance used: 2.0s."),
                ("|", "Lashing out with a clenched fist, you aim a precise strike at a test denizen."),
                ("|", "Damage dealt: 80 (physical blunt)."), ("P", "p")]
        tap = [("|", "You tap into your reserves of Shin, channeling it into your blade."),
               ("|", "The crackle of electrical energy emanates from your scabbard.")]
        _, attacks, _ = M.parse_record(record(*(tap + draw + draw + tap + [("P", "p")] + draw)))
        self.assertEqual([a["attack"] for a in attacks], ["drawslash infused", "drawslash", "drawslash"])
        self.assertEqual([sum(d[0] for d in a["dmg"]) for a in attacks], [644, 644, 644])
        self.assertEqual([a["bal"] for a in attacks], [2.0] * 3)
        for a in ("drawslash", "drawslash infused"):
            self.assertEqual(M.changes(a, ["Physical Mastery", "Venom Mastery"]), ["Physical Mastery"])

    def test_a_depthswalkers_reap_is_an_attack(self):
        _, attacks, _ = M.parse_record(record(("|", "You unleash a vicious reaping blow at a rat with Agith'maal's ire."), ("|", "Damage dealt: 2,515 (psychic)."),
                                              ("|", "Balance used: 2.1s."), ("P", "")))
        self.assertEqual([(a["attack"], a["bal"], len(a["dmg"])) for a in attacks], [("reap", 2.1, 1)])
        self.assertEqual(M.changes("reap", ["Sow", "Physical Mastery"]), ["Sow"])

    def test_a_monks_rounds_are_attacks(self):
        # Tekura: the cost line stands behind the kick (kb/raw/live/kaido-numbness-cycles_2026-11-23.txt:102-119, ours, shortened).
        punch = ("|", "You launch a powerful uppercut at a test denizen.")
        tekura = [("|", "You pump out at a test denizen with a powerful side kick."), ("|", "Damage dealt: 572 (physical blunt)."), ("|", "Balance used: 1.6s."),
                  punch, ("|", "Damage dealt: 769 (physical blunt)."), punch, ("|", "Damage dealt: 384 (physical blunt)."), ("P", "p")]
        # Shikudo, Oak (kb/raw/live/shikudo-bash_2026-11-03.txt, ours).
        oak = [("|", "Lunging forward, you drive the end of a twisted oaken staff viciously into the solar plexus of a test denizen."),
               ("|", "Damage dealt: 5988 (physical blunt)."), ("|", "You whip a twisted oaken staff at the side of a test denizen's neck."),
               ("|", "Damage dealt: 713 (physical blunt)."), ("|", "You drive your foot up in a rising kick at the head of a test denizen."),
               ("|", "Damage dealt: 748 (physical blunt)."), ("|", "Balance used: 1.8s."), ("P", "p")]
        # MIND CRUSH: the cost line comes first (kb/raw/live/probes_2026-11-01.txt:79-80, ours). A NUMB before a combo is not its cost.
        crush = [("|", "Equilibrium used: 2.45s."), ("|", "You reach out with your mind, tightening its grip around a test denizen to crush the life out of him."),
                 ("|", "Damage dealt: 900 (psychic)."), ("P", "p")]
        _, attacks, _ = M.parse_record(record(*(tekura + oak + crush + [("|", "Equilibrium used: 2.55s.")] + tekura)))
        self.assertEqual([(a["attack"], a["bal"], sum(d[0] for d in a["dmg"])) for a in attacks],
                         [("tekura combo", 1.6, 1725), ("shikudo oak", 1.8, 7449), ("mind crush", 2.45, 900), ("tekura combo", 1.6, 1725)])
        self.assertEqual(M.changes("tekura combo", ["Way of The Empty Hand", "Way of The Long Staff"]), ["Way of The Empty Hand"])
        for a in ("tekura combo", "shikudo rain", "shikudo oak", "shikudo willow"):
            self.assertEqual(M.changes(a, ["Senseless Flurry", "Psychic Mastery"]), ["Senseless Flurry"])
        self.assertEqual(sorted(M.changes("mind crush", ["Senseless Flurry", "Psychic Mastery", "Patience of Mind"])), ["Patience of Mind", "Psychic Mastery"])

    def test_the_first_strike_names_the_form(self):
        # RUKU first (kb/raw/logs, the attacker's log of 2026-10-11, line 1807), HIRU first (kb/combat/shikudo.md, ASSUMED); both have another line later in a combo.
        dmg, cost = ("|", "Damage dealt: 700 (physical blunt)."), ("|", "Balance used: 1.8s.")
        ruku = ("|", "You whip a twisted oaken staff at a test denizen in a controlled arc, bringing its length to crack against her torso.")
        hiru = ("|", "Whirling a twisted oaken staff in a tight arc, you bring the weapon around to crash into the side of the head of a test denizen.")
        nerve = ("|", "You whip a twisted oaken staff at the side of a test denizen's neck.")
        late = ("|", "Snapping back into a ready stance, you whirl a twisted oaken staff in a long sweep at the head of a test denizen.")
        shatter = ("|", "A strike that we do not know.")
        rounds = [ruku, dmg, nerve, dmg, cost, ("P", "p")] + [hiru, dmg, late, dmg, cost, ("P", "p")] + [shatter, late, dmg, cost, ("P", "p")]
        _, attacks, _ = M.parse_record(record(*rounds))
        self.assertEqual([(a["attack"], len(a["dmg"])) for a in attacks], [("shikudo rain", 2), ("shikudo willow", 2)])

    def test_a_magis_casts_are_attacks_over_their_equilibrium(self):
        def cast(line, sec, *after):
            return [("|", line), ("|", "Damage dealt: 700 (fire).")] + list(after) + [("|", "Equilibrium used: %s." % sec), ("P", "p")]
        rounds = (cast("You point a primordial staff at a horkval guard and he screams in pain as his skin begins to freeze and crack.", "1.56s")
                  + cast("As you point a primordial staff at an Arcadian archer, a scintilla of bright, burning light shoots out.", "1.57s")
                  + cast("The sky above grows dark as you call upon powerful magics. Raising your hands balefully, you cause lightning bolts.", "4.22s")
                  + cast("A blazing ashbeast lets out a terrible howl as a wave of consuming flame surges outward from it to devour the hated foe.", "2.81s")
                  + cast("Calling upon Garash, you summon a quake to sunder the ground beneath your feet.", "3.00s", ("|", "Balance used: 2.8s."))
                  + cast("The elements converge around you in a flawless display of arcane supremacy.", "4.01s")
                  # HELLFUMES: its cost line stands before its damage (kb/raw/live/hellfumes_evocation_2026-11-27.txt:12-16, ours).
                  + [("|", "You coax an absolutely foul-smelling cloud of air from the bowels of the earth."), ("|", "Equilibrium used: 3.12s."),
                     ("|", "Damage dealt: 6612 (fire)."), ("P", "p")])
        _, attacks, _ = M.parse_record(record(*rounds))
        self.assertEqual([(a["attack"], a["bal"], len(a["dmg"])) for a in attacks],
                         [("horripilation", 1.56, 1), ("scintilla", 1.57, 1), ("stormhammer", 4.22, 1), ("elemental surge", 2.81, 1),
                          ("quake", 3.0, 1), ("master of four", 4.01, 1), ("hellfumes", 3.12, 1)])
        # an equilibrium before HELLFUMES in the same block is not its cost
        _, attacks, _ = M.parse_record(record(("|", "Equilibrium used: 0.78s."), ("|", "You coax an absolutely foul-smelling cloud of air."),
                                              ("|", "Equilibrium used: 3.12s."), ("P", "p")))
        self.assertEqual([a["bal"] for a in attacks], [3.12])
        self.assertEqual(M.changes("horripilation", ["Wild Magic", "Pure Mana", "Fire Mastery"]), ["Pure Mana", "Wild Magic"])
        self.assertEqual(M.changes("quake", ["Evocation of Earth", "Evocation of Fire"]), ["Evocation of Earth"])

    def test_claw_stacks_five_times_within_ten_seconds(self):
        claw = [("|", "You rake your claws across a test denizen, tearing deeply."), ("|", "Balance used: 1.0s."), ("P", "p")]
        _, attacks, _ = M.parse_record(record(*(claw * 7)))
        self.assertEqual([a["ramp"] for a in attacks], ["ramp"] * 5 + ["full"] * 2)


class Knight(unittest.TestCase):
    """Attack lines of ours, against players: kb/raw/logs/ours/2026-10-27_135412_Tabethys.log (13:54:37 to 14:02:39); the costs are made."""
    DMG = "Damage dealt: 500 (physical cutting)."
    SWING = "You swing Severance, a vorpal sanguine scimitar at Jakiro with all your might."
    JAB = "Lightning-quick, you jab Jakiro with Malice, a vicious multi-tonal scimitar."
    SLASH = "You slash into Jakiro with Malice, a vicious multi-tonal scimitar."
    RAZE = "You raze Belaziel's magical shield with Severance, a vorpal sanguine scimitar."
    SMASH = "You brutally smash your shield into a royal guard of Zanzibaar."

    def attacks(self, *texts):
        return [(a["attack"], a["bal"], len(a["dmg"])) for a in M.parse_record(record(*lines(*texts)))[1]]

    def test_a_dsl_is_two_blows_of_one_attack(self):
        for one, two in ((self.SWING, self.JAB), (self.JAB, self.SLASH), (self.SLASH, self.SWING)):
            self.assertEqual(self.attacks(one, self.DMG, two, self.DMG, "Balance used: 2.1s."), [("dsl", 2.1, 2)])

    def test_a_razeslash_is_a_raze_and_a_raze_smash_stays_a_combination(self):
        self.assertEqual(self.attacks(self.RAZE, self.JAB, self.DMG, "Balance used: 2.1s."), [("raze", 2.1, 1)])
        self.assertEqual(self.attacks(self.RAZE, self.SMASH, self.DMG, "Balance used: 1.2s."), [("combination", 1.2, 1)])

    def test_arc_tyranny_and_whirl(self):
        arc = "You swing your weapon in a wide arc to hit everyone within your reach."
        self.assertEqual(self.attacks(arc, self.DMG, self.DMG, "Balance used: 4.4s."), [("arc", 4.4, 2)])
        self.assertEqual(self.attacks("Raising Severance, a vorpal sanguine scimitar above your head, you channel the Lord's wrath through it before driving it "
                                      "down into the ground at your feet.", self.DMG, "Balance used: 3.0s."), [("tyranny", 3.0, 1)])
        whirl = "You skilfully whirl a flail toward the torso of Ildiko."
        self.assertEqual(self.attacks(whirl, self.DMG, whirl, self.DMG, "Balance used: 2.4s."), [("whirl", 2.4, 2)])

    def test_the_culling_blade_is_no_swing_of_his(self):
        self.assertEqual(self.attacks(self.SWING, self.DMG, "You swing the culling blade in a great arc, black energy leaping from the blade.",
                                      "Damage dealt: 4315 (unblockable).", self.JAB, self.DMG, "Balance used: 2.1s."), [("dsl", 2.1, 3)])
        # With no dsl open, the end of the swing's line decides.
        self.assertEqual(self.attacks("You swing the culling blade in a great arc, black energy leaping from the blade.", self.DMG, "Balance used: 2.1s."), [])

    def test_each_weapon_spec_of_a_knight_has_its_own_name(self):
        r = {"class": "Infernal", "season": 3}
        self.assertEqual([M.name_of(dict(r, spec=x)) for x in ("Dual Cutting", "Two Handed", None)],
                         ["Infernal, Dual Cutting, season 3", "Infernal, Two Handed, season 3", "Infernal, season 3"])


def lines(*texts):
    """One block of the game: its lines, then the prompt."""
    return [("|", x) for x in texts] + [("P", "p")]


# Real blocks of ours, shortened: wades/deaths/2026-12-19_173754.txt (17:34:57, 17:35:41) and 2026-12-17_094851.txt (09:45:18, 09:45:25, 09:45:27).
WEAVE = ("You weave a Soulpiercer", "through the air in a dazzling display, the music of your bladesong sweeping forth to wash over",
         "a Delosian guard while your feet shift to a new stance.")
FLOURISHED = ("A Delosian guard's form begins to atrophy as your attack kindles ethereal mist to consign him to only memory.", "Damage dealt: 1009 (physical cutting).",
              "Damage dealt: 12 (physical cutting).", "Your deadly dance carries you with lethal promise to the blindspot of a Delosian guard.", "Balance used: 1.9s.")
PUNCTUATE = lines("You call forth the fury in your paean.",
                  "Your blade's song punctuates every jab as your movements become a flurry of blows aimed at a Delosian guard.",
                  "The magical shield surrounding a Delosian guard shatters under the point of your rapier.", "Damage dealt: 3890 (physical cutting).", "Balance used: 1.8s.")
PAEAN = "Your paean slams into an acolyte of Life with all the weight of history's greatest triumphs."
FLICK = ("You flick out with the point of a Soulpiercer, song blessed steel singing a keening note towards an acolyte of Life.", "Damage dealt: 2276 (psychic).",
         "Your vicious attack cleaves to a nearby enemy.", "Damage dealt: 67 (poison).", "Balance used: 2.0s.")


class Bard(unittest.TestCase):
    def attacks(self, *rows):
        return [(a["attack"], a["bal"], [d[0] for d in a["dmg"]]) for a in M.parse_record(record(*rows))[1]]

    def test_a_punctuate_and_a_flourish_are_attacks(self):
        self.assertEqual(self.attacks(*PUNCTUATE), [("punctuate", 1.8, [3890])])
        one, two = lines(" ".join(WEAVE), *FLOURISHED), ("flourish", 1.9, [1009, 12])
        self.assertEqual(self.attacks(*one), [two])
        self.assertEqual(self.attacks(*lines(WEAVE[0], " ".join(WEAVE[1:]), *FLOURISHED)), [two], "wrapped behind the weapon's name")
        self.assertEqual(self.attacks(*lines("You weave a Soulpiercer through the air", "in a dazzling display, the music of your bladesong.", *FLOURISHED)), [two])
        self.assertEqual(self.attacks(*lines(" ".join(WEAVE[:2]), WEAVE[2], *FLOURISHED)), [two], "wrapped at the width of the death log")

    def test_another_line_that_starts_the_same_is_no_flourish_and_loses_no_row(self):
        rows = lines(*FLICK[:2], "You weave a basket of reeds.", "Damage dealt: 40 (psychic).", "You weave a rope.", FLICK[-1])
        self.assertEqual(self.attacks(*rows), [("flick", 2.0, [2276, 40])])
        self.assertEqual([r[3] for r in M.whole_lines(record(*rows))], [text for _, text in rows])
        self.assertEqual([r[3] for r in M.whole_lines(record(("|", "You weave a rope.")))], ["You weave a rope."], "the last row of a record")
        whole = "You weave a Soulpiercer through the air in a dazzling display, the music of your bladesong."
        self.assertEqual([r[3] for r in M.whole_lines(record(("|", "You weave a rope."), ("|", whole)))],
                         ["You weave a rope.", whole.replace("a Soulpiercer", "your blade")], "another weave in front of a whole flourish")

    def test_a_paean_belongs_to_the_swing_behind_it(self):
        hit = (PAEAN, "Damage dealt: 564 (psychic).", "Damage dealt: 7 (poison).")
        jabs = ("Your blade's song punctuates every jab as your movements become a flurry of blows aimed at an acolyte of Life.", "Damage dealt: 2070 (physical cutting).",
                "Balance used: 1.9s.")
        rows = lines(*hit, *FLICK) + lines(*hit, *jabs)
        step = (" ".join(WEAVE).replace("a Delosian guard", "an acolyte of Life"), "Balance used: 2.0s.")         # 2026-12-17 09:47:25: a flourish has one too
        self.assertEqual(self.attacks(*lines(*hit, *step)), [("flourish", 2.0, [564, 7])])
        # the swing's own hit stays the first row: it is the figure "a hit"
        self.assertEqual(self.attacks(*rows), [("flick", 2.0, [2276, 67, 564, 7]), ("punctuate", 1.9, [2070, 564, 7])])
        _, attacks, _ = M.parse_record(record(*rows))
        flick = M.attack_rows("w", 1, {"class": "Bard"}, attacks, [], ["Warmarch"], {})[0]
        self.assertEqual((flick["dmg_plain"], flick["hit_sum"], flick["mods"]), (2914, 2276, ["Warmarch"]))

    def test_a_paean_that_kills_keeps_its_own_name(self):
        kill = lines(PAEAN, "You have scored a CRUSHING CRITICAL hit!", "Damage dealt: 6564 (psychic).", "You have slain an acolyte of Life, retrieving the corpse.",
                     "Balance used: 2.0s.")
        self.assertEqual(self.attacks(*(kill + lines(*FLICK))), [("paean", 2.0, [1641]), ("flick", 2.0, [2276, 67])])
        cut = lines(PAEAN, "Damage dealt: 564 (psychic).")
        self.assertEqual(self.attacks(*(cut + lines(*FLICK))), [("flick", 2.0, [2276, 67])], "a paean of another block is not this swing's")

    def test_the_boons_of_each_swing(self):
        held = ["Coda", "Deadly Flourish", "Patience of Mind", "Physical Mastery", "Psychic Mastery", "Shadow Tempo", "Venom Mastery", "Warmarch"]
        steps = ["Coda", "Shadow Tempo"]                       # every bladedance attack: the bonus of the back, and how often we stand there
        mind = ["Patience of Mind", "Psychic Mastery"]         # psychic damage: the flick and the paean
        for attack, want in (("flick", steps + mind + ["Physical Mastery", "Warmarch"]), ("punctuate", steps + ["Physical Mastery", "Warmarch"]),
                             ("flourish", steps + ["Deadly Flourish", "Physical Mastery", "Warmarch"]), ("paean", mind + ["Warmarch"])):
            self.assertEqual(M.changes(attack, held), sorted(want), attack)


def ripple(n, how="raw", base=1000, boons=(), sec=100):
    return {"t": "ripple", "wade": "w", "ripple": n, "class": "Serpent", "spec": None, "season": 3, "shrine": None, "sec": sec, "combat": 60.0,
            "base": base, "how": how, "din": 5, "minhp": 40, "deaths": 0, "kills": 3, "partial": 0, "boss": False, "boons": list(boons)}


HEAD = {"t": "wade", "wade": "w", "season": 3, "class": "Serpent", "spec": None, "shrine": None, "last_ripple": 8, "end": "died", "deaths": 1}


class Wade(unittest.TestCase):
    """One wade with a raw record, through rows_of_wade: the figures themselves."""
    def rows(self, held=("Toxicologist",)):
        again = [("|", "A test denizen screams out in agony, struck by the effects of a vicious venom."), ("|", "Damage dealt: 500 (poison).")]
        rows = record(*(bite(1000) + again + bite(4000, ("|", "You have scored a CRUSHING CRITICAL hit!")) + bite(30000, ("|", CARRY))))
        w = {"started": 1000, "class": "Serpent", "season": 3, "spec": None, "last_ripple": 1, "end_reason": "died", "deaths": 1}
        rip = {"ripple": 1, "started": 1000, "sec": rows[-1][0] - 1000, "combat": 60.0, "spec": None, "din": 1, "minhp": 40, "deaths": 0,
               "kills": 1, "partial": 0, "boss": 0, "dbase": None}
        damage, attacks, span = M.parse_record(rows)
        data = {"boons": [{"ripple": 1, "boon": b} for b in held], "offence": [], "ripples": [rip]}
        _, out = M.rows_of_wade(w, data, (damage, attacks, [list(span)]), [])
        return out[0], next(r for r in out if r["t"] == "ripple"), next(r for r in out if r["t"] == "attack")

    def test_base_later_and_rate(self):
        _, rip, att = self.rows()
        # plain rows 1000 and the relapse 500 (mean 750): 1000 + 500 + 4000/4 + the carried row as 750
        self.assertEqual((rip["base"], rip["how"]), (3250, "raw"))
        self.assertEqual((att["uses"], att["bal"], att["dmg_plain"], att["later"]), (3, 6.0, 3000, 500))
        g = M.attack_table([dict(att, dmg=1.0)])[("Serpent", "bite")]
        self.assertAlmostEqual(g["rate"], 3500 / 6)       # the plain figure and the relapse, not the cut one
        self.assertAlmostEqual(g["cut"], 501 / 6)

    def test_one_boon_in_two_spellings(self):
        wade, rip, att = self.rows(("Serpent's Maw", "Serpent's maw", "hoarder", "Vigorous", "Vigorous", "claws of lycanthropy"))
        self.assertEqual(rip["boons"], ["Claws of Lycanthropy", "Hoarder", "Serpent's Maw", "Vigorous", "Vigorous"])
        self.assertEqual(att["mods"], ["Hoarder", "Serpent's Maw", "Vigorous"])
        self.assertEqual((wade["shrine"], rip["shrine"]), ("Lupus", "Lupus"))


def attack(n, plain, hit, later=0.0, uses=10):
    return {"t": "attack", "wade": "w", "ripple": n, "attack": "bite", "targets": "one", "ramp": "", "class": "Serpent", "uses": uses, "bal": 2.0 * uses,
            "dmg": 1.0, "dmg_plain": plain * uses, "hit_sum": hit * uses, "hit_n": uses, "later": later * uses, "mods": []}


class Effects(unittest.TestCase):
    def test_the_figures_of_a_boon(self):
        tox = ["Toxicologist"]
        rips = {n: ripple(n, base=1000 if n < 5 else 2000, boons=tox if n >= 5 else ()) for n in range(1, 9)}
        flat = {n: dict(ripple(n), wade="flat") for n in range(1, 9)}
        s = {"ripples": list(rips.values()) + list(flat.values()), "wades": [HEAD, dict(HEAD, wade="flat")],
             "attacks": [attack(n, 1000, 1000) for n in (2, 3, 4)] + [attack(n, 900, 900, 600) for n in (5, 6, 7)]}
        out = M.boon_rows(s)
        hit = next(r for r in out if r["t"] == "attack_effect")
        self.assertEqual((hit["hit_pct"], hit["rate_pct"], hit["uses_before"], hit["uses_after"]), (-10, 50, 30, 30))
        rip = next(r for r in out if r["t"] == "ripple_effect")
        # twice the damage, against what the ripples of this depth grow without it: the mean log growth of all windows
        def win(r, a, b):
            v = [r[i] for i in range(a, b) if i in r]
            return math.log(sum(x["base"] for x in v) / sum(x["combat"] for x in v)) if len(v) > 1 else None
        grown = [win(r, n, n + 4) - win(r, n - 4, n) for r in (rips, flat) for n in range(1, 9)
                 if win(r, n - 4, n) is not None and win(r, n, n + 4) is not None]
        want = math.log(2) - sum(grown) / len(grown)
        self.assertEqual(rip["pct"], round(100 * (math.exp(want) - 1)))
        self.assertLess(rip["pct"], 100)                  # the common growth is taken out


    def test_a_change_of_class_is_no_effect_of_a_boon(self):
        held = lambda n: ["Hoarder"] if n >= 5 else []
        rips = [dict(ripple(n, base=1000 if n < 5 else 4000, boons=held(n)), **{"class": "Bard" if n < 5 else "Runewarden"}) for n in range(1, 9)]
        claws = [dict(attack(n, 1000 if n < 5 else 4000, 1000), attack="claw", **{"class": "Bard" if n < 5 else "Runewarden"}) for n in range(2, 8)]
        mixed = dict(HEAD, **{"class": "Runewarden"})
        self.assertEqual(M.boon_rows({"wades": [mixed], "ripples": rips, "attacks": claws}), [])
        one = lambda rows: [dict(r, **{"class": "Bard"}) for r in rows]
        self.assertEqual([(r["t"], r["boon"]) for r in M.boon_rows({"wades": [mixed], "ripples": one(rips), "attacks": one(claws)})],
                         [("ripple_effect", "Hoarder"), ("attack_effect", "Hoarder")], "the same rows of one class are an effect")
        self.assertEqual(M.boon_rows({"wades": [mixed], "ripples": one(rips), "attacks": []})[0]["classes"], ["Bard"])


class Store(unittest.TestCase):
    def test_a_broken_file_is_named_and_a_conflict_is_not_counted_twice(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = M.wade_file(tmp, "w")
            M.write_rows(path, [HEAD, ripple(1)])
            self.assertEqual(os.listdir(os.path.dirname(path)), ["w.jsonl"])        # no part file left
            with open(path, encoding="utf-8") as f:
                whole = f.read()
            for text, word in ((whole[:-30], "w.jsonl:2 is not whole"), ("<<<<<<< HEAD\n" + whole + "=======\n" + whole + ">>>>>>> b\n", "merge conflict")):
                with open(path, "w", encoding="utf-8") as f:
                    f.write(text)
                with self.assertRaises(SystemExit) as e:
                    M.load_store(tmp)
                self.assertIn(word, str(e.exception))

    def test_an_older_copy_does_not_reopen_a_wade(self):
        self.assertEqual(M.merge([HEAD], [dict(HEAD, end="open")])[0]["end"], "died")
        self.assertEqual(M.merge([dict(HEAD, end="open")], [HEAD])[0]["end"], "died")

    def test_a_row_only_gets_better(self):
        old = [HEAD, ripple(1, "raw", 500), ripple(2, "carry", 900)]
        new = [dict(HEAD, last_ripple=3), ripple(1, "carry", 2000), ripple(2, "raw", 400), ripple(3)]
        out = M.merge(old, new)
        self.assertEqual([(r.get("ripple"), r.get("how"), r.get("base")) for r in out[1:]], [(1, "raw", 500), (2, "raw", 400), (3, "raw", 1000)])
        self.assertEqual(M.merge(out, new), out)
        self.assertEqual(len(M.merge(out, [])), 4)        # a computer without the wade takes nothing away

    def test_write_twice_changes_once(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = M.wade_file(tmp, "w")
            self.assertTrue(M.write_rows(path, [HEAD, ripple(1)]))
            self.assertFalse(M.write_rows(path, [HEAD, ripple(1)]))

    def test_boon_effect_and_page(self):
        rows = [ripple(n, base=1000) for n in range(1, 5)] + [ripple(n, base=2000, boons=["Toxicologist"]) for n in range(5, 9)]
        with tempfile.TemporaryDirectory() as tmp:
            M.write_rows(M.wade_file(tmp, "w"), [HEAD] + rows)
            boons = M.boon_rows(M.load_store(tmp))
            tox = [r for r in boons if r["boon"] == "Toxicologist" and r["t"] == "ripple_effect"]
            self.assertEqual((tox[0]["basis"], tox[0]["n"], tox[0]["applies"]), ("base", 1, "bite"))
            self.assertGreater(tox[0]["pct"], 0)
            M.write_rows(os.path.join(tmp, "boons.jsonl"), boons)
            s = M.load_store(tmp)
            self.assertNotIn("Toxicologist", M.report(s))    # one wade is no evidence: a boon needs three
            for w in ("w2", "w3"):
                M.write_rows(M.wade_file(tmp, w), [dict(r, wade=w) for r in [HEAD] + rows])
            M.write_rows(os.path.join(tmp, "boons.jsonl"), M.boon_rows(M.load_store(tmp)))
            s = M.load_store(tmp)
            self.assertRegex(M.report(s), r"Toxicologist +base +\+\d+% .* n  3  bite")
            self.assertIn("Deepest", M.page(s))

    def test_carried_ripples_are_never_added_to_corrected_ones(self):
        s = {"ripples": [ripple(1, "raw", 600), ripple(2, "carry", 6000)]}
        self.assertEqual({k[1]: g["base"] for k, g in M.depth_table(s).items()}, {True: 600, False: 6000})


ADMIN = """read in the live game on 2026-12-23 13:59
> dpstest list
Name                 Commands
SerpentLash          garrote #
> dpstest results primary
Test            12B   16B   19B
SerpentLash     223   301   385
   (art)        319   410   460
AirBuffet             284   325
   (art)              390   427
[Type MORE if you wish to continue reading. (91% shown)]
"""


class Admin(unittest.TestCase):
    def test_columns_and_the_art_row(self):
        rows = {r["test"]: r for r in M.dpstest_rows(ADMIN, "raw.txt")}
        self.assertEqual((rows["SerpentLash"]["12B"], rows["SerpentLash"]["19B_art"], rows["SerpentLash"]["class"]), (223, 460, "Serpent"))
        self.assertEqual((rows["AirBuffet"]["12B"], rows["AirBuffet"]["16B"], rows["AirBuffet"]["19B_art"]), (None, 284, 427))
        self.assertEqual(rows["SerpentLash"]["source"], "ADMIN TEST")
        json.dumps(rows)


class Update(unittest.TestCase):
    def test_a_second_update_changes_nothing(self):
        who = {"class": "Serpent", "lvl": 100, "gold": 1, "mhp": 5000}
        t = 1798000000
        journal = [{"e": "open", "t": t, "ver": "4.7.840", "who": who},
                   {"e": "start", "t": t, "who": who},
                   {"e": "status", "t": t + 1, "n": 1, "go": True, "who": who},
                   {"e": "rip", "t": t + 101, "n": 1, "sec": 100, "cbt": 60, "nk": 3, "din": 10, "dbase": 6000, "done": True, "who": who}]
        with tempfile.TemporaryDirectory() as tmp:
            prof = os.path.join(tmp, "profile")
            os.makedirs(os.path.join(prof, "wades"))
            with open(os.path.join(prof, "wades", "a.jsonl"), "w", encoding="utf-8") as f:
                f.write("".join(json.dumps(r) + "\n" for r in journal))
            os.environ["LEVI_WADE_RAW"] = os.path.join(tmp, "noraw")
            keep = M.raw_files
            M.raw_files = lambda *a: []
            try:
                changed, s = M.update(prof, os.path.join(tmp, "store"), os.path.join(tmp, "build"))
                again, _ = M.update(prof, os.path.join(tmp, "store"), os.path.join(tmp, "build"))
            finally:
                M.raw_files = keep
                del os.environ["LEVI_WADE_RAW"]
            self.assertGreater(changed, 0)
            self.assertEqual(again, 0)
            self.assertEqual([(r["base"], r["how"]) for r in s["ripples"]], [(6000, "client")])
            self.assertEqual(s["wades"][0]["wade"], M.wade_id(t, "Serpent"))


class ClassChange(unittest.TestCase):
    """2026-12-19 and 12-20 (OURS): a wade paused as a Bard and resumed as a Runewarden, with an update between the two."""
    def test_one_wade_is_one_file_and_each_ripple_has_its_class(self):
        who = lambda cls, **kw: dict({"class": cls, "lvl": 100, "gold": 1, "mhp": 5000}, **kw)
        bard, knight = who("Bard"), who("Runewarden", knight="Sword and Shield")
        t, late = 1798000000, 1798050000

        def fought(at, n, me, **kw):
            return [{"e": "status", "t": at + 1, "n": n, "go": True, "who": me},
                    dict({"e": "rip", "t": at + 101, "n": n, "sec": 100, "cbt": 60, "nk": 3, "din": 10, "dbase": 1000 * n, "done": True}, **kw)]
        first = ([{"e": "open", "t": t, "ver": "4.7.857", "who": bard}, {"e": "start", "t": t, "who": bard}] + fought(t, 1, bard) + fought(t + 110, 2, bard)
                 + [{"e": "status", "t": t + 220, "n": 3, "go": False, "who": bard}, {"e": "pause", "t": t + 230, "n": 3}])
        then = ([{"e": "open", "t": late, "ver": "4.7.857", "who": knight}, {"e": "start", "t": late, "paused": True, "who": knight},
                 {"e": "status", "t": late + 1, "n": 3, "go": False, "who": knight}] + fought(late + 2, 3, knight))
        for named in ("Bard", "Runewarden"):               # Runewarden: a file of the older tool, named after the last class and with that class on every row
            with self.subTest(named), tempfile.TemporaryDirectory() as tmp:
                prof, store = os.path.join(tmp, "profile"), os.path.join(tmp, "store")
                os.makedirs(os.path.join(prof, "wades"))

                def update(name, rows):
                    with open(os.path.join(prof, "wades", name), "w", encoding="utf-8") as f:
                        f.write("".join(json.dumps(r) + "\n" for r in rows))
                    M.update(prof, store, os.path.join(tmp, "build"))
                    return os.listdir(os.path.join(store, "wades"))
                keep, M.raw_files = M.raw_files, lambda *a: []
                try:
                    self.assertEqual(update("a.jsonl", first), [M.wade_id(t, "Bard") + ".jsonl"])
                    if named == "Runewarden":
                        old = [dict(r, wade=M.wade_id(t, named), **{"class": named}) for r in M.read_rows(M.wade_file(store, M.wade_id(t, "Bard")))]
                        os.remove(M.wade_file(store, M.wade_id(t, "Bard")))
                        M.write_rows(M.wade_file(store, M.wade_id(t, named)), old)
                    self.assertEqual(update("b.jsonl", then), [M.wade_id(t, named) + ".jsonl"], "no second file for the same wade")
                finally:
                    M.raw_files = keep
                s = M.load_store(store)
                self.assertEqual([(r["ripple"], r["class"], r["spec"], r["base"], r["wade"]) for r in s["ripples"]],
                                 [(1, "Bard", None, 1000, M.wade_id(t, named)), (2, "Bard", None, 2000, M.wade_id(t, named)),
                                  (3, "Runewarden", "Sword and Shield", 3000, M.wade_id(t, named))])
                self.assertEqual([(w["class"], w["last_ripple"]) for w in s["wades"]], [("Runewarden", 3)])
                self.assertEqual({k[0]: g["n"] for k, g in M.depth_table(s).items()}, {"Bard, season 2": 2, "Runewarden, Sword and Shield, season 2": 1})


if __name__ == "__main__":
    unittest.main()
