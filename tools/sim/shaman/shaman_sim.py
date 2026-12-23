"""shaman_sim.py -- the Shaman SOLO duel simulator: the REAL shaman/028_Shaman_Offense.lua picks every round.

    C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py                          # the default forks x victims, 3 seed sets
    C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --fork lock --fork lock+slick --seeds 100 --victim Monk
    C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --set clot_per_s=0 --set bal_swift=0.8
    C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --trace --fork lock --victim Monk --seeds 1
    C:/Python314/python.exe -B tools/sim/shaman/shaman_sim.py --fork adaptive --victim-tree now --victim-tree all4  # the tree hold

Wave B2 of docs/plans/all-classes-adaptive.md (R5: every fork simulated before it is built). The shipped code is the
picker: harness.lua loads src_new/tests/mock_mudlet.lua and 028 under lupa (Lua 5.1) and calls computeStrategy() and
buildAttack() each round (028 SECTION 9). A fork is "<mode>[+patch...]": mode is 028's own (lock, bleed, tzantza,
damage) or "adaptive" (harness.lua SIM.distances: the mode whose kill condition is closest, each round); a patch
replaces one 028 function in the runtime (harness.lua PATCH), so the base is always the shipped file.

THE VICTIM is the Apostate simulator's, reused unchanged (tools/sim/apostate/apostate_sim.py: Rules from
kb/sim/rules.json, the Duel's server-side curing, class cures, passive cures, voyria and its sip, his offense on us as a
paralysis rate). Our side here: curses, jinx, swiftcurse, fashion, the five invokes, bleeding, and the kills.
Every number: params.json (ours) or tools/sim/apostate/params.json (the victim's), each with its tag.

THE KILLS: (1) finish: a round of 028's "finish" strategy while the truelock and the class blocker are up starts
kill_after (MODEL); the kill lands if the lock still holds then. (2) voyria held voyria_kill_s (the Apostate model's
ASSUMPTION; anorexia blocks the sip, a passive cure takes it first). (3) tzantza with six tzantza afflictions up
(BASE: 'At six afflictions, death is instantaneous'); with fewer it is not a kill here (the record gives no time).
Bleeding damage is NOT a kill here: no record or log of ours gives bleeding's damage.
Perfect tracking: 028 reads what the victim really has (V3 0 or 1, the true bleeding).
THE SWIFTCURSE CHARGE: only SWIFTCURSE <target> <curse> spends one and goes fast (swift_all_curses = 0, ANOTHER PLAYER:
Zax's log; the wave B2 review). A plain CURSE is 2.20 s with or without a charge.
"""
import argparse
import heapq
import importlib.util
import json
import os
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
OFFENSE = "src_new/scripts/levi_ataxia/levi/levi_scripts/shaman/028_Shaman_Offense.lua"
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

TRUELOCK = AP.TRUELOCK
SEED_SETS = (1, 10001, 20001)
# 028's curse words and the affliction each gives (GROUP/LOCK/BLEED_PRIORITY, the finish and tzantza branches).
CURSE_AFF = {"paralyse": "paralysis", "clumsy": "clumsiness", "stupid": "stupidity", "reckless": "recklessness",
             "dizzy": "dizziness", "vomiting": "nausea", "plague": "voyria", "asthma": "asthma",
             "anorexia": "anorexia", "impatience": "impatience", "weariness": "weariness", "manaleech": "manaleech",
             "confusion": "confusion", "sensitivity": "sensitivity", "healthleech": "healthleech",
             "masochism": "masochism", "dementia": "dementia", "vertigo": "vertigo", "haemophilia": "haemophilia",
             "addiction": "addiction", "paranoia": "paranoia", "epilepsy": "epilepsy", "amnesia": "amnesia",
             "agoraphobia": "agoraphobia", "claustrophobia": "claustrophobia"}
TZANTZA = ("agoraphobia", "amnesia", "claustrophobia", "confusion", "dementia", "dizziness", "epilepsy", "impatience",
           "masochism", "paranoia", "recklessness", "stupidity", "vertigo", "addiction")
# The shipped modes, the adaptive harness fork, and the ablations of the wave B2 review's re-run (each a harness PATCH;
# fixclass, slick and weave re-apply the wave's first fixes to a pre-wave file given with --src).
DEFAULT_FORKS = ("lock", "bleed", "tzantza", "damage", "adaptive", "lock+noslick", "lock+swiftlock")
# The victim's tree policy (--victim-tree), the question of kb/combat/fights/2026-12-17_sprucebruce_vs-shaman-amranu.md:
# "now" is server-side curing's CURING TREE ON (any curable affliction); the others hold the tree until this many of the
# four soft lock pieces stand (all4 = the advice in that page: impatience, anorexia, slickness, asthma). "softlock" is
# tools/sim/victim.lua's "hold": asthma, anorexia and slickness (or bloodfire).
LOCK_PIECES = ("asthma", "slickness", "anorexia", "impatience")
TREE_POLICIES = ("now", "near", "near3", "all4", "softlock")


def tree_allowed(policy, affs):
    if policy == "now":
        return True
    if policy == "softlock":
        return "asthma" in affs and "anorexia" in affs and ("slickness" in affs or "bloodfire" in affs)
    need = {"near": 2, "near3": 3, "all4": 4}[policy]
    return sum(1 for a in LOCK_PIECES if a in affs) >= need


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
    ap = {v["id"]: v for v in load_json(os.path.join(ROOT, "tools/sim/apostate/victims.json"))["victims"]}
    out = []
    for row in load_json(os.path.join(HERE, "victims.json"))["victims"]:
        v = dict(ap[row["from"]])
        v["id"] = row["id"]
        v["lock"] = row["lock"]
        out.append(v)
    return out


class Picker:
    """One Lua runtime with the REAL 028 and harness.lua; `spec` is '<mode>[+patch...]'."""

    def __init__(self, spec, src=OFFENSE, pair=True):
        if lupa is None:
            raise RuntimeError("NOT RUN: shaman_sim needs lupa with Lua 5.1 (use C:/Python314/python)")
        parts = spec.split("+")
        self.spec, self.mode, self.patches = spec, parts[0], parts[1:]
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        cwd = os.getcwd()
        os.chdir(ROOT)
        try:
            for f in (MOCK, src, os.path.join(HERE, "harness.lua")):
                self.lua.execute('dofile("%s")' % f.replace("\\", "/"))
        finally:
            os.chdir(cwd)
        if pair:                            # pair across herbs: 028 asks the rule only when it is loaded
            pair_rule.load(self.lua)
        g = self.lua.globals()
        order = sorted(self.patches, key=lambda p: (p == "c120",))   # c120 last: it keeps the slick order
        for p in order:
            g.SIM.patch(p)
        self._start, self._pick = g.SIM.start, g.SIM.pick

    def start(self):
        self._start(self.mode)

    def pick(self, snap):
        s = dict(snap)
        s["affs"] = self.lua.table_from({a: True for a in snap["affs"]})
        cmd, strat = self._pick(self.lua.table_from(s))
        return str(cmd or ""), str(strat or "")


class Duel(AP.Duel):
    def __init__(self, picker, P, R, victim, seed, trace=False, tree="now"):
        self.tree_policy = tree
        super().__init__({"policy": None}, P, R, victim, seed)
        self.picker = picker
        self.trace = trace
        self.bleed = 0.0
        self.can_jinx = False
        self.charge = P["start_charge"]
        self.cd = {"relapse": 0.0, "bloodlet": 0.0, "coag": 0.0}
        self.relapse_arm = {}
        self.finish_tok = None
        self.count = {}
        self.slick_landed = 0
        picker.start()

    def bump(self, k, n=1):
        self.count[k] = self.count.get(k, 0) + n

    def tree_allowed(self):
        return tree_allowed(self.tree_policy, self.affs)

    def start(self, ch, a, returning):
        if ch == "tree":
            self.bump("victim_tree")
        super().start(ch, a, returning)

    # A cure of an armed affliction brings it back relapse_delay later (Syvis; kb/raw/abadmin/spiritlore_syvis_1942.txt).
    def take(self, a):
        if a in self.affs and self.relapse_arm.get(a, -1.0) >= self.t:
            del self.relapse_arm[a]
            self.at(self.t + self.P["relapse_delay"], "relapse", a)
        super().take(a)

    def ev_relapse(self, a):
        if not self.dead:
            self.bump("relapsed")
            self.give(a)

    def ev_tick(self):
        if "haemophilia" not in self.affs:
            self.bleed = max(0.0, self.bleed - self.P["clot_per_s"])
        super().ev_tick()

    def ev_finish(self, tok):
        if self.dead or tok != self.finish_tok:
            return
        if self.locked():
            self.dead = "finish"
        self.finish_tok = None

    def locked(self):
        name = self.V["lock"][0]
        return all(a in self.affs for a in TRUELOCK) and (not name or name in self.affs)

    def snap(self):
        return {"affs": sorted(self.affs), "bleed": self.bleed, "canJinx": self.can_jinx,
                "relapseCD": self.t < self.cd["relapse"], "bloodletCD": self.t < self.cd["bloodlet"],
                "coagCD": self.t < self.cd["coag"], "charge": self.charge,
                "tree": self.busy["tree"] <= self.t, "lockName": self.V["lock"][0], "lockWord": self.V["lock"][1]}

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
        cmd, strat = self.picker.pick(self.snap())
        self.actions += 1
        self.last_attack = self.t
        self.sends.append((self.t, cmd))
        if self.trace:
            print("%7.2f  %-16s %-70s bleed=%4d affs=%s" % (self.t, strat, cmd, self.bleed, ",".join(sorted(self.affs))))
        if strat == "finish" and self.locked() and self.finish_tok is None:
            self.finish_tok = self.t
            self.at(self.t + self.P["kill_after"], "finish", self.t)
        cost = self.do_cmd(cmd)
        self.at(max(self.t + cost + self.P["round_gap"], self.t + 1e-3), "us")

    # -- one command -----------------------------------------------------------------------------------------------
    def curse_lands(self, word):
        """A curse word lands: its affliction, and teraile's bleeding (the attune effect)."""
        if word == "tzantza":
            n = sum(1 for a in TZANTZA if a in self.affs)
            self.bump("tzantza")
            if n >= 6:
                self.dead = "tzantza"
            return
        a = CURSE_AFF.get(word)
        if a:
            self.give(a)
        self.bleed += self.P["teraile_bleed"]

    def invoke(self, words):
        P, t = self.P, self.t
        kind = words[0] if words else ""
        if kind == "relapse" and len(words) > 1:
            if t >= self.cd["relapse"]:
                self.relapse_arm[words[1]] = t + P["relapse_window"]
                self.cd["relapse"] = t + P["relapse_cd"]
                self.bump("relapse")
        elif kind == "bloodlet":
            if t >= self.cd["bloodlet"]:
                if "haemophilia" in self.affs:
                    self.bleed += P["bloodlet_bleed"]
                else:
                    self.give("haemophilia")
                self.cd["bloodlet"] = t + P["bloodlet_cd"]
                self.bump("bloodlet")
        elif kind == "coagulation" and len(words) > 1:
            if t >= self.cd["coag"]:
                if self.bleed >= P["coag_min"]:
                    self.bleed -= P["coag_cost"]
                    self.give(words[1])
                    if words[1] == "slickness":
                        self.slick_landed += 1
                    self.cd["coag"] = t + P["coag_cd"]
                    self.bump("coag")
                else:
                    self.bump("coag_refused")   # "does not yet bleed enough" (trigger 403): no cooldown
        elif kind in ("soulrend", "soulscourge"):
            self.bump(kind)                     # fashions and mana: not modelled

    def do_cmd(self, cmd):
        P = self.P
        bal = 0.0
        for piece in cmd.replace("::", ";").split(";"):
            w = piece.strip().lower().split()
            if not w or w[0] == "stand":
                continue
            if w[0] == "fashion":
                bal = max(bal, P["bal_fashion"])
                self.bump("fashion")
            elif w[0] == "swiftcurse" and len(w) == 1:
                self.eq_at = self.t + P["eq_swiftcurse"] * P["eq_factor"]
                self.charge = P["swift_charges"]
                self.bump("weave")
            elif w[0] == "swiftcurse":
                if self.charge > 0:
                    self.charge -= 1
                    bal = max(bal, P["bal_swift"])
                else:
                    bal = max(bal, P["bal_curse"])
                self.bump("swiftcurse")
                self.curse_lands(w[2] if len(w) > 2 else "")
            elif w[0] == "curse" and len(w) >= 3:
                word = w[2]
                inv = w[w.index("invoke") + 1:] if "invoke" in w else []
                if word == "breach":
                    bal = max(bal, P["bal_breach"])
                elif word == "tzantza":
                    bal = max(bal, P["bal_tzantza"])
                elif self.charge > 0 and P["swift_all_curses"]:
                    self.charge -= 1
                    bal = max(bal, P["bal_swift"])
                else:
                    bal = max(bal, P["bal_curse"])
                self.can_jinx = True
                self.bump("curse")
                if word != "breach":
                    self.curse_lands(word)
                if inv and not self.dead:
                    self.invoke(inv)
            elif w[0] == "jinx" and len(w) >= 4:
                bal = max(bal, P["bal_jinx"])
                if not self.can_jinx:
                    self.bump("jinx_refused")
                    continue
                self.can_jinx = False
                self.bump("jinx")
                for word in (w[1], w[2]):
                    if self.dead:
                        break
                    if word == "tzantza" and w[1] == "amnesia":
                        # The jinx's amnesia counts toward this execute (it has no cure in kb/sim/rules.json).
                        n = sum(1 for a in TZANTZA if a in self.affs)
                        if n >= 6:
                            self.dead = "tzantza"
                        self.bump("tzantza")
                        self.affs.discard("amnesia")
                        continue
                    self.curse_lands(word)
            else:
                self.bump("other:" + w[0])
        if self.bal_at < self.t + bal:
            self.bal_at = self.t + bal
        return max(bal, max(self.bal_at, self.eq_at) - self.t)


def q(vals, p):
    if not vals:
        return None
    s = sorted(vals)
    return s[min(len(s) - 1, int(p * (len(s) - 1) + 0.5))]


def cell(picker, P, R, victim, seeds, base, tree="now"):
    kills, locks, how, cnt, slick = [], [], {}, {}, 0
    for i in range(seeds):
        d = Duel(picker, P, R, victim, base + i, tree=tree).run()
        if d.dead:
            kills.append(d.t)
            how[d.dead] = how.get(d.dead, 0) + 1
        if d.lock_t is not None:
            locks.append(d.lock_t)
        for k, v in d.count.items():
            cnt[k] = cnt.get(k, 0) + v
        slick += d.slick_landed
    return {"n": seeds, "kill": len(kills) / seeds, "lock": len(locks) / seeds, "how": how,
            "ttk50": q(kills, 0.5), "ttk90": q(kills, 0.9), "ttl50": q(locks, 0.5),
            "cnt": {k: v / seeds for k, v in cnt.items()}, "slick": slick / seeds}


def fmt(v):
    return "-" if v is None else "%.0f" % v


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--fork", action="append")
    ap.add_argument("--victim", action="append")
    ap.add_argument("--seeds", type=int, default=100)
    ap.add_argument("--sets", type=int, default=3, help="seed sets (1-3)")
    ap.add_argument("--set", action="append", default=[], help="name=value (params.json or the Apostate victim's)")
    ap.add_argument("--src", default=OFFENSE, help="the 028 file to run (another tree's copy)")
    ap.add_argument("--trace", action="store_true")
    ap.add_argument("--counts", action="store_true", help="print the mean count of each action per fight")
    ap.add_argument("--victim-tree", action="append", choices=TREE_POLICIES,
                    help="the victim's tree policy, one row each (default now: CURING TREE ON); see TREE_POLICIES")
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
    vics = [v for v in victims() if not a.victim or v["id"] in a.victim]
    vics = [dict(v, prio=dict(v.get("prio", {}), **pair_rule.orders()[a.order])) for v in vics]
    forks = a.fork or list(DEFAULT_FORKS)
    sets = SEED_SETS[:max(1, min(3, a.sets))]
    if a.trace:
        pk = Picker(forks[0], a.src, bool(a.pair))
        d = Duel(pk, P, R, vics[0], sets[0], trace=True, tree=(a.victim_tree or ["now"])[0]).run()
        print("end %.2f dead=%s lock_t=%s counts=%s" % (d.t, d.dead, d.lock_t, d.count))
        return 0
    print("Shaman solo duel, MODEL (every number UNCHECKED): kill%% / truelock%% / kill median s / kill p90 s; "
          "%d seeds x %d sets; fight cap %.0f s" % (a.seeds, len(sets), P["fight_cap"]))
    print("%-30s" % "fork" + "".join("%-16s" % v["id"][:15] for v in vics) + "mean kill%")
    trees = a.victim_tree or ["now"]
    for f, tree in [(f, t) for f in forks for t in trees]:
        pk = Picker(f, a.src, bool(a.pair))
        row, ks = [], []
        extra = []
        for v in vics:
            cs = [cell(pk, P, R, v, a.seeds, b, tree) for b in sets]
            kill = statistics.mean(c["kill"] for c in cs)
            lock = statistics.mean(c["lock"] for c in cs)
            t50 = [c["ttk50"] for c in cs if c["ttk50"] is not None]
            t90 = [c["ttk90"] for c in cs if c["ttk90"] is not None]
            ks.append(kill)
            row.append("%3.0f/%3.0f %s/%s" % (100 * kill, 100 * lock, fmt(statistics.median(t50) if t50 else None),
                                               fmt(max(t90) if t90 else None)))
            if a.counts:
                extra.append((v["id"], cs[0]["how"], {k: round(x, 1) for k, x in sorted(cs[0]["cnt"].items())},
                              round(cs[0]["slick"], 2)))
        label = f if not a.victim_tree else "%s tree=%s" % (f, tree)
        print("%-30s" % label + "".join("%-16s" % c for c in row) + "%5.0f" % (100 * statistics.mean(ks)))
        for e in extra:
            print("    %-12s how=%s counts=%s slickness landed=%s" % e)
    return 0


if __name__ == "__main__":
    sys.exit(main())
