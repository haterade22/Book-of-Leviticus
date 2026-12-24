"""Tests for tools/fight_corpus.py: the three layers, end to end on one golden log, and the standard's invariants.

The golden log is Z5cyffxx (kb/raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt): Elmer, an Alchemist, dies
to Seurimas, a Serpent. ANOTHER PLAYER's log. Its rows below were read in the file on 2026-12-17.

    python -B tools/test_fight_corpus.py
"""
import copy
import hashlib
import json
import os
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fight_corpus as FC  # noqa: E402
import kb_timing as kb  # noqa: E402
import opponent_model as om  # noqa: E402

GOLDEN = "Z5cyffxx"
STATE = {}


def state():
    if not STATE:
        lens = FC.read_lens()
        loaded = FC.load(lens)
        STATE.update(lens=lens, loaded=loaded, data=FC.build(loaded, lens))
    return STATE


def golden():
    for log, f, evs, anns in state()["loaded"]:
        if f["id"] == GOLDEN:
            return log, f, evs, anns
    raise AssertionError("golden log missing")


def fight(fid):
    return next(x for x in state()["loaded"] if x[1]["id"] == fid)


def ann(row):
    return next(a for a in golden()[3] if a["row"] == row)


class Layer1Raw(unittest.TestCase):
    def test_every_log_is_in_the_corpus(self):
        names = {os.path.basename(f["file"]) for _, f, _, _ in state()["loaded"]}
        on_disk = {os.path.basename(p) for p in kb.glob.glob(os.path.join(kb.LOGS, "*.txt"))} | \
                  {os.path.basename(p) for p in kb.glob.glob(os.path.join(kb.OURS, "*.log"))}
        self.assertEqual(names, on_disk)

    def test_the_raw_file_is_not_changed(self):
        # Layers 2 and 3 read the evidence and never write it: the bytes are the same after a full pass over a
        # line-stamped log (prepare() cuts the stamps in memory), a client log and one of our recordings.
        paths = [os.path.join(kb.LOGS, "2026-12-07_soldier-osterrych-death.txt"),
                 os.path.join(kb.LOGS, "2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt"),
                 os.path.join(kb.OURS, "2026-11-11_101431_Mizik.log")]

        def digest():
            out = []
            for p in paths:
                with open(p, "rb") as fh:
                    out.append(hashlib.sha256(fh.read()).hexdigest())
            return out

        before = digest()
        for p in paths:
            log = kb.parse(p)
            log.id = os.path.basename(p)
            FC.prepare(log)
            events = FC.stream(log)
            FC.annotate(log, events, FC.fight_row(log, events, 3))
        self.assertEqual(digest(), before)

    def test_a_stamped_row_loses_its_stamp_and_keeps_its_time(self):
        # kb/raw/logs/2026-12-07_soldier-osterrych-death.txt row 2 (read 2026-12-17):
        # "09:52:20.390 Damage dealt: 699 (cold)."
        path = os.path.join(kb.LOGS, "2026-12-07_soldier-osterrych-death.txt")
        with open(path, encoding="utf-8") as fh:
            raw = fh.read().replace("\r", "").split("\n")
        n = next(i for i, r in enumerate(raw) if r.startswith("09:52:20.390 Damage dealt: 699 (cold)."))
        log = kb.parse(path)
        self.assertTrue(FC.prepare(log))
        self.assertEqual(log[n].text, "Damage dealt: 699 (cold).")
        self.assertAlmostEqual(log[n].own, 9 * 3600 + 52 * 60 + 20.390, places=3)


class Layer2Annotation(unittest.TestCase):
    def test_golden_attack_line(self):
        # Z5 row 196: "Seurimas quickly pricks you with his dirk." (kb_events.LINES dstab)
        a = ann(196)
        self.assertEqual((a["cat"], a["side"], a["actor"], a["ability"], a["target"]),
                         ("attack-other", "A", "Seurimas", "dstab", "Elmer"))

    def test_golden_timing(self):
        # The next prompt's stamp, kb_timing's one rule: 00:01:12.929 on Elmer's SS:mmm clock, unwrapped.
        self.assertAlmostEqual(ann(196)["t"], 72.929, places=3)

    def test_golden_blocks_are_blocks(self):
        # Z5 row 651 "Your shield completely absorbs the damage."; row 2371 "Seurimas misses you with his dirk by a hair."
        self.assertEqual((ann(651)["cat"], ann(651)["ability"]), ("block", "absorb"))
        self.assertEqual((ann(2371)["cat"], ann(2371)["ability"], ann(2371)["target"]), ("block", "miss", "Seurimas"))

    def test_every_row_has_one_known_category(self):
        for log, f, _, anns in state()["loaded"]:
            self.assertEqual(FC.validate(log, anns), [], f["id"])

    def test_violation_a_block_labelled_cure_fails(self):
        log, _, _, anns = golden()
        bad = copy.deepcopy(anns)
        row = next(a for a in bad if a["row"] == 651)
        row["cat"] = "cure-self"
        faults = FC.validate(log, bad)
        self.assertEqual(len(faults), 1)
        self.assertIn("never a cure", faults[0][1])

    def test_violation_an_unknown_category_fails(self):
        log, _, _, anns = golden()
        bad = copy.deepcopy(anns)
        bad[0]["cat"] = "fluff"
        self.assertTrue(FC.validate(log, bad))

    def test_block_outranks_attack_on_one_row(self):
        # kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt row 1467: "Grulk's attack rebounds
        # off your magical shield." kb_events.LINES makes it an attack (blocked.shield); BLOCKS makes it a block. The row
        # is a block.
        log, f, evs, anns = fight("Sentinel")
        kinds = {e["kind"] for e in evs if e["row"] == 1467}
        self.assertIn("attack", kinds)
        self.assertIn("block", kinds)
        self.assertEqual(anns[1466]["cat"], "block")

    def test_golden_block_lines(self):
        # Real block lines read in kb/raw on 2026-12-17. The expectation is written here, not derived from BLOCKS.
        golden_rows = [
            ("Sentinel", 1467, "Grulk's attack rebounds off your magical shield.", "shield"),
            ("Sentinel", 278, "You parry the attack with a deft manoeuvre.", "parry"),
            ("Sentinel", 839, "Grulk parries the attack with a deft manoeuvre.", "parry"),
            ("ours/135412_Tabethys", 8544,
             "A dizzying beam of energy strikes you as your attack rebounds off of Belaziel's shield.", "shield"),
            ("ours/112717_Tabethys", 5733, "The attack harmlessly passes through one of Akri's reflections.", "reflection"),
        ]
        for fid, row, text, kind in golden_rows:
            log, f, evs, anns = fight(fid)
            self.assertEqual(log[row - 1].text.strip(), text, fid)
            self.assertEqual((anns[row - 1]["cat"], anns[row - 1]["ability"]), ("block", kind), "%s:%d" % (fid, row))

    def test_unknown_rows_are_kept_and_queued(self):
        L = state()["data"]["learned"]
        self.assertGreater(L["unknown_queue"]["rows"], 0)
        top = L["unknown_queue"]["top"]
        self.assertEqual([q["count"] for q in top], sorted((q["count"] for q in top), reverse=True))
        cov = L["coverage"]["all"]
        self.assertEqual(cov["lines"] - cov["known"], L["unknown_queue"]["rows"])

    def test_a_stall_row_of_our_recorder_is_no_unknown_line(self):
        # ours/2026-12-21_135420_Titonus.log holds the first five `S` rows of a filed fight ("S 142 pass").
        rows = [(row.kind, a["cat"]) for log, f, _, anns in state()["loaded"] if f["id"] == "ours/135420_Titonus" for a, row in zip(anns, log)]
        self.assertEqual([cat for kind, cat in rows if kind == "S"], ["echo"] * 5)
        self.assertEqual({cat for kind, cat in rows if kind == "L"}, {"echo"})

    def test_line_stamped_log_is_timed(self):
        f = next(f for _, f, _, _ in state()["loaded"] if f["id"] == "soldier-osterrych-death")
        self.assertEqual(f["family"], "linestamp")
        self.assertTrue(f["timed"])

    def test_fight_row_of_golden(self):
        f = golden()[1]
        self.assertEqual((f["grade"], f["logger"], f["logger_class"], f["result"]),
                         ("ANOTHER PLAYER", "Elmer", "Alchemist", "loss"))
        self.assertIn({"name": "Seurimas", "class": "Serpent", "class_how": "lines"},
                      [{k: o[k] for k in ("name", "class", "class_how")} for o in f["opponents"]])


class IntentAndImpact(unittest.TestCase):
    def test_a_curing_echo_is_an_intent_joined_to_its_action(self):
        # azbErKcK (Claes) row 572 "[Curing]: SMOKE SKULLCAP", then his pipe's smoke line at 573 (kb_events.LINES "smoke").
        log, f, evs, anns = next(x for x in state()["loaded"] if x[1]["id"] == "azbErKcK")
        self.assertEqual((anns[571]["cat"], anns[571]["ability"], anns[571]["intent"]),
                         ("intent", "cure:smoke", ["Curing", "SMOKE SKULLCAP"]))
        self.assertEqual(anns[572]["cat"], "cure-self")
        rows = [r for r in state()["data"]["derived"]["intents"]
                if (r["owner"], r["system"], r["type"]) == ("theirs", "Curing", "cure:smoke")]
        self.assertTrue(rows and rows[0]["outcomes"].get("done", 0) > 0)

    def test_game_queue_line_is_not_an_intent(self):
        self.assertIsNone(FC.intent_of("[System]: Running queued free command: LVFREE"))
        self.assertEqual(FC.intent_of("[Curing]: EAT MAGNESIUM")[1], "cure:eat")

    def test_paralysis_delays_the_attack_after_balance(self):
        # kb/mechanics/foundations.md, "Tempo: what a delay buys": Claes, paralysed at the balance recovery, attacks later
        # (MEASURED 0.91 s median against 0.00 s). The generalised table must show the same direction on that clock.
        rows = [r for r in state()["data"]["derived"]["impact"]["rows"]
                if (r["grade"], r["side"], r["clock"], r["aff"]) == ("ANOTHER PLAYER", "self", "bal", "paralysis")]
        self.assertEqual(len(rows), 1)
        r = rows[0]
        self.assertFalse(r["thin"])
        self.assertGreater(r["with"]["median"], r["without"]["median"])

    def test_thin_rows_are_marked(self):
        thin_n = state()["lens"]["impact"]["thin_n"]
        for r in state()["data"]["derived"]["impact"]["rows"]:
            self.assertEqual(r["thin"], r["with"]["n"] < thin_n)


class Layer3Lens(unittest.TestCase):
    def cadence_logs(self, data):
        rows = [r for r in data["derived"]["cadence"] if (r["class"], r["who"], r["view"], r["grade"]) ==
                ("Serpent", "opponent", "lines", "ANOTHER PLAYER")]
        return rows[0]["logs"] if rows else {}

    def test_golden_feeds_the_serpent_cadence(self):
        self.assertIn(GOLDEN, self.cadence_logs(state()["data"]))

    def test_a_new_lens_rederives_without_reimport(self):
        lens = copy.deepcopy(state()["lens"])
        lens["useful"]["grades"] = ["OURS"]
        data = FC.build(state()["loaded"], lens)   # the same layers 1-2, another lens
        self.assertEqual(self.cadence_logs(data), {})
        self.assertEqual(data["derived"]["react"]["parts"]["logger ANOTHER PLAYER"]["n"], 0)
        self.assertGreater(data["derived"]["react"]["parts"]["logger OURS"]["n"], 0)

    def test_dropping_a_category_drops_its_table(self):
        lens = copy.deepcopy(state()["lens"])
        lens["useful"]["categories"].remove("attack-other")
        data = FC.build(state()["loaded"], lens)
        self.assertFalse([r for r in data["derived"]["cadence"] if r["who"] == "opponent"])
        self.assertEqual(data["derived"]["gives"], [])

    def test_dropping_intent_drops_the_join_not_the_rows(self):
        lens = copy.deepcopy(state()["lens"])
        lens["useful"]["categories"].remove("intent")
        data = FC.build(state()["loaded"], lens)
        self.assertFalse([r for r in data["derived"]["intents"] if r["system"] != "sent"])
        # layer 2 keeps them: the annotation of the golden intent row is unchanged
        log, f, evs, anns = next(x for x in state()["loaded"] if x[1]["id"] == "azbErKcK")
        self.assertEqual(anns[571]["cat"], "intent")


class EndToEnd(unittest.TestCase):
    """raw row -> annotation -> lens -> derived table -> simulator input."""

    def test_golden_reaches_the_opponent_model(self):
        log, f, evs, anns = golden()
        # 1. The raw row and its category (the golden client log).
        self.assertEqual(log[195].text.strip(), "Seurimas quickly pricks you with his dirk.")
        self.assertEqual(anns[195]["cat"], "attack-other")
        # 2. The bridge's pool is the opponents in our recordings (lens react.pool). The golden recording for it is
        # ours/2026-11-25_094536_Ficus.log: row 202 "09:45:40.284 | Ficus eats a bloodroot leaf." is his cure.
        log, f, evs, anns = fight("ours/094536_Ficus")
        self.assertEqual(log[201].text, "Ficus eats a bloodroot leaf.")
        self.assertEqual((anns[201]["cat"], anns[201]["actor"], anns[201]["ability"]), ("cure-other", "Ficus", "eat"))
        # 3. The derived table: his landing-to-eat values (opponent_model.learn_opponent + Learner) are in the pool;
        # without his recording the pooled n falls by exactly his count.
        data = state()["data"]
        mine = next(r for r in data["derived"]["cure_orders"] if r["curer"] == "Ficus" and r["role"] == "opponent")
        self.assertGreaterEqual(mine["react"]["n"], 1)
        pooled = data["derived"]["react"]["pooled"]
        without = FC.build([x for x in state()["loaded"] if x[1]["id"] != "ours/094536_Ficus"], state()["lens"])
        self.assertEqual(pooled["n"] - without["derived"]["react"]["pooled"]["n"], mine["react"]["n"])
        # 4. The simulator input: opponent_model.corpus_react reads that pooled median, as a MODEL value with its n.
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "corpus.json")
            with open(path, "w", encoding="utf-8") as fh:
                json.dump(data, fh)
            value, source = om.corpus_react(path)
        self.assertEqual(value, pooled["median"])
        self.assertTrue(source.startswith("MODEL"), source)

    def test_the_bridge_pools_opponents_only_and_drops_same_packet_eats(self):
        rc = state()["data"]["derived"]["react"]
        lens = state()["lens"]["react"]
        self.assertEqual(rc["pool"], ["opponent OURS"])
        self.assertEqual(rc["pooled"]["n"], rc["parts"]["opponent OURS"]["n"])
        self.assertGreaterEqual(rc["parts"]["opponent OURS"]["min"], lens["min_s"])
        value, source = om.corpus_react(FC.OUT_JSON)
        self.assertTrue(source.startswith("MODEL"), source)
        self.assertIn("n=%d" % rc["pooled"]["n"], source)

    def test_one_second_stamps_give_no_react(self):
        # Mystor's six logs stamp to 1 s (kb_timing FAMILIES "mystor"): too coarse for a reaction of 0.2 s.
        f = fight("EveP2TVe")[1]
        self.assertEqual(f["resolution"], 1.0)
        self.assertFalse(FC.timed_ok(f, state()["lens"]))
        rows = [r for r in state()["data"]["derived"]["cure_orders"] if r["curer"] == "Mystor"]
        self.assertTrue(rows)
        # A Mystor row has a react only when one of its fights is stamped finer than 1 s (the "Achaea Live" recording
        # filed 2026-12-19 has ms stamps); a row of 1 s fights alone has none.
        for r in rows:
            timed = [fid for fid in r.get("fights", []) if FC.timed_ok(fight(fid)[1], state()["lens"])]
            self.assertNotIn("EveP2TVe", timed)
            if not timed:
                self.assertIsNone(r["react"])

    def test_missing_corpus_falls_back_to_the_assumption(self):
        self.assertEqual(om.corpus_react(os.path.join(HERE, "no-such-corpus.json")), (0.2, "ASSUMED"))

    def test_a_stale_corpus_names_the_logs_and_the_rule(self):
        data = state()["data"]
        stale = copy.deepcopy(data)
        gone = stale["fights"].pop(0)["file"]
        stale["fights"].append(dict(stale["fights"][0], file="kb/raw/logs/2099-01-01_nobody_x-vs-y_loss_ZZZZ.txt"))
        with tempfile.TemporaryDirectory() as tmp:
            pj, pm = os.path.join(tmp, "corpus.json"), os.path.join(tmp, "corpus.md")
            with open(pj, "w", encoding="utf-8") as fh:
                fh.write(FC.dumps(stale))
            with open(pm, "w", encoding="utf-8") as fh:
                fh.write(FC.render(data))
            lines = FC.stale_reasons(pj, data)
        text = "\n".join(lines)
        self.assertIn(gone, text)            # a log the committed corpus holds and the logs do not: listed as added
        self.assertIn("2099-01-01_nobody", text)
        self.assertIn("never hand-merge corpus.json", text)

    def test_committed_corpus_is_current(self):
        # This is the whole of `fight_corpus.py --check`, and no CI step runs it a second time: both committed files
        # equal what the logs and the lens give, AND every annotated row of every log keeps the standard.
        self.assertEqual(FC.check(state()["loaded"], state()["data"]), 0)


if __name__ == "__main__":
    result = unittest.main(exit=False, verbosity=1).result
    sys.exit(0 if result.wasSuccessful() else 1)
