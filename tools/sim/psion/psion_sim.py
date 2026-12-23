"""psion_sim.py -- the Psion SOLO duel simulator: the REAL psion/001_Levi_Psion_Logic.lua picks every round.

    C:/Python314/python.exe -B tools/sim/psion/psion_sim.py                         # the default victims, 3 seed sets
    C:/Python314/python.exe -B tools/sim/psion/psion_sim.py --src <an older 001> --label shipped
    C:/Python314/python.exe -B tools/sim/psion/psion_sim.py --set transcend_low_eq=3 --set ravaged_drain=0.1
    C:/Python314/python.exe -B tools/sim/psion/psion_sim.py --trace --victim Monk --seeds 1

Wave B3 of docs/plans/all-classes-adaptive.md (R5: every fork simulated before it is built; R7: the closest kill route).
The shipped code is the picker: harness.lua loads src_new/tests/mock_mudlet.lua, psion/002 and the 001 file under
lupa (Lua 5.1) and calls psion.buildAttack() each round. --src runs another 001 (the file of an older commit,
`git show <rev>:<path> > file`), so the same simulator measures the code before and after a change. --planner adds the
fork tools/sim/psion/planner.lua (wave B3's route planner, not in the package).

THE VICTIM is the Apostate simulator's, reused unchanged (tools/sim/apostate/apostate_sim.py: server-side curing from
kb/sim/rules.json, class cures, passive cures, mana sips that anorexia blocks, his offense on us as a paralysis rate).
Added here: the three unweavings (a level that rises every uw_tick while held; a spirit smoke takes ONE level; level 3 is
critical<kind>, the Sensitivity line our tracker reads), mindravaged (PSI BLAST with three of its six afflictions), the
mana drain of a ravaged mind and of an unweaving mind, prone (OVERHAND; he stands stand_s later when able), bleeding
(our triggers' amounts) with bloodfire (COMBUSTION) and EXSANGUINATE's anorexia above bleed_enough, transcendence.

THE KILLS (both BASE in their records): EXCISE below 30% mana (2725), DECONSTRUCT with two unweavings at three (2705).
A truelock is counted (bloodfire stands in for slickness, as in our lock tests) but is no kill by itself here.
Perfect tracking: 001 reads what the victim really has. Every MODEL number is in params.json and is swept with --set.
"""
import argparse
import importlib.util
import json
import os
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PSION = "src_new/scripts/levi_ataxia/levi/levi_scripts/psion/"
OFFENSE = PSION + "001_Levi_Psion_Logic.lua"
GROUP = PSION + "002_Psion_Group.lua"
PLANNER = "tools/sim/psion/planner.lua"     # a fork, not in the package (--planner)
MOCK = "src_new/tests/mock_mudlet.lua"

try:
    import lupa.lua51 as lupa
except ImportError:  # pragma: no cover
    lupa = None

sys.path.insert(0, os.path.dirname(HERE))
import pair_rule  # noqa: E402

_spec = importlib.util.spec_from_file_location("apostate_sim", os.path.join(ROOT, "tools/sim/apostate/apostate_sim.py"))
AP = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(AP)

SEED_SETS = (1, 10001, 20001)
KINDS = ("mind", "body", "spirit")
BLAST_AFFS = ("impatience", "stupidity", "blackout", "dizziness", "epilepsy", "unweavingmind")   # psionics_blast_2720
PREPARE = {"disruption": "paralysis", "laceration": "haemophilia", "dazzle": "clumsiness", "rattle": "epilepsy",
           "vapours": "asthma"}                                                                      # weaving_prepare_2365
LOCK = ("paralysis", "asthma", "anorexia", "impatience")                                             # + slickness or bloodfire
DEFAULT_VICTIMS = ("Runewarden", "Monk", "Serpent", "Magi", "Apostate", "Alchemist")


def load_json(path):
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def params():
    P = {k: v["value"] for k, v in load_json(os.path.join(ROOT, "tools/sim/apostate/params.json")).items()
         if not k.startswith("_")}
    P.update({k: v["value"] for k, v in load_json(os.path.join(HERE, "params.json")).items() if not k.startswith("_")})
    P["nightmare"] = 0          # the Apostate's daemon: not ours
    return P


def victims():
    return [v for v in load_json(os.path.join(ROOT, "tools/sim/apostate/victims.json"))["victims"]]


class Picker:
    """One Lua runtime with the REAL psion files and harness.lua."""

    def __init__(self, src=OFFENSE, lua_after=(), planner=False, pair=True):
        if lupa is None:
            raise RuntimeError("NOT RUN: psion_sim needs lupa with Lua 5.1 (use C:/Python314/python)")
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        cwd = os.getcwd()
        os.chdir(ROOT)
        try:
            files = [MOCK, GROUP, src, os.path.join(HERE, "harness.lua")] + ([PLANNER] if planner else [])
            for f in files:
                self.lua.execute('dofile("%s")' % f.replace("\\", "/"))
            for code in lua_after:          # a fork: one Lua statement run after the files load (--lua)
                self.lua.execute(code)
        finally:
            os.chdir(cwd)
        if pair:                            # pair across herbs: 001 asks the rule only when it is loaded
            pair_rule.load(self.lua)
        g = self.lua.globals()
        self._start, self._pick = g.SIM.start, g.SIM.pick

    def start(self, cls):
        self._start(cls)

    def pick(self, snap):
        s = dict(snap)
        s["affs"] = self.lua.table_from({a: True for a in snap["affs"]})
        s["uwAt"] = self.lua.table_from(snap["uwAt"])
        chain, route = self._pick(self.lua.table_from(s))
        return str(chain or ""), str(route or "")


class Duel(AP.Duel):
    def __init__(self, picker, P, R, victim, seed, trace=False):
        super().__init__({"policy": None}, P, R, victim, seed)
        self.picker = picker
        self.trace = trace
        self.bleed = 0.0
        self.uw = {k: 0 for k in KINDS}
        self.uw_tok = {k: 0 for k in KINDS}
        self.uw_at = {}
        self.trans = 0
        self.prepare = None
        self.bound = False
        self.timers = {}
        self.count = {}
        self.routes = {}
        picker.start(victim["id"])

    def bump(self, k, n=1):
        self.count[k] = self.count.get(k, 0) + n

    # -- the victim's added state ------------------------------------------------------------------------------------
    def prio(self, a):
        for k in KINDS:
            if a == "unweaving" + k and self.uw[k] >= 3:
                key = "unweaving%s%d" % (k, min(5, self.uw[k]))
                return self.V.get("prio", {}).get(key, self.R.prio.get(key, 25))
        return super().prio(a)

    def give(self, a):
        if a.startswith("unweaving") and a not in self.affs:
            k = a[len("unweaving"):]
            self.uw[k] = 1
            self.uw_tok[k] += 1
            self.uw_at[k] = self.t
            self.at(self.t + self.P["uw_tick"], "uw", k, self.uw_tok[k])
        if a == "prone" and "prone" not in self.affs:
            self.at(self.t + self.P["stand_s"], "stand")
        if a in ("mindravaged", "muddled"):
            self.timers[a] = self.timers.get(a, 0) + 1
            self.at(self.t + self.P["ravaged_s" if a == "mindravaged" else "muddled_s"], "expire", a, self.timers[a])
        super().give(a)

    def try_cures(self, returning):
        if getattr(self, "batch", False):
            return
        super().try_cures(returning)

    def take(self, a):
        if a.startswith("unweaving") and a in self.affs:
            k = a[len("unweaving"):]
            if k == "spirit" and self.uw[k] > 1:       # 'an additional cure is required' (weaving_unweave_2370)
                self.uw[k] -= 1
                self.pending.discard(a)
                if self.uw[k] < self.P["uw_critical"]:
                    super().take("critical" + k)
                return
            self.uw[k] = 0
            self.uw_tok[k] += 1
            self.uw_at.pop(k, None)
            super().take("critical" + k)
        super().take(a)

    def ev_uw(self, k, tok):
        if self.dead or tok != self.uw_tok[k] or ("unweaving" + k) not in self.affs:
            return
        self.uw[k] += 1
        if k == "mind":
            self.mana = max(0.0, self.mana - self.P["uw_mind_drain"])
        if self.uw[k] >= self.P["uw_critical"] and ("critical" + k) not in self.affs:
            self.affs.add("critical" + k)
        self.at(self.t + self.P["uw_tick"], "uw", k, tok)

    def ev_stand(self):
        if self.dead or "prone" not in self.affs:
            return
        if "paralysis" in self.affs or self.asleep():
            self.at(self.t + self.P["stand_s"], "stand")
            return
        self.take("prone")

    def ev_expire(self, a, tok):
        if self.timers.get(a) == tok:
            self.take(a)

    def ev_tick(self):
        if "haemophilia" not in self.affs:
            self.bleed = max(0.0, self.bleed - self.P["clot_per_s"])
        if self.bleed <= 0 and "bloodfire" in self.affs:     # 'cured once all bleeding is clotted away' (2724)
            self.take("bloodfire")
        super().ev_tick()

    def locked(self):
        return all(a in self.affs for a in LOCK) and ("slickness" in self.affs or "bloodfire" in self.affs)

    def snap(self):
        return {"t": self.t, "affs": sorted(self.affs), "bleed": self.bleed, "mana": self.mana, "trans": self.trans,
                "uwAt": {k: v for k, v in self.uw_at.items()}, "prepare": self.prepare, "bound": self.bound}

    # -- our side ----------------------------------------------------------------------------------------------------
    def ev_us(self):
        if self.dead:
            return
        if self.t < self.para_until:
            self.at(self.para_until, "us")
            return
        ready = max(self.bal_at, self.eq_at)
        if self.t < ready - 1e-9:
            self.at(ready, "us")
            return
        chain, route = self.picker.pick(self.snap())
        self.actions += 1
        self.last_attack = self.t
        self.routes[route or "-"] = self.routes.get(route or "-", 0) + 1
        if self.trace:
            print("%7.2f %-12s %-90s mana=%3.0f bleed=%4.0f tr=%3d uw=%s affs=%s" % (
                self.t, route, chain, 100 * self.mana, self.bleed, self.trans,
                ",".join("%s%d" % (k[0], self.uw[k]) for k in KINDS if self.uw[k]), ",".join(sorted(self.affs))))
        self.run_chain(chain)
        if not self.bound and not self.dead:
            # psion.sendAttack adds ENACT LIGHTBIND while the target is not bound (2.80 s of equilibrium); it lands once.
            self.bound = True
            self.spend_eq(self.P["eq_lightbind"])
        if self.locked() and self.lock_t is None:
            self.lock_t = self.t
        nxt = max(self.bal_at, self.eq_at, self.t + 1e-3) + self.P["round_gap"]
        self.at(nxt, "us")

    def spend_eq(self, base):
        self.eq_at = max(self.eq_at, self.t + base * self.P["eq_factor"])

    def psionic(self, what, free):
        P = self.P
        self.bump("psi " + what + (" free" if free else ""))
        if not free:
            self.spend_eq(P["eq_psi"])
        if what == "excise":
            if self.mana < P["excise_at"]:
                self.dead = "excise"
            else:
                self.bump("refused excise")
        elif what == "blast":
            if sum(1 for a in BLAST_AFFS if a in self.affs) >= 3:
                self.give("mindravaged")
            else:
                self.bump("refused blast")
        elif what == "muddle":
            self.give("muddled")
        elif what == "combustion":
            if self.bleed >= P["bleed_enough"]:
                self.give("bloodfire")
            else:
                self.bump("refused combustion")

    def weave(self, attack, rest):
        P = self.P
        prone = "prone" in self.affs
        bal = P["bal_fast"] if attack in ("overhand", "deathblow") else (2.6 if attack == "flurry" else P["bal_weave"])
        self.bal_at = max(self.bal_at, self.t + bal)
        self.bump("weave " + attack)
        if attack == "deconstruct":
            crit = sum(1 for k in KINDS if self.uw[k] >= P["uw_critical"])
            if crit >= 2:
                self.dead = "deconstruct"
            else:
                self.bump("refused deconstruct")
            return
        gives = []
        if attack == "overhand":
            if prone or "stupidity" in self.affs or "damagedhead" in self.affs:
                gives.append("impatience")
            if not prone:
                gives += ["prone", "stupidity"]
            self.bleed += P["bleed_other"]
        elif attack == "backhand":
            gives += ["stupidity", "dizziness"]
            self.bleed += P["bleed_other"]
        elif attack == "deathblow":
            gives.append("asthma")
            self.bleed += P["bleed_deathblow_prone"] if prone else P["bleed_deathblow"]
        elif attack == "exsanguinate":
            gives.append("nausea")
            if self.bleed >= P["bleed_enough"]:
                gives.append("anorexia")
            self.bleed += P["bleed_other"]
        elif attack == "puncture":
            gives.append("weariness")
            self.bleed += P["bleed_other"]
        elif attack == "sever":
            gives.append("clumsiness")
            self.bleed += P["bleed_other"]
        elif attack == "lightsteal":
            gives.append("blindness")
            if prone:
                gives.append("blackout")
        elif attack == "unweave":
            kind = rest[-1] if rest else "mind"
            if kind in KINDS and ("unweaving" + kind) not in self.affs:
                gives.append("unweaving" + kind)
        elif attack == "invert" and len(rest) >= 3:
            a, b = rest[1], rest[2]
            if a in KINDS and b in KINDS:
                la, lb = self.uw[a], self.uw[b]
                for k in (a, b):
                    if ("unweaving" + k) in self.affs:
                        super().take("unweaving" + k)
                        super().take("critical" + k)
                    self.uw[k] = 0
                    self.uw_tok[k] += 1
                for k, lv in ((a, lb), (b, la)):
                    if lv > 0:
                        self.give("unweaving" + k)
                        self.uw[k] = lv
                        if lv >= P["uw_critical"]:
                            self.affs.add("critical" + k)
        if self.prepare in PREPARE:
            gives.append(PREPARE[self.prepare])
        # One hit gives all of its afflictions at once: the victim's curing sees them together.
        self.batch = True
        for a in gives:
            self.give(a)
        self.batch = False
        self.try_cures(False)
        if "mindravaged" in self.affs:
            self.mana = max(0.0, self.mana - P["ravaged_drain"])
        self.trans = min(100, self.trans + P["trans_per_weave"])

    def run_chain(self, chain):
        for part in chain.split("::"):
            if self.dead:
                return
            w = part.strip().lower().split()
            if not w:
                continue
            if w[0] == "psi" and len(w) >= 2:
                if w[1] == "transcend":
                    what = w[2] if len(w) >= 3 else None
                    if self.trans >= 100 and what:
                        self.trans = 0
                        self.psionic(what, True)
                    elif self.P["transcend_low_eq"] > 0:
                        self.bump("transcend below full")
                        self.spend_eq(self.P["transcend_low_eq"])
                    else:
                        self.bump("transcend below full")
                else:
                    self.psionic(w[1], False)
            elif w[0] == "weave" and len(w) >= 2:
                if w[1] == "prepare":
                    self.prepare = w[2] if len(w) >= 3 else None
                else:
                    self.weave(w[1], w[2:])
            else:
                self.bump("other " + w[0])


def q(vals, p):
    if not vals:
        return None
    s = sorted(vals)
    return s[min(len(s) - 1, int(p * (len(s) - 1) + 0.5))]


def cell(picker, P, R, victim, seeds, base):
    kills, locks, how, cnt, routes = [], [], {}, {}, {}
    for i in range(seeds):
        d = Duel(picker, P, R, victim, base + i).run()
        if d.dead:
            kills.append(d.t)
            how[d.dead] = how.get(d.dead, 0) + 1
        if d.lock_t is not None:
            locks.append(d.lock_t)
        for k, v in d.count.items():
            cnt[k] = cnt.get(k, 0) + v
        for k, v in d.routes.items():
            routes[k] = routes.get(k, 0) + v
    return {"n": seeds, "kill": len(kills) / seeds, "lock": len(locks) / seeds, "how": how,
            "ttk50": q(kills, 0.5), "ttk90": q(kills, 0.9), "cnt": {k: v / seeds for k, v in cnt.items()},
            "routes": {k: v / seeds for k, v in routes.items()}}


def fmt(v):
    return "-" if v is None else "%.0f" % v


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--victim", action="append")
    ap.add_argument("--seeds", type=int, default=100)
    ap.add_argument("--sets", type=int, default=3, help="seed sets (1-3)")
    ap.add_argument("--set", action="append", default=[], help="name=value (params.json or the Apostate victim's)")
    ap.add_argument("--src", default=OFFENSE, help="the 001 file to run (an older copy)")
    ap.add_argument("--label", default="this tree")
    ap.add_argument("--lua", action="append", default=[], help="a Lua statement run after the files load (a fork)")
    ap.add_argument("--planner", action="store_true", help="the fork tools/sim/psion/planner.lua (wave B3's route planner)")
    ap.add_argument("--trace", action="store_true")
    ap.add_argument("--counts", action="store_true", help="print how each fight ended and the mean count of each action")
    pair_rule.add_arguments(ap)
    a = ap.parse_args(argv)
    P = params()
    for kv in a.set:
        k, v = kv.split("=", 1)
        if k not in P:
            ap.error("unknown parameter " + k)
        P[k] = float(v)
    R = AP.Rules()
    R.phi_uniform = a.phi_uniform
    want = a.victim or list(DEFAULT_VICTIMS)
    vics = [v for v in victims() if v["id"] in want]
    vics = [dict(v, prio=dict(v.get("prio", {}), **pair_rule.orders()[a.order])) for v in vics]
    sets = SEED_SETS[:max(1, min(3, a.sets))]
    pk = Picker(a.src, a.lua, a.planner, bool(a.pair))
    if a.trace:
        d = Duel(pk, P, R, vics[0], sets[0], trace=True).run()
        print("end %.2f dead=%s lock_t=%s counts=%s" % (d.t, d.dead, d.lock_t, d.count))
        return 0
    print("Psion solo duel (%s), MODEL (every number UNCHECKED): kill%% / truelock%% / kill median s / kill p90 s; "
          "%d seeds x %d sets; fight cap %.0f s" % (a.label, a.seeds, len(sets), P["fight_cap"]))
    print("".join("%-16s" % v["id"][:15] for v in vics) + "mean kill%")
    row, ks, extra = [], [], []
    for v in vics:
        cs = [cell(pk, P, R, v, a.seeds, b) for b in sets]
        kill = statistics.mean(c["kill"] for c in cs)
        lock = statistics.mean(c["lock"] for c in cs)
        t50 = [c["ttk50"] for c in cs if c["ttk50"] is not None]
        t90 = [c["ttk90"] for c in cs if c["ttk90"] is not None]
        ks.append(kill)
        row.append("%3.0f/%3.0f %s/%s" % (100 * kill, 100 * lock, fmt(statistics.median(t50) if t50 else None),
                                           fmt(max(t90) if t90 else None)))
        if a.counts:
            extra.append((v["id"], cs[0]["how"], {k: round(x, 1) for k, x in sorted(cs[0]["cnt"].items())},
                          {k: round(x, 1) for k, x in sorted(cs[0]["routes"].items())}))
    print("".join("%-16s" % c for c in row) + "%5.0f" % (100 * statistics.mean(ks)))
    for e in extra:
        print("  %-12s how=%s\n      counts=%s\n      routes=%s" % e)
    return 0


if __name__ == "__main__":
    sys.exit(main())
