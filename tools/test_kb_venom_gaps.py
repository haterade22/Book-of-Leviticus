"""The weapon-venom gap page (tools/kb_venom_gaps.py): offline, on a small fake tree, plus the real tree's gate. Run: python -B tools/test_kb_venom_gaps.py"""
import json
import os
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kb_venom_gaps as vg

LOCKS = """# Locks

## Lock Affliction by Class

| Lock Affliction | Classes | Blocks |
|----------------|---------|--------|
| Weariness | Serpent, Pariah | Various |
| Voyria | Apostate, Pariah, Bard | Sip |
| Haemophilia | Magi, Sylvan | Blood |
| Recklessness | Monk | Cures |
| Paralysis | Jester, Shaman | Already in base lock |

## Cure Herb Quick Reference
"""


def record(name, skill, blurb, body, extra=""):
    return "Ability: %s (Record #1)\nAssociated skill: %s\nBlurb: %s\nSyntax: SECRETE %s\n%sAbfile:\n%s\nUseable on: adventurers\n" % (name, skill, blurb, name.upper(), extra, body)


def w(root, rel, text):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def aff(name, *kinds, via=None, venoms=None):
    return {"aff": name, "kinds": list(kinds), "via": via or ["Skill: Ability kb/raw/abadmin/x_1.txt [gives, SOURCE] :: Gives %s." % name], "venoms": venoms or []}


def make(root, matrix=None):
    w(root, vg.P_LOCKS, LOCKS)
    w(root, vg.P_HELP_WEAPONRY, "Anyone may use any weapon, and any attack")
    w(root, vg.P_HELP_TOX, "These toxins can be envenomed upon weapons to deliver")
    w(root, vg.P_LEAD419, "the inability to use weapons")
    w(root, vg.P_VENOM_WIKI, "{{Skill_detail\n |skill=[[Sumac]]\n |detail=This venom cannot be used to envenom a weapon.\n}}\n\n{{Skill_detail\n |skill=[[Kalmia]]\n |detail=Asthma.\n}}\n")
    for d in ("serpent", "pariah", "apostate", "mage", "shikudo", "tekura", "rw_2h"):
        os.makedirs(os.path.join(root, vg.P_SCRIPTS, d), exist_ok=True)
    A = vg.P_ABADMIN
    w(root, A + "/venom_kalmia_10.txt", record("Kalmia", "Venom", "Inhibits the respiratory system.", "Afflict your victim with severe asthma."))
    w(root, A + "/toxicology_kalmia_11.txt", record("Kalmia", "Toxicology", "Inhibits the respiratory system.", "Afflict your victim with severe asthma."))
    w(root, A + "/venom_gecko_12.txt", record("Gecko", "Venom", "Causes the recipient to become foully oily.", "Cause your victim to secrete foul oils."))
    w(root, A + "/toxicology_gecko_13.txt", record("Gecko", "Toxicology", "oily", "Cause your victim to secrete foul oils."))
    w(root, A + "/venom_notechis_14.txt", record("Notechis", "Venom", "Induce haemophilia in a target.", "Induce haemophilia in your target. This venom can not be used to envenom a weapon."))
    w(root, A + "/venom_scytherus_15.txt", record("Scytherus", "Venom", "A venom that thins the blood.", "A nasty venom that thins blood."))
    w(root, A + "/venom_darkshade_16.txt", record("Darkshade", "Venom", "Makes the victim allergic to sunlight.", "Give your target an allergy to sunlight."))
    w(root, A + "/toxicology_darkshade_17.txt", record("Darkshade", "Toxicology", "x", "x"))
    m = matrix or {
        "venoms": {"kalmia": {"affs": ["asthma"], "limbs": [], "weapon": True, "grade": "CODE"}, "gecko": {"affs": ["slickness"], "limbs": [], "weapon": True, "grade": "CODE"},
                   "notechis": {"affs": ["haemophilia"], "limbs": [], "weapon": False, "grade": "CODE"}, "scytherus": {"affs": ["scytherus"], "limbs": [], "weapon": True, "grade": "CODE"},
                   "darkshade": {"affs": ["darkshade"], "limbs": [], "weapon": True, "grade": "CODE"}},
        "rows": {
            "Serpent": {"skills": {"list": ["Subterfuge", "Venom"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "weariness")]
                        + [aff("darkshade", "gives")]},
            "Pariah": {"skills": {"list": ["Memorium"]}, "afflictions": [aff("paralysis", "gives"), aff("asthma", "gives"), aff("impatience", "gives"), aff("weariness", "gives"),
                                                                         aff("voyria", "gives"), aff("anorexia", "named", via=["Pestilence: Virulence kb/raw/abadmin/p_1.txt [named, SOURCE] :: Flushings = Anorexia."]),
                                                                         aff("darkshade", "named", via=["Pestilence: Virulence kb/raw/abadmin/p_1.txt [named, SOURCE] :: A = Darkshade."])]},
            "Apostate": {"skills": {"list": ["Apostasy"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "impatience", "weariness", "voyria")]
                         + [aff("slickness", "venom", venoms=["gecko via Apostasy: Envenom (kb/raw/abadmin/a_1.txt, record 1)"]),
                            aff("darkshade", "venom", venoms=["darkshade via Apostasy: Envenom (kb/raw/abadmin/a_1.txt, record 1)"])]},
            "Monk": {"skills": {"list": ["Tekura", "Shikudo"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "impatience", "weariness")]},
            "Monk/Shikudo": {"skills": {"list": ["Shikudo"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "impatience", "weariness")]},
            "Monk/Tekura": {"skills": {"list": ["Tekura"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "impatience", "weariness")]},
            "Runewarden": {"skills": {"list": ["Runelore"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "impatience", "weariness")]},
            "Runewarden/2H": {"skills": {"list": ["Runelore"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "impatience", "weariness")]},
            "Magi": {"skills": {"list": ["Elementalism"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "weariness")]
                     + [aff("haemophilia", "self")]},
        }}
    w(root, vg.P_MATRIX, json.dumps(m))


class Base(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp(prefix="vg_")
        self.addCleanup(shutil.rmtree, self.root, True)
        make(self.root)


class Parts(Base):
    def test_only_classes_with_a_script_folder(self):
        self.assertEqual(sorted(vg.script_classes(self.root)), ["Apostate", "Magi", "Monk/Shikudo", "Monk/Tekura", "Pariah", "Runewarden/2H", "Serpent"])
        shutil.rmtree(os.path.join(self.root, vg.P_SCRIPTS, "pariah"))
        self.assertNotIn("Pariah", vg.script_classes(self.root))

    def test_the_blocker_table_is_read_per_class(self):
        b = vg.blockers(self.root)
        self.assertEqual(b["Pariah"], ["weariness", "voyria"])
        self.assertEqual(b["Bard"], ["voyria"])
        self.assertEqual(b["Shaman"], ["paralysis"])

    def test_the_lock_set_has_the_truelock_weariness_and_the_blocker_once(self):
        ls = vg.lock_set("Pariah", vg.blockers(self.root))
        self.assertEqual(ls, ["paralysis", "asthma", "anorexia", "slickness", "impatience", "weariness", "voyria"])
        self.assertEqual(vg.lock_set("Shaman", vg.blockers(self.root)).count("paralysis"), 1)
        self.assertEqual(vg.lock_set("Magi", {}), vg.TRUELOCK + ["weariness"])

    def test_status_kinds(self):
        row = {"skills": {"list": ["Venom"]}, "afflictions": [aff("a", "gives"), aff("b", "venom", venoms=["b via X: Bite"]), aff("c", "named", via=["S: A kb/x [named, SOURCE] :: c."]),
                                                              aff("d", "self")]}
        self.assertEqual(vg.status_of(row, "a")[0], "GIVEN")
        self.assertEqual(vg.status_of(row, "b")[0], "VENOM-OWN")
        self.assertEqual(vg.status_of(row, "c")[0], "NAMED-ONLY")
        self.assertEqual(vg.status_of(row, "d")[0], "OTHER")
        self.assertEqual(vg.status_of(row, "e")[0], "NONE")
        row["skills"]["list"] = ["Apostasy"]
        self.assertEqual(vg.status_of(row, "b")[0], "ENVENOM-OWN")
        row["afflictions"][0]["kinds"] = ["gives", "venom"]
        self.assertEqual(vg.status_of(row, "a")[0], "GIVEN")      # a give outranks the venom route

    def test_a_given_grade_names_the_source_or_the_wiki(self):
        row = {"afflictions": [aff("a", "gives", via=["S: A kb/x [gives, WIKI] :: a."])]}
        self.assertIn("WIKI", vg.status_of(row, "a")[1])

    def test_a_record_that_forbids_a_weapon_marks_the_venom_no(self):
        f = vg.venom_facts(vg.load_matrix(self.root), self.root)
        self.assertEqual(f["notechis"]["weapon"], "NO")
        self.assertEqual(f["notechis"]["weapon_grade"], "SOURCE")       # the fixture wiki names sumac only: no corroboration claimed
        self.assertTrue(vg.wiki_forbids("sumac", self.root))
        self.assertFalse(vg.wiki_forbids("kalmia", self.root))
        self.assertFalse(vg.wiki_forbids("notechis", self.root))

    def test_a_toxicology_record_marks_the_venom_yes_and_no_record_says_unverified(self):
        f = vg.venom_facts(vg.load_matrix(self.root), self.root)
        self.assertEqual(f["kalmia"]["weapon"], "YES")
        self.assertIn("HELP 9.84", f["kalmia"]["weapon_grade"])
        self.assertEqual(f["scytherus"]["weapon"], "UNVERIFIED")

    def test_the_affliction_is_source_only_when_the_text_names_it_not_the_name_or_syntax(self):
        f = vg.venom_facts(vg.load_matrix(self.root), self.root)
        self.assertEqual(f["kalmia"]["aff_grade"]["asthma"], "SOURCE")
        self.assertEqual(f["scytherus"]["aff_grade"]["scytherus"], "CODE")    # only the name and the syntax say Scytherus
        self.assertEqual(f["darkshade"]["aff_grade"]["darkshade"], "SOURCE")  # 'sunlight' is a form of darkshade
        self.assertEqual(f["gecko"]["aff_grade"]["slickness"], "SOURCE")      # 'oils'

    def test_blurb_and_body_skip_name_syntax_and_ingredients(self):
        t = record("Gecko", "Venom", "the blurb", "the body", extra="Extra info: Ingredients: slickness\n")
        got = vg.blurb_and_body(t)
        self.assertIn("the blurb", got)
        self.assertIn("the body", got)
        self.assertNotIn("slickness", got)
        self.assertNotIn("SECRETE", got)


class Gaps(Base):
    def test_a_class_that_gives_everything_has_no_gap(self):
        c = vg.analyse(self.root)["classes"]["Serpent"]
        self.assertEqual([g["aff"] for g in c["gaps"]], ["impatience"])           # the only lock affliction that the fixture row lacks
        self.assertEqual(vg.analyse(self.root)["classes"]["Apostate"]["gaps"][0]["aff"], "slickness")

    def test_a_spec_folder_is_read_at_its_own_row_not_the_merged_class_row(self):
        r = vg.analyse(self.root)["classes"]
        self.assertNotIn("Monk", r)
        self.assertNotIn("Runewarden", r)
        self.assertEqual([g["aff"] for g in r["Monk/Shikudo"]["gaps"]], ["slickness", "recklessness"])   # Tekura gives slickness, Shikudo does not
        self.assertEqual([g["aff"] for g in r["Monk/Tekura"]["gaps"]], ["recklessness"])
        self.assertEqual([g["aff"] for g in r["Runewarden/2H"]["gaps"]], ["slickness"])
        self.assertEqual(r["Monk/Shikudo"]["folders"], ["shikudo"])
        self.assertEqual(r["Monk/Shikudo"]["lock"], vg.TRUELOCK + ["weariness", "recklessness"])   # the blocker of the base class Monk

    def test_a_venom_no_record_places_on_a_weapon_never_closes_a_gap(self):
        m = vg.load_matrix(self.root)
        m["venoms"]["scytherus"]["affs"] = ["slickness"]            # scytherus has no Toxicology record: weapon UNVERIFIED
        m["venoms"]["gecko"]["affs"] = []
        w(self.root, vg.P_MATRIX, json.dumps(m))
        r = vg.analyse(self.root)["classes"]["Apostate"]
        g = {x["aff"]: x for x in r["gaps"]}["slickness"]
        self.assertFalse(g["closed"])
        self.assertEqual([v for v, _f in g["maybe"]], ["scytherus"])
        text = vg.render(self.root)
        self.assertIn("unverified (no record says scytherus goes on a weapon)", text)
        self.assertIn("slickness (unverified venom)", text)
        pariah = text.split("### Pariah")[1].split("###")[0]
        self.assertIn("| slickness | NONE | scytherus (weapon: UNVERIFIED; affliction CODE) | NO: the class cannot wield a weapon |", pariah)

    def test_a_spec_of_a_class_that_cannot_wield_cannot_wield(self):
        m = vg.load_matrix(self.root)
        m["rows"]["Pariah/Sand"] = m["rows"]["Pariah"]
        w(self.root, vg.P_MATRIX, json.dumps(m))
        old = dict(vg.SPEC_ROW)
        vg.SPEC_ROW["pariah"] = "Pariah/Sand"
        try:
            c = vg.analyse(self.root)["classes"]["Pariah/Sand"]
        finally:
            vg.SPEC_ROW.clear()
            vg.SPEC_ROW.update(old)
        self.assertTrue(c["cannot_wield"])
        self.assertIn("voyria", c["lock"])

    def test_a_gap_is_closed_by_a_weapon_venom_that_gives_it(self):
        g = {x["aff"]: x for x in vg.analyse(self.root)["classes"]["Apostate"]["gaps"]}
        self.assertTrue(g["slickness"]["closed"])
        self.assertEqual([v for v, _f in g["slickness"]["venoms"]], ["gecko"])

    def test_no_venom_gives_impatience(self):
        g = {x["aff"]: x for x in vg.analyse(self.root)["classes"]["Serpent"]["gaps"]}
        self.assertFalse(g["impatience"]["closed"])
        self.assertEqual(g["impatience"]["venoms"], [])

    def test_a_venom_that_cannot_go_on_a_weapon_does_not_close_the_gap(self):
        g = {x["aff"]: x for x in vg.analyse(self.root)["classes"]["Magi"]["gaps"]}
        self.assertEqual([v for v, _f in g["haemophilia"]["venoms"]], ["notechis"])
        self.assertFalse(g["haemophilia"]["closed"])

    def test_a_class_that_cannot_wield_has_no_closed_gap(self):
        g = {x["aff"]: x for x in vg.analyse(self.root)["classes"]["Pariah"]["gaps"]}
        self.assertTrue(g["slickness"]["usable"])        # a weapon venom (gecko) gives it ...
        self.assertFalse(g["slickness"]["closed"])       # ... and the Pariah cannot use it

    def test_a_named_only_affliction_is_a_gap_and_says_so(self):
        g = {x["aff"]: x for x in vg.analyse(self.root)["classes"]["Pariah"]["gaps"]}
        self.assertEqual(g["anorexia"]["status"], "NAMED-ONLY")
        self.assertEqual(g["slickness"]["status"], "NONE")

    def test_a_missing_matrix_row_is_reported_not_skipped(self):
        os.makedirs(os.path.join(self.root, vg.P_SCRIPTS, "bard"), exist_ok=True)
        self.assertEqual(vg.analyse(self.root)["missing_rows"], ["Bard"])
        self.assertTrue(any("no row Bard" in p for p in vg.problems(self.root)))


class Page(Base):
    def test_the_page_has_one_summary_line_per_class_and_the_pariah_mark(self):
        text = vg.render(self.root)
        for k in ("Apostate", "Magi", "Pariah", "Serpent", "Monk/Shikudo", "Monk/Tekura", "Runewarden/2H"):
            self.assertIn("| %s |" % k, text)
        self.assertIn("NO (SINGLE)", text)
        self.assertIn("classlead 419", text)
        self.assertIn("CONFLICT", text)

    def test_a_class_with_no_gap_says_why_with_its_sources(self):
        os.makedirs(os.path.join(self.root, vg.P_SCRIPTS, "shaman"), exist_ok=True)
        m = vg.load_matrix(self.root)
        m["rows"]["Shaman"] = {"skills": {"list": ["Curses"]}, "afflictions": [aff(a, "gives") for a in ("paralysis", "asthma", "anorexia", "slickness", "impatience", "weariness")]}
        w(self.root, vg.P_MATRIX, json.dumps(m))
        text = vg.render(self.root)
        sec = text.split("### Shaman")[1].split("###")[0]
        self.assertIn("No gaps", sec)
        self.assertIn("- impatience: GIVEN Skill: Ability (SOURCE)", sec)

    def test_darkshade_table_separates_own_give_weapon_only_and_no_route(self):
        text = vg.render(self.root)
        sec = text.split("## Darkshade: the universal route")[1]
        rows = {ln.split("|")[1].strip(): ln for ln in sec.splitlines() if ln.startswith("| ") and not ln.startswith("| Class") and "---" not in ln}
        self.assertIn("gives it itself", rows["Serpent"])
        self.assertIn("own Envenom ability", rows["Apostate"])
        self.assertIn("only by the weapon venom", rows["Magi"])
        self.assertIn("NO route", rows["Pariah"])
        self.assertIn("unclear", rows["Pariah"])

    def test_the_venom_table_marks_no_weapon_venoms(self):
        text = vg.render(self.root)
        self.assertTrue([ln for ln in text.splitlines() if ln.startswith("| notechis ") and "NO:" in ln])
        self.assertTrue([ln for ln in text.splitlines() if ln.startswith("| scytherus ") and "UNVERIFIED" in ln])


class Gate(Base):
    def run_main(self, *args):
        import io
        buf, old = io.StringIO(), sys.stdout
        sys.stdout = buf
        try:
            code = vg.main(list(args) + ["--root", self.root])
        finally:
            sys.stdout = old
        return code, buf.getvalue()

    def test_check_fails_with_no_page_then_passes_after_writing(self):
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("stale", out)
        self.assertEqual(self.run_main()[0], 0)
        self.assertEqual(self.run_main("--check")[0], 0)

    def test_check_fails_on_an_edited_page(self):
        self.run_main()
        p = os.path.join(self.root, vg.OUT)
        with open(p, "a", encoding="utf-8") as f:
            f.write("edit\n")
        self.assertEqual(self.run_main("--check")[0], 1)

    def test_check_fails_when_a_source_line_is_gone(self):
        self.run_main()
        for rel, word in ((vg.P_LEAD419, "inability to use weapons"), (vg.P_HELP_WEAPONRY, "Anyone may use"), (vg.P_HELP_TOX, "envenomed upon")):
            good = vg.read(rel, self.root)
            w(self.root, rel, "nothing")
            code, out = self.run_main("--check")
            self.assertEqual(code, 1, rel)
            self.assertIn(rel, out)
            w(self.root, rel, good)
        self.assertEqual(self.run_main("--check")[0], 0)

    def test_check_fails_on_a_venom_with_no_record(self):
        self.run_main()
        m = vg.load_matrix(self.root)
        m["venoms"]["ghost"] = {"affs": ["x"], "limbs": [], "weapon": True, "grade": "CODE"}
        w(self.root, vg.P_MATRIX, json.dumps(m))
        code, out = self.run_main("--check")
        self.assertEqual(code, 1)
        self.assertIn("venom ghost has no ABADMIN record", out)

    def test_check_fails_when_the_matrix_is_missing(self):
        os.remove(os.path.join(self.root, vg.P_MATRIX))
        self.assertIn("%s is missing or not JSON" % vg.P_MATRIX, vg.problems(self.root))


class RealTree(unittest.TestCase):
    """The page in the repository: current, and the facts the maintainer's rule rests on."""

    def test_the_real_page_is_current(self):
        self.assertEqual(vg.problems(), [])
        self.assertEqual(vg.read(vg.OUT).replace("\r", ""), vg.render())

    def test_the_three_wiki_named_venoms_cannot_go_on_a_weapon(self):
        f = vg.venom_facts(vg.load_matrix())
        for v in ("sumac", "camus", "notechis"):
            self.assertEqual(f[v]["weapon"], "NO", v)

    def test_no_venom_gives_impatience(self):
        self.assertEqual([v for v, f in vg.venom_facts(vg.load_matrix()).items() if "impatience" in f["affs"]], [])

    def test_every_script_class_has_a_summary_line_and_the_pariah_cannot_wield(self):
        r = vg.analyse()
        self.assertEqual(r["missing_rows"], [])
        self.assertTrue(r["classes"]["Pariah"]["cannot_wield"])
        self.assertFalse(r["classes"]["Serpent"]["cannot_wield"])
        for k in vg.script_classes():
            self.assertIn(k, r["classes"])

    def test_the_blademaster_strikes_give_asthma_anorexia_and_slickness(self):
        # Wave B2: the Striking records say it in other words ("unable to breathe"), so RECORD_GIVES holds them. Break-back:
        # an empty RECORD_GIVES makes the three gaps again.
        r = vg.analyse()["classes"]["Blademaster"]
        self.assertEqual([g["aff"] for g in r["gaps"]], ["impatience"])
        held = {a: ev for a, st, ev in r["held"]}
        self.assertIn("Striking: Throat 280", held["asthma"])
        self.assertIn("Striking: Stomach 281", held["anorexia"])
        self.assertIn("Striking: Underarm 282", held["slickness"])

    def test_a_record_give_whose_quote_is_gone_fails_the_check(self):
        keep = dict(vg.RECORD_GIVES)
        try:
            vg.RECORD_GIVES[("Blademaster", "asthma")] = ("no such words in the record", "kb/raw/abadmin/striking_throat_280.txt",
                                                          "Striking: Throat 280", "SOURCE")
            self.assertTrue(any("RECORD_GIVES Blademaster asthma" in b for b in vg.problems()))
        finally:
            vg.RECORD_GIVES.clear()
            vg.RECORD_GIVES.update(keep)


if __name__ == "__main__":
    unittest.main(verbosity=1)
