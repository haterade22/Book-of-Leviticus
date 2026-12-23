#!/usr/bin/env python3
"""Map each line where another player acts in a filed log to the class ability we believe it is, with a grade.

The maintainer, 2026-12-16: "In each log, we need to map each attack to what we believe the class ability is with a
confidence system. Because if you are wrong and it impacts the offense, right?"

    python tools/kb_attack_map.py              # write kb/combat/attack-map/<log>.json and README.md
    python tools/kb_attack_map.py --check      # the outputs match the logs and the index (CI runs this)
    python tools/kb_attack_map.py --log PATH   # one log anywhere (another worktree), printed, nothing written
    python tools/kb_attack_map.py --feedback   # write-ups and class pages that state a class or an ability the map
                                               # contradicts or supports only at LOW (a list for the PM; edits nothing)

THE INDEX (line -> ability), each entry tagged with its tier and its origin (path:line):

  SOURCE    (a) the game's own message text for the ability, from a message field of a record in kb/raw/abadmin or
            kb/raw/ab (MESSAGE_FIELD). The 3,079 ABADMIN records of 2026-11-13 hold no such field (their fields are
            Ability, Syntax, Blurb, Abfile, costs and checks), so no game LINE is HIGH today.
            (b) the ABADMIN syntax, for a command that MIND SAPIENCE shows (`--> Agathon: quash Mystor`, Mystor's
            logs). A key is the FULL head of a syntax: every fixed word before the first argument. A head followed
            by <ability> or the like is a dispatcher: it proves the class, never the ability. One record can hold
            two syntaxes (record 2422 Loop: CHRONO LOOP and CHRONO ASSERT; record 161 Hunt: DAEGGER LEVITATE and
            DAEGGER HUNT), so the label shows the head: `Loop [CHRONO ASSERT]`. A head of a general skill (Survival
            RESTORE) is generic.
  CAPTURED  a pattern of one of our triggers (src_new/triggers) that names a class: the trigger calls
            classDetect.setAttackerClass/noteHit with a class, or its folder, file or name holds a class or a class
            skill and the pattern has the actor first and "you" in it. A pattern is what we BELIEVE, not proof.
            A pattern that matches a line of GENERIC_SAMPLES (a real line that does not prove the class) is
            DEMOTED: its lines are LOW and name the class only.
  NAME      the ability's name from the game record (kb/raw/abadmin, class skills only) found as a word in the line,
            e.g. "smites" for Smite. A partial match.
  WIKI      the same, from kb/classes/abilities.json, for a name that ABADMIN does not have.

THE GRADE of one line (the actor's name, then its first word, decide who acts; see actor_of):

  HIGH      an exact SOURCE message or a full SOURCE syntax head, unique to one ability record of one class.
  MEDIUM    a CAPTURED pattern of one class, a SOURCE match shared by 2+ records of one class, or a dispatcher head.
  LOW       a NAME or WIKI match, a demoted pattern, or matches that name several classes.
  UNKNOWN   no match. The line is counted by its row.
  generic   movement, cures, wielding, general-skill commands: what every class does. Counted, never graded.
  chat      channel lines, says, tells, quoted emotes. Skipped before grading, counted, never stored.

THE CLASS of one actor in one log: STATED when the game's citizens table in this log gives his class (HIGH, the
game's own word, true at that time only: the row at or before the middle of his lines; classes change, e.g. Aegoth
is Magi, Apostate and Shaman in Ab~4gsWF). Else a weighted vote with a floor (HIGH 3, MEDIUM 2, LOW 0.5 split over
its classes): HIGH needs 2+ HIGH lines, or 1 HIGH line and agreeing MEDIUM lines; HIGH lines for two classes, or one
lone HIGH line against 3+ MEDIUM lines of another class, is CONFLICT; a lone HIGH line otherwise is MEDIUM; MEDIUM
needs 2+ distinct CAPTURED patterns and 80% of the MEDIUM weight; else LOW. A claim from the file name or our
recorder's header that the inference contradicts is a CONFLICT (CONTESTED when the log itself is a CONFLICT).

PRIVACY (the maintainer's chat rule): the outputs hold no words of a log. A line is its log, row, actor, grade,
ability and class; the words stay in kb/raw/logs. Only reads the logs (kb/raw is evidence). Output is sorted, LF,
UTF-8, the same on Windows and Linux.
"""
import argparse
import collections
import glob
import hashlib
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from kb_wiki_skills import CLASSES  # noqa: E402  (the class -> skills table, its one home)
import kb_abadmin  # noqa: E402  (which ABADMIN file of an id is in force)

LOGS = os.path.join(ROOT, "kb", "raw", "logs")
OUT = os.path.join(ROOT, "kb", "combat", "attack-map")
P_ABADMIN = os.path.join(ROOT, "kb", "raw", "abadmin")
P_AB = os.path.join(ROOT, "kb", "raw", "ab")
P_WIKI = os.path.join(ROOT, "kb", "classes", "abilities.json")
P_TRIGGERS = os.path.join(ROOT, "src_new", "triggers")
P_FIGHTS = [os.path.join(ROOT, "kb", "combat")]
P_CLASSPAGES = os.path.join(ROOT, ".claude", "classes")

GRADES = ("HIGH", "MEDIUM", "LOW", "UNKNOWN")
WEIGHT = {"HIGH": 3.0, "MEDIUM": 2.0, "LOW": 0.5}
KNIGHTS = ("Infernal", "Paladin", "Runewarden", "Unnamable")
# Class names our triggers use that are not a CLASSES key, and what they mean.
ALIASES = {"Shikudo": ("Monk",), "Tekura": ("Monk",), "Knight": KNIGHTS, "Runie": ("Runewarden",)}
# Forms our class grabs know that the wiki class table does not list. Kept as their own class.
FORMS = ("Airlord", "Earthlord", "Firelord", "Waterlord", "Dragon")
ALL_CLASSES = tuple(sorted(set(CLASSES) | set(FORMS)))
SKILL_CLASSES = collections.defaultdict(set)
for _cls, _skills in CLASSES.items():
    for _s in _skills:
        SKILL_CLASSES[_s.lower()].add(_cls)
SKILL_CLASSES["dragoncraft"].add("Dragon")

MESSAGE_FIELD = re.compile(r"^((?:Attacker|Target|Victim|Room|Self|Other|Third)[ -]?(?:message|msg|echo|sees)|"
                           r"(?:Message|Echo)[^:]*):\s*(.+)$", re.I)

# --------------------------------------------------------------------------------------------------------------
# THE INDEX
# --------------------------------------------------------------------------------------------------------------


def rel(path):
    try:
        return os.path.relpath(path, ROOT).replace(os.sep, "/")
    except ValueError:   # another drive (a test's temp folder on Windows)
        return path.replace(os.sep, "/")


def read_text(path):
    with open(path, "rb") as fh:
        return fh.read().decode("utf-8", errors="replace").replace("\r", "")


def classes_of_words(text):
    """Classes named in a folder, file or trigger name: class names, our aliases, forms and class skills."""
    found = set()
    for word in re.findall(r"[A-Za-z]+", text.replace("_", " ")):
        w = word.capitalize()
        if w in CLASSES or w in FORMS:
            found.add(w)
        elif w in ALIASES:
            found.update(ALIASES[w])
        elif word.lower() in SKILL_CLASSES:
            found.update(SKILL_CLASSES[word.lower()])
    return found


def literal_of(pattern):
    """The longest plain run of a regex, lower-cased: a cheap `in` test before the regex runs."""
    p = re.sub(r"\\[a-zA-Z]", "\x00", pattern)
    p = re.sub(r"\(\?[:=!<P]?[<>]?\w*>?|\[[^\]]*\]|\{[^}]*\}|[()|^$.*+?]", "\x00", p)
    p = p.replace("\\", "")
    runs = [r for r in p.split("\x00") if r.strip()]
    best = max(runs, key=len) if runs else ""
    return best.lower() if len(best) >= 5 else ""


def yaml_scalar(text):
    text = text.strip()
    if len(text) >= 2 and text[0] == text[-1] == "'":
        return text[1:-1].replace("''", "'")
    if len(text) >= 2 and text[0] == text[-1] == '"':
        return bytes(text[1:-1], "utf-8").decode("unicode_escape")
    return text


def parse_trigger(path):
    """(name, hierarchy text, [(line_no, pattern, type)], body) of one src_new trigger file."""
    text = read_text(path)
    lines = text.split("\n")
    name, hier, pats, in_hier = "", [], [], False
    end = next((i for i, l in enumerate(lines) if l.startswith("]]--")), len(lines))
    i = 0
    while i < end:
        line = lines[i]
        if line.startswith("name:"):
            name = yaml_scalar(line[5:])
        if line.startswith("hierarchy:"):
            in_hier = True
        elif in_hier and line.startswith("- "):
            hier.append(yaml_scalar(line[2:]))
        elif not line.startswith(" "):
            in_hier = False
        m = re.match(r"^- pattern: ?(.*)$", line)
        if m:
            ptype = 0
            t = re.match(r"^\s+type: (\d+)", lines[i + 1]) if i + 1 < end else None
            if t:
                ptype = int(t.group(1))
            pats.append((i + 1, yaml_scalar(m.group(1)), ptype))
        i += 1
    return name, " / ".join(hier), pats, "\n".join(lines[end:])


def compile_pattern(pattern, ptype):
    """A Mudlet pattern as a Python regex. type 1 is PCRE, 0 substring, 2 begins with, 3 the exact line."""
    if ptype == 1:
        p = re.sub(r"\(\?<(\w+)>", r"(?P<\1>", pattern)
        return re.compile(p)
    if ptype == 0:
        return re.compile(re.escape(pattern))
    if ptype == 2:
        return re.compile("^" + re.escape(pattern))
    if ptype == 3:
        return re.compile("^" + re.escape(pattern) + "$")
    return None


SET_CLASS = re.compile(r"classDetect\.(?:setAttackerClass|noteHit)\(\s*[\w\[\]]+\s*,\s*\"(\w+)\"")
ACTOR_FIRST = re.compile(r"^\^?(?:\(\\w\+\)|\(\?<\w+>\\w\+\)|\(\\w\+\)'s)")


def ability_from_name(name, classes):
    words = [w for w in re.split(r"[\s_()]+", name) if w]
    drop = {c.lower() for c in classes} | {"class", "grab", "knight", "dwc", "dwb", "2h", "snb", "3rd", "person"}
    drop |= {s.lower() for c in classes for s in CLASSES.get(c, ())}
    kept = [w for w in words if w.lower() not in drop]
    if not kept or "Class Grab" in name:
        return "(class signature)"
    return " ".join(kept)


# Real lines that a class pattern matches but that do not prove its class. A pattern that matches one is DEMOTED:
# its lines are LOW and name the class only. (line, where it is, why it proves nothing)
GENERIC_SAMPLES = (
    ("Talo raises his right hand, and snaps his fingers.",
     "kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt:69",
     "a bare gesture; SNAP is also Hypnosis (Serpent, kb/raw/abadmin/hypnosis_hypnotise_1309.txt) and Metamorphosis "
     "(kb/raw/abadmin/metamorphosis_snap_335.txt)"),
)


def load_captured(root=P_TRIGGERS):
    """Our trigger patterns that name a class. -> (entries, census)."""
    entries, census = [], collections.Counter()
    for path in sorted(glob.glob(os.path.join(root, "**", "*.lua"), recursive=True)):
        name, hier, pats, body = parse_trigger(path)
        if not pats:
            continue
        stated = set()
        for cls in SET_CLASS.findall(body):
            stated.update(ALIASES.get(cls, (cls,)) if cls not in CLASSES else (cls,))
        if not stated and re.search(r"setAttackerClass\([^)]*knownClass", body) and "Knight" in name:
            stated = set(KNIGHTS)
        signature = bool(stated)
        if not stated:
            folder = os.path.relpath(os.path.dirname(path), root)
            stated = classes_of_words(folder + " " + os.path.basename(path) + " " + name)
        if not stated:
            continue
        for line_no, pattern, ptype in pats:
            if not signature:
                # A class folder also holds lines about OUR offense and our target's reaction to it. Only a pattern
                # where the actor acts on us ("you") is read as his ability.
                if ptype != 1 or not ACTOR_FIRST.match(pattern) or not re.search(r"\byou(r)?\b", pattern):
                    census["skipped (not actor-on-us)"] += 1
                    continue
            try:
                rx = compile_pattern(pattern, ptype)
            except re.error:
                census["skipped (does not compile in Python)"] += 1
                continue
            if rx is None:
                continue
            census["patterns"] += 1
            demoted = [s for s in GENERIC_SAMPLES if rx.search(s[0])]
            if demoted:
                census["demoted (matches generic text)"] += 1
            entries.append({"tier": "CAPTURED", "classes": sorted(stated),
                            "ability": ability_from_name(name, stated),
                            "origin": "%s:%d" % (rel(path), line_no), "rx": rx,
                            "demoted": "%s (%s)" % (demoted[0][2], demoted[0][1]) if demoted else "",
                            "lit": literal_of(pattern) if ptype == 1 else pattern.lower()})
    census["files"] = len({e["origin"].rsplit(":", 1)[0] for e in entries})
    return entries, census


def load_source(dirs=(P_ABADMIN, P_AB)):
    """Message fields of the game's ability records. -> (entries, field census)."""
    entries, fields = [], collections.Counter()
    for d in dirs:
        # An ABADMIN record the game changed is filed again with a date; the older file is history, not read.
        old = {n for names in kb_abadmin.files_by_id(d).values() for n in names[:-1]}
        for path in sorted(glob.glob(os.path.join(d, "*.txt"))):
            if os.path.basename(path) in old:
                continue
            text = read_text(path)
            m = re.search(r"Associated skill: (\w+)", text) or re.search(r"\((\w+)\)\s+ABADMIN", text)
            skill = m.group(1) if m else ""
            a = re.match(r"(?:Ability: )?([^(\n]+?) \(", text)
            ability = a.group(1).strip() if a else os.path.basename(path)
            for n, line in enumerate(text.split("\n"), 1):
                f = re.match(r"^([A-Z][A-Za-z ]{1,30}):", line)
                if f:
                    fields[f.group(1)] += 1
                mm = MESSAGE_FIELD.match(line)
                if mm and skill.lower() in SKILL_CLASSES:
                    msg = mm.group(2).strip()
                    tpl = re.escape(msg)
                    tpl = re.sub(r"(?:\\?\$|<)(?:attacker|caster|actor|name|him|her|his|target|t)\w*>?", r"(\\w+)", tpl,
                                 flags=re.I)
                    entries.append({"tier": "SOURCE", "classes": sorted(SKILL_CLASSES[skill.lower()]),
                                    "ability": ability, "origin": "%s:%d" % (rel(path), n),
                                    "rx": re.compile("^" + tpl + "$"), "lit": ""})
    return entries, fields


# Ability names that are common words: as a word in a line they say nothing about the class.
STOP_NAMES = set("""
attack strike hit touch fly land look stand rest call cast light fire wind earth water rain mark bond track block dodge
shield heal cure eat drink wield rage weapon weapons target focus return order command summon sense hide enter climb swim
leap jump rush charge guard bind bow sing song dance pray prayer chant play read write speak say shout tell see hear feel
walk run follow lead stop break blast bolt ray beam burst pulse wave flash flare spark shock storm ice frost cold heat flame
smoke ash dust stone rock sand mud blood bleed pain fear shame death life soul spirit mind heart eye hand arm leg head body
skin bone blade sword axe spear staff arrow dagger whip claw fang horn wing tail shadow dark light sun moon star sky air sea
tide current time space void aura ward seal sign symbol rune glyph totem tattoo mask cloak ring gem orb rod wand book card
deck coin pipe vial salve herb tree flower vine thorn web net rope chain lock door gate wall ground room home ride mount
open close push pull throw catch draw sheathe slash stab bite kick punch sweep trip shove grab hold release free bash slam
smash crush cut slice pierce thrust lunge parry riposte feint disarm counter balance stance form shift change morph
memory memories fury might power force speed haste slow quick swift wild calm peace war battle fight kill slay
torso salves favour cleanse
""".split()) | {c.lower() for c in ALL_CLASSES}


def stop_name(name):
    return name in STOP_NAMES or (name.endswith("s") and name[:-1] in STOP_NAMES)


def ability_names(abadmin_dir=P_ABADMIN, wiki=P_WIKI):
    """word -> [(tier, classes, ability, origin)] for the NAME and WIKI tiers (single-word names of class skills)."""
    index = collections.defaultdict(list)
    seen = set()
    # One file per id, the record in force: a record the game changed is filed again with a date and the old
    # file stays as history (kb/raw/abadmin/README.md, kb_abadmin.newest_files).
    for path in sorted(os.path.join(abadmin_dir, n) for n in kb_abadmin.newest_files(abadmin_dir).values()):
        head = read_text(path)[:400]
        a = re.match(r"Ability: (.+?) \(Record", head)
        s = re.search(r"Associated skill: (\w+)", head)
        if not a or not s or s.group(1).lower() not in SKILL_CLASSES:
            continue
        name = a.group(1).strip().lower()
        if " " in name or len(name) < 4 or stop_name(name):
            continue
        seen.add((s.group(1).lower(), name))
        index[name].append(("NAME", tuple(sorted(SKILL_CLASSES[s.group(1).lower()])), a.group(1).strip(),
                            rel(path) + ":1"))
    if os.path.exists(wiki):
        with open(wiki, encoding="utf-8") as fh:
            data = json.load(fh)
        for skill in sorted(data):
            if skill.lower() not in SKILL_CLASSES:
                continue
            for ab in data[skill].get("abilities", []):
                name = (ab.get("skill") or "").strip()
                low = name.lower()
                if not name or " " in low or len(low) < 4 or stop_name(low) or (skill.lower(), low) in seen:
                    continue
                seen.add((skill.lower(), low))
                index[low].append(("WIKI", tuple(sorted(SKILL_CLASSES[skill.lower()])), name,
                                   "%s:%s/%s" % (rel(wiki), skill, name)))
    return dict(index)


P_ABADMIN_JSON = os.path.join(ROOT, "kb", "classes", "abadmin.json")


def syntax_keys(syntax, with_next=False):
    """The FULL head of a syntax line: every fixed word before the first argument.

    'DSL|DOUBLESLASH <target> [limb]' -> [('DSL',), ('DOUBLESLASH',)]. with_next=True gives (key, the token after the
    head), so a head followed by <ability> (a dispatcher, not one ability) can be told apart."""
    keys = []
    for alt in re.split(r" / | or ", syntax):
        words, nxt = [], ""
        for tok in alt.split():
            if not re.fullmatch(r"[A-Z][A-Z0-9|]*", tok):
                nxt = tok
                break
            words.append(tok.split("|"))
        if not words:
            continue
        combos = [()]
        for options in words:
            combos = [c + (o,) for c in combos for o in options if o]
        keys += [(c, nxt) for c in combos] if with_next else combos
    return keys


# The token after a head that makes the head a dispatcher: the next word names which ability, so the head alone
# proves the skill, never the ability.
DISPATCH_ARG = re.compile(r"^[<\[](?:ability|skill|power|command|option|action|spell|song|tale|form|effect|verse|args?|"
                          r"type|which)[>\]]$", re.I)


def load_commands(abadmin_json=P_ABADMIN_JSON, wiki=P_WIKI):
    """command words -> entries, from the syntax of every class-skill ability: ABADMIN as SOURCE, the wiki as WIKI.

    A command is what MIND SAPIENCE shows: the opponent's own typed command (kb/raw/logs/README.md, Mystor's logs)."""
    index = collections.defaultdict(list)
    seen = set()
    if os.path.exists(abadmin_json):
        with open(abadmin_json, encoding="utf-8") as fh:
            data = json.load(fh)
        for ab in data.get("abilities", []):
            skill = (ab.get("skill") or "").lower()
            if skill not in SKILL_CLASSES:
                # A general skill (Survival RESTORE, Tattoos, Riding): every class types it, so it is no class vote.
                for syn in ab.get("syntax", []):
                    for key in syntax_keys(syn):
                        GENERAL_KEYS.add(key)
                continue
            for syn in ab.get("syntax", []):
                for key, nxt in syntax_keys(syn, with_next=True):
                    seen.add(key)
                    # The label carries the syntax head, so 'Hunt [DAEGGER LEVITATE]' shows that the game's record
                    # 161 holds both DAEGGER LEVITATE and DAEGGER HUNT (one ability, two syntaxes).
                    index[key].append({"tier": "SOURCE", "classes": sorted(SKILL_CLASSES[skill]),
                                       "ability": "%s [%s]" % (ab["ability"], " ".join(key)),
                                       "record": ab["ability"], "dispatch": bool(DISPATCH_ARG.match(nxt)),
                                       "origin": "kb/raw/abadmin/" + ab.get("file", "")})
    if os.path.exists(wiki):
        with open(wiki, encoding="utf-8") as fh:
            data = json.load(fh)
        for skill in sorted(data):
            if skill.lower() not in SKILL_CLASSES:
                continue
            for ab in data[skill].get("abilities", []):
                for key in syntax_keys(ab.get("syntax") or ""):
                    if key in seen:
                        continue
                    index[key].append({"tier": "WIKI", "classes": sorted(SKILL_CLASSES[skill.lower()]),
                                       "ability": ab.get("skill", ""), "record": ab.get("skill", ""),
                                       "dispatch": False,
                                       "origin": "%s:%s/%s" % (rel(wiki), skill, ab.get("skill", ""))})
    return dict(index)


def ambiguous_commands(commands):
    """Command heads that name 2+ different ability records (SOURCE): a command there is never HIGH."""
    out = []
    for key, hits in sorted(commands.items()):
        recs = sorted({(h["record"], "+".join(h["classes"])) for h in hits if h["tier"] == "SOURCE"})
        if len(recs) > 1:
            out.append((" ".join(key), recs))
    return out


GENERAL_KEYS = set()   # command words of the general skills, filled by load_commands
# Commands every class types. Unmatched, they are generic, not UNKNOWN.
GENERIC_COMMANDS = set("""STAND WIELD UNWIELD WIPE ASSESS PT EAT SIP SMOKE APPLY TOUCH OUTR OUTC INR PUT GET DROP SAY TELL
LOOK L QL SCORE FITNESS DRAW SHEATHE SECURE UNSECURE REMOVE WEAR DRINK QUAFF CLOT SNAP FOCUS TREE LIGHT FILL OUTD INC
DIAGNOSE DIAG DEF DEFENCES PARRY GUARD TARGET T KILL K FOLLOW UNFOLLOW N S E W NE NW SE SW U D IN OUT UP DOWN NORTH
SOUTH EAST WEST ENTER LEAVE CLIMB SWIM JUMP TUMBLE FLY LAND MOUNT DISMOUNT RIDE QUEUE CLEARQUEUE CQ CURING SERVERSIDE
SS CONFIG SETALIAS EMOTE SMILE NOD GRIN LAUGH WHO PROBE CONTEMPLATE GLANCE HONOURS HONORS ENEMY ALLY TRUESTARE""".split())


def stems(word):
    """The forms an ability name can take in a line: smites -> smite, gouges -> gouge, impaling -> impale."""
    out = {word}
    for suf in ("es", "s", "ed", "d", "ing"):
        if word.endswith(suf) and len(word) - len(suf) >= 3:
            base = word[: -len(suf)]
            out.add(base)
            out.add(base + "e")
    return out


class Index:
    def __init__(self, source=None, captured=None, names=None):
        if source is None:
            source, self.fields = load_source()
        else:
            self.fields = collections.Counter()
        if captured is None:
            captured, self.census = load_captured()
        else:
            self.census = collections.Counter(patterns=len(captured))
        self.source = source
        self.captured = captured
        self.names = ability_names() if names is None else names
        self.commands = load_commands() if names is None else {}

    def command(self, cmd):
        """-> (grade, candidates) for one typed command (MIND SAPIENCE), or ('generic', [])."""
        words = tuple(w for w in re.findall(r"[A-Za-z]+", cmd.upper()))
        # The longest FULL syntax head that the command starts with. Every key is a full head (all fixed words before
        # the first argument), so a match never rests on a shorter fallback.
        for k in range(len(words), 0, -1):
            if words[:k] in GENERAL_KEYS:
                return "generic", []
            hits = self.commands.get(words[:k])
            if hits:
                src = [h for h in hits if h["tier"] == "SOURCE"] or hits
                classes = {c for h in src for c in h["classes"]}
                records = {h["record"] for h in src}
                if src[0]["tier"] == "WIKI":
                    return "LOW", cands(src)
                if any(h["dispatch"] for h in src):
                    # The head proves the skill; the next word picks the ability. Class only, at most MEDIUM.
                    only = [dict(h, ability="(class only: %s)" % " ".join(words[:k])) for h in src]
                    return ("MEDIUM" if len(classes) == 1 else "LOW"), cands(only)
                if len(records) == 1 and len(classes) == 1:
                    return "HIGH", cands(src)
                return ("MEDIUM" if len(classes) == 1 else "LOW"), cands(src)
        if not words or words[0] in GENERIC_COMMANDS:
            return "generic", []
        return "UNKNOWN", []

    def match(self, text, actor):
        """-> (grade, [candidate dicts]) for one line whose actor is known."""
        src = [e for e in self.source if e["rx"].match(text)]
        if src:
            abil = {(c, e["ability"]) for e in src for c in e["classes"]}
            classes = {c for c, _ in abil}
            if len({e["ability"] for e in src}) == 1 and len(classes) == 1:
                return "HIGH", cands(src)
            return ("MEDIUM" if len(classes) == 1 else "LOW"), cands(src)
        low = text.lower()
        cap = [e for e in self.captured if (not e["lit"] or e["lit"] in low) and e["rx"].search(text)]
        cap = [e for e in cap if actor_ok(e, text, actor)]
        if cap:
            classes = {c for e in cap for c in e["classes"]}
            if all(e.get("demoted") for e in cap):
                return "LOW", cands([dict(e, ability="(demoted: class only)") for e in cap])
            cap = [e for e in cap if not e.get("demoted")]
            classes = {c for e in cap for c in e["classes"]}
            return ("MEDIUM" if len(classes) == 1 else "LOW"), cands(cap)
        words = re.findall(r"[a-z]+", low.replace(actor.lower(), " "))
        hits = []
        for w in words:
            for s in stems(w):
                for tier, classes, ability, origin in self.names.get(s, ()):
                    hits.append({"tier": tier, "classes": list(classes), "ability": ability, "origin": origin})
        if hits:
            return "LOW", cands(hits)
        return "UNKNOWN", []


def actor_ok(entry, text, actor):
    """A captured pattern counts for this actor when its first group, if any, is the actor."""
    m = entry["rx"].search(text)
    if not m or not m.groups():
        return True
    first = m.group(1)
    return first is None or first == actor or first == actor + "'s"


def cands(entries):
    out, seen = [], set()
    for e in sorted(entries, key=lambda e: (e["tier"], e["ability"], e["origin"])):
        key = (e["tier"], tuple(e["classes"]), e["ability"])
        if key in seen:
            continue
        seen.add(key)
        out.append({"tier": e["tier"], "classes": list(e["classes"]), "ability": e["ability"], "origin": e["origin"]})
    return out[:6]


# --------------------------------------------------------------------------------------------------------------
# THE LOGS
# --------------------------------------------------------------------------------------------------------------

OUR_ROW = re.compile(r"^(\d\d):(\d\d):(\d\d)\.(\d{3}) (\S+) ?(.*)$")
PROMPT = re.compile(r"^\s*(?:\d+h,? \d+m|H:\s?\S|\d+\(\d+%|\[?\d+/\d+h|<\d+h)|^\d+h\b")
CLIENT = re.compile(r"^\s*(?:\[|\(|<|-{2}|=|\*|>|\d+:\d\d|You: |Health lost|Damage Taken|[A-Z][A-Za-z]+: )")
STOP_SUBJECT = set("""You Your The A An As With There This That It He She His Her Hers They Them Their What Where Who When
Why How In On At From To Some Something Nothing Its Each All One Two Three But And Or If Then Now Not No Yes Please
Welcome Current Health Mana Endurance Willpower Ahead Behind Above Below Over Under Through Into Upon Out Here Within
Around Suddenly Before After While Without Once Again Such Many Most Much More Less Few Several Another Other Every
Only Just Even Still Also Perhaps Maybe Already Soon Ever Never Always Rank Citizen Class Total Type Name Level Note
Warning Error Usage Syntax See Help Achaea Mhaldor Cyrene Hashan Ashtan Eleusis Targossas Legendary Sir Lady Lord
Dame King Queen Prince Princess Holocaust Tyndran Dynamis Truthseeker Dreadweaver Khaqith Slave Eradicator
Distradhith Cardinal Mortal Avatar Legate Cadet Novice Initiate Squire Captain Commander General Marshal
Tower Highway Magma Dryad Dismal Brambled Tranquil Mindnet Justice Defeated Visions Horror Song Blood Darkness""".split())
GENERIC = re.compile(
    r"^<A> (?:arrives|leaves|wanders|walks|runs|flies|swims|crawls|rides|tumbles out|has arrived|has left|appears|"
    r"disappears|enters|lands|climbs|jumps (?:down|up|off)|steps (?:in|out|into)|is forced|"
    r"says|asks|exclaims|yells|shouts|whispers|tells|emotes|"
    r"is (?:now|currently|not currently|no longer) (?:one of your|an? |your )|has been slain|"
    r"eats|quickly eats|touches a|applies|rubs|takes some salve|ceases to favour|favours|presses|smokes|takes a (?:long )?drag|takes a drink|takes a sip|sips|"
    r"drinks|focuses|concentrates|stands up|stands|gets up|regains|is no longer|clutches|exhales|inhales|sniffs|"
    r"lights|fills|puts|removes|wears|picks up|drops|gives|gets|starts to wield|ceases to wield|stops wielding|"
    r"wields|sheathes|unwields|looks|glances|nods|smiles|grins|laughs|bows|kneels|sits|sleeps|wakes|yawns|writhes|"
    r"struggles|shrugs|clambers|retrieves|tumbles|crouches|rolls|stops|begins to tumble|urges|shivers|shudders|"
    r"coughs|sneezes|blinks|squints|winces|staggers|trips|slips|sways|totters|stumbles|bleeds)\b"
    r"|^<A>'s (?:aura of|shield|form|body|eyes|skin) .*(?:disappears|fades|vanishes|shimmers|returns)")


TABLE = re.compile(r"\S {3,}\S")   # a table row (the citizens list, WHO): its columns never wrap into prose


def is_prompt(row):
    return bool(PROMPT.match(row))


def read_log(path):
    """-> (meta, [(row_no, text)]): the game text of a log, a wrapped line joined, prompts and client lines dropped.

    row_no is the 1-based editor line of the first physical row. Our recorder (ours/*.log) never wraps; a client log
    wraps where the server did (about 100 columns), so a long row that does not end a sentence takes the next one."""
    rows = read_text(path).split("\n")
    if rows and rows[-1] == "":
        rows.pop()
    meta = {"ours": False, "opponent": None, "attacked_by": None}
    out = []
    if rows and rows[0].startswith("# LEVI fight log"):
        meta["ours"] = True
        m = re.search(r"\| opponent (\S+)", rows[0])
        meta["opponent"] = m.group(1) if m else None
        m = re.search(r"\| attacked by (\w+)", rows[0])
        meta["attacked_by"] = m.group(1) if m else None
        for n, row in enumerate(rows, 1):
            m = OUR_ROW.match(row)
            if m and m.group(5) == "|":
                out.append((n, m.group(6)))
        return meta, out
    i = 0
    while i < len(rows):
        text, start = rows[i], i + 1
        i += 1
        if CHAT.search(text) and not is_prompt(text):
            out.append((start, text.strip()))   # map_log counts it as chat and drops it
            continue
        if is_prompt(text) or CLIENT.match(text) or not text.strip():
            continue
        while (i < len(rows) and len(text) >= 70 and rows[i].strip() and not is_prompt(rows[i])
               and not CLIENT.match(rows[i]) and not TABLE.search(text) and not TABLE.search(rows[i])
               and (text.rstrip()[-1:] not in '.!?"\')' or rows[i][:1].islower())):
            text = text[:-1] + rows[i] if text.endswith("-") and rows[i][:1].islower() else text + " " + rows[i]
            i += 1
        out.append((start, text.strip()))
    return meta, out


NAME_TOKEN = re.compile(r"\b([A-Z][a-z]{2,})\b")
CITIZEN_ROW = re.compile(r"^(.+?)\s{2,}(\d+)\s+(On|Off|--)\s+([A-Z][A-Za-z ]+?)\s*$")


def player_names(lines, logger=None):
    """Names that act in this log: a capitalised word that opens 2+ lines with a lower-case verb and also stands
    mid-sentence. Denizens open with A/An/The, so they are not names."""
    opens, mids = collections.Counter(), collections.Counter()
    for _, text in lines:
        m = re.match(r"^([A-Z][a-z]{2,})(?:'s)? [a-z]", text)
        if m:
            opens[m.group(1)] += 1
        for mm in re.finditer(r"(?<=[a-z,] )([A-Z][a-z]{2,})\b", text):
            mids[mm.group(1)] += 1
    names = {n for n, c in opens.items() if c >= 2 and mids[n] >= 1 and n not in STOP_SUBJECT
             and not n.endswith(("ing", "ed"))}
    if logger:
        names.discard(logger)
    return names


def stated_classes(lines, names=None):
    """The game's citizens table (CITIZENS: 'Name ... Rank CT Class'): name -> [(row, class)]."""
    out = collections.defaultdict(list)
    for n, text in lines:
        m = CITIZEN_ROW.match(text)
        if not m:
            continue
        cls = m.group(4).strip()
        if cls not in ALL_CLASSES and cls not in ("Golden Dragon", "Silver Dragon", "Black Dragon", "Red Dragon",
                                                 "Blue Dragon", "Green Dragon", "Jester"):
            continue
        if cls.endswith("Dragon"):
            cls = "Dragon"
        words = [w.strip(",.'") for w in m.group(1).split(",")[0].split()]
        caps = [w for w in words if NAME_TOKEN.fullmatch(w) and w not in STOP_SUBJECT]
        known = [w for w in caps if w in (names or ())]
        if known or caps:
            out[(known or caps)[0]].append((n, cls))
    return out


def client_class_lines(path):
    """Another system's own class call in the log ('[Legacy]: Curing against Bard (Salisa).'): name -> [(row, class)]."""
    out = collections.defaultdict(list)
    for n, row in enumerate(read_text(path).split("\n"), 1):
        m = re.match(r"^\[\w+\]: Curing against (\w+) \((\w+)\)", row)
        if m and m.group(1) in ALL_CLASSES:
            out[m.group(2)].append((n, m.group(1)))
    return out


# Inside a line, a name acts when a present-tense verb follows ("Salisa steps") or he owns what acts ("Atalkez's
# guardian angel casts"). His body part or his defence is where OUR attack lands ("the side of Agathon's head").
VICTIM_PART = (r"(?:head|body|face|legs?|arms?|torso|chest|skin|shields?|aura|eyes?|flesh|mind|neck|back|hands?|feet|"
               r"foot|throat|gut|stomach|ribs|knees?|shoulders?|spine|soul|blood|wounds?|defen[cs]es|attack|parry)\b")
INNER_ACT = re.compile(r"'s (?!%s)|(?! (?:as|is|was|has|his|its|this|towards|across|across|less|unless|alas)\b) [a-z]{3,}s\b"
                       % VICTIM_PART)
# Chat and speech: a channel line "(Party): ...", says / tells / You tell, and an emote that quotes speech.
CHAT = re.compile(r'^\s*\([^()]{1,40}\):|\bsays?,|\btells you\b|^You tell\b|'
                  r'\b(?:says|asks|exclaims|whispers|yells|shouts|mutters|murmurs|replies|remarks|declares|cries|'
                  r'sings|growls|hisses|bellows|screams|laughs|sighs)\b[^"]{0,60}"')
SAPIENCE = re.compile(r"^--> ([A-Z][a-z]+): (.+)$")   # MIND SAPIENCE: the opponent's own typed command
ACTOR_BLOCK = re.compile(r"(?:\bat|\bto|\btowards|\bupon|\binto|\bagainst|\bby|\bfrom)\s$")


def actor_of(text, names):
    """The player who acts in a line: the first known name followed by 's or a lower-case word, within 100 columns,
    not the object of at/to/by/... A line we act in opens with You/Your and has no other actor."""
    if text.startswith(("You ", "Your ", "You'", "You,")):
        return None
    best = None
    for name in names:
        for m in re.finditer(r"\b%s(?='s\b| [a-z])" % re.escape(name), text[:100]):
            if ACTOR_BLOCK.search(text[: m.start()]):
                continue
            if text[: m.start()].endswith("of ") and not text[m.end():].startswith("'s"):
                continue
            # Inside the line the name acts only as a possessive or before a present-tense verb ("Salisa steps",
            # "Haeron comes"); "afflicting Haeron with" makes him the object.
            if m.start() > 0 and not INNER_ACT.match(text[m.end():]):
                continue
            if best is None or m.start() < best[0]:
                best = (m.start(), name)
            break
    return best[1] if best else None


def normalise(text, actor, names):
    """Placeholders for names and numbers, for grouping: the actor is <A>, another player <P>, a denizen object
    (at/upon/into/on a|an|the ...) <D>."""
    out = re.sub(r"\b%s\b" % re.escape(actor), "<A>", text) if actor else text
    for n in sorted(names, key=len, reverse=True):
        if n != actor:
            out = re.sub(r"\b%s\b" % re.escape(n), "<P>", out)
    out = re.sub(r"\b(at|upon|into|on|onto|towards|to) (?:a|an|the) (?!ground\b|air\b|floor\b)[a-z' -]{3,40}?(?=[.,!;]|$)",
                 r"\1 <D>", out)
    out = re.sub(r"\d+(?:\.\d+)?", "<N>", out)
    return out


# --------------------------------------------------------------------------------------------------------------
# ONE LOG
# --------------------------------------------------------------------------------------------------------------

FILE_CLASS = {"infernal-dwc": "Infernal", "infernal": "Infernal", "runewarden-snb": "Runewarden",
              "shikudo": "Monk", "tekura": "Monk", "monk": "Monk"}


def filename_claims(stem):
    """<date>_<logger>_<ours>-vs-<theirs>_<result>_<id>: the logger's name and both classes, where they are classes."""
    parts = stem.split("_")
    logger, ours, theirs = None, None, None
    for i, p in enumerate(parts):
        if "-vs-" in p:
            a, b = p.split("-vs-", 1)
            ours, theirs = norm_class(a), norm_class(b)
            if i >= 2 and parts[i - 1] not in ("unknown",) and not re.match(r"^\d", parts[i - 1]):
                logger = parts[i - 1].capitalize()
    return logger, ours, theirs


def norm_class(word):
    if not word:
        return None
    w = word.lower()
    if w in FILE_CLASS:
        return FILE_CLASS[w]
    for cls in ALL_CLASSES:
        if w == cls.lower() or w.startswith(cls.lower() + "-"):
            return cls
    alias = ALIASES.get(word.capitalize())
    return alias[0] if alias and len(alias) == 1 else None


def infer(actor_lines, stated, client):
    """Combine the votes of one actor's graded lines. -> dict(class, confidence, votes, decisive, why)."""
    votes = collections.Counter()
    med_origins = collections.defaultdict(set)
    med_weight = collections.Counter()
    med_lines = collections.Counter()
    high = collections.Counter()
    for rec in actor_lines:
        g = rec["grade"]
        if g not in WEIGHT:
            continue
        classes = sorted({c for cd in rec["cands"] for c in cd["classes"]})
        if not classes:
            continue
        for c in classes:
            votes[c] += WEIGHT[g] / len(classes)
            if g == "MEDIUM":
                med_weight[c] += WEIGHT[g] / len(classes)
                med_lines[c] += 1 if len(classes) == 1 else 0
                med_origins[c].update(cd["origin"] for cd in rec["cands"] if cd["tier"] in ("CAPTURED", "SOURCE"))
            if g == "HIGH":
                high[c] += 1
    # A better grade outranks any number of worse ones: HIGH lines first, then MEDIUM weight, then all votes.
    ranked = sorted(votes.items(), key=lambda kv: (-high[kv[0]], -med_weight[kv[0]], -kv[1], kv[0]))
    result = {"class": None, "confidence": "UNKNOWN", "votes": {k: round(v, 2) for k, v in ranked[:6]},
              "why": "no graded line", "decisive": []}
    if stated:
        # The table holds at its own time: take the row at or before the middle of his lines (Aegoth is Magi, then
        # Apostate, then Shaman in Ab~4gsWF, rows 151, 772, 915).
        acts = sorted(r["row"] for r in actor_lines) or [0]
        mid = acts[len(acts) // 2]
        before = [s_ for s_ in stated if s_[0] <= mid]
        row, cls = before[-1] if before else stated[0]
        changes = sorted({c for _, c in stated})
        why = "STATED: the game's citizens table, row %d" % row
        if len(changes) > 1:
            why += "; his class CHANGES in this log: %s" % ", ".join("%s@%d" % (c, r) for r, c in stated)
        result.update({"class": cls, "confidence": "HIGH", "why": why,
                       "decisive": [{"row": r, "grade": "STATED", "ability": "(citizens table)", "class": c}
                                    for r, c in stated[:3]]})
    elif ranked:
        # A weighted vote with a floor. A class is HIGH only with 2+ HIGH lines, or 1 HIGH line and agreeing MEDIUM
        # lines. A lone HIGH line against 3+ MEDIUM lines of another class is a CONFLICT, not a win.
        def score(c):
            return WEIGHT["HIGH"] * high[c] + med_weight[c]
        ranked = sorted(votes.items(), key=lambda kv: (-score(kv[0]), -kv[1], kv[0]))
        strong = [c for c, _ in ranked if high[c] >= 2 or (high[c] >= 1 and med_lines[c] >= 1)]
        lone = [c for c, _ in ranked if high[c] == 1 and med_lines[c] == 0]
        total_med = sum(med_weight.values())
        top = ranked[0][0]
        if len(strong) > 1:
            top, conf = "%s|%s" % (strong[0], strong[1]), "CONFLICT"
            why = "HIGH lines for two classes: %s" % ", ".join("%s %d" % (c, high[c]) for c in strong[:2])
        elif strong:
            top, conf = strong[0], "HIGH"
            why = "%d HIGH lines, %d agreeing MEDIUM lines" % (high[top], med_lines[top])
            rival = [c for c, _ in ranked if c != top and med_lines[c] >= 3]
            if rival:
                why += "; against %d MEDIUM lines for %s" % (med_lines[rival[0]], rival[0])
        elif lone:
            rival = [c for c, _ in ranked if c != lone[0] and med_lines[c] >= 3]
            if rival:
                top, conf = "%s|%s" % (lone[0], rival[0]), "CONFLICT"
                why = "1 HIGH line for %s against %d MEDIUM lines for %s" % (lone[0], med_lines[rival[0]], rival[0])
            else:
                top, conf = lone[0], "MEDIUM"
                why = "1 HIGH line and nothing agreeing: under the floor for HIGH"
        else:
            top = max(ranked, key=lambda kv: (med_weight[kv[0]], kv[1], kv[0]))[0] if total_med else ranked[0][0]
            if med_weight[top] and len(med_origins[top]) >= 2 and med_weight[top] >= 0.8 * total_med:
                conf, why = "MEDIUM", "%d distinct CAPTURED patterns, %d%% of MEDIUM weight" % (
                    len(med_origins[top]), round(100 * med_weight[top] / total_med))
            else:
                conf = "LOW"
                why = ("one CAPTURED pattern" if len(med_origins[top]) == 1 else
                       "contested MEDIUM votes" if med_weight[top] else "only LOW (name or wiki) matches")
            if (conf == "LOW" and not total_med and len(ranked) > 1 and ranked[1][1] == ranked[0][1]):
                top = "%s|%s" % (ranked[0][0], ranked[1][0])
        result.update({"class": top, "confidence": conf, "why": why,
                       "votes": {k: round(v, 2) for k, v in ranked[:6]}})
        first = top.split("|")[0]
        best = sorted((r for r in actor_lines if r["grade"] in WEIGHT and any(
            first in cd["classes"] for cd in r["cands"])),
            key=lambda r: (GRADES.index(r["grade"]), r["row"]))
        picked, seen = [], set()
        for r in best:
            key = r["cands"][0]["origin"]
            if key in seen:
                continue
            seen.add(key)
            picked.append({"row": r["row"], "grade": r["grade"], "ability": r["cands"][0]["ability"], "origin": key})
            if len(picked) == 3:
                break
        result["decisive"] = picked
    if client:
        result["client_call"] = [{"row": r, "class": c} for r, c in client[:3]]
    return result


def verdict(claimed, inferred):
    if not claimed:
        return None
    cls, conf = inferred["class"], inferred["confidence"]
    if not cls:
        return "UNSUPPORTED"
    agrees = claimed in cls.split("|")
    if conf == "CONFLICT":
        return "CONTESTED"
    if agrees:
        return "AGREE" if conf in ("HIGH", "MEDIUM") else "AGREE-LOW"
    return "CONFLICT" if conf in ("HIGH", "MEDIUM") else "DISAGREE-LOW"


def map_log(path, index, name=None):
    """The attack map of one log, as a JSON-ready dict."""
    name = name or os.path.basename(path)
    stem = os.path.splitext(name)[0]
    meta, lines = read_log(path)
    logger, ours_cls, theirs_cls = (None, None, None) if meta["ours"] else filename_claims(stem)
    names = player_names(lines, logger)
    stated = stated_classes(lines, names)
    client = client_class_lines(path)
    recs, counts, generic, chat = [], collections.Counter(), 0, 0
    per_actor = collections.defaultdict(list)
    on_us = collections.Counter()
    for row, raw in enumerate(read_text(path).split("\n"), 1):
        m = SAPIENCE.match(raw)
        if not m:
            continue
        actor, cmd = m.group(1), m.group(2).strip()
        grade, cd = index.command(cmd)
        if grade == "generic":
            generic += 1
            continue
        counts[grade] += 1
        rec = {"row": row, "actor": actor, "grade": grade, "cands": cd, "text": "SAPIENCE: " + cmd,
               "norm": "SAPIENCE: " + normalise(cmd, actor, names)}
        recs.append(rec)
        per_actor[actor].append(rec)
    for row, text in lines:
        if CHAT.search(text):
            chat += 1          # other players' words: never graded, never stored (the maintainer's chat rule)
            continue
        actor = actor_of(text, names)
        if not actor:
            continue
        norm = normalise(text, actor, names)
        if GENERIC.search(norm):
            generic += 1
            continue
        grade, cd = index.match(text, actor)
        counts[grade] += 1
        rec = {"row": row, "actor": actor, "grade": grade, "cands": cd, "text": text, "norm": norm}
        recs.append(rec)
        per_actor[actor].append(rec)
        if re.search(r"\byou(r)?\b", text, re.I):
            on_us[actor] += 1
    main = max(sorted(on_us), key=lambda a: on_us[a]) if on_us else None
    actors = []
    for actor in sorted(per_actor, key=lambda a: (-len(per_actor[a]), a)):
        al = per_actor[actor]
        inf = infer(al, stated.get(actor), client.get(actor))
        claims = []
        if meta["ours"] and actor == meta["opponent"] and meta["attacked_by"]:
            claims.append({"source": "our recorder's header ('attacked by')", "class": norm_class(meta["attacked_by"])})
        if not meta["ours"] and actor == main and theirs_cls:
            claims.append({"source": "file name (the opponent's class)", "class": theirs_cls})
        for c in claims:
            c["verdict"] = verdict(c["class"], inf)
        c = collections.Counter(r["grade"] for r in al)
        actors.append({"name": actor, "lines": len(al), "on_us": on_us[actor],
                       "counts": {g: c[g] for g in GRADES}, "inferred": inf, "claims": claims})
    logger_check = None
    if logger and ours_cls and stated.get(logger):
        seen = sorted({c for _, c in stated[logger]})
        logger_check = {"name": logger, "file_class": ours_cls, "table": [{"row": r, "class": c} for r, c in stated[logger]],
                        "verdict": "AGREE" if ours_cls in seen else "CONFLICT"}
    # The text groups the UNKNOWN lines here, in memory only: the output names rows, never words.
    unknown = collections.defaultdict(list)
    for r in recs:
        if r["grade"] == "UNKNOWN":
            unknown[r["norm"][:140]].append(r["row"])
    return {
        "generator": "tools/kb_attack_map.py",
        "log": name,
        "sha1": hashlib.sha1(read_text(path).encode("utf-8")).hexdigest(),
        "logger": logger,
        "counts": {**{g: counts[g] for g in GRADES}, "generic": generic, "chat": chat},
        "main_attacker": main,
        "logger_check": logger_check,
        "stated": {n: [{"row": r, "class": c} for r, c in rows] for n, rows in sorted(stated.items())},
        "actors": actors,
        "top_unknown": [{"count": len(rows), "rows": rows[:6]}
                        for _, rows in sorted(unknown.items(), key=lambda kv: (-len(kv[1]), kv[1][0]))[:8]],
        "lines": [[r["row"], r["actor"], r["grade"],
                   ["%s %s/%s" % (cd["tier"], "+".join(cd["classes"]), cd["ability"]) for cd in r["cands"][:3]]]
                  for r in recs],
    }


# --------------------------------------------------------------------------------------------------------------
# ALL LOGS, README, CHECK
# --------------------------------------------------------------------------------------------------------------


def log_paths():
    return sorted(glob.glob(os.path.join(LOGS, "*.txt"))) + sorted(glob.glob(os.path.join(LOGS, "ours", "*.log")))


def out_name(path):
    stem = os.path.splitext(os.path.basename(path))[0]
    return ("ours_" if os.path.basename(os.path.dirname(path)) == "ours" else "") + stem + ".json"


def dump(obj):
    """Indented JSON, but one graded line per row, so a diff shows the lines that changed."""
    head = dict(obj)
    lines = head.pop("lines", None)
    text = json.dumps(head, indent=1, sort_keys=True, ensure_ascii=False)
    if lines is None:
        return text + "\n"
    body = ",\n".join("  " + json.dumps(l, ensure_ascii=False) for l in lines)
    return text[:-2] + ',\n "lines": [\n' + body + ("\n" if body else "") + " ]\n}\n"


def cell(text):
    return text.replace("|", "\\|").replace("\n", " ")


def readme(maps, index):
    total = collections.Counter()
    for m in maps.values():
        total.update({g: m["counts"].get(g, 0) for g in GRADES + ("generic", "chat")})
    graded = sum(total[g] for g in GRADES)
    demoted = sorted({(e["origin"], "+".join(e["classes"]), e["demoted"]) for e in index.captured if e.get("demoted")})
    ambiguous = ambiguous_commands(index.commands)
    out = ["<!-- GENERATED by tools/kb_attack_map.py. Do not edit: change the tool or its inputs and run it. -->", "",
           "# Attack map: each line where another player acts, mapped to the ability we believe it is", "",
           "The maintainer, 2026-12-16: map each attack to what we believe the class ability is, with a confidence, "
           "because a wrong map harms the offense. The grades and the class rule are in the tool's docstring "
           "(`tools/kb_attack_map.py`). Who may read this: `.claude/projects/opponent-model/README.md`, section "
           "Attack map grades.", "",
           "**No words of a log are kept here**: a line is its log, its row, its grade, the ability and the class. "
           "Chat (channel lines, says, tells, quoted emotes) is skipped before grading and only counted. Read a "
           "row in its log under `kb/raw/logs/`.", "",
           "## The index", "",
           "| Tier | Entries | Grade it gives |", "|---|---|---|",
           "| SOURCE (game message text) | %d | HIGH, or MEDIUM when shared in one class |" % len(index.source),
           "| SOURCE (ABADMIN syntax heads, for MIND SAPIENCE commands) | %d heads | HIGH for one record of one class "
           "on its full head; MEDIUM for one class; LOW for several |" % len(index.commands),
           "| CAPTURED (our trigger patterns that name a class) | %d patterns in %d files | MEDIUM (LOW when the "
           "patterns that match name several classes, or the pattern is demoted) |" % (
               index.census["patterns"], index.census["files"]),
           "| NAME (ABADMIN ability name as a word) and WIKI (abilities.json name) | %d words | LOW |" % len(index.names),
           "",
           "**No message text exists today.** The fields of the %d records in `kb/raw/abadmin/` are: %s. None holds the "
           "message an attacker, a target or the room sees, so a game LINE is never HIGH. HIGH comes from MIND "
           "SAPIENCE commands and the citizens table. The tool reads a field named like `Attacker message:` when one "
           "appears." % (
               len(kb_abadmin.newest_files(P_ABADMIN)),
               ", ".join("%s (%d)" % kv for kv in sorted(index.fields.items(), key=lambda kv: (-kv[1], kv[0]))[:12])),
           "",
           "Skipped trigger patterns: %s." % (", ".join("%s %d" % (k, v) for k, v in sorted(index.census.items())
                                                       if k.startswith("skipped")) or "none"), "",
           "**Demoted class patterns** (they match a line that does not prove the class; their lines are LOW, class "
           "only):", ""]
    out += ["- `%s`, class %s: %s" % row for row in demoted] or ["- none"]
    out += ["", "**Command heads that name 2+ ability records** (never HIGH): %s." % (
        "; ".join("%s = %s" % (k, ", ".join("%s (%s)" % r for r in recs)) for k, recs in ambiguous) or "none"), "",
           "## Coverage over all logs", "",
           "| HIGH | MEDIUM | LOW | UNKNOWN | graded lines | generic (not graded) | chat (skipped) |",
           "|---|---|---|---|---|---|---|",
           "| %d | %d | %d | %d | %d | %d | %d |" % (total["HIGH"], total["MEDIUM"], total["LOW"], total["UNKNOWN"],
                                                   graded, total["generic"], total["chat"]), "",
           "## Per log: the actors with the most lines", "",
           "Counts are H/M/L/U. Confidence CONFLICT: HIGH lines for two classes, or one HIGH line against 3+ MEDIUM "
           "lines of another class. A claim is the class the file name or our recorder's header gives; its verdict "
           "is AGREE, AGREE-LOW (only LOW lines support it), DISAGREE-LOW, CONFLICT (a HIGH or MEDIUM inference "
           "says another class), CONTESTED (the log itself is a CONFLICT) or UNSUPPORTED.", "",
           "| Log | Actor | Lines | H/M/L/U | Inferred class | Confidence | Why | Claim | Verdict |",
           "|---|---|---|---|---|---|---|---|---|"]
    conflicts = []
    by_name = collections.defaultdict(list)
    for fname in sorted(maps):
        m = maps[fname]
        for a in m["actors"][:4]:
            inf = a["inferred"]
            claim = "; ".join("%s (%s)" % (c["class"], c["source"].split(" (")[0]) for c in a["claims"]) or ""
            verd = "; ".join(c["verdict"] for c in a["claims"]) or ""
            c = a["counts"]
            out.append("| %s | %s | %d | %d/%d/%d/%d | %s | %s | %s | %s | %s |" % (
                cell(m["log"]), a["name"], a["lines"], c["HIGH"], c["MEDIUM"], c["LOW"], c["UNKNOWN"],
                inf["class"] or "-", inf["confidence"], cell(inf["why"]), cell(claim), verd))
        acting = {a["name"] for a in m["actors"]}
        for n, rows in m["stated"].items():
            if n not in acting:
                by_name[n].append((m["log"], rows[-1]["class"], "STATED", 0))
        for a in m["actors"]:
            if a["inferred"]["class"]:
                by_name[a["name"]].append((m["log"], a["inferred"]["class"], a["inferred"]["confidence"], a["lines"]))
            for c in a["claims"]:
                if c["verdict"] in ("CONFLICT", "CONTESTED", "DISAGREE-LOW", "UNSUPPORTED"):
                    conflicts.append((m["log"], a["name"], c["class"], c["source"], a["inferred"]["class"],
                                      a["inferred"]["confidence"], c["verdict"]))
        if m["logger_check"] and m["logger_check"]["verdict"] != "AGREE":
            lc = m["logger_check"]
            conflicts.append((m["log"], lc["name"] + " (logger)", lc["file_class"], "file name",
                              "/".join(sorted({t["class"] for t in lc["table"]})), "STATED", "CONFLICT"))
    out += ["", "## Claims the map does not support", "",
            "| Log | Actor | Claimed | By | Inferred | Confidence | Verdict |", "|---|---|---|---|---|---|---|"]
    out += ["| %s | %s | %s | %s | %s | %s | %s |" % tuple(cell(str(x)) for x in row) for row in sorted(conflicts)]
    if not conflicts:
        out.append("| none | | | | | | |")
    out += ["", "## Per name across logs (a class holds for one log: players change class)", "",
            "| Name | Log: class (confidence, lines) |", "|---|---|"]
    for name in sorted(by_name):
        rows = by_name[name]
        if sum(r[3] for r in rows) < 5 and not any(r[2] in ("STATED", "HIGH") for r in rows):
            continue
        out.append("| %s | %s |" % (name, "; ".join("%s: %s (%s, %d)" % (cell(r[0]), r[1], r[2], r[3])
                                                       for r in sorted(rows))))
    out += ["", "## The most common UNKNOWN lines per log", "",
            "Rows of the log that read the same once names, denizens and numbers are set aside (the first rows of "
            "each group).", ""]
    for fname in sorted(maps):
        m = maps[fname]
        if not m["top_unknown"]:
            continue
        out.append("- **%s**: %s" % (m["log"], "; ".join("%d x rows %s" % (u["count"], ", ".join(map(str, u["rows"])))
                                                         for u in m["top_unknown"][:5])))
    return "\n".join(out) + "\n"


def build_all(index=None, paths=None):
    index = index or Index()
    maps = {}
    for p in paths or log_paths():
        maps[out_name(p)] = map_log(p, index)
    files = {name: dump(m) for name, m in maps.items()}
    files["README.md"] = readme(maps, index)
    return files, maps


def write(files, out=OUT):
    os.makedirs(out, exist_ok=True)
    for name, text in files.items():
        with open(os.path.join(out, name), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    for old in glob.glob(os.path.join(out, "*.json")):
        if os.path.basename(old) not in files:
            os.remove(old)


def check(files, out=OUT):
    bad = []
    for name, text in sorted(files.items()):
        path = os.path.join(out, name)
        if not os.path.exists(path):
            bad.append("missing: %s" % rel(path))
        elif read_text(path) != text:
            bad.append("stale: %s" % rel(path))
    for old in sorted(glob.glob(os.path.join(out, "*.json"))):
        if os.path.basename(old) not in files:
            bad.append("no log for: %s" % rel(old))
    return bad


# --------------------------------------------------------------------------------------------------------------
# FEEDBACK: documents that state a class or an ability the map does not support
# --------------------------------------------------------------------------------------------------------------

DOC_CLAIM = re.compile(r"\b([A-Z][a-z]{2,}) \((?:the )?([A-Z][a-z]+)(?:[ ,][^)]*)?\)")
BOLD_CLAIM = re.compile(r"\*\*([A-Z][a-z]{2,}):\*\* (?:a|an) ([A-Z][a-z]+)")
TABLE_LINE = re.compile(r"^\|\s*[`\"]([^`\"]{25,})[`\"]")
ABILITY_WORD = re.compile(r"\*\*([A-Z]{3,}(?: [A-Z]{3,})?)\*\*|\|\s*([A-Z]{4,})\s*\|")


def feedback(maps, index, doc_dirs=None, class_dir=P_CLASSPAGES):
    """-> list of (path:line, what the doc says, what the map says)."""
    out = []
    logs_by_id = {}
    for fname, m in maps.items():
        stem = os.path.splitext(m["log"])[0]
        logs_by_id[stem] = m
        fight_id = stem.rsplit("_", 1)[-1]
        # A paste id ("Sm5kTj7i", "c.iJVmpL"), never a word or a name ("Sentinel", "Mizik").
        if len(fight_id) >= 6 and re.search(r"[0-9.~-]|[a-z][A-Z]", fight_id) and not re.match(r"^\d+$", fight_id):
            logs_by_id[fight_id] = m
    docs = []
    for d in doc_dirs or P_FIGHTS:
        docs += sorted(glob.glob(os.path.join(d, "**", "*.md"), recursive=True))
    for path in docs:
        if os.path.normpath(OUT) in os.path.normpath(path):
            continue
        text = read_text(path)
        stem = os.path.splitext(os.path.basename(path))[0]
        own = list({m["log"]: m for key, m in logs_by_id.items() if key in stem}.values())
        for n, line in enumerate(text.split("\n"), 1):
            logs = list({m["log"]: m for key, m in logs_by_id.items() if key in line}.values()) or own
            for rx in (DOC_CLAIM, BOLD_CLAIM):
                for name, cls in rx.findall(line):
                    cls = norm_class(cls)
                    if not cls:
                        continue
                    found = [(m["log"], a) for m in logs for a in m["actors"] if a["name"] == name]
                    if not found:
                        continue
                    for logname, a in found:
                        v = verdict(cls, a["inferred"])
                        if v != "AGREE":
                            out.append(("%s:%d" % (rel(path), n), "%s is %s" % (name, cls),
                                        "%s: %s %s (%s) -> %s" % (logname, a["inferred"]["class"],
                                                                 a["inferred"]["confidence"], a["inferred"]["why"], v)))
    for path in sorted(glob.glob(os.path.join(class_dir, "*.md"))) + docs:
        for n, line in enumerate(read_text(path).split("\n"), 1):
            m = TABLE_LINE.match(line)
            if not m:
                continue
            ab = ABILITY_WORD.search(line[m.end():])
            if not ab:
                continue
            ability = (ab.group(1) or ab.group(2)).strip()
            sample = re.sub(r"<X>|<x>|<name>|<target>", "Zedd", m.group(1))
            sample = re.sub(r"<his>|<her>", "his", sample)
            sample = re.sub(r"<limb>", "left leg", sample)
            sample = re.sub(r"<[^>]+>", "a weapon", sample).replace("...", " ").strip()
            if "Zedd" not in sample:
                sample = "Zedd " + sample[0].lower() + sample[1:] if sample[:1].isupper() and not sample.startswith(
                    ("You", "Your", "The", "A ", "As ")) else sample
            if "Zedd" not in sample:
                continue
            grade, cd = index.match(sample, "Zedd")
            named = any(ability.split()[0].lower() in cd_["ability"].lower() for cd_ in cd)
            if grade in ("HIGH", "MEDIUM") and named:
                continue
            what = "%s %s" % (grade, ", ".join("%s/%s" % ("+".join(c["classes"]), c["ability"]) for c in cd[:2]) or "")
            out.append(("%s:%d" % (rel(path), n), "line -> %s" % ability,
                        "map: %s%s" % (what.strip(), "" if named else "; the ability is not named by the map")))
    return sorted(set(out))


# --------------------------------------------------------------------------------------------------------------


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="the outputs match the logs and the index")
    ap.add_argument("--log", action="append", help="map this log (any path) and print it; nothing is written")
    ap.add_argument("--feedback", action="store_true", help="list the docs the map contradicts or supports only at LOW")
    args = ap.parse_args(argv)
    index = Index()
    if args.log:
        for p in args.log:
            m = map_log(p, index)
            print("== %s  %s" % (m["log"], " ".join("%s %d" % (g, m["counts"][g]) for g in GRADES + ("generic",))))
            if m["logger_check"]:
                print("   logger %s" % json.dumps(m["logger_check"], ensure_ascii=False))
            for a in m["actors"][:6]:
                inf = a["inferred"]
                print("   %-12s %4d lines %s -> %s %s (%s) claims=%s client=%s" % (
                    a["name"], a["lines"], "/".join(str(a["counts"][g]) for g in GRADES), inf["class"],
                    inf["confidence"], inf["why"], [(c["class"], c["verdict"]) for c in a["claims"]],
                    inf.get("client_call")))
                for d in inf["decisive"]:
                    print("      %s %s %s %s" % (d["row"], d["grade"], d.get("origin", ""), d.get("ability", "")))
        return 0
    files, maps = build_all(index)
    if args.feedback:
        for where, says, finds in feedback(maps, index):
            print("%s | %s | %s" % (where, says, finds))
        return 0
    if args.check:
        bad = check(files)
        for b in bad:
            print(b)
        if bad:
            print("FAIL: run `python tools/kb_attack_map.py` and commit kb/combat/attack-map/ "
                  "(a new log, a changed log or a changed trigger pattern changes the map)")
            return 1
        print("attack map: %d logs, all current" % (len(files) - 1))
        return 0
    write(files)
    total = collections.Counter()
    for m in maps.values():
        total.update(m["counts"])
    print("wrote %d logs + README.md to %s: %s" % (len(maps), rel(OUT),
                                                  " ".join("%s %d" % (g, total[g]) for g in GRADES + ("generic",))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
