"""apostate_sim.py -- the Apostate PvP fork simulator: every kill route ("fork") of an Apostate against many victims.

    C:/Python314/python.exe -B tools/sim/apostate/apostate_sim.py                      # every fork x victim, 3 seed sets
    C:/Python314/python.exe -B tools/sim/apostate/apostate_sim.py --seeds 300 --fork adaptive --victim Runewarden
    C:/Python314/python.exe -B tools/sim/apostate/apostate_sim.py --set voyria_kill_s=15
    C:/Python314/python.exe -B tools/sim/apostate/apostate_sim.py --sweep-all --seeds 60   # each ranged parameter at its edges
    C:/Python314/python.exe -B tools/sim/apostate/apostate_sim.py --stress               # 120 s with no landing lines

PHASE 1 of the maintainer's adaptive offense (2026-12-16): analysis and simulation only; no shipped Lua is run or
changed. "now" is a port of today's lock mode (015_CC_Apostate.lua selectPrimaryCurse / selectSecondaryCurse /
selectCurses), with its two faults that cost time: the round is not sent while we are paralysed (it waits for a key
press), and a class lock curse that is no evileye (haemophilia) is refused.

THE MODEL (each number: params.json, with its tag and source; registered in tools/sim/sources.json):
- Our side: DEADEYES costs bal_deadeyes of balance and needs equilibrium up (OURS, 20 of 20); an equilibrium rider
  (DISFIGURE, SAP, CONTEMPLATE) goes after it and delays the next round when it is longer than the balance. The shield
  tattoo and CATHARSIS and VIVISECT are their own actions. Our clumsiness takes the first curse with p_fail1.
- His offense on us is one rate (disrupt_rate) of paralysis on us, disrupt_s each; it fires only while he can act (not
  paralysed, prone or asleep): that is what paralysis on him buys. Our shield, or our rebounding when we have not
  attacked for rebound_up seconds (our attack drops it: kb/CONFLICTS.md #102), takes one disruption (his raze).
- The victim: server-side curing from kb/sim/rules.json (eat, smoke, salve, focus, tree, sip; blockers, clocks, SSC
  delays, priorities, herb groups with ssc.phi: inside one herb the cure is random), his class cures (victims.json),
  insomnia (SLEEP strips it first), sleep (no active cure while asleep: Claes, ANOTHER PLAYER), mana (manaleech, SAP,
  mana sips: ASSUMPTION), voyria (cured by a sip, which anorexia blocks; a passive cure takes it first).
- Kills: voyria held voyria_kill_s; VIVISECT with four broken limbs (two tramples of a sleeping victim, as Pharaus);
  CATHARSIS below catharsis_at mana.
- THE TRACKER: the forks never read the victim's true state. They read a belief built only from lines we would see:
  our landing lines (lines_off removes them), his cure lines (an eat names the herb, not the affliction), his class
  cure lines. Each belief falls to 0 when no line renewed it for belief_ttl seconds (the bounded fallback). A curse
  sent with no landing line counts as 'sent, unconfirmed' (0.35, each repeat +0.15, at most 0.6).
Output: per fork and victim, kill share, truelock share, median/p90 seconds (OUR seconds, MODEL), per seed set.

PHASE 3 (2026-12-18): `shipped` ports 015's lock mode as it ships after phase 2 (the base every phase 3 fork is measured
against); `probe_only`, `loop_only`, `para_only` / `para_rev` and `fork` / `fork_para` add the asthma check, the
LOCK/MENTAL loop and ach-13's learned paralysis slot (one at a time, then together). DEMON CORRUPT is an action of both
(corrupt_affs, an ASSUMPTION: its damage is in no record). The results: .claude/classes/apostate.md, "Phase 3".

THE FINISH (2026-12-18): the fin_* forks play v4.7.745's round to the truelock and then one finisher (SHRIVEL or TRAMPLE
then VIVISECT, BEHEAD, two ELIMINATEs); `fin_today` is v4.7.745, `fin_block` what ships in zz, `grp_block` in sr. At the
defaults CORRUPT at corrupt_affs ends most fights before the lock, so the finish is measured with `--set corrupt_affs=99
--set voyria_kill_s=1e9` (neither is a route). --order gives him another cure order. Not in the model: a limb that
TRAMPLE leaves less than broken, SHRIVEL's and VIVISECT's refusals, his leaving the room. The results:
.claude/classes/apostate.md, "The finish".
"""
import argparse
import heapq
import json
import os
import random
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

TRUELOCK = ("paralysis", "asthma", "anorexia", "slickness", "impatience")   # .claude/classes/apostate.md, lock route
# The evileye curse words (kb/raw/abadmin/evileye_*.txt, records 80-113 and 2940) and the affliction each gives.
CURSE_AFF = {"asthma": "asthma", "anorexia": "anorexia", "paralysis": "paralysis", "impatience": "impatience",
             "manaleech": "manaleech", "weariness": "weariness", "sensitivity": "sensitivity", "clumsy": "clumsiness",
             "stupid": "stupidity", "dizzy": "dizziness", "reckless": "recklessness", "vomiting": "nausea",
             "plague": "voyria", "confusion": "confusion", "epilepsy": "epilepsy", "vertigo": "vertigo",
             "dementia": "dementia", "addiction": "addiction", "masochism": "masochism", "paranoia": "paranoia",
             "sicken": None, "sleep": None, "breach": None}
UNCONFIRMED = 0.35            # the belief of a sent curse with no landing line (model choice)
SENT_CAP = 0.6                # the most repeated sends with no line can make it
HAS_P = 0.3                   # haveAffV3 default threshold (007_Branching_State_Tracker.lua:910-912)
SURE_P = 0.5
LEGS = 4
LIMBS = ("brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg")
PASSIVE_CLASSES = ("dagaz", "syphon", "harmony", "sun")


def load_json(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as fh:
        return json.load(fh)


def load_params():
    return {k: v for k, v in load_json("params.json").items() if not k.startswith("_")}


def param_values():
    return {k: v["value"] for k, v in load_params().items()}


def victims(include_variants=True):
    return [v for v in load_json("victims.json")["victims"]]


class Rules:
    """The victim's curing from kb/sim/rules.json (the same reading as tools/sim/bard/bard_sim.py's Rules), plus sip."""

    def __init__(self, path=None):
        with open(path or os.path.join(ROOT, "kb/sim/rules.json"), encoding="utf-8") as fh:
            r = json.load(fh)["rules"]
        self.cures, self.herb, self.norandom = {}, {}, set()
        for k, v in r.items():
            if k.startswith("cure.") and isinstance(v.get("value"), dict) and "options" in v["value"]:
                aff = k[5:]
                self.cures[aff] = {o["channel"] for o in v["value"]["options"]}
                if v["value"].get("herb"):
                    self.herb[aff] = v["value"]["herb"]
                if v["value"].get("no_random_cure"):
                    self.norandom.add(aff)
        self.prio = {k[5:]: v["value"] for k, v in r.items() if k.startswith("prio.")}
        self.blocked_by = {ch: set(r["channel.%s.blocked_by" % ch]["value"])
                           for ch in ("eat", "smoke", "salve", "tree", "focus")}
        # Anorexia "prevents you from eating or drinking almost anything at all" (kb/afflictions/afflictions.json).
        self.blocked_by["sip"] = {"anorexia"}

        def clock(name):
            v = r[name]["value"]
            return (v["p10"], v["median"], v["p90"])
        self.clocks = {ch: clock("clock." + n) for ch, n in (("eat", "eat"), ("smoke", "smoke"), ("salve", "salve_short"),
                                                           ("focus", "focus"), ("tree", "tree"), ("sip", "sip"))}
        self.delay_gain = r["ssc.delay.gain"]["value"]["median"]
        self.delay_return = r["ssc.delay.return"]["value"]["median"]
        self.phi = r["ssc.phi"]["value"]


# ---------------------------------------------------------------------------------------------------------------
# The tracker: what our side can know
# ---------------------------------------------------------------------------------------------------------------

class Belief:
    def __init__(self, d):
        self.d = d
        self.p = {}                  # affliction -> (probability, time of the last line about it)
        self.votes = {}              # (a, b) -> times he cured a while b was believed on (across herbs)
        self.mana = None             # his mana share, from CONTEMPLATE only
        self.asleep = False
        self.slept_at = self.woke_at = None
        self.insomnia = True
        self.curseward = False
        self.last = {}               # channel -> time of his last cure line on it
        self.last_herb = {}          # herb -> time of his last eat line of it (the fork's goldenseal signal)

    def get(self, a):
        v = self.p.get(a)
        if not v:
            return 0.0
        prob, when = v
        return 0.0 if self.d.t - when > self.d.P["belief_ttl"] else prob

    def has(self, a, th=HAS_P):
        return self.get(a) >= th

    def set(self, a, prob):
        self.p[a] = (prob, self.d.t)

    def scale(self, a, f):
        if self.get(a) > 0:
            self.set(a, self.get(a) * f)

    def landed(self, a):
        self.set(a, 1.0)

    def sent(self, a):
        # No landing line: each send adds a little, to at most SENT_CAP (two unconfirmed sends pass SURE_P).
        p = self.get(a)
        self.set(a, UNCONFIRMED if p < UNCONFIRMED else min(SENT_CAP, p + 0.15))

    def on(self, th=SURE_P):
        return [a for a in list(self.p) if self.get(a) >= th]

    def above(self, a, b):
        """Does he cure a before b? Learned votes first, the SSC default order when he gave none."""
        ab, ba = self.votes.get((a, b), 0), self.votes.get((b, a), 0)
        if ab + ba >= 2:
            return ab > ba
        return self.d.R.prio.get(a, 25) < self.d.R.prio.get(b, 25)

    # -- his lines ------------------------------------------------------------------------------------------------
    def eat(self, herb):
        self.last["eat"] = self.d.t
        self.last_herb[herb] = self.d.t
        cands = [a for a in self.on(HAS_P) if self.d.R.herb.get(a) == herb]
        others = [a for a in self.on(SURE_P) if self.d.R.herb.get(a) not in (None, herb)
                  and "eat" in self.d.R.cures.get(a, ())]
        if cands:
            top = min(cands, key=lambda a: (self.d.R.prio.get(a, 25), a))
            for o in others:
                self.votes[(top, o)] = self.votes.get((top, o), 0) + 1
            if len(cands) == 1:
                self.set(top, 0.0)
            else:
                for a in cands:
                    self.scale(a, 1.0 - 1.0 / len(cands))   # random inside one herb (kb/CONFLICTS.md #107)

    def smoke(self):
        self.last["smoke"] = self.d.t
        self.set("asthma", 0.0)                             # a smoke proves no asthma
        cands = [a for a in self.on(HAS_P) if "smoke" in self.d.R.cures.get(a, ())]
        if cands:
            self.set(min(cands, key=lambda a: (self.d.R.prio.get(a, 25), a)), 0.0)

    def salve(self, a):
        self.last["salve"] = self.d.t
        self.set("slickness", 0.0)
        self.set(a, 0.0)                                    # the salve line names the place (epidermal to body)

    def focus(self):
        self.last["focus"] = self.d.t
        self.set("impatience", 0.0)
        cands = [a for a in self.on(HAS_P) if "focus" in self.d.R.cures.get(a, ())]
        if cands:
            self.set(min(cands, key=lambda a: (self.d.R.prio.get(a, 25), a)), 0.0)

    def random_one(self, chan):
        self.last[chan] = self.d.t
        if chan == "tree":
            self.set("paralysis", 0.0)
        cands = [a for a in self.on(HAS_P) if a in self.d.R.cures and a not in self.d.R.norandom]
        for a in cands:
            self.scale(a, 1.0 - 1.0 / len(cands))

    def passive(self):
        self.last["passive"] = self.d.t
        if self.has("voyria"):
            self.set("voyria", 0.0)
        else:
            self.random_one("passive")

    def sip(self):
        self.last["sip"] = self.d.t
        self.set("anorexia", 0.0)


# ---------------------------------------------------------------------------------------------------------------
# One fight
# ---------------------------------------------------------------------------------------------------------------

class Duel:
    def __init__(self, fork, P, R, victim, seed, lines_off=False, learn_votes=True):
        self.fork, self.R, self.V = fork, R, victim
        self.P = dict(P)
        for k in ("disrupt_rate", "disrupt_s"):
            if k in victim:
                self.P[k] = victim[k]
        self.rnd = random.Random(seed)
        self.lines_off = lines_off
        self.learn_votes = learn_votes
        self.t = 0.0
        self.q, self.seq = [], 0
        self.affs, self.pending = set(), set()
        self.busy = {ch: 0.0 for ch in ("eat", "smoke", "salve", "focus", "tree", "sip")}
        self.cure_ready = {}
        self.mana = 1.0
        self.insomnia = self.rnd.random() < P["p_insomnia"]
        self.asleep_until = -1.0
        self.curseward = False
        self.restore_at = 0.0        # his RESTORE (Survival) is free again
        self.voyria_tok = 0
        # our side
        self.bal_at = self.eq_at = 0.0
        self.para_until = -1.0
        self.press_after_para = False
        self.shield = False
        self.last_attack = -99.0
        self.dead = None
        self.lock_t = None
        self.lock_since = None       # the start of the truelock he is in now (group damage kills after group_kill_s)
        self.actions = 0
        self.sends = []              # (t, action tuple)
        self.refused = 0
        self.disrupts = [0, 0]       # taken, absorbed
        self.mem = {}
        self.cursed = set()          # afflictions our evileye laid (DEMON CORRUPT lifts them: record 224)
        self.on_at, self.lives = {}, {}   # affliction -> when it last landed; affliction -> [seconds it lived]
        self.B = Belief(self)

    # -- events --------------------------------------------------------------------------------------------------
    def at(self, when, kind, *args):
        self.seq += 1
        heapq.heappush(self.q, (when, self.seq, kind, args))

    def draw(self, ch):
        if ch == "eat" and self.V.get("eat_clock"):
            # A measured eat-to-eat gap already holds the server's return delay, which start() adds again.
            lo, med, hi = (x - self.R.delay_return for x in self.V["eat_clock"])
        else:
            lo, med, hi = self.R.clocks[ch]
        return self.rnd.uniform(lo, hi)

    def run(self):
        P = self.P
        self.at(0.0, "us")
        for i, c in enumerate(self.V["cures"]):
            if c.get("passive"):
                self.at(self.rnd.uniform(0, P[c["period"]]), "passive", i)
        if P["disrupt_rate"] > 0:
            self.at(self.rnd.expovariate(P["disrupt_rate"]), "disrupt")
        if P["group_rate"] > 0:
            self.at(self.rnd.expovariate(P["group_rate"]), "ally")
        if P["curseward_rate"] > 0:
            self.at(self.rnd.expovariate(P["curseward_rate"]), "curseward")
        self.at(1.0, "tick")
        guard = 0
        while self.q and not self.dead:
            when, _, kind, args = heapq.heappop(self.q)
            if when > P["fight_cap"]:
                break
            guard = guard + 1 if when == self.t else 0
            if guard > 500:
                raise RuntimeError("zero-time loop at %.3f (%s)" % (when, kind))
            self.t = when
            getattr(self, "ev_" + kind)(*args)
            if all(a in self.affs for a in TRUELOCK):
                if self.lock_t is None:
                    self.lock_t = self.t
                if self.lock_since is None:
                    self.lock_since = self.t
                    if P["group_rate"] > 0 and P["group_kill_s"] > 0:
                        self.at(self.t + P["group_kill_s"], "groupkill", self.t)
            else:
                self.lock_since = None
        return self

    # -- the victim's state ----------------------------------------------------------------------------------------
    def prio(self, a):
        return self.V.get("prio", {}).get(a, self.R.prio.get(a, 25))

    def asleep(self):
        return self.t < self.asleep_until

    @property
    def broken(self):
        return sum(1 for a in LIMBS if a in self.affs)

    def break_limbs(self, n):
        """SHRIVEL and TRAMPLE: n more limbs out, at random; mending (salve: slickness and sleep block it) or RESTORE
        heals them. The trample prints one line a limb; SHRIVEL's line is not captured (our run line stands in)."""
        free = [a for a in LIMBS if a not in self.affs]
        for a in self.rnd.sample(free, min(n, len(free))):
            self.give(a)
            self.B.landed(a)

    def restore(self):
        """RESTORE (record 1401: 3.00 s of equilibrium BASE, dearer with each broken limb; "Useable paralysed: No") heals
        every broken limb. He uses it at two broken limbs when his salve is blocked (ASSUMPTION)."""
        if self.P["restore"] and self.broken >= 2 and self.t >= self.restore_at and "paralysis" not in self.affs \
                and not self.asleep() and "slickness" in self.affs:
            self.restore_at = self.t + self.P["restore_s"]
            for a in LIMBS:
                self.take(a)
                self.B.set(a, 0.0)                   # "X crackles with blue energy ..." is seen (trigger 397)

    def able(self):
        return not ("paralysis" in self.affs or "prone" in self.affs or self.asleep())

    def give(self, a):
        if a == "voyria" and "voyria" not in self.affs:
            self.voyria_tok += 1
            self.at(self.t + self.P["voyria_kill_s"], "voyria", self.voyria_tok)
        if a not in self.affs:
            self.on_at[a] = self.t
        self.affs.add(a)
        self.try_cures(False)

    def take(self, a):
        if a in self.affs and a in self.on_at:
            self.lives.setdefault(a, []).append(self.t - self.on_at.pop(a))
        self.affs.discard(a)
        self.pending.discard(a)
        if a == "voyria":
            self.voyria_tok += 1

    # -- the victim's curing ---------------------------------------------------------------------------------------
    def blocked(self, ch):
        return self.asleep() or bool(self.R.blocked_by.get(ch, set()) & self.affs)

    def tree_allowed(self):
        """The victim's tree policy. Here: server-side curing's `CURING TREE ON`, the tree on any curable affliction
        while a normal cure is unavailable (kb/curing/server-side-curing.md). The Shaman sim's --victim-tree overrides it."""
        return True

    def try_cures(self, returning):
        if self.dead:
            return
        affs = self.affs - self.pending
        for ch in ("eat", "smoke", "salve", "focus", "tree", "sip"):
            if self.busy[ch] > self.t or self.blocked(ch):
                continue
            if ch == "tree" and not self.tree_allowed():
                continue
            if ch == "tree":
                cands = [a for a in affs if a not in self.R.norandom and a in self.R.cures]
                pick = self.rnd.choice(sorted(cands)) if cands else None
            else:
                cands = [a for a in affs if ch in self.R.cures.get(a, ())]
                pick = min(cands, key=lambda a: (self.prio(a), a)) if cands else None
            if pick is None:
                if ch == "sip" and self.mana < self.P["sip_mana_at"]:
                    self.start(ch, "mana", returning)
                continue
            affs.discard(pick)
            self.start(ch, pick, returning)
        self.restore()
        self.class_cures()

    def start(self, ch, a, returning):
        delay = self.R.delay_return if returning else self.R.delay_gain
        self.busy[ch] = self.t + delay + self.draw(ch)
        self.at(self.t + delay, "cure", ch, a)
        if a != "mana":
            self.pending.add(a)
        self.at(self.busy[ch], "chan", ch)

    def ev_chan(self, ch):
        self.try_cures(True)

    def ev_cure(self, ch, a):
        self.pending.discard(a)
        if self.dead:
            return
        if a == "mana":
            self.mana = min(1.0, self.mana + self.P["sip_mana_gain"])
            return
        if a not in self.affs or self.blocked(ch):
            return
        # His cure lines are third-person lines: seen also when our own landing lines are missing.
        if ch == "eat":
            herb = self.R.herb.get(a)
            group = sorted(x for x in self.affs if self.R.herb.get(x) == herb)
            phi = 1.0 / len(group) if getattr(self.R, "phi_uniform", False) and group else self.R.phi
            if len(group) > 1 and self.rnd.random() >= phi:
                a = self.rnd.choice([x for x in group if x != a])
            self.B.eat(herb)
        elif ch == "smoke":
            self.B.smoke()
        elif ch == "salve":
            self.B.salve(a)
        elif ch == "focus":
            self.B.focus()
        elif ch == "tree":
            self.B.random_one("tree")
        elif ch == "sip":
            self.B.sip()
        self.take(a)

    def ev_insomnia(self):
        # The server's curing raises insomnia again (ours: 0.05-0.18 s after each strip); not while he sleeps.
        if self.dead:
            return
        if self.asleep():
            self.at(self.asleep_until + self.P["insomnia_back_s"], "insomnia")
            return
        self.insomnia = True
        self.B.insomnia = True

    def ev_nightmare(self):
        # SUMMON NIGHTMARE (apostasy_nightmare_212.txt): hypersomnia first; if present, dementia.
        if not self.dead:
            a = "dementia" if "hypersomnia" in self.affs else "hypersomnia"
            self.give(a)
            self.B.landed(a)                         # its line is seen (UNVERIFIED: the line is not captured)
        self.at(self.t + self.P["nightmare_period"], "nightmare")

    def class_cures(self):
        for i, c in enumerate(self.V["cures"]):
            if c.get("passive") or self.cure_ready.get(i, 0.0) > self.t or self.asleep():
                continue
            if set(c.get("blocked_by", ())) & self.affs:
                continue
            if self.class_take(c):
                self.cure_ready[i] = self.t + self.P[c["lockout"]]
                if c["kind"] == "asthma":       # FITNESS: the line proves asthma gone and weariness absent
                    self.B.last["fitness"] = self.t
                    self.B.set("asthma", 0.0)
                    self.B.set("weariness", 0.0)
                else:
                    self.B.random_one("class")

    def class_take(self, c):
        pool = [a for a in self.affs if a not in self.R.norandom and a in self.R.cures]
        kind = c["kind"]
        if len(pool) < c.get("min_affs", 1):
            return False
        if kind in ("asthma", "paralysis"):
            if kind in self.affs:
                self.take(kind)
                return True
            return False
        if kind == "all":
            for a in pool:
                self.take(a)
            return True
        if kind == "bellwort":
            bell = [a for a in pool if self.R.herb.get(a) == "bellwort"]
            if not bell:
                return False
            self.take(min(bell, key=lambda a: (self.prio(a), a)))
            return True
        order = sorted(pool, key=lambda a: (self.prio(a), a))
        if kind == "impatience_first" and "impatience" in self.affs:
            order = ["impatience"] + [a for a in order if a != "impatience"]
        for a in order[:3 if kind == "three" else 1]:
            self.take(a)
        return bool(order)

    def ev_passive(self, i):
        c = self.V["cures"][i]
        if not self.dead:
            if c.get("passive_first") and "voyria" in self.affs:
                self.take("voyria")
            else:
                pool = [a for a in self.affs if a not in self.R.norandom and a in self.R.cures]
                if pool:
                    self.take(self.rnd.choice(sorted(pool)))
            self.B.passive()
            self.try_cures(False)
        self.at(self.t + self.P[c["period"]], "passive", i)

    def ev_tick(self):
        if "manaleech" in self.affs:
            self.mana = max(0.0, self.mana - self.P["manaleech_drain"])
        self.try_cures(False)
        self.at(self.t + 1.0, "tick")

    def ev_voyria(self, tok):
        if tok == self.voyria_tok and "voyria" in self.affs and not self.dead:
            self.dead = "voyria"

    def ev_wake(self):
        if self.dead:
            return
        if self.P["hyp_holds_sleep"] and "hypersomnia" in self.affs and self.t < self.mem.get("sleep_cap", 0.0):
            self.asleep_until = self.t + 0.5         # a hypersomniac cannot wake; WAKE is tried again
            self.at(self.asleep_until, "wake")
            return
        if not self.asleep():
            self.B.asleep = False
            self.B.woke_at = self.t                  # the wake line is seen
            self.take("prone")
            self.try_cures(False)

    def ev_ally(self):
        if not self.dead:
            a = self.rnd.choice(ALLY_POOL)
            self.give(a)
            if self.P["group_seen"]:
                self.B.landed(a)
        self.at(self.t + self.rnd.expovariate(self.P["group_rate"]), "ally")

    def ev_groupkill(self, since):
        if not self.dead and self.lock_since == since:
            self.dead = "group damage"

    def ev_strike(self, how):
        """A finisher that needs time lands only if he still cannot act (ASSUMPTION: free, he walks out or stops it)."""
        if not self.dead and not self.able():
            self.dead = how

    def ev_curseward(self):
        if not self.dead and self.able() and not self.curseward:
            self.curseward = True
            self.B.curseward = True                 # the curseward line is seen
        self.at(self.t + self.rnd.expovariate(self.P["curseward_rate"]), "curseward")

    # -- his offense on us -----------------------------------------------------------------------------------------
    def ev_disrupt(self):
        if not self.dead and self.able():
            if self.shield:
                self.shield = False
                self.disrupts[1] += 1
            elif self.t - self.last_attack >= self.P["rebound_up"]:
                self.disrupts[1] += 1
                self.last_attack = self.t            # razed: the aura comes back rebound_up after the next smoke
            else:
                self.disrupts[0] += 1
                self.para_until = max(self.para_until, self.t + self.P["disrupt_s"])
                if self.fork.get("para_guard"):
                    self.press_after_para = True
        self.at(self.t + self.rnd.expovariate(self.P["disrupt_rate"]), "disrupt")

    # -- our side --------------------------------------------------------------------------------------------------
    def ev_us(self):
        if self.dead:
            return
        P = self.P
        if self.t < self.para_until:
            self.at(self.para_until, "us")
            return
        if self.press_after_para:
            self.press_after_para = False
            lo, hi = P["press_s"]
            self.at(self.t + self.rnd.uniform(lo, hi), "us")
            return
        ready = max(self.bal_at, self.eq_at)
        if self.t < ready - 1e-9:
            self.at(ready, "us")
            return
        if P["nightmare"] and not self.mem.get("pentagram"):
            # CARVE PENTAGRAM (1.00 s of balance, record 165), then SUMMON NIGHTMARE (4.00 s of equilibrium, record
            # 212): without the pentagram the game refuses the summon (ours, against Arcturus, 3 of 3).
            self.mem["pentagram"] = True
            self.sends.append((self.t, ("setup",)))
            self.bal_at = self.t + P["bal_pentagram"]
            self.eq_at = self.bal_at + self.eq(P["eq_summon"])
            self.at(self.eq_at + self.rnd.uniform(0, P["nightmare_period"]), "nightmare")
            self.at(max(self.bal_at, self.eq_at) + P["round_gap"], "us")
            return
        act = self.fork["policy"](self)
        self.actions += 1
        self.sends.append((self.t, act))
        nxt = self.do(act)
        self.at(max(nxt, self.t + 1e-3), "us")

    def eq(self, base):
        return base * self.P["eq_factor"]

    def do(self, act):
        P = self.P
        kind = act[0]
        if kind == "deadeyes":
            c1, c2 = act[1], act[2]
            if c1 not in CURSE_AFF or c2 not in CURSE_AFF:
                self.refused += 1                    # "deadeyes T haemophilia X": no such evileye; the key is pressed again
                lo, hi = P["press_s"]
                return self.t + self.rnd.uniform(lo, hi)
            self.last_attack = self.t
            self.shield = False
            first = self.rnd.random() >= P["p_fail1"]
            if first:
                self.curse(c1)
            self.curse(c2)
            self.bal_at = self.t + P["bal_deadeyes"]
            rider = act[3] if len(act) > 3 else None
            if rider:
                self.rider(rider)
            return max(self.bal_at, self.eq_at) + P["round_gap"]
        if kind == "shield":
            self.shield = True
            self.eq_at = self.t + self.eq(P["eq_shield"])
            return max(self.bal_at, self.eq_at) + P["round_gap"]
        if kind == "catharsis":
            self.last_attack = self.t
            self.eq_at = self.t + self.eq(P["eq_catharsis"])
            if self.mana < P["catharsis_at"]:
                self.dead = "catharsis"
            return self.eq_at + P["round_gap"]
        if kind == "trample":
            self.last_attack = self.t
            self.bal_at = self.t + P["trample_s"]
            # A paralysed target counts as prone (Tabethys, 3 of 3 tramples on awake, paralysed targets; record 1472's
            # list of "prone" names paralysed).
            if self.asleep() or "prone" in self.affs or "paralysis" in self.affs:
                n = P["trample_limbs"][min(self.mem.get("tramples", 0), len(P["trample_limbs"]) - 1)]
                self.mem["tramples"] = self.mem.get("tramples", 0) + 1
                self.break_limbs(n)
            return self.bal_at + P["round_gap"]
        if kind == "vivisect":
            self.last_attack = self.t
            self.eq_at = self.t + self.eq(P["eq_vivisect"])
            if self.broken >= LEGS:
                self.dead = "vivisect"
            return self.eq_at + P["round_gap"]
        if kind == "shrivel":
            # SHRIVEL (record 129: 2.10 s of equilibrium, 300 mana; no prone, lock or health condition in the record).
            self.last_attack = self.t
            self.eq_at = self.t + self.eq(P["eq_shrivel"])
            self.break_limbs(P["shrivel_limbs"])
            return max(self.bal_at, self.eq_at) + P["round_gap"]
        if kind == "eliminate":
            # DAEGGER ELIMINATE (record 204): the close-in's length and its success are not known; 015 holds
            # eliminate_hold seconds after it. eliminate_kills 0: it never lands (the worst case), 1: it lands.
            self.last_attack = self.t
            self.eq_at = self.t + self.eq(P["eq_eliminate"])
            self.mem["elims"] = self.mem.get("elims", 0) + 1
            if P["eliminate_kills"]:
                self.at(self.t + P["eliminate_hold"], "strike", "eliminate")
            return self.t + max(P["eliminate_hold"], self.eq(P["eq_eliminate"])) + P["round_gap"]
        if kind == "behead":
            # BEHEAD (Weaponry, record 1472): a paralysed or prone target; "wait a few seconds", and he must still be
            # in the room. behead_s from the swing to the death (Agathon, Mystor's log). We send nothing meanwhile.
            self.last_attack = self.t
            self.bal_at = self.t + P["behead_s"]
            if not self.able():
                self.at(self.t + P["behead_s"], "strike", "behead")
            return self.bal_at + P["round_gap"]
        if kind == "corrupt":
            # DEMON CORRUPT (record 224: 3.00 s of equilibrium; "all curses ... through the application of evileye
            # ... lifted, but at a terrible price"). Its damage per affliction is in no record: the model kills when
            # he holds corrupt_affs afflictions or more (ASSUMPTION), else it only lifts our evileye curses.
            self.last_attack = self.t
            self.eq_at = self.t + self.eq(P["eq_corrupt"])
            self.mem["corrupts"] = self.mem.get("corrupts", 0) + 1
            if len(self.affs - {"prone"} - set(LIMBS)) >= P["corrupt_affs"]:
                self.dead = "corrupt"
            else:
                for a in list(self.cursed):
                    self.take(a)
                    self.B.set(a, 0.0)
                self.cursed = set()
            return max(self.bal_at, self.eq_at) + P["round_gap"]
        raise ValueError(act)

    def rider(self, r):
        P = self.P
        if r == "disfigure":
            self.eq_at = self.t + self.eq(P["eq_disfigure"])
            self.give("disloyalty")
            if not self.lines_off:
                self.B.landed("disloyalty")
        elif r == "shrivel":
            # what-if: SHRIVEL off balance, inside the DEADEYES balance (as DISFIGURE goes); UNVERIFIED for SHRIVEL.
            self.eq_at = self.t + self.eq(P["eq_shrivel"])
            self.break_limbs(P["shrivel_limbs"])
        elif r == "sap":
            self.eq_at = self.t + self.eq(P["eq_sap"])
            self.mana = max(0.0, self.mana - P["sap_drain"])
        elif r == "contemplate":
            self.eq_at = self.t + self.eq(1.0)       # CONTEMPLATE: 1.00 s of equilibrium (apostasy_contemplate_221.txt)
            self.B.mana = self.mana

    def curse(self, c):
        B = self.B
        if self.curseward and c != "breach":
            return                                   # the curseward takes it
        if c == "breach":
            if self.curseward:
                self.curseward = False
                B.curseward = False
            return
        if c == "sleep":
            # Record 110: it strips the sleep defences first, else it sleeps him. Two in one DEADEYES strip and sleep
            # (Claes log Lc 930-935, ANOTHER PLAYER); he falls prone. Without hypersomnia the server wakes him at once
            # (ours: 0.04-0.13 s, 4 of 4). hyp_holds_sleep 1 is a what-if: Claes, a hypersomniac, woke 4 ms after it.
            if self.insomnia:
                self.insomnia = False
                B.insomnia = False
                self.at(self.t + self.P["insomnia_back_s"], "insomnia")
            elif not self.asleep():
                self.mem["sleep_cap"] = self.t + self.P["wake_s"]
                self.asleep_until = self.t + self.P["wake_nohyp"]
                self.affs.add("prone")
                self.at(self.asleep_until, "wake")
                B.asleep = True
                B.slept_at = self.t
            return
        if c == "sicken":
            a = "slickness" if "manaleech" in self.affs else "manaleech"
            seen_a = "slickness" if B.has("manaleech") else "manaleech"
        else:
            a = seen_a = CURSE_AFF[c]
        self.give(a)
        self.cursed.add(a)
        if self.lines_off:
            B.sent(seen_a)
        else:
            B.landed(a)


# ---------------------------------------------------------------------------------------------------------------
# The forks. Each reads d.B (the belief), d.V (the class row: our NDB knows his class), our own clocks; never d.affs.
# ---------------------------------------------------------------------------------------------------------------

def class_lock(d):
    return d.V.get("class_lock", "plague")


def locked(d, th=SURE_P):
    return all(d.B.get(a) >= th for a in TRUELOCK)


def first_missing(d, order, exclude=(), th=HAS_P):
    for c in order:
        a = CURSE_AFF.get(c)
        if c == "sicken":
            a = "slickness"
        if c in exclude or a is None:
            continue
        if d.B.get(a) < th:
            return c
    return None


def now_pair(d):
    """015_CC_Apostate.lua lock mode (selectCurses -> selectPrimaryCurse, selectSecondaryCurse), V3 'has' at 0.3."""
    B = d.B
    p = B.get
    has = B.has
    if B.curseward:
        return "breach", now_second(d, "breach")
    tl = min(p(a) for a in TRUELOCK)
    if tl >= 0.7:
        lock_c = class_lock(d)
        lock_a = CURSE_AFF.get(lock_c, lock_c)
        if not has(lock_a):
            return lock_c, now_second(d, lock_c)
    if p("asthma") >= 0.33:
        if not has("manaleech"):
            c1 = "manaleech"
        elif not has("impatience"):
            c1 = "impatience"
        elif has("impatience") and not has("slickness"):
            c1 = "sicken"
        elif has("slickness") and not has("anorexia"):
            c1 = "anorexia"
        elif not has("weariness"):
            c1 = "weariness"
        else:
            lock_c = class_lock(d)
            c1 = lock_c if not has(CURSE_AFF.get(lock_c, lock_c)) else "plague"
    else:
        if p("clumsiness") < 0.33:
            c1 = "clumsy"
        elif p("weariness") < 0.33:
            c1 = "weariness"
        else:
            c1 = "asthma"
    return c1, now_second(d, c1)


def now_second(d, c1):
    B = d.B
    p, has = B.get, B.has
    if c1 == "anorexia" and (p("slickness") < 1.0 or p("paralysis") < 1.0):
        return "sicken"
    if not has("paralysis") and c1 != "paralysis":
        return "paralysis"
    if not has("asthma") and c1 != "asthma":
        return "asthma"
    if p("asthma") >= 0.33 and not has("manaleech") and c1 != "manaleech":
        return "manaleech"
    if not has("impatience") and c1 != "impatience":
        return "impatience"
    if has("impatience") and p("asthma") >= 0.33 and not has("slickness") and c1 != "sicken":
        return "sicken"
    if (has("slickness") or c1 == "sicken") and not has("anorexia") and c1 != "anorexia":
        return "anorexia"
    if not has("weariness") and c1 != "weariness":
        return "weariness"
    lock_c = class_lock(d)
    if not has(CURSE_AFF.get(lock_c, lock_c)) and c1 != lock_c:
        return lock_c
    return "plague" if c1 != "plague" else "paralysis"


def p_now(d):
    c1, c2 = now_pair(d)
    return ("deadeyes", c1, c2)


def sleep_route(d, pair_fill):
    """Pharaus's end (Claes log Lc 931-1060): SLEEP (insomnia first), two tramples of the sleeper, VIVISECT."""
    B = d.B
    if d.broken >= LEGS or d.mem.get("tramples", 0) >= len(d.P["trample_limbs"]):
        return ("vivisect",)
    if B.asleep:                                     # the 'falls asleep' line is seen; it ends at the wake line
        return ("trample",)
    if B.has("hypersomnia", SURE_P) and d.mem.get("sleep_ok", True):
        return ("deadeyes", "sleep", "sleep")        # strip and sleep in one round (Claes log Lc 930-935)
    return ("deadeyes", pair_fill, "paralysis" if pair_fill != "paralysis" else "impatience")


def p_pharaus(d):
    B = d.B
    if B.curseward:
        return ("deadeyes", "breach", "paralysis")
    if locked(d):
        miss = first_missing(d, ("paralysis", "asthma", "impatience", "anorexia", "sicken")) or "paralysis"
        return sleep_route(d, miss)
    if not B.has("asthma"):
        return ("deadeyes", "paralysis", "asthma")
    order = ("impatience", "manaleech", "anorexia", "sicken", "weariness")
    c = first_missing(d, order) or "weariness"
    if c in ("anorexia", "sicken"):
        return ("deadeyes", "anorexia", "sicken")    # Lc 671-675: anorexia and slickness in one round
    if not B.has("paralysis", SURE_P):
        return ("deadeyes", "paralysis", c)
    return ("deadeyes", c, first_missing(d, order, exclude=(c,)) or "paralysis")


def asthma_shielded(d):
    """Will his next eat take something other than asthma? Yes when a believed affliction he cures BEFORE asthma (his
    learned order) sits on another herb, or paralysis lands in this round and he ranks it above asthma."""
    B = d.B
    for a in B.on(SURE_P):
        if a != "asthma" and "eat" in d.R.cures.get(a, ()) and d.R.herb.get(a) != d.R.herb.get("asthma") \
                and B.above(a, "asthma"):
            return True
    return False


def class_blocker(d):
    """The curse that shuts his active class cure, if an evileye can give it (victims.json blocked_by), and only for
    a class cure that breaks the lock's core: one that takes asthma (FITNESS) or every affliction (PHOENIX). A cure
    of one affliction every 10 s or more is no faster than a passive tick: its blocker waits for the class lock."""
    for c in d.V["cures"]:
        if c.get("passive") or c["kind"] not in ("asthma", "all"):
            continue
        for b in c.get("blocked_by", ()):
            for word, aff in CURSE_AFF.items():
                if aff == b:
                    return word
    return None


def adaptive_pair(d, knight_rules=True):
    """The decision model (the report's pseudocode): blocker, paralysis, asthma, then the smoke and salve pieces only
    while asthma is shielded, then the class lock."""
    B = d.B
    if B.curseward:
        return ["breach", "paralysis"]
    blocker = class_blocker(d) if knight_rules else None
    para_first = B.above("paralysis", "asthma")
    # His tree is due again (a tree line seen, its clock run out): paralysis blocks it. No line seen: no timing.
    tree_due = "tree" in B.last and d.t - B.last["tree"] >= d.R.clocks["tree"][0]
    want = []
    if not B.has("paralysis", SURE_P) or tree_due or (para_first and B.has("asthma", SURE_P)):
        want.append("paralysis")                     # it soaks his eat and blocks the tree; he cannot hit us
    fitness_spent = d.t - B.last.get("fitness", -99.0) < d.P["lockout_fitness"] - d.P["bal_deadeyes"]
    sent_last = d.mem.get("blocker_round", -9) >= d.actions - 1
    if blocker and blocker != "paralysis" and not B.has(CURSE_AFF[blocker], SURE_P) \
            and not (blocker == "weariness" and fitness_spent) and not sent_last:
        want.append(blocker)                         # weariness before asthma: shuts FITNESS (not while it is spent)
        d.mem["blocker_round"] = d.actions           # and not twice in a row: asthma gets the next round
    if not B.has("asthma", SURE_P):
        want.append("asthma")
    else:
        shielded = asthma_shielded(d) or ("paralysis" in want and para_first)
        if not B.has("impatience", SURE_P):
            want.append("impatience")                # shuts FOCUS (which cures anorexia)
        if shielded and not B.has("manaleech", HAS_P):
            want.append("manaleech")
        if shielded and B.has("manaleech", HAS_P) and not B.has("slickness", SURE_P):
            want.append("sicken")
        if B.has("slickness", HAS_P) and not B.has("anorexia", SURE_P):
            want.append("anorexia")
        if not knight_rules and not B.has("weariness", SURE_P):
            want.append("weariness")
    lock_c = class_lock(d)
    if lock_c in CURSE_AFF and lock_c not in want and not B.has(CURSE_AFF.get(lock_c) or "", SURE_P):
        want.append(lock_c)
    for fill in ("asthma", "impatience", "paralysis", "anorexia", "weariness", "stupid"):
        if len(want) >= 2:
            break
        if fill not in want:
            want.append(fill)
    return want[:2]


def p_rules(d, knight_rules=True, disloyalty=True):
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if locked(d):
        # Both finishers at once: SLEEP (insomnia first) with voyria in the other slot; a sleeper is trampled and
        # vivisected, and voyria runs meanwhile. A passive cure that takes voyria first is timed: voyria goes in
        # right after its tick (the window), else the slot keeps a lock piece.
        passive = [c for c in d.V["cures"] if c.get("passive_first")]
        window = True
        for c in passive:
            if "passive" in B.last:
                since = d.t - B.last["passive"]
                window = window and d.P[c["period"]] - since > d.P["voyria_kill_s"] + 0.5
        miss = first_missing(d, ("paralysis", "asthma", "impatience", "anorexia", "sicken"), th=SURE_P)
        other = "plague" if window and not B.has("voyria", SURE_P) else (miss or "paralysis")
        return sleep_route(d, other)
    c1, c2 = adaptive_pair(d, knight_rules)
    rider = None
    if disloyalty and d.V.get("falcon") and B.has("asthma", SURE_P) and not B.has("disloyalty", HAS_P) \
            and (B.has("manaleech", HAS_P) or B.has("slickness", HAS_P)):
        rider = "disfigure"                          # behind asthma; his own falcon turns on him
    # The shield as a tempo tool: he can swing (no paralysis believed), we hold asthma, and no shield for 10 s.
    if d.P["shield_every"] and not d.shield and not B.has("paralysis", SURE_P) and rider is None \
            and B.has("asthma", SURE_P) and d.t - d.mem.get("shield_t", -99.0) >= 10.0:
        d.mem["shield_t"] = d.t
        return ("shield",)
    return ("deadeyes", c1, c2, rider) if rider else ("deadeyes", c1, c2)


def adaptive_curses(d):
    """THE DECISION MODEL. Today's slot plan (curse 1 the lock chain, curse 2 paralysis first), which the simulator
    finds strongest, plus what the records and the opponent model add:
    - the class blocker first, before asthma, only for a class cure that takes asthma or everything (FITNESS: weariness;
      PHOENIX), and not while his FITNESS is spent (its line seen less than a lockout ago);
    - the kelp stack (clumsiness) only where no class blocker takes its place;
    - a smoke curse (manaleech, SICKEN) only while asthma is shielded: he holds an affliction he cures before asthma
      on another herb (his learned order), or paralysis lands this round and he cures paralysis first;
    - paralysis also when his tree is due (a tree line seen, its clock run out);
    - the class lock only when it is an evileye (no 'haemophilia' against a Magi or a Sylvan)."""
    B = d.B
    if B.curseward:
        return "breach", "paralysis"
    p, has = B.get, B.has
    blocker = class_blocker(d)
    fitness_spent = d.t - B.last.get("fitness", -99.0) < d.P["lockout_fitness"] - d.P["bal_deadeyes"]
    tree_due = "tree" in B.last and d.t - B.last["tree"] >= d.R.clocks["tree"][0]
    para_first = B.above("paralysis", "asthma")
    lock_c = class_lock(d) if class_lock(d) in CURSE_AFF else None
    if p("asthma") >= 0.33:
        shield = asthma_shielded(d) or para_first
        chain = []
        if shield and not has("manaleech"):
            chain.append("manaleech")
        if not has("impatience"):
            chain.append("impatience")
        if shield and has("manaleech") and not has("slickness"):
            chain.append("sicken")
        if has("slickness") and not has("anorexia"):
            chain.append("anorexia")
        if blocker and not has(CURSE_AFF[blocker]) and not fitness_spent:
            chain.append(blocker)
        if not has("weariness"):
            chain.append("weariness")
        if lock_c and not has(CURSE_AFF[lock_c] or ""):
            chain.append(lock_c)
        c1 = chain[0] if chain else "plague"
    elif blocker and p(CURSE_AFF[blocker]) < 0.33 and not fitness_spent:
        c1 = blocker                                  # weariness before asthma: FITNESS cannot take it
    elif not blocker and p("clumsiness") < 0.33:
        c1 = "clumsy"                                 # the kelp stack, where no blocker stands in
    else:
        c1 = "asthma"
    if tree_due and c1 != "paralysis" and not has("paralysis", SURE_P):
        return c1, "paralysis"
    c2 = now_second(d, c1)
    if c2 not in CURSE_AFF or (c2 == "sicken" and not (asthma_shielded(d) or para_first)):
        c2 = "paralysis" if c1 != "paralysis" else "impatience"
    return c1, c2


def asthma_first(d):
    """The switch signal: he cures asthma before paralysis (his learned votes say so)."""
    ab, ba = d.B.votes.get(("asthma", "paralysis"), 0), d.B.votes.get(("paralysis", "asthma"), 0)
    return ab >= 2 and ab > ba


def finisher(d):
    """At a truelock: SLEEP (insomnia first) with voyria in the other slot when his passive cure leaves a window."""
    B = d.B
    window = True
    for c in d.V["cures"]:
        if c.get("passive_first") and "passive" in B.last:
            window = window and d.P[c["period"]] - (d.t - B.last["passive"]) > d.P["voyria_kill_s"] + 0.5
    if B.asleep or d.mem.get("tramples", 0) or (B.has("hypersomnia", SURE_P) and d.mem.get("sleep_ok", True)):
        miss = first_missing(d, ("paralysis", "asthma", "impatience", "anorexia", "sicken"), th=SURE_P)
        other = "plague" if window and not B.has("voyria", SURE_P) else (miss or "paralysis")
        return sleep_route(d, other)
    c1, c2 = now_pair(d)                              # no sleep: today's slots keep the lock and bring voyria
    # voyria is re-landed every round as today: it costs nothing once the lock pieces are on, and it catches the window
    if c1 not in CURSE_AFF:
        c1 = "plague" if window else "paralysis"
    if c2 not in CURSE_AFF or c2 == c1:
        c2 = "impatience" if c1 == "paralysis" else "paralysis"
    return ("deadeyes", c1, c2)


def p_sleep_open(d):
    """SLEEP first (it strips insomnia, then sleeps him): a sleeper cures nothing, so the lock pieces go on two a
    round; then tramples and VIVISECT, with voyria beside them."""
    B = d.B
    if B.curseward:
        return ("deadeyes", "breach", "sleep")
    if B.asleep:
        if locked(d, HAS_P) or d.mem.get("tramples", 0) or not B.has("hypersomnia", SURE_P):
            return finisher(d)
        miss = [c for c in ("asthma", "anorexia", "impatience", "paralysis", "manaleech", "sicken")
                if not B.has("slickness" if c == "sicken" else CURSE_AFF[c], SURE_P)]
        if "sicken" in miss and not B.has("manaleech", HAS_P):
            miss.remove("sicken")
        miss = (miss + ["plague", "paralysis"])[:2]
        return ("deadeyes", miss[0], miss[1])
    if B.has("hypersomnia", SURE_P):
        return ("deadeyes", "sleep", "sleep")
    c1, c2 = now_pair(d)
    return ("deadeyes", c1, c2)


def p_adaptive(d, disloyalty=True):
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if B.asleep or d.mem.get("tramples", 0):
        return p_sleep_open(d)
    if locked(d):
        return finisher(d)
    # The sleep switch, learned: with the nightmare's hypersomnia on him, strip and sleep him (two sleeps in one
    # round). If the first sleep ends in under a second (his wake line), sleep does not hold him: never again.
    if d.mem.get("sleep_ok") is None and B.woke_at is not None and B.slept_at is not None:
        d.mem["sleep_ok"] = B.woke_at - B.slept_at >= 1.0
    if d.mem.get("sleep_ok", True) and B.has("hypersomnia", SURE_P) and not B.asleep:
        return ("deadeyes", "sleep", "sleep")
    if d.mem.get("sleep_ok", True) and B.asleep:
        return p_sleep_open(d)
    if asthma_first(d) and d.mem.get("sleep_ok", True):
        return p_sleep_open(d)                        # switch: an asthma-first curer is put to sleep instead
    c1, c2 = adaptive_curses(d)
    rider = None
    if disloyalty and d.V.get("falcon") and B.has("asthma", SURE_P) and not B.has("disloyalty", HAS_P) \
            and (B.has("manaleech", HAS_P) or B.has("slickness", HAS_P)):
        rider = "disfigure"                           # behind asthma; his own falcon turns on him
    if d.P["shield_every"] and not d.shield and not B.has("paralysis", SURE_P) and rider is None \
            and B.has("asthma", SURE_P) and d.t - d.mem.get("shield_t", -99.0) >= 10.0:
        d.mem["shield_t"] = d.t                       # the shield as a tempo tool (a model switch)
        return ("shield",)
    return ("deadeyes", c1, c2, rider) if rider else ("deadeyes", c1, c2)


# ---------------------------------------------------------------------------------------------------------------
# GROUP (the maintainer's rule of 2026-12-17: every PvP offense is built for solo and group; in a group a truelock
# first, damage second). Our allies' blades land a venom affliction on the target at group_rate a second, drawn from
# ALLY_POOL (.claude/databases/venoms.yaml: curare paralysis, kalmia asthma, gecko slickness, slike anorexia, xentio
# clumsiness, vernalius weariness, prefarar sensitivity, euphorbia nausea, aconite stupidity). No venom there gives
# impatience: an Apostate's group job. group_seen: we read their hit lines (1) or not (0: UNVERIFIED that our tracker
# does). A truelocked target dies to the group's damage after group_kill_s (ASSUMPTION).
# ---------------------------------------------------------------------------------------------------------------

ALLY_POOL = ("paralysis", "asthma", "slickness", "anorexia", "clumsiness", "weariness", "sensitivity", "nausea",
             "stupidity")


def p_group_now(d):
    """015_CC_Apostate.lua selectPrimaryCurseGroup / selectSecondaryCurseGroup (:509-576), 'has' at 0.3."""
    B = d.B
    has = B.has
    if B.curseward:
        return ("deadeyes", "breach", "paralysis")
    lock_c = class_lock(d)
    c1 = None
    for c, a in (("impatience", "impatience"), ("asthma", "asthma"), ("manaleech", "manaleech"),
                 ("sicken", "slickness"), ("anorexia", "anorexia")):
        if not has(a):
            c1 = c
            break
    if c1 is None:
        c1 = lock_c if not has(CURSE_AFF.get(lock_c) or lock_c) else "plague"
    if c1 == "anorexia" and (B.get("slickness") < 1.0 or B.get("paralysis") < 1.0):
        return ("deadeyes", c1, "sicken")
    order = (("paralysis", "paralysis"), ("impatience", "impatience"), ("asthma", "asthma"),
             ("manaleech", "manaleech"), ("sicken", "slickness"), ("anorexia", "anorexia"))
    for c, a in order:
        if not has(a) and c != c1:
            return ("deadeyes", c1, c)
    if lock_c != c1 and not has(CURSE_AFF.get(lock_c) or lock_c):
        return ("deadeyes", c1, lock_c)
    return ("deadeyes", c1, "plague" if c1 != "plague" else "paralysis")


def p_group(d):
    """The group round: today's sr order (it already gives only the pieces he lacks, by the belief, which reads the
    allies' venoms when group_seen), plus what the solo model adds: the class lock only when it is an evileye, the
    learned sleep switch and the sleep or voyria finisher. A reorder (impatience, asthma, slickness, anorexia, paralysis
    in the other slot) was tried and lost to today's order in the model (2026-12-17), so the order stays."""
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if B.asleep or d.mem.get("tramples", 0) or locked(d):
        return finisher(d)
    if d.mem.get("sleep_ok") is None and B.woke_at is not None and B.slept_at is not None:
        d.mem["sleep_ok"] = B.woke_at - B.slept_at >= 1.0
    if d.mem.get("sleep_ok", True) and B.has("hypersomnia", SURE_P):
        return ("deadeyes", "sleep", "sleep")
    act = list(p_group_now(d))
    for i in (1, 2):
        if act[i] not in CURSE_AFF:
            act[i] = "plague" if "plague" not in act else "paralysis"
    return tuple(act)


def p_mana(d):
    """The mana kill: asthma, then manaleech held behind it; SAP and CONTEMPLATE ride each round; CATHARSIS under half."""
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    d.mem["n"] = d.mem.get("n", 0) + 1
    rider = "contemplate" if d.mem["n"] % 3 == 0 else "sap"
    if not B.has("asthma", SURE_P):
        return ("deadeyes", "paralysis", "asthma", rider)
    c = first_missing(d, ("manaleech", "impatience", "anorexia", "weariness")) or "paralysis"
    return ("deadeyes", "paralysis" if c != "paralysis" else "asthma", c, rider)


# ---------------------------------------------------------------------------------------------------------------
# PHASE 3 (2026-12-18): the SHIPPED lock mode (015_CC_Apostate.lua after phase 2) ported, so the sim measures what
# ships, and the maintainer's two-route loop on top of it (.claude/classes/apostate.md, "Phase 3"):
#   * the ASTHMA CHECK: DISFIGURE rides the round that curses manaleech while asthma is believed; then a smoke line
#     within his smoke clock means asthma was cured (re-give it at once), no smoke means asthma stuck (slickness next);
#   * the FORK: the LOCK route while asthma sticks; after fork_losses cured asthmas (or fork_stall_s with no hardlock)
#     the MENTAL route (015's mental selectors: impatience, stupidity, dizziness, vertigo, then the lock pieces) for
#     DEMON CORRUPT; his goldenseal eat sends it back to the LOCK route;
#   * ach-13 (fork_para): when the learned order is confident, paralysis takes the first slot when he cures it before
#     curse 1's affliction (it soaks his eat), so the lock piece gets the safe second slot.
# CORRUPT (both forks): when the believed afflictions reach corrupt_affs (the stand-in for 015's assessed-health
# condition: its damage per affliction is in no record).
# ---------------------------------------------------------------------------------------------------------------

def fitness_class(d):
    return any(c["kind"] == "asthma" and not c.get("passive") for c in d.V["cures"])


def fitness_ready(d):
    return d.t - d.B.last.get("fitness", -99.0) >= d.P["lockout_fitness"]


def model_confident(d):
    """The live model's gate (014 O.confident): MIN_VOTES = 6 decisive votes."""
    return sum(d.B.votes.values()) >= 6


def cured_before(d, a, b, learned):
    """015 apostate.curedBefore. Shipped (learned=False): his votes on the pair when two or more, else the SSC order.
    Phase 3 (learned=True): the live model's order only while it is confident, else the package's priorities."""
    if learned:
        if model_confident(d):
            ab, ba = d.B.votes.get((a, b), 0), d.B.votes.get((b, a), 0)
            if ab != ba:
                return ab > ba
        return d.R.prio.get(a, 25) < d.R.prio.get(b, 25)
    return d.B.above(a, b)


def ship_shielded(d, para_in_round, learned):
    B = d.B
    para = cured_before(d, "paralysis", "asthma", learned)
    if para_in_round and para and not B.has("paralysis"):
        return True
    for a in ("paralysis", "impatience", "anorexia", "slickness", "stupidity", "weariness"):
        if B.has(a) and cured_before(d, a, "asthma", learned):
            return True
    return False


def ship_lock_tail(d):
    lock_c = class_lock(d)
    if lock_c in CURSE_AFF and CURSE_AFF[lock_c] and not d.B.has(CURSE_AFF[lock_c]):
        return lock_c
    return "plague"


def ship_primary(d, learned=False, probe=None):
    B = d.B
    p, has = B.get, B.has
    if p("asthma") >= 0.33:
        if probe == "stuck" and has("manaleech") and not has("slickness"):
            return "sicken"                          # the asthma check: no smoke, asthma stuck: slickness next
        if not has("manaleech") and ship_shielded(d, True, learned):
            return "manaleech"
        if not has("impatience"):
            return "impatience"
        if not has("slickness"):
            return "sicken"
        if not has("anorexia"):
            return "anorexia"
        if not has("weariness"):
            return "weariness"
        return ship_lock_tail(d)
    if fitness_class(d) and p("weariness") < 0.33 and fitness_ready(d):
        return "weariness"
    if probe == "cured":
        return "asthma"                              # the asthma check: he smoked, asthma was cured: give it again
    if p("clumsiness") < 0.33:
        return "clumsy"
    if p("weariness") < 0.33:
        return "weariness"
    return "asthma"


# PAIR ACROSS HERBS (015 apostate.pairOk, the rule of affliction_tracking_core/007 ataxia_herbPairOk; the maintainer,
# 2026-12-17): curse 2 is no lock piece of curse 1's herb (one eat takes one of the two at random); another affliction of
# that herb is a buffer and may go; paralysis is never moved. On in the forks named *_pair (d.mem["pair"]).
PAIR_LOCK = set(TRUELOCK)


def curse_aff(d, c):
    if c == "sicken":
        return "slickness" if d.B.has("manaleech") else "manaleech"
    return CURSE_AFF.get(c, c) or c


def pair_ok(d, c1, c):
    """d.mem["pair"]: 1 the first build (one-way: only curse 2 tested), 2 the rule that ships (two-way; weariness a lock
    piece on a FITNESS class, asthma + weariness sanctioned there in either order)."""
    mode = d.mem.get("pair")
    if not mode or not c1:
        return True
    fit = fitness_class(d)
    if fit and ((c1 == "weariness" and c == "asthma") or (mode == 2 and c1 == "asthma" and c == "weariness")):
        return True                                  # weariness shuts FITNESS, asthma's other cure (007 "fitness")
    a1, a2 = curse_aff(d, c1), curse_aff(d, c)
    if not a1 or not a2 or a1 == a2 or a2 == "paralysis":
        return True
    h1, h2 = d.R.herb.get(a1), d.R.herb.get(a2)
    if not h1 or not h2 or h1 != h2:
        return True
    if mode == 2:
        lock = PAIR_LOCK | ({"weariness"} if fit else set())
        return a1 not in lock and a2 not in lock
    return a2 not in PAIR_LOCK


def ship_secondary(d, c1):
    B = d.B
    p, has = B.get, B.has
    if c1 == "anorexia" and p("slickness") < 1.0:
        return "sicken"
    for c, ok in (("paralysis", not has("paralysis")), ("asthma", not has("asthma")),
                  ("manaleech", p("asthma") >= 0.33 and not has("manaleech")),
                  ("impatience", not has("impatience")),
                  ("sicken", has("impatience") and p("asthma") >= 0.33 and not has("slickness")),
                  ("anorexia", (has("slickness") or c1 == "sicken") and not has("anorexia")),
                  ("weariness", not has("weariness"))):
        if ok and c != c1 and pair_ok(d, c1, c):
            return c
    lock_c = ship_lock_tail(d)
    if lock_c != c1 and pair_ok(d, c1, lock_c):
        return lock_c
    return "plague" if c1 != "plague" else "paralysis"


def mental_ready(d):
    return d.B.get("impatience") >= 1.0 and sum(1 for a in ("stupidity", "dizziness", "vertigo") if d.B.has(a)) >= 2


def mental_primary(d, learned=False):
    if mental_ready(d):
        return ship_primary(d, learned)
    for c, a in (("impatience", "impatience"), ("stupid", "stupidity"), ("dizzy", "dizziness"), ("vertigo", "vertigo")):
        if d.B.get(a) < 0.25:
            return c
    return ship_primary(d, learned)


def mental_secondary(d, c1):
    if mental_ready(d):
        return ship_secondary(d, c1)
    if not d.B.has("paralysis") and c1 != "paralysis":
        return "paralysis"
    for c, a in (("impatience", "impatience"), ("stupid", "stupidity"), ("dizzy", "dizziness"), ("vertigo", "vertigo")):
        if d.B.get(a) < 0.25 and c != c1 and pair_ok(d, c1, c):
            return c
    return ship_secondary(d, c1)


def corrupt_due(d):
    """015 needCorrupt: our damage estimate at or above his ASSESSED health (ASSESS rides every round). The model
    gives that reading perfectly: CORRUPT goes when we believe corrupt_affs afflictions AND he truly holds them (so
    it never misses; a miss would lift every curse of ours, record 224)."""
    return len([a for a in d.B.on(SURE_P) if a != "prone" and a not in LIMBS]) >= d.P["corrupt_affs"] \
        and len(d.affs - {"prone"} - set(LIMBS)) >= d.P["corrupt_affs"]


def p_shipped(d):
    """015 lock mode as it ships after phase 2 (sleep finisher OFF): FITNESS weariness first, manaleech only while
    asthma is shielded (votes >= 2 on a pair, else the SSC order), DISFIGURE once per asthma on the asthma round,
    CATHARSIS on a fresh reading, CORRUPT as the execute."""
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if corrupt_due(d):
        return ("corrupt",)
    if B.curseward:
        return ("deadeyes", "breach", ship_secondary(d, "breach"))
    if min(B.get(a) for a in TRUELOCK) >= 0.7:
        lock_c = class_lock(d)
        if lock_c in CURSE_AFF and CURSE_AFF[lock_c] and not B.has(CURSE_AFF[lock_c]):
            return ("deadeyes", lock_c, ship_secondary(d, lock_c))
    c1 = ship_primary(d)
    c2 = ship_secondary(d, c1)
    rider = None
    if "asthma" in (c1, c2):
        if not d.mem.get("dis_sent"):
            rider, d.mem["dis_sent"] = "disfigure", True
    else:
        d.mem["dis_sent"] = False
    return ("deadeyes", c1, c2, rider) if rider else ("deadeyes", c1, c2)


def probe_result(d):
    """The asthma check's last result while fresh (6 s), evaluating a watch whose window has run out."""
    m, B = d.mem, d.B
    w = m.get("probe")
    if w and d.t >= w["end"]:
        cured = B.last.get("smoke", -99.0) > w["at"]
        m["probe"] = None
        m["probe_res"] = ("cured" if cured else "stuck", d.t)
        if cured:
            m["losses"] = m.get("losses", 0) + 1
    r = m.get("probe_res")
    if r and d.t - r[1] <= 6.0:
        return r[0]
    return None


def route(d):
    m, B, P = d.mem, d.B, d.P
    m.setdefault("route", "lock")
    m.setdefault("route_t", d.t)
    if m["route"] == "lock":
        hard = min(B.get(a) for a in ("asthma", "anorexia", "slickness", "impatience")) >= SURE_P
        if hard:
            m["route_t"] = d.t
        if m.get("losses", 0) >= P["fork_losses"] or d.t - m["route_t"] >= P["fork_stall_s"]:
            m.update(route="mental", route_t=d.t, losses=0, switches=m.get("switches", 0) + 1)
    elif B.last_herb.get("goldenseal", -99.0) > m["route_t"] + P["bal_deadeyes"] or d.t - m["route_t"] >= P["mental_max_s"]:
        # his goldenseal eat, or the bound of 015 (apostate.MENTAL_MAX): the review of 2026-12-17 found no timeout here
        m.update(route="lock", route_t=d.t, losses=0, switches=m.get("switches", 0) + 1)
    return m["route"]


def p_fork(d, para=False, probe=True, loop=True):
    B = d.B
    if B.mana is not None and B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if corrupt_due(d):
        return ("corrupt",)
    res = probe_result(d) if probe else None
    r = route(d) if loop else "lock"
    if B.curseward:
        return ("deadeyes", "breach", ship_secondary(d, "breach"))
    if min(B.get(a) for a in TRUELOCK) >= 0.7:
        lock_c = class_lock(d)
        if lock_c in CURSE_AFF and CURSE_AFF[lock_c] and not B.has(CURSE_AFF[lock_c]):
            return ("deadeyes", lock_c, ship_secondary(d, lock_c))
    if r == "mental":
        c1 = mental_primary(d, True)
        c2 = mental_secondary(d, c1)
    else:
        c1 = ship_primary(d, True, res)
        c2 = ship_secondary(d, c1)
    if para and c2 == "paralysis" and model_confident(d) and CURSE_AFF.get(c1) \
            and cured_before(d, "paralysis", CURSE_AFF[c1], True) == (para != "rev"):
        c1, c2 = "paralysis", c1                     # ach-13: he eats paralysis first: the lock piece takes the safe slot
    rider = None
    gives_leech = "manaleech" in (c1, c2) or ("sicken" in (c1, c2) and not B.has("manaleech"))
    if probe and r == "lock" and gives_leech and B.get("asthma") >= 0.33 and not d.mem.get("probe") \
            and not d.mem.get("dis_sent") and not B.has("disloyalty", HAS_P):
        rider = "disfigure"                          # the asthma check: two smokeables, then watch for his smoke
        d.mem["dis_sent"] = True
        d.mem["probe"] = {"at": d.t, "end": d.t + d.R.clocks["smoke"][1] + 0.5}
    if not probe and "asthma" in (c1, c2) and not d.mem.get("dis_sent"):
        rider, d.mem["dis_sent"] = "disfigure", True     # without the check: the shipped DISFIGURE on the asthma round
    elif probe and B.get("asthma") < 0.33 or not probe and "asthma" not in (c1, c2):
        d.mem["dis_sent"] = False
    return ("deadeyes", c1, c2, rider) if rider else ("deadeyes", c1, c2)


# ---------------------------------------------------------------------------------------------------------------
# THE FINISH (2026-12-18): what goes once he is locked. Every fork below plays 015's round of v4.7.745 (p_fork with the
# pair rule) up to the lock. `fin_today` adds what 015 really sends at the lock and the older forks left out: two
# DAEGGER ELIMINATEs, each with its hold. The others put one finisher there; `fin_fast` is the chooser.
# ---------------------------------------------------------------------------------------------------------------

def fin_gate(d, gate):
    """lock: the truelock believed at 0.7 (015's bar). salve: slickness, asthma and paralysis at 0.7: no mending, no smoke
    for the slickness, no RESTORE and no tree; what SHRIVEL needs."""
    need = TRUELOCK if gate == "lock" else ("slickness", "asthma", "paralysis")
    return min(d.B.get(a) for a in need) >= 0.7


def believed_limbs(d):
    return sum(1 for a in LIMBS if d.B.has(a, SURE_P))


def fin_times(d, group):
    """Seconds from this round to the death, per finisher that is allowed now."""
    P, n = d.P, believed_limbs(d)
    out = {}
    casts = -(-(LEGS - n) // P["shrivel_limbs"])
    out["shrivel"] = casts * d.eq(P["eq_shrivel"])
    if not group:
        first = P["trample_limbs"][0]
        out["trample"] = P["trample_s"] * (1 if n + first >= LEGS else 2)
    if P["behead_s"] < 99:
        out["behead"] = P["behead_s"]
    return out


def sure_pair(d):
    """Every truelock piece is believed (0.3) but one or more are in doubt (under 0.7): curse the doubtful pieces again,
    the least certain first, so the tracker can call the lock; v4.7.745's chains go on to voyria there. Paralysis keeps
    the second place (the maintainer, 2026-12-03). None: no such round (015 apostate.surePair)."""
    B = d.B
    if B.curseward or min(B.get(a) for a in TRUELOCK) < HAS_P or min(B.get(a) for a in TRUELOCK) >= 0.7:
        return None
    word = {"asthma": "asthma", "anorexia": "anorexia", "impatience": "impatience", "slickness": "sicken"}
    doubt = sorted((a for a in word if B.get(a) < 0.7 and (a != "slickness" or B.has("manaleech"))), key=B.get)
    if not doubt:
        return ("deadeyes", ship_lock_tail(d), "paralysis") if B.get("paralysis") < 0.7 else None
    c2 = "paralysis" if B.get("paralysis") < 0.7 or len(doubt) < 2 else word[doubt[1]]
    return ("deadeyes", word[doubt[0]], c2)


def p_fin(d, how, gate="lock", base=None, group=False, sure=False, elims=0, block=False):
    d.mem["pair"] = 2
    if d.B.mana is not None and d.B.mana < d.P["catharsis_at"]:
        return ("catharsis",)
    if corrupt_due(d):
        return ("corrupt",)
    if believed_limbs(d) >= LEGS and how not in ("today", "behead", "elim"):
        # 015 reads the limbs from the tracker; a refused VIVISECT clears them ("his hand stops short of it")
        if d.broken < LEGS:
            for a in LIMBS:
                d.B.set(a, 0.0 if a not in d.affs else 1.0)
        return ("vivisect",)
    if sure and sure_pair(d):
        return sure_pair(d)
    if block and fin_gate(d, "lock"):
        lock_c = class_lock(d)
        if lock_c in CURSE_AFF and lock_c != "plague" and not d.B.has(CURSE_AFF[lock_c]):
            return ("deadeyes", lock_c, "paralysis" if lock_c != "paralysis" else "plague")
    if elims and fin_gate(d, "lock") and d.B.get("paralysis") >= 0.99 and d.mem.get("elims", 0) < elims:
        return ("eliminate",)
    if how == "today":
        if fin_gate(d, "lock") and d.B.get("paralysis") >= 0.99 and d.mem.get("elims", 0) < 2:
            return ("eliminate",)
    elif how == "rider":
        act = list(base(d) if base else p_fork(d))
        if fin_gate(d, gate) and act[0] == "deadeyes" and len(act) == 3:
            act.append("shrivel")
        return tuple(act)
    elif fin_gate(d, gate) and not d.B.curseward:
        if how == "fast":
            t = fin_times(d, group)
            return (min(sorted(t), key=lambda k: t[k]),)
        return (how,)
    return base(d) if base else p_fork(d)


def group_base(d):
    """015 sr of v4.7.745: p_group_now with the evileye-only class lock and the pair rule; the sleep finisher is off."""
    act = list(p_group_now(d))
    for i in (1, 2):
        if act[i] not in CURSE_AFF:
            act[i] = "plague" if "plague" not in act else "paralysis"
    return tuple(act)


FORKS = {
    "fin_today": {"policy": lambda d: p_fin(d, "today"), "about": "v4.7.745: fork_pair + the two ELIMINATEs of the lock"},
    "fin_shrivel": {"policy": lambda d: p_fin(d, "shrivel"), "about": "at the truelock SHRIVEL each limb, then VIVISECT"},
    "fin_salve": {"policy": lambda d: p_fin(d, "shrivel", "salve"), "about": "SHRIVEL from slickness + asthma + paralysis"},
    "fin_rider": {"policy": lambda d: p_fin(d, "rider"), "about": "what-if: SHRIVEL behind each locked DEADEYES, off balance"},
    "fin_trample": {"policy": lambda d: p_fin(d, "trample"), "about": "at the truelock TRAMPLE, then VIVISECT (solo)"},
    "fin_behead": {"policy": lambda d: p_fin(d, "behead"), "about": "at the truelock BEHEAD (a sword)"},
    "fin_fast": {"policy": lambda d: p_fin(d, "fast"), "about": "at the truelock the finisher with the shortest time"},
    "fin_sure": {"policy": lambda d: p_fin(d, "fast", sure=True), "about": "fin_fast + the doubtful lock pieces again"},
    "fin_today_sure": {"policy": lambda d: p_fin(d, "today", sure=True), "about": "fin_today + the doubtful pieces again"},
    "fin_block": {"policy": lambda d: p_fin(d, "fast", sure=True, block=True), "about": "fin_sure, the class blocker first: what ships in zz"},
    "fin_elim": {"policy": lambda d: p_fin(d, "fast", sure=True, block=True, elims=2), "about": "fin_block, two ELIMINATEs first"},
    "grp_today": {"policy": lambda d: p_fin(d, "today", base=group_base, group=True), "group": True,
                  "about": "v4.7.745 sr, with its two ELIMINATEs"},
    "grp_shrivel": {"policy": lambda d: p_fin(d, "shrivel", base=group_base, group=True), "group": True,
                    "about": "sr, then SHRIVEL and VIVISECT at the truelock"},
    "grp_block": {"policy": lambda d: p_fin(d, "shrivel", base=group_base, group=True, block=True), "group": True,
                  "about": "grp_shrivel, the class blocker first: what ships in sr"},
    "now": {"policy": p_now, "para_guard": True, "about": "today's 015 lock mode, with its two faults"},
    "now_queued": {"policy": p_now, "para_guard": False, "about": "today's curse order, sent as one queued round"},
    "pharaus": {"policy": p_pharaus, "about": "Pharaus's order and his sleep, trample, vivisect end (Claes log Lc)"},
    "mana": {"policy": p_mana, "about": "manaleech, SAP and CATHARSIS (drain rates ASSUMPTION: UNVERIFIED)"},
    "rules": {"policy": p_rules, "about": "the maintainer's rules taken literally: paralysis every round, the blocker "
              "first, smoke curses only behind a shielded asthma"},
    "sleep_open": {"policy": p_sleep_open, "about": "SLEEP first, the lock on a sleeper, tramples and VIVISECT"},
    "adaptive": {"policy": p_adaptive, "about": "the decision model: today's slots, class blocker, learned order, "
                 "timing, finisher by class, switch to sleep_open on an asthma-first curer"},
    "adaptive_nodis": {"policy": lambda d: p_adaptive(d, disloyalty=False), "about": "adaptive without DISFIGURE"},
    "group_now": {"policy": p_group_now, "group": True, "about": "today's sr round (015 group mode)"},
    "group": {"policy": p_group, "group": True, "about": "the missing truelock piece first, the allies' venoms read"},
    "shipped": {"policy": p_shipped, "about": "015 lock mode as it ships after phase 2 (the base of phase 3)"},
    "fork": {"policy": p_fork, "about": "phase 3: the asthma check and the LOCK/MENTAL loop with CORRUPT"},
    "fork_para": {"policy": lambda d: p_fork(d, para=True), "about": "fork + ach-13: paralysis leaves slot 2 when the "
                  "learned order is confident"},
    "probe_only": {"policy": lambda d: p_fork(d, loop=False), "about": "shipped + the asthma check alone"},
    "loop_only": {"policy": lambda d: p_fork(d, probe=False), "about": "shipped + the LOCK/MENTAL loop alone"},
    "para_only": {"policy": lambda d: p_fork(d, para=True, probe=False, loop=False), "about": "shipped + ach-13 alone"},
    "shipped_pair": {"policy": lambda d: (d.mem.__setitem__("pair", 2), p_shipped(d))[1],
                     "about": "shipped + pair across herbs (015 apostate.pairOk, two-way)"},
    "fork_pair": {"policy": lambda d: (d.mem.__setitem__("pair", 2), p_fork(d))[1],
                  "about": "fork + pair across herbs (015 apostate.pairOk, two-way): what ships"},
    "fork_pair1": {"policy": lambda d: (d.mem.__setitem__("pair", 1), p_fork(d))[1],
                   "about": "fork + the first build's one-way pair rule (commit c4c9736d2), for the record"},
    "para_rev": {"policy": lambda d: p_fork(d, para="rev", probe=False, loop=False), "about": "shipped + ach-13 the other "
                 "way: paralysis first only when he cures curse 1's affliction BEFORE paralysis"},
}


# ---------------------------------------------------------------------------------------------------------------
# Runs and tables
# ---------------------------------------------------------------------------------------------------------------

SEED_SETS = (1, 10001, 20001)
SWEEP_FORKS = ("now_queued", "adaptive", "mana")


def q(vals, p):
    if not vals:
        return None
    s = sorted(vals)
    return s[min(len(s) - 1, int(p * (len(s) - 1) + 0.5))]


def cell(fork, P, R, victim, seeds, base=1):
    kills, locks, how, after = [], [], {}, []
    for i in range(seeds):
        d = Duel(fork, P, R, victim, base + i).run()
        if d.dead:
            kills.append(d.t)
            how[d.dead] = how.get(d.dead, 0) + 1
            if d.lock_t is not None:
                after.append(d.t - d.lock_t)
        if d.lock_t is not None:
            locks.append(d.lock_t)
    return {"n": seeds, "kill": len(kills) / seeds, "lock": len(locks) / seeds, "how": how,
            "ttk50": q(kills, 0.5), "ttk90": q(kills, 0.9), "ttl50": q(locks, 0.5),
            "after50": q(after, 0.5)}


def fmt(v):
    return "-" if v is None else "%.0f" % v


def table(forks, vics, P, R, seeds, out=sys.stdout, seed_sets=SEED_SETS):
    res = {}
    for v in vics:
        for f in forks:
            cells = [cell(FORKS[f], P, R, v, seeds, base) for base in seed_sets]
            res[(f, v["id"])] = cells
    w = 19
    out.write("KILL%% per seed set (%s) | median s of set 1 (OUR seconds, MODEL), %d seeds a set\n" % (
        ", ".join(str(s) for s in seed_sets), seeds))
    out.write("%-13s" % "victim" + "".join(("%-" + str(w) + "s") % f for f in forks) + "\n")
    for v in vics:
        row = []
        for f in forks:
            cs = res[(f, v["id"])]
            row.append("%s|%s" % ("/".join("%.0f" % (100 * c["kill"]) for c in cs), fmt(cs[0]["ttk50"])))
        out.write("%-13s" % v["id"] + "".join(("%-" + str(w) + "s") % r for r in row) + "\n")
    out.write("\nHOW (set 1): kill kinds per fork and victim\n")
    for v in vics:
        out.write("%-13s" % v["id"] + "  ".join("%s %s" % (f, res[(f, v["id"])][0]["how"] or "-") for f in forks) + "\n")
    out.write("\nTRUELOCK%% (set 1), median s to the first truelock, +median s from it to the death (kills after a lock)\n")
    for v in vics:
        out.write("%-13s" % v["id"] + "".join(("%-" + str(w) + "s") % ("%3.0f%% %s +%s" % (
            100 * res[(f, v["id"])][0]["lock"], fmt(res[(f, v["id"])][0]["ttl50"]),
            fmt(res[(f, v["id"])][0]["after50"]))) for f in forks) + "\n")
    out.write("\nMEAN kill%% over the victims, all seed sets\n" + "%-13s" % "" + "".join(("%-" + str(w) + "s") % (
        "%.1f" % (100 * statistics.mean(c["kill"] for v in vics for c in res[(f, v["id"])]))) for f in forks) + "\n")
    return res


def stress(P, R, seconds=120.0, out=sys.stdout):
    """120 s with no landing lines of ours, against every victim, every fork: no zero-time loop, no stall, rounds keep
    going out at their clock, and the curses do not lock onto one pair."""
    bad = []
    for v in victims():
        for name, fork in FORKS.items():
            PP = dict(P, fight_cap=seconds, disrupt_rate=0.0, curseward_rate=0.0, p_fail1=0.0)
            vv = dict(v)
            vv.pop("disrupt_rate", None)
            d = Duel(fork, PP, R, vv, 7, lines_off=True)
            d.run()
            ts = [t for t, _ in d.sends]
            gaps = [b - a for a, b in zip(ts, ts[1:])]
            curses = {c for _, a in d.sends if a[0] == "deadeyes" for c in a[1:3]}
            worst = max(gaps) if gaps else seconds
            # A stall: a gap over 5 s or fewer rounds than one per 4.5 s. A loop: the zero-time guard in run() raises,
            # or an adaptive fork that sends one pair for the whole 120 s. A fixed fork may repeat a pair: WARN.
            stall = not d.dead and (len(ts) < seconds / 4.5 or worst > 5.0)
            pair_lock = not d.dead and len(curses) < 3
            if stall or (pair_lock and name.startswith("adaptive")):
                bad.append((v["id"], name, len(ts), worst, sorted(curses)))
            out.write("%-13s %-18s actions %3d  longest gap %.2f s  curses %d%s%s\n" % (
                v["id"], name, len(ts), worst, len(curses), "  (killed: %s)" % d.dead if d.dead else "",
                "  WARN one pair" if pair_lock else ""))
    out.write("stress: %s\n" % ("PASS" if not bad else "FAIL %s" % bad))
    return bad


# The Arcturus fight (OURS): one DEADEYES every 3.25 s (159 rounds, first to last stare 515.97 s:
# kb/mechanics/balance-and-queueing.md, "Our Apostate's clocks"); median lives on him (the analysis page and
# tools/opponent_model.py LIVES): paralysis 0.70 s, asthma 3.80 s, manaleech 0.08 s.
ARCTURUS = {"round_s": 515.97 / 159, "paralysis": 0.70, "asthma": 3.80, "manaleech": 0.08}


def calibrate(P, R, seeds=200, out=sys.stdout, fork="now"):
    """Today's fork against the Runewarden row with no kill (fight_cap 520 s, voyria and vivisect off): our round
    clock and the lives of three afflictions on him, beside the same numbers from the Arcturus log."""
    v = [x for x in victims() if x["id"] == "Runewarden"][0]
    PP = dict(P, fight_cap=520.0, voyria_kill_s=1e9, nightmare=0)   # no nightmare that fight: no pentagram
    rounds, lives = [], {"paralysis": [], "asthma": [], "manaleech": []}
    for i in range(seeds):
        d = Duel(FORKS[fork], PP, R, v, 1 + i).run()
        n = sum(1 for _, a in d.sends if a[0] == "deadeyes")
        rounds.append(d.t / max(1, n))
        for a in lives:
            lives[a].extend(d.lives.get(a, ()))
    res = {"round_s": statistics.median(rounds)}
    res.update({a: (statistics.median(v) if v else None) for a, v in lives.items()})
    for k, real in ARCTURUS.items():
        out.write("%-10s model %6s  Arcturus %.2f\n" % (k, "%.2f" % res[k] if res[k] is not None else "-", real))
    return res


def parse_value(s):
    try:
        return json.loads(s)
    except ValueError:
        return s


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--seeds", type=int, default=200)
    ap.add_argument("--fork", action="append")
    ap.add_argument("--victim", action="append")
    ap.add_argument("--set", action="append", default=[])
    ap.add_argument("--sweep-all", action="store_true")
    ap.add_argument("--stress", action="store_true")
    ap.add_argument("--calibrate", action="store_true")
    ap.add_argument("--group", type=float, metavar="RATE", help="allies' venom afflictions a second (sets group_rate)")
    ap.add_argument("--order", default="ours", help="the victims' cure order (tools/sim/serpent/serpent_sim.py ORDERS)")
    ap.add_argument("--phi-uniform", action="store_true", help="inside one herb every held affliction alike (CONFLICTS #107)")
    ap.add_argument("--json")
    a = ap.parse_args(argv)
    meta = load_params()
    P = {k: v["value"] for k, v in meta.items()}
    for s in a.set:
        k, v = s.split("=", 1)
        if k not in P:
            ap.error("no parameter %r" % k)
        P[k] = parse_value(v)
    R = Rules()
    R.phi_uniform = a.phi_uniform
    if a.order != "ours":
        sys.path.insert(0, os.path.dirname(HERE))
        import pair_rule
        if a.order not in pair_rule.orders():
            ap.error("no cure order %r (%s)" % (a.order, ", ".join(sorted(pair_rule.orders()))))
        R.prio = dict(R.prio, **pair_rule.orders()[a.order])
    if a.stress:
        return 1 if stress(P, R) else 0
    if a.calibrate:
        calibrate(P, R, a.seeds)
        return 0
    vics = [v for v in victims() if not a.victim or v["id"] in a.victim]
    if a.group:
        P["group_rate"] = a.group
    forks = a.fork or [f for f in FORKS if bool(FORKS[f].get("group")) == bool(a.group) or f in ("now_queued", "adaptive")]
    if a.sweep_all:
        for k, m in meta.items():
            for edge in m.get("range", ()):
                PP = dict(P, **{k: edge})
                kills = {f: [cell(FORKS[f], PP, R, v, a.seeds)["kill"] for v in vics] for f in SWEEP_FORKS}
                print("%-16s %-6s " % (k, edge) + "  ".join(
                    "%s %3.0f%% (RW %3.0f%%)" % (f, 100 * statistics.mean(kills[f]),
                                               100 * kills[f][[v["id"] for v in vics].index("Runewarden")]
                                               if "Runewarden" in [v["id"] for v in vics] else -1)
                    for f in SWEEP_FORKS))
                sys.stdout.flush()
        return 0
    res = table(forks, vics, P, R, a.seeds)
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump({"%s|%s" % k: v for k, v in res.items()}, fh, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
