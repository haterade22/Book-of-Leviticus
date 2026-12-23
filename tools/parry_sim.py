#!/usr/bin/env python3
"""Parry simulator: how long can our parry rule delay a limb-prep opponent, when he has his own logic?

    python -B tools/parry_sim.py <our fight log> [--seeds N] [--bypass P] [--route head,left leg,right leg]
    python -B tools/parry_sim.py --learn <log> [<log> ...] [--name ATTACKER]   # his response to parries, any log
    python -B tools/parry_sim.py --json ...
    python -B tools/parry_sim.py --fights                                      # the old rule against adaptive, all class routes

THE PROBLEM (the maintainer, 2026-12-16): "our opponents will have their own automated logic, so we shouldn't
always follow his hits, because his system will see that he was parried and switch, and if parried again later
will know we are just defending whatever he hits, and then they will rotate ... or stick nausea so it bypasses
our parry. His goal is to prep my limbs to one hit of breaking it; ours should be to delay that as long as
possible. Account for all use-cases."

SCORE: his aimed swings (and seconds, at his aimed-swing clock from the log) until the FIRST limb of his kill
route is one hit from breaking (self_limb_tracking/002 ataxia_selfHitsToBreak <= 1), and until a SECOND one is
(a double break). Not "all of them": with one route limb left open, a parry that sits on it holds forever in the
model, while a real opponent breaks what he has prepped or puts a bypass up.
Each cell gives the MEAN, the P10 and the MIN over seeds (the min is the luckiest seed for him; a randomised rule
always has unlucky seeds, a fixed rule has one outcome per opponent). His route (`route`, the score) and the route
we assume (`assumed`, only THREAT-MIXED reads it) can differ: --scenarios runs two wrong routes, no lag, a lag of one swing
and the measured p90 lag (PARRY_LAG_P90_S). PARRY's cost: ABADMIN #1465 (kb/raw/abadmin/weaponry_parrying_1465.txt)
names no balance or equilibrium and says "Useable paralysed: No". OURS (2026-12-18, 64 fight logs, 69 sends): PARRY spends
neither, but REQUIRES both: off balance the game answers "You must regain balance first." and "parry <limb> was added to your
balance queue." (24 times). So our parry can change once per return of our balance: --fights models that (SLOT_S). Our limb numbers are 002's
(pvp_scorecard.LimbState). Offline only: nothing here changes the Lua.

OUR POLICIES
  stand      003_Parrying.lua:96-154, mode "stand" (today's setting): 002 weights + legBias on the legs, ties keep the parry;
             the first parry is a random leg, as from ataxia.parrying.limb = "none" (003:30, 147-151)
  follow     parry the limb of his last aimed swing (stand's pick before his first)
  auto       003_Parrying.lua (ataxia_detectLimbFocus + ataxia_autoParry). Its history is 002's hitHistory: landed blades,
             and since v4.7.416 one entry per parried swing (highlighting/027 reads the PvP line too)
  mixed      THREAT-MIXED (proposed): value of each route limb = need / swings-he-needs-to-prep-it (need 1 for each
             route limb); the parry distribution that makes him indifferent between limbs (water-filling), mixed with
             EPSILON uniform, drawn at random each swing: never deterministic
  mixed+     the same over our assumed route plus every limb he aimed at twice or more, need = how often he aimed at
             the limb in this fight (Laplace-smoothed, mean 1)
  adaptive   THE SHIPPED RULE (self_limb_tracking/006_Adaptive_Parry.lua, mode "adaptive"), the same arithmetic: value of a
             limb = weight (1 on the class row's list, OFF_ROUTE if only his aim put it there) x (LAM x the chance that his
             next swing goes there x the number of limbs + 1 - LAM) / hits he still needs to prep it; water-filling, EPSILON
             uniform; HOLD on the limb he hit through our parry HOLD_AFTER times running; one limb held when the whole
             route is two limbs and both are prepped
HIS POLICIES
  a replay   his recorded aimed targets, in order (looped)
  b follower greedy, and when our parry followed his last swing twice running he hits the limb we just left
  c rotator  each unprepped route limb in turn
  d random   a uniform route limb
  e bypass   b's greedy, with our parry shut on a share P of his swings (nausea; paralysis too, see --bypass)
  f best     he knows our rule and its distribution for the coming swing: argmax (1 - P(parried)) / swings-to-prep
  g learned  his measured response (opponent_model.limb_response): same / mirror / other after parried and after landed
  h feint    greedy, with FEINT_SHARE of his swings at a limb off his route
  i hammer   commits to one random route limb through every parry until it is prepped
  j look2    expectimax 2 swings deep: knows our rule and its distribution (not our draw), no lag, no bypass
  k look3    the same, 3 swings deep (a quarter of the seeds, for time)
REACTING = b, f, g, j, k: the opponents that read our parry.
Greedy (b, e): keep the last target while it lands; after a parry, the most damaged other unprepped route limb.
"""
import argparse
import copy
import json
import math
import os
import random
import re
import statistics
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import opponent_model as om  # noqa: E402
import pvp_scorecard as sc  # noqa: E402

LIMBS = om.LIMBS
P_PARRY = "src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/003_Parrying.lua"

# 002_Track_The_Damage.lua:36-57, the default config (warningHits 2, criticalHits 1, parryWeights)
CFG = {"criticalHits": 1, "warningHits": 2,
       "pw": {"critical": 10, "warning": 7, "moderate": 4, "minor": 1, "broken": -10, "legBias": 2, "nonLegBias": 1}}
# 003_Parrying.lua:20-25
LIMB_CLASSES = {"Infernal", "Paladin", "Runewarden", "Unnamable", "Monk", "Tekura", "Shikudo", "Blademaster",
                "Sentinel", "Druid", "Earthlord"}
AUTO_BIAS = {"leg": 4, "torso": 3, "head": 2}        # 003_Parrying.lua, autoBias
EPSILON = 0.10                                         # THREAT-MIXED: the uniform share that keeps every route limb possible
MAX_SWINGS = 400
DEFAULT_CLOCK = 2.0                                     # s per aimed swing when the log gives none (ASSUMED)
FEINT_SHARE = 0.3                                      # (h) the share of his swings at an off-route limb (ASSUMED)
# The parry lag, OURS (2026-12-16, the Arcturus fight): our parry send to the GMCP `parrying` defence, 20 changes, median
# 0.14 s, p90 1.22 s; in 19 of 20 none of his blades landed during it (.claude/projects/opponent-model/README.md, "The parry
# lag, measured"). A run with no --lag takes the median, in swings of his clock.
PARRY_LAG_S = 0.14
PARRY_LAG_P90_S = 1.22

# The adaptive rule's numbers (006_Adaptive_Parry.lua holds the same ones; tools/test_parry_sim.py compares the two files).
LAM, OFF_ROUTE, HOLD_AFTER, HOLD, STRENGTH = 0.7, 0.5, 2, 0.95, 4.0
# His answer to a parried and to a landed swing: 27 logs, 132 and 534 pairs (kb/raw/logs and 5 of ours, 2026-12-18; most are
# ANOTHER PLAYER's fights). It is the prior; his own swings in this fight replace it (STRENGTH = the weight of the prior, in pairs).
PRIOR = {"parried": {"same": 0.42, "mirror": 0.14, "other": 0.44}, "hit": {"same": 0.52, "mirror": 0.18, "other": 0.30}}
SLOT_S = 2.1                                            # s between two returns of our balance (OURS, median of the fights)
HEAL_S = 4.0                                            # s per restoration (kb/afflictions/limb-damage.md), one limb at a time

# The kill routes: the limbs he must bring to one hit from break. Each names its source.
ROUTES = {
    "Runewarden": (["head", "left leg", "right leg"],
                   "DWC: head first (.claude/classes/runewarden.md:823-833 'Break the HEAD first'); the legs: the maintainer's "
                   "brief 2026-12-16 ('DWC Runewarden: head and legs') and OURS (Arcturus 2026-12-16: aimed head 41, left leg 37, right leg 24)"),
    "Infernal": (["head", "left leg", "right leg"], "ASSUMED as Runewarden DWC (same knight DWC kit); kb has no Infernal DWC route page"),
    "Paladin": (["head", "left leg", "right leg"], "ASSUMED as Runewarden DWC; not checked"),
    "Unnamable": (["head", "left leg", "right leg"], "ASSUMED as Runewarden DWC; not checked"),
    "Monk": (list(LIMBS), ".claude/classes/monk.md:72 (Tekura: 'Prep all 6 limbs, break arms+torso then legs')"),
    "Bard": (["head", "left arm"],
             "Sunset needs the head and the ADJACENT arm, not the torso (kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md:"
             "106, :166, PROVEN in two spars); the arm was the left in both (A:644-658, B:622-637). The right arm is the "
             "same route mirrored"),
}


# --------------------------------------------------------------------------------------------------
# State
# --------------------------------------------------------------------------------------------------
class State:
    """route = HIS real kill route (his policies and the score); assumed = the route WE assume (THREAT-MIXED)."""

    def __init__(self, route, d, blades, attacker="Runewarden", assumed=None, clock=DEFAULT_CLOCK):
        self.route, self.d, self.b, self.attacker = list(route), d, blades, attacker
        self.assumed = list(assumed) if assumed else list(route)
        self.clock = clock
        self.limbs = sc.LimbState()
        self.hist = []              # 002 hitHistory: landed blades, rolling 6 (002:222-228)
        self.parry = "none"         # 003_Parrying.lua:30: ataxia.parrying.limb starts "none"
        self.parries = []           # the parry in effect at each of his swings
        self.targets = []           # his aimed target at each swing
        self.outcomes = []          # parried | hit | blocked
        self.k = 0
        self.mem = {}               # his policies' own memory (the hammer's limb)

    def clone(self):
        c = copy.copy(self)
        c.limbs = sc.LimbState()
        c.limbs.dmg, c.limbs.last, c.limbs.at = dict(self.limbs.dmg), dict(self.limbs.last), dict(self.limbs.at)
        c.hist, c.parries, c.targets, c.outcomes = list(self.hist), list(self.parries), list(self.targets), list(self.outcomes)
        c.mem = dict(self.mem)
        return c

    def hits(self, limb):
        return self.limbs.hits_to_break(limb)

    def prepped(self, limb):
        return self.hits(limb) <= CFG["criticalHits"]

    def open_route(self):
        return [l for l in self.route if not self.prepped(l)]

    def swings_to_prep(self, limb):
        """His unparried swings until this limb is one hit from break."""
        return max(1, math.ceil((self.hits(limb) - 1) / self.b))

    def broken(self, limb):
        # ataxia_selfLimbBroken (002:170) reads the damaged/mangled/trauma afflictions, which the game gives at 100%;
        # 002 then clears the % (ataxia_brokenLimbFound). The sim stops at the second prepped limb and his policies do
        # not hit a prepped limb, so no limb reaches 100 here and this reads False, as the Lua would.
        return self.limbs.dmg[limb] >= 100


def step(st, target, parry, shut):
    """One swing of his at `target` with `parry` in effect, at time k x clock. -> outcome."""
    t = st.k * st.clock
    st.parries.append(parry)
    st.targets.append(target)
    st.k += 1
    if target == parry and not shut:
        out = "parried"
        st.hist = (st.hist + [target])[-6:]             # 003 ataxia_parrySuccess -> 002 ataxia_recordSelfHit
    else:
        out = "blocked" if target == parry else "hit"
        if not st.prepped(target):
            for _ in range(st.b):
                st.limbs.hit(target, st.d, t)
                st.hist = (st.hist + [target])[-6:]
    st.outcomes.append(out)
    return out


# --------------------------------------------------------------------------------------------------
# Our policies: dist(state) -> {limb: probability} for the swing to come
# --------------------------------------------------------------------------------------------------
def _base_weight(st, limb):
    """003_Parrying.lua:97-116 (and 288-312): the weight from hits-to-break."""
    pw = CFG["pw"]
    if st.broken(limb):
        return pw["broken"]
    h = st.hits(limb)
    if h <= CFG["criticalHits"]:
        return pw["critical"]
    if h <= CFG["warningHits"]:
        return pw["warning"]
    if h <= 3:
        return pw["moderate"]
    if st.limbs.dmg[limb] > 0:
        return pw["minor"]
    return 0


def _pick(weights, current):
    """003_Parrying.lua:134-154: the highest weight; a tie keeps the current parry, else a random tied limb."""
    best = max(weights[l] for l in LIMBS)
    ties = [l for l in LIMBS if weights[l] == best]
    if len(ties) > 1 and current in ties:
        return {current: 1.0}
    return {l: 1.0 / len(ties) for l in ties}


def our_stand(st):
    w = {}
    for l in LIMBS:
        x = _base_weight(st, l)
        if "leg" in l and not st.broken(l):
            x += CFG["pw"]["legBias"]
        w[l] = x
    return _pick(w, st.parry)


def our_follow(st):
    return {st.targets[-1]: 1.0} if st.targets else our_stand(st)


def detect_focus(hist):
    """003_Parrying.lua:243-261."""
    if len(hist) < 2:
        return None
    last = hist[-4:]
    if sum(1 for l in last if "leg" in l) >= 2:
        return "legs"
    if sum(1 for l in last if "arm" in l) >= 2:
        return "arms"
    if sum(1 for l in last if l == "head") >= 2:
        return "head"
    return None


def our_auto(st):
    """003_Parrying.lua:264-391 (anti-2H and anti-Shikudo do not apply to a DWC knight)."""
    w = {l: _base_weight(st, l) for l in LIMBS}
    focus = detect_focus(st.hist) if st.attacker in LIMB_CLASSES else None
    if focus == "legs":
        for l in ("left leg", "right leg"):
            if not st.broken(l):
                w[l] += AUTO_BIAS["leg"]
    elif focus == "arms":
        for l in ("left arm", "right arm"):
            if not st.broken(l):
                w[l] += AUTO_BIAS["leg"]
    elif focus == "head":
        if not st.broken("head"):
            w["head"] += AUTO_BIAS["head"]
    else:
        for l in LIMBS:
            if st.broken(l):
                continue
            if "leg" in l:
                w[l] += AUTO_BIAS["leg"]
            elif l == "torso":
                w[l] += AUTO_BIAS["torso"]
            elif l == "head":
                w[l] += AUTO_BIAS["head"]
    return _pick(w, st.parry)


def waterfill(values):
    """The parry distribution q that makes him indifferent: (1 - q_l) v_l = c for every limb with q_l > 0.
    values: {limb: v > 0}. -> {limb: q}, sum 1."""
    items = sorted(((v, l) for l, v in values.items() if v > 0), reverse=True)
    if not items:
        return {}
    best = 1
    for m in range(1, len(items) + 1):
        c = (m - 1) / sum(1.0 / v for v, _ in items[:m])
        if items[m - 1][0] > c:
            best = m
    c = (best - 1) / sum(1.0 / v for v, _ in items[:best])
    return {l: 1.0 - c / v for v, l in items[:best]}


def threat_values(st, need=None, limbs=None):
    need = need or {}
    limbs = st.assumed if limbs is None else limbs
    return {l: need.get(l, 1.0) / st.swings_to_prep(l) for l in limbs if not st.prepped(l)}


def learned_limbs(st):
    """mixed+ covers our assumed route and every limb he has aimed at twice or more."""
    seen = [l for l in LIMBS if st.targets.count(l) >= 2 and l not in st.assumed]
    return st.assumed + seen


def learned_need(st, limbs=None):
    """need of each limb from his aimed swings so far: (1 + n_l) / (k + N) x k (mean 1)."""
    limbs = limbs or st.assumed
    k, n = len(limbs), sum(1 for t in st.targets if t in limbs)
    return {l: (1 + st.targets.count(l)) / (k + n) * k for l in limbs}


def our_mixed_learned(st, need=None):
    limbs = learned_limbs(st)
    return our_mixed(st, learned_need(st, limbs), limbs=limbs)


def our_mixed(st, need=None, eps=EPSILON, limbs=None):
    vals = threat_values(st, need, limbs)
    if not vals:
        return {st.parry: 1.0}
    q = waterfill(vals)
    out = {l: (1 - eps) * q.get(l, 0.0) + eps / len(vals) for l in vals}
    s = sum(out.values())
    return {l: p / s for l, p in out.items()}


def next_swing(st, limbs):
    """006 nextSwing: the chance of each limb for his next swing, from his own answers so far over PRIOR."""
    if not st.targets:
        return {l: 1.0 / len(limbs) for l in limbs}
    ctx = "parried" if st.outcomes[-1] == "parried" else "hit"
    n, cnt = 0, {"same": 0, "mirror": 0, "other": 0}
    for a, o, b in zip(st.targets, st.outcomes, st.targets[1:]):
        if ("parried" if o == "parried" else "hit") == ctx:
            n += 1
            cnt["same" if a == b else "mirror" if om.MIRROR.get(a) == b else "other"] += 1
    p = {k: (cnt[k] + STRENGTH * PRIOR[ctx][k]) / (n + STRENGTH) for k in cnt}
    last = st.targets[-1]
    mir = om.MIRROR.get(last)
    if mir not in limbs:
        p["other"] += p["mirror"]
    rest = [l for l in limbs if l not in (last, mir)]
    seen = sum(1 + st.targets.count(l) for l in rest)
    out = {l: p["same"] if l == last else p["mirror"] if l == mir else p["other"] * (1 + st.targets.count(l)) / seen for l in limbs}
    tot = sum(out.values())
    return {l: v / tot for l, v in out.items()}


def our_adaptive(st):
    limbs = list(st.assumed) + [l for l in LIMBS if l not in st.assumed and l in st.targets]
    live = [l for l in limbs if not st.broken(l)] or limbs
    route = [l for l in st.assumed if l in live]
    if len(st.assumed) == 2 and route and all(st.prepped(l) for l in route):
        return {st.parry if st.parry in route else route[0]: 1.0}
    p = next_swing(st, limbs)
    vals = {l: (1.0 if l in st.assumed else OFF_ROUTE) * (LAM * p[l] * len(limbs) + 1 - LAM) / max(1, st.hits(l) - 1) for l in live}
    q = waterfill(vals)
    out = {l: (1 - EPSILON) * q.get(l, 0.0) + EPSILON / len(vals) for l in vals}
    tail = list(zip(st.targets, st.outcomes))[-HOLD_AFTER:]
    if len(tail) == HOLD_AFTER and tail[0][0] in out and all(x == (tail[0][0], "parried") for x in tail):
        out = {l: (1 - HOLD) * v + (HOLD if l == tail[0][0] else 0.0) for l, v in out.items()}
    return out


OUR = {"stand": our_stand, "follow": our_follow, "auto": our_auto, "mixed": our_mixed, "mixed+": our_mixed_learned,
       "adaptive": our_adaptive}


# --------------------------------------------------------------------------------------------------
# His policies: pick(state, our_dist, rng, spec) -> target limb
# --------------------------------------------------------------------------------------------------
def _most_damaged(st, exclude=()):
    opts = [l for l in st.open_route() if l not in exclude] or st.open_route()
    return min(opts, key=lambda l: (st.hits(l), st.route.index(l)))


def his_greedy(st, dist, rng, spec):
    route_targets = [(t, o) for t, o in zip(st.targets, st.outcomes) if t in st.route]
    if route_targets:
        last, out = route_targets[-1]
        if out != "parried" and not st.prepped(last):
            return last
        return _most_damaged(st, exclude=(last,))
    return st.route[0]


def his_follower(st, dist, rng, spec):
    P, H = st.parries, st.targets
    if len(H) >= 3 and P[-1] == H[-2] and P[-2] == H[-3]:
        # Our parry followed his last hit twice running: we will move to his last target, so he hits the
        # limb we are leaving (our parry now), or else the most damaged limb we are not moving to.
        coming = H[-1]
        if st.parry != coming and st.parry in st.open_route():
            return st.parry
        return _most_damaged(st, exclude=(coming,))
    return his_greedy(st, dist, rng, spec)


def his_rotator(st, dist, rng, spec):
    opts = st.open_route()
    i = st.k % len(st.route)
    for j in range(len(st.route)):
        l = st.route[(i + j) % len(st.route)]
        if l in opts:
            return l
    return opts[0]


def his_random(st, dist, rng, spec):
    return rng.choice(st.open_route())


def his_best(st, dist, rng, spec):
    opts = st.open_route()
    return max(opts, key=lambda l: ((1.0 - dist.get(l, 0.0)) / st.swings_to_prep(l), -st.hits(l), -st.route.index(l)))


def his_replay(st, dist, rng, spec):
    seq = spec.get("sequence") or st.route
    return seq[st.k % len(seq)]


def his_learned(st, dist, rng, spec):
    resp = spec.get("response")
    if not st.targets or not resp:
        return his_greedy(st, dist, rng, spec)
    last, out = st.targets[-1], st.outcomes[-1]
    d = resp["after"]["parried" if out == "parried" else "hit"]
    if not d["n"]:
        return his_greedy(st, dist, rng, spec)
    r = rng.random() * d["n"]
    opts = st.open_route()
    if r < d["same"] and last in opts:
        return last
    if r < d["same"] + d["mirror"] and om.MIRROR.get(last) in opts:
        return om.MIRROR[last]
    others = [l for l in opts if l != last and l != om.MIRROR.get(last)] or opts
    return rng.choice(others)


def his_feint(st, dist, rng, spec):
    """Greedy, but FEINT_SHARE of his swings go at a limb off his route (torso, arms for a DWC knight): a swing
    he spends to move our parry and to spoil what our rule learns from his targets."""
    off = [l for l in LIMBS if l not in st.route]
    if off and rng.random() < FEINT_SHARE:
        return rng.choice(off)
    return his_greedy(st, dist, rng, spec)


def his_hammer(st, dist, rng, spec):
    """Commits to one route limb, chosen at random, through every parry, until it is prepped; then the next."""
    cur = st.mem.get("hammer")
    if cur is None or st.prepped(cur):
        cur = rng.choice(st.open_route())
        st.mem["hammer"] = cur
    return cur


def _his_value(st, our, depth):
    """Expectimax for him: expected swings until the first route limb is prepped, cut at `depth` swings
    (the rest estimated as the fewest swings any open route limb still needs). He knows our rule and its
    distribution, not our draw; he assumes no lag and no bypass."""
    if any(st.prepped(l) for l in st.route):
        return 0.0
    if depth == 0:
        return float(min(st.swings_to_prep(l) for l in st.open_route()))
    dist = OUR[our](st)
    return min(_his_after(st, our, t, dist, depth) for t in st.open_route())


def _his_after(st, our, t, dist, depth):
    v = 0.0
    for parry, p in dist.items():
        if p <= 0:
            continue
        nxt = st.clone()
        nxt.parry = parry
        step(nxt, t, parry, False)
        v += p * (1.0 + _his_value(nxt, our, depth - 1))
    return v


def _lookahead(depth):
    def pick(st, dist, rng, spec):
        our = spec["_our"]
        # A tie (a parried swing now or later costs the same inside the horizon) goes to the limb least likely
        # parried now; without that a 3-step look-ahead walked into a fixed parry forever.
        return min(st.open_route(), key=lambda t: (round(_his_after(st, our, t, dist, depth), 9), dist.get(t, 0.0),
                                                   st.hits(t), st.route.index(t)))
    return pick


HIS = {"a replay": his_replay, "b follower": his_follower, "c rotator": his_rotator, "d random": his_random,
       "e bypass": his_greedy, "f best": his_best, "g learned": his_learned, "h feint": his_feint,
       "i hammer": his_hammer, "j look2": _lookahead(2), "k look3": _lookahead(3)}
REACTING = ["b follower", "f best", "g learned", "j look2", "k look3"]


# --------------------------------------------------------------------------------------------------
# One fight
# --------------------------------------------------------------------------------------------------
def run(our, his, spec, seed, need=None):
    """-> {"first": swings until the first route limb is prepped, "second": until a second one is (None = not
    within MAX_SWINGS), "parried": swings parried before the first, "blocked": swings at our parry with it shut,
    "switches": our parry changes sent, "parries"/"targets": per swing}.
    His random choices and ours use two streams, so his policy never sees our draw.
    spec["lag"] (swings, may be fractional): a new parry holds floor(lag) swings later, and one more swing with
    probability lag - floor(lag)."""
    rng_him, rng_us = random.Random(seed * 2 + 1), random.Random(seed * 2 + 2)
    st = State(spec["route"], spec["d"], spec["blades"], spec.get("attacker", "Runewarden"),
               spec.get("assumed"), spec.get("clock") or DEFAULT_CLOCK)
    beta = spec.get("bypass", 0.0) if his == "e bypass" else spec.get("bypass_all", 0.0)
    lag = spec.get("lag", 0.0)
    sp = dict(spec, _our=our)
    first = second = None
    need_n = min(2, len(st.route))
    parried = blocked = switches = parried_first = 0
    pending, sent = [], st.parry          # pending: (swing index it holds from, limb)
    while st.k < MAX_SWINGS:
        st.limbs.tick(st.k * st.clock)
        dist = OUR[our](st, need) if (our == "mixed" and need) else OUR[our](st)
        target = HIS[his](st, _seen(dist, st, pending, lag), rng_him, sp)
        want = _draw(dist, rng_us)
        if want != sent:
            delay = int(lag) + (1 if rng_us.random() < lag - int(lag) else 0)
            pending.append((st.k + delay, want))
            sent, switches = want, switches + 1
        while pending and pending[0][0] <= st.k:
            st.parry = pending.pop(0)[1]
        shut = rng_him.random() < beta
        out = step(st, target, st.parry, shut)
        parried += out == "parried"
        blocked += out == "blocked"
        n_prep = sum(1 for l in st.route if st.prepped(l))
        if first is None and n_prep >= 1:
            first, parried_first = st.k, parried
        if n_prep >= need_n:
            second = st.k
            break
    return {"first": first, "second": second, "parried": parried_first if first is not None else parried,
            "blocked": blocked, "switches": switches, "parries": st.parries, "targets": st.targets}


def _seen(dist, st, pending, lag):
    """The parry distribution at his coming swing, as a reader of our rule sees it: with a lag, the change we
    draw now does not hold yet, so what holds is the parry in effect or the last pending one due by now.
    (His look-ahead reads this for its first swing and assumes no lag after it.)"""
    if lag <= 0:
        return dist
    due = [l for k, l in pending if k <= st.k]
    holding = due[-1] if due else st.parry
    if lag >= 1:
        return {holding: 1.0}
    out = {l: p * (1 - lag) for l, p in dist.items()}
    out[holding] = out.get(holding, 0.0) + lag
    return out


def _draw(dist, rng):
    r, acc = rng.random(), 0.0
    for l, p in sorted(dist.items()):
        acc += p
        if r < acc:
            return l
    return sorted(dist)[-1]


def _stats(xs):
    s = sorted(xs)
    return round(statistics.mean(s), 2), om.pct(s, 0.1), s[0]


def table(spec, seeds=200, ours=None, hiss=None, need=None):
    """Each cell: mean, p10 and min over seeds of his swings to the first and the second prepped route limb."""
    ours = ours or list(OUR)
    hiss = hiss or list(HIS)
    out = {}
    for o in ours:
        for h in hiss:
            n = seeds if not h.startswith("k ") else max(1, seeds // 4)
            rs = [run(o, h, spec, s, need) for s in range(n)]
            f = [r["first"] if r["first"] is not None else MAX_SWINGS for r in rs]
            a = [r["second"] if r["second"] is not None else MAX_SWINGS for r in rs]
            fm, fp, fn = _stats(f)
            am, ap, an = _stats(a)
            out[(o, h)] = {"first_mean": fm, "first_p10": round(fp, 1), "first_min": fn,
                           "second_mean": am, "second_p10": round(ap, 1), "second_min": an, "seeds": n,
                           "parried_mean": round(statistics.mean(r["parried"] for r in rs), 2),
                           "switches_mean": round(statistics.mean(r["switches"] for r in rs), 2)}
    return out


def sweep(spec, seeds=200, shares=(0.0, 0.25, 0.5, 0.75)):
    """(e) at several shares of swings with the parry shut: the worth of the parry choice as a bypass grows."""
    out = {}
    for p in sorted(set(shares) | ({spec["bypass"]} if spec.get("bypass") is not None else set())):
        sp = dict(spec, bypass=p)
        for o in OUR:
            f = [run(o, "e bypass", sp, s)["first"] or MAX_SWINGS for s in range(seeds)]
            out[(p, o)] = round(statistics.mean(f), 2)
    return out


# --------------------------------------------------------------------------------------------------
# A whole limb fight: breaks, restoration, our balance clock, the kill (2026-12-18)
# --------------------------------------------------------------------------------------------------
class FightState(State):
    def open_route(self):
        return ([l for l in self.route if not self.prepped(l)] or [l for l in self.route if not self.broken(l)]
                or list(self.route))


def our_head(st):
    return {"head": 1.0}                                # 003: anti-2H, the rule of today against a 2H knight


OUR_FIGHT = dict(OUR, head=our_head)
FIGHT_HIS = ["b follower", "c rotator", "d random", "f best", "h feint", "i hammer"]
FIGHT_CAP = 200


def fight(our, his, spec, seed):
    """-> {"first": his swings to the first prepped route limb, "kill": to every route limb broken at once, "parried": share,
    "sends"} (FIGHT_CAP when it does not come). Our parry changes only at a return of our balance (one per SLOT_S, random
    phase, + PARRY_LAG_S); a broken limb heals HEAL_S after the salve is free; `shut` = the share of his swings our parry
    does not stop (nausea, paralysis, a bypass ability)."""
    rng_him, rng_us = random.Random(seed * 2 + 1), random.Random(seed * 2 + 2)
    clock = spec.get("clock") or DEFAULT_CLOCK
    slot = spec.get("slot", SLOT_S)
    st = FightState(spec["route"], spec["d"], spec["blades"], spec.get("attacker", "Runewarden"), spec.get("assumed"), clock)
    phase = rng_us.random() * slot
    heals, first, parried, sends, prev = [], None, 0, 0, None
    while st.k < FIGHT_CAP:
        t = st.k * clock
        while heals and heals[0][0] <= t:
            st.limbs.clear(heals.pop(0)[1])
        dist = OUR_FIGHT[our](st)
        now = math.floor((t - PARRY_LAG_S - phase) / slot)
        can, prev = prev is None or now > prev, now
        target = HIS[his](st, dist if can else {st.parry: 1.0}, rng_him, dict(spec, _our=our))
        if can:
            want = _draw(dist, rng_us)
            sends += want != st.parry
            st.parry = want
        shut = rng_him.random() < spec.get("shut", 0.0)
        st.parries.append(st.parry)
        st.targets.append(target)
        st.k += 1
        if target == st.parry and not shut:
            parried += 1
            st.outcomes.append("parried")
            st.hist = (st.hist + [target])[-6:]
        else:
            st.outcomes.append("hit")
            was = st.broken(target)
            for _ in range(st.b):
                st.limbs.hit(target, st.d, t)
                st.hist = (st.hist + [target])[-6:]
            if st.broken(target) and not was:
                heals.append((max([t] + [h[0] for h in heals]) + HEAL_S, target))
        if first is None and any(st.prepped(l) for l in st.route):
            first = st.k
        if all(st.broken(l) for l in st.route):
            break
    killed = all(st.broken(l) for l in st.route)
    return {"first": first or FIGHT_CAP, "kill": st.k if killed else FIGHT_CAP, "parried": parried / st.k, "sends": sends}


def class_routes():
    """{row key: limbs} from the generated matrix: what 006 reads as ataxiaThreat.rows[key].parry."""
    import kb_threat_matrix as tm
    with open(os.path.join(tm.ROOT, tm.OUT_JSON), encoding="utf-8") as fh:
        rows = json.load(fh)["rows"]
    return {k: tm.parry_limbs(r) for k, r in rows.items()}


def today(key):
    """The rule that ran before "adaptive": mode stand, with anti-2H (head)."""
    return "head" if key.endswith("/2H") else "stand"


def _fight_cell(job):
    our, his, spec, seeds = job
    rs = [fight(our, his, spec, s) for s in range(seeds)]
    return tuple(statistics.mean(r[k] for r in rs) for k in ("first", "kill", "parried", "sends"))


def fights(specs, seeds=60):
    """specs: [(name, our old rule, spec)]. -> {(name, rule, his): (first, kill, parried, sends)}, on all cores."""
    from concurrent.futures import ProcessPoolExecutor
    keys, jobs = [], []
    for name, old, spec in specs:
        for our in (old, "auto", "adaptive"):
            for his in FIGHT_HIS:
                keys.append((name, "old" if our == old else our, his))
                jobs.append((our, his, spec, seeds))
    with ProcessPoolExecutor(min(8, os.cpu_count() or 1)) as ex:
        return dict(zip(keys, ex.map(_fight_cell, jobs, chunksize=2)))


def fights_text(seeds=60):
    """The table of --fights: today's rule against "adaptive", per opponent and per class route."""
    base = {"d": 7.9, "blades": 2, "clock": 1.96}       # OURS: Arcturus, Runewarden DWC, 2026-12-16
    groups = {}
    for key, limbs in class_routes().items():
        groups.setdefault((tuple(limbs), today(key)), []).append(key)
    specs, o = [], []
    for shut in (0.0, 0.25, 0.5):
        for (limbs, old), keys in groups.items():
            specs.append((("route", keys[0], shut), old, dict(base, route=list(limbs), assumed=list(limbs), shut=shut)))
        specs.append((("route", "WRONG ROUTE (torso, arms)", shut), "stand",
                      dict(base, route=["torso", "left arm", "right arm"], assumed=["head", "left leg", "right leg"], shut=shut)))
    res = fights(specs, seeds)
    o.append("MODEL. d 7.9%% x 2 blades, his swing 1.96 s (OURS, one DWC fight), our balance %.1f s (OURS), restoration %.0f s. Swings "
             "to the first prepped limb / to every route limb broken at once (%d = never in the run). %d seeds." % (SLOT_S, HEAL_S, FIGHT_CAP, seeds))
    for shut in (0.0, 0.25, 0.5):
        o.append("")
        o.append("PARRY SHUT ON %d%% OF HIS SWINGS, mean of all class routes" % (100 * shut))
        o.append("  %-12s%20s%20s%20s" % ("his", "old", "auto", "adaptive"))
        for his in FIGHT_HIS:
            row = "  %-12s" % his
            for our in ("old", "auto", "adaptive"):
                c = [v for (n, u, h), v in res.items() if n[2] == shut and n[1][:5] != "WRONG" and u == our and h == his]
                row += "%7.1f /%4.0f /%3.0f%% " % (statistics.mean(x[0] for x in c), statistics.mean(x[1] for x in c),
                                                 100 * statistics.mean(x[2] for x in c))
            o.append(row)
        o.append("  %-46s%16s%16s   (worst opponent: first prep / kill)" % ("route (the classes)", "old", "adaptive"))
        names = {("route", ks[0], shut): "%s: %s" % ("+".join(x.replace("left ", "l").replace("right ", "r") for x in limbs), ", ".join(ks))
                 for (limbs, _), ks in groups.items()}
        names[("route", "WRONG ROUTE (torso, arms)", shut)] = "WRONG ROUTE: he preps torso and arms"
        for n, label in names.items():
            row = "  %-46s" % label[:46]
            for our in ("old", "adaptive"):
                c = [res[(n, our, h)] for h in FIGHT_HIS]
                row += "%9.1f /%5.0f" % (min(x[0] for x in c), min(x[1] for x in c))
            o.append(row)
    return "\n".join(o)


# --------------------------------------------------------------------------------------------------
# The spec from a log
# --------------------------------------------------------------------------------------------------
def spec_from_log(path, route=None, bypass=None):
    meta, rows = sc.read_log(path)
    swings = om.limb_swings(meta, rows)
    aimed = [s for s in swings if s["limb"]]
    pcts = [b["pct"] for s in aimed for b in s["blades"] if b["pct"]]
    per = [sum(1 for b in s["blades"] if b["limb"]) for s in aimed]
    gaps = [b["t"] - a["t"] for a, b in zip(aimed, aimed[1:]) if b["t"] - a["t"] <= 10.0]
    attacker = meta.get("attacked_by") or "unknown"
    if route:
        r, src = route, "--route"
    elif attacker in ROUTES:
        r, src = ROUTES[attacker]
    else:
        tg = om._count([s["limb"] for s in aimed])
        r = [l for l, n in sorted(tg.items(), key=lambda kv: -kv[1]) if n >= 0.1 * len(aimed)] or ["head"]
        src = "OURS: the limbs of 10% or more of his aimed swings in this log"
    blocked = [s for s in aimed if {"nausea", "paralysis"} & s["blades"][0]["affs"]]
    meas_bypass = round(len(blocked) / len(aimed), 3) if aimed else None
    spec = {"log": os.path.basename(path), "opponent": meta["opponent"], "attacker": attacker,
            "route": r, "route_source": src,
            "d": round(statistics.median(pcts), 2) if pcts else sc.DEFAULT_LAST_HIT,
            "d_source": "OURS median perceive %" if pcts else "ASSUMED 002 default 12.5",
            "blades": round(statistics.median(per)) if per else 2,
            "clock": round(statistics.median(gaps), 2) if gaps else None,
            "sequence": [s["limb"] for s in aimed if s["limb"] in r] or r,
            "response": om.limb_response(swings),
            "bypass": bypass if bypass is not None else (meas_bypass or 0.3),
            "bypass_source": "--bypass" if bypass is not None else ("OURS: his aimed swings with nausea or paralysis on us" if meas_bypass else "ASSUMED 0.3"),
            "measured_blocked": meas_bypass}
    return spec


def default_spec(route=None):
    r = route or ROUTES["Runewarden"][0]
    return {"log": None, "opponent": None, "attacker": "Runewarden", "route": r, "route_source": "ROUTES Runewarden",
            "d": sc.DEFAULT_LAST_HIT, "d_source": "ASSUMED 002 default 12.5", "blades": 2, "clock": None,
            "sequence": r, "response": None, "bypass": 0.3, "bypass_source": "ASSUMED 0.3", "measured_blocked": None}


def spec_line(spec):
    clk = spec.get("clock")
    return (f"log {spec.get('log') or 'none'} | his class {spec.get('attacker')} | his route {', '.join(spec['route'])} "
            f"({spec.get('route_source', '-')}) | our assumed route {', '.join(spec.get('assumed') or spec['route'])} | "
            f"d={spec['d']}% ({spec.get('d_source', '-')}) x {spec['blades']} blade(s) per swing | clock "
            f"{str(clk) + ' s' if clk else 'not measured (' + str(DEFAULT_CLOCK) + ' s ASSUMED)'} | lag {spec.get('lag', 0)} swing(s)")


def report(spec, tab, seeds, sw=None, title="PARRY SIM"):
    o = [f"{title}: {spec_line(spec)}"]
    ours = [x for x in OUR if any(k[0] == x for k in tab)]
    hiss = [h for h in HIS if any(k[1] == h for k in tab)]
    o.append(f"  cell = his swings to the FIRST route limb one hit from break: mean / p10 / min over seeds ({seeds} seeds; k look3: "
             f"{max(1, seeds // 4)}). min = the luckiest seed for him; p10 = 1 seed in 10 is at or below it")
    o.append("  " + f"{'his':<12}" + "".join(f"{x:>17}" for x in ours))
    for h in hiss:
        o.append("  " + f"{h:<12}" + "".join(f"{tab[(x, h)]['first_mean']:>7.1f} /{tab[(x, h)]['first_p10']:>4.0f} /{tab[(x, h)]['first_min']:>3}" for x in ours))
    react = [h for h in REACTING if h in hiss]
    if react:
        o.append("  " + f"{'REACTING min':<12}" + "".join(f"{min(tab[(x, h)]['first_mean'] for h in react):>7.1f} /{min(tab[(x, h)]['first_p10'] for h in react):>4.0f} /{min(tab[(x, h)]['first_min'] for h in react):>3}" for x in ours))
    o.append("  " + f"{'ALL min':<12}" + "".join(f"{min(tab[(x, h)]['first_mean'] for h in hiss):>7.1f} /{min(tab[(x, h)]['first_p10'] for h in hiss):>4.0f} /{min(tab[(x, h)]['first_min'] for h in hiss):>3}" for x in ours))
    o.append("  " + f"{'2nd limb min':<12}" + "".join(f"{min(tab[(x, h)]['second_mean'] for h in hiss):>7.1f} /{min(tab[(x, h)]['second_p10'] for h in hiss):>4.0f} /{min(tab[(x, h)]['second_min'] for h in hiss):>3}" for x in ours))
    o.append("  " + f"{'switches':<12}" + "".join(f"{statistics.mean(tab[(x, h)]['switches_mean'] for h in hiss):>17.1f}" for x in ours))
    floor = math.ceil((math.ceil(100 / spec["d"]) - 1) / spec["blades"])
    o.append(f"  no parry at all: {floor} swings (ceil((ceil(100/{spec['d']}) - 1) / {spec['blades']}))")
    if sw:
        shares = sorted({p for p, _ in sw})
        o.append("  PARRY SHUT (nausea, paralysis): his greedy policy (e), mean swings to the first prep, by the share of his swings with the parry shut")
        o.append("  " + f"{'ours':<8}" + "".join(f"{p:>9.2f}" for p in shares))
        for our in OUR:
            o.append("  " + f"{our:<8}" + "".join(f"{sw[(p, our)]:>9.1f}" for p in shares))
    return "\n".join(o)


def learn_text(paths, name=None):
    o = []
    for p in paths:
        with open(p, encoding="utf-8", errors="replace") as f:
            lines = f.readlines()
        if lines and lines[0].startswith("# LEVI fight log"):
            meta, rows = om.parse_log(lines)
            sw = om.limb_swings(meta, rows)
        else:
            sw = om.limb_swings_text(lines, name)
        r = om.limb_response(sw)
        o.append(f"== {os.path.basename(p)}: {r['aimed_swings']} aimed swings, {r['unaimed_swings']} unaimed; targets {r['targets']}")
        for k in ("parried", "hit", "bypassed"):
            d = r["after"][k]
            if d["n"]:
                o.append(f"   after {k:<8} n={d['n']:<3} same {d['same_p']}, mirror {d['mirror_p']}, other {d['other_p']}")
        o.append(f"   next aimed swing at the limb parried then: {r['into_parry']['at_parry']} of {r['into_parry']['n']}")
    return "\n".join(o)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("logs", nargs="*")
    ap.add_argument("--seeds", type=int, default=200)
    ap.add_argument("--bypass", type=float, default=None, help="share of his swings with our parry shut, policy (e)")
    ap.add_argument("--route", default=None, help="comma-separated route limbs")
    ap.add_argument("--learn", action="store_true", help="print his response to our parry for each log (any format)")
    ap.add_argument("--name", default=None, help="the attacker's name, for a log of another player")
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--lag", type=float, default=None,
                    help="swings until a new parry holds (fractional: a chance of one more). Default: the measured median"
                         " lag, %.2f s, in swings of his clock" % PARRY_LAG_S)
    ap.add_argument("--scenarios", action="store_true",
                    help="also no lag, the measured p90 lag (%.2f s), lag 1 swing and two wrong routes" % PARRY_LAG_P90_S)
    ap.add_argument("--fights", action="store_true", help="whole limb fights: the old rule against adaptive, per opponent and class route")
    a = ap.parse_args(argv)
    if a.fights:
        print(fights_text(min(a.seeds, 60)))
        return 0
    route = [x.strip() for x in a.route.split(",")] if a.route else None
    if route and any(l not in LIMBS for l in route):
        ap.error(f"--route: each limb must be one of {', '.join(LIMBS)}")
    if a.learn:
        print(learn_text(a.logs, a.name))
        return 0
    specs = [spec_from_log(p, route, a.bypass) for p in a.logs] or [default_spec(route)]
    for spec in specs:
        clk = spec.get("clock") or DEFAULT_CLOCK
        spec["lag"] = a.lag if a.lag is not None else round(PARRY_LAG_S / clk, 3)
        tab = table(spec, a.seeds)
        sw = sweep(spec, a.seeds)
        extra = []
        if a.scenarios:
            for title, sp in (("NO LAG", dict(spec, lag=0.0)),
                              (f"LAG p90 {PARRY_LAG_P90_S} s ({round(PARRY_LAG_P90_S / clk, 2)} swing)",
                               dict(spec, lag=round(PARRY_LAG_P90_S / clk, 3))),
                              ("LAG 1 SWING", dict(spec, lag=1.0)),
                              ("WRONG ROUTE: he preps torso and arms", dict(spec, route=["torso", "left arm", "right arm"], assumed=spec["route"], sequence=None)),
                              ("WRONG ROUTE: he preps all six (Tekura)", dict(spec, route=list(LIMBS), assumed=spec["route"], sequence=None))):
                extra.append((title, sp, table(sp, a.seeds, hiss=REACTING + ["c rotator", "d random", "h feint", "i hammer"])))
        if a.json:
            print(json.dumps({"spec": {k: v for k, v in spec.items() if k != "response"},
                              "table": {f"{o}|{h}": v for (o, h), v in tab.items()},
                              "scenarios": {t: {f"{o}|{h}": v for (o, h), v in tb.items()} for t, _, tb in extra}}, indent=1))
        else:
            print(report(spec, tab, a.seeds, sw))
            for title, sp, tb in extra:
                print()
                print(report(sp, tb, a.seeds, title=title))
    return 0


if __name__ == "__main__":
    sys.exit(main())
