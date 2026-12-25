"""The min-max database of the Mnemosyne wades: what each attack, each boon and each class really did for us.

    python -B tools/minmax_db.py update            # read the new wades, write kb/minmax/ (a second run changes nothing)
    python -B tools/minmax_db.py page              # %LOCALAPPDATA%/LEVI/reports/min-max.html from kb/minmax/
    python -B tools/minmax_db.py report            # the main tables, as text (`ask` is the same)
    python -B tools/minmax_db.py baseline <file>   # a DPSTEST answer of the game (kb/raw/live/) -> kb/minmax/baseline.jsonl

The store is kb/minmax/ (kb/minmax/README.md): one JSON row a line, one file a wade, so two computers do not clash in git. A computer
only adds and improves rows: a wade that it does not have stays as it is. Three layers, never mixed: an attack's own base damage with no
boon that changes it; what each boon changed; what we really did in a ripple. No player name, room, gold or game line goes into the store.

Every damage figure of ours is BASE: a critical hit is divided back by its tier, and the Maya figurine's carried overkill is taken out
(kb/mechanics/critical-hits.md). THE ATTACK ROWS also hold `dmg_plain`, the attack's figure: the game cuts a hit at the denizen's last
health, so a divided critical reads low (a x16 claw: 3,076 at the median, a plain one 4,014). There each critical row counts as the mean of
our PLAIN rows from the same source. A ripple that has no raw record and was played before v4.7.832 still holds that carry: how = "carry".
"""
import argparse
import bisect
import collections
import glob
import html
import json
import math
import os
import re
import statistics as st
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wade_db
import wade_raw
import wade_stats

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORE = os.path.join(ROOT, "kb", "minmax")
LOCAL = os.environ.get("LOCALAPPDATA") or os.path.expanduser("~")
BUILD = os.path.join(LOCAL, "LEVI", "minmax-build")
PAGE = os.path.join(LOCAL, "LEVI", "reports", "min-max.html")

CARRY_FREE = (4, 7, 832)          # from this version the client's own base damage leaves the figurine's carry out
QUALITY = {None: 0, "carry": 1, "client": 2, "raw": 3}
WEAVE = "You weave your blade through the air in a dazzling display"                  # a flourish, as `whole_lines` gives it
BANDS = ["1 to 10", "11 to 20", "21 to 30", "31 to 40", "41 and deeper"]
LUPUS = ("Claws of Lycanthropy", "Fury of Lycanthropy", "Fangs of Lycanthropy")
KIT = ("claw", "frenzy", "devour")

# Our attack lines in the raw record. An attack is everything from its line to the next prompt: its damage rows and its balance. (name, how the line starts[, what
# else it holds])
ATTACKS = (("claw", "You rake your claws across "), ("bite", "You sink your fangs into "), ("garrote", "You slip behind "),
           ("frenzy", "With a bestial howl you surrender"), ("devour", "You roar mightily and sink your teeth"),
           ("punctuate", "Your blade's song punctuates every jab"), ("flourish", WEAVE),
           ("paean", "Your paean slams into "),
           ("combination", "You slice into "), ("combination", "You brutally smash your shield into "), ("flick", "You flick out with the point of "),
           ("drawslash", "With expert precision, you draw "),
           # The knights (q37): DSL opens each blow in one of three ways, the culling blade also begins "You swing the ". SLAUGHTER and QUASH: no line of ours yet.
           ("dsl", "You slash into "), ("dsl", "Lightning-quick, you jab "), ("dsl", "You swing ", " with all your might."),
           ("whirl", "You skilfully whirl "), ("arc", "You swing your weapon in a wide arc"),
           ("tyranny", "Raising ", " above your head, you channel the Lord's wrath"), ("raze", "You raze "),
           ("reap", "You unleash a vicious reaping blow at "),   # not yet the cull: its own line is not captured (live check 73)
           # The Monk (basher/002): a combo is named by its first strike, which is the strike of one form in our rounds. RUKU and HIRU have another line when they
           # come later in a combo (kb/combat/shikudo.md; HIRU's first line is ASSUMED there), and NERVESTRIKE starts like RUKU.
           ("tekura combo", "You pump out at "), ("shikudo rain", "You whip ", " in a controlled arc, "), ("shikudo oak", "Lunging forward, you drive the end of "),
           ("shikudo willow", "Whirling ", " in a tight arc, "), ("mind crush", "You reach out with your mind, tightening its grip around "),
           # The Magi. The cast lines of GUST and FLOOD are not captured: they are no attack here.
           ("horripilation", "You point ", " staff"), ("scintilla", "As you point ", " staff"),
           ("stormhammer", "The sky above grows dark as you call upon powerful magics"), ("elemental surge", "A blazing ashbeast lets out a terrible howl"),
           ("quake", "Calling upon Garash, you summon a quake"), ("hellfumes", "You coax an absolutely foul-smelling cloud"),
           ("master of four", "The elements converge around you"))
# A line that goes on with the open attack: the second blow of two. COMBINATION RAZE SMASH counts as a combination (as before), a RAZESLASH as a raze.
GOES_ON = {("combination", "combination"), ("dsl", "dsl"), ("whirl", "whirl"), ("raze", "dsl"), ("raze", "combination")}
COST_FIRST = ("mind crush",)      # the game prints "Equilibrium used" before the line of these
# These cost equilibrium, printed after their line: it is their cost while they have none. A "Balance used" (a tumble) is not.
EQ_COST = ("horripilation", "scintilla", "stormhammer", "elemental surge", "quake", "hellfumes", "master of four")
INFUSED = "You tap into your reserves of Shin, channeling it into your blade."        # the line before an infused draw: another damage type
CRIT_WORDS = (("rending", 128), ("plane", 64), ("shattering", 32), ("annihilating", 16), ("obliterating", 8), ("crushing", 4))
CARRIED = "The coalescence of power suffusing you empowers your blow."
RELAPSE = "screams out in agony, struck by the effects of a vicious venom"
PETS = re.compile(r"falcon|hyena|death adder")
FLOURISH = re.compile(r"You weave an? .+? through the air in a dazzling display")       # the weapon's name is inside the line: `whole_lines`

# THE BOONS THAT CHANGE OUR DAMAGE OR SPEED. A hit counts as "no boon" only when none of these is held (crit boons are not here: the
# crits are divided out). Read from the boon texts by hand; a new damage boon goes into this list.
ANY_ATTACK = set("""Hidden Gem|Slow And Steady|Creville's Legacy|Mana Powered|Ogre's Strike|Ogre's Speed|Fury of Ages|Training Arc|Power Up|Vigorous|
Conqueror|Thirst for Power|Momentum|Deadly Finesse|Brute Force|Mental Prowess|Berserker's Edge|Battlemaster's Fury|Impetuous|Furious Speed|Hoarder|
Reckless Rage|Glass Cannon|Fired Up|Desperation|Cavalry|Silvestri's Grace|Pinpoint|Meathead|Providence|Heroic Strength|Sprightly|Poindexter|
Elder Wisdom|Serpentine|Fulcrum's Legacy|Phaestian Fortitude|Cleave|Wild Magic|Songstep""".replace("\n", "").split("|"))
BY_ATTACK = {
    "bite": {"Venom Mastery", "Serpent's Maw", "Toxicologist", "Dose of Voyria", "Dose of Prefarar"},
    "garrote": {"Asphyxiation Mastery", "Assassin's Blade", "Physical Mastery"},
    "claw": {"Physical Mastery", "Hammer and Nail"},
    "frenzy": {"Physical Mastery", "Hammer and Nail"},
    "devour": {"Physical Mastery", "Hammer and Nail"},
    "combination": {"Physical Mastery", "Hammer and Nail"},
    "dsl": {"Physical Mastery", "Hammer and Nail"},
    "whirl": {"Physical Mastery", "Hammer and Nail"},
    "raze": {"Physical Mastery", "Hammer and Nail"},
    "arc": {"Physical Mastery", "Hammer and Nail"},     # it needs Indiscriminate to hit a denizen at all, so that boon changes nothing
    "tyranny": set(),                                   # it does damage only with Army of the Dead; the damage type is not known
    "flick": {"Physical Mastery", "Psychic Mastery", "Patience of Mind", "Shadow Tempo", "Coda", "Warmarch"},
    "punctuate": {"Physical Mastery", "Shadow Tempo", "Coda", "Warmarch"},      # Warmarch: the paean's rows are in the row of its swing
    "flourish": {"Physical Mastery", "Shadow Tempo", "Coda", "Deadly Flourish", "Warmarch"},
    "paean": {"Psychic Mastery", "Patience of Mind", "Warmarch"},
    "drawslash": {"Physical Mastery"},
    "reap": {"Sow", "Psychic Mastery", "Flashforward", "Alacrity of the Genesis", "Chiliad"},
    "drawslash infused": {"Physical Mastery"},          # the slash is lightning, fire or ice then; the strike behind it stays physical
    "tekura combo": {"Physical Mastery", "Hammer and Nail", "Senseless Flurry", "Way of The Empty Hand"},
    "shikudo rain": {"Physical Mastery", "Hammer and Nail", "Senseless Flurry", "Way of The Long Staff"},
    "shikudo oak": {"Physical Mastery", "Hammer and Nail", "Senseless Flurry", "Way of The Long Staff"},
    "shikudo willow": {"Physical Mastery", "Hammer and Nail", "Senseless Flurry", "Way of The Long Staff"},
    "mind crush": {"Psychic Mastery", "Patience of Mind"},                              # psychic: HELP 13.1
    "horripilation": {"Cold Mastery", "Pure Mana", "Elementalist"},                     # Wild Magic is in ANY_ATTACK
    "scintilla": {"Fire Mastery", "Pure Mana", "Elementalist"},
    "stormhammer": {"Electric Mastery", "Elementalist"},
    "elemental surge": {"Fire Mastery", "Aspect of Kkractle", "Elementalist"},
    "quake": {"Physical Mastery", "Evocation of Earth", "Elementalist"},
    "hellfumes": {"Fire Mastery", "Evocation of Fire", "Elementalist"},
    "master of four": {"Master of Four", "Fire Mastery", "Cold Mastery", "Electric Mastery", "Physical Mastery", "Elementalist"},
}

# THE ADMIN'S TEST (DPSTEST): the class that a test name belongs to, and our own attack that it is nearest to (None: we have no figure).
TESTS = {"SerpentLash": ("Serpent", "garrote"), "SerpentWhip": ("Serpent", "garrote"), "SerpentCamus": ("Serpent", "bite"),
         "SNBLong": ("Runewarden", "combination"), "SNBBroad": ("Runewarden", None), "RunieBisect": ("Runewarden", None),
         "BardJab": ("Bard", None), "2HBastardSpeed": ("Runewarden", None), "DWReap": ("Depthswalker", "reap"), "MagiStaff": ("Magi", None),
         "BMSword": ("Blademaster", "drawslash"), "MonkTekura": ("Monk", "tekura combo"), "MonkCrush": ("Monk", "mind crush"), "MonkShikudo": ("Monk", None),
         # The two weapon pairs belong to every knight; the Infernal is the one who plays them here.
         "InfernalQuash": ("Infernal", None), "DWCScim": ("Infernal", "dsl"), "DWBStar": ("Infernal", "whirl")}
OURS_CLASSES = ("Serpent", "Runewarden", "Bard", "Magi", "Blademaster", "Monk", "Depthswalker", "Infernal")


NAMES_FILE = os.path.join(ROOT, ".claude", "projects", "mnemosyne", "boon-use.json")        # every boon of the game, by its own name


def _names():
    names = {}
    for n in list(LUPUS) + sorted(ANY_ATTACK) + sorted(b for v in BY_ATTACK.values() for b in v):
        names.setdefault(n.lower(), n)
    with open(NAMES_FILE, encoding="utf-8") as f:
        for r in json.load(f)["rows"]:
            names.setdefault(r["boon"].lower(), r["boon"])
    return names


NAMES = _names()


def fold(boons):
    """The held boons under the game's own names. An old wade log holds one claim in two spellings ("Serpent's Maw", "Serpent's maw"): that is
    one boon, so of the spellings the one with the most copies counts (a second copy of one spelling is an echo, and stays)."""
    copies = collections.defaultdict(collections.Counter)
    for b in boons:
        copies[b.lower()][b] += 1
    return sorted(NAMES.get(low, max(c)) for low, c in copies.items() for _ in range(max(c.values())))


def changes(attack, held):
    """The held boons that change the damage or the speed of this attack."""
    return sorted(set(held) & (ANY_ATTACK | BY_ATTACK.get(attack, set())))


def tier(line):
    low = line.lower()
    return next((m for w, m in CRIT_WORDS if w in low), 2)


def band(ripple):
    return min((max(ripple, 1) - 1) // 10, 4)


def wade_id(started, cls):
    """The same on every computer: it comes from the data alone (the start of the wade, in UTC)."""
    return "%s-%s" % (time.strftime("%Y%m%dT%H%M%SZ", time.gmtime(started)), cls or "unknown")


def dumps(row):
    return json.dumps(row, sort_keys=True, ensure_ascii=True, separators=(",", ":"))


def key(row):
    return (row["t"], row.get("ripple", 0), row.get("attack", ""), row.get("targets", ""), row.get("ramp", ""))


# --------------------------------------------------------------------------- the raw records
def raw_files(profile, extra=()):
    """Every raw wade record that this computer can read, one a name (the client's own copy wins)."""
    return list(wade_raw.every_record(profile, [wade_db.OUT], extra=extra).values())


def whole_lines(rows):
    """The rows, with each flourish as ATTACKS starts it: "your blade" for the weapon's name, and in one row where the game wrapped the line at a width
    (behind the weapon's name, for one). Another line that starts with "You weave a" stays as it is."""
    held = None
    for row in rows:
        if held:
            line = held[3].rstrip() + " " + row[3]
            if row[2] == "|" and not row[3].startswith("You weave a") and FLOURISH.match(line):
                row = held[:3] + (line,)
            else:
                yield held
            held = None
        if row[2] == "|" and row[3].startswith("You weave a"):
            if not FLOURISH.match(row[3]):
                held = row
                continue
            row = row[:3] + (FLOURISH.sub(WEAVE, row[3], count=1),)
        yield row
    if held:
        yield held


def parse_record(rows):
    """One raw record -> (damage rows, attacks, span). `rows`: (epoch, line number, kind, text).
    damage: (t, divided damage, tier, carried, relapse, source). attacks: {t, attack, bal, dmg: [(divided, tier, carried, source)],
    targets, ramp}. `source`: the damage type and the start of the line that the row came from (it is used to match rows, never stored)."""
    damage, attacks, room = [], [], {}
    said = ""
    cur, crit, carried, relapse, infused, eq = None, 1, False, False, False, 0.0
    first = last = None
    claws, claw_t = 0, None
    paean = []

    def close(swing=None):
        """End the attack; `swing`: the one that begins now. With Warmarch the game prints the paean's hit BEFORE the line of its swing, in the same block
        and with no balance of its own: those rows go to the swing, behind its own rows, so its first row stays its own hit. A paean that kills has no
        swing after it: then the balance is its own, and it stays an attack with the name `paean`."""
        nonlocal cur, paean
        if cur and cur["bal"]:
            cur["dmg"] += paean
            attacks.append(cur)
        paean = cur["dmg"] if swing and cur and cur["attack"] == "paean" and not cur["bal"] else []
        cur = None

    for t, _, kind, text in whole_lines(rows):
        if kind == "head":
            continue
        first, last = first or t, t
        if kind == "P":
            close()
            infused, eq = False, 0.0
        elif kind == "I":
            what, _, body = text.partition(" ")
            try:
                data = json.loads(body)
            except ValueError:
                continue
            if what == "list":
                room = {i.get("id"): i for i in data} if isinstance(data, list) else {}
            elif what in ("add", "update"):
                room[data.get("id")] = data
            elif what == "remove":
                room.pop(data.get("id"), None)
        elif kind == "|":
            attack = next((a for a, start, *more in ATTACKS if text.startswith(start) and all(m in text for m in more)), None)
            if text.startswith(INFUSED):
                infused = True
            elif attack == "drawslash" and infused:
                attack, infused = "drawslash infused", False
            goes_on = cur is not None and (cur["attack"], attack) in GOES_ON
            if goes_on and attack == "combination":
                cur["attack"] = attack
            if attack and not goes_on:
                close(attack)
                alive = [i for i in room.values() if "m" in i.get("attrib", "") and "d" not in i.get("attrib", "")
                         and "x" not in i.get("attrib", "") and not PETS.search(i.get("name", ""))]
                ramp = ""
                if attack == "claw":            # a claw within 10 s of the last one adds a stack, five at most (the boon's text)
                    claws = min(5, claws + 1) if claw_t is not None and t - claw_t <= 10 else 0
                    claw_t = t
                    ramp = "full" if claws >= 5 else "ramp"
                said = text
                cur = {"t": t, "attack": attack, "bal": eq if attack in COST_FIRST else 0.0, "dmg": [], "ramp": ramp,
                       "targets": "several" if len(alive) > 1 else "one"}
                crit, carried = 1, False
                continue
            if text.startswith("You have scored"):
                crit = tier(text)
            elif text.startswith(CARRIED):
                carried = True
            elif RELAPSE in text:
                relapse = True
            elif text.startswith("Damage dealt:"):
                m = re.match(r"Damage dealt: ([\d,]+) ?\(?([^)]*)", text)
                if m:
                    value = int(m.group(1).replace(",", "")) / crit
                    source = m.group(2) + "|" + " ".join(said.split()[:3])
                    damage.append((t, value, crit, carried, relapse, source))
                    if cur and not relapse:
                        cur["dmg"].append((value, crit, carried, source))
                crit, carried, relapse = 1, False, False
            elif text.startswith("Balance used:") and cur and cur["attack"] not in EQ_COST:
                m = re.match(r"Balance used: (\d+(?:\.\d+)?)", text)
                cur["bal"] = float(m.group(1)) if m else 0.0
            elif text.startswith("Equilibrium used:"):
                m = re.match(r"Equilibrium used: (\d+(?:\.\d+)?)", text)
                eq = float(m.group(1)) if m else 0.0
                if cur and cur["attack"] in EQ_COST and not cur["bal"]:
                    cur["bal"] = eq
            # the line that a damage row belongs to: not the critical, and not the passives that print between
            if not text.startswith(("You have scored", "Your deadly prowess", "Your mind is bolstered", "Damage dealt:", CARRIED)):
                said = text
    close()
    return damage, attacks, (first, last)


def read_raw(paths):
    damage, attacks, spans = [], [], []
    for path in paths:
        d, a, span = parse_record(wade_raw.rows(path))
        damage += d
        attacks += a
        if span[0]:
            spans.append(span)
    merged = []
    for a, b in sorted(spans):
        if merged and a - merged[-1][1] <= 30:
            merged[-1][1] = max(merged[-1][1], b)
        else:
            merged.append([a, b])
    damage.sort()
    attacks.sort(key=lambda x: x["t"])
    return damage, attacks, merged


# --------------------------------------------------------------------------- the rows of one wade
def versions(journal):
    """[(time, package version)] of every `open` row of the wade log."""
    rows, _ = wade_db.read_journal(journal)
    return sorted((r.get("t") or 0, tuple(int(x) for x in re.findall(r"\d+", str(r.get("ver")))[:3])) for r in rows if r["e"] == "open")


def carry_free(opens, t):
    held = [v for at, v in opens if at <= (t or 0)]
    return bool(held) and held[-1] >= CARRY_FREE


def _round(x):
    return None if x is None else round(x, 1)


def rows_of_wade(w, data, raw, opens, wid=None):
    """The store rows of one wade of the database (`data` = the rows of this wade by table). `wid`: the id that the store has for it (`stored_id`). A new
    wade is named after the class that it began with: the class of the wade is its last one, and it changes when we go on as another."""
    damage, attacks, spans = raw
    fought = {r["ripple"]: r.get("class") or w["class"] for r in data["ripples"]}
    wid = wid or wade_id(w["started"], fought[min(fought)] if fought else w["class"])
    claimed = sorted((b["ripple"] or 1, b["boon"]) for b in data["boons"])
    lupus = lambda names: "Lupus" if any(b in LUPUS for b in names) else None
    out = [{"t": "wade", "wade": wid, "season": w["season"], "class": w["class"], "spec": w.get("spec"), "shrine": lupus(fold(b for _, b in claimed)),
            "last_ripple": w["last_ripple"], "end": w["end_reason"], "deaths": w["deaths"]}]
    offence = {o["ripple"]: o for o in data["offence"]}
    ends = [r["started"] + r["sec"] for r in data["ripples"] if r["started"] and r["sec"]]
    pool = plain_rows([x for x in attacks if w["started"] <= x["t"] <= max(ends, default=w["started"])])     # the whole wade: a fallback
    times = [d[0] for d in damage]
    for r in sorted(data["ripples"], key=lambda x: x["ripple"]):
        n = r["ripple"]
        held = fold(b for at, b in claimed if at <= n)
        cls = fought[n]
        spec = r.get("spec") or (w.get("spec") if cls == w["class"] else None)
        row = {"t": "ripple", "wade": wid, "ripple": n, "class": cls, "spec": spec, "season": w["season"],
               "shrine": lupus(held), "sec": _round(r["sec"]), "combat": _round(r["combat"]), "base": None, "how": None, "din": r["din"],
               "minhp": r["minhp"], "deaths": r["deaths"], "kills": r["kills"], "partial": r["partial"] or 0, "boss": bool(r["boss"]), "boons": held}
        a, b = r["started"], (r["started"] or 0) + (r["sec"] or 0)
        if a and r["sec"] and any(x <= a + 2 and y >= b - 2 for x, y in spans):
            hits = damage[bisect.bisect_left(times, a):bisect.bisect_right(times, b)]
            plain = [h[1] for h in hits if h[2] == 1 and not h[3]]
            mean = sum(plain) / len(plain) if plain else 0
            row["base"], row["how"] = round(sum(mean if h[3] else h[1] for h in hits)), "raw"
            out += attack_rows(wid, n, row, [x for x in attacks if a <= x["t"] <= b], hits, held, pool)
        elif r.get("dbase") is not None and carry_free(opens, a):
            row["base"], row["how"] = r["dbase"], "client"
        elif r.get("dbase") is not None or n in offence:
            row["base"], row["how"] = round(wade_stats.base_dealt(r, offence.get(n, {}))[0]), "carry"
        out.append(row)
    return wid, out


def plain_rows(attacks):
    """{(attack, source): [the plain damage rows]}: no critical and no carried overkill."""
    out = collections.defaultdict(list)
    for x in attacks:
        for v, c, carried, source in x["dmg"]:
            if c == 1 and not carried:
                out[(x["attack"], source)].append(v)
    return out


def attack_rows(wid, ripple, rip, attacks, hits, held, pool):
    groups = {}
    mine = plain_rows(attacks)

    def full(attack, v, c, carried, source):
        """A plain row as it is; a critical or carried row as the mean of our plain rows of its source (this ripple's, from 5 of them)."""
        if c == 1 and not carried:
            return v
        seen = mine.get((attack, source), [])
        if len(seen) < 5:
            seen = pool.get((attack, source)) or seen
        if not seen and carried:                # a carried row of a source that we have no plain row of
            seen = [x for (a, _), rows in mine.items() if a == attack for x in rows]
        return st.mean(seen) if seen else (0 if carried else v)

    for x in attacks:
        k = (x["attack"], x["targets"], x["ramp"])
        g = groups.setdefault(k, {"t": "attack", "wade": wid, "ripple": ripple, "attack": k[0], "targets": k[1], "ramp": k[2], "class": rip["class"],
                                  "uses": 0, "bal": 0.0, "dmg": 0.0, "dmg_plain": 0.0, "hit_sum": 0.0, "hit_n": 0, "later": 0.0,
                                  "mods": changes(k[0], held)})
        g["uses"] += 1
        g["bal"] += x["bal"]
        for v, c, carried, source in x["dmg"]:
            g["dmg"] += v if not carried else full(x["attack"], v, c, carried, source)
            g["dmg_plain"] += full(x["attack"], v, c, carried, source)
        if x["dmg"] and x["dmg"][0][1] == 1 and not x["dmg"][0][2]:        # one hit: the attack's first row, when it is a plain one
            g["hit_sum"] += x["dmg"][0][0]
            g["hit_n"] += 1
    # THE RELAPSE (Toxicologist): the venom of a bite does its damage a second time, later, and costs no balance.
    bites = [g for g in groups.values() if g["attack"] == "bite"]
    if "Toxicologist" in held and bites:
        again = [h for h in hits if h[4] and not h[3]]
        plain = [h[1] for h in again if h[2] == 1]
        top = max(bites, key=lambda g: g["uses"])
        top["later"] = sum(st.mean(plain) if plain else h[1] for h in again)
    out = []
    for _, g in sorted(groups.items()):
        for f in ("bal", "dmg", "dmg_plain", "hit_sum", "later"):
            g[f] = round(g[f], 1)
        out.append(g)
    return out


# --------------------------------------------------------------------------- the store
def wade_file(store, wid):
    return os.path.join(store, "wades", wid + ".jsonl")


def stored_id(store, started):
    """The id that the store has for the wade of this start, or None. One wade is one file, whatever class it goes on as: a file from before a change of
    class, or from an older version of this tool (it named the file after the last class), keeps its name and gets the rows."""
    found = sorted(glob.glob(os.path.join(glob.escape(store), "wades", wade_id(started, "*") + ".jsonl")))
    return os.path.basename(found[0])[:-len(".jsonl")] if found else None


def read_rows(path):
    if not os.path.exists(path):
        return []
    out = []
    with open(path, encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            if line.startswith(("<<<<<<<", "=======", ">>>>>>>")):      # both sides would count
                raise SystemExit("minmax_db: %s:%d holds a merge conflict. Take one side of it, then run update." % (path, n))
            if not line.startswith("{"):
                continue
            try:
                out.append(json.loads(line))
            except ValueError:
                raise SystemExit("minmax_db: %s:%d is not whole. Take the file back from git, then run update." % (path, n))
    return out


def merge(old, new):
    """The rows of one wade: what we had, improved by what we have now. A row only gets better: a better damage source, or the same
    source with at least as much of the ripple in it. The attack rows of a ripple are replaced together."""
    by = {key(r): r for r in old}
    was_attacks, fresh = collections.defaultdict(list), collections.defaultdict(list)
    for r in old:
        if r["t"] == "attack":
            was_attacks[r["ripple"]].append(r)
    for r in new:
        if r["t"] == "attack":
            fresh[r["ripple"]].append(r)
            continue
        was = by.get(key(r))
        if was and r["t"] == "ripple":
            if QUALITY[r["how"]] < QUALITY[was.get("how")] or (r["how"] == was.get("how") and (r["sec"] or 0) < (was.get("sec") or 0)):
                continue
        if was and r["t"] == "wade":
            a, b = r["last_ripple"] or 0, was.get("last_ripple") or 0
            if a < b or (a == b and r["end"] in (None, "open") and was.get("end") not in (None, "open")):     # an older copy does not reopen it
                continue
        by[key(r)] = r
    for ripple, rows in fresh.items():
        if sum(r["uses"] for r in rows) >= sum(r["uses"] for r in was_attacks.get(ripple, [])):
            for r in was_attacks.get(ripple, []):
                by.pop(key(r), None)
            for r in rows:
                by[key(r)] = r
    order = {"wade": 0, "ripple": 1, "attack": 2}
    return sorted(by.values(), key=lambda r: (order[r["t"]], key(r)[1:]))


def write_rows(path, rows):
    """True when the file changed."""
    text = "".join(dumps(r) + "\n" for r in rows)
    if os.path.exists(path):
        with open(path, encoding="utf-8", newline="") as f:
            if f.read().replace("\r\n", "\n") == text:
                return False
    os.makedirs(os.path.dirname(path), exist_ok=True)
    part = path + ".part"                       # an update that is stopped leaves the old file whole
    with open(part, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(part, path)
    return True


def load_store(store):
    s = {"wade": [], "ripple": [], "attack": []}
    for path in sorted(glob.glob(os.path.join(glob.escape(store), "wades", "*.jsonl"))):
        for r in read_rows(path):
            s[r["t"]].append(r)
    return {"wades": s["wade"], "ripples": s["ripple"], "attacks": s["attack"], "boons": read_rows(os.path.join(store, "boons.jsonl")),
            "baseline": read_rows(os.path.join(store, "baseline.jsonl"))}


def update(profile, store=STORE, build=BUILD, raw_dirs=()):
    path, _, _ = wade_db.build(profile, build, offline=True)
    data = wade_stats.load(path)
    by = collections.defaultdict(lambda: collections.defaultdict(list))
    for table in ("ripples", "boons", "offence"):
        for r in data[table]:
            by[r["wade"]][table].append(r)
    opens = versions(os.path.join(build, "journal"))
    raw = read_raw(raw_files(profile, raw_dirs))
    changed = 0
    for w in data["wades"]:
        if w["source"] != "log" or not w["started"] or not w["class"]:
            continue
        wid, rows = rows_of_wade(w, by[w["id"]], raw, opens, stored_id(store, w["started"]))
        target = wade_file(store, wid)
        changed += write_rows(target, merge(read_rows(target), rows))
    changed += write_rows(os.path.join(store, "boons.jsonl"), boon_rows(load_store(store)))
    return changed, load_store(store)


# --------------------------------------------------------------------------- the admin's test
def dpstest_rows(text, source):
    """The rows of `DPSTEST LIST` and `DPSTEST RESULTS PRIMARY`. The columns 12B, 16B, 19B and their second row "(art)" are the game's own;
    what they mean and the unit of the figure are not said, so nothing here says it either."""
    read = re.search(r"read in the live game on (\d{4}-\d\d-\d\d)", text)
    commands, results, part, last = {}, {}, None, None
    for line in text.splitlines():
        if line.startswith("> dpstest"):
            part = "results" if "results" in line else "list"
            continue
        if part == "list":
            m = re.match(r"(\w+)\s{2,}(\S.*?)\s*$", line)
            if m and m.group(1) != "Name":
                commands[m.group(1)] = m.group(2)
        elif part == "results":
            m = re.match(r"(\w+|\s+\(art\))\s+(\d[\d\s]*)$", line)
            if not m:
                continue
            v = [int(x) for x in m.group(2).split()]
            v = [None] * (3 - len(v)) + v                     # a missing first figure is the column 12B
            if "(art)" in m.group(1):
                if last:
                    results[last]["art"] = v
            else:
                last = m.group(1)
                results[last] = {"plain": v, "art": [None] * 3}
    out = []
    for name in sorted(set(commands) | set(results)):
        cls, ours = TESTS.get(name, (None, None))
        r = results.get(name)
        out.append({"t": "baseline", "source": "ADMIN TEST", "read": read.group(1) if read else None, "test": name, "class": cls,
                    "our_attack": ours, "attack": commands.get(name), "raw": source,
                    "12B": r["plain"][0] if r else None, "16B": r["plain"][1] if r else None, "19B": r["plain"][2] if r else None,
                    "12B_art": r["art"][0] if r else None, "16B_art": r["art"][1] if r else None, "19B_art": r["art"][2] if r else None,
                    "conditions": "an admin's test; unit and the meaning of 12B/16B/19B and (art) not stated by the game; the list and "
                                  "the results were cut at the page break (58% and 91% shown)"})
    return out


# --------------------------------------------------------------------------- the boons
def usable(r, basis):
    how = ("raw", "client") if basis == "base" else ("carry",)
    return r["how"] in how and not r["partial"] and (r["combat"] or 0) > 15 and r["base"]


def window(rips, a, b, basis):
    v = [rips[i] for i in range(a, b) if i in rips and usable(rips[i], basis)]
    if len(v) < 2:
        return None
    return math.log(sum(x["base"] for x in v) / sum(x["combat"] for x in v))


def claims(rips):
    """{ripple: boons first held there}; only where the ripple before is in the store."""
    out = {}
    for n, r in rips.items():
        if n - 1 in rips:
            new = collections.Counter(r["boons"]) - collections.Counter(rips[n - 1]["boons"])
            if new:
                out[n] = sorted(new)
    return out


def boon_rows(s):
    wades = collections.defaultdict(dict)       # (wade, class): the ripples of one class only, or a change of class would read as the effect of a boon
    for r in s["ripples"]:
        wades[(r["wade"], r["class"])][r["ripple"]] = r
    # what a ripple's damage grows in four ripples at this depth, whatever we took: the expectation
    grow = collections.defaultdict(list)
    for basis in ("base", "carry"):
        for rips in wades.values():
            for n in sorted(rips):
                a, b = window(rips, n - 4, n, basis), window(rips, n, n + 4, basis)
                if a is not None and b is not None:
                    grow[band(n)].append(b - a)
    expect = {k: st.mean(v) for k, v in grow.items()}
    spread = [x - expect[k] for k, v in grow.items() for x in v]
    sd = st.pstdev(spread) if spread else 0
    effects = collections.defaultdict(list)
    for wid, rips in sorted(wades.items()):
        for n, boons in sorted(claims(rips).items()):
            for basis in ("base", "carry"):
                a, b = window(rips, n - 4, n, basis), window(rips, n, n + 4, basis)
                if a is None or b is None:
                    continue
                for boon in boons:
                    effects[(boon, basis)].append((b - a - expect.get(band(n), 0), wid[1]))
    out = []
    for (boon, basis), v in sorted(effects.items()):
        mean, n = st.mean(x for x, _ in v), len(v)
        out.append({"t": "ripple_effect", "boon": boon, "basis": basis, "pct": round(100 * (math.exp(mean) - 1)), "n": n,
                    "tstat": round(mean / (sd / math.sqrt(n)), 1) if sd else 0, "classes": sorted({c for _, c in v if c}),
                    "applies": applies(boon)})
    return out + attack_effects(s, wades)


def applies(boon):
    if boon in ANY_ATTACK:
        return "any attack"
    hit = sorted(a for a, names in BY_ATTACK.items() if boon in names)
    return ", ".join(hit) if hit else "not a damage boon of our list"


def attack_effects(s, wades):
    """The same wade, the same attack, three ripples before a claim against three after: the direct hit and the damage a balance second."""
    by = collections.defaultdict(list)
    for r in s["attacks"]:
        by[((r["wade"], r["class"]), r["attack"])].append(r)
    found = collections.defaultdict(list)
    for (wid, attack), rows in sorted(by.items()):
        for n, boons in sorted(claims(wades[wid]).items()):
            a = [r for r in rows if n - 3 <= r["ripple"] < n]
            b = [r for r in rows if n <= r["ripple"] < n + 3]
            if min(sum(r["uses"] for r in a), sum(r["uses"] for r in b)) < 20 or min(sum(r["hit_n"] for r in a), sum(r["hit_n"] for r in b)) < 10:
                continue
            mine = [x for x in boons if changes(attack, [x])]
            for boon in mine:
                found[(boon, attack)].append((a, b, len(mine) == 1, a[0]["class"]))
    hit = lambda rows: sum(r["hit_sum"] for r in rows) / sum(r["hit_n"] for r in rows)
    rate = lambda rows: sum(r["dmg_plain"] + r["later"] for r in rows) / sum(r["bal"] for r in rows)
    out = []
    for (boon, attack), v in sorted(found.items()):
        a = [r for x in v for r in x[0]]
        b = [r for x in v for r in x[1]]
        out.append({"t": "attack_effect", "boon": boon, "attack": attack, "class": "/".join(sorted({x[3] for x in v})), "wades": len(v),
                    "alone": all(x[2] for x in v), "hits_before": sum(r["hit_n"] for r in a), "hits_after": sum(r["hit_n"] for r in b),
                    "uses_before": sum(r["uses"] for r in a), "uses_after": sum(r["uses"] for r in b),
                    "hit_pct": round(100 * (hit(b) / hit(a) - 1)), "rate_pct": round(100 * (rate(b) / rate(a) - 1))})
    return out


# --------------------------------------------------------------------------- the tables
def attack_table(attacks, base_only=False, by=("class", "attack")):
    """{key: totals}. base_only: only the hits with no boon held that changes this attack (layer a)."""
    out = {}
    for r in attacks:
        if base_only and r["mods"]:
            continue
        k = tuple(band(r["ripple"]) if f == "band" else r[f] for f in by)
        g = out.setdefault(k, {"uses": 0, "bal": 0.0, "dmg": 0.0, "dmg_plain": 0.0, "hit_sum": 0.0, "hit_n": 0, "later": 0.0, "wades": set(), "mods": collections.Counter()})
        for f in ("uses", "bal", "dmg", "dmg_plain", "hit_sum", "hit_n", "later"):
            g[f] += r[f]
        g["wades"].add(r["wade"])
        for m in r["mods"]:
            g["mods"][m] += r["uses"]
    for g in out.values():
        g["rate"] = (g["dmg_plain"] + g["later"]) / g["bal"] if g["bal"] else 0
        g["cut"] = (g["dmg"] + g["later"]) / g["bal"] if g["bal"] else 0        # criticals only divided back: the low side
        g["hit"] = g["hit_sum"] / g["hit_n"] if g["hit_n"] else 0
    return out


def name_of(r):
    who = r["class"]
    if r.get("spec"):                       # only a knight has one (mnemosyne/020 knightSpec)
        who += ", " + r["spec"]
    return "%s, season %s" % (who, r["season"])


def depth_table(s):
    """{(name, corrected, band): totals} of the finished ripples with a damage figure."""
    out = {}
    for r in s["ripples"]:
        if r["partial"] or (r["combat"] or 0) <= 15 or not r["base"]:
            continue
        k = (name_of(r), r["how"] != "carry", band(r["ripple"]))
        g = out.setdefault(k, {"base": 0, "combat": 0.0, "sec": 0.0, "n": 0, "deaths": 0, "din": 0})
        g["base"] += r["base"]
        g["combat"] += r["combat"]
        g["sec"] += r["sec"] or 0
        g["n"] += 1
        g["deaths"] += r["deaths"] or 0
        g["din"] += r["din"] or 0
    return out


def num(x):
    return "{:,}".format(int(round(x)))


def mods_text(c, total, cap=6):
    return ", ".join("%s (%d%%)" % (m, round(100 * n / total)) for m, n in c.most_common(cap)) or "none"


def base_lines(s):
    """Layer a and, beside it, all hits: (class, attack, boon-free totals or None, all totals)."""
    free, every = attack_table(s["attacks"], True), attack_table(s["attacks"])
    return [(k[0], k[1], free.get(k), v) for k, v in sorted(every.items(), key=lambda kv: (kv[0][0] or "", -kv[1]["uses"], kv[0][1]))]


def versus(s):
    """Serpent's bite and the Lupus attacks, by depth: {band: {name: totals}}."""
    rows = []
    for r in s["attacks"]:
        if r["attack"] == "bite":
            extra = [m for m in ("Serpent's Maw", "Toxicologist") if m in r["mods"]]
            rows.append(dict(r, pick="Bite" + (" with " + " and ".join(extra) if extra else ", neither Maw nor Toxicologist")))
        if r["attack"] in KIT:
            rows.append(dict(r, pick="CLAW, FRENZY and DEVOUR"))
        if r["attack"] == "claw":
            rows.append(dict(r, pick="CLAW alone, five stacks" if r["ramp"] == "full" else "CLAW alone, building up"))
    out = collections.defaultdict(dict)
    for (b, pick), g in attack_table(rows, by=("band", "pick")).items():
        out[b][pick] = g
    return out


def admin_rows(s):
    """The admin's test for the classes that we have data for."""
    return sorted((r for r in s["baseline"] if r.get("class") in OURS_CLASSES and r.get("19B_art") is not None),
                  key=lambda r: (r["class"], -r["19B_art"]))


def plural(n, word):
    return "%s %s%s" % (num(n), word, "" if n == 1 else "s")


def picks(s, d):
    """The choices that our own figures bear on: [(choice, why, how sure)]. A row whose figures are not there is left out."""
    out = []

    def rate(name, i):
        g = d.get((name, False, i))
        return g["base"] / g["combat"] if g and g["n"] >= 4 else None
    pairs = [(rate("Runewarden, Sword and Shield, season 2", i), rate("Runewarden, Two Handed, season 2", i)) for i in range(5)]
    won = [BANDS[i] for i, (a, b) in enumerate(pairs) if a and b and a > b]
    if won:
        out.append(("Sword and Shield or Two Handed", "Season 2: Sword and Shield did more damage a second at ripples %s." % "; ".join(won),
                    "OPEN: different wades, and figures that hold the figurine's carry"))
    wid = collections.defaultdict(set)
    for r in s["ripples"]:
        wid[r["wade"]].update(r["boons"])
    deep = [w for w in s["wades"] if (w["last_ripple"] or 0) >= 44]
    if deep:
        had = sum("Death's Demise" in wid[w["wade"]] for w in deep)
        out.append(("Death's Demise early", "%d of our %d wades that reached ripple 44 held it." % (had, len(deep)),
                    "Your rule; deep wades hold more of every boon"))
    nail = attack_table([r for r in s["attacks"] if r["attack"] == "claw" and "Hammer and Nail" in r["mods"]], by=("targets",))
    if ("one",) in nail and ("several",) in nail:
        one, two = nail[("one",)], nail[("several",)]
        out.append(("Hammer and Nail with Lupus", "CLAW did %s a second against one denizen and %s with several in the room."
                    % (num(one["rate"]), num(two["rate"])), "%s and %s, one class" % (plural(one["uses"], "swing"), plural(two["uses"], "swing"))))
    for r in s["boons"]:
        if r["t"] == "attack_effect" and r["boon"] == "Toxicologist":
            out.append(("Toxicologist on Serpent", "The bite did %+d%% a balance second after it; one hit %+d%%: so the second dose is likely the gain."
                        % (r["rate_pct"], r["hit_pct"]), "%s, %d and %d uses" % (plural(r["wades"], "wade"), r["uses_before"], r["uses_after"])))
    return out


def cell(r, f):
    return "-" if r.get(f) is None else str(r[f])


def report(s):
    lines = ["ADMIN TEST (not ours; unit and the meaning of the columns not stated): 12B 16B 19B | with (art)"]
    for r in admin_rows(s):
        lines.append("  %-11s %-16s %s %s %s | %s %s %s" % (r["class"], r["test"], cell(r, "12B"), cell(r, "16B"), cell(r, "19B"),
                                                          cell(r, "12B_art"), cell(r, "16B_art"), cell(r, "19B_art")))
    lines += ["", "OUR ATTACKS. Base damage a balance second; clean = no boon held that changes this attack.",
              "%-12s %-12s %22s %30s" % ("class", "attack", "clean a second (hits)", "all a second (uses, wades)")]
    for cls, attack, free, every in base_lines(s):
        a = "%s (%d)" % (num(free["rate"]), free["hit_n"]) if free else "no such hit"
        lines.append("%-12s %-12s %22s %30s" % (cls, attack, a, "%s (%d, %d)" % (num(every["rate"]), every["uses"], len(every["wades"]))))
    lines += ["", "BITE AGAINST THE LUPUS ATTACKS, by ripple."]
    for b, picks in sorted(versus(s).items()):
        for pick, g in sorted(picks.items()):
            lines.append("  %-14s %-52s %7s a second (divided only %7s)  hit %6s  uses %5d  wades %d"
                         % (BANDS[b], pick, num(g["rate"]), num(g["cut"]), num(g["hit"]), g["uses"], len(g["wades"])))
    lines += ["", "BOONS. Damage a second in the four ripples from the claim against the four before, above the usual growth."]
    for r in sorted((r for r in s["boons"] if r["t"] == "ripple_effect" and r["n"] >= 3), key=lambda r: (-r["pct"], r["boon"])):
        lines.append("  %-28s %-6s %+5d%%  t %4.1f  n %2d  %s" % (r["boon"], r["basis"], r["pct"], r["tstat"], r["n"], r["applies"]))
    lines += ["", "BOONS on one attack (same wade, three ripples before and after)."]
    for r in s["boons"]:
        if r["t"] == "attack_effect":
            lines.append("  %-28s %-12s hit %+5d%%  a second %+5d%%  uses %d/%d  wades %d%s"
                         % (r["boon"], r["attack"], r["hit_pct"], r["rate_pct"], r["uses_before"], r["uses_after"], r["wades"], "" if r["alone"] else " (with others)"))
    return "\n".join(lines)


# --------------------------------------------------------------------------- the page
CSS = """:root{--bg:#fff;--ink:#191919;--mut:#666;--line:#e4e4e4;--top:#257de0;--bar:#b9c6d6;--card:#f7f7f7}
@media(prefers-color-scheme:dark){:root{--bg:#191919;--ink:#efefef;--mut:#9c9c9c;--line:#333;--top:#338ced;--bar:#4a5766;--card:#222}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 system-ui,"Segoe UI",sans-serif}
main{max-width:1080px;margin:0 auto;padding:40px 24px 80px}h1{font-size:30px;line-height:1.2;margin:0 0 8px}h2{font-size:21px;margin:44px 0 8px}h3{font-size:14px;margin:18px 0 10px;color:var(--mut);font-weight:600}
p,li{max-width:74ch}.sub{color:var(--mut);margin:0 0 22px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(440px,1fr));gap:28px 36px}
@media(max-width:560px){.grid{grid-template-columns:1fr}.row{grid-template-columns:1fr!important;gap:0!important}}
.row{display:grid;grid-template-columns:230px 1fr;gap:10px;align-items:center;padding:3px 0;font-size:13px;outline-offset:2px}.track{display:flex;align-items:center;gap:7px;padding-right:56px}.bar{height:16px;background:var(--bar);border-radius:0 4px 4px 0;flex:none}.bar.top{background:var(--top)}.bar.old{opacity:.45}.val{font-variant-numeric:tabular-nums;margin-right:-56px}.row:hover .bar{filter:brightness(.9)}
.wrap{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:14px;margin:10px 0}th,td{text-align:left;padding:8px 12px 8px 0;border-bottom:1px solid var(--line);vertical-align:top;font-variant-numeric:tabular-nums}th{color:var(--mut);font-weight:600}td small{display:block;color:var(--mut)}
.note{background:var(--card);border-radius:8px;padding:14px 18px;margin:18px 0}.note p{margin:0}#tip{position:fixed;pointer-events:none;background:var(--ink);color:var(--bg);padding:7px 10px;border-radius:6px;font-size:13px;max-width:320px;opacity:0;transition:opacity .1s}"""

SCRIPT = """const t=document.getElementById('tip');document.querySelectorAll('.row').forEach(r=>{const s=(x,y)=>{t.textContent=r.dataset.tip;t.style.opacity=1;t.style.left=Math.min(x+14,innerWidth-330)+'px';t.style.top=Math.min(y+14,innerHeight-80)+'px'};r.onmousemove=e=>s(e.clientX,e.clientY);r.onfocus=()=>{const b=r.getBoundingClientRect();s(b.left+200,b.bottom-10)};r.onmouseleave=r.onblur=()=>t.style.opacity=0})"""


def e(x):
    return html.escape(str(x))


def table(head, rows):
    return ('<div class="wrap"><table><tr>%s</tr>%s</table></div>'
            % ("".join("<th>%s</th>" % e(h) for h in head), "".join("<tr>%s</tr>" % "".join("<td>%s</td>" % c for c in r) for r in rows)))


def sure(t, n):
    if n < 4:
        return "too few to say"
    return "stands clear of chance" if abs(t) >= 3.5 else "a lead, not proof" if abs(t) >= 2 else "could be chance"


def page(s):
    out = []
    add = out.append
    best = {}
    for w in s["wades"]:
        who = w["class"] + (", " + w["spec"] if w.get("spec") else "")
        best[who] = max(best.get(who, 0), w["last_ripple"] or 0)
    order = sorted(best.items(), key=lambda kv: (-kv[1], kv[0]))
    vs = versus(s)
    add("<h1>What each attack, boon and class did for us</h1>")
    add('<p class="sub">Damage without critical hits. Three things are kept apart: an attack on its own, what a boon added, and what we really '
        "did in a ripple.</p><ul>")
    if order:
        add("<li><b>Deepest:</b> %s.</li>" % e(", ".join("%s reached ripple %d" % kv for kv in order[:4])))
    bites = attack_table([r for r in s["attacks"] if r["attack"] == "bite"], by=("attack",)).get(("bite",))
    kit = attack_table([dict(r, attack="kit") for r in s["attacks"] if r["attack"] in KIT], by=("attack",)).get(("kit",))
    if bites and kit:
        add("<li><b>One main attack or the other:</b> the Lupus attacks did %s a balance second (on Runewarden), the Serpent's bite %s. "
            "No Serpent has used the claws yet, so this is not settled for a Serpent.</li>" % (num(kit["rate"]), num(bites["rate"])))
    add("</ul>")

    add("<h2>1. Each attack on its own</h2><h3>A game admin's test, with no boon (not ours)</h3>")
    admin = admin_rows(s)
    if admin:
        add("<p>The game's DPSTEST, read on %s. The game does not say what 12B, 16B, 19B or (art) mean, or what the number counts, so compare these "
            "only with each other. Both answers were cut at the page break. It has no bite result and no Lupus attack.</p>" % e(admin[0]["read"]))
        add(table(["Class", "Test", "12B", "16B", "19B", "12B (art)", "16B (art)", "19B (art)"],
                  [[e(r["class"]), e(r["test"]) + ("<small>%s</small>" % e(r["attack"]) if r.get("attack") else "")]
                   + [cell(r, f) for f in ("12B", "16B", "19B", "12B_art", "16B_art", "19B_art")] for r in admin]))
    else:
        add('<p class="sub">Not read yet.</p>')
    add("<h3>Ours</h3><p>\"Clean\" counts only hits made while we held no boon that changes that attack. \"As played\" counts every use, with whatever "
        "we held. A second is a second of balance, as the game said it. These are not the admin's unit.</p>")
    rows = []
    for cls, attack, free, every in base_lines(s):
        clean = ("%s a second<small>%s a hit, %s, %s</small>" % (num(free["rate"]), num(free["hit"]), plural(free["hit_n"], "hit"), plural(len(free["wades"]), "wade"))) if free else "none yet"
        rows.append([e("%s: %s" % (cls, attack)), clean,
                     "%s a second<small>%s a hit, %s, %s</small>" % (num(every["rate"]), num(every["hit"]), plural(every["uses"], "use"), plural(len(every["wades"]), "wade")),
                     "<small>%s</small>" % e(mods_text(every["mods"], every["uses"]))])
    add(table(["Attack", "Clean", "As played", "Damage boons held, share of uses"], rows))

    add("<h2>2. Serpent's bite against the Lupus attacks</h2><p>A character uses one or the other as its main attack. What a class brings beside "
        "CLAW is everything that is not the main attack: battlerage, passives, bloodshield, pets. Those are not in these figures.</p>")
    kinds = sorted({p for v in vs.values() for p in v})
    if kinds:
        add(table(["Ripples"] + kinds, [[e(BANDS[b])] + [("%s<small>%s, %s</small>" % (num(vs[b][p]["rate"]), plural(vs[b][p]["uses"], "use"), plural(len(vs[b][p]["wades"]), "wade")))
                                                          if p in vs[b] else "-" for p in kinds] for b in sorted(vs)]))
    add('<div class="note"><p><b>How sure: open.</b> Every claw use on record is from a Runewarden and every bite from a Serpent, with different boons '
        "and weapons. We do not know whether a claw hit is the same size on another class. The one test: on the Serpent, take the Lupus shrine and use "
        "CLAW for ten ripples. If a plain claw hit is the size it is on the Runewarden with the same boons, the claw carries over.</p></div>")

    add("<h2>3. What we really did, by depth</h2><p>Damage a second of fighting. A pale bar still holds the Maya figurine's extra critical damage "
        "and reads too high: compare pale with pale only. Fewer than 4 ripples are left out.</p>")
    d = depth_table(s)
    panels = []
    for i, b in enumerate(BANDS):
        parts = []
        for corrected in (True, False):
            mine = sorted(((n, g) for (n, c, bi), g in d.items() if bi == i and c == corrected and g["n"] >= 4),
                          key=lambda x: (-x[1]["base"] / x[1]["combat"], x[0]))
            if not mine:
                continue
            mx = mine[0][1]["base"] / mine[0][1]["combat"]
            parts.append("<h3>%s</h3>" % ("Corrected" if corrected else "Not corrected (reads too high)"))
            for j, (name, g) in enumerate(mine):
                v = g["base"] / g["combat"]
                tip = "%s, ripples %s: %s a second, %d s a ripple, %d deaths, %s damage taken a ripple, %d ripples" % (
                    name, b, num(v), g["sec"] / g["n"], g["deaths"], num(g["din"] / g["n"]), g["n"])
                style = ("bar top" if j == 0 and corrected else "bar") + ("" if corrected else " old")
                parts.append('<div class="row" tabindex="0" data-tip="%s"><span>%s</span><span class="track"><span class="%s" style="width:%.1f%%"></span>'
                             '<span class="val">%s</span></span></div>' % (e(tip), e(name), style, max(1.5, 100 * v / mx), num(v)))
        if parts:
            panels.append("<section><h3>Ripples %s</h3>%s</section>" % (e(b), "".join(parts)))
    add('<div class="grid">%s</div>' % "".join(panels))

    add("<h2>4. What each boon did</h2><p>Damage a second in the four ripples from the one where we first had the boon, against the four before, "
        "above what that depth usually gains. Corrected and not corrected wades are counted apart. Only boons with 3 or more samples.</p>")
    eff = sorted((r for r in s["boons"] if r["t"] == "ripple_effect" and r["n"] >= 3), key=lambda r: (-r["pct"], r["boon"]))
    add(table(["Boon", "Change", "Samples", "How sure", "Belongs to", "Seen with"],
              [[e(r["boon"]), "%+d%%<small>%s</small>" % (r["pct"], "corrected" if r["basis"] == "base" else "not corrected"), r["n"],
                "%s<small>t %s</small>" % (sure(r["tstat"], r["n"]), r["tstat"]), e(r["applies"]), e(", ".join(r["classes"]))] for r in eff]))
    ae = [r for r in s["boons"] if r["t"] == "attack_effect"]
    add("<h3>On one attack, in the same wade (three ripples before and after)</h3>")
    add(table(["Boon", "Attack", "One hit", "A balance second", "Uses before and after", "Wades"],
              [[e(r["boon"]), e("%s: %s" % (r["class"], r["attack"])), "%+d%%" % r["hit_pct"], "%+d%%" % r["rate_pct"],
                "%d and %d" % (r["uses_before"], r["uses_after"]), "%d%s" % (r["wades"], "" if r["alone"] else "<small>another damage boon came with it</small>")]
               for r in ae]) if ae else '<p class="sub">No claim has 20 uses on both sides yet.</p>')

    add("<h2>What to pick</h2>")
    add(table(["Choice", "Why", "How sure"], [[e(a), e(b), e(c)] for a, b, c in picks(s, d)]))
    add("<h2>Who could go with Lupus</h2><p>CLAW, FRENZY and DEVOUR are then the main attack. A class brings only what is not the main attack. "
        "Only Runewarden is measured; the others come from the boon texts.</p>")
    add(table(["Class", "What it brings beside CLAW", "What speaks against it"],
              [["Runewarden", "Battlerage, runes on the ground, the falcon, Hammer and Nail, BISECT to finish", "Nothing measured"],
               ["Bard", "Songstep: +50% damage in one dance, 25% resistance in another; battlerage", "It needs that legendary boon"],
               ["Depthswalker", "Flashforward, a common boon: +20% damage; battlerage", "No wade recorded"],
               ["Serpent", "Battlerage, passives, the bloodshield, the pet", "Its own bite is its main attack, and CLAW takes its place"]]))
    add("<h2>Still needed, in this order</h2><ol><li><b>Serpent with the Lupus shrine,</b> ten ripples: it settles claws against the bite.</li>"
        "<li><b>The first ripples of a new wade with the raw record on:</b> they give the clean figures.</li>"
        "<li><b>One wade each with Depthswalker, Blademaster and Monk.</b></li>"
        "<li><b>The other computer's wades:</b> run the update there too.</li></ol>")
    add("<h2>How far to trust this</h2><p>Most rows are one to six wades, and boons differ from wade to wade. The deepest rows hold only the wades that "
        "lived that long, so they flatter every class. Season 2 and season 3 have different boons. With this many boons, some look good by chance.</p>")
    add("<h2>All numbers</h2>")
    d_rows = []
    for name, corrected in sorted({(n, c) for n, c, _ in d}):
        cells = []
        for i in range(5):
            g = d.get((name, corrected, i))
            cells.append("%s<small>%d s, %d deaths, n %d</small>" % (num(g["base"] / g["combat"]), g["sec"] / g["n"], g["deaths"], g["n"]) if g else "-")
        d_rows.append(["%s<small>%s</small>" % (e(name), "corrected" if corrected else "not corrected")] + cells)
    add(table(["Damage a second"] + BANDS, d_rows))
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            "<title>Mnemosyne min-max</title><style>%s</style></head><body><main>%s</main><div id=\"tip\" role=\"status\"></div><script>%s</script></body></html>"
            % (CSS, "".join(out), SCRIPT))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", choices=["update", "page", "report", "ask", "baseline"])
    ap.add_argument("file", nargs="?", help="baseline: the file with the DPSTEST answers")
    ap.add_argument("--profile")
    ap.add_argument("--store", default=STORE)
    ap.add_argument("--build", default=BUILD, help="working folder for the database that the update builds (outside git)")
    ap.add_argument("--raw", action="append", default=[], help="one more folder of raw wade records")
    ap.add_argument("--out", default=PAGE)
    a = ap.parse_args(argv)
    if a.command == "update":
        profile = a.profile or wade_db.find_profile()
        if not profile:
            print("no Mudlet profile with a wade log")
            return 2
        changed, s = update(profile, a.store, a.build, a.raw)
        print("%d files changed; %d wades, %d ripple rows, %d attack rows, %d boon rows"
              % (changed, len(s["wades"]), len(s["ripples"]), len(s["attacks"]), len(s["boons"])))
        return 0
    if a.command == "baseline":
        if not a.file:
            ap.error("baseline needs the file")
        with open(a.file, encoding="utf-8") as f:
            rows = dpstest_rows(f.read(), os.path.relpath(a.file, ROOT).replace("\\", "/"))
        path = os.path.join(a.store, "baseline.jsonl")
        by = {(r["test"], r["read"]): r for r in read_rows(path) + rows}
        write_rows(path, [by[k] for k in sorted(by)])
        print("%d rows of this file, %d in the table" % (len(rows), len(by)))
        return 0
    s = load_store(a.store)
    if a.command == "page":
        os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
        with open(a.out, "w", encoding="utf-8") as f:
            f.write(page(s))
        print(a.out)
        return 0
    print(report(s))
    return 0


if __name__ == "__main__":
    sys.exit(main())
