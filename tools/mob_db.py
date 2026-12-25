"""The denizens of the tower: what each one does to us, measured. Local only, except the small table for the package.

denizen_deaths.py answers "what killed us": it reads the death logs. This tool answers "what does this denizen do": every attack line, its damage by
type, its afflictions, its rhythm. It writes, beside the wade database (.wades):

    mobs.db    sources (a file that was read, its size and time), attacks (one row for each attack of a denizen: the measurement, it GROWS),
               traits (follow, heal and shield counts of one source); and, made new at each run: mob, mob_attack, mob_damage, mob_aff, meta
    mobs/      the reading: README.md (the top list and the fit) and one page for each family

    python -B tools/mob_db.py [build] [--profile DIR] [--out DIR] [--db PATH]
    python -B tools/mob_db.py show "lesser water elemental"
    python -B tools/mob_db.py export            # kb/mechanics/denizen-blows.json and the Lua table of the package, from mobs.db; merged with the
                                                # committed table, the better measured row of each denizen (--replace: this computer's data alone)
    python -B tools/mob_db.py --check           # CI: the Lua table is what the JSON gives, its size, no private name; with a mobs.db here also a
                                                # WARNING (never a failure) when the table is behind it

SOURCES, the best first:
  raw    a raw wade record (tools/wade_raw.py): every line with its time, gmcp afflictions, the ids in the room. The stored ones and the open one.
  death  a death log of the client (<profile>/wades/deaths/<date>.txt; not the out_ ones). Skipped when a raw record holds the same minutes.
  hits   wades.db `hits`: sum, count and biggest of a ripple, by denizen and type. Its denizen is the last one the client saw NAMED, so a blow of a
         second denizen can be under the wrong name. It is used for the scaling fit, the ripples and the totals, never for a blow of an attack.

WHO OWNS A DAMAGE ROW. The rows between two prompts are one block. `Health lost: N (type).` belongs to the line before it, over the rows that only say
what happened to the blow (SKIP). That line must name a denizen, and must not be ours (OURS). It does NOT have to say "you": "A lesser water elemental
rears up and crashes down on itself like a roiling tide, sending a wave of freezing spray in all directions." does not, and it is the blow that kills.
A line that names nobody is the second part of an attack in the same block, or the ground (ENV), or it stays unnamed and is counted as that.
AN AFFLICTION is given to an attack only when its block holds the attack of ONE denizen; else it is counted as `unsure`.
ROOM-WIDE is what the WORDS say ("in all directions", "the room"), or a line that never says you/your. We wade alone: no second victim proves it.
THE INTERVAL is the time between two attacks while ONE denizen of that name stands in the room. With k of them, k x the gap is the second best and is
kept apart (`every_k`). Death logs do not know who stands in the room, so they give no interval.
THE RHYTHM goes in steps with "Denizen speed increased by" (= ripple div 5): about 2.0 s from +5 to +9, about 1.5 s from +10 (Season 3; in Season 2 1.5 s came at +8: `old_beat`) (`rhythm`, the middle of the denizens that stood
alone). So a gap is scaled to the speed of reference before the gaps of two speeds go together.
A FAST KIND (v4.7.847, `fast`: most bosses, and some strong kinds) does not slow down below +5 as the others do: 2.0 s there too. Its gaps are not scaled there, and its row says so.
THE LEVEL is WADE STATUS, "Denizen levels increased by". It is the same for each wade at one ripple, so a death log gets it from its ripple.

THE NUMBERS ARE DAMAGE TO US: after our armour, our resistances and our boons. For another player they are wrong by a factor that his own hits give
(basher/020 ataxiaMobs learns it); what stays true is the type, and how big a blow is against the usual blow (`x`).
"""
import argparse
import collections
import contextlib
import functools
import glob
import json
import math
import os
import random
import re
import sqlite3
import statistics
import sys
import time

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import denizen_deaths as dd  # noqa: E402
import wade_raw  # noqa: E402

PARSER = 2                  # raise it when the reading of a line changes: every source that still exists is read again
REF = 200                   # the reference level (ripple 26): a blow in the table is "at levels increased by 200"
GAP = (0.4, 20.0)           # a shorter gap is one action with two lines, a longer one is not its rhythm
ENOUGH = 8                  # blows of one type (or attacks, for a rate) below which a number is "not enough data"
ENOUGH_GAPS = 5
SEASON_3 = time.mktime((2026, 12, 19, 0, 0, 0, 0, 0, -1))
REF_SPEED = 6               # "Denizen speed increased by" of the reference (ripples 30 to 34)
ROUGH = 20                  # hits in the ripple totals that a denizen with no attack line needs
FOLLOW_WITHIN = 15.0

DAMAGE = re.compile(r"^Health lost: (\d+) \((.+?)\)\.$")
LIMB = re.compile(r"damage to your [a-z ]+\.$")
SKIP = re.compile(r"^(Your (shield|paragon|armour|\w+ tattoo) .*(absorb|damage)|Your immunity shields|The massive trauma to your head|You are confused as to the effects|You have been slain)|"
                  + LIMB.pattern)
OURS = re.compile(r"^\(*(you |as you |your |time wreaks ruin|the corpse of |damage dealt|flames engulf|you have |health lost)|'s form begins to atrophy|"
                  r"quickly reforms, leaving no|struggles to retain a cohesive form|falls out of your|before your eyes|your attack|fall on your reflection|as you (sweep|swing|cast)|from the \w+\.$|to your level from|magical shield|\b(is|are) here\b|,? you (unleash|dig into)", re.I)
FELT = re.compile(r"^(You (feel|find|hear|see|are|watch|stare|stagger|scream|writhe)|Your (muscles|thoughts|heart|skin|head|vision|blood|mind|body|flesh|stomach|ears))\b")     # "You feel yourself sinking into ... a disfigured ghost's eyeless sockets"
ENV = (("burning ground", re.compile(r"^The roaring inferno engulfs you")), ("burning", re.compile(r"^Flames lick around you|^You are on fire")),
       ("thorns", re.compile(r"^The vicious thorns rake you")), ("impaled", re.compile(r"^Your health continues to drain away as your impaled")),
       ("explosion of a corpse", re.compile(r"^The corpse of .+ erupts in a violent explosion")),
       ("lightning of the affix Agoraphobic", re.compile(r"^A bolt of incandescent lightning spears down from above")),
       ("ceiling of the affix Claustrophobic", re.compile(r"^The earth heaves, violently launching you skyward")),
       ("lava", re.compile(r"^You splash into boiling lava|boiling grasp of the lava")), ("smoke", re.compile(r"^You are engulfed in smoke")),
       ("our own hand", re.compile(r"^You (use your \w+ foot to stomp on|drive a clenched fist into your gut)")))
YOU = re.compile(r"\byou(r|rs|rself)?\b", re.I)
ROOM = re.compile(r"in all directions|\bthe (whole |entire )?room\b|\bits foes\b|\bhis foes\b|\bher foes\b|everyone|all (who|those|present)|all around (it|him|her)\b|into the air\.|"
                  r"everything within reach|irradiating the location|outward in a shockwave|through the room|flooding the room", re.I)
SHIELD_UP = re.compile(r"^A nearly invisible magical shield forms around (.+?)\.$")
DEPTH = re.compile(r"^You wade (\d+) ripples? deep into the tides")
SPEED = re.compile(r"^Denizen speed increased by:\s+(\d+)")
LEVELS = re.compile(r"^Denizen levels increased by:\s+(\d+)")
SLAIN = re.compile(r"^You have been slain by ")
# THE ONGOING EFFECTS OF THE RIPPLE (the affixes). The maintainer, 2026-12-15: "You need to also account for the wade ongoing effects because they denizens
# may just be afflicting us due to those". So each row keeps the effects of its ripple, and an affliction is the denizen's own only after they are out.
# `line`: the game's own line when the effect fires (OURS, 40 death logs and the first raw record, 2026-12-15: under Meldscorned 257 of 257
# depressions, retributions and shadowmadnesses came in a block with its line, and 0 in the 102 hits without it). An effect whose line is NOT in the block
# did not fire there. `gives`: what it can give; a set that is too wide only moves an affliction to "not known".
MENTAL = {"agoraphobia", "anorexia", "claustrophobia", "confusion", "dementia", "dizziness", "epilepsy", "hallucinations", "impatience", "loneliness", "lovers",
          "masochism", "pacified", "paranoia", "recklessness", "shyness", "stupidity", "stuttering", "vertigo", "amnesia", "fear", "transfixation", "hypochondria",
          "indifference", "guilt", "addiction", "generosity", "justice", "diminished", "depression", "retribution", "shadowmadness"}
VENOM = {"paralysis", "asthma", "slickness", "clumsiness", "weariness", "anorexia", "recklessness", "sensitivity", "stupidity", "dizziness", "shyness", "nausea",
         "darkshade", "addiction", "haemophilia", "scytherus", "selarnia", "voyria", "disloyalty", "sleeping", "blackout", "epilepsy", "prone",
         "crippledleftarm", "crippledrightarm", "crippledleftleg", "crippledrightleg"}
LIMBS = {"broken" + side + limb for side in ("left", "right") for limb in ("arm", "leg")} | {"crippled" + side + limb for side in ("left", "right") for limb in ("arm", "leg")}
COLD = {"shivering", "frozen", "hypothermia"}
EFFECTS = {
    "Meldscorned": ("Your own shadow betrays you", {"depression", "retribution", "shadowmadness", "parasite", "healthleech", "hypochondria"}),
    "Khentimen's Enmity": ("You contract a plague most vile", {"flushings", "mycalium", "pyramides", "sandfever", "rebbies"}),
    "Alchemical": ("Your body convulses as your humours are tempered", {"temperedsanguine", "temperedcholeric", "temperedmelancholic", "temperedphlegmatic"}),
    "Iceblood": ("Frost prickles along your flesh", COLD),
    "Mindworm": ("Your mind aches with a new malady", MENTAL),
    "Venomous": ("Your blood seethes as deadly venom infects your system", VENOM),
    "Claustrophobic": ("The earth heaves, violently launching you skyward", {"concussion", "stun", "damagedhead", "mangledhead", "prone"}),
    "Agoraphobic": ("A bolt of incandescent lightning spears down from above", {"epilepsy", "paralysis", "stun", "fulminated"}),
    "Blazing": ("The roaring inferno engulfs you", {"burning"}),
    "Ricketts": ("Your brittle bones crack as your attack connects", LIMBS | {"prone"}),       # OUR attack, not the denizen's
    "Crushing": (None, {"skullfractures", "crackedribs", "wristfractures", "torntendons"}),    # no line captured: every block of its ripples can be its
    "Rimewrought": (None, COLD), "Torrential": (None, set()),
    "Tundral": (None, COLD),        # no line of it is known, and 483 hits of others under it gave none: kept as "can", so nobody is credited too much
    "Tenderised Flesh": (None, {"tenderskin", "sensitivity"}), "Outcast": (None, {"disloyalty"}), "Apathetic": (None, {"indifference"}),
    # Volcanic (Season 3, ripple 50+) burns with the line of Blazing (OURS, 2026-12-22, 72 ticks), and `marks` knows one name for a line: no line here, so
    # a burning in its ripples is "can be its".
    "Volcanic": (None, {"burning"}),
    "Bravado": (None, {"recklessness"}), "Famine": (None, {"hunger"}), "Haemophiliac": (None, {"haemophilia"}), "Sanctioned Wade": (None, {"weakened"}),
}
# Not an affliction: what an effect does to a blow or to us. A hazard has its line in ENV.
HAZARD_OF = {"burning ground": "Blazing", "lightning of the affix Agoraphobic": "Agoraphobic", "ceiling of the affix Claustrophobic": "Claustrophobic",
             "explosion of a corpse": "Last Word", "thorns": "Suffering of Abbadon"}
# The type of the blow of each of them. `hits` credits a blow to the only denizen in the room also when its line names nobody, so in a ripple with the
# effect a cell of this type can be the hazard's: "elite mhun keeper: fire, 13 hits, mean 871" was 13 ticks of the inferno. Such a cell is never used.
HAZARD_TYPE = {"Blazing": "fire", "Volcanic": "fire", "Agoraphobic": "electricity", "Claustrophobic": "physical blunt", "Last Word": "unblockable", "Suffering of Abbadon": "physical cutting"}
AFFIX_ROW = re.compile(r"^([A-Z][A-Za-z' -]+): {2,}\S")
PERMANENT = re.compile(r"permanent (\w+)")
IMMUNE = re.compile(r"^Your immunity shields you from (\w+)\.")
NOT_GIVEN = {"blindness", "deafness", "insomnia", "bleeding"}       # ours, or counted as damage
SEVERITY = re.compile(r"\s*\(\d+\)$")

FAMILIES = (  # the first that matches the name; a name that no row knows is "other"
    ("elemental", r"elemental"),
    ("wyrm", r"\bwyrm\b|\bdragon\b|\bdrake\b"),
    ("angel", r"\bangel(ic)?\b|\bseraph|\bcherub|\bterias\b"),
    ("nightmare", r"nightmare|dream horror|\bhorror\b"),
    ("daemon", r"\bd(a)?emon(ic)?\b|\bimp\b|hellspawn|hellcat|hellhound|\bfiend\b|\bchaos\b"),
    ("undead", r"undead|ghost|spectr|skelet|zombie|vampire|death knight|thrall|\bsoul\b|wraith|lich\b|revenant|osterrych|monstrosity of flesh|\bshade\b"),
    ("logosmas", r"hohoho|hahaha|halfling|reindeer|snowman|\belf\b|giacinto|ironbeard|seasone|magnanimous"),
    ("life and priests", r"\bof life\b|celepharn|haruspex|acolyte|priest"),
    ("fae", r"unsidhe|\bsidhe\b|\bfae\b|sprite|nymph|satyr|lyaeus|drunk bar patron|ramean|arcadian"),
    ("soldier", r"soldier|guard|archer|knight|lancer|squire|constable|legionnaire|warrior|scout"),
    ("beast", r"\b(lion|basilisk|bear|wolf|hound|bloodhound|faehound|centipede|spider|spiderling|python|snake|rattlesnake|sidewinder|adder|toad|piranha|nautilus|"
              r"morsuleus|scorpion|boar|bat|rat|crab|shark|eagle|eel|tiger|beetle|wasp|bee|ant|mantis|crocodile|serpent|mongrel|ashbeast|fernbeast|wildcat|panther|"
              r"puma|jaguar|worm|lizard|sheep|goat|crow|vulture|condor|grouse|duck|oryx|buffalo|elephant|mammoth|grizzly|flyer|manticore|cockatrice|jackalope|"
              r"pyrapede|lycopod|banovaettr|culuma|prowler|dirangi|gohlbrorn|bainligor|glubber|whelp|treemite)\b"),
    ("construct and plant", r"malagma|servitor|treekin|\btree\b|lichen|vine\b|slime|shards|specimen|aberration|mutant"),
    ("humanoid", r"gnoll|centaur|ogre|troll|ettin|goblin|dwar(f|ven)|mhun|horkval|assassin|monk\b|inmate|pirate|deckhand|sailor|boy\b|shaman|mage\b|shaman|"
                 r"exemplar|jester|lunatic|swordsman|infantryman|berserker|enforcer|hunter|maid\b|villager|slave|detective|inspector|cabalist|cultist|scientist|"
                 r"mystic|warrior|tash'la|vertani|ormyrr|astrologer|witch|wizard|duke|handmaiden|nahar|merman|selkie|wendigo|\bman\b|woman"),
)
FAMILIES = tuple((n, re.compile(r, re.I)) for n, r in FAMILIES)


def family(name):
    return next((f for f, rx in FAMILIES if rx.search(name)), "other")


def signature(text, name):
    """The attack line with its denizen as <d> and its numbers as #: two spellings of one attack are one attack."""
    low = re.sub(r"\s+", " ", text.lower())
    return re.sub(r"\d+", "#", re.sub(r"\b(?:(?:a|an|the) )?" + re.escape(name) + r"\b", "<d>", low))


@functools.lru_cache(None)
def pets():
    return dd.own_pets()


@functools.lru_cache(None)
def short_affs():
    """{what our prompt prints: the affliction}, from the client's own table (008_Affliction_Colouring). One that stands for two is left out."""
    path = glob.glob(os.path.join(ROOT, "src_new", "**", "008_Affliction_Colouring.lua"), recursive=True)
    out, twice = {}, set()
    if path:
        with open(path[0], encoding="utf-8") as f:
            for aff, short in re.findall(r'^\s*(\w+)\s*=\s*\{\s*"[^"]*"\s*,\s*"([^"]+)"\s*\}', f.read(), re.M):
                if out.setdefault(short, aff) != aff:
                    twice.add(short)
    return {k: v for k, v in out.items() if k not in twice}


# --------------------------------------------------------------------------- one block of lines
class Names:
    """Which denizen does a line name? A name in the room wins over a name we only know, and the longest name wins. A line that uses another name for
    it ("a vicious piranha", for a school of bloodthirsty piranha) is found by the last word of a name in the room, when only one name has that word."""
    def __init__(self, names, pets=()):
        self.all, self.rx, self.pets = set(names), None, pets

    def add(self, name):
        if name not in self.all and len(name) >= 4:
            self.all.add(name)
            self.rx = None

    def pet(self, text):
        return any(k in text.lower() for k in self.pets)

    def find(self, text, here=()):
        low = text.lower()
        best = max((n for n in here if n in low and re.search(r"\b" + re.escape(n) + r"\b", low)), key=len, default=None)
        if best:
            return best
        if self.rx is None:
            self.rx = re.compile(r"\b(" + "|".join(re.escape(n) for n in sorted(self.all, key=lambda n: (-len(n), n))) + r")\b") if self.all else re.compile(r"(?!)")
        m = self.rx.search(low)
        if m:
            return m.group(1)
        last = {n for n in here if re.search(r"\b" + re.escape(n.split()[-1]) + r"\b", low)}
        return last.pop() if len(last) == 1 else None


def owner_of(lines, i, names, here):
    """(index, name) of the attack that a damage row at i belongs to, or (None, why not)."""
    other_damage = False                            # did a damage row stand between? Then a hazard above it has its own
    for j in range(i - 1, -1, -1):
        line = lines[j][1]
        if DAMAGE.match(line):
            other_damage = True
            continue
        if SKIP.search(line):
            continue
        env = next((n for n, rx in ENV if rx.search(line)), None)
        if env and not other_damage:
            return None, env
        if env:                                     # the ceiling between the fire and the smoke of one attack
            continue
        if line.startswith("Damage dealt"):
            return None, "unnamed"
        name = names.find(line, here)
        if name:
            if not OURS.search(line) or FELT.match(line):
                return j, name
            return None, "unnamed"
        if names.pet(line):
            return None, "our pet"
    return None, "unnamed"


def block_attacks(lines, names, here=()):
    """The attacks in one block. lines: [(t, text)]. Returns (attacks, other): an attack is {t, name, text, dmg}, other is [(kind, amount, type, line)]
    with kind = one of ENV's names, "bleeding", "our pet" or "unnamed", and the line right before the damage (None when a damage row or nothing is there)."""
    owner, other = {}, []

    def attack(i, name):
        return owner.setdefault(i, {"t": lines[i][0], "name": name, "text": lines[i][1], "dmg": []})

    for i, (_, text) in enumerate(lines):
        m = DAMAGE.match(text)
        if not m:
            continue
        j, name = owner_of(lines, i, names, here)
        if j is not None and m.group(2) != "raw":
            attack(j, name)["dmg"].append((int(m.group(1)), m.group(2)))
        else:
            line = lines[i - 1][1] if i and not DAMAGE.match(lines[i - 1][1]) and not SKIP.search(lines[i - 1][1]) else None
            other.append(("bleeding" if m.group(2) == "raw" else name, int(m.group(1)), m.group(2), line))
    for i, (_, text) in enumerate(lines):                           # an attack with no damage: it names one, it speaks to us, and it is not ours
        if i not in owner and YOU.search(text) and not OURS.search(text) and not DAMAGE.match(text) and not SKIP.search(text) and '"' not in text:
            name = names.find(text, here)
            if name and not any(rx.search(text) for _, rx in ENV):
                attack(i, name)
    return [owner[i] for i in sorted(owner)], other


# --------------------------------------------------------------------------- the two formats as events
def marks_of(lines):
    """The effects whose own line is in this block: the game says that they fired here."""
    return sorted(name for name, (line, _) in EFFECTS.items() if line and any(x.startswith(line) for _, x in lines))


class Source:
    """What one file gives: attacks, hazards (damage that no denizen's line owns), loose (afflictions with no denizen's line at the same moment),
    nameless (lines that name nobody; learn() can find whose they are) and traits {(name, ripple, effects)}."""
    def __init__(self):
        self.attacks, self.hazards, self.loose, self.nameless, self.span = [], [], [], [], (None, None)
        self.bad = []                               # rows that are not what they should be ("T null"): skipped, and said
        self.traits = collections.defaultdict(lambda: {"seen": 0, "left": 0, "followed": 0, "delay": [], "targets": 0, "heals": 0, "away": 0, "heal_max": 0, "shields": 0})

    def block(self, t, lines, gained, names, here, about):
        """One block (the rows between two prompts). gained: the afflictions that came in it. about: ripple, level, speed, fx (None: not known), maxhp."""
        if not lines and not gained:
            return []
        found, rest = block_attacks(lines, names, here)
        marks = marks_of(lines)
        gained = set(gained) - NOT_GIVEN | {m.group(1) for m in (IMMUNE.match(x) for _, x in lines) if m and m.group(1) != "that"}
        hit = [a for a in found if a["dmg"]]
        giver = None
        if len({a["name"] for a in found}) == 1 and len({a["text"] for a in hit}) <= 1:
            giver = (hit or found)[-1]
            giver["affs"] = sorted(gained)
        elif gained:                                # nobody's line, or two attackers: the text says which of the two for each affliction
            self.loose += [dict(about, t=t, aff=a, marks=marks, why="two attackers" if found else "no denizen's line", line=(lines[0][1][:120] if lines else "")) for a in sorted(gained)]
        slain = any(SLAIN.match(x) for _, x in lines)
        for a in found:
            a.update(about, marks=marks, last=int(slain), alive=None, who=None)       # the blow that killed us shows only the health that was left: no measurement
            self.attacks.append(a)
        for kind, amount, typ, line in rest:
            self.hazards.append(dict(about, t=t, kind=kind, amount=amount, type=typ, marks=marks))
            if kind == "unnamed" and line and not re.match(r"^\(*(you|your|as you)\b", line, re.I):
                self.nameless.append(dict(about, t=t, text=line, dmg=[[amount, typ]], marks=marks, here=sorted(here)))
        return found


def read_raw(path, names, levels, fx_at=lambda ripple: None):
    """The Source of one raw record. fx_at(ripple): the effects that the wade log wrote down, for a part or a reload that begins inside a ripple."""
    out = Source()
    room, here, maxhp, where = None, {}, None, {"ripple": None, "level": None, "speed": None, "fx": None}
    hit_by, left, target_hp, known, name_of, first, last = {}, {}, {}, set(), {}, None, None
    lines, gained, items, moved, listing = [], set(), [], None, False
    trait = lambda n: out.traits[(n, where["ripple"], tuple(where["fx"]) if where["fx"] is not None else None)]

    def arrive(i, name, t):
        n = dd.norm(name)
        here[i] = name_of[i] = n
        names.add(n)
        if i not in known:
            known.add(i)
            trait(n)["seen"] += 1
        if i in left and left[i][0] != room:
            if t - left[i][1] <= FOLLOW_WITHIN:
                trait(n)["followed"] += 1
                trait(n)["delay"].append(round(t - left[i][1], 2))
            del left[i]

    def denizen(it):
        a = it.get("attrib") or ""
        return "m" in a and "d" not in a and it.get("name") and not names.pet(it["name"])

    for t, _n, kind, text in wade_raw.rows(path):
        if kind == "head":
            continue
        first, last = first or t, t
        if kind == "#" and text.startswith("state "):           # the start of a part, and after a reload: WADE STATUS comes only with the next ripple
            m = re.search(r'"ripple":(\d+)', text)
            n = int(m.group(1)) if m else 0
            if n and n != where["ripple"]:
                where = {"ripple": n, "level": levels.get(n, level_of(n)), "speed": n // 5, "fx": [] if n < 5 else fx_at(n)}
        elif kind == "|":
            lines.append((t, text))
            m = DEPTH.match(text)
            if text == "GO!":
                where, listing = {"ripple": None, "level": None, "speed": None, "fx": None}, False        # a new ripple: WADE STATUS says which
            elif m:
                n = int(m.group(1))
                if n != where["ripple"]:
                    where = {"ripple": n, "level": levels.get(n, level_of(n)), "speed": None, "fx": [] if n < 5 else None}     # no effect before ripple 5
            elif LEVELS.match(text):
                where = dict(where, level=int(LEVELS.match(text).group(1)))
            elif SPEED.match(text):
                where = dict(where, speed=int(SPEED.match(text).group(1)))
            elif text == "Ongoing effects:":
                listing, where = 2, dict(where, fx=[])
            elif listing and text.startswith("-----"):
                listing -= 1                        # one rule above the list, one below
            elif listing and AFFIX_ROW.match(text):
                where = dict(where, fx=sorted(set(where["fx"] or []) | {AFFIX_ROW.match(text).group(1)}))
        elif kind == "+aff":
            gained.update(SEVERITY.sub("", a.strip()) for a in text.split("  ") if a.strip())
        elif kind == "V":
            m = re.search(r"\bmaxhp=(\d+)", text)
            maxhp = int(m.group(1)) if m else maxhp
        elif kind == "R":
            m = re.search(r'"num":\s*(\d+)', text)
            moved = int(m.group(1)) if m else moved
        elif kind == "I":
            verb, _, body = text.partition(" ")
            try:
                body = json.loads(body)
                for it in body if isinstance(body, list) else [body] if body else []:
                    it["id"], (it.get("attrib") or "").lower(), (it.get("name") or "").lower()      # each is read below
                items.append((verb, body))
            except (ValueError, TypeError, AttributeError, KeyError):
                out.bad.append("%s %s" % (kind, text[:60]))
        elif kind == "T":
            try:
                x = json.loads(text)
                i, hp = str(x.get("id")), int(str(x.get("hpperc") or "-1").rstrip("%"))
            except (ValueError, TypeError, AttributeError):
                out.bad.append("%s %s" % (kind, text[:60]))
                continue
            if hp < 0 or i not in name_of:
                continue
            x = trait(name_of[i])
            if i not in target_hp:
                x["targets"] += 1
            elif hp - target_hp[i][0] >= 3:
                x["heals" if target_hp[i][1] == room else "away"] += 1       # did we stand with it all the time since the last reading?
                x["heal_max"] = max(x["heal_max"], hp - target_hp[i][0])
            target_hp[i] = (hp, room)
        elif kind == "P":
            before = collections.Counter(here.values())
            if moved is not None and moved != room:
                for i, n in here.items():
                    if t - hit_by.get(n, 0) <= FOLLOW_WITHIN:
                        trait(n)["left"] += 1
                        left[i] = (room, t)
                room = moved
                target_hp = {i: (hp, None) for i, (hp, _) in target_hp.items()}
                here.clear()
            for verb, body in items:
                if verb == "list":
                    here.clear()
                    for it in body if isinstance(body, list) else []:
                        if denizen(it):
                            arrive(str(it["id"]), it["name"], t)
                elif isinstance(body, dict) and verb == "add" and denizen(body):
                    arrive(str(body["id"]), body["name"], t)
                elif isinstance(body, dict) and verb == "remove":
                    here.pop(str(body.get("id")), None)
            for _, x in lines:
                m = SHIELD_UP.match(x)
                if m and dd.norm(m.group(1)) in names.all:
                    trait(dd.norm(m.group(1)))["shields"] += 1
            count = before | collections.Counter(here.values())
            for a in out.block(t, lines, gained, names, tuple(count), dict(where, maxhp=maxhp)):
                ids = [i for i, n in here.items() if n == a["name"]]
                a.update(alive=count.get(a["name"]) or None, who=ids[0] if len(ids) == 1 else None)
                hit_by[a["name"]] = a["t"]
            lines, gained, items, moved = [], set(), [], None
    out.block(last or 0, lines, gained, names, tuple(here.values()), dict(where, maxhp=maxhp))      # a part that ends inside a block
    out.span = (first, last)
    return out


def read_death(path, names, ripple, level, short, maxhp=None, fx=None):
    """The Source of one death log. fx: the effects of its ripple, None when nobody wrote them down."""
    out, lines, had = Source(), [], None
    about = {"ripple": ripple, "level": level, "speed": None, "fx": sorted(fx) if fx is not None else None, "maxhp": maxhp}
    rows = dd.parse_log(dd.read_lines(path))
    slain = [i for i, r in enumerate(rows) if r["kind"] == "slain"]
    # A ripple with lives has no GO! between its deaths, so the log of the second death also holds the first: that part is in the first one's log.
    for r in rows[slain[-2] + 1 if len(slain) > 1 else 0:]:
        if r["kind"] == "prompt":
            now = {short.get(re.sub(r"\(\d+\)$", "", w)) for w in r["affs"].split()} - {None}
            out.block(r["t"], lines, now - had if had is not None else (), names, (), about)
            lines, had = [], now
        elif r["kind"] in ("game", "damage", "immune", "hidden", "slain"):
            lines.append((r["t"], r["text"]))
    out.block(lines[-1][0] if lines else 0, lines, (), names, (), about)            # the blow that killed us has no prompt after it
    return out


# --------------------------------------------------------------------------- whose affliction is it
def proof(row, aff, permanent=()):
    """What this attack can say about `aff`: "clean" (no effect of the ripple gives it, or the one that does says so with a line and that line is not here),
    "effect" (an effect that gives it fired here, or could have with no word of it) or "unknown" (the effects of the ripple are not known)."""
    if row["fx"] is None:
        return "unknown"
    if aff in permanent:
        return "effect"
    for name in row["fx"]:
        line, gives = EFFECTS.get(name, (None, ()))
        if aff in gives and (line is None or name in row["marks"]):
            return "effect"
    return "clean"


def verdicts(rows):
    """{affliction: {"clean": [given, attacks], "effect": [...], "unknown": [...], "says": own | effect | not known | rare}} of the attacks `rows`.
    own: 3 times and one attack in five, with no effect that can give it. effect: it comes only with one. not known: never seen enough without one."""
    out = {}
    for aff in sorted({a for r in rows for a in r["affs"]}):
        c = {"clean": [0, 0], "effect": [0, 0], "unknown": [0, 0]}
        for r in rows:
            x = c[proof(r, aff, r.get("permanent") or ())]
            x[0] += aff in r["affs"]
            x[1] += 1
        given_, n = c["clean"]
        if given_ >= 3 and given_ >= 0.2 * n:
            c["says"] = "own"
        elif c["effect"][0] >= 3 and n >= ENOUGH and given_ <= 0.05 * n:
            c["says"] = "effect"
        elif c["effect"][0] + c["unknown"][0] >= 3 and n < ENOUGH:
            c["says"] = "not known"
        else:
            c["says"] = "rare"
        out[aff] = c
    return out


# --------------------------------------------------------------------------- the store
DB = """
create table if not exists sources(key text primary key, kind text, sig text, parser int, class text, wade int, first real, last real, attacks int, read_at real);
create table if not exists attacks(src text, t real, name text, sig text, text text, dmg text, affs text, ripple int, level int, speed int, fx text, marks text,
  alive int, who text, maxhp int, last int);
create index if not exists attacks_src on attacks(src);
create table if not exists hazards(src text, t real, kind text, amount int, type text, ripple int, level int, fx text, marks text, maxhp int);
create table if not exists loose(src text, t real, aff text, ripple int, fx text, marks text, why text, line text);
create table if not exists nameless(src text, t real, sig text, text text, dmg text, ripple int, level int, fx text, marks text, near text);
create table if not exists traits(src text, name text, ripple int, fx text, seen int, left int, followed int, delay text, targets int, heals int, away int,
  heal_max int, shields int);
create table if not exists names(name text primary key);
"""
MADE_NEW = """
drop table if exists mob;
drop table if exists mob_attack;
drop table if exists mob_damage;
drop table if exists mob_aff;
drop table if exists effect;
drop table if exists meta;
create table mob(name text primary key, family text, attacks int, blows int, sources int, ripples int, killed int, at_death int, deaths int, every real,
  every_n int, every_how text, total int, share real, enough int, record text);
create table mob_attack(name text, sig text, example text, how text, n int, room text, median real, p90 real, biggest int, median_ref real);
create table mob_damage(name text, type text, n int, median real, p90 real, biggest int, median_ref real, biggest_ref real, share real);
create table mob_aff(name text, sig text, aff text, says text, clean_n int, clean_of int, effect_n int, effect_of int, unknown_n int, unknown_of int);
create table effect(name text primary key, record text);
create table meta(key text primary key, value text);
"""
PER_SOURCE = ("attacks", "hazards", "loose", "nameless", "traits")


def near_names(row, attacks, span=15.0):
    return sorted(set(row["here"]) | {a["name"] for a in attacks if abs(a["t"] - row["t"]) <= span and a["dmg"]})


def forget(db, key):
    for table in PER_SOURCE:
        db.execute("delete from %s where src = ?" % table, (key,))
    db.execute("delete from sources where key = ?", (key,))


def put(db, key, kind, sig, cls, wade, got, now):
    j = lambda x: json.dumps(x) if x is not None else None
    forget(db, key)
    db.execute("insert into sources values(?,?,?,?,?,?,?,?,?,?)", (key, kind, sig, PARSER, cls, wade, got.span[0], got.span[1], len(got.attacks), now))
    db.executemany("insert into attacks values(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                   [(key, a["t"], a["name"], signature(a["text"], a["name"]), a["text"], j(a["dmg"]), j(a.get("affs") or []), a["ripple"], a["level"], a["speed"],
                     j(a["fx"]), j(a["marks"]), a.get("alive"), a.get("who"), a["maxhp"], a["last"]) for a in got.attacks])
    db.executemany("insert into hazards values(?,?,?,?,?,?,?,?,?,?)",
                   [(key, h["t"], h["kind"], h["amount"], h["type"], h["ripple"], h["level"], j(h["fx"]), j(h["marks"]), h["maxhp"]) for h in got.hazards])
    db.executemany("insert into loose values(?,?,?,?,?,?,?,?)", [(key, x["t"], x["aff"], x["ripple"], j(x["fx"]), j(x["marks"]), x["why"], x["line"]) for x in got.loose])
    db.executemany("insert into nameless values(?,?,?,?,?,?,?,?,?,?)",
                   [(key, r["t"], re.sub(r"\d+", "#", r["text"].lower()), r["text"], j(r["dmg"]), r["ripple"], r["level"], j(r["fx"]), j(r["marks"]),
                     j(near_names(r, got.attacks))) for r in got.nameless])
    db.executemany("insert into traits values(?,?,?,?,?,?,?,?,?,?,?,?,?)",
                   [(key, n, ripple, j(list(fx) if fx is not None else None), x["seen"], x["left"], x["followed"], j(x["delay"]), x["targets"], x["heals"], x["away"],
                     x["heal_max"], x["shields"]) for (n, ripple, fx), x in got.traits.items() if any(x.values())])


def file_sig(path):
    st = os.stat(path)
    return "%d %d" % (st.st_size, int(st.st_mtime))


def raw_files(profile, stores):
    """{record name: path}. stores: the folders with a raw/ (.wades; a trial run with --out also reads the one beside its wades.db). The other computer's records too (wade_raw.every_record)."""
    return wade_raw.every_record(profile, stores)


def speed_odd(src):
    """The ripples whose "Denizen speed increased by" is not ripple div 5: the client computes it so (basher/021)."""
    return sorted({r for r, v in src.execute("select ripple, dspeed from ripples where dspeed is not null") if v != r // 5})


def levels_of(src):
    return dict(src.execute("select ripple, max(dlevel) from ripples where dlevel is not null group by ripple"))


def effects_of(src):
    """{(wade, ripple): [effects]} of every ripple whose list was written down. One below 5 has none (kb/mechanics/mnemosyne-affixes.md)."""
    out = collections.defaultdict(set)
    for wade, ripple, affix in src.execute("select wade, ripple, affix from affixes"):
        out[(wade, ripple)].add(affix)
    return {k: sorted(v) for k, v in out.items()}


def read_sources(db, src, profile, out, now, budget=60.0, stores=None):
    """Read each file that is new or changed. Returns the number of files left for the next run (the budget is seconds)."""
    start, left = time.time(), 0
    names = Names({n for n, in db.execute("select name from names")} | dd.known_names(src, pets()), pets())
    levels, short, fx = levels_of(src), short_affs(), effects_of(src)
    have = {k: (s, p) for k, s, p in db.execute("select key, sig, parser from sources")}
    def broken(key, e):
        """One broken file must not stop the others; what we have of it stays."""
        wade_raw.log(out, "mobs: %s cannot be read: %s: %s" % (key, type(e).__name__, e))
    wades = src.execute("select started, id from wades where started is not null order by started").fetchall()
    for name, path in sorted(raw_files(profile, stores or [out]).items(), reverse=True):        # the newest first
        sig = file_sig(path)
        if have.get(name) == (sig, PARSER):
            continue
        if time.time() - start > budget:
            left += 1
            continue
        m = re.match(r"^\d{4}-\d\d-\d\d_\d{6}_(\w+?)(?:_part\d+)?\.log$", name)
        began = time.strptime(name[:17], "%Y-%m-%d_%H%M%S") if m else None
        try:
            # the wade by the clock of the first row, not of the name: a part has the name of the whole record
            head = next((t for t, _, k, _ in wade_raw.rows(path) if k != "head"), time.mktime(began) if began else 0)
            wade = next((i for t, i in reversed(wades) if t <= head + 60), None)
            got = read_raw(path, names, levels, lambda ripple: fx.get((wade, ripple)))
        except Exception as e:
            broken(name, e)
            left += 1
            continue
        if got.bad:
            wade_raw.log(out, "mobs: %s: %s skipped, the first: %s" % (name, dd.plural(len(got.bad), "row"), got.bad[0]))
        put(db, name, "raw", sig, m.group(1) if m else None, wade, got, now)
    spans = db.execute("select first, last from sources where kind = 'raw' and first is not null").fetchall()
    inside = lambda t: t is not None and any(a <= t <= b for a, b in spans)
    classes = {r[0]: (r[1], r[2]) for r in src.execute("select id, class, maxhp from wades")}
    for wade, ripple, t, detail in src.execute("select wade, ripple, t, detail from deaths").fetchall():
        log = (json.loads(detail or "{}") or {}).get("log")
        path = os.path.join(profile, "wades", log) if profile and log else None
        key = log and "death/" + os.path.basename(log)
        if key and inside(t):                                  # the raw record has the same minutes, and more
            forget(db, key)
            continue
        if not path or not os.path.isfile(path):
            continue                                           # the client keeps the newest 200: what we read of an older one stays
        sig = file_sig(path)
        if have.get(key) == (sig, PARSER):
            continue
        if time.time() - start > budget:
            left += 1
            continue
        cls, maxhp = classes.get(wade, (None, None))
        try:
            got = read_death(path, names, ripple, levels.get(ripple, level_of(ripple)) if ripple else None, short, maxhp,
                                                         fx.get((wade, ripple), [] if ripple and ripple < 5 else None))
        except Exception as e:
            broken(key, e)
            left += 1
            continue
        put(db, key, "death", sig, cls, wade, got, now)
    db.executemany("insert or ignore into names values(?)", [(n,) for n in names.all])
    return left


# --------------------------------------------------------------------------- the numbers
def quantile(v, q):
    v = sorted(v)
    return v[min(len(v) - 1, int(math.ceil(q * len(v))) - 1)] if v else None


def learn(db):
    """{line that names nobody: the denizen}: the one name that was near it nearly each time (9 of 10, 4 times or more), when no other was too."""
    seen = collections.defaultdict(list)
    for sig, near in db.execute("select sig, near from nameless"):
        seen[sig].append(json.loads(near))
    out = {}
    for sig, rows in seen.items():
        c = collections.Counter(n for r in rows for n in r)
        always = [n for n, k in c.items() if k >= 0.9 * len(rows)]
        if len(rows) >= 4 and len(always) == 1:
            out[sig] = always[0]
    return out


GROUPS = {"physical": ("physical cutting", "physical blunt"),
          "other": ("fire", "cold", "electricity", "magical", "psychic", "poison", "asphyxiation")}


# WHAT THE GAME SAYS AN EFFECT DOES TO A BLOW (BASE), for the effects that our own wades cannot prove yet: `proven` wants 10 ripples or more of 3 wades.
# A number that they prove for a type takes its place (`with_stated`), and the page says which of the two a number is.
#   Feeble Spirit      "you take 40% more physical damage" (WADE STATUS, 2026-12-21). OURS, 308 hits of single attacks of ripple 40 and deeper, each line
#                      against itself without the effect: x1.33 (95% 1.26 to 1.41, 26 lines of attack, 2 wades), so 1.4 is inside.
#   Prey on the Weak   "reduces your resistance to damage by 25%" (classleads 179). ASSUMED to be a quarter more damage of every type that a resistance
#                      lowers; we never met it, and its critical hits (up to x2, how often is not known) are not in the number.
STATED = {
    "Feeble Spirit": dict.fromkeys(GROUPS["physical"], 1.4),
    "Prey on the Weak": dict.fromkeys(GROUPS["physical"] + GROUPS["other"], 1.25),
}


def group_of(kind):
    return next((g for g, k in GROUPS.items() if kind in k), "none")


def fit(series, rounds=200, seed=7):
    """The growth b of a blow, blow = a x (1 + b x level), from series that differ in nothing but the level. series: [(cluster, [(level, value, weight)])].
    Least squares on the logarithm inside each series, so `a` (the attack, our armour, our boons) drops out. The interval is a bootstrap over clusters
    (the wades). Returns None with fewer than 5 series. r2 is the part of the scatter inside the series that the level explains."""
    use = [(c, [(lv, math.log(v), w) for lv, v, w in rows if v > 0]) for c, rows in series]
    use = [(c, rows) for c, rows in use if len({r[0] for r in rows}) > 1]
    if len(use) < 5:
        return None
    grid = [b / 10000 for b in range(0, 301, 2)]

    def cost(rows, b):
        y = [(v - math.log(1 + b * lv), w) for lv, v, w in rows]
        total = sum(w for _, w in y)
        mean = sum(a * w for a, w in y) / total
        return sum(w * (a - mean) ** 2 for a, w in y)
    table = [[cost(rows, b) for b in grid] for _, rows in use]
    weight = sum(w for _, rows in use for _, _, w in rows)
    best = lambda idx: min(range(len(grid)), key=lambda k: sum(table[i][k] for i in idx))
    k = best(range(len(use)))
    clusters = collections.defaultdict(list)
    for i, (c, _) in enumerate(use):
        clusters[c].append(i)
    rnd, names = random.Random(seed), sorted(clusters)
    boot = sorted(grid[best([i for c in rnd.choices(names, k=len(names)) for i in clusters[c]])] for _ in range(rounds))
    zero, at = sum(t[0] for t in table), sum(t[k] for t in table)
    return {"b": grid[k], "lo": boot[int(0.05 * rounds)], "hi": boot[int(0.95 * rounds) - 1], "r2": round(1 - at / zero, 2) if zero else 0.0,
            "scatter": round(math.exp(math.sqrt(at / weight)) - 1, 3), "series": len(use), "points": sum(len(r) for _, r in use), "wades": len(clusters)}


def named(mob):
    return mob and not mob.startswith("~") and mob not in ("?", "not named")


def hit_cells(src, fx):
    """(wade, ripple, denizen, type, n, total, biggest) of `hits` that can be a denizen's: named, not bleeding ("raw"), and not the type of a hazard that an
    effect of that ripple brings. From ripple 5 on a ripple with no list of effects can have had any of them, so the types of the hazards are left out there too."""
    for wade, ripple, mob, kind, n, total, big_ in src.execute("select wade, ripple, mob, kind, n, total, biggest from hits"):
        if not named(mob) or kind == "raw" or not n:
            continue
        on = fx.get((wade, ripple))
        if on is None and (ripple or 0) >= 5:
            on = HAZARD_TYPE
        if any(HAZARD_TYPE.get(e) == kind for e in on or ()):
            continue
        yield wade, ripple, dd.norm(mob), kind, n, total, big_ or 0


def fits(src, db, levels, fx):
    """The growth for the two groups of damage types. From `hits` (the mean blow of a denizen and type in a ripple, inside ONE wade) and, when the raw
    records give enough, from single attacks inside one record."""
    out = {}
    for group, kinds in GROUPS.items():
        by = collections.defaultdict(list)
        for wade, ripple, name, kind, n, total, _ in hit_cells(src, fx):
            if n >= 3 and kind in kinds and ripple in levels:
                by[(wade, name, kind)].append((levels[ripple], total / n, min(n, 20)))
        out[group] = {"hits": fit([(k[0], v) for k, v in by.items()])}
        one = collections.defaultdict(list)
        for s, name, sig, dmg, level in db.execute("select a.src, a.name, a.sig, a.dmg, a.level from attacks a join sources s on s.key = a.src "
                                                    "where s.kind = 'raw' and a.level is not null and a.last = 0"):
            for amount, kind in json.loads(dmg):
                if kind in kinds:
                    one[(re.sub(r"_part\d+", "", s), name, sig, kind)].append((level, amount, 1))
        out[group]["attacks"] = fit([(k[0], v) for k, v in one.items() if len(v) >= 3])
    return out


def growth(f):
    """{type: b} that the tables use: the fit on `hits`, and 0 when it does not show a growth (its interval begins at 0) or there is none (unblockable)."""
    return {kind: shown(f, g) for g, kinds in GROUPS.items() for kind in kinds}


def shown(f, group):
    h = f[group]["hits"]
    return h["b"] if h and h["lo"] > 0 else 0.0


def to_ref(amount, kind, level, b):
    k = b.get(kind, 0.0)
    return amount * (1 + k * REF) / (1 + k * level) if level is not None else amount


def proven(factors):
    """{effect: {type: ratio}} of the changes that the tables use: one type of damage, 15% or more, 10 ripples or more, and the 99.8% interval is on one
    side of 1. Hundreds of comparisons are made, so a weaker one is expected by chance."""
    out = collections.defaultdict(dict)
    for (name, kind), v in factors.items():
        if v["change"] and kind != "all":
            out[name][kind] = v["ratio"]
    return dict(out)


def refuted(factors):
    """{(effect, type)}: a stated number that lies outside what we measured, from as much as a proven one needs. It would divide our own blows too (`ref_of`)."""
    return {(name, kind) for name, kinds in STATED.items() for kind, ratio in kinds.items()
            for v in [factors.get((name, kind))] if v and v["with"] >= 10 and v["wades"] >= 3 and not v["lo"] <= ratio <= v["hi"]}


def with_stated(change, factors=None):
    """The proven changes, and the stated ones of the types that have no proven number, unless our measurement (`factors`, blow_factors) speaks against it."""
    out, no = {}, refuted(factors or {})
    for name in set(change) | set(STATED):
        out[name] = {**{k: r for k, r in STATED.get(name, {}).items() if (name, k) not in no}, **change.get(name, {})}
    return out


def ref_of(amount, kind, level, effects_on, b, factors):
    """A blow at levels +REF in a ripple with no effect that changes this type."""
    for name in effects_on or ():
        amount /= factors.get(name, {}).get(kind, 1)
    return to_ref(amount, kind, level, b)


def blow_factors(src, levels, b, fx, rounds=200):
    """{(effect, "all" or a type): {ratio, lo, hi, with, wades}}: how much bigger the mean blow of a ripple is with the effect than without it, after the denizen,
    its type, the level and the wade (our armour and boons) are taken out. 98% interval (99.8% for a change), resampled by wade. Only ripples whose effects were written down."""
    cells = []
    for wade, ripple, name_, kind, n, total, _ in hit_cells(src, fx):
        if n >= 3 and group_of(kind) != "none" and ripple in levels and (wade, ripple) in fx:
            cells.append([(name_, kind), (wade, group_of(kind)), math.log(to_ref(total / n, kind, levels[ripple], b)), min(n, 20), set(fx[(wade, ripple)]), kind, wade])
    count = collections.Counter(c[0] for c in cells)
    cells = [c for c in cells if count[c[0]] > 1]

    def residuals(known=()):
        """What is left of each cell when the denizen and the wade are out; known: [(effect, type, log ratio)] taken out first."""
        y = [c[2] - sum(d for name, kind, d in known if name in c[4] and kind in ("all", c[5])) for c in cells]
        mob_, wade_ = collections.defaultdict(float), collections.defaultdict(float)
        for _ in range(12):
            for at, table, rest in ((0, mob_, wade_), (1, wade_, mob_)):
                acc = collections.defaultdict(lambda: [0.0, 0.0])
                for c, v in zip(cells, y):
                    acc[c[at]][0] += c[3] * (v - rest[c[1 - at]])
                    acc[c[at]][1] += c[3]
                for k, (s, w) in acc.items():
                    table[k] = s / w
        return [(v - mob_[c[0]] - wade_[c[1]], c[3], c[4], c[5], c[6]) for c, v in zip(cells, y)]
    left = residuals()
    out, rnd = {}, random.Random(11)
    wades = sorted({r[4] for r in left})

    def sums(rows, name, kind):
        """{wade: [value x weight and weight with the effect, the same without it]}. A resample of wades needs only these: 400 comparisons with up to 1,200
        resamples took 15 s when each one walked the rows again."""
        s = {w: [0.0, 0.0, 0.0, 0.0] for w in wades}
        for r, w, f, k, wade in rows:
            if kind in ("all", k):
                at = 0 if name in f else 2
                s[wade][at] += r * w
                s[wade][at + 1] += w
        return s

    def ratio(s, drawn=wades):
        a, aw, z, zw = (sum(s[w][i] for w in drawn) for i in range(4))
        return math.exp(a / aw - z / zw) if aw and zw else None
    for name in sorted({f for r in left for f in r[2]}):
        for kind in ("all",) + GROUPS["other"] + GROUPS["physical"]:
            has = [r for r in left if name in r[2] and kind in ("all", r[3])]
            if len(has) < 5 or len({r[4] for r in has}) < 3:
                continue
            def interval(rounds_, tail):
                boot = sorted(x for x in (ratio(own, rnd.choices(wades, k=len(wades))) for _ in range(rounds_)) if x)
                return (boot[int(tail * len(boot))], boot[len(boot) - 1 - int(tail * len(boot))]) if len(boot) >= rounds_ // 2 else (0.0, 99.0)
            own = sums(left, name, kind)
            k = ratio(own)
            if k is None:
                continue
            lo, hi = interval(rounds, 0.01)
            if len(has) >= 10 and abs(k - 1) >= 0.1 and (lo > 1 or hi < 1):
                lo, hi = interval(5 * rounds, 0.001)             # hundreds of comparisons: a change must hold in 998 of 1,000 resamples
            if abs(k - 1) >= 0.1 and (lo > 1 or hi < 1):         # a denizen or a wade met mostly with the effect hides a part of it: fit the three together
                whole = math.log(k)
                for _ in range(8):
                    step = math.log(ratio(sums(residuals([(name, kind, whole)]), name, kind)) or 1)
                    whole += step
                    if abs(step) < 0.002:
                        break
                k, lo, hi = math.exp(whole), lo ** (whole / math.log(k)), hi ** (whole / math.log(k))
            out[(name, kind)] = {"ratio": round(k, 2), "lo": round(lo, 2), "hi": round(hi, 2), "with": len(has), "wades": len({r[4] for r in has}),
                                 "change": len(has) >= 10 and abs(k - 1) >= 0.15 and (lo > 1 or hi < 1)}
    return out


def effects(db, src, fx, factor):
    """What each ongoing effect adds, in our records: {name: record}."""
    attacks = [(json.loads(f), json.loads(m), json.loads(a)) for f, m, a in db.execute(
        "select fx, marks, affs from attacks where fx is not null and dmg <> '[]'")]
    loose = [(json.loads(f), json.loads(m), a, why) for f, m, a, why in db.execute("select fx, marks, aff, why from loose where fx is not null")]
    ticks = collections.defaultdict(list)
    for s, t, kind, amount, typ, maxhp, sk, on in db.execute(
            "select h.src, h.t, h.kind, h.amount, h.type, h.maxhp, s.kind, h.fx from hazards h join sources s on s.key = h.src order by h.src, h.t"):
        if kind in HAZARD_OF:
            owner = "Volcanic" if kind == "burning ground" and "Volcanic" in json.loads(on or "[]") else HAZARD_OF[kind]      # one line, two effects
            ticks[owner].append((s, t, amount, typ, maxhp if sk == "raw" else None))
    deaths, killers, faced = collections.Counter(), collections.defaultdict(collections.Counter), collections.Counter()
    for wade, ripple, killer in src.execute("select wade, ripple, killer from deaths"):
        for e in fx.get((wade, ripple), ()):
            deaths[e] += 1
            killers[e][dd.norm(killer)] += 1
    band = lambda r: min(r // 10, 4)
    died = collections.Counter((w, r) for w, r in src.execute("select wade, ripple from deaths"))
    per = collections.defaultdict(lambda: [0, 0])
    for k in fx:
        per[band(k[1])][0] += died[k]
        per[band(k[1])][1] += 1
    expected = collections.Counter()
    for k, names in fx.items():
        for e in names:
            faced[e] += 1
            expected[e] += per[band(k[1])][0] / per[band(k[1])][1]
    out = {}
    for name in sorted(set(faced) | {e for f, _, _ in attacks for e in f}):
        line, gives = EFFECTS.get(name, (None, set()))
        on = [(m, a) for f, m, a in attacks if name in f]
        fired = [a for m, a in on if name in m]
        got = collections.Counter(x for a in fired for x in a if x in gives)
        off = collections.Counter(x for m, a in on if name not in m for x in a if x in gives)
        alone = collections.Counter(a for f, m, a, why in loose if name in m and a in gives)
        tick = ticks.get(name, [])
        gaps = [y[1] - x[1] for x, y in zip(tick, tick[1:]) if x[0] == y[0] and 1 < y[1] - x[1] < 20]
        share = [100.0 * x[2] / x[4] for x in tick if x[4]]
        out[name] = {"ripples": faced[name], "deaths": deaths[name], "expected": round(expected[name], 1), "killers": killers[name].most_common(4),
                     "hits": len(on), "fired": len(fired) if line else None, "gives": got.most_common(8), "without_line": off.most_common(5), "no_attack": alone.most_common(5),
                     "tick": {"n": len(tick), "median": round(statistics.median(x[2] for x in tick)), "max": max(x[2] for x in tick), "type": collections.Counter(x[3] for x in tick).most_common(1)[0][0],
                              "every": round(statistics.median(gaps), 1) if len(gaps) >= ENOUGH_GAPS and quantile(gaps, 0.75) <= 1.1 * quantile(gaps, 0.25) else None,
                              "gaps": len(gaps),
                              "pct": round(statistics.median(share), 1) if len(share) >= ENOUGH else None} if tick else None,
                     "blow": {k: v for (e, k), v in factor.items() if e == name}}
    return out


def room_wide(text, name):
    """'words' when the line says it, 'not at us' when it never speaks to us, else None."""
    if ROOM.search(text):
        return "words"
    return None if YOU.search(text) else "not at us"


def stats(values):
    return {"n": len(values), "median": round(statistics.median(values)), "p90": round(quantile(values, 0.9)), "max": round(max(values))} if values else {"n": 0}


def old_beat(t, speed):
    """A gap of ripples 40 to 49 from before Season 3: the game made the denizens there slower (classleads 179 #6), so it says nothing about now."""
    return speed in (8, 9) and t is not None and t < SEASON_3


def rhythm(rows):
    """{speed: (seconds between two attacks, denizens)}: the middle of the denizens whose own median gap is known at that speed. rows: {name: attacks}."""
    gaps = collections.defaultdict(lambda: collections.defaultdict(list))
    for name, rs in rows.items():
        for a, b in zip(rs, rs[1:]):
            if a[0] == b[0] and a[2] == b[2] == 1 and a[3] is not None and a[3:] == b[3:] and GAP[0] < b[1] - a[1] < GAP[1]:
                gaps[a[3]][name].append(b[1] - a[1])
    out = {}
    for speed, per in sorted(gaps.items()):
        mids = [statistics.median(g) for g in per.values() if len(g) >= ENOUGH_GAPS]
        if len(mids) >= 5:
            out[speed] = (round(statistics.median(mids), 2), len(mids))
    return out


def at_speed(beat, speed):
    """The factor of a gap at the reference speed against one at `speed`: the beat of the nearest measured speed that is not higher."""
    if not beat or speed is None:
        return 1.0
    near = lambda s: beat[max((k for k in beat if k <= s), default=min(beat))][0]
    return near(REF_SPEED) / near(speed)


FAST, ORDINARY = 2.25, 3.75      # s, at speeds +1 to +4: the gaps of a kind lie at 2.0 or at 2.5 to 3.5 (2026-12-24, 74 kinds: no median between 2.13 and 2.39)


def fast(rows):
    """Does this denizen attack about every 2 s (or faster) also at speeds +1 to +4, where the others need 2.5 to 3.5 s? rows as for `intervals`.
    ENOUGH lone gaps there, their middle at FAST or under, and two fast ones for each ordinary one: with an ordinary kind of which one gap in three
    is short, 8 gaps pass by chance in 2 of 100. A gap over ORDINARY is a line that we did not count (2 x 2.0) and speaks for neither."""
    gaps = [b[1] - a[1] for a, b in zip(rows, rows[1:])
            if a[0] == b[0] and a[2] == b[2] == 1 and a[2:] == b[2:] and len(a) > 3 and a[3] in (1, 2, 3, 4) and GAP[0] < b[1] - a[1] < GAP[1]]
    short = sum(g <= FAST for g in gaps)
    return len(gaps) >= ENOUGH and statistics.median(gaps) <= FAST and short >= 2 * sum(FAST < g <= ORDINARY for g in gaps)


def fast_beat(beat):
    """The beat of a fast kind: never slower than at the reference speed."""
    return {s: (v * min(1.0, at_speed(beat, s)), n) for s, (v, n) in beat.items()} if beat else beat


def intervals(rows, beat=None):
    """rows: [(src, t, alive, speed, id)] of one denizen, in order (id: the one that stands there; a walk to the next one is no rhythm); a gap is scaled to REF_SPEED with `beat` (rhythm). Returns (every, n, how): 'alone' = the median gap with one in the room; 'several' = with k in the
    room each of them attacks once in the time between an attack and the k-th after it; or (None, the gaps alone that there are, None)."""
    alone, several, run = [], [], []
    for row in rows + [(None, 0, None)]:
        if run and (row[0] != run[-1][0] or row[2:] != run[-1][2:]
                    or not (0 if row[2] and row[2] > 1 else GAP[0] / 4) <= row[1] - run[-1][1] < GAP[1]):
            k, f = run[0][2], at_speed(beat, run[0][3] if len(run[0]) > 3 else None)
            if k == 1:
                alone += [f * (b[1] - a[1]) for a, b in zip(run, run[1:]) if b[1] - a[1] > GAP[0]]
            elif k and len(run) >= 2 * k:
                several += [f * (b[1] - a[1]) for a, b in zip(run, run[k:]) if b[1] - a[1] > GAP[0]]
            run = []
        run.append(row)
    if len(alone) >= ENOUGH_GAPS:
        return round(statistics.median(alone), 1), len(alone), "alone"
    if len(several) >= 2 * ENOUGH_GAPS:
        return round(statistics.median(several), 1), len(several), "several"
    return None, len(alone), None


def permanents(src):
    """{wade: [(ripple, affliction, boon)]}: a boon with a price ("but you suffer permanent nausea"). It gives the affliction, no denizen does."""
    cost = {b: PERMANENT.findall(t.lower()) for b, t in src.execute("select boon, description from library") if t}
    out = collections.defaultdict(list)
    for wade, ripple, boon in src.execute("select wade, ripple, boon from boons"):
        out[wade] += [(ripple, a, boon) for a in cost.get(boon, ())]
    return out


def aggregate(db, src, now):
    levels, fx = levels_of(src), effects_of(src)
    f = fits(src, db, levels, fx)
    b = growth(f)
    learned, price = learn(db), permanents(src)
    factor = blow_factors(src, levels, b, fx)
    measured = proven(factor)
    change = with_stated(measured, factor)
    for name, kind in sorted(refuted(factor)):
        v = factor[(name, kind)]
        print("  %s, %s: the game's number x%s is outside our x%.2f to x%.2f (%d ripples): not used" % (name, kind, STATED[name][kind], v["lo"], v["hi"], v["with"]))
    wade_of = dict(db.execute("select key, wade from sources"))
    rows = collections.defaultdict(list)
    for s, t, name, sig, text, dmg, affs, ripple, level, speed, ef, marks, alive, who, last in db.execute(
            "select src, t, name, sig, text, dmg, affs, ripple, level, speed, fx, marks, alive, who, last from attacks order by src, t"):
        rows[name].append({"src": s, "t": t, "sig": sig, "text": text, "dmg": json.loads(dmg), "affs": json.loads(affs), "ripple": ripple, "level": level, "speed": speed,
                           "fx": json.loads(ef) if ef is not None else None, "marks": json.loads(marks), "alive": alive, "who": who, "last": last, "how": "named",
                           "permanent": {a for r, a, _ in price.get(wade_of.get(s), ()) if ripple is None or r is None or r <= ripple}})
    for s, t, sig, text, dmg, ripple, level, ef, marks in db.execute("select src, t, sig, text, dmg, ripple, level, fx, marks from nameless order by src, t"):
        if sig in learned:
            rows[learned[sig]].append({"src": s, "t": t, "sig": sig, "text": text, "dmg": json.loads(dmg), "affs": [], "ripple": ripple, "level": level, "speed": None,
                                       "fx": json.loads(ef) if ef is not None else None, "marks": json.loads(marks), "alive": None, "who": None, "last": 0, "how": "learned"})
    hits, places, all_damage = collections.defaultdict(dict), collections.defaultdict(lambda: collections.defaultdict(dict)), 0
    all_damage = src.execute("select coalesce(sum(total), 0) from hits").fetchone()[0]
    for wade, ripple, name, kind, n, total, big_ in hit_cells(src, fx):
        h = hits[name].setdefault(kind, [0, 0, 0])
        h[0], h[1], h[2] = h[0] + n, h[1] + total, max(h[2], big_)
        places[name][(wade, ripple)][kind] = (n, round(total / n), big_)
    killed, at_death, deaths = collections.Counter(), collections.Counter(), 0
    killed_under = collections.defaultdict(list)
    for wade, ripple, killer, dens, detail in src.execute("select wade, ripple, killer, denizens, detail from deaths"):
        deaths += 1
        k = dd.norm(killer)
        killed[k] += 1
        killed_under[k].append((ripple, fx.get((wade, ripple))))
        det = json.loads(detail or "{}") or {}
        for n in {dd.norm(n) for n in json.loads(dens or "{}")} | {dd.norm(h[3]) for h in det.get("hits") or [] if len(h) > 3 and h[3]} | {k}:
            at_death[n] += 1
    traits = collections.defaultdict(collections.Counter)
    for name, ef, seen, left, followed, targets, heals, away, top, shields in db.execute(
            "select name, fx, seen, left, followed, targets, heals, away, heal_max, shields from traits"):
        x, on = traits[name], json.loads(ef) if ef is not None else None
        x.update(seen=seen, shields=shields)
        if on is None or "Prey" in on:                 # "All denizens are trackers and will chase should you flee.": not its own following
            x.update(left_prey=left, followed_prey=followed)
        else:
            x.update(left=left, followed=followed)
        if on is not None and "Sanguine Restoration" not in on:      # "Pools of blood shall heal nearby denizens."
            x.update(targets=targets, heals=heals, away=away)
            x["heal_max"] = max(x["heal_max"], top)
    beat_rows = {n: [(r["src"], r["t"], r["alive"], r["speed"], r["who"]) for r in rs if r["how"] == "named" and (r["dmg"] or r["affs"]) and not old_beat(r["t"], r["speed"])]
                 for n, rs in rows.items()}
    beat = rhythm(beat_rows)
    records = {}
    for name in sorted(set(rows) | set(hits) | (set(killed) - dd.NOT_DENIZENS)):
        if dd.is_pet(name, pets()) or not name:
            continue
        mine = rows.get(name, [])
        works = {r["sig"] for r in mine if r["dmg"] or r["affs"]}
        mine = [r for r in mine if r["sig"] in works]
        for r in mine:
            r["total"] = sum(d for d, _ in r["dmg"])
            r["ref"] = sum(ref_of(d, k, r["level"], r["fx"], b, change) for d, k in r["dmg"])
        blows = [r for r in mine if r["dmg"] and not r["last"]]
        types = {}
        everything = sum(r["total"] for r in blows)
        for kind in sorted({k for r in blows for _, k in r["dmg"]}):
            v = [(d, ref_of(d, kind, r["level"], r["fx"], b, change)) for r in blows for d, k in r["dmg"] if k == kind]
            types[kind] = dict(stats([x for x, _ in v]), median_ref=round(statistics.median(y for _, y in v)), max_ref=round(max(y for _, y in v)),
                               share=round(sum(x for x, _ in v) / everything, 3))
        by_sig = collections.OrderedDict()
        for r in mine:
            by_sig.setdefault(r["sig"], []).append(r)
        lines = []
        for sig, rs in by_sig.items():
            hit = [r for r in rs if r["dmg"] and not r["last"]]
            lines.append({"sig": sig, "example": rs[0]["text"], "how": rs[0]["how"], "n": len(rs), "blow": stats([r["total"] for r in hit]),
                          "ref": round(statistics.median(r["ref"] for r in hit)) if hit else None,
                          "ref_max": round(max(r["ref"] for r in hit)) if hit else None,
                          "types": sorted({k for r in hit for _, k in r["dmg"]}),
                          "main": collections.Counter({k: sum(d for r in hit for d, x in r["dmg"] if x == k) for r in hit for _, k in r["dmg"]}).most_common(1)[0][0] if hit else None,
                          "room": room_wide(rs[0]["text"], name), "affs": verdicts(rs),
                          "fx": collections.Counter("+".join(r["fx"]) or "none" if r["fx"] is not None else "not known" for r in rs).most_common(8)})
        lines.sort(key=lambda x: (-(x["blow"].get("median") or 0) * x["blow"]["n"], x["sig"]))
        steps = [(r["src"], r["t"], r["alive"], r["speed"], r["who"]) for r in mine if r["how"] == "named"]
        quick = fast(steps)
        own_beat = fast_beat(beat) if quick else beat
        every, every_n, how = intervals(steps, own_beat)
        tr, h = traits.get(name, collections.Counter()), hits.get(name, {})
        rip = sorted({r for _, r in places.get(name, ())} | {r["ripple"] for r in mine if r["ripple"]})
        total = sum(v[1] for v in h.values())
        records[name] = {
            "name": name, "family": family(name), "attacks": len(mine), "blows": len(blows), "sources": len({r["src"] for r in mine}),
            "ripples": len(places.get(name, ())), "ripple_range": [rip[0], rip[-1]] if rip else None,
            "blow": dict(stats([r["total"] for r in blows]), ref=round(statistics.median(r["ref"] for r in blows)) if blows else None,
                         ref_max=round(max(r["ref"] for r in blows)) if blows else None),
            "types": types, "lines": lines,
            "every": every, "every_n": every_n, "every_how": how, "fast": quick,
            "every_at": {s: round(every / at_speed(own_beat, s), 1) for s in sorted({r["speed"] for r in mine if r["speed"] is not None})} if every else {},
            "follow": [tr["followed"], tr["left"], tr["followed_prey"], tr["left_prey"]], "heal": [tr["heals"], tr["targets"], tr["heal_max"], tr["away"]],
            "shield": [tr["shields"], tr["seen"]], "killed": killed[name], "killed_under": killed_under.get(name, []), "at_death": at_death[name], "deaths": deaths,
            "total": total, "share": round(total / all_damage, 4) if all_damage else 0.0,
            "places": [{"wade": w, "ripple": r, "level": levels.get(r, level_of(r)), "fx": fx.get((w, r)), "types": k} for (w, r), k in sorted(places.get(name, {}).items(), key=lambda x: -x[0][0])],
            "hits": {k: {"n": v[0], "mean": round(v[1] / v[0]) if v[0] else 0, "max": v[2], "share": round(v[1] / total, 3) if total else 0.0}
                     for k, v in sorted(h.items(), key=lambda x: -x[1][1])},
            "enough": len(blows) >= ENOUGH}
    usual = [r["blow"]["ref"] for r in records.values() if r["enough"]]
    eff = effects(db, src, fx, factor)
    meta = {"made": now, "fit": f, "growth": b, "usual": round(statistics.median(usual)) if usual else None, "deaths": deaths, "damage": all_damage,
            "shown": {g: shown(f, g) for g in GROUPS}, "learned": learned, "factors": change, "measured": measured, "rhythm": beat, "speed_odd": speed_odd(src), "fx_known": len(fx), "deaths_fx": sum(1 for v in killed_under.values() for _, e in v if e)}
    db.commit()
    db.execute("begin")                                     # the old tables go and the new ones come in one step: a fault leaves the last numbers
    for statement in MADE_NEW.split(";"):
        if statement.strip():
            db.execute(statement)
    for r in records.values():
        r["x"] = round(r["blow"]["ref"] / meta["usual"], 2) if r["enough"] and meta["usual"] else None
        db.execute("insert into mob values(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                   (r["name"], r["family"], r["attacks"], r["blows"], r["sources"], r["ripples"], r["killed"], r["at_death"], deaths, r["every"], r["every_n"],
                    r["every_how"], r["total"], r["share"], int(r["enough"]), json.dumps(r)))
        db.executemany("insert into mob_attack values(?,?,?,?,?,?,?,?,?,?)",
                       [(r["name"], x["sig"], x["example"], x["how"], x["n"], x["room"], x["blow"].get("median"), x["blow"].get("p90"), x["blow"].get("max"), x["ref"])
                        for x in r["lines"]])
        db.executemany("insert into mob_damage values(?,?,?,?,?,?,?,?,?)",
                       [(r["name"], k, v["n"], v["median"], v["p90"], v["max"], v["median_ref"], v["max_ref"], v["share"]) for k, v in r["types"].items()])
        db.executemany("insert into mob_aff values(?,?,?,?,?,?,?,?,?,?)",
                       [(r["name"], x["sig"], a, c["says"], *c["clean"], *c["effect"], *c["unknown"]) for x in r["lines"] for a, c in x["affs"].items()])
    db.executemany("insert into effect values(?,?)", [(k, json.dumps(v)) for k, v in eff.items()])
    db.executemany("insert into meta values(?,?)", [(k, json.dumps(v)) for k, v in meta.items()])
    db.commit()
    meta["effects"] = eff
    return records, meta


# --------------------------------------------------------------------------- what protects us
TYPE_WORDS = {"physical cutting": "physical|cutting", "physical blunt": "physical|blunt", "electricity": "electric|electricity", "magical": "magic|magical"}
AFFIX_WORSE = {"poison": "Venomous (more kinds of venom; it no longer lowers our poison resistance since Season 3)", "fire": "Blazing (every room burns)", "cold": "Iceblood and Rimewrought (more freezing)"}


def protection(library):
    """({type: [(percent, boon)]}, {affliction: [boon]}) from the boons' own sentences. 100 = immunity. library: [(boon, description)]."""
    types, affs = collections.defaultdict(set), collections.defaultdict(list)
    kinds = [k for g in GROUPS.values() for k in g] + ["unblockable"]
    for boon, text in library:
        if not text or boon.startswith("("):
            continue
        for clause in re.split(r",? but |[.;]", text):
            low = clause.lower()
            if re.search(r"\b(lose|reduced by|weakness|your attacks)\b", low):
                continue
            parts = re.findall(r"(\d+)%((?:(?!\d+%).)*)", low)       # "... increased by 15% and you gain 10% cold resistance": each number with the words after it
            for kind in kinds:
                w = "(?:%s)" % TYPE_WORDS.get(kind, kind)
                if re.search(r"immun\w+ to %s damage" % w, low):
                    types[kind].add((100, boon))
                    continue
                after = re.search(r"\b%s resistance is increased by (\d+)%%" % w, low)
                if after:
                    types[kind].add((int(after.group(1)), boon))
                for n, words in parts:
                    if (kind != "unblockable" and "resistance" in words and re.search(r"\b%s\b|all damage" % w, words)
                            or kind == "unblockable" and "unblockable" in words and "less damage" in words):
                        types[kind].add((int(n), boon))
        m = re.search(r"immune to (?:the )?([a-z, ]+?)(?: afflictions?)?(?: by|\.|$)", text.lower())
        if m:
            for a in re.split(r",? and |, ", m.group(1)):
                affs[a.strip()].append(boon)
    return {k: sorted(v, key=lambda x: (-x[0], x[1])) for k, v in types.items()}, dict(affs)


def by_class(src, names):
    """How each class did in the ripples where one of `names` hit us: [(class, ripples, deaths to them, damage taken a ripple, lowest health)]."""
    rips = {(w, r) for w, r, mob in src.execute("select wade, ripple, mob from hits") if dd.norm(mob) in names}
    cls = dict(src.execute("select id, class from wades"))
    rows = collections.defaultdict(lambda: [0, 0, [], []])
    for w, r, din, low in src.execute("select wade, ripple, din, minhp from ripples"):
        if (w, r) in rips and cls.get(w):
            x = rows[cls[w]]
            x[0] += 1
            x[2].append(din or 0)
            if low is not None:
                x[3].append(low)
    for w, _r, killer in src.execute("select wade, ripple, killer from deaths"):
        if cls.get(w) in rows and dd.norm(killer) in names:
            rows[cls[w]][1] += 1
    return sorted(((c, x[0], x[1], round(statistics.median(x[2])), round(statistics.median(x[3])) if x[3] else None) for c, x in rows.items()),
                  key=lambda x: (x[2] / x[1], -x[1]))


# --------------------------------------------------------------------------- the reading
def big(n):
    return format(int(round(n)), ",")


def pct(a, b):
    return "%d%%" % round(100.0 * a / b) if b else "?"


def given(line, says="own"):
    """The afflictions of an attack line that are its own (verdicts)."""
    return [a for a, c in sorted(line["affs"].items(), key=lambda x: (-x[1]["clean"][0] - x[1]["effect"][0], x[0])) if c["says"] == says]


def aff_text(line):
    """Each affliction with its proof: `asthma 16/23` = given 16 times in 23 attacks that no effect can explain; `+3/5 with an effect` = the rest."""
    part = {"own": [], "effect": [], "not known": []}
    for a, c in sorted(line["affs"].items(), key=lambda x: (-x[1]["clean"][0] - x[1]["effect"][0], x[0])):
        if c["says"] in part:
            t = "%s %d/%d" % (a, *c["clean"])
            part[c["says"]].append(t + (" (+%d/%d with an effect that gives it)" % tuple(c["effect"]) if c["effect"][1] else "")
                                   + (" (+%d/%d, effects not known)" % tuple(c["unknown"]) if c["unknown"][0] else ""))
    return "; ".join("%s: %s" % ({"own": "its own", "effect": "FROM THE EFFECT", "not known": "NOT KNOWN whose"}[k], ", ".join(v)) for k, v in part.items() if v)


def in_words(r):
    """One denizen in plain words, each number with its sample."""
    name = ("an " if r["name"][0] in "aeiou" else "a ") + r["name"]
    if not r["attacks"]:
        kinds = ", ".join("%s %d%% (about %s a hit)" % (k, round(100 * v["share"]), big(v["mean"])) for k, v in list(r["hits"].items())[:3] if v["share"] >= 0.1)
        n = sum(v["n"] for v in r["hits"].values())
        return "%s: no attack line is recorded yet. From the totals of %d ripples (%d hits; one of them can be another denizen's): %s." % (
            name, r["ripples"], n, kinds or "no damage")
    if r["every"]:
        how = "one in the room" if r["every_how"] == "alone" else "several in the room, so less sure"
        when = ", ".join("%.1f s at speed +%s" % (v, s) for s, v in r["every_at"].items()) or "%.1f s" % r["every"]
        out = "%s: one attack every %s (%d gaps, %s)" % (name, when, r["every_n"], how)
    else:
        out = "%s: not enough data for how often it attacks (%d gaps with one in the room)" % (name, r["every_n"])
    parts = []
    for x in r["lines"][:6]:
        if not x["blow"]["n"] and not given(x):
            continue
        t = "%s of its attacks (n %d)" % (pct(x["n"], r["attacks"]), x["n"])
        if x["blow"]["n"]:
            t += ": %s %s, biggest %s" % (big(x["blow"]["median"]), " + ".join(x["types"]), big(x["blow"]["max"]))
        if r["every"] and x["n"] >= ENOUGH:
            t += ", about every %.0f s" % (max(r["every_at"].values(), default=r["every"]) * r["attacks"] / x["n"])
        if x["room"] == "words":
            t += ", for the WHOLE ROOM"
        if given(x):
            t += ", gives " + ", ".join(given(x))
        if given(x, "not known"):
            t += " (whose is not known: " + ", ".join(given(x, "not known")) + ")"
        parts.append(t)
    return out + ". " + "; ".join(parts) + "."


def counter(r, guard, immune):
    """What protects against it: the boons for its main types and for what it gives."""
    out = []
    types = sorted(r["types"].items(), key=lambda x: -x[1]["share"]) if r["types"] else list(r["hits"].items())
    for kind, v in [x for x in types if x[1]["share"] >= 0.15][:3]:
        boons = ", ".join("%s %s" % (b, "(immune)" if p == 100 else "%d%%" % p) for p, b in guard.get(kind, [])[:5]) or "no boon in the library"
        text = "%s (%d%% of its damage): %s" % (kind, round(100 * v["share"]), boons)
        if kind.startswith("physical"):
            text += "; full plate stops 51% (kb/mechanics/armour.md)"
        if kind in AFFIX_WORSE:
            text += "; worse with " + AFFIX_WORSE[kind]
        out.append(text)
    for a in sorted({a for x in r["lines"] for a in given(x)}):
        if immune.get(a):
            out.append("%s: %s" % (a, ", ".join(immune[a])))
    return out


def section(r, guard, immune):
    words = in_words(r)
    L = ["## " + r["name"], "", words[0].upper() + words[1:], ""]
    L.append("- Killed us %d times; there or hitting us at %d of %d deaths; seen in %d ripples%s; %.1f%% of all our damage taken." % (
        r["killed"], r["at_death"], r["deaths"], r["ripples"], " (%d to %d)" % tuple(r["ripple_range"]) if r["ripple_range"] else "", 100 * r["share"]))
    if not r["enough"]:
        L.append("- NOT ENOUGH DATA for a typical blow: %d blows with their own line, %d are needed." % (r["blows"], ENOUGH))
    elif r["x"]:
        L.append("- A typical blow is %.1f times the usual blow of a denizen at the same level (%s against %s, at levels +%d)." % (
            r["x"], big(r["blow"]["ref"]), big(r["blow"]["ref"] / r["x"]), REF))
    if r["killed_under"]:
        L.append("- It killed us under: %s." % "; ".join("ripple %s %s" % (n, " + ".join(e) if e else "none" if e == [] else "(effects not written down)") for n, e in r["killed_under"]))
    f, h, sh = r["follow"], r["heal"], r["shield"]
    L.append("- Follows us without the effect Prey: %s%s. Gains health in the fight: %s; after we stepped out: %s. Magical shield: %s." % (
        "%d of the %d times that we left one that had hit us" % (f[0], f[1]) if f[1] >= 5 else "not enough data (%d of %d)" % (f[0], f[1]),
        "; with Prey %d of %d" % (f[2], f[3]) if f[3] else "",
        "%d rises in %d targets" % (h[0], h[1]) if h[1] >= 5 else "not enough data (%d in %d targets)" % (h[0], h[1]),
        "%d rises, the biggest of both %d points of 100" % (h[3], h[2]) if h[3] else "not seen",
        "%d in %d of them" % tuple(sh) if sh[1] >= 5 else "not enough data (%d in %d of them)" % tuple(sh)))
    L += ["- Against " + x + "." for x in counter(r, guard, immune)]
    if r["types"]:
        L += ["", "| damage | blows | median | 9 of 10 below | biggest | share |", "|---|---|---|---|---|---|"]
        L += ["| %s | %d | %s | %s | %s | %d%% |" % (k, v["n"], big(v["median"]), big(v["p90"]), big(v["max"]), round(100 * v["share"]))
              for k, v in sorted(r["types"].items(), key=lambda x: -x[1]["share"])]
        L += ["", "| attack line (<d> = its name) | n | median | biggest | whole room | gives |", "|---|---|---|---|---|---|"]
        L += ["| %s%s | %d | %s | %s | %s | %s |" % (
            x["sig"][:170], " (names nobody; learned)" if x["how"] == "learned" else "", x["n"], big(x["blow"]["median"]) if x["blow"]["n"] else "-",
            big(x["blow"]["max"]) if x["blow"]["n"] else "-", {"words": "yes", "not at us": "maybe"}.get(x["room"], ""),
            aff_text(x)) for x in r["lines"][:12]]
    if r["places"]:
        L += ["", "| ripple (wade) | level | effects of the ripple | mean blow by type (hits, biggest) |", "|---|---|---|---|"]
        L += ["| %d (%d) | +%d | %s | %s |" % (x["ripple"], x["wade"], x["level"], " + ".join(x["fx"]) if x["fx"] else "not written down", ", ".join(
            "%s %s (%d, %s)" % (k, big(v[1]), v[0], big(v[2])) for k, v in sorted(x["types"].items(), key=lambda y: -y[1][0] * y[1][1])[:5])) for x in r["places"][:8]]
    return "\n".join(L) + "\n"


def effect_text(name, e):
    """One effect in plain words."""
    out = []
    if e["fired"] is not None and e["hits"]:
        out.append("its line came with %d of %d hits on us (%s)" % (e["fired"], e["hits"], pct(e["fired"], e["hits"])))
    if e["gives"]:
        out.append("with its line came " + ", ".join("%s %d" % x for x in e["gives"])
                   + "; with the effect on and no line of it, the same ones came %d times" % sum(n for _, n in e["without_line"]))
    elif e["fired"] is None and e["without_line"]:
        out.append("no line of it is known; in its ripples came " + ", ".join("%s %d" % x for x in e["without_line"]))
    t = e["tick"]
    if t:
        out.append("%d blows of its own: %s %s, biggest %s%s%s" % (t["n"], big(t["median"]), t["type"], big(t["max"]),
                   ", every %.1f s (%d gaps)" % (t["every"], t["gaps"]) if t["every"] else "", ", %.1f%% of our maximum health" % t["pct"] if t["pct"] else ""))
    for kind, v in e["blow"].items():
        if kind == "all" or v["change"]:
            out.append("a denizen's %sblow is x%.2f with it (%.2f to %.2f, %d ripples and denizens, %d wades)%s" % (
                kind + " " if kind != "all" else "", v["ratio"], v["lo"], v["hi"], v["with"], v["wades"], "" if v["change"] else ": no change proven"))
    return "; ".join(out) or "nothing of it is in our records"


def effects_page(meta):
    L = ["# The ongoing effects: what they add", "", "The maintainer, 2026-12-15: \"You need to also account for the wade ongoing effects because they denizens may just be "
         "afflicting us due to those\".", "",
         "An affliction is counted for an effect when the effect's own line stands in the same block. \"Deaths\" = our deaths in a ripple with it; \"expected\" = what the same ripples "
         "would give at the usual rate of their depth (%d ripples with a list, %d deaths in them). With so few deaths a difference of 3 is chance." % (meta["fx_known"], meta["deaths_fx"]), "",
         "| effect | ripples | deaths | expected | who killed us in them | what it adds |", "|---|---|---|---|---|---|"]
    for name, e in sorted(meta["effects"].items(), key=lambda x: (-x[1]["deaths"], -x[1]["ripples"])):
        L.append("| %s | %d | %d | %.1f | %s | %s |" % (name, e["ripples"], e["deaths"], e["expected"], ", ".join("%s %d" % x for x in e["killers"]), effect_text(name, e)))
    return "\n".join(L) + "\n"


def fit_text(meta):
    out = []
    for g, label in (("other", "fire, cold, electricity, magical, psychic, poison, asphyxiation"), ("physical", "cutting and blunt")):
        f = meta["fit"][g]["hits"]
        if not f:
            out.append("- %s: not enough data for a fit." % label)
            continue
        out.append("- %s: a blow grows by %.2f%% of its size at level 0 for each level (90%% of the resamples of the wades: %.2f to %.2f), so from +200 to +300 "
                   "by %d%%. The level explains %d%% of the scatter inside one wade, and the mean of one ripple is still off by about %d%%. From %d pairs or more "
                   "(one denizen, one type, one wade), %d ripples, %d wades." % (
                       label, 100 * f["b"], 100 * f["lo"], 100 * f["hi"], round(100 * ((1 + 300 * f["b"]) / (1 + 200 * f["b"]) - 1)),
                       round(100 * f["r2"]), round(100 * f["scatter"]), f["series"], f["points"], f["wades"]))
        if not meta["shown"][g]:
            one = meta["fit"][g]["attacks"]
            out[-1] += " UNVERIFIED: it can be no growth at all, so the tables use none%s." % (
                "; single attacks inside the raw records give %.2f%% (%d pairs, %s)" % (100 * one["b"], one["series"], dd.plural(one["wades"], "wade")) if one else "")
    return out


def order(r):
    return (-r["killed"], -r["at_death"], -r["share"], r["name"])


def pages(records, meta, src):
    """{file name: text}: the top list and one page for each family."""
    guard, immune = protection(src.execute("select boon, description from library").fetchall())
    fam = collections.defaultdict(list)
    for r in records.values():
        fam[r["family"]].append(r)
    enough = [r for r in records.values() if r["enough"]]
    top = [r for r in sorted(records.values(), key=order) if r["killed"] or r["enough"]][:25]
    L = ["# What each denizen does to us", "",
         "Local only. Made by tools/mob_db.py on %s from the raw wade records, the death logs and wades.db." % time.strftime("%Y-%m-%d %H:%M", time.localtime(meta["made"])),
         "", "The numbers are damage to US: after our armour, our resistances and our boons of that wade. %d denizens are known, %d have enough data (%d blows with "
         "their own line)." % (len(records), len(enough), ENOUGH), "", "## The ones that kill us", ""]
    for i, r in enumerate(top, 1):
        L.append("%d. **%s** (killed us %d, at %d of %d deaths):%s" % (i, r["name"], r["killed"], r["at_death"], r["deaths"], in_words(r).split(":", 1)[1]))
    L += ["", "## How a blow grows with the level", ""] + fit_text(meta)
    L += ["", "## How often they attack", ""] + ["- Speed +%s (ripples %d to %d): one attack every %.1f s (the middle of %d denizens)." % (s, 5 * int(s), 5 * int(s) + 4, v, n)
                                                for s, (v, n) in meta["rhythm"].items()]
    L += ["", "## The ongoing effects of a ripple", "", "What each adds, and who killed us under it: [effects.md](effects.md). Their afflictions are not counted for a denizen."]
    L += ["", "## Families", "", "| family | denizens | enough data | killed us | share of our damage |", "|---|---|---|---|---|"]
    for f, rs in sorted(fam.items(), key=lambda x: -sum(r["killed"] for r in x[1])):
        L.append("| [%s](%s.md) | %d | %d | %d | %.1f%% |" % (f, f.replace(" ", "_"), len(rs), sum(r["enough"] for r in rs), sum(r["killed"] for r in rs),
                                                        100 * sum(r["share"] for r in rs)))
    out = {"README.md": "\n".join(L) + "\n", "effects.md": effects_page(meta)}
    for f, rs in fam.items():
        rows = by_class(src, {r["name"] for r in rs})
        few = len([x for x in rows if x[1] >= 5]) < 2
        P = ["# " + f, "", "Killed us %d times. %d denizens, %d with enough data." % (sum(r["killed"] for r in rs), len(rs), sum(r["enough"] for r in rs)), "",
             "## Which class did best against them", "",
             "%sRipples in which one of them hit us. \"Deaths\" = one of them killed us. Two wades differ in boons and depth too, so this is a count and not a proof."
             % ("NOT ENOUGH DATA to compare: fewer than two classes have 5 ripples. " if few else ""),
             "", "| class | ripples | deaths | damage taken a ripple (median) | lowest health (median) |", "|---|---|---|---|---|"]
        P += ["| %s | %d | %d | %s | %s |" % (c, n, d, big(din), "%d%%" % low if low is not None else "-") for c, n, d, din, low in rows]
        P += ["", "Tactics are not judged: an escape is used when a fight goes badly, so a count would blame the escape.", ""]
        P += [section(r, guard, immune) for r in sorted(rs, key=order) if r["attacks"] or r["killed"] or sum(v["n"] for v in r["hits"].values()) >= ROUGH]
        out[f.replace(" ", "_") + ".md"] = "\n".join(P) + "\n"
    return {k: dd.ascii_(v) for k, v in out.items()}


# --------------------------------------------------------------------------- the table for the package
JSON_FILE = os.path.join(ROOT, "kb", "mechanics", "denizen-blows.json")
LUA_FILE = os.path.join(ROOT, "src_new", "scripts", "levi_ataxia", "levi", "ataxia", "basher", "020_Denizen_Blows_Data.lua")
PAGE_FILE = os.path.join(ROOT, "kb", "mechanics", "denizen-blows.md")
LUA_MAX = 48000             # bytes: the table is read at each start of Mudlet (2026-12-24: 43 KB for 309 denizens, 204 of them measured, 1.5 ms; it was 36 KB, 1.2 ms)
STALE_ROWS, STALE_DAMAGE = 20, 100000      # `--check` warns when more denizens are behind, or when one that dealt us this much has no row
NOT_PUBLIC = re.compile(r"leviticus|mudlet|profile|\\|[a-z]:/|\d{4}-\d\d-\d\d|@", re.I)
SHORT = {"physical cutting": "cutting", "physical blunt": "blunt"}


def effect_rows(eff, factors, measured=None):
    """The effects that the client can add to a denizen: the afflictions that came with their line and how often it fires, and the blow of their own.
    `measured`: the factors that our wades prove; the others are the game's own (STATED), also for an effect that we never met."""
    out = {}
    nothing = {"fired": None, "hits": 0, "gives": [], "tick": None}
    for name, e in {**{n: nothing for n in factors}, **eff}.items():
        row = {}
        if e["fired"] and e["fired"] >= ENOUGH:
            row["rate"], row["hits"] = round(e["fired"] / e["hits"], 2), e["hits"]
            row["gives"] = [a for a, n in e["gives"] if n >= 3]
        t = e["tick"]
        if t and t["n"] >= ENOUGH:
            row.update(blow=t["median"], type=t["type"], n=t["n"], every=t["every"])
        if factors.get(name):
            row["factor"] = factors[name]
            stated = sorted(k for k in factors[name] if measured is not None and k not in measured.get(name, {}))
            if stated:
                row["stated"] = stated
        if row:
            out[name] = row
    return out


def export_rows(records, meta):
    """What the package and the kb page get: numbers about denizens, at levels +REF. No time, no wade, no name of ours."""
    rows = {}
    for r in records.values():
        if r["enough"]:
            types = {k: {"typical": v["median_ref"], "biggest": v["max_ref"], "share": round(100 * v["share"]), "n": v["n"]}
                     for k, v in sorted(r["types"].items(), key=lambda x: -x[1]["share"]) if v["share"] >= 0.05}
            room = max((x for x in r["lines"] if x["room"] == "words" and x["blow"]["n"]), key=lambda x: x["ref"], default=None)
            top = max((x for x in r["lines"] if x["blow"]["n"]), key=lambda x: x["ref_max"])
            rows[r["name"]] = {
                "family": r["family"], "n": r["blows"], "x": r["x"], "blow": r["blow"]["ref"], "biggest": r["blow"]["ref_max"], "types": types,
                "every": r["every"] if r["every_how"] == "alone" else None, "every_n": r["every_n"], "room": room and room["ref"],
                "room_type": room and room["main"], "biggest_type": top["main"],
                "affs": sorted({a for x in r["lines"] for a in given(x)}),
                "attacks": [{"line": x["sig"], "n": x["n"], "blow": x["ref"], "types": x["types"], "room": x["room"], "gives": given(x)}
                            for x in r["lines"] if x["n"] >= 3 and (x["blow"]["n"] or given(x)) and not NOT_PUBLIC.search(x["sig"])][:8]}
            if rows[r["name"]]["every"]:
                rows[r["name"]]["fast"] = r["fast"]
            continue
        kinds = {k: v for k, v in r["hits"].items() if v["share"] >= 0.15 and v["n"] >= ENOUGH}
        if sum(v["share"] for v in kinds.values()) >= 0.7 and sum(v["n"] for v in kinds.values()) >= ROUGH and r["ripples"] >= 2:
            def typical(kind):
                v = [(n, ref_of(mean, kind, x["level"], x["fx"], meta["growth"], meta["factors"])) for x in r["places"] for n, mean, _ in [x["types"].get(kind, (0, 0, 0))]]
                return round(sum(n * y for n, y in v) / sum(n for n, _ in v))
            typ = {k: {"typical": typical(k), "share": round(100 * v["share"]), "n": v["n"]} for k, v in kinds.items()}
            rows[r["name"]] = {"family": r["family"], "n": sum(v["n"] for v in kinds.values()), "rough": True, "types": typ,
                               "blow": round(sum(t["typical"] * t["n"] for t in typ.values()) / sum(t["n"] for t in typ.values()))}
    return {"about": "Damage at `Denizen levels increased by: %d`, to the maintainer's characters, after armour, resistances and boons: for another player the types and "
                     "`x` (the blow against the usual blow of a denizen) stay true, the numbers do not. rough = from the totals of ripples; its attack line is not "
                     "recorded, and a part can be another denizen's." % REF,
            "ref": REF, "usual": meta["usual"], "effects": effect_rows(meta["effects"], meta["factors"], meta["measured"]), "growth": meta["shown"],
            "growth_seen": {g: {k: (meta["fit"][g][k] or {}).get("b") for k in ("hits", "attacks")} for g in GROUPS},
            "rhythm": {str(s): v for s, (v, _) in meta["rhythm"].items()}, "denizens": dict(sorted(rows.items()))}


def level_of(ripple):
    """WADE STATUS "Denizen levels increased by" at a ripple. The same in each wade; build() compares it with every status row."""
    return 40 * (ripple // 5) + (-10, 0, 5, 10, 15)[ripple % 5] if ripple and ripple > 0 else 0


def merged(new, old):
    """The export of this computer and the committed table: for each denizen the row that was measured better. Each computer has its own records
    (2026-12-22: a plain export from the laptop added 33 denizens and made 15 measured ones of the desktop rough). A measured row beats a rough one,
    then the one with more blows. The shared numbers (usual, growth) come from the export with more measured blows; a rhythm that only one has
    stays, and so does the beat of a denizen (`every`) when the better row has none. A correction with FEWER blows than the committed row needs `--replace`."""
    def size(d):
        return sum(r["n"] for r in d["denizens"].values() if not r.get("rough"))
    def own(r):
        """An effect's row: the one with more factors that our wades prove, then more blows, then the one that has the game's number at all."""
        f = r.get("factor") or {}
        return len(f) - len(r.get("stated") or ()), r.get("n") or 0, r.get("hits") or 0, len(f)
    base = new if size(new) >= size(old) else old
    out = dict(base)
    rows = {}
    for name in set(new["denizens"]) | set(old["denizens"]):
        both = [d["denizens"][name] for d in (new, old) if name in d["denizens"]]
        rows[name] = dict(max(both, key=lambda r: (not r.get("rough"), r["n"])))
        beat = next((r for r in both if r.get("every")), None)
        if beat and not rows[name].get("every") and not rows[name].get("rough"):
            rows[name].update(every=beat["every"], every_n=beat.get("every_n"))
            rows[name].update({"fast": beat["fast"]} if "fast" in beat else {})
        elif len(both) == 2 and all(r.get("every") for r in both) and bool(both[0].get("fast")) != bool(both[1].get("fast")):
            # `every` and `fast` belong together. A row with no `fast` is from before v4.7.847, when nobody asked: the one that was asked is taken,
            # and of two that were asked the one with more gaps.
            beat = max(both, key=lambda r: ("fast" in r, r.get("every_n") or 0))
            rows[name].update(every=beat["every"], every_n=beat.get("every_n"), fast=beat["fast"])
        if not rows[name].get("rough") and base["usual"]:
            rows[name]["x"] = round(rows[name]["blow"] / base["usual"], 2)
    out["denizens"] = dict(sorted(rows.items()))
    out["rhythm"] = {k: base["rhythm"].get(k) or new["rhythm"].get(k) or old["rhythm"].get(k)
                     for k in sorted(set(new["rhythm"]) | set(old["rhythm"]), key=int)}
    out["effects"] = {k: max((d["effects"][k] for d in (new, old) if k in d["effects"]), key=own)
                      for k in sorted(set(new["effects"]) | set(old["effects"]))}
    return out


LUA_HEAD = """--[[mudlet
type: script
name: Denizen Blows Data
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- GENERATED by `python tools/mob_db.py export` from kb/mechanics/denizen-blows.json. Do not edit: CI compares it (tools/mob_db.py --check).
-- Read it through ataxiaMobs.expect(name) (021_Denizen_Blows.lua), which scales it to the ripple and to the player.
-- One denizen a row, at levels +REF: n = blows measured, b = typical and m = biggest blow of one attack, x = b against the usual blow of a denizen,
-- e = seconds between two attacks of one at denizen speed +6 (RHYTHM: the beat of all of them by speed), q = a fast one: it does not slow down below +5, r = its typical blow for the whole room, mk and rk = the main type of m and of r, t = { type = { typical, biggest or false, share in % } },
-- a = the afflictions that are its OWN (no ongoing effect of the ripple explains them), rough = from the totals of ripples (its attack line is not recorded).
-- effects: p = part of the hits on us with which it fires, a = what it gives then, b = its own blow, t = the type, e = seconds between two of them, f = the factor of a denizen's blow of a type.
"""


def lua(data):
    key = lambda k: k if re.match(r"^[a-z]+$", k) else '["%s"]' % k.replace('"', '\\"')
    L = ["ataxiaMobs = ataxiaMobs or {}", "ataxiaMobs.REF, ataxiaMobs.USUAL = %d, %d" % (data["ref"], data["usual"]),
         "ataxiaMobs.GROWTH = { physical = %s, other = %s }" % (data["growth"]["physical"], data["growth"]["other"]),
         "ataxiaMobs.RHYTHM = { %s }" % ", ".join("[%s] = %s" % x for x in data["rhythm"].items()), "ataxiaMobs.effects = {"]
    for name, e in data["effects"].items():
        f = []
        if e.get("rate") and e.get("gives"):
            f += ["p=%s" % e["rate"], "a={%s}" % ",".join('"%s"' % a for a in e["gives"])]
        if e.get("blow"):
            f += ["b=%d" % e["blow"], 't="%s"' % SHORT.get(e["type"], e["type"])] + (["e=%s" % e["every"]] if e.get("every") else [])
        if e.get("factor"):
            f.append("f={%s}" % ",".join("%s=%s" % (key(SHORT.get(k, k)), v) for k, v in sorted(e["factor"].items())))
        if f:
            L.append("  [\"%s\"]={%s}," % (name, ",".join(f)))
    L += ["}", "ataxiaMobs.data = {"]
    for name, r in data["denizens"].items():
        f = ["n=%d" % r["n"], "b=%d" % r["blow"]]
        f += ["rough=true"] if r.get("rough") else ["m=%d" % r["biggest"], 'mk="%s"' % SHORT.get(r["biggest_type"], r["biggest_type"]), "x=%s" % r["x"]]
        if r.get("every"):
            f.append("e=%s" % r["every"] + (",q=true" if r.get("fast") else ""))
        if r.get("room"):
            f += ["r=%d" % r["room"], 'rk="%s"' % SHORT.get(r["room_type"], r["room_type"])]
        f.append("t={%s}" % ",".join("%s={%d,%s,%d}" % (key(SHORT.get(k, k)), v["typical"], v.get("biggest", "false"), v["share"]) for k, v in r["types"].items()))
        if r.get("affs"):
            f.append("a={%s}" % ",".join('"%s"' % a for a in r["affs"]))
        L.append("  %s={%s}," % (key(name), ",".join(f)))
    return LUA_HEAD + "\n".join(L + ["}"]) + "\n"


def kb_page(data):
    L = ["---", "topic: denizen-blows", "confidence: OURS (counted from our wades)", "generated_by: tools/mob_db.py export", "---", "",
         "# What a denizen of the Mnemosyne does, in numbers", "", "GENERATED from `denizen-blows.json`. Do not edit. How it is measured: the head of `tools/mob_db.py`.", "",
         data["about"], "",
         "**The level row.** `Denizen levels increased by` is 40 x (ripple div 5) + (-10, 0, 5, 10, 15 for ripple mod 5 = 0, 1, 2, 3, 4). It is the same in every wade "
         "(OURS: all 507 WADE STATUS rows of ripples 2 to 48, 2026-12-15).", "",
         "**Growth with the level** (blow = a x (1 + b x level), fitted inside one wade, OURS): b = %s for fire, cold, electricity, magical, psychic, poison and "
         "asphyxiation; b = %s for cutting and blunt. That of cutting and blunt is UNVERIFIED: the totals of ripples give %s, single attacks of raw records %s. "
         "0 = no growth is used." % (data["growth"]["other"], data["growth"]["physical"], data["growth_seen"]["physical"]["hits"], data["growth_seen"]["physical"]["attacks"]), "",
         "**The speed row and the rhythm.** `Denizen speed increased by` is ripple div 5 (OURS: all 471 rows that have it). One denizen attacks every %s (OURS, raw record, "
         "one denizen in the room, the middle of 5 denizens or more at each speed). So from ripple 50 on the same denizen hits about a third more often. **CONFIRMED (OURS, Season 3, records of 2026-12-21 and 2026-12-22): 2.0 s in ripples 40-49 (20 medians of one denizen), 1.5 s from ripple 50.** In Season 2 the 1.5 s began at ripple 40; the game slowed the denizens of ripples 40-49 (classleads 179 (2026-12-19), BASE). **A fast one** (`(fast)` in the tables; most ripple bosses and some strong kinds) does not slow down below ripple 25: it attacks every 2.0 s or faster there too, where the others need 2.5 to 3.5 s (OURS, 2026-12-24, 8 lone gaps or more of each)." % ", ".join(
             "%.1f s at +%s" % (v, s) for s, v in data["rhythm"].items()), ""]
    L += ["## The ongoing effects", "", "The maintainer, 2026-12-15: \"You need to also account for the wade ongoing effects because they denizens may just be afflicting us due to "
          "those\". So \"gives\" below is what a denizen gives with no such effect to explain it. An effect has its own line; the afflictions that came with that line (OURS):", "",
          "| effect | fires with | gives | a blow of its own | a denizen's blow |", "|---|---|---|---|---|"]
    for name, e in data["effects"].items():
        L.append("| %s | %s | %s | %s | %s |" % (name, "%d%% of %d hits" % (round(100 * e["rate"]), e["hits"]) if e.get("rate") else "-", ", ".join(e.get("gives") or []),
                                         "%d %s%s (n %d)" % (e["blow"], e["type"], ", every %s s" % e["every"] if e.get("every") else "", e["n"]) if e.get("blow") else "", ", ".join("%s x%s%s" % (k, v, " (the game's number)" if k in e.get("stated", ()) else "") for k, v in (e.get("factor") or {}).items())))
    L.append("")
    fam = collections.defaultdict(list)
    for name, r in data["denizens"].items():
        fam[r["family"]].append((name, r))
    for f, rows in sorted(fam.items()):
        L += ["## " + f, "", "| denizen | n | typical blow | biggest | x | every s | whole room | types (share) | gives |", "|---|---|---|---|---|---|---|---|---|"]
        for name, r in sorted(rows, key=lambda x: (bool(x[1].get("rough")), -x[1]["blow"])):
            L.append("| %s%s | %d | %s | %s | %s | %s | %s | %s | %s |" % (
                name, " (rough)" if r.get("rough") else "", r["n"], r["blow"], r.get("biggest") or "-", r.get("x") or "-", "%s%s" % (r.get("every") or "-", " (fast)" if r.get("fast") else ""), r.get("room") or "",
                ", ".join("%s %d%%" % (k, v["share"]) for k, v in r["types"].items()), ", ".join(r.get("affs") or [])))
        L.append("")
        lines = ["- **%s**: " % name + " / ".join('"%s" (n %d%s%s)' % (
            x["line"], x["n"], ", %d %s" % (x["blow"], " + ".join(x["types"])) if x["blow"] else "", ", gives " + ", ".join(x["gives"]) if x["gives"] else "")
            for x in r["attacks"]) for name, r in rows if r.get("attacks")]
        L += lines + [""] if lines else []
    return dd.ascii_("\n".join(L))


def load_json():
    with open(JSON_FILE, encoding="utf-8") as f:
        return json.load(f)


def check():
    """What CI can prove with no wade log: the three files agree, the Lua table is small, and nothing of ours is in them."""
    bad = []
    try:
        data = load_json()
    except (OSError, ValueError) as e:
        return ["kb/mechanics/denizen-blows.json cannot be read: %s" % e]
    for path, want in ((LUA_FILE, lua(data)), (PAGE_FILE, kb_page(data))):
        try:
            with open(path, encoding="utf-8") as f:
                have = f.read()
        except OSError:
            have = None
        if have != want:
            bad.append("%s is not what denizen-blows.json gives: run python tools/mob_db.py render" % os.path.basename(path))
    if len(lua(data).encode("utf-8")) > LUA_MAX:
        bad.append("the Lua table has more than %d bytes" % LUA_MAX)
    for name, r in data["effects"].items():
        for kind in r.get("stated") or ():
            if r["factor"].get(kind) != STATED.get(name, {}).get(kind):
                bad.append("%s, %s: the file has x%s as the game's number, STATED has x%s: run python tools/mob_db.py export" % (
                    name, kind, r["factor"].get(kind), STATED.get(name, {}).get(kind)))
    for name in sorted(set(STATED) - set(data["effects"])):
        bad.append("%s is in STATED and not in the file: run python tools/mob_db.py export" % name)
    for name, r in data["denizens"].items():
        for text in [name] + [x["line"] for x in r.get("attacks") or []]:
            if NOT_PUBLIC.search(text):
                bad.append("not a game fact: %s" % text)
        if not r.get("rough") and r["n"] < ENOUGH:
            bad.append("%s has %d blows, fewer than %d" % (name, r["n"], ENOUGH))
    return bad


def write(path, text):
    """Beside it first, then in its place: a reader never sees half a page."""
    tmp = "%s.%d.new" % (path, os.getpid())
    try:
        with open(tmp, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def render():
    data = load_json()
    write(LUA_FILE, lua(data))
    write(PAGE_FILE, kb_page(data))


def behind(records):
    """(denizens with enough data now, the ones that the package's table does not have, or has with fewer than half of the blows)."""
    try:
        have = load_json()["denizens"]
    except (OSError, ValueError, KeyError):
        have = {}
    now = [r for r in records.values() if r["enough"]]
    return len(now), sorted(r["name"] for r in now if have.get(r["name"], {}).get("rough") or 2 * have.get(r["name"], {}).get("n", 0) < r["blows"])


def stale(made):
    """The WARNING of `--check`, or "": the shipped table is far behind the records of this computer (`made`: its mobs.db). Never a failure: CI has no
    records, and another computer has others. 2026-12-24: 100 of 199 were behind for two days, 17 with no row, and only a line in a report said so."""
    if not os.path.isfile(made):
        return ""
    try:
        with contextlib.closing(dd.ro(made)) as db:
            records = {n: json.loads(r) for n, r in db.execute("select name, record from mob")}
        n, old = behind(records)
        have = load_json()["denizens"]
    except (sqlite3.Error, OSError, ValueError, KeyError) as e:
        return "WARNING: not compared with the records of this computer (%s)" % type(e).__name__
    none = [x for x in old if x not in have and records[x]["total"] >= STALE_DAMAGE]
    if len(old) <= STALE_ROWS and not none:
        return ""
    return "WARNING: the table is behind this computer's records for %d of %d denizens%s: run python -B tools/mob_db.py export before the release" % (
        len(old), n, " (no row at all: %s)" % ", ".join(none[:3]) if none else "")


def build(db_path, profile, out, now=None):
    """Read what is new, make the numbers, write the pages. Returns (records, meta)."""
    now = now or time.time()
    with contextlib.closing(dd.ro(db_path)) as src:         # first: with no wade database nothing is made
        os.makedirs(os.path.join(out, "mobs"), exist_ok=True)
        return fill(src, profile, out, now, sorted({os.path.abspath(os.path.dirname(os.path.abspath(db_path))), os.path.abspath(out)}))


def fill(src, profile, out, now, stores):
    with contextlib.closing(sqlite3.connect(os.path.join(out, "mobs.db"), timeout=60)) as db:
        db.executescript(DB)
        left = read_sources(db, src, profile, out, now, stores=stores)
        db.commit()                                         # no write lock through the slow part
        records, meta = aggregate(db, src, now)
        meta["left"], meta["behind"] = left, behind(records)
        meta["level_odd"] = [r for r, lv in levels_of(src).items() if lv != level_of(r)]
        for name, text in pages(records, meta, src).items():
            write(os.path.join(out, "mobs", name), text)
        db.commit()
    return records, meta


def summary(records, meta):
    n, old = meta["behind"]
    text = "mobs: %d denizens, %d with enough data" % (len(records), n)
    if old:
        text += "; the package's table is behind for %d of them (python tools/mob_db.py export)" % len(old)
    if meta["left"]:
        text += "; %d files wait for the next run" % meta["left"]
    if meta["speed_odd"]:
        text += "; THE SPEED ROW CHANGED at ripple %s: correct speed_odd here and B.beat in basher/021" % ", ".join(map(str, meta["speed_odd"]))
    if meta["level_odd"]:
        text += "; THE LEVEL ROW CHANGED at ripple %s: correct level_of here and in basher/021" % ", ".join(map(str, meta["level_odd"]))
    return text


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", nargs="?", default="build", choices=["build", "show", "export", "render"])
    ap.add_argument("name", nargs="*")
    ap.add_argument("--db")
    ap.add_argument("--profile")
    ap.add_argument("--out")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--replace", action="store_true", help="export: do not merge with the committed table")
    a = ap.parse_args(argv)
    if a.check:
        bad = check()
        import wade_db
        old = stale(os.path.join(a.out or (os.path.dirname(os.path.abspath(a.db)) if a.db else wade_db.OUT), "mobs.db"))
        # one row: tools/ci_local.py shows the last line of a step that passes
        print("\n".join(bad) if bad else "; ".join(["denizen blows: the Lua table and the page match denizen-blows.json"] + ([old] if old else [])))
        return 1 if bad else 0
    if a.command == "render":
        render()
        return 0
    import wade_db
    path = a.db or os.path.join(wade_db.OUT, "wades.db")
    out = a.out or os.path.dirname(os.path.abspath(path))
    if not os.path.isfile(path):
        print("no wades.db at %s: run tools/wade_report.py first" % path)
        return 2
    if a.command == "show":                                 # it reads what the last run made, and waits for nobody
        name, made = dd.norm(" ".join(a.name)), os.path.join(out, "mobs.db")
        if not os.path.isfile(made):
            print("no mobs.db at %s: run python tools/mob_db.py first" % made)
            return 2
        with contextlib.closing(dd.ro(made)) as db:
            row = db.execute("select record from mob where name = ?", (name,)).fetchone()
        if not row:
            print("no record for " + name)
            return 1
        r = json.loads(row[0])
        with contextlib.closing(dd.ro(path)) as src:
            print(dd.ascii_(section(r, *protection(src.execute("select boon, description from library").fetchall()))))
        return 0
    import wade_report                                      # its lock: the scheduled run builds the same file
    os.makedirs(out, exist_ok=True)
    with wade_report.Lock(out):
        records, meta = build(path, a.profile or wade_db.find_profile(), out)
    if a.command == "export":
        rows = export_rows(records, meta)
        if os.path.isfile(JSON_FILE) and not a.replace:
            rows = merged(rows, load_json())
        write(JSON_FILE, json.dumps(rows, indent=1) + "\n")
        render()
        bad = check()
        print("\n".join(bad) or "written: denizen-blows.json, denizen-blows.md, 020_Denizen_Blows_Data.lua (%d bytes)" % os.path.getsize(LUA_FILE))
        return 1 if bad else 0
    print(summary(records, meta))
    print("\n".join(fit_text(meta)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
