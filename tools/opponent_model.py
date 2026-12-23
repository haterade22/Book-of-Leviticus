#!/usr/bin/env python3
"""Opponent model (stage 1a): learn how an opponent cures and attacks from our fight logs, offline,
and score affliction picks against that model in a small replay simulator.

    python -B tools/opponent_model.py <log> [<log> ...] [--json] [--seeds N] [--horizon S] [--gaps]

The model has three layers. Nothing in it names a player or tunes to one class.

1. UNIVERSAL: what every adventurer can do. The cure channels and their blockers are read from
   `kb/afflictions/cure-channels.md` (the "Blocked by" column); what each cure removes from the
   game's own table `kb/afflictions/afflictions.json` (`cure_options`, AFFLICTION SHOW); the clocks
   from `kb/mechanics/clocks.json` (POOLED, many loggers). The third-person cure lines are the
   patterns of our triggers (UNIVERSAL_LINES cites each file).
2. CLASS: what his class can do, read from `kb/afflictions/class-cures.md` (the active and passive
   tables: cures, blocker, line), the class -> skill map from the headings of `kb/classes/<class>.md`,
   balance from `kb/classes/abadmin.json`, lockouts from `kb/mechanics/clocks.json` or a cooldown the
   class-cures row states. A missing value stays missing and is listed by `--gaps`.
3. LEARNED: per opponent name (all logs given for that name pooled): pairwise cure-order votes,
   clocks, lives, which class cures he really uses, and what his attacks carry. The PRIOR order is
   `ataxia_defaultCuringPrios` (`kb/afflictions/catalog.md`, column "PvP prio"); the server's own
   untouched default is not captured in kb (a gap).

Our side is a Delivery (afflictions per action, action clock, what it can give now). The Apostate
DEADEYES delivery ships first; SimpleDelivery is the plug for other classes.

Sources in the output: OURS (these logs), BASE (AB/ABADMIN base value), POOLED (clocks.json),
STATED (a value a kb page states), ASSUMED (a parameter of this model), MODEL (simulated).
"""
import argparse
import copy
import glob
import json
import os
import random
import re
import statistics
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KB = os.path.join(ROOT, "kb")
P_AFF_JSON = os.path.join(KB, "afflictions", "afflictions.json")
P_CATALOG = os.path.join(KB, "afflictions", "catalog.md")
P_CHANNELS = os.path.join(KB, "afflictions", "cure-channels.md")
P_CLASS_CURES = os.path.join(KB, "afflictions", "class-cures.md")
P_CLOCKS = os.path.join(KB, "mechanics", "clocks.json")
P_ABADMIN = os.path.join(KB, "classes", "abadmin.json")
P_ABILITIES = os.path.join(KB, "classes", "abilities.json")
P_CLASSDIR = os.path.join(KB, "classes")
P_CORPUS = os.path.join(KB, "sim", "corpus.json")   # the fight corpus (tools/fight_corpus.py)
P_GROUPS = os.path.join(ROOT, "src_new", "scripts", "_groups.yaml")
P_SERPENT = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "levi_scripts", "serpent", "002_Serpent_Offense.lua")
P_PARIAH = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "ataxia", "007_Pariah_things.lua")

# Lock sets (kb/afflictions/locks.md; the same sets as apostate.getLocks, 015_CC_Apostate.lua:272-276).
LOCKS = (("softlock", ("asthma", "anorexia", "slickness")),
         ("hardlock", ("asthma", "anorexia", "slickness", "impatience")),
         ("truelock", ("asthma", "anorexia", "slickness", "impatience", "paralysis")))
LOCK_AFFS = set(LOCKS[2][1])

# The universal channels: channel -> (row title in cure-channels.md, clocks.json key).
UNIVERSAL = {"eat": ("Eat", "eat"), "apply": ("Apply", "salve_short"), "smoke": ("Smoke", "smoke"),
             "sip": ("Sip", "sip"), "focus": ("Focus", "focus"), "tree": ("Tree", "tree")}
# The third-person lines of the universal channels: the patterns of our triggers.
UNIVERSAL_LINES = [
    ("eat", r"^{T} eats (?:a |an |some )?(.+?)\.$", "src_new/triggers/.../herbs/005_Bloodroot_TEST.lua and herbs/*"),
    # Any pipe: "his pipe", "faes pipe", "an enamel bubble pipe", "a stitched corpse-head pipe" (all in kb/raw/logs;
    # the lesson of v4.7.415, every pipe).
    ("smoke", r"^{T} takes a long drag off .+ pipe\.$", "src_new/triggers/.../leviticus/278_Lost_Asthma.lua"),
    ("smoke", r"^A great gurgling sound is heard as {T} takes a long drag", "src_new/triggers/.../curing_bals/009_Ataxia_Rebounding.lua"),
    ("tree", r"^{T} touches a tree of life tattoo\.$", "src_new/triggers/.../leviticus/389_Tree(U).lua"),
    ("focus", r"^A look of extreme focus crosses the face of {T}\.$", "src_new/triggers/.../leviticus/398_Focus_(UNK).lua"),
    ("apply", r"^{T} takes some salve from a vial and rubs it on \w+ (\w+)\.$", "src_new/triggers/.../limb/003_limb_salve.lua"),
    ("sip", r"^{T} takes a drink from (?:a |an )?(.+?)\.$", "src_new/triggers/.../leviticus/394_Sipped_Something.lua"),
]
# Choices that are the opponent's priority give order votes. Tree and passives are random
# (cure-channels.md:24, "one random affliction"; class-cures.md, "Passive cures").
ORDER_CHANNELS = {"eat", "smoke", "apply", "focus"}
# Channels whose ONE item (a herb, a pipe) takes one of its held afflictions at RANDOM: his priority picks
# the item, not what it cures (kb/afflictions/README.md, section 3; kb/CONFLICTS.md #107). So a cure that
# took A while B, of the same item, was on is no order vote: it is a DRAW, counted in `draws`. The CHOICE of
# item is his order: an eat with one candidate while an affliction of another herb was on votes (`beaten`),
# and a smoke whose cure was the only held one of its pipe votes over the held ones of the OTHER pipe. The
# smoke line does not name the pipe (curable("smoke") holds both), so the pipe is read from the affliction
# (CureMap.pipes: elm/cinnabar, valerian/realgar).
#   eat: SOURCE, OURS (tools/cure_random_measure.py: ferrum over lethargy + nausea, nausea 17, lethargy 14).
#   smoke: ASSUMED like eat inside one pipe; our own records never held two of one pipe's afflictions at a smoke.
# Apply still votes within its spot: in our own records a salve took the same affliction each time (OURS:
# mending to legs, both broken, the left 76 of 76; UNVERIFIED for the spots here, the rows are limb mending and
# epidermal to the head). Focus: no evidence either way, unchanged.
RANDOM_WITHIN = {"eat", "smoke"}

# Our defences and the lines that show one denied him an attack. `own` = the line is his action
# itself (a raze spends the blade); otherwise it attaches to the attack line before it.
DEFENCE_LINES = [
    ("rebounding", r"^{T} razes your aura of rebounding", True),
    ("rebounding", r"^The attack rebounds back onto {T}!$", False),
    ("shield", r"^{T} razes your magical shield", True),
    ("shield", r"^{T}'s attack rebounds off your magical shield\.$", False),
    ("parry", r"^You parry the attack with a deft manoeuvre\.$", False),
    ("held shield", r"^Your shield completely absorbs the damage\.$", False),
]
DEF_GMCP = {"rebounding": "rebounding", "shield": "shield"}   # +def/-def names, for uptime
# Afflictions that stop his attack (afflictions.json descriptions: paralysis "preventing active
# physical movements", a broken arm "prevents you from using that arm"; prone: the maintainer).
ATTACK_BLOCKERS = {"paralysis": 1.0, "prone": 1.0, "brokenleftarm": 0.5, "brokenrightarm": 0.5}

ASSUMPTIONS = [
    "We see his afflictions perfectly (the policies read the simulated truth, not our tracker).",
    "Our action lands all its afflictions at once, at the delivery clock; in a DEADEYES curse 1 "
    "applies first (this decides what SICKEN gives). No shield, rebounding, curseward, mana or "
    "clumsy failure; his attacks, damage and our own curing are not simulated.",
    "He cures SSC-like: each channel fires as soon as it is ready, not blocked, and something it "
    "cures has been on him `react` s; apply/focus take the top of his order (learned votes, then the "
    "prior ataxia_defaultCuringPrios); in eat and smoke the top of his order picks the herb or pipe, "
    "which takes one of its held afflictions at random (kb/CONFLICTS.md #107; the model-aware look-ahead "
    "takes the top one).",
    "Random cures (tree, random class cures, passives) pick uniformly with a seeded generator; "
    "passives take voyria first. Each cure fires whenever it is ready and has something to cure.",
    "A clock is OURS when the log shows it (busy median for eat/smoke, smallest gap = lower bound "
    "of a lockout otherwise), else POOLED/STATED; an unknown lockout uses the BASE balance cost "
    "as a lower bound (so he cures as fast as the data allows).",
    "A class cure the logs never show in 30 s or more of opportunity is learned as unused and left "
    "out; one with less evidence stays in (the prior).",
    "No affliction wears off; nothing else acts (no other attacker, no illusions, no flight).",
]


def _read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def _md_tables(text, heading_re):
    """Rows (list of cells) of the first table under the heading matching heading_re."""
    lines = text.splitlines()
    out, inside, started = [], False, False
    for line in lines:
        if line.startswith("#"):
            if inside and started:
                break
            inside = bool(re.search(heading_re, line))
            continue
        if inside and line.startswith("|"):
            started = True
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if set("".join(cells)) <= set("-: "):
                continue
            out.append(cells)
        elif inside and started and not line.strip():
            break
    return out


# ------------------------------------------------------------------------------------------------
# Layer 1: universal
# ------------------------------------------------------------------------------------------------
class CureMap:
    """The game's cure table (afflictions.json) and the prior priority (catalog.md, PvP prio)."""

    def __init__(self, aff_json=P_AFF_JSON, catalog=P_CATALOG):
        data = json.loads(_read(aff_json))
        self.eat, self.apply, self.sip, self.pipes = {}, {}, {}, {}
        self.smoke, self.focus, self.norandom, self.known = set(), set(), set(), set()
        self.afflicted_msg = {}
        for key, rec in data.items():
            if rec.get("alias_of"):
                continue
            self.known.add(key)
            # The line in force and any older one (afflictions.json `older_msgs`): a log keeps the line of its day.
            for msg in [rec.get("afflicted_msg")] + (rec.get("older_msgs") or {}).get("afflicted_msg", []):
                if msg and msg != "none":
                    self.afflicted_msg.setdefault(msg.strip(), key)
            if (rec.get("flags") or {}).get("NoRandomCure"):
                self.norandom.add(key)
            for opt in rec.get("cure_options") or []:
                for o in opt:
                    w = o.split()
                    if not w:
                        continue
                    if w[0] == "eat" and len(w) > 1:
                        self.eat.setdefault(w[1], set()).add(key)
                    elif w[0] == "smoke":
                        self.smoke.add(key)
                        if len(w) > 1:
                            self.pipes.setdefault(w[1], set()).add(key)
                    elif w[0] == "apply":
                        self.apply.setdefault(w[3] if len(w) >= 4 and w[2] == "to" else "any", set()).add(key)
                    elif w[0] == "focus":
                        self.focus.add(key)
                    elif w[0] == "sip" and len(w) > 1:
                        self.sip.setdefault(w[1], set()).add(key)
        self.eat_all = set().union(*self.eat.values()) if self.eat else set()
        self.random_pool = self.known - self.norandom
        self.prio = {}
        if os.path.exists(catalog):
            for line in _read(catalog).splitlines():
                cells = [c.strip() for c in line.strip().strip("|").split("|")]
                if len(cells) >= 8:
                    m = re.fullmatch(r"`(\w+)`", cells[5])
                    if m and cells[7].isdigit():
                        self.prio[m.group(1)] = int(cells[7])

    def eat_item(self, text):
        words = re.findall(r"[a-z]+", (text or "").lower())
        if "prickly" in words or ("ash" in words and "potash" not in words):
            return "ash" if "ash" in self.eat else None
        return next((w for w in words if w in self.eat), None)

    def curable(self, channel, item=None):
        if channel == "eat":
            return set(self.eat.get(item, ()))
        if channel == "smoke":
            return set(self.smoke)
        if channel == "apply":
            # "torso" is its own spot (APPLY HEALTH TO TORSO: crackedribs, grievouswounds; afflictions.json), not body.
            loc = {"skin": "any"}.get(item, item)
            return set(self.apply.get(loc, ())) | set(self.apply.get("any", ()))
        if channel == "focus":
            return set(self.focus)
        if channel == "sip":
            return set().union(*[v for k, v in self.sip.items() if item and k in item]) if item else set()
        if channel == "tree":
            return set(self.random_pool)
        return set()


def load_clocks(path=P_CLOCKS):
    if not os.path.exists(path):
        return {}
    data = json.loads(_read(path)).get("clocks", {})
    return {k: v.get("stats", {}) for k, v in data.items()}


def corpus_react(path=P_CORPUS):
    """His landing-to-eat time when his own logs give fewer than 3: the fight corpus's median over the OPPONENTS in our
    recordings (kb/sim/corpus.json derived.react.pooled; the loggers' own scripted curing is not pooled; eats under the
    lens's min_s are dropped), measured by this file's own Learner. A MODEL value with its n. ASSUMED 0.2 only when the
    corpus is missing or holds fewer than its min_n values."""
    try:
        d = json.loads(_read(path))["derived"]["react"]
        st = d["pooled"]
        if st.get("n", 0) >= d.get("min_n", 3):
            return (st["median"], f"MODEL corpus opponent eat landing->cure median n={st['n']} (kb/sim/corpus.json)")
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return (0.2, "ASSUMED")


def load_universal(cmap, clocks, channels_md=P_CHANNELS):
    """channel -> {blocker, clock (value, source), curable}."""
    rows = _md_tables(_read(channels_md), r"Cure channels|channels") if os.path.exists(channels_md) else []
    by_title = {}
    for cells in rows:
        if len(cells) >= 4:
            m = re.match(r"\*\*(\w+)\*\*", cells[0])
            if m:
                by_title[m.group(1)] = cells
    U = {}
    for ch, (title, ckey) in UNIVERSAL.items():
        cells = by_title.get(title)
        blocker = None
        if cells:
            m = re.search(r"\*\*(\w+)\*\*", cells[3])
            if m and m.group(1) in cmap.known:
                blocker = m.group(1)
        st = clocks.get(ckey) or {}
        clock = (st["median"], f"POOLED clocks.json {ckey} median n={st.get('n')}") if st.get("median") else None
        U[ch] = {"blocker": blocker, "clock": clock, "source": f"cure-channels.md row {title}"}
    return U


# ------------------------------------------------------------------------------------------------
# Layer 2: class
# ------------------------------------------------------------------------------------------------
def load_class_skills(classdir=P_CLASSDIR):
    """class -> set(skill), from the headings of the generated kb/classes/<class>.md pages."""
    out = {}
    for path in sorted(glob.glob(os.path.join(classdir, "*.md"))):
        text = _read(path)
        m = re.match(r"# (\w[\w ]*?): skills and abilities", text)
        if not m:
            continue
        out[m.group(1)] = set(re.findall(r"^## (\w+) \(\d+ abilities\)", text, re.M))
    return out


def _classes_in(cell, class_skills):
    skills = {}
    for c, sk in class_skills.items():
        for s in sk:
            skills.setdefault(s, set()).add(c)
    out = set()
    for tok in re.split(r"[,()/]|\band\b", cell):
        tok = tok.strip()
        if not tok:
            continue
        words = re.findall(r"[A-Za-z]+", tok)
        hit = {w for w in words if w in class_skills}
        if hit:
            out |= hit
            continue
        sk = set().union(*[skills[w] for w in words if w in skills]) if any(w in skills for w in words) else set()
        if sk:
            out |= sk
            continue
        if re.fullmatch(r"[A-Z][a-z]+(?: Lord)?", tok) and tok not in ("Knights", "HELP"):
            out.add(tok)
    return out


# A pronoun of the player in a line is ONE WORD, whatever it is (the maintainer, 2026-12-17: "There are he, she and they,
# but we should just regex them to capture it not matter the sex?"). Captured: he, she, his, her; the game documents fae,
# faen, faes ("SAY I AM FAE - change your pronouns to fae, faen, faes.", kb/raw; "faes pipe" in our logs); they is the
# maintainer's word, no line of it captured. A line of class-cures.md is written with he/his/him/her; the real line holds
# his pronoun ("A look of relief comes over Akri as she grows less pale.", kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt
# :2599). Until 2026-12-17 only his/her/its/him were spelled out, never he or she (review of ov-int, HIGH 2). The words
# around the slot stay literal, so the line is still specific. The verb right after a subject slot takes either number
# ("he grows" / "they grow", "he has" / "they have": UNCAPTURED for they): VERB_S and HAVE, written so that the same text
# is a Lua pattern too (tools/opponent_live_data.py copies them).
PRONOUN = r"\w+"
PRONOUN_WORDS = ("he", "she", "they", "his", "her", "their", "him", "them")
SUBJECT_WORDS = ("he", "she", "they")
VERB_S = "?"                 # after a verb's final s: grows?
HAVE = "ha[sv]e?"            # has, have


def _line_regex(cell):
    m = re.search(r'"([^"]+)"', cell)
    if not m:
        return None
    s = m.group(1)
    prefix = s.endswith("...")
    s = s.rstrip(".").rstrip() if prefix else s
    # "its" is not a slot: in a cell it belongs to a thing ("The globe of light illuminates X with its brilliance.").
    parts = re.split(r"\b(X|" + "|".join(PRONOUN_WORDS) + r")\b", s)
    rx, subject = "", False
    for p in parts:
        if p == "X":
            rx += "{T}"
        elif p in PRONOUN_WORDS:
            rx += PRONOUN
        else:
            verb = re.match(r"^( )([a-z]+)(.*)$", p, re.S) if subject else None
            if verb and verb.group(2) == "has":
                rx += re.escape(verb.group(1)) + HAVE + re.escape(verb.group(3))
            elif verb and verb.group(2).endswith("s"):
                rx += re.escape(verb.group(1) + verb.group(2)) + VERB_S + re.escape(verb.group(3))
            else:
                rx += re.escape(p)
        subject = p in SUBJECT_WORDS
    return "^" + rx + ("" if prefix else "$")


def load_class_layer(cmap, clocks, class_skills, class_cures_md=P_CLASS_CURES, abadmin=P_ABADMIN):
    """A list of class cures, each generated from a row of class-cures.md."""
    text = _read(class_cures_md)
    ab = json.loads(_read(abadmin))["abilities"] if os.path.exists(abadmin) else []
    passive_head = re.search(r"^## Passive cures \(([^)]*)\)", text, re.M)
    passive_note = passive_head.group(1) if passive_head else ""
    pm = re.search(r"about every (\d+)\s*s", passive_note)
    passive_every = (float(pm.group(1)), "STATED class-cures.md 'Passive cures' heading") if pm else None
    passive_first = re.findall(r"(\w+) first", passive_note)
    rows = []

    def balance_of(name, classes):
        skills = set().union(*[class_skills.get(c, set()) for c in classes]) if classes else set()
        hits = [r for r in ab if r["ability"].lower() == name.lower() and r.get("seconds")
                and (not skills or r["skill"] in skills)]
        if not hits:
            return None
        r = min(hits, key=lambda r: r["seconds"])
        return (r["seconds"], f"BASE abadmin.json id {r['id']} ({r['skill']} {r['ability']}: {r['cooldown']})")

    for kind, head in (("active", r"^## Active cures"), ("passive", r"^## Passive cures")):
        for cells in _md_tables(text, head)[1:]:
            if kind == "active" and len(cells) < 7:
                continue
            if kind == "passive" and len(cells) < 5:
                continue
            classes = _classes_in(cells[0], class_skills)
            bare = re.split(r"\s*[;,:.]", re.sub(r"\s*\(.*?\)", "", cells[1]))[0]
            names = [n.strip() for n in bare.split("/") if n.strip()]
            name = names[0] if names else cells[1]
            row = {"kind": kind, "classes": sorted(classes), "class_cell": cells[0], "name": name,
                   "names": names, "specific": [], "first": [], "random": 0, "all": False,
                   "blockers": [], "block_mode": "any", "block_groups": [], "blocker_known": True,
                   "line": _line_regex(cells[4] if kind == "active" else cells[2]),
                   "cooldown": None, "balance": None, "confidence": cells[-1][:60]}
            if kind == "active":
                cures, blk = cells[2], cells[3]
                bold = [w for b in re.findall(r"\*\*(.+?)\*\*", cures) for w in re.findall(r"\w+", b)]
                row["all"] = "all" in bold
                row["specific"] = [w for w in bold if w in cmap.known]
                row["first"] = [w for w in re.findall(r"(\w+) first", cures) if w in cmap.known]
                m = re.search(r"(\d+) affs?", cures) or re.search(r"^(\d+)\b", cures)
                if m:
                    row["random"] = int(m.group(1))
                elif not row["specific"] and not row["all"]:
                    row["random"] = 1
                pool = re.search(r"an? (\w+) affliction", cures)
                row["pool"] = sorted(cmap.eat.get(pool.group(1), ())) if pool and pool.group(1) in cmap.eat else None
                # "otherwise a mental" (Expunge): the mental afflictions, which are what FOCUS cures (cure_options).
                if row["pool"] is None and re.search(r"\ba mental\b", cures):
                    row["pool"] = sorted(cmap.focus)
                # A clause about the boost only ("the boost is also blocked by prone", Accelerate) does not block the cure.
                blk_cure = ";".join(c for c in blk.split(";") if "boost" not in c.lower())
                bold = re.findall(r"\*\*(.+?)\*\*", blk_cure)
                bwords = [w for b in bold for w in re.findall(r"\w+", b)]
                # A bold phrase that is one affliction spelled in words ("a **mangled head**" = mangledhead).
                joined = [re.sub(r"\W", "", b).lower() for b in bold]
                row["blockers"] = []
                for w in bwords + joined:
                    if w in cmap.known and w not in row["blockers"]:
                        row["blockers"].append(w)
                row["block_mode"] = "all" if "together" in blk.lower() else "any"
                # "**both** arms broken" (Bloodboil): blocked only while both are on, beside the other blockers.
                row["block_groups"] = [["brokenleft" + m.group(1), "brokenright" + m.group(1)]
                                       for m in re.finditer(r"\*\*both\*\* (arm|leg)s broken", blk_cure)
                                       if "brokenleft" + m.group(1) in cmap.known]
                row["blocker_known"] = bool(row["blockers"]) or "nothing" in bwords
                cd = re.search(r"(\d+(?:\.\d+)?) s cooldown", cures)
                ck = clocks.get(name.lower())
                if ck and ck.get("median"):
                    row["cooldown"] = (ck["median"], f"POOLED clocks.json {name.lower()} median n={ck.get('n')}")
                elif cd:
                    row["cooldown"] = (float(cd.group(1)), "STATED class-cures.md row")
                row["balance"] = balance_of(name, classes)
            else:
                row["random"] = 1
                row["first"] = [w for w in passive_first if w in cmap.known]
                ck = clocks.get(name.lower())
                if ck and ck.get("median"):
                    row["cooldown"] = (ck["median"], f"POOLED clocks.json {name.lower()} median n={ck.get('n')}")
                else:
                    row["cooldown"] = passive_every
                row["blocker_known"] = False
            rows.append(row)
    return rows


def row_blocked(r, held):
    """Is this class cure blocked while `held` is on? Any blocker ("any"), all of them ("all", "together"), or all of one
    group (both arms broken)."""
    bl = r.get("blockers") or []
    if bl:
        hit = [b in held for b in bl]
        if all(hit) if r.get("block_mode") == "all" else any(hit):
            return True
    return any(g and all(b in held for b in g) for g in r.get("block_groups") or [])


# Names the class detector gives that the class-cure table files under their class (a Monk's two specs).
CLASS_ALIAS = {"Shikudo": "Monk", "Tekura": "Monk"}


def class_lock_table(path=P_GROUPS):
    """getLockingAffliction's table, read from our code (src_new/scripts/_groups.yaml:322-327)."""
    if not os.path.exists(path):
        return {}
    raw = _read(path)
    i = raw.find("function getLockingAffliction")
    seg = raw[i:i + 4000] if i >= 0 else ""
    seg = re.sub(r"\\\n\s*\\?", "", seg).replace("\\t", " ").replace("\\n", " ")
    return {c: (a, cu) for c, a, cu in re.findall(r'(\w+)\s*=\s*\{\\?"(\w+)\\?",\s*\\?"(\w+)\\?"\}', seg)}


def data_gaps(class_rows, universal):
    """Each value the kb does not have, and who can answer it."""
    gaps = []
    for ch, u in universal.items():
        if u["clock"] is None:
            gaps.append({"layer": "universal", "class": "-", "ability": ch, "missing": "clock",
                         "who": "our logs (a recovery line); AB does not state recoveries"})
    gaps.append({"layer": "learned", "class": "-", "ability": "SSC priority list", "missing":
                 "the server's untouched default order (the prior is ataxia_defaultCuringPrios)",
                 "who": "the game: CURING PRIORITY LIST on a set that was never changed (CURING PRIORITY RESET "
                        "on a spare set; our 22 sets are full, server-side-curing.md)"})
    for r in class_rows:
        cls = ", ".join(r["classes"]) or r["class_cell"]
        if r["line"] is None:
            gaps.append({"layer": "class", "class": cls, "ability": r["name"], "missing": "third-person line",
                         "who": "a spar or another player's log only (AB shows our side)"})
        if r["kind"] == "active" and not r["blocker_known"]:
            gaps.append({"layer": "class", "class": cls, "ability": r["name"], "missing": "blocker",
                         "who": f"AB {r['name'].upper()} may state it; ABADMIN pre-check flags are not proof "
                                "(class-cures.md, 'The flags do not help here'); proof needs a spar"})
        if r["kind"] == "active" and r["cooldown"] is None:
            gaps.append({"layer": "class", "class": cls, "ability": r["name"], "missing": "lockout (reuse) time",
                         "who": "not in AB/ABADMIN (their cooldown is balance spent, class-cures.md:89); a spar, "
                                "or a log with two uses (OURS lower bound)"
                                + ("" if r["balance"] else "; its balance cost is missing too: ABADMIN answers that")})
        if r["kind"] == "passive" and (r["cooldown"] is None or r["cooldown"][1].startswith("STATED")):
            gaps.append({"layer": "class", "class": cls, "ability": r["name"], "missing": "measured tick interval",
                         "who": "our logs or a spar (only 'about every 10s' is stated)"})
    return gaps


# ------------------------------------------------------------------------------------------------
# The log
# ------------------------------------------------------------------------------------------------
ROW_RE = re.compile(r"^(\d\d):(\d\d):(\d\d)(?:\.(\d+))? (\S+) ?(.*)$")


def parse_log(lines):
    """-> (meta, rows); rows are (row_no, t_seconds, kind, text), row_no counted from 1."""
    meta = {"opponent": None, "our_class": None, "attacked_by": None, "result_class": None}
    rows, last, offset = [], None, 0.0
    for n, raw in enumerate(lines, 1):
        line = raw.rstrip("\r\n")
        if line.startswith("# result "):
            # The recorder's last rows since v4.7.737 (misc_scripts/026 F.stop): "# result W|L|? | name <ours> | oppclass <class>",
            # the class detector's belief at the end, else the player database's. "?" is none.
            m = re.search(r"\| oppclass ([^|]+?)\s*$", line)  # the whole name, two words too (review 740, B-6)
            if m and meta["result_class"] is None and m.group(1) != "?":
                meta["result_class"] = m.group(1)
            continue
        if line.startswith("#"):
            for key, pat in (("opponent", r"\| opponent (\w+)"), ("our_class", r"\| our class (\w+)"),
                             ("attacked_by", r"\| attacked by (\w+)")):
                m = re.search(pat, line)
                if m and meta[key] is None:
                    meta[key] = m.group(1)
            continue
        m = ROW_RE.match(line)
        if not m:
            continue
        hh, mm, ss, frac, kind, text = m.groups()
        t = int(hh) * 3600 + int(mm) * 60 + int(ss) + (float("0." + frac) if frac else 0.0) + offset
        if last is not None and t < last - 43200:
            offset += 86400.0
            t += 86400.0
        last = t
        rows.append((n, t, kind, text))
    return meta, rows


def _compile(template, name):
    return re.compile(template.replace("{T}", re.escape(name)))


def detect_class(meta, rows, class_rows, class_skills):
    """The header's 'attacked by', else the classes whose class-cure lines the log shows."""
    ab = CLASS_ALIAS.get(meta.get("attacked_by"), meta.get("attacked_by"))
    if ab in class_skills or any(ab in r["classes"] for r in class_rows):
        return meta["attacked_by"], "header"
    name = meta["opponent"]
    cands = None
    pats = [(r, _compile(r["line"], name)) for r in class_rows if r["line"] and r["classes"]]
    for _, _, kind, text in rows:
        if kind != "|":
            continue
        for r, p in pats:
            if p.match(text):
                cands = set(r["classes"]) if cands is None else cands & set(r["classes"])
    if cands and len(cands) == 1:
        return next(iter(cands)), "class-cure lines"
    # Last: the recorder's own result row (a belief of the class detector or the player database, no game line). The Veera
    # spars of 2026-12-17 had no class for two of three fights without it: the header said "our attack" and she used no
    # class cure.
    # Only a class the cure lines know, and, when the lines left several candidates, one of them (review 740, B-6): a stale
    # class from the player database must not name a class that the game's own lines exclude.
    rc = meta.get("result_class")
    rca = CLASS_ALIAS.get(rc, rc)
    if rc and (rca in class_skills or any(rca in r["classes"] for r in class_rows)) and (not cands or rca in cands or rc in cands):
        return rc, "result row"
    return None, ("candidates " + ",".join(sorted(cands)) if cands else "unknown")


def curse_pattern(name):
    return re.compile(rf"^Summoning up the curse of (\w+), you stare at {re.escape(name)}, giving \w+ the evil eye\.$")


def extract_events(meta, rows, cmap, class_rows, opp_class, delivery=None):
    name = meta["opponent"]
    upats = [(ch, _compile(tpl, name)) for ch, tpl, _ in UNIVERSAL_LINES]
    oc = CLASS_ALIAS.get(opp_class, opp_class)
    mine = [r for r in class_rows if r["line"] and (oc is None or oc in r["classes"])]
    cpats = [(r, _compile(r["line"], name)) for r in mine]
    gives, casts = delivery.gives(meta, rows) if delivery else ([], [])
    give_rows = {g["row"] for g in gives}
    cures, tars, blocks = [], [], []
    for row, t, kind, text in rows:
        if kind == "|":
            if row in give_rows:
                continue
            hit = False
            for r, p in cpats:
                if p.match(text):
                    cures.append({"row": row, "t": t, "type": "cure", "channel": "class:" + r["name"], "item": None, "spec": r})
                    hit = True
                    break
            if hit:
                continue
            for ch, p in upats:
                m = p.match(text)
                if m:
                    item = m.group(1) if m.groups() else None
                    if ch == "eat":
                        key = cmap.eat_item(item)
                        ch, item = (ch, key) if key else ("eat-other", item)
                    cures.append({"row": row, "t": t, "type": "cure", "channel": ch, "item": item})
                    break
        elif kind == "+tar":
            # One "tar afflicted" event can carry several afflictions, written space-separated on one row
            # (misc_scripts/026_Fight_Log.lua, onTarAfflicted): each is its own give.
            # His defences (curseward, rebounding, shield) reach the tracker too; they are no affliction he cures
            # (ataxia/014 DEFENCES, 2026-12-18).
            for k, aff in enumerate(text.split()):
                if aff not in ("curseward", "rebounding", "shield"):
                    tars.append({"row": row, "seq": k, "t": t, "type": "give", "aff": aff, "src": "tar"})
        elif kind == "!tar":
            # A block line took back the give of the hit line just before it (ataxia/017 ataxia_attackBlocked,
            # fight log row "!tar <kind> <afflictions>"): it never landed. The latest give of each, within the link.
            took = set(text.split()[1:])
            blocks.append((t, row, set(took)))
            for i in range(len(tars) - 1, -1, -1):
                if not took:
                    break
                if tars[i]["aff"] in took and tars[i]["row"] < row and t - tars[i]["t"] <= 1.0:
                    took.discard(tars[i]["aff"])
                    del tars[i]
    # The same take-back for the gives read from our own landing lines (a class delivery): a give the block line right
    # after it took back never landed (review LOW, 2026-12-17).
    for bt, brow, took in blocks:
        for i in range(len(gives) - 1, -1, -1):
            if not took:
                break
            a = gives[i].get("aff")
            # Only a give whose row comes BEFORE the block row (re-review N6: a later landing at the same time is real).
            if a in took and gives[i]["row"] < brow and 0 <= bt - gives[i]["t"] <= 1.0:
                took.discard(a)
                del gives[i]
    source = "lines" if gives else ("tar" if tars else "none")
    events = sorted((gives or tars) + cures, key=lambda e: (e["row"], e.get("seq", 0)))
    agree = None
    if gives:
        lt = {}
        for g in gives:
            lt.setdefault(g.get("aff") or curse_aff(g.get("curse"), ()), []).append(g["t"])
        hit = sum(1 for x in tars if any(abs(x["t"] - y) <= 0.05 for y in lt.get(x["aff"], ())))
        agree = {"tar_rows": len(tars), "match_a_curse_line": hit, "tracker_only": len(tars) - hit}
    return {"events": events, "casts": casts, "give_source": source, "tar_agreement": agree}


def _gives_from(rows, line_re, to_affs):
    """Gives from our own landing lines: line_re matches, to_affs(match, rows_before) -> affs."""
    gives, casts = [], []
    for i, (row, t, kind, text) in enumerate(rows):
        if kind != "|":
            continue
        m = line_re.match(text)
        if not m:
            continue
        affs = to_affs(m, rows, i)
        if affs is None:
            continue
        if not casts or t - casts[-1] > 0.05:
            casts.append(t)
        for k, a in enumerate(affs):
            gives.append({"row": row, "seq": k, "t": t, "type": "give", "src": "line", **a})
    return gives, casts


# ------------------------------------------------------------------------------------------------
# Learning (one pass, a belief of his afflictions)
# ------------------------------------------------------------------------------------------------
def pct(values, q):
    s = sorted(values)
    if not s:
        return None
    k = (len(s) - 1) * q
    lo, hi = int(k), min(int(k) + 1, len(s) - 1)
    return s[lo] + (s[hi] - s[lo]) * (k - lo)


def summary(values):
    if not values:
        return {"n": 0}
    return {"n": len(values), "min": round(min(values), 3), "p10": round(pct(values, 0.1), 3),
            "median": round(statistics.median(values), 3), "p90": round(pct(values, 0.9), 3),
            "mean": round(statistics.mean(values), 3)}


# SICKEN as the game does it live: manaleech first, then slickness (kb/classes/apostate.md:9).
CURSE_AFF = {"clumsy": "clumsiness", "plague": "voyria", "stupid": "stupidity", "dizzy": "dizziness",
             "vomiting": "nausea", "reckless": "recklessness", "breach": "curseward"}   # 015:905-906


def curse_aff(curse, on):
    if curse == "sicken":
        if "manaleech" not in on:
            return "manaleech"
        return "slickness" if "slickness" not in on else None
    return CURSE_AFF.get(curse, curse)


class Learner:
    """held[aff] = {t, row, status}: "on" (certain), "maybe" (in one open group: a cure that took
    exactly one of several), "tainted" (its group closed unresolved). A channel used while its
    blocker is held proves the blocker absent: that resolves a group, or (status "on") contradicts
    our belief, which is counted."""

    def __init__(self, cmap, universal, class_rows, react_margin=0.3, smoke_watch=3.0):
        self.cmap, self.U, self.R, self.W = cmap, universal, react_margin, smoke_watch
        self.class_rows = class_rows
        self.held, self.groups, self.next_gid = {}, {}, 1
        self.votes = {"strong": {}, "weak": {}}
        self.draws = {}            # channel -> {aff taken: n}, resolved cures inside one random item
        self.ambiguous, self.lives, self.violations, self.unexplained = [], [], [], []
        self.redundant = self.gives = 0
        self.watches, self.uses, self.removed_how = [], {}, {}
        self.busy_gaps = {"eat": [], "smoke": []}
        self.react = {"eat": [], "smoke": []}
        self.last_use, self.pending_busy = {}, {}
        self.opportunity = {r["name"]: 0.0 for r in class_rows}
        self.intervals = []        # (aff, t_land, t_off)
        self.t_last = None

    def vote(self, kind, ch, a, b, ev):
        v = self.votes[kind].setdefault(ch, {}).setdefault((a, b), {"n": 0, "rows": []})
        v["n"] += 1
        if len(v["rows"]) < 6:
            v["rows"].append(ev)

    def remove(self, aff, t, ch, how):
        h = self.held.pop(aff, None)
        if h is None:
            return
        if h["status"] != "tainted" and how in ("certain", "resolved", "weak"):
            self.lives.append({"aff": aff, "channel": ch, "life": round(t - h["t"], 3), "how": how})
            self.intervals.append((aff, h["t"], t))
        else:
            self.removed_how[how] = self.removed_how.get(how, 0) + 1

    def close_ambiguous(self, gid, why):
        g = self.groups.pop(gid, None)
        if g is None:
            return
        self.ambiguous.append({"channel": g["channel"], "item": g["item"], "row": g["row"],
                               "candidates": sorted(g["members"]), "why": why})
        for a in g["members"]:
            h = self.held.get(a)
            if h and h.get("gid") == gid:
                h["status"], h["gid"] = "tainted", None

    def resolve(self, gid, removed, proof_row, kind):
        g = self.groups.pop(gid, None)
        if g is None:
            return
        for a in g["members"]:
            h = self.held.get(a)
            if h and h.get("gid") == gid:
                h["gid"] = None
                if h["status"] == "maybe":
                    h["status"] = "on"
        if removed in self.held:
            self.remove(removed, g["t"], g["channel"], "resolved" if kind == "strong" else "weak")
        if g["channel"] in RANDOM_WITHIN:
            same = [m for m in g["cands"] if self.same_item(g["channel"], m, removed)]
            if len(same) >= 2:
                # A draw, not a vote. Not a cross-item vote either: the item was picked by the member of
                # highest priority, which need not be the one the draw took.
                d = self.draws.setdefault(g["channel"], {})
                d[removed] = d.get(removed, 0) + 1
            else:
                # The only held one of its item (a smoke over both pipes): his choice of pipe, an order vote
                # over the held ones of the other item.
                for b in g["clean_others"].get(removed, ()):
                    self.vote(kind, g["channel"], removed, b, [g["row"], proof_row])
                for b in g["beaten"]:
                    self.vote(kind, g["channel"], removed, b, [g["row"], proof_row])
        elif g["channel"] in ORDER_CHANNELS:
            for b in g["clean_others"].get(removed, ()):
                self.vote(kind, g["channel"], removed, b, [g["row"], proof_row])
            for b in g["beaten"]:
                self.vote(kind, g["channel"], removed, b, [g["row"], proof_row])

    def same_item(self, ch, a, b):
        """Do a and b fall to the same item of channel ch? eat: one group is one herb (the line names it).
        smoke: the same pipe."""
        if ch == "smoke":
            return any(a in g and b in g for g in self.cmap.pipes.values())
        return True

    def absence(self, aff, row, ch):
        h = self.held.get(aff)
        if h is None:
            return
        if h["status"] == "on":
            self.violations.append({"channel": ch, "blocker": aff, "row": row, "landed_row": h["row"]})
            self.remove(aff, 0, ch, "disproved")
        elif h["status"] == "maybe" and h.get("gid") in self.groups:
            self.resolve(h["gid"], aff, row, "strong")
        else:
            self.remove(aff, 0, ch, "tainted-cleared")

    def give(self, e):
        aff = e.get("aff") or (curse_aff(e["curse"], self.held) if e.get("curse") else None)
        if aff is None or aff == "curseward":
            return
        self.gives += 1
        h = self.held.get(aff)
        if h is not None:
            if h["status"] == "on":
                self.redundant += 1
                return
            if h.get("gid") in self.groups:
                self.close_ambiguous(h["gid"], "re-landed")
        self.held[aff] = {"t": e["t"], "row": e["row"], "status": "on", "gid": None}
        smoke_block = self.U.get("smoke", {}).get("blocker")
        sb = self.held.get(smoke_block) if smoke_block else None
        if aff in self.cmap.smoke and sb and sb["status"] == "maybe":
            g = self.groups.get(sb.get("gid"))
            if g and g["clean"]:
                self.watches.append({"gid": sb["gid"], "t": e["t"], "row": e["row"], "aff": smoke_block})

    def expire_watches(self, now):
        keep = []
        for w in self.watches:
            if now - w["t"] <= self.W:
                keep.append(w)
                continue
            g, h = self.groups.get(w["gid"]), self.held.get(w["aff"])
            if g is None or h is None or h.get("gid") != w["gid"]:
                continue
            # No smoke for W s after a smoke-cured landing: the smoke blocker was still on (WEAK).
            others = [a for a in g["members"] if a != w["aff"] and a in self.held and self.held[a].get("gid") == w["gid"]]
            h["status"], h["gid"] = "on", None
            g["members"].discard(w["aff"])
            if len(others) == 1:
                self.resolve(w["gid"], others[0], w["row"], "weak")
        self.watches = keep

    def beaten(self, ch, S, t):
        if ch != "eat":
            return []
        return [b for b, h in self.held.items() if h["status"] == "on" and b in self.cmap.eat_all
                and b not in S and t - h["t"] >= self.R]

    def _accrue(self, t):
        if self.t_last is None:
            self.t_last = t
            return
        dt = t - self.t_last
        self.t_last = t
        if dt <= 0 or dt > 30:
            return
        held = {a for a, h in self.held.items() if h["status"] != "tainted"}
        for r in self.class_rows:
            if r["kind"] == "active" and row_blocked(r, held):
                continue
            target = set(r["specific"]) if r["specific"] and not r["random"] else (set(r["pool"]) if r.get("pool") else self.cmap.random_pool)
            if held & target:
                self.opportunity[r["name"]] += dt

    def cure(self, e):
        ch, item, t, row = e["channel"], e["item"], e["t"], e["row"]
        self.uses.setdefault(ch, []).append(t)
        if ch == "eat-other":
            return
        spec = e.get("spec")
        if spec is not None:
            if spec["block_mode"] == "any":
                for b in spec["blockers"]:
                    self.absence(b, row, ch)
            if spec["all"]:
                for a in list(self.held):
                    self.remove(a, t, ch, "certain" if self.held[a]["status"] == "on" else "tainted")
                return
            firsts = [a for a in spec["first"] if a in self.held]
            S = set(spec["specific"]) | ({firsts[0]} if firsts else set())
            if not S:
                S = set(spec["pool"]) if spec.get("pool") else set(self.cmap.random_pool)
            n = max(1, spec["random"]) if not spec["specific"] else 1
        else:
            blocker = self.U.get(ch, {}).get("blocker")
            if blocker:
                self.absence(blocker, row, ch)
            S = self.cmap.curable(ch, item)
            n = 1
        cands = [a for a in self.held if a in S]
        if ch in self.busy_gaps:
            prev = self.pending_busy.get(ch)
            if prev is not None:
                self.busy_gaps[ch].append(round(t - prev, 3))
            self.pending_busy[ch] = None
        if not cands:
            self.unexplained.append({"channel": ch, "item": item, "row": row})
        elif len(cands) <= n:
            for a in cands:
                h = self.held[a]
                if h["status"] == "maybe" and h.get("gid") in self.groups:
                    gid = h["gid"]
                    g = self.groups[gid]
                    others = [b for b in g["members"] if b != a and b in self.held and self.held[b].get("gid") == gid]
                    h["status"], h["gid"] = "on", None
                    g["members"].discard(a)
                    if len(others) == 1 and g["clean"]:
                        self.resolve(gid, others[0], row, "strong")      # presence: `a` was still on
                    elif not others:
                        self.close_ambiguous(gid, "emptied")
                if ch in self.react and h["status"] == "on":
                    idle = self.last_use.get(ch)
                    if idle is None or h["t"] - idle > 2.5:
                        self.react[ch].append(round(t - h["t"], 3))
                if ch in ORDER_CHANNELS and h["status"] == "on":
                    for b in self.beaten(ch, S, t):
                        self.vote("strong", ch, a, b, [row])
                self.remove(a, t, ch, "certain" if h["status"] == "on" else "tainted")
        elif n > 1:
            for a in cands:
                if self.held[a].get("gid") in self.groups:
                    self.close_ambiguous(self.held[a]["gid"], "overlapped")
                self.held[a]["status"] = "tainted"
            self.ambiguous.append({"channel": ch, "item": item, "row": row, "candidates": sorted(cands),
                                   "why": f"{n} of {len(cands)} taken"})
        else:
            for a in cands:
                if self.held[a].get("gid") in self.groups:
                    self.close_ambiguous(self.held[a]["gid"], "overlapped")
            gid, self.next_gid = self.next_gid, self.next_gid + 1
            self.groups[gid] = {
                "channel": ch, "item": item, "row": row, "t": t, "members": set(cands), "cands": set(cands),
                "clean": all(self.held[a]["status"] == "on" for a in cands),
                "clean_others": {a: [b for b in cands if b != a and self.held[b]["status"] == "on"
                                     and t - self.held[b]["t"] >= self.R] for a in cands},
                "beaten": self.beaten(ch, S, t) if ch in ORDER_CHANNELS else []}
            for a in cands:
                if self.held[a]["status"] == "on":
                    self.held[a]["status"] = "maybe"
                self.held[a]["gid"] = gid
        if ch in self.busy_gaps:
            left = self.cmap.eat_all if ch == "eat" else self.cmap.smoke
            if any(a in left and h["t"] < t for a, h in self.held.items()):
                self.pending_busy[ch] = t
        self.last_use[ch] = t

    def run(self, events):
        for e in events:
            self._accrue(e["t"])
            self.expire_watches(e["t"])
            (self.give if e["type"] == "give" else self.cure)(e)
        self.expire_watches(float("inf"))
        for gid in list(self.groups):
            self.close_ambiguous(gid, "log ended")
        return self


# ------------------------------------------------------------------------------------------------
# Action accounting: what each of his attacks carries, and what our defences denied him
# ------------------------------------------------------------------------------------------------
def account_actions(meta, rows, cmap, cure_res, intervals=(), our_attacks=(), detail=None):
    """detail: a dict to receive the raw lists (blades, others, packets, selfdrops) for tools/pvp_scorecard.py."""
    name = meta["opponent"]
    T = re.escape(name)
    attack_re = re.compile(rf"^(?:[A-Z][\w\-' ]*, )?{T} (\w+)\b.*\b(?:you|your)\b")
    defs = [(d, _compile(tpl, name), own) for d, tpl, own in DEFENCE_LINES]
    miss_re = re.compile(rf"^{T} misses you")
    hp_re = re.compile(r"^Health lost: (\d+)")
    other_re = re.compile(r"^(?:A|An) [a-z][\w ,'-]*? (?:\w+s|hurls) .*\b(?:you|your)\b")
    selfdrop_re = re.compile(r"^Your aura of weapons rebounding disappears\.$")
    others, selfdrops = [], []
    limb_re = re.compile(rf"^As {T} \w+ into you, you perceive that \w+ has dealt ([\d.]+)% damage to your (.+)\.$")
    blades, cur, packets = [], None, []
    in_packet = False
    up = {d: [] for d in DEF_GMCP}
    t0 = rows[0][1] if rows else 0.0
    t_end = rows[-1][1] if rows else 0.0
    for row, t, kind, text in rows:
        if kind == "P":
            cur, in_packet = None, False
            continue
        if kind in ("+def", "-def"):
            d = text.strip()
            for k, g in DEF_GMCP.items():
                if d == g:
                    up[k].append((t, kind == "+def"))
            continue
        if kind != "|":
            continue
        if any(p.match(text) for p in cure_res):
            continue
        if selfdrop_re.match(text):
            selfdrops.append(t)
            continue
        if other_re.match(text) and text.strip() not in cmap.afflicted_msg:
            cur = {"row": row, "t": t, "line": text, "health": 0, "affs": [], "limb": 0.0,
                   "denied": None, "miss": False, "other": True}
            others.append(cur)
            continue
        dm = next(((d, own) for d, p, own in defs if p.match(text)), None)
        if dm and not dm[1] and cur is not None:
            cur["denied"] = dm[0]
            continue
        if dm or attack_re.match(text) or miss_re.match(text):
            cur = {"row": row, "t": t, "line": text, "health": 0, "affs": [], "limb": 0.0,
                   "denied": dm[0] if dm else None, "miss": bool(miss_re.match(text))}
            blades.append(cur)
            if not in_packet:
                packets.append(t)
                in_packet = True
            continue
        if cur is None:
            continue
        m = hp_re.match(text)
        if m:
            cur["health"] += int(m.group(1))
            continue
        m = limb_re.match(text)
        if m:
            cur["limb"] += float(m.group(1))
            continue
        a = cmap.afflicted_msg.get(text.strip())
        if a:
            cur["affs"].append(a)
    landed = [b for b in blades if not b["denied"] and not b["miss"] and (b["health"] or b["affs"] or b["limb"])]
    absorbed = [b for b in blades if b["denied"] == "held shield"]
    reached = landed + absorbed      # blades that reached us: hits, and those our held shield took
    gaps = [b - a for a, b in zip(packets, packets[1:]) if b - a <= 6.0]
    interval = statistics.median(gaps) if gaps else None
    per_attack = len(blades) / len(packets) if packets else None
    hp = [b["health"] for b in landed if b["health"]]
    per_reached = (sum(hp) / len(reached)) if reached else 0.0
    out = {
        "blades": len(blades), "attacks": len(packets),
        "blades_per_attack": round(per_attack, 2) if per_attack else None,
        "attack_interval": summary(gaps), "landed": len(landed),
        "missed": sum(1 for b in blades if b["miss"]),
        "no_visible_effect": sum(1 for b in blades if not b["denied"] and not b["miss"] and b not in landed),
        "per_reached_blade_health": round(per_reached, 1), "reached": len(reached),
        "others": {"lines": len(others), "health": sum(b["health"] for b in others),
                   "affs": sum(len(b["affs"]) for b in others), "kinds": _count([re.sub(r"\W+", " ", b["line"])[:40] for b in others])},
        "per_blade": {"health": summary(hp), "affs_mean": round(sum(len(b["affs"]) for b in landed) / len(landed), 3) if landed else None,
                      "limb_mean_pct": round(sum(b["limb"] for b in landed) / len(landed), 2) if landed else None,
                      "limb_hits": sum(1 for b in landed if b["limb"]),
                      "affs": _count([a for b in landed for a in b["affs"]])},
        "totals": {"health": sum(b["health"] for b in landed), "affs": sum(len(b["affs"]) for b in landed),
                   "limb_pct": round(sum(b["limb"] for b in landed), 1)},
    }
    mean_hit = statistics.mean(hp) if hp else 0
    pb = out["per_blade"]
    bal_per_blade = interval / per_attack if interval and per_attack else None
    denied = {}
    for d in [x[0] for x in DEFENCE_LINES]:
        n = sum(1 for b in blades if b["denied"] == d)
        if d in denied:
            continue
        # The held shield took a blade that reached us: it denied the health of a hit. The others
        # denied a whole blade: its health per reached blade, its venoms and its limb damage.
        hv = mean_hit if d == "held shield" else per_reached
        av = 0 if d == "held shield" else (pb["affs_mean"] or 0)
        lv = 0 if d == "held shield" else (pb["limb_mean_pct"] or 0)
        denied[d] = {"blades": n, "health": round(n * hv), "affs": round(n * av, 1),
                     "limb_pct": round(n * lv, 1),
                     "balance_s": round(n * bal_per_blade, 1) if bal_per_blade else None,
                     "uptime": _uptime(up.get(d), t0, t_end) if d in up else None}
    out["denied"] = denied
    reb = next((v for k, v in load_clocks().items() if k == "rebounding"), {})
    own = sum(1 for x in selfdrops if any(abs(x - y) <= 0.05 for y in our_attacks)) if our_attacks else None
    out["rebounding_self_drops"] = {"lines": len(selfdrops), "with_our_attack": own,
                                    "aura_regain_s": reb.get("median"),
                                    "uptime_lost_s_est": round(len(selfdrops) * reb["median"], 1) if reb.get("median") else None,
                                    "source": "POOLED clocks.json rebounding (smoke to aura) median; kb/CONFLICTS.md #17"}
    # An affliction that stops his attack: its time on him, at his attack rate and output.
    blockers = {}
    for aff, share in ATTACK_BLOCKERS.items():
        ivs = [(a, b) for x, a, b in intervals if x == aff]
        if not ivs:
            continue
        on = sum(b - a for a, b in ivs)
        during = sum(1 for bl in blades if any(a < bl["t"] < b for a, b in ivs))
        att = on / interval if interval else None
        blockers[aff] = {"seconds_on": round(on, 1), "intervals": len(ivs), "share_of_attack": share,
                         "attacks_denied_est": round(att * share, 1) if att else None,
                         "health_est": round(att * share * per_attack * per_reached) if att else None,
                         "affs_est": round(att * share * per_attack * (pb["affs_mean"] or 0), 1) if att else None,
                         "his_blades_while_believed_on": during}
    out["afflictions_that_stop_him"] = blockers
    # Rows that name him: 0 means nothing of his was parsed, and every count above is "not measured", not 0.
    name_re = re.compile(rf"\b{T}\b")
    out["opponent_rows"] = sum(1 for _, _, kind, text in rows if kind == "|" and name_re.search(text))
    if detail is not None:
        detail.update(blades=blades, others=others, packets=packets, selfdrops=selfdrops)
    return out


# ------------------------------------------------------------------------------------------------
# Limb swings and his response to our parry (the maintainer, 2026-12-16: "his system will see that he
# was parried and switch ... or stick nausea so it bypasses our parry")
# ------------------------------------------------------------------------------------------------
LIMBS = ("head", "torso", "left arm", "right arm", "left leg", "right leg")
MIRROR = {"left arm": "right arm", "right arm": "left arm", "left leg": "right leg", "right leg": "left leg"}
_LIMB_ALT = "|".join(LIMBS)
PARRIED_LINE = "You parry the attack with a deft manoeuvre."
# Lines that say a blade beat our parry, the cause, and the source. Only nausea is captured; the other
# bypasses (kb/classes) have no line in any log we hold, so they are counted as "not captured" (parry_sim).
BYPASS_LINES = [
    (r"^{T} bats your weak attempt to defend against \w+ attack aside\.$", "nausea",     # any pronoun
     "kb/combat/fights/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_vNTjvghY.md:758; OURS: our fight log of 2026-12-16, nausea on us at 10 of 10 (kb/afflictions/limb-damage.md)"),
]
PARRY_SET_RE = re.compile(rf"^You will now attempt to parry attacks to your ({_LIMB_ALT})\.$")
_PROMPT_TEXT_RE = re.compile(r"\bH:\s*\d.*\bM:\s*\d")
_SUBST_RE = re.compile(rf"^(\w+): (\w+) ({_LIMB_ALT}) -> You\b")     # another system's echo: "<Name>: Dsl right leg -> You"


def _rel(a, b):
    """Where swing b went relative to swing a: same limb, the mirror limb, or another limb."""
    if a == b:
        return "same"
    if MIRROR.get(a) == b:
        return "mirror"
    return "other"


def limb_swings(meta, rows):
    """His swings in one of our fight logs. A swing = his blade lines between two prompts (one attack).
    Each blade: limb (None = unaimed), outcome parried | bypassed | hit, the limb % our perceive line
    gave, our parry limb and our afflictions at that moment (GMCP rows). -> list of swings in time order."""
    name = meta["opponent"]
    T = re.escape(name)
    attack_re = re.compile(rf"^(?:[A-Z][\w\-' ]*, )?{T} (\w+)\b.*\b(?:you|your)\b")
    perceive_re = re.compile(rf"^As {T} \w+ into you, you perceive that \w+ has dealt ([\d.]+)% damage to your ({_LIMB_ALT})\.$")
    bypass = [(_compile(tpl, name), cause) for tpl, cause, _ in BYPASS_LINES]
    limb_re = re.compile(rf"\byour ({_LIMB_ALT})\b")
    swings, cur, blade, pending, parry, affs = [], None, None, None, None, set()
    for row, t, kind, text in rows:
        if kind == "P":
            cur, blade = None, None
            continue
        if kind == "+aff":
            affs.add(text.split(" ")[0])
            continue
        if kind == "-aff":
            affs.discard(text.split(" ")[0])
            continue
        if kind == "+def" and text.startswith("parrying"):
            m = re.search(rf"\(({_LIMB_ALT})\)", text)
            parry = m.group(1) if m else parry
            continue
        if kind == "-def" and text.startswith("parrying"):
            parry = None
            continue
        if kind != "|":
            continue
        m = PARRY_SET_RE.match(text)
        if m:
            parry = m.group(1)
            continue
        by = next((c for p, c in bypass if p.match(text)), None)
        if by:
            pending = (by, row)
            continue
        if text == PARRIED_LINE:
            if blade is not None and blade["outcome"] == "hit" and not blade["pct"]:
                blade["outcome"] = "parried"
            continue
        m = perceive_re.match(text)
        if m:
            if blade is not None and blade["limb"] == m.group(2):
                blade["pct"] = float(m.group(1))
            elif cur is not None:      # a perceive line with no aimed blade of that limb before it: keep it
                cur["blades"].append({"row": row, "limb": m.group(2), "outcome": "hit", "pct": float(m.group(1)),
                                      "parry": parry, "affs": frozenset(affs), "bypass": None, "inferred": True})
            continue
        if attack_re.match(text):
            lm = limb_re.search(text)
            blade = {"row": row, "limb": lm.group(1) if lm else None, "outcome": "hit", "pct": None,
                     "parry": parry, "affs": frozenset(affs), "bypass": None}
            if pending is not None:
                blade["bypass"], blade["outcome"] = pending[0], "bypassed"
                pending = None
            if cur is None:
                cur = {"t": t, "row": row, "blades": []}
                swings.append(cur)
            cur["blades"].append(blade)
    for s in swings:
        _finish_swing(s)
    return swings


def limb_swings_text(lines, attacker=None):
    """His swings in a log of another player (no row kinds, often no times): the substitution echo
    '<Name>: <Attack> <limb> -> You' of some systems, or plain attack lines of `attacker`. The parry
    is read from 'You will now attempt to parry attacks to your X.'; a prompt (H: and M:) ends a swing."""
    attack_re = re.compile(rf"^(?:[A-Z][\w\-' ]*, )?{re.escape(attacker)} (\w+)\b.*\b(?:you|your)\b") if attacker else None
    bypass = [(_compile(tpl, attacker), c) for tpl, c, _ in BYPASS_LINES] if attacker else \
             [(re.compile(tpl.replace("{T}", r"\w+")), c) for tpl, c, _ in BYPASS_LINES]
    limb_re = re.compile(rf"\byour ({_LIMB_ALT})\b")
    swings, cur, blade, pending, parry = [], None, None, None, None
    for n, raw in enumerate(lines, 1):
        text = re.sub(r"^\d\d:\d\d:\d\d(?:\.\d+)? (?:\| )?", "", raw.rstrip("\r\n")).strip()
        if not text:
            continue
        if _PROMPT_TEXT_RE.search(text) or text.startswith("-->"):
            cur, blade = None, None
            continue
        m = PARRY_SET_RE.match(text)
        if m:
            parry = m.group(1)
            continue
        by = next((c for p, c in bypass if p.match(text)), None)
        if by:
            pending = by
            continue
        if text.startswith(PARRIED_LINE):
            if blade is not None:
                blade["outcome"] = "parried"
            continue
        m = _SUBST_RE.match(text)
        limb, hit = None, False
        if m and (attacker is None or m.group(1) == attacker):
            limb, hit = m.group(3), True
        elif attack_re is not None and attack_re.match(text) and "perceive" not in text:
            lm = limb_re.search(text)
            limb, hit = (lm.group(1) if lm else None), True
        if hit:
            blade = {"row": n, "limb": limb, "outcome": "hit", "pct": None, "parry": parry, "affs": frozenset(), "bypass": None}
            if pending:
                blade["bypass"], blade["outcome"], pending = pending, "bypassed", None
            if cur is None:
                cur = {"t": None, "row": n, "blades": []}
                swings.append(cur)
            cur["blades"].append(blade)
    for s in swings:
        _finish_swing(s)
    return swings


def _finish_swing(s):
    aimed = [b for b in s["blades"] if b["limb"]]
    s["limb"] = aimed[0]["limb"] if aimed else None
    outs = {b["outcome"] for b in aimed}
    s["outcome"] = "parried" if "parried" in outs else ("bypassed" if "bypassed" in outs else ("hit" if aimed else "unaimed"))
    s["parry"] = s["blades"][0]["parry"]


def limb_response(swings, max_gap=10.0):
    """HIS RESPONSE: after an aimed swing that we parried (or that landed, or that beat the parry), where
    did his next aimed swing go: the same limb, the mirror limb, or another one. A pair more than
    `max_gap` s apart (when times are known) is a new engagement and is not counted."""
    aimed = [s for s in swings if s["limb"]]
    out = {k: {"n": 0, "same": 0, "mirror": 0, "other": 0, "to": {}} for k in ("parried", "hit", "bypassed")}
    into_parry = {"n": 0, "at_parry": 0}
    for a, b in zip(aimed, aimed[1:]):
        if a["t"] is not None and b["t"] is not None and b["t"] - a["t"] > max_gap:
            continue
        d = out[a["outcome"]]
        d["n"] += 1
        d[_rel(a["limb"], b["limb"])] += 1
        d["to"][b["limb"]] = d["to"].get(b["limb"], 0) + 1
        if b["parry"]:
            into_parry["n"] += 1
            into_parry["at_parry"] += b["limb"] == b["parry"]
    for d in out.values():
        for k in ("same", "mirror", "other"):
            d[k + "_p"] = round(d[k] / d["n"], 3) if d["n"] else None
    targets = _count([s["limb"] for s in aimed])
    return {"after": out, "into_parry": into_parry, "aimed_swings": len(aimed),
            "unaimed_swings": sum(1 for s in swings if not s["limb"]), "targets": targets}


def limb_response_many(swing_lists, max_gap=10.0):
    """limb_response over several logs of one opponent: counted per log (no pair across two logs), then summed."""
    parts = [limb_response(sw, max_gap) for sw in swing_lists]
    out = limb_response([], max_gap)
    for r in parts:
        for k, d in r["after"].items():
            o = out["after"][k]
            for f in ("n", "same", "mirror", "other"):
                o[f] += d[f]
            for l, n in d["to"].items():
                o["to"][l] = o["to"].get(l, 0) + n
        for f in ("n", "at_parry"):
            out["into_parry"][f] += r["into_parry"][f]
        out["aimed_swings"] += r["aimed_swings"]
        out["unaimed_swings"] += r["unaimed_swings"]
        for l, n in r["targets"].items():
            out["targets"][l] = out["targets"].get(l, 0) + n
    for d in out["after"].values():
        for k in ("same", "mirror", "other"):
            d[k + "_p"] = round(d[k] / d["n"], 3) if d["n"] else None
    return out


def _uptime(events, t0, t1):
    if events is None or t1 <= t0:
        return None
    on, state, last = 0.0, None, t0
    for t, up in events:
        if state is None:
            state = not up           # before the first change, the opposite of it held
        if state:
            on += t - last
        state, last = up, t
    if state:
        on += t1 - last
    return round(on / (t1 - t0), 3) if events else None


def _count(xs):
    d = {}
    for x in xs:
        d[x] = d.get(x, 0) + 1
    return d


# ------------------------------------------------------------------------------------------------
# Layer 3: learned, per opponent
# ------------------------------------------------------------------------------------------------
class Layers:
    def __init__(self):
        self.cmap = CureMap()
        self.clocks = load_clocks()
        self.universal = load_universal(self.cmap, self.clocks)
        self.class_skills = load_class_skills()
        self.class_rows = load_class_layer(self.cmap, self.clocks, self.class_skills)
        self.class_lock = class_lock_table()
        self.clock_of = {}            # our class -> (seconds, source), set by main from all logs

    def delivery_for(self, our_class, clock=None):
        cls = DELIVERIES.get(our_class or "")
        if cls is None:
            return None
        clock = clock or self.clock_of.get(our_class) or self._base_clock(our_class)
        return cls(self.cmap, clock, self.class_lock)

    def _base_clock(self, our_class):
        name = {"Apostate": "Deadeyes", "Serpent": "Doublestab"}.get(our_class)
        ab = json.loads(_read(P_ABADMIN))["abilities"] if os.path.exists(P_ABADMIN) else []
        rec = next((r for r in ab if r["ability"] == name and r.get("seconds")), None)
        return (rec["seconds"], f"BASE abadmin.json id {rec['id']} {name}") if rec else (2.0, "ASSUMED")

    def rows_for(self, cls):
        cls = CLASS_ALIAS.get(cls, cls)
        return [r for r in self.class_rows if cls and cls in r["classes"]]


def learned_order(votes, prio, ch, affs):
    """Prior order (ataxia_defaultCuringPrios), then each pair the votes decide is moved: a pair
    counts when one side has the majority (strong votes 1, weak 0.5). Copeland on pairs won, so a
    large count against one rival does not sink an affliction below others it was never seen with."""
    net = {}
    for kind, w in (("strong", 1.0), ("weak", 0.5)):
        for (a, b), v in votes[kind].get(ch, {}).items():
            net[(a, b)] = net.get((a, b), 0.0) + w * v["n"]
            net[(b, a)] = net.get((b, a), 0.0) - w * v["n"]
    score = {a: 0 for a in affs}
    for (a, b), n in net.items():
        if a in score and b in score and n > 0:
            score[a] += 1
            score[b] -= 1
    return sorted(affs, key=lambda a: (-score[a], prio.get(a, 26), a))


def learn_opponent(logs, layers, opp_class=None):
    """logs: list of (meta, rows) for ONE opponent name. -> the learned layer."""
    cm = layers.cmap
    meta0 = logs[0][0]
    cls, how = opp_class, "given"
    if not cls:
        for meta, rows in logs:
            cls, how = detect_class(meta, rows, layers.class_rows, layers.class_skills)
            if cls:
                break
    if cls:
        crow = layers.rows_for(cls)
    else:
        # Unknown class: only the class cures whose line the logs show (none is assumed).
        seen = set()
        for meta, rows in logs:
            pats = [(r, _compile(r["line"], meta["opponent"])) for r in layers.class_rows if r["line"]]
            for _, _, kind, text in rows:
                if kind == "|":
                    seen |= {r["name"] for r, p in pats if p.match(text)}
        crow = [r for r in layers.class_rows if r["name"] in seen]
    votes, draws = {"strong": {}, "weak": {}}, {}
    lives, uses, busy, react, amb, viol, unexpl = {}, {}, {"eat": [], "smoke": []}, {"eat": [], "smoke": []}, [], {}, []
    opportunity, casts, gives, redundant, removed, srcs, agree = {}, [], 0, 0, {}, [], []
    accounts, swing_lists = [], []
    n_cures, parties = 0, 0
    for meta, rows in logs:
        swing_lists.append(limb_swings(meta, rows))
        delivery = layers.delivery_for(meta.get("our_class"))
        ex = extract_events(meta, rows, cm, crow, cls, delivery)
        n_cures += sum(1 for e in ex["events"] if e["type"] == "cure" and e["channel"] != "eat-other")
        parties += sum(1 for _, _, k, x in rows if k == "|" and x.startswith("(Party)"))
        L = Learner(cm, layers.universal, crow).run(ex["events"])
        for ch, d in L.draws.items():
            for a, n in d.items():
                draws.setdefault(ch, {})[a] = draws.setdefault(ch, {}).get(a, 0) + n
        for k in votes:
            for ch, d in L.votes[k].items():
                for p, v in d.items():
                    tv = votes[k].setdefault(ch, {}).setdefault(p, {"n": 0, "rows": []})
                    tv["n"] += v["n"]
                    tv["rows"] = (tv["rows"] + v["rows"])[:6]
        for lf in L.lives:
            lives.setdefault(lf["aff"], {}).setdefault(lf["channel"], []).append(lf["life"])
        for ch, ts in L.uses.items():
            uses.setdefault(ch, []).append(ts)
        for ch in busy:
            busy[ch] += L.busy_gaps[ch]
            react[ch] += L.react[ch]
        amb += L.ambiguous
        for v in L.violations:
            viol.setdefault(f"{v['channel']} while {v['blocker']}", []).append(v["row"])
        unexpl += L.unexplained
        for k, v in L.opportunity.items():
            opportunity[k] = opportunity.get(k, 0.0) + v
        casts += [b - a for a, b in zip(ex["casts"], ex["casts"][1:]) if b - a <= 4.0]
        our_attacks = ex["casts"]
        gives += L.gives
        redundant += L.redundant
        for k, v in L.removed_how.items():
            removed[k] = removed.get(k, 0) + v
        srcs.append(ex["give_source"])
        if ex["tar_agreement"]:
            agree.append(ex["tar_agreement"])
        cure_res = [_compile(tpl, meta["opponent"]) for _, tpl, _ in UNIVERSAL_LINES] + \
                   [_compile(r["line"], meta["opponent"]) for r in layers.class_rows if r["line"]] + \
                   []
        if delivery:
            cure_res.append(re.compile(delivery.line_hint(meta["opponent"])))
        accounts.append(account_actions(meta, rows, cm, cure_res, L.intervals, our_attacks))
    clocks = {}
    for ch, lists in uses.items():
        gaps = [round(b - a, 3) for ts in lists for a, b in zip(ts, ts[1:]) if b - a <= 60.0]
        clocks[ch] = {"uses": sum(len(x) for x in lists), "gaps": summary(gaps)}
        if ch in busy:
            clocks[ch]["busy_gaps"] = summary([x for x in busy[ch] if x <= 10.0])
            clocks[ch]["react"] = summary(react[ch])
    seen = sorted(set(lives) | {a for d in votes["strong"].values() for p in d for a in p})
    pools = {"eat": cm.eat_all, "smoke": cm.smoke, "focus": cm.focus, "apply": cm.curable("apply", "body")}
    orders, priors = {}, {}
    for ch, pool in pools.items():
        affs = [a for a in seen if a in pool]
        if affs:
            orders[ch] = learned_order(votes, cm.prio, ch, affs)
            priors[ch] = sorted(affs, key=lambda a: (cm.prio.get(a, 26), a))
    class_use = {}
    for r in crow:
        n = len(uses.get("class:" + r["name"], [[]])[0]) if uses.get("class:" + r["name"]) else 0
        n = sum(len(x) for x in uses.get("class:" + r["name"], []))
        opp = round(opportunity.get(r["name"], 0.0), 1)
        state = "used" if n else ("unused (learned)" if opp >= 30.0 else "unknown (prior kept)")
        class_use[r["name"]] = {"uses": n, "opportunity_s": opp, "state": state, "kind": r["kind"]}
    return {
        "opponent": meta0["opponent"], "class": cls, "class_how": how, "logs": len(logs),
        "our_class": sorted({m.get("our_class") or "?" for m, _ in logs}),
        "give_source": sorted(set(srcs)), "gives": gives, "redundant_gives": redundant,
        "tar_agreement": agree, "cast_gaps": summary(casts), "cure_events": n_cures, "party_rows": parties,
        "strong_votes": sum(v["n"] for d in votes["strong"].values() for v in d.values()),
        "weak_votes": sum(v["n"] for d in votes["weak"].values() for v in d.values()),
        "votes": {k: {ch: {f"{a}>{b}": v for (a, b), v in d.items()} for ch, d in votes[k].items()} for k in votes},
        "_votes": votes, "draws": draws, "orders": orders, "prior_orders": priors, "ambiguous": amb,
        "violations": viol, "unexplained": _count([u["channel"] for u in unexpl]),
        "limb_response": limb_response_many(swing_lists),
        "clocks": clocks, "lives": {a: {ch: summary(v) for ch, v in d.items()} for a, d in lives.items()},
        "removed_without_life": removed, "class_cures": class_use, "actions": accounts, "_prio": cm.prio,
    }


# ------------------------------------------------------------------------------------------------
# The replay simulator (reads only the three layers)
# ------------------------------------------------------------------------------------------------
def build_opponent_spec(model, layers):
    cm, U, c = layers.cmap, layers.universal, model["clocks"]
    spec = {"channels": [], "sources": {}}

    def clk(name, ch, prefer_busy, fallback):
        """A rate (eat, smoke): OURS busy median with n >= 10, else the prior. A lockout: the prior
        (kb), unless his smallest gap is shorter (then OURS, a lower bound); OURS alone if kb has none."""
        s = (c.get(ch) or {})
        b = s.get("busy_gaps") or {}
        g = s.get("gaps") or {}
        if prefer_busy:
            v = (b["median"], f"OURS {ch} busy median n={b['n']}") if b.get("n", 0) >= 10 else fallback
        elif g.get("n", 0) >= 1 and (fallback is None or g["min"] < fallback[0]):
            v = (g["min"], f"OURS {ch} smallest gap (lower bound) n={g['n']}")
        else:
            v = fallback
        spec["sources"][name] = v
        return v

    order = lambda ch: model["orders"].get(ch, [])
    for ch, pool, busy_pref, ordered in (("eat", cm.eat_all, True, True), ("smoke", cm.smoke, True, True),
                                         ("apply", cm.curable("apply", "body"), False, True),
                                         ("focus", cm.focus, False, True), ("tree", cm.random_pool, False, False),
                                         ("sip", cm.curable("sip", "immunity"), False, False)):
        u = U[ch]
        if ch == "sip":
            # The sip channel cures voyria here: the immunity clock (POOLED), not his other sips.
            st = layers.clocks.get("immunity") or {}
            v = (st["median"], f"POOLED clocks.json immunity median n={st.get('n')}") if st.get("median") else None
            spec["sources"][ch] = v
        else:
            v = clk(ch, ch, busy_pref, u["clock"])
        if v is None:
            continue
        # eat, smoke: the order picks the herb (or pipe), and the herb takes one of its held ones at random.
        within = {"eat": cm.eat, "smoke": cm.pipes}.get(ch) if ch in RANDOM_WITHIN else None
        groups = sorted({frozenset(v) for v in within.values()}, key=sorted) if within else None
        spec["channels"].append({"name": ch, "cures": set(pool), "order": order(ch) if ordered else None,
                                 "groups": groups,
                                 "random": not ordered and ch == "tree", "first": [], "n": 1,
                                 "blockers": [u["blocker"]] if u["blocker"] else [], "mode": "any",
                                 "interval": v[0], "passive": False})
    for r in layers.rows_for(model["class"]):
        use = model["class_cures"].get(r["name"], {})
        if use.get("state") == "unused (learned)":
            spec["sources"]["class:" + r["name"]] = (None, "left out: unused (learned)")
            continue
        fallback = r["cooldown"] or (r["balance"] and (r["balance"][0], r["balance"][1] + " (lower bound: lockout unknown)"))
        v = clk("class:" + r["name"], "class:" + r["name"], False, fallback)
        if v is None:
            spec["sources"]["class:" + r["name"]] = (None, "left out: no clock in kb or logs")
            continue
        if r["kind"] == "passive":
            # A passive ticks on its own clock: OURS smallest gap undercounts it, take the median.
            g = (c.get("class:" + r["name"]) or {}).get("gaps") or {}
            v = (g["median"], f"OURS median n={g['n']}") if g.get("n", 0) >= 3 else (r["cooldown"] or v)
            spec["sources"]["class:" + r["name"]] = v
        if r["all"]:
            cures = set(cm.known)
        elif r["specific"] and not r["random"]:
            cures = set(r["specific"])
        else:
            cures = set(r["pool"]) if r.get("pool") else set(cm.random_pool)
        spec["channels"].append({"name": "class:" + r["name"], "cures": cures, "order": None,
                                 "random": not (r["specific"] and not r["random"]), "first": r["first"],
                                 "n": len(cm.known) if r["all"] else max(1, r["random"]),
                                 "blockers": r["blockers"], "mode": r["block_mode"],
                                 "groups": r.get("block_groups") or [], "interval": v[0],
                                 "passive": r["kind"] == "passive"})
    rr = (c.get("eat") or {}).get("react") or {}
    spec["react"] = (rr["median"], f"OURS eat landing->cure median n={rr['n']}") if rr.get("n", 0) >= 3 else corpus_react()
    spec["sources"]["react"] = spec["react"]
    spec["prio"] = cm.prio
    return spec


class Opponent:
    def __init__(self, spec, rng):
        self.spec, self.rng = spec, rng
        self.on, self.cured = {}, []
        self.ready = {}
        for ch in spec["channels"]:
            self.ready[ch["name"]] = rng.uniform(0, ch["interval"]) if ch["passive"] else 0.0
        self.last_use = {}

    def clone(self):
        o = copy.copy(self)
        o.on, o.ready, o.cured, o.last_use = dict(self.on), dict(self.ready), [], dict(self.last_use)
        return o

    def _blocked(self, ch):
        return row_blocked({"blockers": ch["blockers"], "block_mode": ch["mode"], "block_groups": ch.get("groups")},
                           self.on)

    def _next(self, ch, t):
        if ch["passive"]:
            return self.ready[ch["name"]]
        if self._blocked(ch):
            return float("inf")
        el = [tl for a, tl in self.on.items() if a in ch["cures"]]
        if not el:
            return float("inf")
        return max(self.ready[ch["name"]], min(el) + self.spec["react"][0], t)

    def _rank(self, affs, order):
        idx = {a: i for i, a in enumerate(order or [])}
        return sorted(affs, key=lambda a: (idx.get(a, len(idx)), self.spec["prio"].get(a, 26), a))

    def _fire(self, ch, t, use_random):
        for _ in range(ch["n"]):
            el = sorted(a for a, tl in self.on.items() if a in ch["cures"] and tl + self.spec["react"][0] <= t + 1e-9)
            if not el:
                break
            firsts = [a for a in ch["first"] if a in el]
            if firsts:
                a = firsts[0]
            elif ch["random"]:
                if not use_random:
                    break
                a = self.rng.choice(el)
            else:
                a = self._rank(el, ch["order"])[0]
                grp = next((g for g in ch.get("groups") or () if a in g), None)
                if grp is not None and use_random:
                    # His order picked the herb that cures `a`; the herb takes one of its held ones at random.
                    a = self.rng.choice(sorted(x for x in el if x in grp))
            self.cured.append((a, self.on.pop(a), t))
        self.last_use[ch["name"]] = t
        self.ready[ch["name"]] = (self.ready[ch["name"]] if ch["passive"] else t) + ch["interval"]

    def advance(self, t_end, use_random=True, t_now=0.0):
        t = t_now
        while True:
            best, bt = None, float("inf")
            for ch in self.spec["channels"]:
                if not use_random and ch["random"] and not ch["first"]:
                    continue
                x = self._next(ch, t)
                if x < bt:
                    best, bt = ch, x
            if best is None or bt > t_end:
                return
            t = bt
            if best["passive"] and self._blocked(best):
                self.ready[best["name"]] += best["interval"]
                continue
            self._fire(best, t, use_random)


class Delivery:
    """Our side: an action that lands up to `per_action` afflictions every `clock` seconds."""
    name, per_action, clock = "?", 1, (2.0, "ASSUMED")
    prereqs = {}

    def options(self, on):
        """-> {command: affliction it would give now}"""
        raise NotImplementedError

    def land(self, cmds, on):
        out = []
        for c in cmds:
            a = self.options(set(on) | set(out)).get(c)
            out.append(a)
        return out

    current_policy = None

    def gives(self, meta, rows):
        """-> (gives, cast times) from our own landing lines in a log; ([], []) = use +tar."""
        return [], []

    def line_hint(self, name):
        """A regex of our own landing line (kept out of his action accounting)."""
        return r"^\b$"


class SimpleDelivery(Delivery):
    """The plug for another affliction class: each command gives its affliction."""

    def __init__(self, name, per_action, clock, affs):
        self.name, self.per_action, self.clock, self.affs = name, per_action, clock, list(affs)

    def options(self, on):
        return {a: a for a in self.affs}


class ApostateDeadeyes(Delivery):
    """DEADEYES: two evileye curses per action (kb/classes/apostate.md:27). The curses come from the
    Evileye skill in abilities.json; curse -> affliction is 015_CC_Apostate.lua:905 (CURSE_AFF)."""
    name, per_action = "Apostate DEADEYES", 2
    prereqs = {"slickness": ["manaleech"]}     # SICKEN gives slickness only with manaleech up

    def __init__(self, cmap, clock, lock_table, abilities=P_ABILITIES):
        self.clock, self.lock_table = clock, lock_table
        self.curses = []
        if os.path.exists(abilities):
            for ab in json.loads(_read(abilities)).get("Evileye", {}).get("abilities", []):
                m = re.match(r"STARE <target> (\w+)$", ab.get("syntax", ""))
                if m and "Adventurers" in ab.get("target", ""):
                    c = m.group(1).lower()
                    if c == "sicken" or CURSE_AFF.get(c, c) in cmap.known:
                        self.curses.append(c)

    def gives(self, meta, rows):
        return _gives_from(rows, curse_pattern(meta["opponent"]), lambda m, rows, i: [{"curse": m.group(1).lower()}])

    def line_hint(self, name):
        return curse_pattern(name).pattern

    def options(self, on):
        out = {}
        for c in self.curses:
            a = curse_aff(c, on)
            if a and a != "curseward":
                out[c] = a
        return out

    def current_policy(self, on, ctx):
        """selectCurses, lock mode (015_CC_Apostate.lua:658-706; 361-414; 419-496), with hasAff =
        present, getAffProb = 1 or 0, getLockingAffliction from _groups.yaml, no curseward."""
        has = lambda a: a in on
        prob = lambda a: 1.0 if a in on else 0.0
        lock = self.lock_table.get(ctx.get("class") or "")
        lock = (lock[0], {"paralyse": "paralysis"}.get(lock[1], lock[1])) if lock else None   # 015:347-353

        def primary():
            if prob("asthma") >= 0.33:
                if not has("manaleech"):
                    return "manaleech"
                if not has("impatience"):
                    return "impatience"
                if has("impatience") and not has("slickness"):
                    return "sicken"
                if has("slickness") and not has("anorexia"):
                    return "anorexia"
                if not has("weariness"):
                    return "weariness"
            else:
                if prob("clumsiness") < 0.33:
                    return "clumsy"
                if prob("weariness") < 0.33:
                    return "weariness"
                return "asthma"
            if lock and not has(lock[0]):
                return lock[1]
            return "plague"

        def secondary(c1):
            if c1 == "anorexia" and (prob("slickness") < 1.0 or prob("paralysis") < 1.0):
                return "sicken"
            if not has("paralysis") and c1 != "paralysis":
                return "paralysis"
            if not has("asthma") and c1 != "asthma":
                return "asthma"
            if prob("asthma") >= 0.33 and not has("manaleech") and c1 != "manaleech":
                return "manaleech"
            if not has("impatience") and c1 != "impatience":
                return "impatience"
            if has("impatience") and prob("asthma") >= 0.33 and not has("slickness") and c1 != "sicken":
                return "sicken"
            if (has("slickness") or c1 == "sicken") and not has("anorexia") and c1 != "anorexia":
                return "anorexia"
            if not has("weariness") and c1 != "weariness":
                return "weariness"
            if lock and not has(lock[0]) and c1 != lock[1]:
                return lock[1]
            if c1 != "plague":
                return "plague"
            return "paralysis"

        if all(has(a) for a in LOCK_AFFS) and lock and not has(lock[0]):
            return [lock[1], secondary(lock[1])]
        c1 = primary()
        return [c1, secondary(c1)]


def _lua_table(path, name):
    """{key: value} of a flat Lua table literal `name = { k = "v", ... }` in our code."""
    if not os.path.exists(path):
        return {}
    text = _read(path)
    m = re.search(r"\b" + re.escape(name) + r"\s*=\s*\{(.*?)\n\}", text, re.S)
    if not m:
        return {}
    body = re.sub(r"--[^\n]*", "", m.group(1))
    return {k: (v if v else True) for k, v in re.findall(r'(\w+)\s*=\s*(?:"(\w+)"|true)', body)}


class SerpentDstab(Delivery):
    """DSTAB: two venoms per balance (002_Serpent_Offense.lua:24). Venom -> affliction is the
    offense's own VENOM_TO_AFF (:246-257); the class venom CLASS_LOCK_VENOM (:1094-1113); the
    clumsiness-immune classes CLUMSINESS_IMMUNE (ataxia/007_Pariah_things.lua:106-112). The bite
    (one venom, its own balance) and the equilibrium actions (impulse, hypnosis: the source of
    impatience) are not part of this delivery."""
    name, per_action = "Serpent DSTAB", 2

    def __init__(self, cmap, clock, lock_table, serpent=P_SERPENT, pariah=P_PARIAH):
        self.clock, self.lock_table = clock, lock_table
        v2a = _lua_table(serpent, "VENOM_TO_AFF")
        self.v2a = {v: a for v, a in v2a.items() if a in cmap.known}
        self.class_venom = _lua_table(serpent, "CLASS_LOCK_VENOM")
        self.immune = set(_lua_table(pariah, "CLUMSINESS_IMMUNE"))

    def options(self, on):
        return dict(self.v2a)

    def gives(self, meta, rows):
        T = re.escape(meta["opponent"])
        hit = re.compile(rf"^You quickly prick {T} with your dirk\.$")
        bite = re.compile(rf"^You sink your fangs into {T}, injecting just the proper amount of (\w+)\.$")
        send = re.compile(rf"^(?:dstab|doublestab) {T} (\w+) (\w+)", re.I)

        def to_affs(m, rows, i):
            t = rows[i][1]
            for j in range(i - 1, max(-1, i - 400), -1):
                _, tj, kj, xj = rows[j]
                if t - tj > 3.0:
                    break
                if kj == ">":
                    s2 = send.match(xj.strip())
                    if s2:
                        return [{"aff": self.v2a[v]} for v in s2.groups() if v in self.v2a]
            return None
        g1, c1 = _gives_from(rows, hit, to_affs)
        g2, _ = _gives_from(rows, bite, lambda m, rows, i: [{"aff": self.v2a[m.group(1)]}] if m.group(1) in self.v2a else None)
        gives = sorted(g1 + g2, key=lambda e: (e["row"], e["seq"]))
        # "Gritting her teeth, Akri drives off the attempt to afflict her with paralysis." (our log
        # 2026-11-11_100548_Akri.log:10:06:50.310): that venom did not land.
        resist = re.compile(rf"^.*{T} drives off the attempt to afflict \w+ with (\w+)\.$")
        for row, t, kind, text in rows:
            m = resist.match(text) if kind == "|" else None
            if m:
                for g in reversed(gives):
                    if g["row"] < row and t - g["t"] <= 0.5 and g["aff"] == m.group(1) and not g.get("resisted"):
                        g["resisted"] = True
                        break
        return [g for g in gives if not g.get("resisted")], c1

    def line_hint(self, name):
        return rf"^You (?:quickly prick|sink your fangs into) {re.escape(name)}"

    def current_policy(self, on, ctx):
        """selectVenoms in the lock path (002:1750-1850, 2050-2056) after determineStrategy
        (:1609-1709) and pickVenom (:1154-1191). Perfect information: haveAff, haveAff_tactical and
        haveAff_locked all read 'present'. No hypnosis, darkshade mode, ginseng pressure, lightwall
        or impulse (no Serpent action gives impatience here)."""
        has = lambda a: a in on
        cls = (ctx.get("class") or "").lower().replace(" ", "")
        want_clu = cls not in self.immune
        locked = has("anorexia") and has("asthma") and has("slickness")          # targetLocked :131
        slike_gate = (not has("anorexia")) and (has("impatience") or (ctx.get("focus_down") and has("asthma")))
        allowed = lambda v: self.v2a.get(v) != "recklessness" or locked

        def pick(ex):
            if not has("paralysis") and ex != "curare":
                return "curare"
            cv = self.class_venom.get(cls)
            if cv and ex != cv and allowed(cv) and self.v2a.get(cv) and not has(self.v2a[cv]):
                return cv
            order = ["xentio", "kalmia", "vernalius"] if want_clu else ["kalmia", "vernalius"]
            for v in order:
                if not has(self.v2a[v]) and ex != v:
                    return v
            if not has("slickness") and has("asthma") and ex != "gecko":
                return "gecko"
            if slike_gate and ex != "slike":
                return "slike"
            if ex != "curare":
                return "curare"
            return "vernalius"

        soft = all(has(a) for a in LOCKS[0][1])
        hard = all(has(a) for a in LOCKS[1][1])
        true = all(has(a) for a in LOCKS[2][1])
        pieces = sum(1 for a in LOCKS[2][1] if has(a))
        if true:
            lock = self.lock_table.get(ctx.get("class") or "")
            la = lock[1] if lock else None
            v1 = "vernalius" if la == "weariness" and not has("weariness") else (
                "curare" if la == "paralyse" and not has("paralysis") else "voyria")
        elif (hard and not has("paralysis")) or pieces >= 4:
            if not has("paralysis"):
                v1 = "curare"
            elif not has("impatience"):
                v1 = "kalmia" if not has("asthma") else ("vernalius" if not has("weariness") else pick(None))
            elif not has("slickness") and has("asthma"):
                v1 = "gecko"
            elif not has("anorexia") and has("impatience"):
                v1 = "slike"
            else:
                v1 = pick(None)
        elif soft:
            if not has("paralysis"):
                v1 = "curare"
            elif not has("impatience"):
                v1 = "kalmia" if not has("asthma") else ("vernalius" if not has("weariness") else pick(None))
            else:
                v1 = pick(None)
        elif has("asthma") and (1 + has("anorexia") + has("slickness")) >= 2:
            if not has("slickness"):
                v1 = pick(None) if (has("clumsiness") and has("weariness")) else ("vernalius" if not has("weariness") else "gecko")
            elif slike_gate:
                v1 = "slike"
            elif not has("paralysis"):
                v1 = "curare"
            elif not has("weariness"):
                v1 = "vernalius"
            else:
                v1 = pick(None)
        else:
            v1 = pick(None)
        return [v1, pick(v1)]


DELIVERIES = {"Serpent": SerpentDstab, "Apostate": ApostateDeadeyes}


def shields_of(spec):
    """Afflictions that shut a cure of a lock affliction, from the spec (universal + class)."""
    out = {}
    for ch in spec["channels"]:
        if ch["mode"] == "any" and ch["cures"] & LOCK_AFFS:
            for b in ch["blockers"]:
                out.setdefault(b, set()).update(ch["cures"] & LOCK_AFFS)
    return out


def score_state(on, spec, delivery, shields):
    s = sum(1.0 for a in LOCK_AFFS if a in on)
    s += sum(2.0 for _, need in LOCKS if all(a in on for a in need))
    s += sum(0.5 for b, prot in shields.items() if b in on and b not in LOCK_AFFS and prot & set(on))
    for aff, reqs in delivery.prereqs.items():
        if aff not in on:
            s += sum(0.3 for r in reqs if r in on)
    return s


def policy_model(opp, delivery, ctx, spec, shields):
    """Model-aware: try each pair of the delivery's options against a copy of the opponent model
    (no random cures) up to our next action; keep the best state. Reads only the layers."""
    opts = delivery.options(set(opp.on))
    relevant = LOCK_AFFS | set(shields) | {r for v in delivery.prereqs.values() for r in v}
    eat = next((c for c in spec["channels"] if c["name"] == "eat"), None)
    if eat and eat["order"]:
        relevant |= set(eat["order"][:2])
    cands = [c for c, a in opts.items() if a in relevant and a not in opp.on]
    if len(cands) < delivery.per_action:
        cands += [c for c, a in opts.items() if c not in cands][: delivery.per_action - len(cands)]
    best, bs = None, -1.0
    t, t1 = ctx["t"], ctx["t"] + delivery.clock[0] - 1e-6
    combos = [(a, b) for i, a in enumerate(cands) for b in cands[i + 1:]] if delivery.per_action >= 2 else [(a,) for a in cands]
    for combo in combos:
        for perm in ([combo, combo[::-1]] if len(combo) == 2 else [combo]):
            o = opp.clone()
            for aff in delivery.land(list(perm), o.on):
                if aff and aff not in o.on:
                    o.on[aff] = t
            o.advance(t1, use_random=False, t_now=t)
            s = score_state(o.on, spec, delivery, shields)
            if s > bs + 1e-9:
                best, bs = list(perm), s
    return best or list(opts)[: delivery.per_action]


def simulate(spec, delivery, policy, seed, horizon=60.0, opp_class=None):
    rng = random.Random(seed)
    opp = Opponent(spec, rng)
    shields = shields_of(spec)
    first = {n: None for n, _ in LOCKS}
    landed, redundant, t = [], 0, 0.0
    picks_log = []
    while t <= horizon:
        opp.advance(t - 1e-9, t_now=max(0.0, t - delivery.clock[0]))
        ctx = {"t": t, "class": opp_class, "focus_down": opp.ready.get("focus", 0.0) > t}
        cmds = delivery.current_policy(set(opp.on), ctx) if policy == "current" else policy_model(opp, delivery, ctx, spec, shields)
        if len(picks_log) < 6:
            picks_log.append(list(cmds))
        for aff in delivery.land(cmds, opp.on):
            if aff is None or aff in opp.on:
                redundant += 1
                continue
            opp.on[aff] = t
            landed.append(aff)
        for n, need in LOCKS:
            if first[n] is None and all(a in opp.on for a in need):
                first[n] = round(t, 2)
        t = round(t + delivery.clock[0], 6)
    wasted = sum(1 for a, tl, tc in opp.cured if tc - tl <= 0.5 + 1e-9)
    return {"first": first, "landed": len(landed), "redundant": redundant, "wasted": wasted, "picks": picks_log}


def replay(model, layers, delivery, seeds=50, horizon=60.0):
    spec = build_opponent_spec(model, layers)
    out = {"delivery": delivery.name, "clock": list(delivery.clock), "seeds": seeds, "horizon": horizon,
           "sources": {k: list(v) for k, v in spec["sources"].items()},
           "channels": [{"name": c["name"], "interval": c["interval"], "blockers": c["blockers"]} for c in spec["channels"]],
           "shields": {k: sorted(v) for k, v in shields_of(spec).items()}, "policies": {}}
    pols = (["current"] if delivery.current_policy else []) + ["model"]
    for pol in pols:
        runs = [simulate(spec, delivery, pol, s, horizon, model["class"]) for s in range(seeds)]
        res = {}
        for lock, _ in LOCKS:
            ts = [r["first"][lock] for r in runs if r["first"][lock] is not None]
            res[lock] = {"reached": len(ts), "median_s": round(statistics.median(ts), 2) if ts else None}
        for k in ("landed", "wasted", "redundant"):
            res[k + "_mean"] = round(statistics.mean(r[k] for r in runs), 1)
        res["first_picks_seed0"] = runs[0]["picks"]
        out["policies"][pol] = res
    out["assumptions"] = ASSUMPTIONS
    return out


# ------------------------------------------------------------------------------------------------
# The report
# ------------------------------------------------------------------------------------------------
def _f(s):
    if not s or not s.get("n"):
        return "n=0"
    return f"n={s['n']} min {s['min']} med {s['median']} p10 {s['p10']} p90 {s['p90']}"


def report(model, rep):
    o = []
    o.append(f"== {model['opponent']}: class {model['class'] or 'unknown'} ({model['class_how']}); "
             f"{model['logs']} log(s); we were {','.join(model['our_class'])}")
    o.append(f"gives from {','.join(model['give_source'])}: {model['gives']} ({model['redundant_gives']} on an affliction already on)")
    for a in model["tar_agreement"]:
        o.append(f"  +tar rows {a['tar_rows']}: {a['match_a_curse_line']} match one of our landing lines, {a['tracker_only']} tracker-only (not used)")
    o.append("CURE ORDER: prior (ataxia_defaultCuringPrios) vs LEARNED (OURS votes; 'A>B' = he cured A while B was on; "
             "eat and smoke vote only across herbs: inside one herb the cure is random, kb/CONFLICTS.md #107)")
    for ch in sorted(model["orders"]):
        o.append(f"  {ch}: prior   {' > '.join(model['prior_orders'][ch])}")
        o.append(f"  {ch}: learned {' > '.join(model['orders'][ch])}")
        for kind in ("strong", "weak"):
            d = model["votes"][kind].get(ch, {})
            for pair, v in sorted(d.items(), key=lambda kv: -kv[1]["n"])[:10]:
                a, b = pair.split(">")
                o.append(f"    {kind:6} {pair}: {v['n']} (against {d.get(f'{b}>{a}', {}).get('n', 0)}) rows {v['rows'][:2]}")
    for ch, d in sorted((model.get("draws") or {}).items()):
        o.append(f"  {ch} draws inside one herb (random, not order; which one a resolved cure took): " +
                 ", ".join(f"{a} {n}" for a, n in sorted(d.items(), key=lambda kv: -kv[1])))
    amb = _count([f"{x['channel']}:{x['item'] or ''} {'|'.join(x['candidates'])} ({x['why']})" for x in model["ambiguous"]])
    o.append(f"  ambiguous, not guessed: {len(model['ambiguous'])}" + "".join(f"\n    {n} x {k}" for k, n in sorted(amb.items(), key=lambda kv: -kv[1])[:6]))
    o.append(f"  cures with no believed target: {model['unexplained']}")
    o.append("CLOCKS (OURS gaps; POOLED from clocks.json where the simulator needs it)")
    for ch, c in sorted(model["clocks"].items()):
        x = f"  {ch}: {c['uses']} uses, gaps {_f(c['gaps'])}"
        if "busy_gaps" in c:
            x += f"; busy {_f(c['busy_gaps'])}; landing->cure {_f(c['react'])}"
        o.append(x)
    o.append(f"  our action: gaps {_f(model['cast_gaps'])}")
    o.append("  cure line while its blocker was believed on: " +
             (", ".join(f"{k} x{len(v)} rows {v[:3]}" for k, v in model["violations"].items()) or "none"))
    o.append("CLASS CURES (class layer vs learned)")
    for k, v in model["class_cures"].items():
        o.append(f"  {k} ({v['kind']}): {v['uses']} uses, {v['opportunity_s']} s of opportunity -> {v['state']}")
    lr = model.get("limb_response") or {}
    if lr.get("aimed_swings"):
        o.append(f"HIS LIMB TARGETING AND RESPONSE TO OUR PARRY (OURS, {lr['aimed_swings']} aimed swings, {lr['unaimed_swings']} unaimed; "
                 "the next aimed swing <= 10 s later)")
        o.append("  targets: " + ", ".join(f"{l} {n}" for l, n in sorted(lr["targets"].items(), key=lambda kv: -kv[1])))
        for k in ("parried", "hit", "bypassed"):
            d = lr["after"][k]
            if d["n"]:
                o.append(f"  after a {k:<8} swing: n={d['n']}, same {d['same_p']}, mirror {d['mirror_p']}, other {d['other_p']}")
        o.append(f"  his next aimed swing at the limb we parried then: {lr['into_parry']['at_parry']} of {lr['into_parry']['n']}")
    else:
        o.append("HIS LIMB TARGETING: not measured (no aimed blade line of his)")
    o.append("LIVES (OURS, landing to removal)")
    for aff, d in sorted(model["lives"].items()):
        o.append("  " + aff + ": " + "; ".join(f"{ch} {_f(s)}" for ch, s in sorted(d.items())))
    o.append(f"  removed without a life: {model['removed_without_life']}")
    for i, A in enumerate(model["actions"]):
        if not A.get("opponent_rows"):
            o.append(f"HIS ACTIONS (OURS, log {i + 1}): not measured (no row of the log names him)")
            continue
        pb = A["per_blade"]
        o.append(f"HIS ACTIONS (OURS, log {i + 1}): {A['blades']} blades in {A['attacks']} attacks "
                 f"({A['blades_per_attack']} per attack), attack gap {_f(A['attack_interval'])}")
        o.append(f"  per landed blade ({A['landed']}): health {_f(pb['health'])}; afflictions {pb['affs_mean']} "
                 f"({pb['affs']}); limb {pb['limb_mean_pct']}% mean ({pb['limb_hits']} limb hits); "
                 f"missed {A['missed']}, no visible effect {A['no_visible_effect']}")
        o.append(f"  health per blade that reached us ({A['reached']}: hits + held-shield blocks): {A['per_reached_blade_health']}; "
                 f"other actors (pets, companions): {A['others']['lines']} lines, {A['others']['health']} health")
        rs = A.get("rebounding_self_drops") or {}
        if rs.get("lines"):
            o.append(f"  our rebounding dropped by our own attack: {rs['lines']} times ({rs['with_our_attack']} within 0.05 s of our landing line); "
                     f"about {rs['uptime_lost_s_est']} s of aura lost at {rs['aura_regain_s']} s each ({rs['source']})")
        o.append(f"  totals landed: health {A['totals']['health']}, afflictions {A['totals']['affs']}, limb {A['totals']['limb_pct']}%")
        o.append("  DENIED BY OUR DEFENCES (blades x his per-blade output):")
        o.append(f"    {'defence':12}{'blades':>7}{'health':>8}{'affs':>7}{'limb%':>8}{'bal s':>7}{'uptime':>8}")
        for d, v in A["denied"].items():
            o.append(f"    {d:12}{v['blades']:>7}{v['health']:>8}{v['affs']:>7}{v['limb_pct']:>8}"
                     f"{(v['balance_s'] if v['balance_s'] is not None else '-'):>7}{(v['uptime'] if v['uptime'] is not None else '-'):>8}")
        for aff, v in A["afflictions_that_stop_him"].items():
            o.append(f"  {aff} on him {v['seconds_on']} s ({v['intervals']} times): up to {v['attacks_denied_est']} attacks (an upper bound: his own balance recovery overlaps it), "
                     f"{v['health_est']} health, {v['affs_est']} afflictions denied (MODEL); his blades while believed on: "
                     f"{v['his_blades_while_believed_on']}")
    if rep:
        o.append(f"REPLAY ({rep['delivery']}, every {rep['clock'][0]} s [{rep['clock'][1]}]; a MODEL, {rep['seeds']} seeds, {rep['horizon']} s)")
        for k, v in rep["sources"].items():
            o.append(f"  {k}: {v[0]} ({v[1]})")
        o.append(f"  shields (blocker -> lock afflictions it protects): {rep['shields']}")
        pols = list(rep["policies"])
        o.append("  " + " " * 10 + "".join(f"{p:>18}" for p in pols))
        for lock, _ in LOCKS:
            cells = []
            for p in pols:
                x = rep["policies"][p][lock]
                cells.append(f"{x['median_s']}s {x['reached']}/{rep['seeds']}" if x["median_s"] is not None else f"never 0/{rep['seeds']}")
            o.append(f"  {lock:10}" + "".join(f"{c:>18}" for c in cells))
        for k in ("landed_mean", "wasted_mean", "redundant_mean"):
            o.append(f"  {k:10}" + "".join(f"{rep['policies'][p][k]:>18}" for p in pols))
        for p in pols:
            o.append(f"  first picks ({p}, seed 0): {rep['policies'][p]['first_picks_seed0']}")
    return "\n".join(o)


def prior_breaks(model):
    """Learned pairs that contradict the prior: 'A>B n:m' where the prior cures B first."""
    out = []
    prio = model.get("_prio", {})
    for ch, d in model["votes"]["strong"].items():
        for pair, v in d.items():
            a, b = pair.split(">")
            back = d.get(f"{b}>{a}", {}).get("n", 0)
            if v["n"] > back and prio.get(a, 26) > prio.get(b, 26):
                out.append(f"{ch}:{pair} {v['n']}:{back}")
    return out


def summary_table(results):
    o = ["SUMMARY (one row per opponent; votes = strong/weak pairwise cure-order votes; eat = busy median s)",
         f"  {'opponent':12}{'class':13}{'logs':>5}{'cures':>6}{'votes':>8}{'eat':>7}{'tree>=':>8}  "
         f"{'against the prior':30}{'replay softlock / truelock (current | model)':>46}"]
    for m, r in results:
        e = ((m["clocks"].get("eat") or {}).get("busy_gaps") or {}).get("median")
        tr = ((m["clocks"].get("tree") or {}).get("gaps") or {}).get("min")
        brk = ", ".join(prior_breaks(m)) or "-"
        rp = "-"
        if r:
            cells = []
            for p in ("current", "model"):
                xs = []
                for lk in ("softlock", "truelock"):
                    x = r["policies"].get(p, {}).get(lk)
                    xs.append("-" if not x else (f"{x['median_s']}s {x['reached']}" if x["median_s"] is not None else "0"))
                cells.append("/".join(xs))
            rp = " | ".join(cells) + f" of {r['seeds']}"
        o.append(f"  {m['opponent']:12}{(m['class'] or '?'):13}{m['logs']:>5}{m['cure_events']:>6}"
                 f"{str(m['strong_votes']) + '/' + str(m['weak_votes']):>8}{str(e or '-'):>7}{str(tr or '-'):>8}  {brk[:30]:30}{rp:>46}")
    return "\n".join(o)


def report_gaps(gaps):
    o = ["DATA GAPS (the kb does not have these)"]
    for g in gaps:
        o.append(f"  [{g['layer']}] {g['class']} / {g['ability']}: {g['missing']} -> {g['who']}")
    return "\n".join(o)


def measure_clocks(layers, by_name):
    """Our action clock per our class, pooled over every log given (OURS)."""
    gaps = {}
    for logs in by_name.values():
        for meta, rows in logs:
            d = layers.delivery_for(meta.get("our_class"), clock=(0, ""))
            if d is None:
                continue
            _, casts = d.gives(meta, rows)
            gaps.setdefault(meta["our_class"], []).extend(b - a for a, b in zip(casts, casts[1:]) if b - a <= 4.0)
    for cls, g in gaps.items():
        if len(g) >= 3:
            layers.clock_of[cls] = (round(statistics.median(g), 3), f"OURS {cls} action median n={len(g)}, all logs given")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("logs", nargs="*")
    ap.add_argument("--json", action="store_true", help="print machine-readable JSON instead of the report")
    ap.add_argument("--seeds", type=int, default=50)
    ap.add_argument("--horizon", type=float, default=60.0)
    ap.add_argument("--class", dest="opp_class", default=None, help="the opponent's class, if the log cannot tell")
    ap.add_argument("--gaps", action="store_true", help="list the data gaps of the universal and class layers")
    ap.add_argument("--no-replay", action="store_true")
    a = ap.parse_args(argv)
    layers = Layers()
    by_name = {}
    for path in a.logs:
        with open(path, encoding="utf-8", errors="replace") as f:
            meta, rows = parse_log(f)
        if not meta["opponent"] or not rows:
            print(f"{path}: no opponent or no rows; skipped", file=sys.stderr)
            continue
        by_name.setdefault(meta["opponent"], []).append((meta, rows))
    measure_clocks(layers, by_name)
    results = []
    for name, logs in by_name.items():
        model = learn_opponent(logs, layers, a.opp_class)
        ours = [m.get("our_class") for m, _ in logs]
        d = layers.delivery_for(max(set(ours), key=ours.count))
        rep = None if a.no_replay or d is None else replay(model, layers, d, a.seeds, a.horizon)
        results.append((model, rep))
    gaps = data_gaps(layers.class_rows, layers.universal) if a.gaps else None
    if a.json:
        out = {"opponents": [], "gaps": gaps}
        for model, rep in results:
            m = {k: v for k, v in model.items() if not k.startswith("_")}
            m["replay"] = rep
            out["opponents"].append(m)
        print(json.dumps(out, indent=1, sort_keys=True, default=lambda x: sorted(x) if isinstance(x, set) else str(x)))
    else:
        print(summary_table(results) + "\n\n" + "\n\n".join(report(m, r) for m, r in results))
        if gaps is not None:
            print("\n" + report_gaps(gaps))
    return 0


if __name__ == "__main__":
    sys.exit(main())
