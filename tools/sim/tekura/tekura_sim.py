"""tekura_sim.py -- the Tekura SOLO duel simulator: the REAL tekura/002 (`zz`) picks every round.

    C:/Python314/python.exe -B tools/sim/tekura/tekura_sim.py                         # every fork x victim
    C:/Python314/python.exe -B tools/sim/tekura/tekura_sim.py --fork shipped --fork auto --seeds 50
    C:/Python314/python.exe -B tools/sim/tekura/tekura_sim.py --set react=1.5 --set bbt_window=10
    C:/Python314/python.exe -B tools/sim/tekura/tekura_sim.py --trace --fork auto --victim legs --seed 3

R5 of docs/plans/all-classes-adaptive.md (every fork simulated before it is built), R7 (the closest kill route). The
shipped code is the picker: harness.lua loads src_new/tests/mock_mudlet.lua, ataxia/monk/004 and a 002 file under lupa
(Lua 5.1) and calls tekura6.dispatch.run() each round. The fork `shipped` runs the 002 of the commit HEAD (git show), so
the same simulator measures the code before and after a change.

THE VICTIM is a limb model of this file (no class): our limb counter's % per limb (a hit cannot pass 100 from below, the
cap is 200: limb/002 lb.addHit); a limb at 100 is broken. His salve: one at a time; a restoration resolves restore_s
later on the broken limb of its area (none: wasted), leaves a leg or an arm one level better (it needs a mending before
he stands on it); a mending takes mend_s. He applies react s after a break or after his salve comes back, in the order
of his POLICY: legs (legs, head, torso, arms), head (head first), torso (torso first), ssc (our own default priorities:
legs and head 8, arms 11, torso trauma 17; ataxia/001), slow (ssc, react x4). `prearms` adds a restoration to the arms
when both arms are one hit from a break (the defence of a Tekura's victim). He stands stand_s after both legs are
sound. His parry moves every parry_every s to his most damaged unbroken limb; prone, he cannot parry (002). No shield,
no mount, no attack of his on us. THE KILLS: BACKBREAKER x4 (x3 on bruised ribs, a torso wrench) on a prone target,
each within bbt_window of the last with no stand between (record 868, "in quick succession"); MIND SCYTHE with a head
at 200% and two of the five (record 941; no mind lock modelled: kb/CONFLICTS.md #7). A run is a MODEL, not a log.
"""
import argparse
import json
import os
import random
import statistics
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
TK6 = "src_new/scripts/levi_ataxia/levi/levi_scripts/tekura/002_Tekura_6Limb_Offense.lua"
KAI = "src_new/scripts/levi_ataxia/levi/ataxia/monk/004_Kai_And_Kata.lua"
MOCK = "src_new/tests/mock_mudlet.lua"
LIMBS = ("head", "torso", "left arm", "right arm", "left leg", "right leg")
GROUP = {"head": "head", "torso": "torso", "left arm": "arms", "right arm": "arms", "left leg": "legs",
         "right leg": "legs"}
AREA_WORD = {"head": "head", "torso": "torso", "arms": "arms", "legs": "legs"}   # his line: "rubs it on his <word>"
ORDERS = {"legs": ("legs", "head", "torso", "arms"), "head": ("head", "legs", "torso", "arms"),
          "torso": ("torso", "legs", "head", "arms"), "ssc": ("legs", "head", "arms", "torso"),
          "slow": ("legs", "head", "arms", "torso")}
VICTIMS = ("legs", "head", "torso", "ssc", "slow", "legs+prearms", "ssc+prearms")
KICKS = {"wwk": "head", "sdk": "torso", "mnk": "arm", "snk": "leg"}
PUNCHES = {"ucp": "head", "hkp": "torso", "spp": "arm", "hfp": "leg"}
SCYTHE_AFFS = ("stupidity", "impatience", "dizziness", "epilepsy", "confusion")
# A fork: (002 source, Lua statements run after the load).
FORKS = {
    "shipped": ("HEAD", []),
    "auto": (TK6, []),
    "wrench": (TK6, ['tekura6.config.route = "wrench"']),
    "sweep": (TK6, ['tekura6.config.route = "sweep"']),
    "legsfirst": (TK6, ['tekura6.config.route = "sweep"', "tekura6.config.sweepLegsFirst = true"]),
    "nofork": (TK6, ["tekura6.config.scytheFork = false"]),
}
DT = 0.05

try:
    import lupa.lua51 as lupa
except ImportError:  # pragma: no cover
    lupa = None


def params():
    with open(os.path.join(HERE, "params.json"), encoding="utf-8") as fh:
        raw = json.load(fh)
    return {k: v["value"] for k, v in raw.items() if not k.startswith("_")}


def head_source():
    """The 002 of HEAD in a temporary file (the shipped code)."""
    text = subprocess.run(["git", "-C", ROOT, "show", "HEAD:" + TK6], capture_output=True, text=True,
                          encoding="utf-8", check=True).stdout
    fd, path = tempfile.mkstemp(suffix="_002_head.lua")
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        fh.write(text)
    return path


class Picker:
    """One Lua runtime with the REAL 004 and a 002, and harness.lua."""

    def __init__(self, src, after):
        if lupa is None:
            raise RuntimeError("NOT RUN: tekura_sim needs lupa with Lua 5.1 (use C:/Python314/python)")
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        cwd = os.getcwd()
        os.chdir(ROOT)
        try:
            for f in (MOCK, KAI, src, os.path.join(HERE, "harness.lua")):
                self.lua.execute('dofile("%s")' % f.replace("\\", "/"))
            for code in after:
                self.lua.execute(code)
        finally:
            os.chdir(cwd)
        g = self.lua.globals()
        self._start, self._pick, self._apply = g.SIM.start, g.SIM.pick, g.SIM.apply

    def start(self, kick, punch):
        self._start(kick, punch)

    def pick(self, snap):
        s = dict(snap)
        s["hits"] = self.lua.table_from(snap["hits"])
        s["affs"] = self.lua.table_from({a: True for a in snap["affs"]})
        cmd, route = self._pick(self.lua.table_from(s))
        return str(cmd or ""), str(route or "")

    def apply(self, area):
        self._apply(area)


class Duel:
    def __init__(self, picker, P, victim, seed, trace=False):
        self.p, self.P, self.rng, self.trace = picker, P, random.Random(seed), trace
        policy, _, extra = victim.partition("+")
        self.order = ORDERS[policy]
        self.react = P["react"] * (4 if policy == "slow" else 1)
        self.prearms = extra == "prearms"
        self.t = 0.0
        self.hits = {l: 0.0 for l in LIMBS}
        self.mend = {l: False for l in LIMBS}
        self.prone = False
        self.ribs_until = -1.0
        self.affs = {}
        self.salve_until = 0.0           # his salve balance
        self.pending = None              # (resolve time, area) of his restoration
        self.next_apply = None           # when he applies next (react after a cause)
        self.stand_at = None
        self.parry, self.parry_at = None, 0.0
        self.applies = []
        self.stance, self.kai = "Scorpion", float(P["kai_start"])
        self.ready = 0.0
        self.bbt_n, self.bbt_last = 0, -99.0
        self.dead, self.by = None, None
        self.rounds, self.routes, self.log = 0, {}, []
        picker.start(P["kick"], P["punch"])

    # -- the victim ----------------------------------------------------------------------------------------------
    def broken(self, l):
        return self.hits[l] >= 100 or self.mend[l]

    def legs_sound(self):
        return not self.broken("left leg") and not self.broken("right leg")

    def add_hit(self, limb, amount):
        old = self.hits[limb]
        new = old + amount
        if old < 100 < new:
            new = 100.0
        self.hits[limb] = min(new, 200.0)
        if old < 100 <= self.hits[limb]:
            self.cause()

    def cause(self):
        if self.next_apply is None:
            self.next_apply = max(self.t, self.salve_until) + self.react * self.rng.uniform(0.6, 1.4)

    def candidate(self):
        """(area, kind) of his next salve, or None."""
        # One area at a time, in his order: its restorations, then its mendings (a leg is sound only after both).
        for area in self.order:
            limbs = [l for l in LIMBS if GROUP[l] == area]
            if any(self.hits[l] >= 100 for l in limbs):
                return area, "restoration"
            if any(self.mend[l] for l in limbs):
                return area, "mending"
        if self.prearms and all(self.hits[l] + self.P["punch"] >= 100 for l in ("left arm", "right arm")):
            return "arms", "restoration"
        return None

    def victim_step(self):
        t = self.t
        if self.pending and t >= self.pending[0]:
            area = self.pending[1]
            self.pending = None
            for l in LIMBS:
                if GROUP[l] == area and self.hits[l] >= 100:
                    if self.hits[l] >= 200:
                        # MODEL (review 2026-12-17): a mangled limb ("mutilated and broken", kb/afflictions/limb-damage.md)
                        # goes down ONE level by a restoration (to broken), and needs a second one.
                        self.hits[l] = 100.0
                        self.note("he restores his %s one level (mangled to broken)" % l)
                        break
                    self.hits[l] = 0.0
                    self.mend[l] = area in ("arms", "legs")
                    self.note("he restores his %s" % l)
                    break
            self.cause()
        if self.next_apply is not None and t >= self.next_apply and t >= self.salve_until:
            self.next_apply = None
            c = self.candidate()
            if c:
                area, kind = c
                self.applies.append(t)
                self.p.apply(AREA_WORD[area])
                if kind == "restoration":
                    self.pending = (t + self.P["restore_s"], area)
                    self.salve_until = t + self.P["restore_s"]
                else:
                    for l in LIMBS:
                        if GROUP[l] == area and self.mend[l] and self.hits[l] < 100:
                            self.mend[l] = False
                            break
                    self.salve_until = t + self.P["mend_s"]
                self.note("he applies %s to his %s" % (kind, area))
                self.next_apply = self.salve_until + self.react * self.rng.uniform(0.6, 1.4)
        if self.prone and self.legs_sound():
            if self.stand_at is None:
                self.stand_at = t + self.P["stand_s"]
            elif t >= self.stand_at:
                self.prone, self.stand_at, self.bbt_n = False, None, 0
                self.note("he stands")
        for a in [a for a, until in self.affs.items() if t >= until]:
            del self.affs[a]
        if t >= self.parry_at:
            self.parry_at = t + self.P["parry_every"] * self.rng.uniform(0.7, 1.3)
            if self.prone:
                self.parry = None
            else:
                ok = [l for l in LIMBS if self.hits[l] < 100]
                top = max((self.hits[l] for l in ok), default=0)
                best = [l for l in ok if self.hits[l] == top]
                self.parry = self.rng.choice(best) if best and top > 0 else None
        if self.prearms and self.next_apply is None and t >= self.salve_until and not self.pending and self.candidate():
            self.cause()

    def apply_clock(self):
        gaps = [b - a for a, b in zip(self.applies, self.applies[1:]) if b - a <= 60]
        return statistics.median(gaps) if len(gaps) >= 3 else None

    # -- our command ----------------------------------------------------------------------------------------------
    def strike(self, word, limb, jab_open):
        if limb and self.parry == limb and not self.prone and not jab_open:
            return False
        if limb:
            self.add_hit(limb, self.P["kick"] if word in KICKS else self.P["punch"])
        return True

    def combo(self, tokens):
        i, jab = 0, False
        while i < len(tokens):
            w = tokens[i]
            i += 1
            if w in ("mnk", "snk", "spp", "hfp"):
                side = tokens[i]
                i += 1
                limb = side + (" arm" if w in ("mnk", "spp") else " leg")
                self.strike(w, limb, jab and w in PUNCHES)
                if w in PUNCHES:
                    jab = False
            elif w in ("wwk", "sdk", "ucp", "hkp"):
                limb = KICKS.get(w) or PUNCHES.get(w)
                self.strike(w, limb, jab and w in PUNCHES)
                if w in PUNCHES:
                    jab = False
            elif w == "jbp":
                i += 1
                jab = True
            elif w == "swk":
                self.prone, self.stand_at = True, None
                self.cause()
            elif w == "wrt":
                if tokens[i] in ("left", "right"):
                    limb = tokens[i] + " " + tokens[i + 1]
                    i += 2
                else:
                    limb = tokens[i]
                    i += 1
                if self.stance != "Horse":
                    # "A wrench beside two punches needs the Horse stance" (kb/raw/abadmin/tekura_horse_840.txt; review
                    # 2026-12-17): outside it the wrench is refused (MODEL: the combo's other strikes still go).
                    self.note("the wrench is refused: %s, not Horse" % self.stance)
                    continue
                if self.hits[limb] >= 100:            # "a limb that is already damaged" (OURS reading: broken)
                    if limb == "torso":
                        self.ribs_until = self.t + self.P["ribs_s"]
                        if self.broken("left arm") and self.broken("right arm"):
                            self.prone = True
                    else:
                        self.prone = True
            elif w == "pmp":
                aff = "stupidity" if "impatience" in self.affs else "impatience"
                self.affs[aff] = self.t + self.P["aff_cure_s"]
            elif w == "rhk":
                pass

    def act(self, cmd):
        dur, struck = 0.5, False
        for piece in [x.strip() for x in cmd.replace("queue addclear free ", "").split(";") if x.strip()]:
            words = piece.split()
            if words[0] in ("unwield", "dismount"):
                continue
            if words[:2] == ["kai", "transition"]:
                if self.kai >= 10:
                    self.kai -= 10
                    self.stance = words[2].title()
                continue
            if words[0] == "kai":
                continue
            if words[0] in ("hrs", "brs", "scs"):
                self.stance = {"hrs": "Horse", "brs": "Bear", "scs": "Scorpion"}[words[0]]
                dur = dur + self.P["inline_pen"] if struck else self.P["bal_stance"]
                continue
            if words[0] == "combo":
                self.combo(words[2:])
                dur, struck = self.P["bal_combo"], True
            elif words[0] == "bbt":
                dur, struck = self.P["bal_bbt"], True
                if self.prone:
                    self.bbt_n = self.bbt_n + 1 if self.t - self.bbt_last <= self.P["bbt_window"] else 1
                    self.bbt_last = self.t
                    need = 3 if self.t < self.ribs_until else 4
                    self.note("BACKBREAKER %d of %d" % (self.bbt_n, need))
                    if self.bbt_n >= need:
                        self.dead, self.by = self.t, "bbt"
            elif words[:2] == ["mind", "scythe"]:
                dur, struck = self.P["eq_scythe"], True
                n = sum(1 for a in SCYTHE_AFFS if a in self.affs)
                if self.hits["head"] >= self.P["mangle_at"] and n >= 2:
                    self.dead, self.by = self.t, "scythe"
        return dur

    def note(self, text):
        if self.trace:
            self.log.append("%6.2f %s" % (self.t, text))

    def run(self, horizon):
        steps = int(horizon / DT)
        for _ in range(steps):
            self.victim_step()
            if self.t >= self.ready:
                snap = {"t": self.t, "hits": dict(self.hits), "affs": list(self.affs) + (["prone"] if self.prone else []),
                        "stance": self.stance, "kai": int(self.kai), "parry": self.parry,
                        "ribs": self.t < self.ribs_until, "applyClock": self.apply_clock()
                        or (self.P["carry"] and self.P["restore_s"] + self.react or None)}
                cmd, route = self.p.pick(snap)
                self.rounds += 1
                if route:
                    self.routes[route] = self.routes.get(route, 0) + 1
                if self.trace:
                    self.log.append("%6.2f [%s] %s | %s" % (self.t, route or "-", cmd.replace("queue addclear free ", ""),
                                    " ".join("%s:%d" % (l.split()[-1][:1] + (l[:1] if " " in l else ""), self.hits[l]) for l in LIMBS)))
                self.ready = self.t + self.act(cmd) if cmd else self.t + 0.5
                if self.dead is not None:
                    return self
            self.kai = min(100.0, self.kai + self.P["kai_regen"] * DT)
            self.t += DT
        return self


def cell(picker, P, victim, seeds, horizon):
    kills, by = [], {}
    for seed in seeds:
        d = Duel(picker, P, victim, seed).run(horizon)
        if d.dead is not None:
            kills.append(d.dead)
            by[d.by] = by.get(d.by, 0) + 1
    return {"rate": len(kills) / len(seeds), "median": statistics.median(kills) if kills else None, "by": by}


def fmt(c):
    med = "  -  " if c["median"] is None else "%5.1f" % c["median"]
    by = ",".join("%s %d" % (k, v) for k, v in sorted(c["by"].items()))
    return "%3.0f%% %s %-15s" % (100 * c["rate"], med, by)


def main(argv=None):
    P = params()
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--fork", action="append", choices=sorted(FORKS))
    ap.add_argument("--victim", action="append", choices=VICTIMS)
    ap.add_argument("--seeds", type=int, default=int(P["seeds"]))
    ap.add_argument("--set", action="append", default=[], help="a params.json key=value (a sensitivity)")
    ap.add_argument("--trace", action="store_true", help="one fight's rounds (--seed)")
    ap.add_argument("--seed", type=int, default=1)
    args = ap.parse_args(argv)
    for kv in args.set:
        k, _, v = kv.partition("=")
        if k not in P:
            ap.error("no parameter %s" % k)
        P[k] = float(v)
    forks = args.fork or ["shipped", "auto", "wrench", "sweep", "legsfirst", "nofork"]
    victims = args.victim or list(VICTIMS)
    head = None
    pickers = {}
    try:
        for f in forks:
            src, after = FORKS[f]
            if src == "HEAD":
                head = head or head_source()
                src = head
            # The code's own mangled line follows the simulator's (a sensitivity of both together).
            pickers[f] = Picker(src, after + ["if tekura6.config.mangledAt then tekura6.config.mangledAt = %g end" % P["mangle_at"]])
        if args.trace:
            d = Duel(pickers[forks[0]], P, victims[0], args.seed, trace=True).run(P["horizon"])
            for line in d.log:
                print(line)
            print("dead %s by %s, rounds %d, routes %s" % (d.dead, d.by, d.rounds, d.routes))
            return 0
        seeds = list(range(1, args.seeds + 1))
        print("Tekura solo forks, MODEL (UNCHECKED): kill share within %.0f s, median s to the kill, kills by route; "
              "%d seeds; kick %.0f%%, punch %.0f%%, combo %.1f s, BBT %.1f s, react %.1f s, BBT window %.1f s"
              % (P["horizon"], args.seeds, P["kick"], P["punch"], P["bal_combo"], P["bal_bbt"], P["react"],
                 P["bbt_window"]))
        print("%-13s" % "victim" + "".join("%-30s" % f for f in forks))
        means = {f: [] for f in forks}
        for v in victims:
            row = "%-13s" % v
            for f in forks:
                c = cell(pickers[f], P, v, seeds, P["horizon"])
                means[f].append(c["rate"])
                row += "%-30s" % fmt(c)
            print(row)
        print("%-13s" % "mean" + "".join("%-30s" % ("%3.0f%%" % (100 * statistics.mean(means[f]))) for f in forks))
        return 0
    finally:
        if head:
            os.remove(head)


if __name__ == "__main__":
    sys.exit(main())
