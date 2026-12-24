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

    def test_claw_stacks_five_times_within_ten_seconds(self):
        claw = [("|", "You rake your claws across a test denizen, tearing deeply."), ("|", "Balance used: 1.0s."), ("P", "p")]
        _, attacks, _ = M.parse_record(record(*(claw * 7)))
        self.assertEqual([a["ramp"] for a in attacks], ["ramp"] * 5 + ["full"] * 2)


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
            self.assertIn("Toxicologist", M.report(s) + M.page(s))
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


if __name__ == "__main__":
    unittest.main()
