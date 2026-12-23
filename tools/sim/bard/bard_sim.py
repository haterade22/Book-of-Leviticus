"""bard_sim.py -- the Bard PvP fork simulator: every kill route ("fork") of a Sagas Bard against many victim classes.

    C:/Python314/python.exe -B tools/sim/bard/bard_sim.py                    # every fork x every victim, 200 seeds
    C:/Python314/python.exe -B tools/sim/bard/bard_sim.py --seeds 400 --fork adaptive --victim Monk
    C:/Python314/python.exe -B tools/sim/bard/bard_sim.py --set d_hit=26 --set tempo=vivace
    C:/Python314/python.exe -B tools/sim/bard/bard_sim.py --sweep-all --seeds 60   # each ranged parameter at its edges
    C:/Python314/python.exe -B tools/sim/bard/bard_sim.py --sanity              # the Salisa spar check (action counts)

PHASE 1 of the maintainer's adaptive offense (2026-12-16): analysis and simulation only; no shipped Lua is run or
changed. The forks are Python policies written from the game records; "now1" is a port of bard.dispatchOne before phase 2
(src_new/scripts/levi_ataxia/levi/levi_scripts/bard/001_LeviBard.lua), with today's `;finale` fault (the finale after
a `;` goes raw while balance is spent, so it never lands: .claude/AGENTS.md "chain is NOT one queue entry") and no
RECITE, so it cannot kill. "zz716" is a port of bard.dispatchOne as released in v4.7.716 (RECITE on the truelock,
the post-Sunset fang jab, Sunset whenever both parts are prepped); "zz_fill" adds the fill route and "zz_b1" also the
Sunset's slot (wave B1, 2026-12-17: bard/001 bard.fillMove, bard.sunsetNow; .claude/classes/bard.md "Kill routes (all)"). "zz_b2" adds
every follow-up step that helped (zz flags flick1, even, deafstrip, post, fang=False: bard/001 bard.wantFlick,
bard.evenPrep, bard.deafStripRound, bard.postSunsetMove, the fang jab dropped).

THE MODEL (each number: params.json, with its tag and source; registered in tools/sim/sources.json):
- Our rounds on balance: each blade move costs its BASE balance x bal_factor; a finale alone or a song costs BASE
  equilibrium x eq_factor. The dance position follows the tempo counts (front, side, back); punctuate does not move
  it (Salisa's opener). Paean's finale (reeling) makes every move a back move for 20 s.
- The refrain lands first (REFRAIN 3172): nomos breaks a shield, else rebounding; prosodion strips deafness instead of
  giving sensitivity. Then the blade: blocked by a shield, rebounded by the aura; a front or side hit at the victim's
  parried part (his most damaged one) is parried with p_parry; a back hit never; Wavedance: no parry, no limb damage.
- Limbs: d_hit per hit; a part breaks at 100 with its tonal (head impatience + stupidity, arm slickness, torso
  asthma, leg prone); Sunset/Sunrise break both parts when both are one hit from a break. Restoration (salve, 4 s,
  blocked by slickness) mends a broken part to 0. A broken leg keeps him prone (STAND refused).
- Crescendo: a front or back flick gives it; each non-ash eat and each passive song hit adds a stack; an ash eat
  sets it back to ash_to (1: stannum, log A :596-598). No cap: six stacks were seen (log A :823). FINALE needs five stacks and the performance; it ends the performance.
- ENDBRINGER: needs balance, equilibrium and voice; a channel of saga_t1 / (1 + saga_speed x (stacks - 1)) s; during
  it a hazard per second breaks it (hazard_free, or hazard_para while he is paralysed or prone; x harrying_cut under
  Harrying); a disruption of ours breaks it too. A deaf victim does not die (deaf_blocks_saga).
- The victim: server-side curing from kb/sim/rules.json (eat, smoke, salve/restoration, focus, tree; their blockers,
  clocks, SSC delays, priorities, the herb groups with ssc.phi), his class cures (victims.json), rebounding kept up by
  smoking, a shield raised again after a strip. His offense on us is one rate of lost rounds (disrupt_rate).
Perfect tracking: the policies see the victim's true state. Output: per fork and victim, the share of fights that
reached a truelock (paralysis, asthma, anorexia, slickness, impatience at once) and a kill, with median and p90
times (OUR seconds), and the fork win table.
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

PARTS = ("head", "torso", "left arm", "right arm", "left leg", "right leg")
BROKEN = {"head": "damagedhead", "torso": "mildtrauma", "left arm": "damagedleftarm", "right arm": "damagedrightarm",
          "left leg": "damagedleftleg", "right leg": "damagedrightleg"}
TONAL = {"head": ("impatience", "stupidity"), "torso": ("asthma",), "left arm": ("slickness",),
         "right arm": ("slickness",), "left leg": ("prone",), "right leg": ("prone",)}
# The refrains (each song's record, "When refrained", 2026-12-16; kb/combat/bard-composition.md:38-45).
REFRAIN_AFF = {"paean": "paralysis", "ode": "asthma", "ghazal": "slickness", "elegy": "lethargy",
               "prosodion": "sensitivity", "bhajan": "dizziness", "gusheh": "addiction"}
REFRAIN_ORDER = ("paean", "ode", "ghazal", "elegy", "prosodion", "bhajan", "gusheh")   # 001_LeviBard.lua REFRAIN_AFFS
# What a blade move gives by itself (HIGHSUN 3165, JAB 3150, HEELSNAP 3162; 001_LeviBard.lua bard.BLADE_AFFS).
BLADE_AFFS = {
    ("highsun", "head"): {"front": ("clumsiness", "weariness", "recklessness"),
                          "side": ("addiction", "generosity", "confusion"),
                          "back": ("paralysis", "generosity", "diminished")},
    ("highsun", "arm"): {"front": ("clumsiness", "weariness", "haemophilia"),
                         "side": ("weariness", "clumsiness", "healthleech"),
                         "back": ("paralysis", "healthleech", "sensitivity")},
    ("jab", "torso"): {"front": ("nausea",), "side": ("asthma",), "back": ("anorexia",)},
    ("jab", "arm"): {"front": (), "side": ("clumsiness",), "back": ("weariness",)},
    ("heelsnap", "left leg"): {"front": (), "side": ("healthleech",), "back": ("hamstrung",)},
    ("heelsnap", "right leg"): {"front": (), "side": ("sensitivity",), "back": ("hamstrung",)},
}
TRUELOCK = ("paralysis", "asthma", "anorexia", "slickness", "impatience")   # .claude/classes/lock_types.md
ACTIVE_BLOCK_ALL = "diminished"                                             # HIGHSUN 3165: no active cure


def load_json(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as fh:
        return json.load(fh)


def load_params():
    raw = load_json("params.json")
    return {k: v for k, v in raw.items() if not k.startswith("_")}


def param_values():
    return {k: v["value"] for k, v in load_params().items()}


class Rules:
    """The victim's curing from kb/sim/rules.json (the same reading as tools/sim/magi/magi_sim.py's Rules)."""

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

        def clock(name):
            v = r[name]["value"]
            return (v["p10"], v["median"], v["p90"])
        self.clocks = {ch: clock("clock." + n) for ch, n in (("eat", "eat"), ("smoke", "smoke"), ("salve", "salve_short"),
                                                           ("restoration", "restoration"), ("focus", "focus"),
                                                           ("tree", "tree"))}
        self.delay_gain = r["ssc.delay.gain"]["value"]["median"]
        self.delay_return = r["ssc.delay.return"]["value"]["median"]
        self.phi = r["ssc.phi"]["value"]


# ---------------------------------------------------------------------------------------------------------------
# One fight
# ---------------------------------------------------------------------------------------------------------------

class Duel:
    def __init__(self, fork, P, R, victim, seed):
        self.fork, self.P, self.R, self.V = fork, P, R, victim
        self.rnd = random.Random(seed)
        self.t = 0.0
        self.q, self.seq = [], 0
        self.affs, self.pending = set(), set()
        self.dmg = {p: 0.0 for p in PARTS}
        self.mangled = set()
        self.cres = 0
        self.shield = self.rnd.random() < victim.get("shield_start", P["shield_start"])
        self.rebounding = True
        self.reb_smoking = False
        self.deaf = self.rnd.random() < victim.get("p_deaf", P["p_deaf"])
        self.p_parry = victim.get("p_parry", P["p_parry"])
        self.vprio = victim.get("prio", {})        # this victim's own cure order (--vprio), over kb/sim/rules.json
        self.song = fork.get("song")
        self.dance = fork.get("dance")
        self.tempo = P["tempo_" + fork.get("tempo", "moderato")]
        self.step = 0
        self.reeling_until = -1.0
        self.focus_off_until = -1.0
        self.busy = {ch: 0.0 for ch in ("eat", "smoke", "salve", "focus", "tree", "stand")}
        self.cure_ready = {}
        self.voice_at = 0.0
        self.channel = None          # (start, end, token)
        self.dead = None
        self.lock_t = None
        self.sunset_t = None
        self.actions = 0
        self.actions_at_sunset = None
        self.actions_at_saga = None
        self.saga_tries = 0
        self.sagas = []              # (start, stacks, seconds, outcome): kill, victim, disrupt, deaf
        self.log = []
        self.mem = {}                # the policy's own memory

    # -- events --------------------------------------------------------------------------------------------------
    def at(self, when, kind, *args):
        self.seq += 1
        heapq.heappush(self.q, (when, self.seq, kind, args))

    def draw(self, ch):
        lo, med, hi = self.R.clocks[ch]
        return self.rnd.uniform(lo, hi)

    def run(self):
        P = self.P
        self.at(0.0, "us")
        if self.song:
            self.at(P["song_period"] * self.rnd.random(), "song")
        for i, c in enumerate(self.V["cures"]):
            if c.get("passive"):
                self.at(self.rnd.uniform(0, P[c["period"]]), "passive", i)
        if P["disrupt_rate"] > 0:
            self.at(self.rnd.expovariate(P["disrupt_rate"]), "disrupt")
        while self.q and not self.dead:
            when, _, kind, args = heapq.heappop(self.q)
            if when > P["fight_cap"]:
                break
            self.t = when
            getattr(self, "ev_" + kind)(*args)
            if self.lock_t is None and all(a in self.affs for a in TRUELOCK):
                self.lock_t = self.t
        return self

    # -- the victim's state ----------------------------------------------------------------------------------------
    def has(self, a):
        return a in self.affs

    def give(self, a):
        self.affs.add(a)
        self.try_cures(False)

    def take(self, a):
        self.affs.discard(a)
        self.pending.discard(a)

    def broken(self, part):
        return BROKEN[part] in self.affs

    def prepped(self, part):
        return not self.broken(part) and self.dmg[part] + self.P["d_hit"] >= 100

    def able(self):
        """He can act (leave, tumble, strike us): not paralysed, not prone."""
        return not (self.has("paralysis") or self.has("prone"))

    def position(self):
        if self.t < self.reeling_until:
            return "back"
        return self.slot()[0]

    def slot(self):
        """(position, index inside it, its count): Salisa's Sunset came at the LAST side slot."""
        f, s, b = self.tempo
        i = self.step % (f + s + b)
        if i < f:
            return "front", i, f
        if i < f + s:
            return "side", i - f, s
        return "back", i - f - s, b

    # -- the victim's curing ---------------------------------------------------------------------------------------
    def prio(self, a):
        return self.vprio.get(a, self.R.prio.get(a, 25))

    def curable(self, a, ch):
        chans = self.R.cures.get(a, ())
        if ch == "salve":
            return "salve" in chans or "restoration" in chans
        return ch in chans

    def blocked(self, ch):
        if self.R.blocked_by.get(ch, set()) & self.affs:
            return True
        return ch == "focus" and self.t < self.focus_off_until

    def pre_restore(self):
        """The victim's restoration BEFORE a Sunset (--vset prerestore='["head"]', our defence/001_Pre_Apply.lua Bard
        row): with the head and an adjacent arm one hit from a break, none broken, the salve free and no slickness, a
        restoration goes on; it resolves after the restoration clock and mends the part if it is broken by then, else it
        is spent for nothing (defence/001: "dissolves into your skin with no effect")."""
        parts = self.V.get("prerestore")
        if not parts or self.busy["salve"] > self.t or self.blocked("salve"):
            return False
        if not (self.prepped("head") and (self.prepped("left arm") or self.prepped("right arm"))):
            return False
        if self.t - self.mem.get("prerest_t", -99) < self.V.get("prerestore_every", 8.0):
            return False
        self.mem["prerest_t"] = self.t
        self.busy["salve"] = self.t + self.R.delay_gain + self.draw("restoration")
        self.at(self.busy["salve"], "prerest", tuple(parts))
        self.at(self.busy["salve"], "chan", "salve")
        return True

    def ev_prerest(self, parts):
        n = self.mem.setdefault("prerest", [0, 0])
        n[0] += 1
        for part in parts:
            if self.broken(part):
                self.dmg[part] = 0.0
                self.take(BROKEN[part])
                n[1] += 1
                return

    def try_cures(self, returning):
        if self.dead:
            return
        self.pre_restore()
        affs = self.affs - self.pending
        for ch in ("eat", "smoke", "salve", "focus", "tree"):
            if self.busy[ch] > self.t or self.blocked(ch):
                continue
            if ch == "tree":
                cands = [a for a in affs if a not in self.R.norandom and a in self.R.cures]
                pick = self.rnd.choice(sorted(cands)) if cands else None
            else:
                cands = [a for a in affs if self.curable(a, ch)]
                pick = min(cands, key=lambda a: (self.prio(a), a)) if cands else None
            if pick is None:
                if ch == "smoke" and not self.rebounding and not self.reb_smoking:
                    self.reb_smoking = True
                    self.start(ch, "rebounding", returning)
                continue
            affs.discard(pick)
            self.start(ch, pick, returning)
        if (self.has("prone") and self.busy["stand"] <= self.t and not self.has("paralysis")
                and not any(self.broken(p) for p in ("left leg", "right leg"))):
            self.busy["stand"] = self.t + self.P["stand_s"]
            self.at(self.busy["stand"], "stand")
        self.class_cures()

    def start(self, ch, a, returning):
        delay = self.R.delay_return if returning else self.R.delay_gain
        if ch == "salve" and "restoration" in self.R.cures.get(a, ()):
            self.busy[ch] = self.t + delay + self.draw("restoration")
            self.at(self.busy[ch], "cure", ch, a)        # a restoration cures at its end
        else:
            self.busy[ch] = self.t + delay + self.draw(ch)
            self.at(self.t + delay, "cure", ch, a)
        if a != "rebounding":
            self.pending.add(a)
        self.at(self.busy[ch], "chan", ch)

    def ev_chan(self, ch):
        self.try_cures(True)

    def ev_cure(self, ch, a):
        self.pending.discard(a)
        if a == "rebounding":
            self.at(self.t + self.P["rebound_up"], "rebup")
            return
        if a not in self.affs:
            return
        if ch == "eat":
            herb = self.R.herb.get(a)
            group = sorted(x for x in self.affs if self.R.herb.get(x) == herb)
            if len(group) > 1 and self.rnd.random() >= self.R.phi:
                a = self.rnd.choice([x for x in group if x != a])
            if herb != "ash" and self.cres > 0:
                self.cres += 1               # FLICK 3211: every non-ash herb builds it
            if a == "crescendo":
                self.cres = min(self.cres, self.P["ash_to"])
                if self.cres == 0:
                    self.take("crescendo")
                return
        if a in BROKEN.values():
            part = [p for p, b in BROKEN.items() if b == a][0]
            if part in self.mangled:
                self.mangled.discard(part)   # a mangled part needs a second restoration (ASSUMPTION)
                return
            self.dmg[part] = 0.0
        self.take(a)

    def ev_rebup(self):
        self.reb_smoking = False
        if not self.dead:
            self.rebounding = True

    def ev_stand(self):
        if not self.has("paralysis") and not any(self.broken(p) for p in ("left leg", "right leg")):
            self.take("prone")
        self.try_cures(False)

    def ev_shieldup(self):
        if self.dead or self.shield:
            return
        if self.has("paralysis") or self.has("prone"):
            self.at(self.t + 1.0, "shieldup")      # defence.shield.while_paralysed false; TOUCH SHIELD needs the stand
            return
        self.shield = True

    def strip_shield(self):
        self.shield = False
        if self.rnd.random() >= self.V.get("p_reraise", self.P["p_reraise"]):
            return
        lo, med, hi = self.P["shield_reraise"]
        self.at(self.t + self.rnd.uniform(lo, hi), "shieldup")

    def class_cures(self):
        for i, c in enumerate(self.V["cures"]):
            if c.get("passive") or self.cure_ready.get(i, 0.0) > self.t or self.has(ACTIVE_BLOCK_ALL):
                continue
            if set(c.get("blocked_by", ())) & self.affs:
                continue
            if self.class_take(c):
                self.cure_ready[i] = self.t + self.P[c["lockout"]]
                used = self.mem.setdefault("class_used", {})   # what the live model sees: habit unused:<Name> = 0
                used[c["name"]] = used.get(c["name"], 0) + 1

    def class_take(self, c):
        pool = [a for a in self.affs if a not in self.R.norandom and a in self.R.cures and a != "crescendo"]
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
        pool = [a for a in self.affs if a not in self.R.norandom and a in self.R.cures and a != "crescendo"]
        if pool:
            self.take(self.rnd.choice(sorted(pool)))
        self.at(self.t + self.P[c["period"]], "passive", i)

    # -- our side --------------------------------------------------------------------------------------------------
    def ev_song(self):
        if self.song and not self.dead:
            if self.cres > 0:
                self.cres += 1               # CRESCENDO 3188
            if self.song == "bhajan":
                self.give("fear")
            self.at(self.t + self.P["song_period"], "song")

    def ev_disrupt(self):
        self.mem["disrupted_until"] = self.t + self.P["disrupt_s"]
        if self.channel and self.P["disrupt_breaks_channel"]:
            self.break_channel("disrupt")
        self.at(self.t + self.rnd.expovariate(self.P["disrupt_rate"]), "disrupt")

    def ev_us(self):
        if self.dead or self.channel:
            return
        until = self.mem.get("disrupted_until", -1)
        if self.t < until:
            self.at(until, "us")
            return
        act = self.fork["policy"](self)
        self.actions += 1
        cost = self.do(act)
        if not self.channel:
            self.at(self.t + cost + self.P["round_gap"], "us")

    def do(self, act):
        P = self.P
        kind = act[0]
        if kind == "compose":
            self.song = act[1]
            return P["cost_compose"] * P["eq_factor"]
        if kind == "finale":
            self.finale()
            return P["cost_finale"] * P["eq_factor"]
        if kind == "recite":
            self.recite()
            return 0.0
        if kind == "fang":                              # the post-Sunset fang jab with slike (fork zz716, MODEL)
            if not (self.shield or self.rebounding):
                self.give("anorexia")
            return P["cost_jab"] * P["bal_factor"]
        _, move, limb, refrain = act
        pos = self.position()
        self.log.append((round(self.t, 2), pos, move, limb, refrain))
        if refrain == "finale":                       # REFRAIN 3172: the refrain hits first
            if P["finale_inline"]:
                self.finale()
        elif refrain == "nomos":
            if self.shield:
                self.strip_shield()
            elif self.rebounding:
                self.rebounding = False
                self.try_cures(False)
        elif refrain == "prosodion" and self.deaf:
            self.deaf = False
        elif refrain and not self.shield:
            self.give(REFRAIN_AFF[refrain])
        extra = P["finale_inline_eq"] * P["eq_factor"] if refrain == "finale" else 0.0
        cost = P["cost_" + move] * P["bal_factor"] + extra
        if move == "punctuate":                       # PUNCTUATE 3158: the aura, then the shield; no step
            self.rebounding = False
            if self.shield:
                self.strip_shield()
            self.try_cures(False)
            return cost
        self.step += 1
        if self.shield or self.rebounding:
            return cost                               # blocked by the shield or rebounded by the aura
        self.blade(move, limb, pos)
        return cost

    def parried(self, part, pos):
        """A front or side hit at his parried part (the most damaged unbroken one) is parried with p_parry; a back hit
        never (FOOTWORK 3164); Wavedance is never parried (WAVEDANCE 3242)."""
        if self.dance == "wavedance" or pos == "back":
            return False
        guard = max(PARTS, key=lambda p: (self.dmg[p] if not self.broken(p) else -1, p == "head"))
        return part == guard and self.rnd.random() < self.p_parry

    def hit(self, part, pos):
        """True when the hit lands on the part (not parried)."""
        if self.parried(part, pos):
            return False
        if self.dance != "wavedance" and not self.broken(part):    # WAVEDANCE 3242: no limb damage
            self.dmg[part] += self.P["d_hit"]
            if self.dmg[part] >= 100:
                self.break_part(part)
        if self.has("mildtrauma") and (part == "torso" or self.P["torso_tonal_any_hit"]):
            self.give("asthma")                       # TONAL 3167: the torso tonal on a mild-trauma victim
        return True

    def break_part(self, part):
        self.dmg[part] = 100.0
        self.affs.add(BROKEN[part])
        for a in TONAL[part]:
            self.give(a)

    def blade(self, move, limb, pos):
        if move == "flick":
            if pos in ("front", "back"):
                if self.cres == 0:
                    self.cres = self.P["cres_flick"]
                self.affs.add("crescendo")
            if pos in ("side", "back"):
                self.give("earworm")
            self.try_cures(False)
            return
        if move in ("sunset", "sunrise"):
            a, b = ("head", limb + " arm") if move == "sunset" else ("torso", limb + " leg")
            if self.parried(b, pos):
                return
            if self.prepped(a) and self.prepped(b) and self.dance != "wavedance":
                self.break_part(a)
                self.break_part(b)
                if move == "sunset" and self.sunset_t is None:
                    self.sunset_t, self.actions_at_sunset = self.t, self.actions
            else:
                self.hit(b, pos)                      # not prepped: one hit on the limb (ASSUMPTION)
            return
        key = (move, "arm") if (move in ("highsun", "jab") and limb.endswith("arm")) else (move, limb)
        if self.hit(limb, pos):
            for a in BLADE_AFFS.get(key, {}).get(pos, ()):
                if a not in self.affs:
                    self.give(a)
                    break

    def finale(self):
        if self.cres < self.P["finale_stacks"] or not self.song:
            return False
        s = self.song
        if s == "paean":
            self.reeling_until = self.t + self.P["reeling_s"]
        elif s == "bhajan":
            self.give("stupidity")
            self.give("epilepsy")
            if self.has("damagedhead"):
                self.focus_off_until = self.t + self.P["focus_knock_s"]
        elif s in ("nomos", "gusheh"):
            for part in (("left leg", "right leg") if s == "nomos" else ("left arm", "right arm")):
                if self.broken(part) and part not in self.mangled:
                    self.mangled.add(part)
                    break
        self.song = None                              # FINALE 3189: ends the performance
        if not self.P["finale_keeps_cres"]:
            self.cres = 0
            self.take("crescendo")
        self.mem["finales"] = self.mem.get("finales", 0) + 1
        return True

    def saga_time(self, stacks):
        return max(self.P["saga_floor"], self.P["saga_t1"] / (1.0 + self.P["saga_speed"] * max(0, stacks - 1)))

    def recite(self):
        self.saga_tries += 1
        if self.actions_at_saga is None:
            self.actions_at_saga = self.actions
        dur = self.saga_time(self.cres)
        self.voice_at = self.t + self.P["saga_voice"]
        tok = self.seq + 1
        self.channel = (self.t, self.t + dur, tok)
        self.sagas.append([round(self.t, 2), self.cres, round(dur, 2), None])
        self.at(self.t + dur, "saga", tok)
        self.at(self.t + 0.25, "hazard", tok)

    def ev_hazard(self, tok):
        if not self.channel or self.channel[2] != tok:
            return
        h = self.P["hazard_free"] if self.able() else self.P["hazard_para"]
        if self.dance == "harrying":
            h *= self.P["harrying_cut"]
        if self.rnd.random() < 1 - (1 - h) ** 0.25:
            self.break_channel("victim")
            return
        self.at(self.t + 0.25, "hazard", tok)

    def break_channel(self, why):
        self.channel = None
        self.sagas[-1][3] = why
        self.mem["breaks"] = self.mem.get("breaks", 0) + 1
        self.at(self.t + 0.1, "us")

    def ev_saga(self, tok):
        if not self.channel or self.channel[2] != tok:
            return
        self.channel = None
        if self.deaf and self.P["deaf_blocks_saga"]:
            self.sagas[-1][3] = "deaf"
            self.at(self.t, "us")
            return
        self.sagas[-1][3] = "kill"
        self.dead = "endbringer"


# ---------------------------------------------------------------------------------------------------------------
# The forks (policies). Each returns ("blade", move, limb, refrain) | ("finale",) | ("compose", song) | ("recite",)
# ---------------------------------------------------------------------------------------------------------------

def blade_aff(d, move, limb):
    key = (move, "arm") if (move in ("highsun", "jab") and limb and limb.endswith("arm")) else (move, limb)
    for a in BLADE_AFFS.get(key, {}).get(d.position(), ()):
        if a not in d.affs:
            return a
    return None


def refrain_for(d, move, limb, order=REFRAIN_ORDER):
    """001_LeviBard.lua bard.refrainFor: nomos against rebounding alone; else the first refrain whose affliction he
    lacks, never the move's own affliction."""
    if d.rebounding and not d.shield:
        return "nomos"
    own = blade_aff(d, move, limb)
    for s in order:
        a = REFRAIN_AFF[s]
        if a != own and a not in d.affs:
            return s
    return "ode" if own == "paralysis" else "paean"


def go(d, move, limb=None):
    return ("blade", move, limb, refrain_for(d, move, limb, d.mem.get("order", REFRAIN_ORDER)))


def now_one(d):
    """bard.dispatchOne before the phase 2 build (001_LeviBard.lua at 306a45fd): no RECITE ENDBRINGER, and the `;finale` never lands."""
    if d.shield:
        return ("blade", "punctuate", None, "nomos")
    if d.cres >= d.P["finale_stacks"] and d.song:
        return go(d, "flick")                            # 'blade flick <t>;finale <t>': the finale goes raw, refused
    ph, pt = d.prepped("head"), d.prepped("torso")
    pla, pra = d.prepped("left arm"), d.prepped("right arm")
    pll, prl = d.prepped("left leg"), d.prepped("right leg")
    if ph and pla:
        return go(d, "sunset", "left")
    if ph and pra:
        return go(d, "sunset", "right")
    if pt and pll:
        return go(d, "sunrise", "left")
    if pt and prl:
        return go(d, "sunrise", "right")
    if d.cres == 0:
        return go(d, "flick")
    if ph and not pla and not d.broken("left arm"):
        return go(d, "highsun", "left arm")
    if ph and not pra and not d.broken("right arm"):
        return go(d, "highsun", "right arm")
    for part, move in (("head", "highsun"), ("left arm", "highsun"), ("right arm", "highsun"), ("torso", "jab"),
                       ("left leg", "heelsnap"), ("right leg", "heelsnap")):
        if not d.prepped(part) and not d.broken(part):
            return go(d, move, part)
    return go(d, "jab", "torso")


def sunset_slot(d):
    pos, i, n = d.slot()
    return pos == "side" and i == n - 1


def saga_ready(d, gate):
    if d.voice_at > d.t or d.shield:
        return False
    held = {a for a in TRUELOCK if a in d.affs}
    if gate == "salisa":
        return {"paralysis", "slickness", "impatience"} <= held
    if gate == "truelock":
        return set(TRUELOCK) <= held
    if gate == "para_anorexia":
        return {"paralysis", "anorexia"} <= held and ("slickness" in held or "impatience" in held)
    raise ValueError(gate)


def pre_saga(d, gate):
    """Prosodion strips deafness right before the saga (Salisa, both logs), when the gate holds."""
    if not saga_ready(d, gate):
        return None
    if d.deaf and d.P["deaf_blocks_saga"]:
        return None if d.rebounding else ("blade", "jab", "torso", "prosodion")
    return ("recite",)


# bard/001 bard.FLICK_GAP_SECS (tools/test_bard_sim.py reads both, so they cannot drift).
FLICK_GAP = 6.0
# bard/001 bard.DEAF_STRIP_SECS: the strip's bound (here the strip always lands unless the aura is up, so it never binds).
DEAF_STRIP_SECS = 6.0
# bard/001 bard.SUNSET_WAIT_SECS is params.json sunset_wait.


def want_flick(d):
    """A flick from the front or back when he holds no crescendo, at most one per FLICK_GAP s (ash can undo it)."""
    if d.cres == 0 and d.position() in ("front", "back") and d.t - d.mem.get("flick_t", -99) > FLICK_GAP:
        d.mem["flick_t"] = d.t
        return True
    return False


def prep_sunset(d, side="left"):
    """Head and the adjacent arm to one hit short, Sunset at the last side slot, back slots on the torso (anorexia)."""
    arm = side + " arm"
    other = "right arm" if side == "left" else "left arm"
    pos = d.position()
    if d.broken("head") or d.broken(arm):
        if pos == "back" and not d.has("anorexia"):
            return go(d, "jab", "torso")
        if pos == "back" and not d.has("paralysis") and not d.broken("head"):
            return go(d, "highsun", "head")
        if want_flick(d):
            return go(d, "flick")
        if pos == "side" and not d.has("asthma"):
            return go(d, "jab", "torso")
        if not d.broken("head"):
            return go(d, "highsun", "head")
        if not d.broken(arm):
            return go(d, "highsun", arm)
        if not d.broken(other):
            return go(d, "highsun", other)
        return go(d, "jab", "torso")
    ph, pa = d.prepped("head"), d.prepped(arm)
    if ph and pa:
        if sunset_slot(d) or pos == "back" or d.mem.get("waited", 0) >= 3:
            d.mem["waited"] = 0
            return go(d, "sunset", side)
        d.mem["waited"] = d.mem.get("waited", 0) + 1
        if want_flick(d):
            return go(d, "flick")
        return go(d, "jab", "torso") if pos == "side" else go(d, "highsun", other)
    if not pa and (ph or d.dmg[arm] <= d.dmg["head"]):
        return go(d, "highsun", arm)
    return go(d, "highsun", "head")


def prep_sunrise(d):
    """Torso and the left leg to one hit short, Sunrise (asthma + prone, the broken leg keeps him down), then Sunset."""
    if d.mem.get("sunrise_done") or (d.broken("torso") and d.broken("left leg")):
        return prep_sunset(d)
    pt, pl = d.prepped("torso"), d.prepped("left leg")
    if pt and pl:
        d.mem["sunrise_done"] = True
        return go(d, "sunrise", "left")
    if not pl and (pt or d.dmg["left leg"] <= d.dmg["torso"]):
        return go(d, "heelsnap", "left leg")
    return go(d, "jab", "torso")


def affs_only(d):
    """Wavedance: no limb damage, so no break and no tonal. The positions give paralysis (back head), anorexia (back
    torso), asthma (side torso); the refrains do the rest."""
    pos = d.position()
    if want_flick(d):
        return go(d, "flick")
    if pos == "back":
        return go(d, "jab", "torso") if not d.has("anorexia") else go(d, "highsun", "head")
    if pos == "side":
        return go(d, "jab", "torso") if not d.has("asthma") else go(d, "highsun", "head")
    return go(d, "highsun", "left arm")


def finale_wanted(d, song):
    if not (d.song == song and d.cres >= d.P["finale_stacks"] and not d.rebounding):
        return False
    return {"bhajan": d.broken("head"), "paean": not d.broken("head"),
            "nomos": d.broken("left leg") or d.broken("right leg")}.get(song, True)


def with_finale(d, move_fn):
    """FINALE alone, its own round on equilibrium (live AB FINALE, 2026-12-16), unless finale_inline: then FINALE in
    the refrain slot of the move move_fn picks (classleads 176; not shown by the live AB)."""
    if d.P["finale_inline"]:
        act = move_fn(d)
        return ("blade", act[1], act[2], "finale")
    return ("finale",)


def make_fork(name, gate, song=None, dance=None, finale_song=None, tempo="moderato", route="sunset"):
    routes = {"sunset": prep_sunset, "sunrise": prep_sunrise, "affs": affs_only}

    def policy(d):
        if d.shield:
            return ("blade", "punctuate", None, "nomos")
        nxt = pre_saga(d, gate)
        if nxt:
            return nxt
        if finale_song and finale_wanted(d, finale_song):
            return with_finale(d, routes[route])
        if finale_song and want_flick(d):
            return go(d, "flick")
        return routes[route](d)
    return {"name": name, "policy": policy, "song": song, "dance": dance, "tempo": tempo, "gate": gate}


# The class cure each victim needs shut, and the move that gives its blocker (class-cures.md 'Lock affliction by
# class'; HIGHSUN 3165). Stupidity (Alchemist) comes with the head break.
BLOCKER = {"Monk": "weariness", "Runewarden": "weariness", "Blademaster": "weariness", "Serpent": "weariness",
           "Magi": "haemophilia", "Depthswalker": "recklessness", "Psion": "confusion"}
BLOCKER_MOVE = {"weariness": (("highsun", "left arm"), ("jab", "left arm")),
                "haemophilia": (("highsun", "left arm"),),
                "recklessness": (("highsun", "head"),), "confusion": (("highsun", "head"),)}


ADAPTIVE_BLOCKERS = False


def adaptive(d):
    """The decision model (.claude/classes/bard.md, 'Adaptive offense: the decision model'). One rung per round,
    first match wins."""
    cls = d.V["id"]
    if d.shield:                                                   # R1 strip
        return ("blade", "punctuate", None, "nomos")
    nxt = pre_saga(d, "truelock")                                  # R2 kill: both SLITHs began in a truelock
    if nxt:
        return nxt
    # R3 the bhajan finale only where it is the missing piece: paralysis and slickness held, impatience cured, the
    # head broken (the focus knock stands in for impatience). In the model a finale in the refrain slot costs that
    # round's refrain, and an always-on finale lost (bard.md, 'What the simulation says').
    if (finale_wanted(d, "bhajan") and d.has("paralysis") and d.has("slickness") and not d.has("impatience")):
        return with_finale(d, prep_sunset)
    if d.step == 0 and want_flick(d):                              # R4 one opening flick: crescendo builds on eats
        return go(d, "flick")
    if ADAPTIVE_BLOCKERS and d.sunset_t is not None:               # R5 (off: it lost in the model) shut the class cure
        blk = BLOCKER.get(cls)
        if blk and blk not in d.affs:
            for move in BLOCKER_MOVE[blk]:
                if blade_aff(d, *move) == blk and not d.broken(move[1]):
                    return go(d, *move)
    return prep_sunset(d)                                          # R6 the Sunset preps


# The fill moves of bard/001 SECTION 8c (bard.FILL_MOVES): with impatience held, the move that gives a missing truelock
# piece from our position. A HIGHSUN at a broken part is not used.
FILL_MOVES = (("anorexia", "jab", "torso"), ("paralysis", "highsun", "head"), ("paralysis", "highsun", "left arm"),
              ("paralysis", "highsun", "right arm"), ("asthma", "jab", "torso"))


def fill_move(d, rows=None):
    """bard.fillMove (bard/001, wave B1 2026-12-17)."""
    if "impatience" not in d.affs:
        return None
    for aff, move, limb in rows or FILL_MOVES:
        if aff not in d.affs and blade_aff(d, move, limb) == aff and not (move == "highsun" and d.broken(limb)):
            return (move, limb)
    return None


def model_order(d):
    """bard.refrainOrder (bard/001, 2026-12-18): with a CONFIDENT opponent model the truelock refrains whose affliction
    he cures LATER go first (the one he cures first is given last, when the others already stand). The simulated victim
    cures by his priority table, so a confident model here IS that table: an upper bound (ORACLE). Ties keep the table's
    order; the refrains that give no truelock piece stay behind, in their order."""
    lock = [s for s in REFRAIN_ORDER if REFRAIN_AFF[s] in TRUELOCK]
    rest = [s for s in REFRAIN_ORDER if REFRAIN_AFF[s] not in TRUELOCK]
    lock.sort(key=lambda s: -d.prio(REFRAIN_AFF[s]))
    return tuple(lock + rest)


# bard/001 bard.STALL_SECS (tools/test_bard_sim.py reads both): the kill stalls when, after our first Sunset (or our
# last recital), no truelock came in this many seconds. MODEL CHOICE, swept 8-30 s (bard.md "Kill routes (all)").
STALL_SECS = 15.0
# bard/001 bard.BLOCK_MOVES: the moves that can give a class cure's blocker (HIGHSUN 3165, JAB 3150; bard.BLADE_AFFS).
BLOCK_MOVES = {"weariness": (("highsun", "left arm"), ("highsun", "right arm"), ("jab", "left arm"), ("jab", "right arm")),
               "haemophilia": (("highsun", "left arm"), ("highsun", "right arm")),
               "confusion": (("highsun", "head"),), "recklessness": (("highsun", "head"),)}


def stalled(d):
    """bard.stallState (bard/001): impatience held, and no truelock for STALL_SECS since the latest of: the first round that
    saw this impatience (here the first Sunset), the last round that saw the truelock stand (mem lock_t, stamped in zz),
    and our last recital (review 2026-12-17: the clock had no lock stamp and ignored a cured impatience)."""
    if d.sunset_t is None or "impatience" not in d.affs:
        return False
    since = max(d.sunset_t, d.mem.get("recite_t", -1.0), d.mem.get("lock_t", -1.0))
    return d.t - since >= STALL_SECS and not all(a in d.affs for a in TRUELOCK)


def stall_block(d):
    """bard.stallBlock: the kill stalls and he was SEEN using a class cure (the live model's habit unused:<Name> = 0):
    the move that gives that cure's missing blocker from our position, on a part that is neither broken nor prepped
    (a hit there would break it outside a Sunset)."""
    if not stalled(d):
        return None
    used = d.mem.get("class_used", {})
    for c in d.V["cures"]:
        if c.get("passive") or not used.get(c["name"]):
            continue
        for blk in c.get("blocked_by", ()):
            if blk in d.affs:
                break                                   # the cure is shut already (blockMode any)
            for move, limb in BLOCK_MOVES.get(blk, ()):
                if not d.broken(limb) and not d.prepped(limb) and blade_aff(d, move, limb) == blk:
                    return go(d, move, limb)
    return None


def zz(d, fill=False, slot=False, flick1=False, even=False, deafstrip=False, post=False, fang=True, legs=True,
       byorder=False, stall=False):
    """bard.dispatchOne as released in v4.7.716 (fill=False) and with the wave B1 routes (fill=True: the fill route;
    slot=True: the Sunset waits for the last side slot or a back slot, at most SUNSET_WAIT s from the first round both
    parts were prepped, bard.sunsetNow; while it waits, the side jabs the torso, else highsun the other arm): R2 RECITE
    ENDBRINGER on the truelock (no prosodion strip: not built), the finale never with paean (the login song), a shield
    punctuated, the post-Sunset fang jab (`envenom fang with slike;jab`: MODEL, it gives anorexia unless shielded or
    rebounding, at JAB's cost, once in the 2.5 s after the first Sunset), then [fill] and the chain of now_one.
    The wave B1 follow-up steps, each its own flag (bard/001; .claude/classes/bard.md "Kill routes (all)"): flick1 = a flick
    only at crescendo 0, from the front or back, at most one per FLICK_GAP s (want_flick; bard.wantFlick); even = the head and the
    left arm prepped evenly (prep_sunset's rule); deafstrip = on a truelock, a deaf target gets the prosodion refrain on a
    torso jab before the recital (bard.deafStrip); post = after the Sunset broke the head or the arm, prep_sunset's own
    chain instead of now_one's. Wave B3 (2026-12-18): byorder = the refrain order from a confident opponent model
    (model_order; the fill order stays bard.FILL_MOVES); stall = when the kill stalls, the blocker of a class cure he was seen using (stall_block)."""
    if byorder:
        d.mem["order"] = model_order(d)
    if all(a in d.affs for a in TRUELOCK):
        d.mem["lock_t"] = d.t                       # bard.stallState stamps S.lastLock on a round that sees the truelock
    deaf_wait = False
    if deafstrip and saga_ready(d, "truelock") and d.deaf and d.P["deaf_blocks_saga"]:
        if d.rebounding:
            deaf_wait = True                            # the aura first (the chain's nomos), then the strip
        elif d.t - d.mem.setdefault("strip_t", d.t) < DEAF_STRIP_SECS:
            return ("blade", "jab", "torso", "prosodion")
        # else the bound passed: the recital goes anyway (bard.deafStripRound)
    if saga_ready(d, "truelock") and not deaf_wait:
        d.mem["recite_t"] = d.t
        return ("recite",)
    if d.shield:
        return ("blade", "punctuate", None, "nomos")
    if stall:
        b = stall_block(d)
        if b:
            return b
    if fang and d.sunset_t is not None and d.t - d.sunset_t <= 2.5 and d.mem.get("fang_for") != d.sunset_t:
        d.mem["fang_for"] = d.sunset_t
        return ("fang",)
    if fill:
        # The shipped fill order only: bard.FILL_MOVES. A model-ordered fill (the old model_fill) is in no live code; the
        # review of 2026-12-17 found zz_b3o and zz_b3 simulated it.
        f = fill_move(d, FILL_MOVES)
        if f:
            return go(d, *f)
    if post and (d.broken("head") or (d.broken("left arm") and d.broken("right arm"))):
        return prep_sunset(d)
    ph, pt = d.prepped("head"), d.prepped("torso")
    pla, pra = d.prepped("left arm"), d.prepped("right arm")
    pll, prl = d.prepped("left leg"), d.prepped("right leg")
    if ph and (pla or pra):
        side = "left" if pla else "right"
        if not slot:
            return go(d, "sunset", side)
        ready = d.mem.setdefault("ready_at", d.t)
        if sunset_slot(d) or d.position() == "back" or d.t - ready >= d.P["sunset_wait"]:
            d.mem.pop("ready_at", None)
            return go(d, "sunset", side)
        other = "right arm" if side == "left" else "left arm"
        if d.position() == "side" or d.broken(other) or d.prepped(other):   # bard.sunsetWaitMove
            return go(d, "jab", "torso")
        return go(d, "highsun", other)
    d.mem.pop("ready_at", None)
    if legs and pt and pll:
        return go(d, "sunrise", "left")
    if legs and pt and prl:
        return go(d, "sunrise", "right")
    if flick1:
        if want_flick(d):
            return go(d, "flick")
    elif d.cres == 0:
        return go(d, "flick")
    if even and not ph and not pla and not d.broken("head") and not d.broken("left arm"):
        return go(d, "highsun", "left arm") if d.dmg["left arm"] <= d.dmg["head"] else go(d, "highsun", "head")
    if ph and not pla and not d.broken("left arm"):
        return go(d, "highsun", "left arm")
    if ph and not pra and not d.broken("right arm"):
        return go(d, "highsun", "right arm")
    for part, move in (("head", "highsun"), ("left arm", "highsun"), ("right arm", "highsun"), ("torso", "jab"),
                       ("left leg", "heelsnap"), ("right leg", "heelsnap")):
        if not d.prepped(part) and not d.broken(part):
            return go(d, move, part)
    return go(d, "jab", "torso")


FORKS = {
    "now1": {"name": "now1", "policy": now_one, "song": "paean", "dance": None, "tempo": "moderato", "gate": None},
    "zz716": {"name": "zz716", "policy": zz, "song": "paean", "dance": None, "tempo": "moderato", "gate": "truelock"},
    "zz_fill": {"name": "zz_fill", "policy": lambda d: zz(d, fill=True), "song": "paean", "dance": None,
                "tempo": "moderato", "gate": "truelock"},
    "zz_b1": {"name": "zz_b1", "policy": lambda d: zz(d, fill=True, slot=True), "song": "paean", "dance": None,
              "tempo": "moderato", "gate": "truelock"},
    # wave B1's follow-up (2026-12-17): every step that helped in the model, as built in bard/001.
    "zz_b2": {"name": "zz_b2", "policy": lambda d: zz(d, fill=True, slot=True, flick1=True, even=True, deafstrip=True,
                                                      post=True, fang=False),
              "song": "paean", "dance": None, "tempo": "moderato", "gate": "truelock"},
    # wave B3 (2026-12-18): the opponent model's order (oracle) and the stall blocker, alone and together.
    "zz_b3o": {"name": "zz_b3o", "policy": lambda d: zz(d, fill=True, slot=True, flick1=True, even=True, deafstrip=True,
                                                        post=True, fang=False, byorder=True),
               "song": "paean", "dance": None, "tempo": "moderato", "gate": "truelock"},
    "zz_b3s": {"name": "zz_b3s", "policy": lambda d: zz(d, fill=True, slot=True, flick1=True, even=True, deafstrip=True,
                                                        post=True, fang=False, stall=True),
               "song": "paean", "dance": None, "tempo": "moderato", "gate": "truelock"},
    "zz_b3": {"name": "zz_b3", "policy": lambda d: zz(d, fill=True, slot=True, flick1=True, even=True, deafstrip=True,
                                                      post=True, fang=False, byorder=True, stall=True),
              "song": "paean", "dance": None, "tempo": "moderato", "gate": "truelock"},
    "salisa": make_fork("salisa", "truelock", song="bhajan"),
    "sunset_saga": make_fork("sunset_saga", "para_anorexia", song="paean", dance="harrying"),
    "truelock_saga": make_fork("truelock_saga", "truelock", song="paean", dance="harrying"),
    "bhajan_finale": make_fork("bhajan_finale", "para_anorexia", song="bhajan", dance="harrying", finale_song="bhajan"),
    "paean_reeling": make_fork("paean_reeling", "para_anorexia", song="paean", dance="harrying", finale_song="paean"),
    "sunrise": make_fork("sunrise", "para_anorexia", song="nomos", dance="harrying", finale_song="nomos",
                         route="sunrise"),
    "wavedance": make_fork("wavedance", "para_anorexia", song="paean", dance="wavedance", route="affs"),
    "adaptive": {"name": "adaptive", "policy": adaptive, "song": "bhajan", "dance": "harrying", "tempo": "moderato",
                 "gate": "para_anorexia"},
}


# ---------------------------------------------------------------------------------------------------------------
# Runs and tables
# ---------------------------------------------------------------------------------------------------------------

def q(vals, p):
    if not vals:
        return None
    s = sorted(vals)
    return s[min(len(s) - 1, int(p * (len(s) - 1) + 0.5))]


def cell(fork, P, R, victim, seeds, base=1):
    kills, locks = [], []
    for i in range(seeds):
        d = Duel(fork, P, R, victim, base + i).run()
        if d.dead:
            kills.append(d.t)
        if d.lock_t is not None:
            locks.append(d.lock_t)
    return {"n": seeds, "kill": len(kills) / seeds, "lock": len(locks) / seeds,
            "ttk50": q(kills, 0.5), "ttk90": q(kills, 0.9), "ttl50": q(locks, 0.5), "ttl90": q(locks, 0.9)}


def fmt(v):
    return "-" if v is None else "%.1f" % v


def table(forks, victims, P, R, seeds, out=sys.stdout):
    res = {(f, v["id"]): cell(FORKS[f], P, R, v, seeds) for v in victims for f in forks}
    w = 17
    out.write("KILL%% median/p90 s (OUR seconds, MODEL), %d seeds a cell\n" % seeds)
    out.write("%-12s" % "victim" + "".join(("%-" + str(w) + "s") % f for f in forks) + "\n")
    for v in victims:
        out.write("%-12s" % v["id"] + "".join(("%-" + str(w) + "s") % ("%3.0f%% %s/%s" % (
            100 * res[(f, v["id"])]["kill"], fmt(res[(f, v["id"])]["ttk50"]), fmt(res[(f, v["id"])]["ttk90"])))
            for f in forks) + "\n")
    out.write("\nTRUELOCK% median/p90 s to the first truelock\n")
    for v in victims:
        out.write("%-12s" % v["id"] + "".join(("%-" + str(w) + "s") % ("%3.0f%% %s/%s" % (
            100 * res[(f, v["id"])]["lock"], fmt(res[(f, v["id"])]["ttl50"]), fmt(res[(f, v["id"])]["ttl90"])))
            for f in forks) + "\n")
    out.write("\nWIN TABLE (highest kill rate, ties by median time)\n")
    for v in victims:
        best = sorted(forks, key=lambda f: (-res[(f, v["id"])]["kill"], res[(f, v["id"])]["ttk50"] or 999))
        out.write("%-12s %s %.0f%%; next %s\n" % (v["id"], best[0], 100 * res[(best[0], v["id"])]["kill"],
                                                 ", ".join("%s %.0f%%" % (f, 100 * res[(f, v["id"])]["kill"])
                                                           for f in best[1:3])))
    return res


def sanity(P, R, seeds=200, out=sys.stdout):
    """Salisa's route against Sprucebruce, by ACTIONS (her logs have no stamps): both logs Sunset at action 13
    (opener included) and SLITH after 17 (A) or 15 (B) actions (kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md)."""
    v = [x for x in load_json("victims.json")["victims"] if x["id"] == "Sprucebruce"][0]
    P = dict(P, d_hit=22, finale_inline=0)
    sun, saga = [], []
    for i in range(seeds):
        d = Duel(FORKS["salisa"], P, R, v, 1 + i).run()
        if d.actions_at_sunset:
            sun.append(d.actions_at_sunset)
        if d.actions_at_saga:
            saga.append(d.actions_at_saga)
    res = {"sunset_median": q(sun, 0.5), "sunset_p10": q(sun, 0.1), "sunset_p90": q(sun, 0.9),
           "saga_median": q(saga, 0.5), "saga_p10": q(saga, 0.1), "saga_p90": q(saga, 0.9),
           "saga_share": len(saga) / seeds, "sunset_share": len(sun) / seeds}
    out.write("sanity (Salisa vs Sprucebruce, actions, %d seeds): Sunset median %s (p10 %s, p90 %s; logs 13, 13) in "
              "%.0f%%; first saga median %s (p10 %s, p90 %s; logs 17, 15) in %.0f%%\n" % (
                  seeds, res["sunset_median"], res["sunset_p10"], res["sunset_p90"], 100 * res["sunset_share"],
                  res["saga_median"], res["saga_p10"], res["saga_p90"], 100 * res["saga_share"]))
    return res


def parse_value(s):
    try:
        return json.loads(s)
    except ValueError:
        return s


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--seeds", type=int, default=200)
    ap.add_argument("--fork", action="append", help="fork name (repeat); default all")
    ap.add_argument("--victim", action="append", help="victim id (repeat); default all but the sanity row")
    ap.add_argument("--set", action="append", default=[], help="param=value (tempo=vivace sets every fork's tempo)")
    ap.add_argument("--sanity", action="store_true")
    ap.add_argument("--sweep-all", action="store_true", help="sunset_saga and adaptive at each ranged parameter's edges")
    ap.add_argument("--json", help="write the table as JSON here")
    ap.add_argument("--vset", action="append", default=[],
                    help="key=JSON (repeat): set a victim field on every victim, e.g. prerestore='[\"head\"]'")
    ap.add_argument("--vprio", action="append", default=[],
                    help="aff=n (repeat): every victim cures aff at priority n (lower = sooner), over kb/sim/rules.json")
    a = ap.parse_args(argv)
    meta = load_params()
    P = {k: v["value"] for k, v in meta.items()}
    for s in a.set:
        k, v = s.split("=", 1)
        if k == "tempo":
            for f in FORKS.values():
                f["tempo"] = v
            continue
        if k not in P:
            ap.error("no parameter %r" % k)
        P[k] = parse_value(v)
    R = Rules()
    if a.sanity:
        sanity(P, R, a.seeds)
        return 0
    allv = load_json("victims.json")["victims"]
    victims = [v for v in allv if v["id"] in a.victim] if a.victim else [v for v in allv if not v.get("sanity")]
    if a.vprio:
        over = {k: parse_value(v) for k, v in (x.split("=", 1) for x in a.vprio)}
        victims = [dict(v, prio=dict(v.get("prio", {}), **over)) for v in victims]
    for x in a.vset:
        k, v = x.split("=", 1)
        victims = [dict(vv, **{k: parse_value(v)}) for vv in victims]
    forks = a.fork or list(FORKS)
    if a.sweep_all:
        for k, m in meta.items():
            for edge in m.get("range", ()):
                PP = dict(P, **{k: edge})
                kills = {f: statistics.mean(cell(FORKS[f], PP, R, v, a.seeds)["kill"] for v in victims)
                         for f in ("sunset_saga", "adaptive")}
                print("%-22s %-7s sunset_saga %3.0f%%  adaptive %3.0f%%" % (k, edge, 100 * kills["sunset_saga"],
                                                                         100 * kills["adaptive"]))
        return 0
    res = table(forks, victims, P, R, a.seeds)
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump({"%s|%s" % k: v for k, v in res.items()}, fh, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
