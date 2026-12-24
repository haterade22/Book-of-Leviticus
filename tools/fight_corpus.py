#!/usr/bin/env python3
"""The fight corpus: every combat log in kb/raw/logs, annotated line by line, filtered by a lens, and turned into the
tables that the analyses and the simulators read. Design and the standard: docs/plans/fight-corpus.md; how to use it:
.claude/projects/fight-corpus/README.md.

    python -B tools/fight_corpus.py                       # write kb/sim/corpus.json and kb/sim/corpus.md
    python -B tools/fight_corpus.py --check               # regenerate in memory, diff, validate; exit 1 on a fault
    python -B tools/fight_corpus.py --audit               # coverage, the UNKNOWN queue (top 20), facts not yet filed
    python -B tools/fight_corpus.py --lens other.json     # derive everything through another lens; prints, writes nothing
    python -B tools/fight_corpus.py --fights              # the fights table
    python -B tools/fight_corpus.py --class Serpent --stat cadence    # or --stat gives
    python -B tools/fight_corpus.py --opponent Aegoth --cure-order    # a curer: an opponent of ours, or a logger
    python -B tools/fight_corpus.py --annotate <fight id> [--unknown] # layer 2 of one fight, one JSON row per line
    python -B tools/fight_corpus.py --dump <fight id> [--no-prompts]  # one fight's event stream as JSON Lines
    python -B tools/fight_corpus.py --sqlite <path>       # fights, annotations and events in one SQLite file (not for git)

THE THREE LAYERS
1. RAW: kb/raw/logs, kept for ever and never edited. This tool only reads it.
2. ANNOTATION: every row of every log gets a category (CATEGORIES), with side, actor, target, affliction, ability and time,
   by rules that cite our trigger patterns and the kb tables. A row no rule knows is UNKNOWN: it is kept, and the UNKNOWN
   rows, grouped by shape and ranked by count, are the learning queue.
3. LENS: kb/sim/corpus_lens.json says which categories, views and grades are useful and the parameters of each table. Every
   derived table reads only what the lens passes; a new lens derives everything again from layers 1 and 2.

THE EVENT STREAM is version 2 of the stream of tools/kb_events.py; each version-1 field keeps its meaning:

    {"v": 2, "src": "Z5cyffxx", "t": 12.929, "side": "A", "actor": "Seurimas", "kind": "attack", "name": "dstab",
     "args": [], "view": "lines", "row": 196}

side    V the logger (the "you" of the log, attacker or victim), A another named person, W nobody (a tick, a pet).
t       kb_timing's one stamp rule (the next prompt's stamp); a sent, GMCP or tracker row of our recorder has its own stamp;
        a log whose lines carry their own stamp (our wade death logs) uses that. null in a log with no stamp at all.
view    lines (game text), sent (a command we sent), gmcp (our GMCP afflictions and defences), tracker (what our tracker
        believed of the target). Only lines and gmcp are facts of the game.
kind    version 1's (attack, attack.part, hypnosis, classcure, pet, venom, cure, defence, refused, spend, recover, gain,
        lose, death, prompt) and, new: block (shield, rebounding, parry, dodge, reflection, miss, curseward, absorb: never a
        cure), kill, tar.gain / tar.lose, command (another person's typed command, which MIND SAPIENCE shows).

Grades: OURS (our recorder or our own client log) or ANOTHER PLAYER (a log another player made: evidence of what happened
to them, not a rule; "these players only know what they know"). The annotations and the stream are never written into
git: they are regenerated from kb/raw/logs in seconds.
"""

import argparse
import collections
import glob
import hashlib
import json
import os
import re
import sqlite3
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kb_timing as kb  # noqa: E402
import kb_events as E  # noqa: E402
import kb_replay as rp  # noqa: E402
import opponent_model as om  # noqa: E402

ROOT = kb.ROOT
OUT_JSON = os.path.join(ROOT, "kb", "sim", "corpus.json")
OUT_MD = os.path.join(ROOT, "kb", "sim", "corpus.md")
LENS = os.path.join(ROOT, "kb", "sim", "corpus_lens.json")
CONFLICTS = os.path.join(ROOT, "kb", "CONFLICTS.md")
GROUP_PARAMS = os.path.join(ROOT, "tools", "sim", "group", "params.json")
# tools/kb_attack_map.py's per-log map (generated, --check in CI): each line where another person acts, the ability we
# believe it is and a grade (HIGH, MEDIUM, LOW, UNKNOWN). The annotation carries it; this tool does not map again.
ATTACK_MAP = os.path.join(ROOT, "kb", "combat", "attack-map")
STREAM_VERSION = 2
CORPUS_VERSION = 1
WHO = r"(?P<who>[A-Z][a-z]+)"

# ---------------------------------------------------------------------------------------------
# LAYER 2, part 1: the event rules, and where each pattern comes from
# ---------------------------------------------------------------------------------------------

# Attacks on the logger: every pattern of the package's class triggers (src_new/.../determine_class/*.lua). The first group
# is the attacker. kb_replay.read_grabs leaves out the four knight files and 031/032 because they prove no class; an attack
# they still are, so here they count, with class Knight or none.
GRAB_FILES = os.path.join(rp.GRABS, "*.lua")
KNIGHT_FILES = rp.GENERIC_GRABS


def grab_label(pattern):
    """A short readable name of a trigger pattern: the attacker is X, \\w+ is "his", groups keep their first word."""
    s = pattern.strip().lstrip("^").rstrip("$")
    s = s.replace(r"(\w+)", "X", 1)
    s = re.sub(r"\(\?:([^()|]*)[^()]*\)\??", r"\1", s)
    s = s.replace(r"\w+", "his").replace(".+", "...").replace(r"\.", ".").replace("''", "'")
    s = re.sub(r"[\\()?|]", "", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s[:70]


def read_grabs():
    """[(regex, class or None, label, source)] for every attack pattern of the class triggers, in file order."""
    out = []
    for path in sorted(glob.glob(GRAB_FILES)):
        base = os.path.basename(path)
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
        m = rp.GRAB_CLASS.search(text)
        cls = m.group(1) if m else rp.GRAB_CLASS_BY_FILE.get(base[:4])
        if base.startswith(KNIGHT_FILES):
            cls = "Knight"
        for k, pattern in enumerate(rp.GRAB_PATTERN.findall(text), 1):
            raw = " ".join(part.strip() for part in pattern.split("\n")).strip("'")
            regex = re.compile(raw.replace("''", "'"))
            if not regex.groups:
                continue  # no attacker named (031's "As the scythe comes away ..."): not an attack of a person
            out.append((regex, cls, grab_label(raw), "%s#%d" % (base, k)))
    return out


GRABS = read_grabs()

# Third-person cures: opponent_model.UNIVERSAL_LINES (the patterns of our cure triggers, each cited there), name left open.
OTHER_CURES = [(ch, re.compile(tpl.replace("{T}", WHO))) for ch, tpl, _ in om.UNIVERSAL_LINES]

# Blocks: an attack a defence stopped. NEVER a cure (the blocked-hits rule). The kinds are those of ataxia_BLOCK_LINES
# (src_new/.../ataxia/017_Affliction_Management.lua, branch blocked-hits, 2026-12-17): rebounding, shield, reflection,
# parry, dodge, miss, curseward; and absorb (a shield or paragon took the damage, opponent_model.DEFENCE_LINES "held
# shield"). side: whose defence it was (V the logger's, A another person's). Rows of BLOCKS on the logger's side are
# opponent_model.DEFENCE_LINES; the A rows are the blocked-hits lines. Each shape was counted over kb/raw/logs on
# 2026-12-17.
BLOCKS = [
    ("V", "rebounding", r"^The attack rebounds back onto " + WHO + r"!"),
    ("V", "shield", r"^" + WHO + r"'s attack rebounds off your magical shield"),
    ("V", "parry", r"^You parry the attack with a deft manoeuvre"),
    ("V", "absorb", r"^Your (?:shield|paragon) completely absorbs the damage"),
    ("V", "miss", r"^" + WHO + r" misses you\b"),
    ("V", "dodge", r"^You dodge nimbly out of the way"),
    ("A", "rebounding", r"^The attack rebounds back onto you!"),
    ("A", "shield", r"^A dizzying beam of energy strikes you as your attack rebounds off of " + WHO + r"'s shield"),
    ("A", "shield", r"^You are prevented from doing that by the magical shield around " + WHO),
    ("A", "reflection", r"^A reflection of " + WHO + r" blinks out of existence"),
    ("A", "reflection", r"^(?:Your|The) attack harmlessly passes through one of " + WHO + r"'s reflections"),
    ("A", "parry", r"^" + WHO + r" parries the attack with a deft manoeuvre"),
    ("A", "dodge", r"^" + WHO + r" dodges nimbly out of the way"),
    ("A", "miss", r"^You stab your dirk quickly at " + WHO + r" but miss by a hair"),
    ("A", "miss", r"^You lash out at " + WHO + r" with .*, but miss"),
    ("A", "curseward", r"^You (?:try to curse|stare at) " + WHO + r".*, but \w+ is warded"),
]
BLOCKS = [(s, n, re.compile(p)) for s, n, p in BLOCKS]

# Another person's defences as the logger sees them.
OTHER_DEFENCES = [
    ("shield.up", re.compile(r"^A nearly invisible magical shield forms around " + WHO)),
    ("rebounding.up", kb.REBOUND_SEEN),
    ("rebounding.down", re.compile(r"^" + WHO + r"'s aura of weapons rebounding disappears")),
]
# The logger's own parry setting: a defence, not a block.
PARRY_SET = re.compile(r"^You will now attempt to parry attacks to your (.+?)\.")

# Kills. Our own death is version 1's "death" (kb_replay.DEATH). A Deathsight line can come from anywhere in the realm.
KILL_SELF = re.compile(r"^You have slain " + WHO)
DEATHSIGHT = re.compile(r"^" + WHO + r" has been slain by (?:the might of )?(.+?)\.?\s*$")

# The logger's own attacks, from its game lines: the rows of kb_timing.OWN_COSTS that are attacks.
OWN_ATTACKS = {"Truewrack", "Reap", "Pommelstrike", "Homunculus attack", "Colossal fist", "DSTAB", "BITE", "IMPULSE",
               "FLAY", "PINSHOT"}
OWN_LINES = [(name, regex) for name, _, _, _, regex in kb.OWN_COSTS if name in OWN_ATTACKS]

# MIND SAPIENCE: Mystor's client prints the OPPONENT's typed command (kb/raw/logs/README.md, "Mystor's six arena logs").
SAPIENCE = re.compile(r"^--> " + WHO + r": (.+)$")

# Our recorder's own rows (kb/raw/logs/README.md, "Our own fight logs").
GMCP_KINDS = {"+aff": ("gain", "gmcp"), "-aff": ("lose", "gmcp"), "+def": ("defence", "gmcp"),
              "-def": ("defence", "gmcp"), "+tar": ("tar.gain", "tracker"), "-tar": ("tar.lose", "tracker")}
STACK = re.compile(r" \(\d+\)$")  # the game sends our stacks as "burning (2)" (MEMORY: affliction-tracking)

# ---------------------------------------------------------------------------------------------
# LAYER 2, part 2: the categories of a row
# ---------------------------------------------------------------------------------------------

# Every category a row can get. The first block comes from the events on the row; the rest from FALLBACK.
CATEGORIES = (
    "block", "death", "kill", "attack-other", "attack-self", "hypnosis", "cure-other", "cure-self", "aff-gain", "aff-loss",
    "venom", "pet", "defence", "refused", "balance", "health", "tracker", "command-other", "intent", "prompt",
    "command", "note", "chat", "echo", "system", "movement", "blank", "UNKNOWN")
# When a row holds several events, the first category of this order names it. A block outranks an attack and a cure.
EVENT_ORDER = CATEGORIES[:CATEGORIES.index("prompt") + 1]


def event_category(ev):
    k, side = ev["kind"], ev["side"]
    if k == "prompt":
        return "prompt"
    if k in ("attack", "attack.part"):
        return "attack-self" if side == "V" else "attack-other"
    if k in ("cure", "classcure"):
        return "cure-self" if side == "V" else "cure-other"
    if k in ("spend", "recover"):
        return "balance"
    if k == "refused":
        return "balance" if ev["name"] == "refused.balance" else "refused"
    if k.startswith("tar."):
        return "tracker"
    return {"gain": "aff-gain", "lose": "aff-loss", "command": "command-other"}.get(k, k)


# INTENT (the maintainer, 2026-12-17: a system's echo "can be useful to understand what they were trying to do in that
# situation, was it right? Wrong? Is there a better way?"). A client's tagged echo is what its system decided or
# believed: our own LEVI echoes ((LEVI), (MNEM), [Limb], [TREE], [LOCK], [ClassDetect]...) and other players' ([Curing]:
# EAT MAGNESIUM, [Zax]: <commands>, [AFF]: <belief>). The tag is the system; the type comes from the words. The game's
# own "[System]: Running queued ..." is game text, not an intent (kb_timing.RUN_LINE). Counted over kb/raw/logs on
# 2026-12-17: [Curing] 3,730, [Zax] 2,921, [AFF] 2,900, (LEVI) 1,878, [LOCK] 1,303, [Prio] 472, (MNEM) 286.
INTENT_TAG = re.compile(r"^(?:\[(?P<b>[A-Za-z][\w ]{0,24})\]|\((?P<p>[A-Z]{2,8})\)):?\s*(?P<what>.*)$")
NOT_INTENT_TAGS = {"System"}
OUR_TAGS = {"LEVI", "MNEM", "Levi", "Limb", "TREE", "LOCK", "ClassDetect", "SK", "Warning", "BM Leg Prep", "BMQ Arm Prep",
            "RIFT", "SLC", "Health", "HP"}
CURE_VERBS = [("tree", r"^TOUCH TREE"), ("eat", r"^(?:EAT|RIFTEAT|OUTR)\b"), ("smoke", r"^SMOKE\b"),
              ("salve", r"^APPLY\b"), ("sip", r"^SIP\b"), ("focus", r"^FOCUS\b"), ("defence", r"^TOUCH\b|^PARRY\b"),
              ("classcure", r"^(?:FITNESS|SHRUG|ACCELERATE|PURGE|SALT|DAGAZ)")]
CURE_VERBS = [(c, re.compile(p, re.I)) for c, p in CURE_VERBS]
INTENT_TYPES = [("escape", r"\b(?:flee|fleeing|escape|retreat|run away|leave the room)\b"),
                ("route", r"\b(?:route|switch(?:ing|ed)? to|mode|lock(?:ed)?\b|softlock|hardlock|truelock)"),
                ("tree", r"\btree\b"), ("priority", r"\bprio(?:rity)?\b"), ("class", r"\bclass\b|curing against"),
                ("limb", r"\b(?:limb|leg|arm|torso|head)\b"),
                ("defence", r"[+-]?def\b|\bdefen[cs]e\b|\bparry")]
INTENT_TYPES = [(c, re.compile(p, re.I)) for c, p in INTENT_TYPES]
BELIEF_TAGS = {"AFF", "DEF", "OUTR", "PAR", "IMP", "nikita", "x"}


def intent_of(text):
    """(system, type, what) for a tagged client echo, else None."""
    m = INTENT_TAG.match(text)
    if not m:
        return None
    tag = m.group("b") or m.group("p")
    if tag in NOT_INTENT_TAGS:
        return None
    what = m.group("what").strip()
    if tag == "Curing":
        kind = next((c for c, rx in CURE_VERBS if rx.search(what)), "cure-other")
        return tag, "cure:" + kind, what
    if tag in BELIEF_TAGS:
        return tag, "belief", what
    for kind, rx in INTENT_TYPES:
        if rx.search(what):
            return tag, kind, what
    return tag, "other", what


# Rows with no event. Each rule is (category, pattern). They read the text with a client's line stamp cut off. The shapes
# were counted over kb/raw/logs on 2026-12-17 (the 400 most frequent row shapes); the echo shapes are the loggers' own
# systems as kb/raw/logs/README.md describes them. Game text is never "echo" or "command": a game line starts with a
# capital; a client's echo of a typed command, or a tracker token, with a small letter. "command" is our recorder's sent row.
FALLBACK = [(c, re.compile(p)) for c, p in (
    ("blank", r"^\s*$"),
    ("prompt", kb.UNSTAMPED_PROMPT.pattern),
    ("prompt", kb.MYSTOR_HEAD.pattern),
    ("prompt", r"^\(\d+\) \[\w*\]:"),
    ("chat", r'^\([^)]*\): .*\b(?:says?|tells?|whispers?|yells?)\b.*"'),
    ("chat", r'^\w+ (?:says|tells you|whispers|yells|exclaims|asks)\b.*"'),
    ("chat", r'^You (?:say|tell|whisper|yell|exclaim|ask)\b.*"'),
    ("health", r"^(?:\w+ )?(?:lost|dealt): \d+ \("),
    ("health", r"^You bleed \d+ health"),
    ("health", r"^You take \d+ "),
    ("health", r"you perceive that .* (?:dealt|have) [\d.]+% damage"),
    ("health", r"^ ?LIMB DAMAGE:"),
    ("health", r"^The elixir heals and soothes you|^You feel your health and mana replenished|^Your wounds"),
    ("cure-self", r"^You purge every drop of venom from your bloodstream"),
    ("movement", r"^(?:\w+ stands|You stand) up\.|^You (?:begin to )?follow "),
    ("balance", r"^You have recovered"),
    ("balance", r"^You may (?:eat|apply|drink|utilise|smoke|focus|touch|purge|accelerate|use)"),
    ("balance", r"lungs have recovered enough"),
    ("balance", r"^You must regain"),
    ("balance", r"^You have recovered equilibrium|^You can (?:again|once again)"),
    ("defence", PARRY_SET.pattern),
    ("defence", r"^You (?:feel|are) .*(?:aura of rebounding|shield)"),
    ("movement", r"\bhas (?:entered|left) the (?:area|group)\b"),
    ("movement", r"^\w+ (?:arrives|leaves|runs|walks|flies|swims) (?:from|to|in|off|away)\b"),
    ("movement", r"^You see (?:exits|a single exit)|^There is no exit"),
    ("system", r"^You are now maintaining a kata chain"),
    ("system", r"^(?:Your target is now|You are not the member|You have set the '|You may not set a priority|You will now "
               r"cure|You have reached your maximum|You are already wielding|You detect nothing|You hold no|You cannot see "
               r"that|I see no|I do not recognise|What do you wish|There are no venoms|Ahh, I am truly sorry|You are not "
               r"fallen|You have no|You are already)"),
    ("system", r"\bis (?:not currently an ally|already an enemy)\b|defence priorities|curing priority|^Your defence"),
    ("prompt", kb.FAMILIES["sentinel"][0].pattern),
    ("system", r"^\[System\]: "),
    ("echo", r"^\[[^\]]*\]"),
    ("echo", r"^(?:Shield|Sliced|Envenomed):\s|^You have been afflicted with [\w ]+\.$|^You have cured the [\w ]+ affliction\.$"),
    ("echo", r"^\((?:LEVI|MNEM|RA|[A-Z]{2,})\):"),
    ("echo", r"^\(+[^a-z]*\)*\s*$|^\(+ ?[A-Z]+"),
    ("echo", r"^(?:-->|Processed |You: |My (?:Left|Right|Head|Torso)|YOU HIT|Alias \"|HP: |MP: |Tree \(|=f|\+f|ACCELERAT)"),
    ("echo", r"^\w+: [\w ]+ -> |^\w+: \(|^-{2,}|^[|/\\ ]+$|^\s*\[ ?\]|^\w+:\s+\["),
    ("echo", r"^[a-z]"),   # a client's echo of a typed command, or a tracker token ("clum", "leth9", AST44)
)]

# A client's own stamp in front of a line: our wade death logs (every line), Zax's prompt row (kb/raw/logs, 2026-11-14).
LINE_STAMP = re.compile(r"^(\d\d):(\d\d):(\d\d)[.:](\d{3}) ")


def fallback_category(text):
    for cat, regex in FALLBACK:
        if regex.search(text):
            return cat
    return "UNKNOWN"


# ---------------------------------------------------------------------------------------------
# The logs: who logged them, and their grade
# ---------------------------------------------------------------------------------------------

OURS_NEEDLES = ("_leviticus_", "shikudo-group", "serpent-spar", "mnemosyne-nightmare", "bravado-blazing",
                "soldier-osterrych")
CLASS_WORDS = {"shikudo": "Monk", "tekura": "Monk", "monk": "Monk", "runewarden-snb": "Runewarden",
               "earthlord": "Earthlord", "airlord": "Airlord", "infernal-dwc": "Infernal"}
# The class names as the code writes them (setAttackerClass in determine_class/*.lua), and Knight for the shared knight lines.
CLASSES = {"Airlord", "Alchemist", "Apostate", "Bard", "Blademaster", "Depthswalker", "Dragon", "Druid", "Earthlord",
           "Firelord", "Infernal", "Jester", "Magi", "Monk", "Occultist", "Paladin", "Pariah", "Priest", "Psion",
           "Runewarden", "Sentinel", "Serpent", "Shaman", "Sylvan", "Unnamable", "Waterlord", "Knight"}
NAME_CLASS = {"Earth Lord": "Earthlord", "Air Lord": "Airlord"}
RESULT_WORD = re.compile(r"_(win|loss|noresult|nofight)_")
STOP_NOTE = re.compile(r"^# stopped: (.*?) \|")
ATTACKED_BY = re.compile(r"\| attacked by (\w+)")


def class_word(word):
    word = (word or "").lower()
    if word in CLASS_WORDS:
        return CLASS_WORDS[word]
    cls = word.split("-")[0].capitalize()
    return cls if cls in CLASSES else None


def name_parts(stem):
    """(logger name, logger class, opponent class) from a file name <date>_<logger>_<class>-vs-<class>_..."""
    logger = mine = theirs = None
    parts = stem.split("_")
    for k, part in enumerate(parts):
        if "-vs-" in part:
            a, b = part.split("-vs-", 1)
            mine, theirs = class_word(a), class_word(b)
            if k == 2:
                logger = parts[1]
            break
    if logger in (None, "unknown"):
        logger = None
    return (logger.capitalize() if logger else None), mine, theirs


def grade_of(log):
    if log.family == "ours" or any(n in log.name for n in OURS_NEEDLES):
        return "OURS"
    return "ANOTHER PLAYER"


def prepare(log):
    """A log with no stamped prompt (kb_timing family None) whose rows carry their own stamp: cut the stamp off the text
    (in memory; the file is not touched), keep it as the row's own time and give every row the next stamp, the same rule
    as kb_timing's. Returns True when the log is now timed this way."""
    if log.family is not None:
        return False
    stamped = 0
    for r in log:
        m = LINE_STAMP.match(r.text or "")
        if m:
            stamped += 1
            r.text = r.text[m.end():]
            r.own = kb.hms_ms(m)
    if not stamped:
        return False
    offset, last = 0.0, None
    for r in log:
        if r.own is not None:
            if last is not None and r.own + offset < last - 43200:
                offset += 86400.0
            r.own += offset
            last = r.own
    nxt = None
    for r in reversed(log):
        if r.own is not None:
            nxt = r.own
        r.time = nxt
    log.family, log.resolution = "linestamp", 0.001
    return True


# ---------------------------------------------------------------------------------------------
# The stream
# ---------------------------------------------------------------------------------------------


def base_stream(log):
    """kb_events.stream, the version-1 events, for any log. That stream needs a stamp: a log with none gets a dummy one for
    the call and null afterwards, so its events keep their row order and claim no time."""
    timed = log.family is not None
    if not timed:
        for r in log:
            r.time = 0.0
    events = E.stream(log)
    if not timed:
        for r in log:
            r.time = None
        for ev in events:
            ev["t"] = None
            ev.pop("late", None)
    for ev in events:
        ev["v"] = STREAM_VERSION
        ev["actor"] = ev.pop("who", None)
    return events


def stream(log, logger=None, opponent=None):
    """Every event of one log, in row order: version 1's, then what version 2 adds on the same row."""
    base = base_stream(log)
    by_row = collections.defaultdict(list)
    for ev in base:
        by_row[ev["row"]].append(ev)
    timed = log.family is not None
    out = []
    last_stamp = None

    def make(row, side, kind, name, args=None, actor=None, view="lines", own=False):
        if not timed:
            t = None
        elif own and row.own is not None:
            t = row.own
        else:
            t = row.time if row.time is not None else last_stamp
        ev = {"v": STREAM_VERSION, "src": log.id, "t": t, "side": side, "actor": actor, "kind": kind, "name": name,
              "args": list(args or []), "view": view, "row": row.n + 1}
        if timed and not own and row.time is None:
            ev["late"] = True
        return ev

    for row in log:
        if row.kind == "prompt" or (row.own is not None and row.kind == "line"):
            last_stamp = row.own
        here = by_row.pop(row.n + 1, [])
        for ev in here:
            if ev["side"] == "V" and ev["actor"] is None:
                ev["actor"] = logger
        out += here
        text = row.text or ""
        if row.kind in GMCP_KINDS:
            kind, view = GMCP_KINDS[row.kind]
            if kind == "defence":
                out.append(make(row, "V", kind, text + (".up" if row.kind == "+def" else ".down"), actor=logger,
                                view=view, own=True))
            elif kind.startswith("tar."):
                out.append(make(row, "A", kind, "tar", text.split(), actor=opponent, view=view, own=True))
            else:
                out.append(make(row, "V", kind, STACK.sub("", text), actor=logger, view=view, own=True))
            continue
        if row.kind == "sent":
            cmd = text
            q = kb.QUEUE_LINE.match(cmd)
            if q:
                cmd = q.group(3)
            if kb.ALIAS_NAME.match(cmd.strip()):
                out.append(make(row, "V", "attack", "round:" + cmd.strip().lower(), actor=logger, view="sent", own=True))
                continue
            m = kb.SPENDER.match(cmd)
            if m:
                out.append(make(row, "V", "attack", m.group(0).lower(), [cmd], actor=logger, view="sent", own=True))
            continue
        if row.kind != "line" or not text:
            continue
        a_attack = any(ev["side"] == "A" and ev["kind"].startswith("attack") or ev["kind"] == "death" for ev in here)
        if not a_attack:
            for regex, cls, label, src in GRABS:
                m = regex.search(text)
                if m and m.group(1) and m.group(1) not in rp.NOT_A_NAME:
                    out.append(make(row, "A", "attack", label, [cls or "", src], actor=m.group(1)))
                    break
        for side, name, regex in BLOCKS:
            m = regex.match(text)
            if m:
                who = m.group("who") if "who" in regex.groupindex else None
                if side == "V":
                    out.append(make(row, side, "block", name, [who] if who else [], actor=logger))
                else:
                    out.append(make(row, side, "block", name, actor=who or opponent))
                break
        for ch, regex in OTHER_CURES:
            m = regex.match(text)
            if m:
                out.append(make(row, "A", "cure", ch, [m.group(2)] if m.lastindex and m.lastindex >= 2 else [],
                                actor=m.group("who")))
                break
        for name, regex in OTHER_DEFENCES:
            m = regex.match(text)
            if m:
                out.append(make(row, "A", "defence", name, actor=m.group(1)))
                break
        for name, regex in OWN_LINES:
            if regex.match(text):
                out.append(make(row, "V", "attack", name, actor=logger))
                break
        it = intent_of(text)
        if it:
            out.append(make(row, "V", "intent", it[1], [it[0], it[2]], actor=logger, view="echo"))
        m = SAPIENCE.match(text)
        if m:
            out.append(make(row, "A", "command", m.group(2).strip().lower(), actor=m.group("who"), view="lines"))
        m = KILL_SELF.match(text)
        if m:
            out.append(make(row, "V", "kill", "slain", [m.group("who")], actor=logger))
        m = DEATHSIGHT.match(text)
        if m:
            out.append(make(row, "W", "kill", "deathsight", [m.group("who")], actor=m.group(2)))
    for rest in by_row.values():
        out += rest
    return out


def annotate(log, events, fight):
    """Layer 2: one row per row of the log. Its category is the first of EVENT_ORDER among its events, else the first
    FALLBACK rule that matches, else UNKNOWN. A sent or recorder row is a command, a note row a note."""
    by_row = collections.defaultdict(list)
    for ev in events:
        by_row[ev["row"]].append(ev)
    single = fight["opponents"][0]["name"] if len(fight["opponents"]) == 1 else None
    amap = attack_map(fight)
    out = []
    for row in log:
        evs = by_row.get(row.n + 1, [])
        cats = [event_category(ev) for ev in evs]
        t = row.own if row.own is not None else row.time
        ann = {"row": row.n + 1, "t": round(t, 3) if t is not None else None, "cat": None, "side": None,
               "actor": None, "target": None, "aff": None, "ability": None, "view": None}
        if cats:
            cat = min(cats, key=EVENT_ORDER.index)
            ev = evs[cats.index(cat)]
            ann.update(cat=cat, side=ev["side"], actor=ev.get("actor"), view=ev["view"])
            if cat in ("aff-gain", "aff-loss"):
                ann["aff"] = ev["name"]
            elif cat == "tracker":
                ann["aff"] = " ".join(ev["args"])
                ann["target"] = ev.get("actor")
            else:
                ann["ability"] = ev["name"]
            if cat == "attack-other":
                ann["target"] = fight["logger"]
            elif cat == "attack-self":
                ann["target"] = single
            elif cat == "block":
                ann["target"] = (ev["args"][0] if ev["args"] else None) if ev["side"] == "V" else ev.get("actor")
            elif cat in ("kill",):
                ann["target"] = ev["args"][0] if ev["args"] else None
            elif cat == "intent":
                ann["intent"] = list(ev["args"])
        elif row.kind == "note":
            ann["cat"] = "note"
        elif row.kind == "sent":
            ann.update(cat="command", side="V", view="sent")
        elif row.kind in GMCP_KINDS:
            ann.update(cat="defence" if "def" in row.kind else "tracker", view="gmcp")
        elif row.kind not in ("line", "prompt"):
            ann["cat"] = "echo"      # another row of our recorder (L, S, R, !tar): our client's, never a line of the game to learn
        else:
            ann["cat"] = fallback_category(row.text or "")
            if ann["cat"] == "prompt" and row.kind == "line" and log.family not in (None, "linestamp"):
                ann["cat"] = "echo"  # a prompt-shaped row in a stamped log is not the stamped prompt: a logger's copy
        hit = amap.get(ann["row"])
        if hit:
            ann["map"] = [hit[1], hit[2]]
            if ann["actor"] is None:
                ann["actor"] = hit[0]
        out.append(ann)
    return out


def attack_map(fight):
    """{row: (actor, grade, first candidate)} from the attack map of this log, {} when it has none."""
    base = os.path.basename(fight["file"])
    name = ("ours_" if fight["family"] == "ours" else "") + os.path.splitext(base)[0] + ".json"
    path = os.path.join(ATTACK_MAP, name)
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as fh:
        lines = json.load(fh).get("lines", [])
    return {r[0]: (r[1], r[2], r[3][0] if r[3] else None) for r in lines}


def validate(log, annotations):
    """The standard's invariants, checked on every row. Returns [(row, fault)]; empty is a pass.
    1. A block line (BLOCKS) is a block: never a cure, never an affliction lost (the blocked-hits rule).
    2. Every category is one of CATEGORIES.
    3. Every row of the log has exactly one annotation, in row order."""
    faults = []
    rows = {r.n + 1: r for r in log}
    if [a["row"] for a in annotations] != [r.n + 1 for r in log]:
        faults.append((0, "the annotations do not cover each row once, in order"))
    for a in annotations:
        if a["cat"] not in CATEGORIES:
            faults.append((a["row"], "unknown category %r" % a["cat"]))
        row = rows.get(a["row"])
        text = (row.text or "") if row is not None and row.kind == "line" else ""
        if text and any(regex.match(text) for _, _, regex in BLOCKS) and a["cat"] != "block":
            faults.append((a["row"], "a block line is labelled %s: a block is never a cure (%s)" % (a["cat"], text[:60])))
    return faults


# ---------------------------------------------------------------------------------------------
# The fights table
# ---------------------------------------------------------------------------------------------


def fight_row(log, events, min_attacks):
    stem = os.path.splitext(log.name)[0]
    fname_logger, fname_mine, fname_theirs = name_parts(stem)
    grade = grade_of(log)
    header_opp = attacked_by = stop = None
    for row in log:
        if row.kind == "note":
            m = kb.OUR_HEADER.search(row.text)
            if m:
                header_opp = m.group(3)
                a = ATTACKED_BY.search(row.text)
                attacked_by = a.group(1) if a else None
            s = STOP_NOTE.match(row.text)
            if s:
                stop = s.group(1)
    if log.family == "ours":
        logger, logger_class = "us", log.our_class
    else:
        named = log.logger if log.logger and log.logger.split()[0] in ("Claes", "Nikita", "Elmer", "Mystor") else None
        logger = fname_logger or named
        lc = rp.logger_class(log)
        logger_class = NAME_CLASS.get(lc, lc) or fname_mine
        if grade == "OURS" and logger is None:
            logger = "us"
    attackers = collections.Counter(ev["actor"] for ev in events if ev["side"] == "A" and ev["kind"] == "attack"
                                    and ev["actor"])
    votes = collections.defaultdict(collections.Counter)
    for row in log:
        if row.kind == "line" and row.text:
            hit = rp.line_class(row.text)
            if hit and hit[1]:
                votes[hit[0]][NAME_CLASS.get(hit[1], hit[1])] += 1
    names = {n for n, c in attackers.items() if c >= min_attacks}
    if header_opp:
        names.add(header_opp)
    slain = [ev["args"][0] for ev in events if ev["kind"] == "kill" and ev["name"] == "slain"]
    names |= set(slain)
    names.discard(logger)
    opponents = []
    for n in sorted(names):
        cls = how = None
        if votes.get(n):
            cls, how = sorted(votes[n].items(), key=lambda kv: (-kv[1], kv[0]))[0][0], "lines"
        elif n == header_opp and attacked_by:
            cls, how = NAME_CLASS.get(attacked_by, attacked_by), "header"
        elif fname_theirs and len(names) == 1:
            cls, how = fname_theirs, "file name"
        opponents.append({"name": n, "class": cls, "class_how": how, "attacks": attackers.get(n, 0)})
    deaths = [ev for ev in events if ev["kind"] == "death"]
    m = RESULT_WORD.search(stem)
    if log.family == "ours":
        result = "win" if stop and stop.startswith("we killed") else ("loss" if stop == "we died" else "noresult")
    elif m:
        result = m.group(1)
    elif deaths:
        result = "loss"
    elif slain:
        result = "win"
    else:
        result = "unknown"
    times = [ev["t"] for ev in events if ev["t"] is not None]
    return {
        "id": log.id, "file": os.path.relpath(os.path.join(kb.OURS if log.family == "ours" else kb.LOGS, log.name),
                                              ROOT).replace("\\", "/"),
        "date": log.date, "family": log.family, "timed": log.family is not None, "resolution": log.resolution,
        "rows": len(log), "events": sum(1 for ev in events if ev["kind"] != "prompt"),
        "seconds": round(max(times) - min(times), 1) if times else None,
        "logger": logger, "logger_class": logger_class, "grade": grade, "result": result,
        "opponents": opponents, "group": sum(1 for o in opponents if o["attacks"] >= min_attacks) > 1,
        "deaths": len(deaths), "same_fight_as": kb.SAME_FIGHT.get(log.name),
    }


# ---------------------------------------------------------------------------------------------
# LAYER 3: the lens, and the tables derived through it
# ---------------------------------------------------------------------------------------------


def read_lens(path=LENS):
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    lens = json.loads(text)
    lens["_hash"] = hashlib.sha256(text.replace("\r", "").encode("utf-8")).hexdigest()[:16]
    return lens


def lensed(fight, events, lens):
    """The events the lens passes: a useful category and view, a useful grade, and not a second copy of a fight."""
    use = lens["useful"]
    if fight["grade"] not in use["grades"] or (use.get("skip_copies") and fight["same_fight_as"]):
        return []
    cats, views = set(use["categories"]), set(use["views"])
    return [ev for ev in events if ev["kind"] == "prompt" or (event_category(ev) in cats and ev["view"] in views)]


def timed_ok(fight, lens):
    return fight["timed"] and fight["resolution"] is not None and fight["resolution"] <= lens["timing"]["max_resolution"]


def cadence(fights, streams, lens):
    """The gap from each attack to the same person's next attack, by kb_timing's rules (build_opponents): a second line of
    the same name inside `bundled` is the same attack, and a gap of `disengaged` or more is roaming. Keyed by the
    attacker's class, who attacked (the logger: self, else an opponent), the view, and whose log."""
    bundled, disengaged = lens["timing"]["bundled"], lens["timing"]["disengaged"]
    gaps = collections.defaultdict(list)
    logs = collections.defaultdict(collections.Counter)
    for f in fights:
        if not timed_ok(f, lens):
            continue
        cls_of = {o["name"]: o["class"] for o in f["opponents"]}
        per = collections.defaultdict(list)
        for ev in streams[f["id"]]:
            if ev["kind"] != "attack" or ev["t"] is None or ev.get("late"):
                continue
            if ev["side"] == "V":
                per[(f["logger_class"], "self", ev["view"], "self")].append((ev["t"], ev["name"]))
            elif ev["side"] == "A" and ev["actor"] in cls_of:
                per[(cls_of[ev["actor"]], "opponent", ev["view"], ev["actor"])].append((ev["t"], ev["name"]))
        for key, attacks in per.items():
            if not key[0]:
                continue
            for k, (t, name) in enumerate(attacks):
                if k and attacks[k - 1][1] == name and t - attacks[k - 1][0] < bundled:
                    continue
                gap = next((t2 - t for t2, _ in attacks[k + 1:] if t2 - t >= bundled), None)
                if gap is None or gap >= disengaged:
                    continue
                gaps[key[:3] + (f["grade"],)].append(gap)
                logs[key[:3] + (f["grade"],)][f["id"]] += 1
    rows = []
    for (cls, who, view, grade), values in sorted(gaps.items()):
        rows.append({"class": cls, "who": who, "view": view, "grade": grade, "stats": kb.stats(values),
                     "logs": dict(sorted(logs[(cls, who, view, grade)].items()))})
    return rows


def gives(fights, streams, lens):
    """What each attack on the logger gives: the afflictions the logger shows gained (game text; GMCP on our recorder)
    after the attack line and before the next prompt (one packet). `share` is gains of that affliction per attack: one
    attack can give two, and a hidden affliction shows no line."""
    table = collections.defaultdict(lambda: {"n": 0, "affs": collections.Counter(), "grades": collections.Counter()})
    for f in fights:
        cls_of = {o["name"]: o["class"] for o in f["opponents"]}
        current = None
        view = "gmcp" if f["family"] == "ours" else "lines"
        for ev in streams[f["id"]]:
            if ev["kind"] == "prompt":
                current = None
            elif ev["kind"] == "attack" and ev["side"] == "A" and ev["view"] == "lines" and cls_of.get(ev["actor"]):
                current = table[(cls_of[ev["actor"]], ev["name"])]
                current["n"] += 1
                current["grades"][f["grade"]] += 1
            elif ev["kind"] == "gain" and ev["side"] == "V" and ev["view"] == view and current is not None:
                for aff in ev["name"].split("|"):
                    current["affs"][aff] += 1
    rows = []
    for (cls, attack), d in sorted(table.items()):
        if d["n"] < lens["gives"]["min_attacks"]:
            continue
        top = sorted(d["affs"].items(), key=lambda kv: (-kv[1], kv[0]))[:lens["gives"]["top"]]
        rows.append({"class": cls, "attack": attack, "n": d["n"], "grades": dict(sorted(d["grades"].items())),
                     "gives": [{"aff": a, "count": c, "share": round(c / d["n"], 3)} for a, c in top]})
    return rows


def learner_events(fight, events, cmap):
    """The logger's own afflictions and cures as opponent_model.Learner events. Our recorder gives the afflictions by GMCP
    (exact); a client log by the game's gain lines (a hidden affliction shows none). Universal channels only."""
    view = "gmcp" if fight["family"] == "ours" else "lines"
    out = []
    for ev in events:
        if ev["side"] != "V" or ev["t"] is None:
            continue
        if ev["kind"] == "gain" and ev["view"] == view and "|" not in ev["name"]:
            out.append({"type": "give", "aff": ev["name"], "t": ev["t"], "row": ev["row"]})
        elif ev["kind"] == "cure" and ev["view"] == "lines":
            ch, item = ev["name"], None
            if ch == "eat":
                if not ev["args"] or ev["args"][0] != "eat":
                    continue
                text = ev["args"][1] if len(ev["args"]) > 1 else ""
                key = cmap.eat_item(text)
                ch, item = ("eat", key) if key else ("eat-other", text)
            elif ch == "salve":
                ch, item = "apply", (ev["args"][0] if ev["args"] else None)
            elif ch not in ("smoke", "tree", "focus"):
                continue
            out.append({"type": "cure", "channel": ch, "item": item, "t": ev["t"], "row": ev["row"]})
    return sorted(out, key=lambda e: (e["row"], 0 if e["type"] == "give" else 1))


def orders_of(learners, cmap):
    """The cure order a set of Learner runs votes for: learn_opponent's own pooling, then om.learned_order."""
    votes = {"strong": {}, "weak": {}}
    lives = set()
    for L in learners:
        for k in votes:
            for ch, d in L.votes[k].items():
                for p, v in d.items():
                    votes[k].setdefault(ch, {}).setdefault(p, {"n": 0})["n"] += v["n"]
        lives |= {lf["aff"] for lf in L.lives}
    seen = sorted(lives | {a for d in votes["strong"].values() for p in d for a in p})
    pools = {"eat": cmap.eat_all, "smoke": cmap.smoke, "focus": cmap.focus, "apply": cmap.curable("apply", "body")}
    orders = {}
    for ch, pool in sorted(pools.items()):
        affs = [a for a in seen if a in pool]
        if affs:
            orders[ch] = om.learned_order(votes, cmap.prio, ch, affs)
    return {"strong_votes": sum(v["n"] for d in votes["strong"].values() for v in d.values()),
            "weak_votes": sum(v["n"] for d in votes["weak"].values() for v in d.values()),
            "votes": {ch: {"%s>%s" % p: v["n"] for p, v in sorted(d.items())} for ch, d in sorted(votes["strong"].items())},
            "orders": orders}


def cure_orders(fights, streams, lens):
    """Per curer: the order he cures in and his landing-to-eat time (the `react` of opponent_model).

    OPPONENT (our recorder): opponent_model.learn_opponent over every recording of that name, as its main() runs it
    (measure_clocks first); its extract_events + Learner once more per log give the raw react values.
    LOGGER (any timed log): the Learner over the logger's own gains and cures from the lensed stream.
    react counts only logs stamped to `timing.max_resolution` (1 s stamps cannot time a 0.2 s reaction)."""
    layers = om.Layers()
    cm = layers.cmap
    rows, react = [], {k: [] for k in lens["react"]["parts"]}
    min_s = lens["react"]["min_s"]
    by_name = collections.defaultdict(list)
    fine = {}
    for f in fights:
        if f["family"] != "ours" or f["grade"] not in lens["useful"]["grades"]:
            continue
        with open(os.path.join(ROOT, f["file"]), encoding="utf-8", errors="replace") as fh:
            meta, rows_ = om.parse_log(fh)
        if meta["opponent"] and rows_:
            by_name[meta["opponent"]].append((meta, rows_))
            fine[id(rows_)] = timed_ok(f, lens)
    om.measure_clocks(layers, by_name)
    for name in sorted(by_name):
        logs = by_name[name]
        model = om.learn_opponent(logs, layers)
        values = []
        for meta, rows_ in logs:
            crow = layers.rows_for(model["class"])
            ex = om.extract_events(meta, rows_, cm, crow, model["class"], layers.delivery_for(meta.get("our_class")))
            if fine[id(rows_)]:
                values += [v for v in om.Learner(cm, layers.universal, crow).run(ex["events"]).react["eat"]
                           if v >= min_s]
        if "opponent OURS" in react:
            react["opponent OURS"] += values
        rows.append({"curer": name, "role": "opponent", "grade": "OURS", "class": model["class"],
                     "class_how": model["class_how"], "logs": len(logs), "cure_events": model["cure_events"],
                     "strong_votes": model["strong_votes"], "weak_votes": model["weak_votes"],
                     "orders": {ch: o for ch, o in sorted(model["orders"].items())},
                     "react": kb.stats(values) if values else None})
    per_logger = collections.defaultdict(list)
    for f in fights:
        if not f["timed"] or f["id"] not in streams:
            continue
        L = om.Learner(cm, layers.universal, []).run(learner_events(f, streams[f["id"]], cm))
        if L.gives:
            key = (f["logger"] or "unnamed " + (f["logger_class"] or "?"), f["grade"], f["logger_class"] or "")
            per_logger[key].append((f["id"], L, timed_ok(f, lens)))
    for (name, grade, cls), items in sorted(per_logger.items()):
        summary = orders_of([L for _, L, _ in items], cm)
        values = [v for _, L, ok in items if ok for v in L.react["eat"] if v >= min_s]
        part = "logger " + grade
        if part in react:
            react[part] += values
        rows.append(dict({"curer": name, "role": "logger", "grade": grade, "class": cls or None, "class_how": "logger",
                          "logs": len(items), "fights": sorted(i for i, _, _ in items),
                          "react": kb.stats(values) if values else None}, **summary))
    # The bridge stands in for an UNKNOWN OPPONENT, so the pool is the lens's `pool` parts: by default only opponents in
    # our recordings. The loggers' own curing (mostly scripted, about 0.15 s) is reported beside it, not pooled
    # (tier-2 review of 2026-12-17, MEDIUM 2).
    pool = [k for k in lens["react"]["pool"] if k in react]
    pooled = [v for k in pool for v in react[k]]
    return rows, {"parts": {k: kb.stats(v) for k, v in sorted(react.items())}, "pool": pool, "pooled": kb.stats(pooled),
                  "min_n": lens["react"]["min_n"], "min_s": min_s,
                  "rule": "opponent_model.Learner: an affliction landed (or was gained) while the eat channel had been "
                          "idle more than 2.5 s, to the eat that cured it; only logs stamped to %.2f s or better; values "
                          "under %.2f s dropped (an eat in the same packet as the landing, not a reaction); pooled: %s"
                          % (lens["timing"]["max_resolution"], min_s, ", ".join(pool))}


def kills(fights, streams, lens):
    """Each death of the logger and each kill by the logger: the killer, the time from his first attack, his last attacks
    before it, and what the logger gained in the last `back_s` seconds (game text or GMCP)."""
    back, n_last = lens["kills"]["back_s"], lens["kills"]["last_attacks"]
    rows = []
    for f in fights:
        evs = streams[f["id"]]
        for i, ev in enumerate(evs):
            if ev["kind"] == "death":
                killer = next((b["actor"] for b in reversed(evs[:i]) if b["kind"] == "attack" and b["side"] == "A"), None)
                victim = f["logger"]
            elif ev["kind"] == "kill" and ev["name"] == "slain":
                killer, victim = f["logger"], ev["args"][0]
            else:
                continue
            t = ev["t"]
            side = "A" if victim == f["logger"] else "V"
            attacks = [e for e in evs[:i] if e["kind"] == "attack" and e["side"] == side
                       and (side == "V" or e["actor"] == killer)]
            first = next((e["t"] for e in attacks if e["t"] is not None), None)
            last = [{"name": e["name"], "before": round(t - e["t"], 2) if t is not None and e["t"] is not None else None,
                     "row": e["row"]} for e in attacks[-n_last:]]
            gained = []
            if victim == f["logger"] and t is not None:
                view = "gmcp" if f["family"] == "ours" else "lines"
                gained = sorted({e["name"] for e in evs[:i] if e["kind"] == "gain" and e["side"] == "V"
                                 and e["view"] == view and e["t"] is not None and t - e["t"] <= back})
            rows.append({"fight": f["id"], "grade": f["grade"], "victim": victim, "killer": killer,
                         "killer_class": f["logger_class"] if killer == f["logger"] else
                         next((o["class"] for o in f["opponents"] if o["name"] == killer), None),
                         "row": ev["row"],
                         "from_first_attack": round(t - first, 1) if t is not None and first is not None else None,
                         "last_attacks": last, "gained_last_s": gained})
    return rows


# --- INTENT joined to OUTCOME -----------------------------------------------------------------

# A cure on these channels that shows no affliction lost in its packet cured nothing we can see. A sip heals health, a
# smoke can be a defence, a salve can be restoration (cured seconds later): those are not graded on it.
WASTE_CHANNELS = {"eat", "focus", "tree"}
CURE_CHANNEL = {"eat": "eat", "smoke": "smoke", "salve": "salve", "sip": "sip", "focus": "focus", "tree": "tree"}


def intents(fights, streams, lens):
    """Each decision a system stated (an intent row) or our recorder sent (a sent attack), joined to what the game lines
    show in the next `window_s` seconds: done (the action's own line came), refused (a refusal line), blocked (a block of
    our attack), died, or not done. A cure that came but whose packet shows no affliction lost is `nothing_cured` (it may
    have cured a hidden one). The lens's `types` choose which intents are graded; the rest are counted, never dropped.
    Grades here: right = done and it did something (cured; or an attack with no block); wrong = refused, or nothing cured;
    better-option needs the model of the moment (stage 2)."""
    cfg = lens["intent"]
    window, types = cfg["window_s"], set(cfg["types"])
    table = collections.defaultdict(lambda: collections.Counter())
    delays = collections.defaultdict(list)
    samples = {}
    for f in fights:
        evs = streams[f["id"]]
        owner = "ours" if f["grade"] == "OURS" else "theirs"
        for i, ev in enumerate(evs):
            if ev["t"] is None:
                continue
            if ev["kind"] == "intent":
                system, what = ev["args"][0], ev["args"][1]
                dtype = ev["name"]
            elif ev["kind"] == "attack" and ev["side"] == "V" and ev["view"] == "sent":
                system, what, dtype = "sent", (ev["args"] or [ev["name"]])[0], "action"
            else:
                continue
            key = (owner, system, dtype)
            table[key]["n"] += 1
            if dtype not in types:
                table[key]["not graded"] += 1
                continue
            channel = CURE_CHANNEL.get(dtype.split(":", 1)[-1]) if dtype.startswith("cure:") else None
            outcome, delay, cured = "not done", None, []
            for later in evs[i + 1:]:
                if later["t"] is None or later["t"] - ev["t"] > window:
                    break
                k, side = later["kind"], later["side"]
                if k == "death" and side == "V":
                    outcome = "died"
                    break
                if k == "refused" and side == "V" and not (dtype == "action" and later["name"] == "refused.balance"):
                    # A queued command waits for balance; a balance refusal near it belongs to another send.
                    outcome, delay = "refused", later["t"] - ev["t"]
                    break
                if channel and k in ("cure", "classcure") and side == "V" and later["name"] == channel:
                    outcome, delay = "done", later["t"] - ev["t"]
                    for after in evs[evs.index(later) + 1:]:
                        if after["kind"] == "prompt":
                            break
                        if after["kind"] == "lose" and after["side"] == "V":
                            cured.append(after["name"])
                    break
                if not channel and dtype == "action":
                    if k == "block" and side == "A":
                        outcome, delay = "blocked", later["t"] - ev["t"]
                        break
                    if k == "attack" and side == "V" and later["view"] == "lines":
                        outcome, delay = "done", later["t"] - ev["t"]
                        break
            if outcome == "done" and channel in WASTE_CHANNELS and not cured:
                outcome = "nothing cured"
            table[key][outcome] += 1
            grade = "right" if outcome == "done" else ("wrong" if outcome in ("refused", "nothing cured") else "open")
            table[key][grade] += 1
            if delay is not None:
                delays[key].append(delay)
            samples.setdefault(key, "%s:%d" % (f["file"], ev["row"]))
    rows = []
    for key in sorted(table):
        c = table[key]
        rows.append({"owner": key[0], "system": key[1], "type": key[2], "n": c["n"],
                     "outcomes": {k: v for k, v in sorted(c.items()) if k not in ("n", "right", "wrong", "open")},
                     "right": c["right"], "wrong": c["wrong"], "open": c["open"],
                     "delay": kb.stats(delays[key]) if delays[key] else None, "sample": samples.get(key)})
    return rows


# --- AFFLICTION TIMING IMPACT ---------------------------------------------------------------
# The method of kb/mechanics/foundations.md, "Tempo: what a delay buys" (Claes: from a balance recovery to the next attack,
# paralysed or not) and "Clumsiness", generalised: every clock below, every affliction on the board at its start.

# A recovery (version 1's "recover" name) and the action it frees: the logger's next one of that kind.
IMPACT_CLOCKS = {"bal": "attack", "eq": "attack", "eat": "eat", "smoke": "smoke", "salve": "salve", "sip": "sip",
                 "focus": "focus", "tree": "tree"}


def gap_stats(values):
    """n, p10, median, mean, p90 (kb_timing.stats, with the mean the foundations.md tempo table gives)."""
    if not values:
        return {"n": 0}
    st = kb.stats(values)
    return {"n": st["n"], "p10": st["p10"], "median": st["median"], "mean": round(sum(values) / len(values), 3),
            "p90": st["p90"]}


def impact(fights, streams, lens):
    """Per affliction, side and grade: the gap from a recovery to the next action it frees, with the affliction on the
    board at the recovery and without. side `self` is the logger (its board: the client's prompt tokens through
    kb_replay.read_terms, our recorder's GMCP); side `opponent` is an opponent in our recordings (his attack gaps, with
    our tracker's belief of him: a belief, not a fact). Plus the refusal and miss lines per grade. A row with n < thin_n
    (with the affliction) is thin."""
    cfg = lens["impact"]
    thin_n, disengaged = cfg["thin_n"], lens["timing"]["disengaged"]
    samples = collections.defaultdict(list)   # (grade, side, clock) -> [(gap, afflictions held at its start)]
    refusals = collections.defaultdict(collections.Counter)
    for f in fights:
        if not timed_ok(f, lens):
            continue
        evs = streams[f["id"]]
        board, starts = frozenset(), []
        for ev in evs:
            k, side = ev["kind"], ev["side"]
            if k == "prompt":
                terms, _, _ = rp.read_terms(f["family"], ev["args"])
                board = frozenset(terms or ())
                continue
            if k == "refused" and side == "V":
                refusals[f["grade"]][ev["name"]] += 1
            if k == "block" and ev["name"] == "miss":
                refusals[f["grade"]]["miss (%s)" % ("the logger's" if side == "A" else "on the logger")] += 1
            if ev["t"] is None or side != "V":
                continue
            starts = [x for x in starts if ev["t"] - x[0] < disengaged]
            if k == "recover" and ev["name"] in IMPACT_CLOCKS:
                starts.append((ev["t"], ev["name"], board))
                continue
            action = "attack" if k == "attack" else (ev["name"] if k in ("cure", "classcure") else None)
            if action is None:
                continue
            keep = []
            for t0, clock, held in starts:
                if IMPACT_CLOCKS[clock] == action:
                    samples[(f["grade"], "self", clock)].append((ev["t"] - t0, held))
                else:
                    keep.append((t0, clock, held))
            starts = keep
        if f["family"] == "ours":
            held, last = set(), {}
            for ev in evs:
                if ev["kind"] == "tar.gain":
                    held |= set(ev["args"])
                elif ev["kind"] == "tar.lose":
                    held -= set(ev["args"])
                elif ev["kind"] == "attack" and ev["side"] == "A" and ev["t"] is not None and ev["actor"]:
                    prev = last.get(ev["actor"])
                    if prev and kb.BUNDLED <= ev["t"] - prev[0] < disengaged:
                        samples[(f["grade"], "opponent", "attack")].append((ev["t"] - prev[0], prev[1]))
                    if not prev or ev["t"] - prev[0] >= kb.BUNDLED:
                        last[ev["actor"]] = (ev["t"], frozenset(held))
    rows = []
    for key in sorted(samples):
        allv = samples[key]
        for aff in sorted(set().union(*[h for _, h in allv])):
            w = [g for g, held in allv if aff in held]
            wo = [g for g, held in allv if aff not in held]
            if not w:
                continue
            sw, so = gap_stats(w), gap_stats(wo)
            rows.append({"grade": key[0], "side": key[1], "clock": key[2], "aff": aff, "with": sw, "without": so,
                         "delta_median": round(sw["median"] - so["median"], 3) if so["n"] else None,
                         "thin": sw["n"] < thin_n})
    return {"rows": rows, "refusals": {g: dict(sorted(c.items())) for g, c in sorted(refusals.items())},
            "method": "kb/mechanics/foundations.md, 'Tempo: what a delay buys', generalised to every clock and affliction"}


# --- What the corpus learned: coverage, the UNKNOWN queue, facts against kb ------------------

DIGITS = re.compile(r"\d+")


def shape(text, names):
    """The learning queue's key of a row: names of the fight become X, numbers N."""
    s = text.strip()
    for n in names:
        s = re.sub(r"\b%s\b" % re.escape(n), "X", s)
    return DIGITS.sub("N", s)[:120]


def coverage(annotations, log):
    """(line rows, categorised line rows): every row of kind `line` with text, the prompts and our recorder's own rows
    left out (they are categorised by construction)."""
    lines = known = 0
    for a, row in zip(annotations, log):
        if row.kind == "line" and (row.text or "").strip():
            lines += 1
            known += a["cat"] != "UNKNOWN"
    return lines, known


def base_periods():
    with open(GROUP_PARAMS, encoding="utf-8") as fh:
        data = json.load(fh)
    return data["period"]["value"], data["period"].get("tag", "")


def learn(loaded, cadence_rows, lens):
    """Coverage per log and overall, the UNKNOWN queue, and the candidates for kb/CONFLICTS.md."""
    per_log, queue = [], {}
    totals = collections.defaultdict(lambda: [0, 0])
    for log, f, events, anns in loaded:
        names = {f["logger"] or ""} | {o["name"] for o in f["opponents"]} | {e["actor"] for e in events if e.get("actor")}
        names.discard("")
        names.discard(None)
        lines, known = coverage(anns, log)
        totals[f["grade"]][0] += lines
        totals[f["grade"]][1] += known
        cats = collections.Counter(a["cat"] for a in anns)
        unknown = 0
        for a, row in zip(anns, log):
            if a["cat"] != "UNKNOWN":
                continue
            unknown += 1
            key = shape(row.text, sorted(names, key=lambda n: (-len(n), n)))
            q = queue.setdefault(key, {"shape": key, "count": 0, "logs": set(), "grades": set(),
                                       "sample": "%s:%d" % (f["file"], a["row"])})
            q["count"] += 1
            q["logs"].add(f["id"])
            q["grades"].add(f["grade"])
        per_log.append({"fight": f["id"], "grade": f["grade"], "lines": lines, "known": known,
                        "coverage": round(known / lines, 4) if lines else None, "unknown": unknown,
                        "categories": dict(sorted(cats.items()))})
    only = collections.Counter(next(iter(q["logs"])) for q in queue.values() if len(q["logs"]) == 1)
    for p in per_log:
        p["unknown_shapes_only_here"] = only.get(p["fight"], 0)
    ranked = sorted(queue.values(), key=lambda q: (-q["count"], q["shape"]))
    top = [{"shape": q["shape"], "count": q["count"], "logs": len(q["logs"]), "grades": sorted(q["grades"]),
            "sample": q["sample"]} for q in ranked[:lens["learn"]["unknown_top"]]]
    overall = {g: {"lines": v[0], "known": v[1], "coverage": round(v[1] / v[0], 4) if v[0] else None}
               for g, v in sorted(totals.items())}
    all_lines = sum(v[0] for v in totals.values())
    all_known = sum(v[1] for v in totals.values())
    overall["all"] = {"lines": all_lines, "known": all_known,
                      "coverage": round(all_known / all_lines, 4) if all_lines else None}
    # Facts against kb: an opponent's observed attack cadence against the period the group simulator holds for his class.
    periods, tag = base_periods()
    conflicts = read_text(CONFLICTS)
    candidates = []
    pct = lens["learn"]["cadence_vs_base_pct"]
    for r in cadence_rows:
        if r["who"] != "opponent" or r["view"] != "lines" or r["class"] not in periods:
            continue
        st = r["stats"]
        if st["n"] < lens["learn"]["min_gaps"]:
            continue
        base = periods[r["class"]]
        diff = round(100.0 * (st["median"] / base - 1.0), 1)
        if abs(diff) <= pct:
            continue
        key = "corpus:cadence:%s:%s" % (r["class"], r["grade"].replace(" ", "-").lower())
        candidates.append({
            "key": key, "kind": "timing differs from a simulator input", "class": r["class"], "grade": r["grade"],
            "observed": "median attack gap %.2f s (p10 %.2f, p90 %.2f, n=%d, %d logs)" % (
                st["median"], st["p10"], st["p90"], st["n"], len(r["logs"])),
            "kb_side": "tools/sim/group/params.json period.%s = %.2f (%s)" % (r["class"], base, tag),
            "diff_pct": diff, "filed": key in conflicts,
            "note": "a gap is a distribution, not a cost (foundations.md, item 8); another player's artefacts are not "
                    "known, and the period may be one ability while the gap mixes all of them"})
    return {"coverage": overall, "per_log": per_log, "unknown_queue": {"shapes": len(queue),
                                                                        "rows": sum(q["count"] for q in queue.values()),
                                                                        "top": top},
            "conflict_candidates": candidates}


def read_text(path):
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as fh:
        return fh.read().replace("\r", "")


# ---------------------------------------------------------------------------------------------
# Build, page, check
# ---------------------------------------------------------------------------------------------


def load(lens):
    """[(log, fight, events, annotations)] for every log kb_timing reads, in its order (layers 1 and 2)."""
    out = []
    min_attacks = lens["fights"]["opponent_min_attacks"]
    for log in kb.load_all():
        prepare(log)
        pre = fight_row(log, stream(log), min_attacks)
        events = stream(log, pre["logger"], pre["opponents"][0]["name"] if len(pre["opponents"]) == 1 else None)
        fight = fight_row(log, events, min_attacks)
        out.append((log, fight, events, annotate(log, events, fight)))
    return out


def build(loaded=None, lens=None):
    lens = lens or read_lens()
    loaded = loaded or load(lens)
    fights = [f for _, f, _, _ in loaded]
    streams = {f["id"]: lensed(f, ev, lens) for _, f, ev, _ in loaded}
    use = [f for f in fights if streams[f["id"]]]
    orders, react = cure_orders(use, streams, lens)
    cad = cadence(use, streams, lens)
    kinds = collections.Counter((ev["side"], ev["kind"], ev["view"]) for _, _, evs, _ in loaded for ev in evs
                                if ev["kind"] != "prompt")
    classes = collections.defaultdict(set)
    for f in fights:
        if f["logger_class"]:
            classes[f["logger_class"]].add(f["grade"] + " logger")
        for o in f["opponents"]:
            if o["class"]:
                classes[o["class"]].add(f["grade"] + " opponent")
    return {
        "about": "Generated by tools/fight_corpus.py from kb/raw/logs through kb/sim/corpus_lens.json; never edit by hand. "
                 "Design and the standard: docs/plans/fight-corpus.md.",
        "version": CORPUS_VERSION, "stream_version": STREAM_VERSION,
        "lens": {"version": lens["version"], "hash": lens["_hash"]},
        "fights": fights,
        "census": {"fights": len(fights), "timed": sum(1 for f in fights if f["timed"]),
                   "by_grade": dict(sorted(collections.Counter(f["grade"] for f in fights).items())),
                   "events": sum(f["events"] for f in fights),
                   "kinds": {"%s %s %s" % k: n for k, n in sorted(kinds.items())},
                   "classes": {c: sorted(g) for c, g in sorted(classes.items())}},
        "learned": learn(loaded, cad, lens),
        "derived": {"cadence": cad, "gives": gives(use, streams, lens), "cure_orders": orders, "react": react,
                    "kills": kills(use, streams, lens), "intents": intents(use, streams, lens),
                    "impact": impact(use, streams, lens)},
    }


def fmt_st(st):
    if not st or not st.get("n"):
        return "n=0"
    return "n=%d p10 %.2f median %.2f p90 %.2f" % (st["n"], st["p10"], st["median"], st["p90"])


def pct(x):
    return "-" if x is None else "%.1f%%" % (100.0 * x)


def render(data):
    c, L = data["census"], data["learned"]
    out = ["# The fight corpus", "",
           "Generated by `tools/fight_corpus.py` from `kb/raw/logs` through the lens `kb/sim/corpus_lens.json` (version %d);"
           % data["lens"]["version"],
           "never edit by hand (checked in CI, step `fight-corpus-test`). The data is `corpus.json`; how to read and query it:",
           "`.claude/projects/fight-corpus/README.md`. OURS = our recorder or our own client log; ANOTHER PLAYER = a log",
           "another player made: evidence of what happened to them, not a rule.", "",
           "%d fights (%s), %d with stamps, %d events (prompts not counted)." % (
               c["fights"], ", ".join("%s %d" % kv for kv in c["by_grade"].items()), c["timed"], c["events"]), "",
           "## Coverage", "",
           "A line row is categorised when a rule names it (layer 2); the rest are UNKNOWN, the learning queue below.", "",
           "| Grade | Line rows | Categorised | Coverage |", "|---|---|---|---|"]
    for g, v in L["coverage"].items():
        out.append("| %s | %d | %d | %s |" % (g, v["lines"], v["known"], pct(v["coverage"])))
    out += ["", "## Fights", "",
            "| Fight | Grade | Logger | Class | Opponents (class, attacks) | Result | s | Events | Coverage | UNKNOWN |",
            "|---|---|---|---|---|---|---|---|---|---|"]
    per = {p["fight"]: p for p in L["per_log"]}
    for f in data["fights"]:
        opp = ", ".join("%s (%s, %d)" % (o["name"], o["class"] or "?", o["attacks"]) for o in f["opponents"]) or "-"
        p = per[f["id"]]
        out.append("| %s%s | %s | %s | %s | %s | %s | %s | %d | %s | %d |" % (
            f["id"], " (copy)" if f["same_fight_as"] else "", f["grade"], f["logger"] or "?", f["logger_class"] or "?",
            opp, f["result"], f["seconds"] if f["seconds"] is not None else "-", f["events"], pct(p["coverage"]),
            p["unknown"]))
    out += ["", "## The UNKNOWN queue (top 30 of %d shapes, %d rows)" % (L["unknown_queue"]["shapes"],
                                                                       L["unknown_queue"]["rows"]), "",
            "Rows no rule knows, by shape (names X, numbers N), most frequent first. Each one is a new game line to file",
            "(a rule here, a kb fact) or a client's noise to name. `--audit` prints the top 20.", "",
            "| Count | Logs | Shape | Sample |", "|---|---|---|---|"]
    for q in L["unknown_queue"]["top"][:30]:
        out.append("| %d | %d | `%s` | %s |" % (q["count"], q["logs"], q["shape"].replace("|", "/").replace("`", "'"),
                                                q["sample"]))
    out += ["", "## Candidates for kb/CONFLICTS.md", "",
            "What the logs show against a number a simulator holds. A candidate is filed when its key is in kb/CONFLICTS.md.", "",
            "| Key | Observed | kb side | Diff | Filed |", "|---|---|---|---|---|"]
    for k in L["conflict_candidates"]:
        out.append("| `%s` | %s | %s | %+.1f%% | %s |" % (k["key"], k["observed"], k["kb_side"].split(" (")[0],
                                                            k["diff_pct"], "yes" if k["filed"] else "no"))
    out += ["", "## Attack cadence", "",
            "The gap from an attack to the same person's next one (lens `timing`: bundle, disengaged; logs stamped to",
            "0.01 s or better). `sent` is a command we sent, not a landed attack.", "",
            "| Class | Who | View | Grade | Gap (s) | Logs |", "|---|---|---|---|---|---|"]
    for r in data["derived"]["cadence"]:
        out.append("| %s | %s | %s | %s | %s | %d |" % (r["class"], r["who"], r["view"], r["grade"], fmt_st(r["stats"]),
                                                       len(r["logs"])))
    out += ["", "## What an attack on the logger gives", "",
            "Afflictions the logger gained in the same packet as the attack line (game text; GMCP on our recorder),",
            "per attack.", "", "| Class | Attack | n | Gives (per attack) |", "|---|---|---|---|"]
    for r in data["derived"]["gives"]:
        out.append("| %s | %s | %d | %s |" % (r["class"], r["attack"].replace("|", "/"), r["n"],
                                             ", ".join("%s %.2f" % (g["aff"], g["share"]) for g in r["gives"]) or "-"))
    out += ["", "## Curers", "", "Cure order learned by `tools/opponent_model.py` (strong votes); landing to eat.", "",
            "| Curer | Role | Grade | Class | Logs | Strong votes | Eat order (top 6) | Landing to eat (s) |",
            "|---|---|---|---|---|---|---|---|"]
    for r in data["derived"]["cure_orders"]:
        out.append("| %s | %s | %s | %s | %d | %d | %s | %s |" % (
            r["curer"], r["role"], r["grade"], r["class"] or "?", r["logs"], r["strong_votes"],
            " > ".join((r["orders"].get("eat") or [])[:6]) or "-", fmt_st(r.get("react"))))
    rc = data["derived"]["react"]
    out += ["", "## Landing to eat, pooled", "", "Rule: %s." % rc["rule"], "", "| Part | Seconds |", "|---|---|"]
    for k, st in rc["parts"].items():
        out.append("| %s | %s |" % (k, fmt_st(st)))
    out.append("| **pooled: %s** (read by `opponent_model.corpus_react`, a MODEL value) | %s |"
               % (", ".join(rc["pool"]), fmt_st(rc["pooled"])))
    out += ["", "## Intent and outcome", "",
            "A system's stated decision (a tagged echo; our recorder's sent attack) and what the game lines show in the next",
            "few seconds (lens `intent.window_s`). right = done and it did something; wrong = refused, or a cure that cured",
            "nothing seen; open = not done in the window, or a type the lens does not grade. Better-option: stage 2.", "",
            "| Owner | System | Type | n | Right | Wrong | Open | Outcomes | Delay (s) |", "|---|---|---|---|---|---|---|---|---|"]
    for r in data["derived"]["intents"]:
        if r["n"] < 3:
            continue
        out.append("| %s | %s | %s | %d | %d | %d | %d | %s | %s |" % (
            r["owner"], r["system"], r["type"], r["n"], r["right"], r["wrong"], r["open"],
            ", ".join("%s %d" % kv for kv in r["outcomes"].items()), fmt_st(r["delay"])))
    imp = data["derived"]["impact"]
    out += ["", "## Affliction timing impact", "",
            "Method: %s. The gap from a recovery to the next action it frees, with the affliction on the board at the" % imp["method"],
            "recovery and without (median s). self = the logger; opponent = an opponent in our recordings, by our tracker's",
            "belief. thin = fewer than the lens's `impact.thin_n` samples with it. Rows with 3 or more samples shown here;",
            "all are in corpus.json.", "",
            "| Grade | Side | Clock | Affliction | With | Without | Delta median | Thin |", "|---|---|---|---|---|---|---|---|"]
    for r in imp["rows"]:
        if r["with"]["n"] < 3:
            continue
        out.append("| %s | %s | %s | %s | %s mean %.2f | %s | %s | %s |" % (
            r["grade"], r["side"], r["clock"], r["aff"], fmt_st(r["with"]), r["with"]["mean"], fmt_st(r["without"]),
            "%+.2f" % r["delta_median"] if r["delta_median"] is not None else "-", "thin" if r["thin"] else ""))
    out += ["", "Refusal and miss lines: " + "; ".join("%s: %s" % (g, ", ".join("%s %d" % kv for kv in c.items()))
                                                        for g, c in imp["refusals"].items()) + "."]
    out += ["", "## Kills", "", "| Fight | Grade | Victim | Killer (class) | s from first attack | Last attacks (s before) |",
            "|---|---|---|---|---|---|"]
    for k in data["derived"]["kills"]:
        last = ", ".join("%s%s" % (a["name"][:28], " %.1f" % a["before"] if a["before"] is not None else "")
                         for a in k["last_attacks"])
        out.append("| %s | %s | %s | %s (%s) | %s | %s |" % (
            k["fight"], k["grade"], k["victim"], k["killer"] or "?", k["killer_class"] or "?",
            k["from_first_attack"] if k["from_first_attack"] is not None else "-", last.replace("|", "/") or "-"))
    return "\n".join(out) + "\n"


def dumps(data):
    return json.dumps(data, indent=1, sort_keys=True, ensure_ascii=True) + "\n"


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


REGENERATE = ("new or changed log/input: regenerate with `python -B tools/fight_corpus.py` (20 s), never hand-merge "
              "corpus.json (after a rebase too: take either side, then regenerate)")


def stale_reasons(path, data):
    """Why the committed corpus.json at `path` is not what the logs and inputs give now: the logs added to or missing
    from its fights[].file, the fights whose rows changed, a new lens; else an input of the rules (the triggers, the kb
    tables, this tool). Ends with the rule."""
    out = []
    try:
        old = json.loads(read_text(path) or "{}")
    except ValueError:
        old = {}
    if not old:
        return ["kb/sim/corpus.json is missing or not JSON", REGENERATE]
    was = {f["file"]: f for f in old.get("fights", [])}
    now = {f["file"]: f for f in data["fights"]}
    added, missing = sorted(set(now) - set(was)), sorted(set(was) - set(now))
    if added:
        out.append("logs not in corpus.json yet (%d): %s" % (len(added), ", ".join(added)))
    if missing:
        out.append("logs in corpus.json that are gone (%d): %s" % (len(missing), ", ".join(missing)))
    changed = sorted(k for k in set(now) & set(was) if (now[k]["rows"], now[k]["events"]) != (was[k]["rows"],
                                                                                             was[k]["events"]))
    if changed:
        out.append("logs whose rows or events changed (%d): %s" % (len(changed), ", ".join(changed[:10])))
    if old.get("lens") != data["lens"]:
        out.append("the lens changed: %s -> %s" % (old.get("lens"), data["lens"]))
    if not out:
        out.append("same logs, other tables: a rule input changed (tools/fight_corpus.py, kb_events, kb_timing, "
                   "opponent_model, the class triggers, kb/afflictions, kb/combat/attack-map)")
    return out + [REGENERATE]


def check(loaded, data):
    faults = []
    for log, f, _, anns in loaded:
        faults += ["%s:%d %s" % (f["file"], row, why) for row, why in validate(log, anns)]
    stale = False
    for path, text in ((OUT_JSON, dumps(data)), (OUT_MD, render(data))):
        if read_text(path) != text:
            stale = True
            faults.append("%s differs from what kb/raw/logs and the inputs give now"
                          % os.path.relpath(path, ROOT).replace("\\", "/"))
    reasons = stale_reasons(OUT_JSON, data) if stale else []
    if faults:
        for fault in faults[:20] + reasons:
            print("fight-corpus: FAIL -- " + fault)
        return 1
    cov = data["learned"]["coverage"]["all"]
    print("fight-corpus: OK -- %d fights, %d events, line coverage %s, corpus.json and corpus.md match kb/raw/logs"
          % (data["census"]["fights"], data["census"]["events"], pct(cov["coverage"])))
    return 0


def audit(data):
    """For the recurring job: coverage, the UNKNOWN queue's top 20, and the facts not yet filed."""
    L = data["learned"]
    print("FIGHT CORPUS AUDIT (lens version %d, %s)" % (data["lens"]["version"], data["lens"]["hash"]))
    print("coverage of line rows:")
    for g, v in L["coverage"].items():
        print("  %-15s %6d of %6d  %s" % (g, v["known"], v["lines"], pct(v["coverage"])))
    low = sorted((p for p in L["per_log"] if p["coverage"] is not None), key=lambda p: p["coverage"])[:5]
    print("lowest logs: " + ", ".join("%s %s" % (p["fight"], pct(p["coverage"])) for p in low))
    print("UNKNOWN queue: %d shapes, %d rows; top 20:" % (L["unknown_queue"]["shapes"], L["unknown_queue"]["rows"]))
    for q in L["unknown_queue"]["top"][:20]:
        print("  %5d  %2d logs  %s   (%s)" % (q["count"], q["logs"], q["shape"][:90], q["sample"]))
    open_ = [k for k in L["conflict_candidates"] if not k["filed"]]
    print("facts not yet filed in kb/CONFLICTS.md: %d" % len(open_))
    for k in open_:
        print("  %s: %s vs %s (%+.1f%%)" % (k["key"], k["observed"], k["kb_side"], k["diff_pct"]))
    return 0


def to_sqlite(loaded, path):
    if os.path.exists(path):
        os.remove(path)
    db = sqlite3.connect(path)
    db.execute("create table fights (id text primary key, file text, date text, grade text, logger text, "
               "logger_class text, result text, seconds real, timed integer, same_fight_as text, opponents text)")
    db.execute("create table annotations (fight text, row integer, t real, cat text, side text, actor text, target text, "
               "aff text, ability text, view text, map_grade text, map_ability text, text text)")
    db.execute("create table events (fight text, t real, side text, actor text, kind text, name text, args text, "
               "view text, row integer, late integer)")
    for log, f, evs, anns in loaded:
        db.execute("insert into fights values (?,?,?,?,?,?,?,?,?,?,?)",
                   (f["id"], f["file"], f["date"], f["grade"], f["logger"], f["logger_class"], f["result"], f["seconds"],
                    int(f["timed"]), f["same_fight_as"], json.dumps(f["opponents"])))
        db.executemany("insert into annotations values (?,?,?,?,?,?,?,?,?,?,?,?,?)",
                       [(f["id"], a["row"], a["t"], a["cat"], a["side"], a["actor"], a["target"], a["aff"], a["ability"],
                         a["view"], (a.get("map") or [None])[0], (a.get("map") or [None, None])[1], row.text)
                        for a, row in zip(anns, log)])
        db.executemany("insert into events values (?,?,?,?,?,?,?,?,?,?)",
                       [(f["id"], e["t"], e["side"], e.get("actor"), e["kind"], e["name"], json.dumps(e["args"]),
                         e["view"], e["row"], int(bool(e.get("late")))) for e in evs])
    db.commit()
    db.close()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--audit", action="store_true")
    ap.add_argument("--lens", metavar="FILE", help="derive through this lens and print the result; writes nothing")
    ap.add_argument("--fights", action="store_true", help="print the fights table")
    ap.add_argument("--class", dest="cls", help="a class, for --stat")
    ap.add_argument("--stat", choices=("cadence", "gives"))
    ap.add_argument("--opponent", help="a curer's name, for --cure-order")
    ap.add_argument("--cure-order", action="store_true")
    ap.add_argument("--annotate", metavar="FIGHT", help="layer 2 of one fight, one JSON row per row")
    ap.add_argument("--unknown", action="store_true", help="with --annotate: the UNKNOWN rows only")
    ap.add_argument("--dump", metavar="FIGHT", help="one fight's event stream as JSON Lines")
    ap.add_argument("--no-prompts", action="store_true")
    ap.add_argument("--sqlite", metavar="PATH")
    a = ap.parse_args(argv)
    if a.fights or a.stat or a.cure_order or (a.audit and not a.lens):
        data = json.loads(read_text(OUT_JSON) or "{}")
        if not data:
            print("kb/sim/corpus.json is missing: run python -B tools/fight_corpus.py", file=sys.stderr)
            return 1
        if a.audit:
            return audit(data)
        if a.fights:
            for f in data["fights"]:
                print("%-24s %-14s %-9s %-12s %-8s %s" % (f["id"], f["grade"], f["logger"] or "?", f["logger_class"] or "?",
                                                         f["result"], ", ".join("%s(%s)" % (o["name"], o["class"] or "?")
                                                                                for o in f["opponents"])))
        if a.stat:
            rows = [r for r in data["derived"][a.stat] if not a.cls or (r["class"] or "").lower() == a.cls.lower()]
            for r in rows:
                if a.stat == "cadence":
                    print("%-12s %-8s %-6s %-14s %s  logs %d" % (r["class"], r["who"], r["view"], r["grade"],
                                                               fmt_st(r["stats"]), len(r["logs"])))
                else:
                    print("%-12s n=%-4d %s\n    %s" % (r["class"], r["n"], r["attack"],
                                                     ", ".join("%s %.2f" % (g["aff"], g["share"]) for g in r["gives"])))
            if not rows:
                print("no %s rows for %s" % (a.stat, a.cls))
        if a.cure_order:
            rows = [r for r in data["derived"]["cure_orders"]
                    if not a.opponent or r["curer"].lower() == a.opponent.lower()]
            for r in rows:
                print("%s (%s, %s, %s): %d logs, %d strong votes, landing to eat %s" % (
                    r["curer"], r["role"], r["grade"], r["class"] or "?", r["logs"], r["strong_votes"],
                    fmt_st(r.get("react"))))
                for ch, order in r["orders"].items():
                    print("  %-6s %s" % (ch, " > ".join(order)))
            if not rows:
                print("no curer %r" % a.opponent)
        return 0
    lens = read_lens(a.lens) if a.lens else read_lens()
    loaded = load(lens)
    if a.sqlite:
        to_sqlite(loaded, a.sqlite)
        print("wrote %s: %d fights" % (a.sqlite, len(loaded)))
        return 0
    if a.dump or a.annotate:
        want = a.dump or a.annotate
        for log, f, evs, anns in loaded:
            if f["id"] != want:
                continue
            if a.dump:
                for e in evs:
                    if not (a.no_prompts and e["kind"] == "prompt"):
                        print(json.dumps(e, sort_keys=True))
            else:
                for ann, row in zip(anns, log):
                    if not a.unknown or ann["cat"] == "UNKNOWN":
                        print(json.dumps(dict(ann, text=row.text), sort_keys=True))
            return 0
        print("no fight %r; --fights lists them" % want, file=sys.stderr)
        return 1
    data = build(loaded, lens)
    if a.lens:
        if a.audit:
            return audit(data)
        print(dumps(data))
        return 0
    if a.check:
        return check(loaded, data)
    write(OUT_JSON, dumps(data))
    write(OUT_MD, render(data))
    print("wrote kb/sim/corpus.json and corpus.md: %d fights, %d events, line coverage %s"
          % (data["census"]["fights"], data["census"]["events"], pct(data["learned"]["coverage"]["all"]["coverage"])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
