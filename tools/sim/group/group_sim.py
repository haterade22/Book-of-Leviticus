#!/usr/bin/env python3
"""group_sim.py -- the group truelock simulator: N allies (1 to 4) and our seat on one target, in the whole-fight engine.

    /c/Python314/python -B tools/sim/group/group_sim.py                      # the main table, 100 seeds a cell
    /c/Python314/python -B tools/sim/group/group_sim.py --seeds 40 --ours Serpent --group aff2
    /c/Python314/python -B tools/sim/group/group_sim.py --set seen=0.2 --set truelock_kill=10
    /c/Python314/python -B tools/sim/group/group_sim.py --order stick       # the engine with the stick-first rule (slower)
    /c/Python314/python -B tools/sim/group/group_sim.py --trace --ours Shaman --group aff2 --victim monk --policy group
    /c/Python314/python -B tools/sim/group/group_sim.py --ours Alchemist --group solo --group aff2 --alch-phlegm 8
    /c/Python314/python -B tools/sim/group/group_sim.py --ours Magi --group alch1 --class-row Alchemist=paralysis,asthma

The victim is theorycraft's model (kb/sim/rules.json: cure clocks, channels, SSC priorities and delays) with the class
cures of tools/pariah_sim.py victim_model. Our seat's ENGINE and GROUP policies call the REAL engine
(src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua, ataxiaGroupLock.choose) under lupa. FIXED
is our class's `sr` order today, written below from the code with its file:line. Every number is MODEL, UNCHECKED: the
inputs and their tags are in params.json, the model's limits in .claude/projects/group-lock/README.md.
"""
import argparse
import json
import os
import statistics
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(os.path.dirname(HERE))
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import theorycraft as tc  # noqa: E402
import pariah_sim as ps  # noqa: E402

ENGINE_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "012_Group_Lock_Engine.lua")
GROUP_LUA = os.path.join(HERE, "group.lua")
# The Magi piece table (wave B1): our Magi seat's ENGINE and GROUP policies build their spec from it each action.
# The class specs read from the shipped Lua (the table literal after `<name> = {`), not copied.
RW_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "dwc_runie",
                      "009_Runewarden_Group_Lock.lua")
MONK_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "monk", "005_Monk_Group_Lock.lua")
LIVE_SPECS = {
    "Serpent": (os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "serpent",
                             "002_Serpent_Offense.lua"), "serpent.GROUP_SPEC"),
    # Wave B2 (2026-12-17): the Runewarden's three bladed specs, read from dwc_runie/009.
    "Runewarden-DWC": (RW_LUA, "rwGroupLock.DWC_SPEC"),
    "Runewarden-SnB": (RW_LUA, "rwGroupLock.SNB_SPEC"),
    "Runewarden-2H": (RW_LUA, "rwGroupLock.TWOHANDED_SPEC"),
    # Wave B2 (2026-12-17): the strikes on POMMELSTRIKE; CHEST is a first step whose `step` (hypochondria) lands, and the
    # victim runs the hypochondria chain to impatience (tools/sim/fight.lua, rule timed.hypochondria).
    "Blademaster": (os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "blademaster",
                                 "005_CC_BM_Ice.lua"), "blademaster.GROUP_SPEC"),
    # Wave B3 (2026-12-17): the Psion's weave, preparation and free psionic (psion/003). The literal is the table before
    # the press's conditions (psionGroupLock.spec: OVERHAND's impatience needs a prone or stupid target, EXSANGUINATE's
    # anorexia and COMBUSTION's bloodfire need bleeding, COMBUSTION full transcendence), which this model does not have:
    # an UPPER bound.
    "Psion": (os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "psion",
                           "003_Psion_Group_Lock.lua"), "psionGroupLock.GROUP_SPEC"),
    # Wave B3 (2026-12-17): the Monk's two specs, read from ataxia/monk/005. Tekura gives impatience and paralysis by MIND
    # (equilibrium); the Shikudo table holds every form's strike at once (an UPPER bound: live, a round has only its form's
    # strikes, and a MIND round carries no combo).
    "Monk-Tekura": (MONK_LUA, "monkGroupLock.TEKURA_SPEC"),
    "Monk-Shikudo": (MONK_LUA, "monkGroupLock.SHIKUDO_SPEC"),
}


def live_spec(lua, cls):
    """The GROUP_SPEC of a class, executed from its shipped file: the table literal after `<name> = {`."""
    path, name = LIVE_SPECS[cls]
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    at = text.index(name + " = {")
    start = text.index("{", at)
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return tc.py(lua.execute("return " + text[start:i + 1]))
    raise SystemExit("group_sim: no table literal for %s in %s" % (name, path))


MAGI_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "mage", "008_Magi_Group_Lock.lua")
# Wave B3 (2026-12-17): the Depthswalker group round, its piece table (depthswalkerGroup.SPEC) and its slot map
# (depthswalkerGroup.assign), executed from the shipped file.
DW_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "depthswalker", "016_DW_Group.lua")
# The Alchemist lock round (wave B3): our Alchemist seat's ENGINE and GROUP policies call alchemistLock.round from it.
ALCH_LUA = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "class_things", "007_Alchemist_Lock.lua")
PARAMS = os.path.join(HERE, "params.json")

SEEDS = 100
POLICIES = ("fixed", "engine", "group")
VICTIMS = ("monk", "runewarden", "alchemist", "depthswalker", "priest")

# What our seat can give in the ENGINE and GROUP policies: piece -> its command (the spec a class hands the engine).
# per: pieces an action. Sources: kb/classes/abadmin.json (records named in params.json "period").
SPECS = {
    # The LIVE serpent.GROUP_SPEC, read from serpent/002 (LIVE_SPECS), so the two cannot drift (the review's state F1: an
    # impatience piece here hid that the live spec has none). The IMPULSE gives impatience outside the spec, as live:
    # group.lua takes one of the two slots for it while impatience is missing (a MODEL of "when eligible").
    "Serpent": {"per": 2, "live": "Serpent", "impulse": "impatience"},
    # Slickness: Aspar's COAGULATION on a bleeding target (shaman/028 groupSpec, wave B2). This model has no bleeding and
    # our group round never bloodlets, so the seat says it cannot, as the live spec does then (`cannot`): the engine's
    # Shaman row lists slickness for an ALLY Shaman.
    "Shaman": {"per": 1, "pieces": {"paralysis": "paralyse", "asthma": "asthma", "impatience": "impatience",
                                    "anorexia": "anorexia", "weariness": "weariness"},
               "cannot": {"slickness": "the target does not bleed (no bleeding in this model)"}},
    "Apostate": {"per": 2, "pieces": {"paralysis": "paralysis", "asthma": "asthma", "impatience": "impatience",
                                      "anorexia": "anorexia", "weariness": "weariness",
                                      "slickness": {"cmd": "sicken", "needHeld": ["paralysis"]}}},
    "Pariah": {"per": 1, "pieces": {"paralysis": "trace serpent", "asthma": "trace jackal", "impatience": "trace skein",
                                    "weariness": "trace nest"}},
    # mage/008 magiGroupLock.spec, built from the seat's resonance each action (group.lua, "MAGI"); these pieces are only
    # the names the table can give.
    "Magi": {"per": 1, "magi": True, "pieces": {"slickness": "mudslide", "paralysis": "mudslide", "asthma": "freeze",
                                                "anorexia": "mudslide", "weariness": "dehydrate"}},
    # bard/002 bard.GROUP_SPEC (wave B1, 2026-12-17): a refrain AND a blade move each round; the move gives anorexia
    # (JAB torso from the back), paralysis (HIGHSUN from the back) or asthma (JAB torso from the side) only from those
    # positions, which this model does not have. per 2 is the upper bound (a second piece every round); --bard-per 1 the
    # lower (the refrain only). The Sunset's impatience needs limb preps, not modelled: left out.
    "Bard": {"per": 2, "pieces": {"paralysis": "paean", "asthma": "ode", "slickness": "ghazal",
                                  "anorexia": "jab torso (back)"}},
    # Wave B2: the Runewarden specs, their LIVE tables (dwc_runie/009). DWC: two venoms a DSL. SnB: the shield attack
    # (paralysis, then asthma) and the slice's venom: per 2 is an UPPER bound (with both shield pieces held the shield
    # gives no piece). 2H: one venom on each bastard hit.
    "Runewarden-DWC": {"per": 2, "live": "Runewarden-DWC"},
    "Runewarden-SnB": {"per": 2, "live": "Runewarden-SnB"},
    "Runewarden-2H": {"per": 1, "live": "Runewarden-2H"},
    # blademaster/005 blademaster.GROUP_SPEC (wave B2): a lock round is POMMELSTRIKE + the strike (period: Blademaster,
    # 1.50 s BASE), a damage round the LEGSLASH of the leg prep (bm_slash, 2.50 s BASE).
    "Blademaster": {"per": 1, "live": "Blademaster", "damage_period": "bm_slash"},
    # depthswalker/016 depthswalkerGroup.SPEC (wave B3): a reap carries a venom AND an instill rung (group.lua, "DEPTHSWALKER");
    # the impatience step is the depression instill (--dw-impatience, --dw-paralysis-first).
    "Depthswalker": {"per": 1, "dw": True},
    # class_things/007 alchemistLock.round (wave B3): the humour action and the TRUEWRACK pair of the shipped round, on the
    # seat's own humour counts (group.lua, "ALCHEMIST"). FIXED is the `sr` before wave B3 (006 v4.7.725), written there.
    "Alchemist": {"per": 2, "alch": True},
    # psion/003 psionGroupLock.GROUP_SPEC (wave B3): a weave and its preparation each round (per 2, an upper bound: the
    # two must fall in different slots, which this model does not check).
    "Psion": {"per": 2, "live": "Psion"},
    # ataxia/monk/005 (wave B3). Tekura: one MIND command an action (1.50 s, MIND IMPATIENCE); its damage action (KAI
    # ENFEEBLE, KAI CRIPPLE, the zz combo) at the Monk row's period (2.5 s, MODEL). Shikudo: two staff strikes a combo
    # (2.1 s, Mystor's): per 2 is the upper bound.
    "Monk-Tekura": {"per": 1, "live": "Monk-Tekura", "damage_period_of": "Monk"},
    "Monk-Shikudo": {"per": 2, "live": "Monk-Shikudo"},
    # dragon/001 dragonRoutes.groupSpec (wave B3, 2026-12-17): a REND's venom and the delayed DRAGONCURSE each round
    # (period: Dragon, REND 2.50 s BASE); impatience by the curse only. per 2 is an UPPER bound: the curse goes when no
    # earlier curse awaits its strike, and its period is live check 431.
    "Dragon": {"per": 2, "pieces": {"impatience": "dragoncurse impatience", "paralysis": "curare", "asthma": "kalmia",
                                    "slickness": "gecko", "anorexia": "slike", "weariness": "vernalius",
                                    "stupidity": "aconite", "recklessness": "eurypteria", "voyria": "voyria"}},
}

# A FIXED order of venom PAIRS (group.lua, seat.pairs): the Runewarden Dual Cutting `sr` before wave B2 took
# dwc/003 runeGroupLock.selectVenoms (asthma -> curare+kalmia, slickness or anorexia -> slike+gecko, paralysis ->
# curare+kalmia) and curare+kalmia once the four were held (dwc_runie/007 before B2).
PAIRS = {
    "Runewarden-DWC": ([{"when": "asthma", "give": ["paralysis", "asthma"]},
                        {"when": "slickness", "give": ["anorexia", "slickness"]},
                        {"when": "anorexia", "give": ["anorexia", "slickness"]},
                        {"when": "paralysis", "give": ["paralysis", "asthma"]}], ["paralysis", "asthma"]),
}

# FIXED: our `sr` order today, as the code picks (a row: the piece, and the pieces that must be held first).
FIXED = {
    # serpent/002_Serpent_Offense.lua:1193-1214 pickVenomGroup; impatience by the group IMPULSE (:2598), placed after the
    # weariness step here (a MODEL of "when eligible").
    "Serpent": [("paralysis", []), ("asthma", []), ("slickness", ["asthma"]), ("weariness", []),
                ("impatience", ["asthma"]), ("anorexia", ["impatience", "slickness", "asthma"]), ("slickness", []),
                ("asthma", [])],
    # shaman/028_Shaman_Offense.lua:113-131 GROUP_PRIORITY and :520-560 selectGroupCurses: anorexia only behind its gate.
    "Shaman": [("impatience", []), ("anorexia", ["asthma", "slickness", "impatience"]), ("asthma", []),
               ("paralysis", []), ("weariness", [])],
    # apostate/015_CC_Apostate.lua:509-560 (the survey): curse 2 paralysis first; impatience, asthma, sicken, anorexia.
    "Apostate": [("paralysis", []), ("impatience", []), ("asthma", []), ("slickness", ["paralysis"]), ("anorexia", []),
                 ("weariness", [])],
    # pariah/002_Pariah_Group.lua:109-145: fissure, virulence, sting, wrack. No truelock piece: damage.
    "Pariah": [],
    # The Magi `sr` before wave B1 (v4.7.722 and earlier, mage/004 selectGroupSpell): damage spells, no lock piece.
    "Magi": [],
    # bard/001_LeviBard.lua:93-96 REFRAIN_AFFS, then bard/002 the blade's damage.
    "Bard": [("paralysis", []), ("asthma", []), ("slickness", [])],
    # Runewarden DWC before B2: PAIRS above.
    "Runewarden-DWC": [],
    # Runewarden SnB before B2 (dwc_runie/008 shieldAttack, VENOMS): smash mid, drive; slice kalmia, gecko, slike, then
    # prefarar and xentio (no truelock piece; left out, so this FIXED is an upper bound) and vernalius.
    "Runewarden-SnB": [("paralysis", []), ("asthma", []), ("slickness", []), ("anorexia", []), ("weariness", [])],
    # Runewarden 2H before B2 (rw_2h/001 config.venoms): euphorbia (nausea), kalmia, xentio (clumsiness),
    # prefarar (sensitivity), gecko after asthma.
    "Runewarden-2H": [("nausea", []), ("asthma", []), ("clumsiness", []), ("sensitivity", []), ("slickness", ["asthma"])],
    # blademaster/005 selectStrikeGroupDamage before wave B2: every round a LEGSLASH (bm_slash) with HAMSTRING, then NECK.
    # Hamstring is no piece: paralysis is the one piece.
    "Blademaster": [("paralysis", [])],
    # depthswalker/016 depthswalkerGroup.VENOMS, the reap venom of the `sr` before wave B3 (sensitivity is no piece); the
    # instill is 015 selectInstillDamage (group.lua dwDamageInstill).
    "Depthswalker": [("paralysis", []), ("asthma", []), ("sensitivity", []), ("slickness", []), ("anorexia", []),
                     ("weariness", [])],
    # class_things/006 before wave B3 (v4.7.725 decide/wrackAction): its own seat code in group.lua (the sanguine gate).
    "Alchemist": [],
    # psion/002 before wave B3: the preparation's paralysis (then asthma), OVERHAND (impatience on a prone target), then
    # DEATHBLOW's asthma (psionGroup.mainAction rungs 5-7, wantPrepare).
    "Psion": [("paralysis", []), ("impatience", []), ("asthma", [])],
    # Tekura's sr before wave B3 (tekura/002 runGroup): KAI ENFEEBLE, KAI CRIPPLE, else the zz combo. No truelock piece.
    "Monk-Tekura": [],
    # Shikudo's sr before wave B3 (shikudo/007, Mystor's route): Rain's kuro (weariness), Oak's livestrike and ruku torso
    # (asthma, slickness), MIND IMPATIENCE once two afflictions are on (shikudo.STUCK_NEEDED), Oak's nervestrike, Willow's
    # hiraku after impatience (anorexia). The form moves are not modelled: an upper bound.
    "Monk-Shikudo": [("weariness", []), ("asthma", []), ("slickness", []), ("impatience", ["asthma", "slickness"]),
                     ("paralysis", ["asthma", "slickness"]), ("anorexia", ["impatience"])],
    # Dragon: no `sr` branch before wave B3. The only Dragon round was the old `rag` alias (rageblade/001 rageprios):
    # its venom chain (curare, gecko after asthma, kalmia, slike after impatience and slickness) with its curse chain
    # (paralysis, impatience, asthma, weariness), two pieces a round.
    "Dragon": [("paralysis", []), ("impatience", []), ("asthma", []), ("slickness", ["asthma"]), ("weariness", []),
               ("anorexia", ["impatience", "slickness"])],
}

# The allies: each a class with its order (the engine's CLASS_GIVES order) and its role.
GROUPS = {
    "aff1": ["Serpent"],
    "aff2": ["Apostate", "Shaman"],
    "mixed2": ["Infernal", "Psion"],
    "dmg2": ["Blademaster", "Monk"],
    "aff3": ["Serpent", "Apostate", "Shaman"],
    "mixed4": ["Serpent", "Blademaster", "Magi", "Psion"],
    "dmg4": ["Blademaster", "Monk", "Psion", "Runewarden"],
    # Wave B3 review F4: one Depthswalker ally, whose CLASS_GIVES row now names impatience as `slow` (--dw-row).
    "dw1": ["Depthswalker"],
    # Our seat alone (wave B3): the solo round (`zz`) against the same victims.
    "solo": [],
    # One Alchemist ally (wave B3 review, L1): what CLASS_GIVES Alchemist's row does to our seat's engine pick.
    "alch1": ["Alchemist"],
}


def load_params():
    with open(PARAMS, encoding="utf-8") as fh:
        raw = json.load(fh)
    return {k: v["value"] for k, v in raw.items() if not k.startswith("_")}


class Sim:
    def __init__(self, order_by="order", pieces=None):
        self.engine = tc.Engine()
        lua = self.engine.lua
        with open(ENGINE_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        self.G = lua.globals().ataxiaGroupLock
        self.G.ORDER_BY = order_by
        if pieces:
            # A tie-break order to try (--pieces): the engine's G.PIECES, replaced for this run only.
            if sorted(pieces) != sorted(tc.py(self.G.PIECES)):
                raise SystemExit("group_sim: --pieces must name the five truelock pieces")
            self.G.PIECES = lua.table_from(pieces)
        with open(MAGI_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        with open(DW_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        self.DG = lua.globals().depthswalkerGroup
        with open(ALCH_LUA, encoding="utf-8") as fh:
            lua.execute(fh.read())
        # REAVE is not modelled: a truelock kills after truelock_kill for every seat (the comparison stays even).
        self.AL = lua.globals().alchemistLock
        self.AL.config.reave = False
        with open(GROUP_LUA, encoding="utf-8") as fh:
            self.GS = lua.execute(fh.read()).wire(self.engine.V, self.G)
        self.rules = tc.load_rules()
        self.gives = tc.py(self.G.CLASS_GIVES)

    def seat_ours(self, cls, policy, p):
        spec = SPECS[cls]
        if spec.get("dw"):
            full = self.DG.SPEC
        elif spec.get("live"):
            full = live_spec(self.engine.lua, spec["live"])
        elif spec.get("alch"):
            full = None  # group.lua builds it each action (alchemistLock.spec from the seat's tempers)
        else:
            pieces = {}
            for aff, cmd in spec["pieces"].items():
                pieces[aff] = dict(cmd) if isinstance(cmd, dict) else {"cmd": cmd}
                pieces[aff]["cost"] = p["period"][cls]
            # class: the engine's giverOf reads our class's CLASS_GIVES row, as the live specs name their class.
            full = {"class": cls, "pieces": pieces}
            if spec.get("cannot"):
                full["cannot"] = dict(spec["cannot"])
        order = [{"aff": a, "need": need} for a, need in FIXED[cls]]
        # The Bard's FIXED (the sr before wave B1) gave the refrain's piece only: its move was the damage flick or jab.
        per = 1 if (cls == "Bard" and policy == "fixed") else spec["per"]
        # The Runewarden specs' periods are their own parameter (params.json rw_period, wave B2).
        period = p["period"][cls] if cls in p["period"] else p["rw_period"][cls]
        damage_period = p[spec["damage_period"]] if spec.get("damage_period") else None
        if spec.get("damage_period_of"):
            # A seat whose damage round is another class row's period (the Monk-Tekura seat: the Monk row, wave B3).
            damage_period = p["period"][spec["damage_period_of"]]
        # The Blademaster's FIXED (the sr before wave B2) sent every round as a LEGSLASH; the Tekura's (before wave B3) its
        # kai and combo ladder.
        if cls in ("Blademaster", "Monk-Tekura") and policy == "fixed":
            period = damage_period
        seat = {"cls": cls, "ours": True, "policy": policy, "period": period, "per": per, "damagePeriod": damage_period,
                "order": order, "spec": full, "dmg": p["damage_hit"], "lockDmg": p["lock_hit"],
                "magi": bool(spec.get("magi")), "alch": bool(spec.get("alch")), "impulse": spec.get("impulse"), "dw": bool(spec.get("dw"))}
        if cls in PAIRS:
            seat["pairs"], seat["pairsElse"] = PAIRS[cls]
        return seat

    def seat_ally(self, cls, p, k):
        row = self.gives.get(cls)
        role = tc.py(self.G.roleOf(cls))
        role = role[0] if isinstance(role, (list, tuple)) else role
        # A piece the class gives only slowly (the row's `slow`: the Blademaster's impatience through hypochondria) is left
        # out of the ally's order: the ally model lands a piece at once.
        slow = (row or {}).get("slow") or {}
        order = [] if (row is None or role == "damage") else [{"aff": a} for a in row["pieces"] if a not in slow]
        per = row["per"] if row else 1
        # Allies start spread over one period (MODEL): they do not all act at the first moment.
        return {"cls": cls, "ours": False, "policy": "fixed", "period": p["period"].get(cls, 2.5), "per": per,
                "order": order, "dmg": p["damage_hit"], "lockDmg": p["lock_hit"] if order else 0,
                "offset": (k + 1) * 0.37}

    def run(self, ours, policy, group, victim, seed, p):
        model, fitness = ps.victim_model(self.rules, victim)
        seats = [self.seat_ours(ours, policy, p)]
        for k, cls in enumerate(GROUPS[group]):
            seats.append(self.seat_ally(cls, p, k))
        cfg = {"seats": seats, "p": p, "blocker": model.get("labelBlocker"), "fitness": bool(fitness)}
        script = self.GS.script(self.engine.table(cfg))
        start = {"t0": 0.0, "affs": [], "firstAt": 0.0, "defs": {"shield": False, "rebounding": False}}
        env = {"median": False, "clockDraw": "quantiles", "gap": 1.8, "gaps": {}, "gapSd": 0, "gapFloor": None,
               "defences": {"shield": False, "rebounding": False}, "tree": "now", "treePick": "uniform",
               "tail": 0.5, "horizon": p["horizon"], "snap": False, "groupHorizon": p["horizon"]}
        out = self.engine.F.run(self.engine.table(start), script, self.engine.table(model), self.engine.table(env), seed)
        att = out.attacker
        r = {"lock": None, "dead": None, "by": None, "pieces": 0, "dup": 0, "log": []}
        if att is not None:
            r.update(lock=att.lockAt, dead=att.deadAt, by=att.killBy, pieces=att.ourPieces, dup=att.dup,
                     log=list(tc.py(att.log) or []))
        return r


def cell(sim, ours, policy, group, victim, seeds, p):
    locks, deads, pieces, dups = [], [], 0, 0
    for seed in seeds:
        r = sim.run(ours, policy, group, victim, seed, p)
        if r["lock"] is not None:
            locks.append(r["lock"])
        if r["dead"] is not None:
            deads.append(r["dead"])
        pieces += r["pieces"] or 0
        dups += r["dup"] or 0
    n = len(seeds)
    return {"lockRate": len(locks) / n, "lock": statistics.median(locks) if locks else None,
            "killRate": len(deads) / n, "kill": statistics.median(deads) if deads else None,
            "dup": (dups / pieces) if pieces else None}


def fmt(c):
    lock = "%3.0f%% %5.1f" % (100 * c["lockRate"], c["lock"]) if c["lock"] is not None else "%3.0f%%   -  " % (100 * c["lockRate"])
    kill = "%3.0f%% %5.1f" % (100 * c["killRate"], c["kill"]) if c["kill"] is not None else "%3.0f%%   -  " % (100 * c["killRate"])
    dup = "%3.0f%%" % (100 * c["dup"]) if c["dup"] is not None else "  - "
    return "%s | %s | %s" % (lock, kill, dup)


def table(sim, ours_list, groups, victims, policies, seeds, p):
    lines = ["MODEL, UNCHECKED: %d seeds a cell, victims %s, horizon %.0f s; seen=%.2f truelock_kill=%.1f damage_hit=%.0f;"
             " engine order %s, tie-break %s; rules LANDING_LAST=%s USE_COVER=%s PREFER_DAMAGE=%s UNREACHABLE_DAMAGE=%s."
             % (len(seeds), ",".join(victims), p["horizon"], p["seen"], p["truelock_kill"], p["damage_hit"],
                tc.py(sim.G.ORDER_BY), ",".join(tc.py(sim.G.PIECES)), sim.G.LANDING_LAST, sim.G.USE_COVER,
                sim.G.PREFER_DAMAGE, sim.G.UNREACHABLE_DAMAGE),
             "Each cell: TRUELOCK share, median s | KILL share, median s | our duplicate pieces (a piece already up)."
             " Pooled over the victims. The KILL column is set by the MODEL numbers truelock_kill and damage_hit"
             " (params.json), not by the game."]
    head = "%-9s %-7s" % ("ours", "group") + "".join(" | %-33s" % pol.upper() for pol in policies)
    lines.append(head)
    for ours in ours_list:
        for g in groups:
            row = "%-9s %-7s" % (ours, g)
            for pol in policies:
                cells = [cell(sim, ours, pol, g, v, seeds, p) for v in victims]
                pooled = pool(cells)
                row += " | %-33s" % fmt(pooled)
            lines.append(row)
    return lines


def pool(cells):
    """Pool the per-victim cells: the rates averaged, the medians' median (each victim weighs the same)."""
    def med(key):
        vals = [c[key] for c in cells if c[key] is not None]
        return statistics.median(vals) if vals else None
    return {"lockRate": statistics.mean(c["lockRate"] for c in cells), "lock": med("lock"),
            "killRate": statistics.mean(c["killRate"] for c in cells), "kill": med("kill"), "dup": med("dup")}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--seeds", type=int, default=SEEDS)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--ours", action="append", choices=sorted(SPECS))
    ap.add_argument("--group", action="append", choices=sorted(GROUPS))
    ap.add_argument("--victim", action="append", choices=VICTIMS)
    ap.add_argument("--policy", action="append", choices=POLICIES + ("damage",))
    ap.add_argument("--order", choices=("stick", "order"), default="order")
    ap.add_argument("--pieces", help="the engine's tie-break order, comma-separated (default: the engine's G.PIECES)")
    ap.add_argument("--rule", action="append", default=[], metavar="NAME=on|off",
                    help="an engine rule for this run: LANDING_LAST, USE_COVER, PREFER_DAMAGE, UNREACHABLE_DAMAGE")
    ap.add_argument("--set", action="append", default=[], metavar="NAME=VALUE")
    ap.add_argument("--bard-per", type=int, choices=(1, 2), help="the Bard seat's pieces a round (default 2, the upper bound)")
    ap.add_argument("--dw-impatience", choices=("setup", "off"),
                    help="the Depthswalker seat's impatience step (016 IMPATIENCE_SETUP; default: as shipped)")
    ap.add_argument("--dw-paralysis-first", choices=("on", "off"),
                    help="the Depthswalker seat: curare before the depression step (016 PARALYSIS_FIRST; default: as shipped)")
    ap.add_argument("--dw-row", choices=("old", "new"),
                    help="CLASS_GIVES Depthswalker: old = without impatience (before wave B3), new = as shipped")
    ap.add_argument("--class-row", action="append", default=[], metavar="CLASS=aff,aff",
                    help="replace a class's CLASS_GIVES pieces for this run (the allies' order and the engine's giverOf)")
    ap.add_argument("--alch-phlegm", type=int, metavar="N",
                    help="the Alchemist seat: INUNDATE phlegmatic at N tempers (alchemistLock.config.phlegmaticAt; 99 = never)")
    ap.add_argument("--trace", action="store_true", help="one fight's timeline (the first --ours, --group, --victim, --policy)")
    args = ap.parse_args(argv)
    p = load_params()
    for kv in args.set:
        name, _, val = kv.partition("=")
        if name not in p:
            raise SystemExit("group_sim: no parameter %r" % name)
        p[name] = float(val)
    if args.bard_per:
        SPECS["Bard"]["per"] = args.bard_per
    sim = Sim(args.order, args.pieces.split(",") if args.pieces else None)
    if args.dw_row == "old":
        row = sim.G.CLASS_GIVES.Depthswalker
        sim.G.CLASS_GIVES.Depthswalker = sim.engine.lua.table_from({
            "pieces": sim.engine.lua.table_from(["paralysis", "asthma", "slickness", "anorexia", "weariness"]),
            "period": row.period, "per": row.per})
    if args.dw_impatience:
        sim.DG.IMPATIENCE_SETUP = args.dw_impatience == "setup"
    if args.dw_paralysis_first:
        sim.DG.PARALYSIS_FIRST = args.dw_paralysis_first == "on"
    for kv in args.class_row:
        cls, _, affs = kv.partition("=")
        if cls not in sim.gives:
            raise SystemExit("group_sim: no CLASS_GIVES row %r" % cls)
        sim.G.CLASS_GIVES[cls].pieces = sim.engine.lua.table_from(affs.split(","))
        sim.gives = tc.py(sim.G.CLASS_GIVES)
    if args.alch_phlegm is not None:
        sim.AL.config.phlegmaticAt = args.alch_phlegm
    for kv in args.rule:
        name, _, val = kv.partition("=")
        if name not in ("LANDING_LAST", "USE_COVER", "PREFER_DAMAGE", "UNREACHABLE_DAMAGE"):
            raise SystemExit("group_sim: no rule %r" % name)
        sim.G[name] = val.lower() in ("on", "1", "true", "yes")
    ours_list = args.ours or ["Apostate", "Pariah", "Magi", "Serpent", "Bard", "Shaman"]
    groups = args.group or list(GROUPS)
    victims = args.victim or list(VICTIMS)
    policies = tuple(args.policy or POLICIES)
    if args.trace:
        r = sim.run(ours_list[0], policies[0], groups[0], victims[0], args.seed, p)
        print("%s %s vs %s (%s), seed %d: truelock %s, dead %s by %s, our pieces %s (dup %s)" % (
            ours_list[0], policies[0], victims[0], groups[0], args.seed, r["lock"], r["dead"], r["by"], r["pieces"], r["dup"]))
        print("\n".join(r["log"][:80]))
        return 0
    seeds = list(range(args.seed, args.seed + args.seeds))
    print("\n".join(table(sim, ours_list, groups, victims, policies, seeds, p)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
