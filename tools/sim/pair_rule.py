"""pair_rule.py -- PAIR ACROSS HERBS for the class simulators: the REAL rule and the five cure orders, in one place.

The rule is affliction_tracking_core/007 (ataxia_herbOf ... ataxia_pairRound) with the herb tables it reads and our cure
priorities (ataxia/001, for the soak). load(lua) runs those texts, cut from the shipped files, in a simulator's Lua runtime. The
class code asks the rule only when it is loaded, so a run without it (--pair 0) is the round before the rule and a run with it
(--pair 1) is the round that ships: no port of the rule, and no second copy of the class code.

ORDERS are the Serpent simulator's (tools/sim/serpent/serpent_sim.py ORDERS), so every class table has the same columns.
"""
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LEVI = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia")
RULE_LUA = os.path.join(LEVI, "affliction_tracking_core", "007_Branching_State_Tracker.lua")
PRIOS_LUA = os.path.join(LEVI, "ataxia", "001_Default_Curing_Prios.lua")


def _read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def orders():
    sys.path.insert(0, os.path.join(HERE, "serpent"))
    import serpent_sim
    return serpent_sim.ORDERS


def rule_text():
    """The rule's own lines of 007: the herb table, then ataxia_herbOf up to the next section."""
    src = _read(RULE_LUA)
    table = re.search(r"^curingTableV3 = \{.*?^\}", src, re.S | re.M)
    start = src.find("function ataxia_herbOf(")
    end = src.find("-- ============================================\n-- UTILITY FUNCTIONS")
    if not table or start < 0 or end < start:
        raise SystemExit("pair_rule: the rule's block was not found in " + RULE_LUA)
    return table.group(0) + "\n" + src[start:end]


def load(lua):
    lua.execute(rule_text())
    lua.execute(_read(PRIOS_LUA))


def add_arguments(ap):
    ap.add_argument("--pair", type=int, choices=(0, 1), default=1,
                    help="pair across herbs: 1 the rule as shipped (007), 0 the class code without it (the round before 2026-12-18)")
    ap.add_argument("--order", choices=sorted(orders()), default="ours", help="the victims' cure order (serpent_sim.ORDERS)")
    ap.add_argument("--phi-uniform", action="store_true",
                    help="inside one herb every held affliction alike (kb/CONFLICTS.md #107), not ssc.phi")
