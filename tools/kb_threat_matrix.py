#!/usr/bin/env python3
"""Class threat matrix: what each class (and each spec) can do to us, generated from kb.

    python -B tools/kb_threat_matrix.py            # write kb/classes/threat-matrix.json and .md
    python -B tools/kb_threat_matrix.py --check    # fail on a missing class row, a row with no
                                                   # afflictions column, or stale files

Step 1 of the adaptive PvP plan (docs/plans/class-threat-matrix.md). Nothing in the package reads
it yet. One row per class, plus one row per spec where the class has specs (knight weapon styles,
Monk Tekura/Shikudo, Bard Sagas/Woe, Alchemist Formulation/Sublimation); the class row is then the
union of its specs, for a fight where the spec is not known yet. Row keys are what
`classDetect.setAttackerClass` and `classDetect.state.attackerSpec` hold
(`levi_scripts/class_detect/001_Class_Detect_Engine.lua`, `determine_class/*`): "Runewarden",
"Runewarden/DWC", "Monk/Shikudo"; `lookup` maps the code's other names ("Shikudo") to a row.

Sources, and the grade each value carries:
  * the class -> skill list: `tools/kb_wiki_skills.py` CLASSES (the wiki's class pages). The Lords'
    skills are not there: they come from the cure ability that `kb/afflictions/class-cures.md` names
    and the ABADMIN record that holds it (INFERRED).
  * ABADMIN records, `kb/raw/abadmin/` through `tools/kb_abadmin.py` (SOURCE: the game's record; it
    wins over the wiki). The wiki, `kb/classes/abilities.json`, only for an ability with no record
    (WIKI). A wiki affliction name that the record's text lacks is kept as NAMED, so it never lands
    in "ignore".
  * venoms: `.claude/databases/venoms.yaml` (venom -> affliction; its own source per venom), and the
    ENVENOM / BITE / quiver records that let a class deliver them.
  * cures of each affliction: `kb/afflictions/afflictions.json` (AFFLICTION SHOW).
  * locks: `.claude/classes/lock_types.md`. Kill routes: `.claude/classes/<class>.md` (DOSSIER).
  * the class's own cures: `kb/afflictions/class-cures.md`.
  * `kill_limbs`: the limbs the class's KILL needs, in order, from the hand-kept table
    `kb/classes/kill-limbs.json` (one source and one confidence per kill). A class with no row there gets
    "unknown"; a class row is its own rows plus its specs'. A table key that is not a matrix row fails `--check`.
  * evidence: the logs in `kb/raw/logs/` and the write-ups in `kb/combat/fights/`, by file name, and
    every log path a dossier cites.

How an ability's text becomes an affliction (`classify`): each affliction word in a sentence of the
record's text (its key, or a word form in FORMS) is GIVES when the nearest verb before it is a giving
verb (afflict, cause, deliver ...), CURES when it is a curing verb, CONDITION when a copula or "if /
while / unless" leads to it, and NAMED otherwise. Only GIVES and venoms feed "raise_cure"; every
kind keeps an affliction out of "ignore". A value no source backs is the string "unknown". A source
names a file and a key or heading in it, not a line number, so an edit elsewhere in the file does not
make the matrix stale.
"""
import argparse
import glob
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

P_ABADMIN_DIR = "kb/raw/abadmin"
P_WIKI = "kb/classes/abilities.json"
P_AFFS = "kb/afflictions/afflictions.json"
P_VENOMS = ".claude/databases/venoms.yaml"
P_LOCKS = ".claude/classes/lock_types.md"
P_CLASS_CURES = "kb/afflictions/class-cures.md"
P_DOSSIERS = ".claude/classes"
P_FIGHTS = "kb/combat/fights"
P_LOGS = "kb/raw/logs"
P_DETECT = "src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua"
P_CLASSES = "tools/kb_wiki_skills.py"
P_HELP_WEAPONRY = "kb/raw/help/9.28_weaponry.txt"
P_KILL_LIMBS = "kb/classes/kill-limbs.json"
OUT_JSON = "kb/classes/threat-matrix.json"
OUT_MD = "kb/classes/threat-matrix.md"
OUT_LUA = "src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/003_Threat_Rows.lua"

KNIGHTS = ("Infernal", "Paladin", "Runewarden", "Unnamable")
# ABADMIN `Skill specialisation` of Weaponmastery -> the spec name the class-grab triggers set
# (determine_class/011 DWC, 028 2H, 029 SnB, 030 DWB).
KNIGHT_SPECS = {"knight_dualcutting": "DWC", "knight_dualblunt": "DWB", "knight_twohanded": "2H", "knight_snb": "SnB"}
# Classes whose specs are a choice of skill (kb_wiki_skills.NOTES): spec -> the skill it drops.
SKILL_SPECS = {
    "Monk": {"Tekura": "Shikudo", "Shikudo": "Tekura"},
    "Bard": {"Sagas": "Woe", "Woe": "Sagas"},
    "Alchemist": {"Formulation": "Sublimation", "Sublimation": "Formulation"},
}
# A specialisation that is a class restriction, not a spec (the record serves two classes).
RESTRICT = {"meta_druid": ("Druid", None), "meta_sentinel": ("Sentinel", None), "jester_tarot": ("Jester", None),
            "occultist_tarot": ("Occultist", None), "devo_priest": ("Priest", None), "devo_paladin": ("Paladin", None),
            "groves_druid_org": ("Druid", None), "tekura_monk": ("Monk", "Tekura")}
# The Elemental Lords and the Dragon have no wiki class page. Their skill: the one whose ABADMIN
# record holds the class cure that class-cures.md names (Susurration 2616, Slough 2553, Purify 2580,
# Eruption 2536); Dragoncraft for the Dragon (class-cures.md: Dragonheal (Dragoncraft)).
EXTRA_CLASSES = {
    "Airlord": (["Duress"], "kb/afflictions/class-cures.md (Air Lord: Susurration) + kb/raw/abadmin/duress_susurration_2616.txt"),
    "Firelord": (["Ignition"], "kb/afflictions/class-cures.md (Fire Lord: Slough) + kb/raw/abadmin/ignition_slough_2553.txt"),
    "Waterlord": (["Pervasion"], "kb/afflictions/class-cures.md (Water Lord: Purify) + kb/raw/abadmin/pervasion_purify_2580.txt"),
    "Earthlord": (["Sculpting"], "kb/afflictions/class-cures.md (Earth Lord: Eruption) + kb/raw/abadmin/sculpting_eruption_2536.txt"),
    "Dragon": (["Dragoncraft"], "kb/afflictions/class-cures.md (Dragon: Dragonheal (Dragoncraft))"),
}
# Battlerage records usable on adventurers count for their class (Attainment, br_<class>).
BR_CLASS = {"br_air_lord": "Airlord", "br_earth_lord": "Earthlord", "br_fire_lord": "Firelord",
            "br_water_lord": "Waterlord"}
CODE_ALIASES = {"Shikudo": "Monk/Shikudo",  # determine_class/006 sets the class "Shikudo"
                "Tekura": "Monk/Tekura"}    # older ataxiaNDB records (classDetect.SPEC_PARENT)

LIMBS = ("head", "torso", "left leg", "right leg", "left arm", "right arm")
LIMB_AFF = re.compile(r"^(broken|damaged|mangled|numbed)(left|right)?(arm|leg|head)$")

# Everyday words that are also affliction keys (kb_wiki_skills.py keeps the same list out).
NOT_AFF_WORDS = {"silver", "bound", "justice", "horror", "corruption", "revealed", "betrayal", "hatred",
                 "condemned", "guilt", "tension", "pressure", "isolation", "penitence", "convergence",
                 "inquisition", "enlightenment", "succumbed", "reeling", "cremated", "petrified", "hindered",
                 "latched", "diminished", "lovers", "peace", "generosity", "indifference", "sleeping"}
# Word forms in ability text -> affliction key.
FORMS = {
    "paralyse": "paralysis", "paralyses": "paralysis", "paralysed": "paralysis", "paralysing": "paralysis",
    "paralyze": "paralysis", "paralyzed": "paralysis", "paralyzing": "paralysis",
    "nauseous": "nausea", "nauseate": "nausea", "nauseated": "nausea", "nauseates": "nausea",
    "clumsy": "clumsiness", "weary": "weariness", "asthmatic": "asthma", "anorexic": "anorexia",
    "confused": "confusion", "confuse": "confusion", "confuses": "confusion", "stupid": "stupidity",
    "lethargic": "lethargy", "reckless": "recklessness", "dizzy": "dizziness", "blinded": "blindness",
    "blinds": "blindness", "deaf": "deafness", "deafen": "deafness", "deafened": "deafness",
    "deafens": "deafness", "hallucinate": "hallucinations", "hallucination": "hallucinations",
    "impale": "impaled", "impales": "impaled", "impaling": "impaled", "transfix": "transfixation",
    "transfixed": "transfixation", "transfixes": "transfixation", "entangle": "entangled",
    "entangles": "entangled", "entangling": "entangled", "asleep": "sleeping", "haemophiliac": "haemophilia",
    "paranoid": "paranoia", "impatient": "impatience", "epileptic": "epilepsy",
    "skull fractures": "skullfractures", "cracked ribs": "crackedribs", "wrist fractures": "wristfractures",
    "skull fracture": "skullfractures", "wrist fracture": "wristfractures",
    "fracture their skull": "skullfractures", "fracture their wrist": "wristfractures",
    "crack their wrist": "wristfractures", "crack their ribs": "crackedribs", "crack the ribs": "crackedribs",
    "torn tendons": "torntendons", "mana leech": "manaleech", "health leech": "healthleech",
    "to sleep": "sleeping", "off of their feet": "prone", "off their feet": "prone",
    "knocked to the ground": "prone", "silences": "silenced", "silencing": "silenced",
    "frighten": "fear", "frightens": "fear", "frightened": "fear", "terrify": "fear", "terrifies": "fear",
    "terrified": "fear", "stupefy": "stupidity", "stupefies": "stupidity", "addict": "addiction",
    "addicts": "addiction", "webs": "webbed",
}
GIVE = re.compile(r"\b(afflict\w*|inflict\w*|give|gives|giving|given|caus\w*|deliver\w*|induc\w*|impart\w*|"
                  r"bestow\w*|instil\w*|infect\w*|leave|leaves|leaving|render\w*|knock\w*|sends?|sending|"
                  r"plung\w*|strike|strikes|striking|struck|subject\w*|stun(?:s|ned|ning)|break\w*|curse[sd]?|cursing|"
                  r"sicken\w*|make|makes|making|fill\w*|overwhelm\w*|plague\w*|ensnar\w*|stack\w*|spread\w*|"
                  r"envenom\w*|poison\w*|apply|applies|applying|attempt\w*|riddle\w*|"
                  r"tether\w*|drown\w*|choke\w*|crush\w*|put|puts|putting)\b", re.I)
CURE = re.compile(r"\b(cur(?:e|es|ed|ing)|heal(?:s|ed|ing|er)?|remov\w*|rid|purg\w*|cleans\w*|protect\w*|"
                  r"immun\w*|resist\w*|prevent\w*|ward(?:s|ed|ing)?|negat\w*|reliev\w*|recover\w*|shrug\w*|"
                  r"guard\w*|restor\w*|absorb\w*|free(?:s|d|ing)?|lessen\w*|eas(?:e|es|ed|ing))\b", re.I)
# A verb form of an affliction is itself the giving act ("Paralyse the nervous system of the victim").
VERB_FORMS = {"paralyse", "paralyses", "paralysing", "paralyze", "paralyzing", "nauseate", "nauseates", "confuse",
              "confuses", "deafen", "deafens", "blinds", "impale", "impales", "impaling", "transfix", "transfixes",
              "entangle", "entangles", "entangling", "silences", "silencing",
              "frighten", "frightens", "terrify", "terrifies", "stupefy", "stupefies", "addict", "addicts", "webs",
              "fracture their skull", "fracture their wrist", "crack their wrist", "crack their ribs",
              "crack the ribs"}
# A list of afflictions after a heading like "Available body afflictions:" is what the ability gives.
LIST_HEAD = re.compile(r"\b(afflictions?|diseases?|curses?|effects?|following|one of|either|random(?:ly)?|pick|choose|select)\b", re.I)
LIST_SEP = re.compile(r"^\s*(?:\(\*+\)|\*+)?\s*(?:,|/|and|or|,\s*and|,\s*or|,\s*then|then)\s*$", re.I)
COND = re.compile(r"\b(if|while|whilst|when|whenever|unless|already|requires?|requiring|providing|provided|"
                  r"against|until|whether|suffer\w*|afflicted by)\b", re.I)
# Not "become": "knocked to the ground and become lethargic" (Weaponmastery EXPEND 2101) is a give.
COPULA = {"is", "are", "be", "been", "being", "was", "were", "remain", "remains", "not"}
ADJ_FORMS = {"paralysed", "paralyzed", "confused", "blinded", "deaf", "deafened", "entangled", "impaled", "transfixed",
             "asleep", "prone", "clumsy", "weary", "dizzy", "stupid", "reckless", "lethargic", "anorexic", "asthmatic",
             "nauseous", "nauseated", "paranoid", "impatient", "webbed", "shivering", "silenced", "blind"}
KILL = re.compile(r"\b(instant(?:ly)? (?:death|kill\w*|slay\w*)|instakill\w*|kill(?:s|ing)? (?:your|the|a|an|them|him|her|their)\b|"
                  r"slay(?:s|ing)? (?:your|the|a|them)|(?:will|shall) die|execut\w*|decapitat\w*|behead\w*|"
                  r"devour\w*|vivisect\w*|disembowel\w*|annihilat\w*|destroy(?:s|ing)? (?:your|the|their) "
                  r"(?:target|victim|foe|opponent|enemy)|death)\b", re.I)
DEFENCE = {"rebounding": re.compile(r"\b(rebound\w*)\b", re.I),
           "shield": re.compile(r"\b(shield\w*|prismatic)\b", re.I),
           "parry": re.compile(r"\b(parr\w*)\b", re.I)}
STRIP = re.compile(r"\b(raz\w*|strip\w*|shatter\w*|break\w*|destroy\w*|remov\w*|pierc\w*|bypass\w*|through|"
                   r"ignor\w*|penetrat\w*|cannot be|unparr\w*|dispel\w*|tear\w*|rip\w*|negat\w*|circumvent\w*)\b", re.I)
LIMB_DAMAGE = re.compile(r"\b(break\w*|broke\w*|damag\w*|mangl\w*|crippl\w*|fractur\w*|crush\w*|shatter\w*|"
                         r"hamstring\w*|sever\w*|smash\w*|pulveris\w*|wound\w*|cripple\w*)\b", re.I)


def rel(p):
    return os.path.relpath(p, ROOT).replace("\\", "/")


def read(p):
    with open(os.path.join(ROOT, p), encoding="utf-8", errors="replace") as fh:
        return fh.read()


def offensive(target):
    """None/'none' is a default flag (kb/classes/shield.md: IMPULSE says none and targets a player)."""
    t = (target or "none").lower()
    if t in ("self", "denizens", "denizens and room"):
        return False
    return True


AIMS = re.compile(r"<(?:target|victim|person|player|adventurer|enemy|foe|who|name)|\bTARGET\b|\bAT\b|\bROOM\b", re.I)
AT_OTHERS = re.compile(r"\b(target|victim|opponent|foe|foes|enemy|enemies|adversary|adversaries|heathens?|anyone|"
                       r"everyone|others|those|blade|blow|blows|strike|weave|trap)\b|\bin the room\b", re.I)
AT_SELF = re.compile(r"\byourself\b|\byour (?:\w+ )?(?:body|form|mind|skin|blood|element)\b|\bupright\b", re.I)


def entry_offensive(e):
    """Whether an ability can act on someone else. The record's target field decides; `none` is a default
    (IMPULSE says none and targets a player, and passives such as Oppression TORTURE 2834 ride a blow), so a
    `none` ability is on the user only when its text speaks of the user ("yourself", "your body") and of no one
    else (Duress FORSAKE 2699, Spiritlore DAINA 1922). A stance (Extra info: Stance) is on the user: TwoArts
    ARASH (249)."""
    if not offensive(e["target"]):
        return False
    if any(str(x).lower().startswith("stance") for x in e.get("extra") or []):
        return False
    if (e["target"] or "none").lower() != "none" or AIMS.search(" ".join(e["syntax"])):
        return True
    return not (AT_SELF.search(e["text"]) and not AT_OTHERS.search(e["text"]))


def name_affs(e, key_re, affs):
    """Afflictions that the ability's NAME or SYNTAX names (Evileye IMPATIENCE 82: `STARE <target> IMPATIENCE`;
    Hypnosis DEMENTIA 1321 has no syntax). Placeholders like <affliction> are dropped first."""
    out = []
    for label, text in (("name", e["ability"]), ("syntax", " ".join(e["syntax"]))):
        text = re.sub(r"<[^>]*>", " ", text or "")
        for m in key_re.finditer(text):
            aff = canon(NAME_FORMS.get(m.group(1).lower(), m.group(1)), affs)
            if (aff, label) not in [(a, l) for a, l, _t in out]:
                out.append((aff, label, text.strip()))
    return out


def entry_affs(e, aff_re, key_re, affs):
    """[(aff, kind, sentence)] for one ability: its text (classify), then its name and syntax. An ability that
    cannot act on someone else gives nothing: its gives, names and conditions are `self`."""
    off = entry_offensive(e)
    out = []
    for aff, kind, sent in classify(e["text"], aff_re, affs):
        if not off and kind in ("gives", "named", "condition"):
            kind = "self"
        out.append((aff, kind, sent))
    for aff, label, text in name_affs(e, key_re, affs):
        out.append((aff, "gives" if off else "self", f"the ability's {label} names it: {text}"[:200]))
    return out


# ---------------------------------------------------------------------------- affliction words

# The noun "silence" is mostly scenery in a text ("the silence of the grave", "a silence vibration"); as an
# ability's name it is the affliction (Crystalism SILENCE 762).
NAME_FORMS = {"silence": "silenced"}


def key_regex(affs):
    """Every affliction key and word form, the everyday words too: in an ability's name or syntax a key is the
    affliction (Evileye PEACE, Tarot LOVERS 610)."""
    words = set(affs) | set(FORMS) | set(NAME_FORMS)
    alt = "|".join(sorted(map(re.escape, words), key=len, reverse=True))
    return re.compile(r"\b(" + alt + r")\b", re.I)


def aff_regex(affs):
    words = {k for k, v in affs.items() if not v.get("alias_of")} - NOT_AFF_WORDS
    words |= {k for k, v in affs.items() if v.get("alias_of")} - NOT_AFF_WORDS
    words |= set(FORMS)
    alt = "|".join(sorted(map(re.escape, words), key=len, reverse=True))
    return re.compile(r"\b(" + alt + r")\b", re.I)


def canon(word, affs):
    w = word.lower()
    w = FORMS.get(w, w)
    a = affs.get(w)
    if a and a.get("alias_of"):
        return a["alias_of"]
    return w


SENT = re.compile(r"(?<=[.!?;])\s+|\n\s*\n")


def _kind(sent, masked, m):
    """The kind of one affliction word: gives, cures, condition or named (see the module docstring)."""
    word = m.group(1).lower()
    before = masked[:m.start()]
    cut = max(before.rfind(","), before.rfind(":"))
    clause_start = cut + 1
    clause = before[clause_start:]
    verbs = [(clause_start + v.end(), "gives") for v in GIVE.finditer(clause)]
    verbs += [(clause_start + v.end(), "cures") for v in CURE.finditer(clause)]
    last_verb = max(verbs)[0] if verbs else -1
    conds = [clause_start + c.end() for c in COND.finditer(clause)]
    words_before = clause.split()[-3:]
    if re.search(r"\bany attempt\b", clause, re.I):  # Sagas JADEICON 3205: a hypothetical, not a give
        return "condition"
    # "entirely immune to lesser aeonic workings: attempts to bring down the curse of the Aeon ... shall fail"
    # (Charnel EMBRACE 2926): an immunity is a protection, never a give.
    if re.search(r"\bimmun\w*", sent, re.I):
        return "cures"
    # "Attune condition: your runeblade strikes a weary or lethargic target." (Runelore SLEIZAK, wiki): a heading
    # that names a need makes the rest of the sentence a need.
    if ":" in before and re.search(r"\b(condition|requires?|requirement|vulnerable)\b", before.rsplit(":", 1)[0], re.I):
        return "condition"
    if conds and conds[-1] > last_verb:
        return "condition"
    # "This requires they ... be afflicted with lethargy" (Runelore ISAZ 1144): a need, not a give.
    if conds and verbs and masked[:max(verbs)[0]].split()[-1].lower() in ("afflicted", "given"):
        return "condition"
    if word in ADJ_FORMS and any(w.lower() in COPULA for w in words_before):
        return "condition"
    if word in VERB_FORMS:
        return "cures" if verbs and max(verbs)[1] == "cures" else "gives"
    if verbs:
        return max(verbs)[1]
    # The verb may sit in an earlier clause of the sentence ("Cause your victim's body, with ..., to freeze").
    early = [(v.end(), "gives") for v in GIVE.finditer(before)] + [(v.end(), "cures") for v in CURE.finditer(before)]
    head = before.rstrip()
    if head.endswith(":"):
        pre = head[:-1]
        if LIST_HEAD.search(pre) and not CURE.search(pre):
            # "Having one of the following insanities:" (Occultism WHISPERINGMADNESS) is a need, not a give.
            return "condition" if re.search(r"\b(having|has|have|requires?|if|while|when)\b", pre, re.I) else "gives"
    if early:
        return max(early)[1]
    after = re.split(r"[,:]", masked[m.end():])[0]
    g, c = GIVE.search(after), CURE.search(after)
    if g and (not c or g.start() < c.start()):
        return "gives"
    if c:
        return "cures"
    return "named"


def classify(text, aff_re, affs):
    """[(affliction, kind, sentence)] for each affliction word in `text`. A word that continues a list
    ("paralysis, healthleech, and asthma") takes the kind of the word before it."""
    out = []
    for sent in SENT.split(text or ""):
        sent = " ".join(sent.split())
        masked = aff_re.sub(lambda x: "#" * len(x.group(0)), sent)
        prev = None
        for m in aff_re.finditer(sent):
            aff = canon(m.group(1), affs)
            if prev and LIST_SEP.match(sent[prev[0]:m.start()]):
                kind = prev[1]
            else:
                kind = _kind(sent, masked, m)
            prev = (m.end(), kind)
            out.append((aff, kind, sent[:200]))
    return out


def limbs_aimed(syntax, extra, text):
    s = " ".join(syntax or []).upper()
    got = set()
    if re.search(r"[<\[]LIMB", s) or re.search(r"\bLIMB\d?\b", s):
        got |= set(LIMBS)
    if "ARM" in re.sub(r"ARMOU?R|ARMS?\s*$", "", s) and ("LEFT" in s or "RIGHT" in s):
        got |= {"left arm", "right arm"}
    if re.search(r"\bLEGS?\b", s) and ("LEFT" in s or "RIGHT" in s):
        got |= {"left leg", "right leg"}
    if re.search(r"\bHEAD\b", s):
        got.add("head")
    if re.search(r"\bTORSO\b", s):
        got.add("torso")
    for e in extra or []:
        if e.lower().startswith("body parts"):
            got |= set(LIMBS)
    for sent in SENT.split(text or ""):
        if not LIMB_DAMAGE.search(sent):
            continue
        low = sent.lower()
        for side in ("left", "right"):
            for part in ("arm", "leg"):
                if re.search(rf"\b{side} {part}\b", low):
                    got.add(f"{side} {part}")
        if re.search(r"\b(arms|an arm|their arm|the arm|one arm|both arms)\b", low):
            got |= {"left arm", "right arm"}
        if re.search(r"\b(legs|a leg|their leg|the leg|one leg|both legs|kneecap\w*|shin\w*)\b", low):
            got |= {"left leg", "right leg"}
        if re.search(r"\b(head|skull)\b", low):
            got.add("head")
        if re.search(r"\b(torso|ribs?|chest)\b", low):
            got.add("torso")
    return sorted(got, key=LIMBS.index)


# ---------------------------------------------------------------------------- sources

def load_affs():
    return json.loads(read(P_AFFS))


def cure_of(aff, affs):
    a = affs.get(aff)
    if not a:
        return "unknown"
    chans = []
    for opt in a.get("cure_options", []):
        for step in opt:
            w = step.split()
            if not w:
                continue
            verb = w[0].lower()
            if verb == "eat":
                ch = f"herb:{w[1]}" if len(w) > 1 else "herb"
            elif verb == "apply":
                ch = f"salve:{w[1]}" if len(w) > 1 else "salve"
            elif verb == "smoke":
                ch = f"smoke:{w[1]}" if len(w) > 1 else "smoke"
            elif verb == "sip":
                ch = f"sip:{w[1]}" if len(w) > 1 else "sip"
            else:
                ch = verb
            if ch not in chans:
                chans.append(ch)
    return {"channels": chans, "text": a.get("cures", ""), "source": P_AFFS}


def load_records():
    import kb_abadmin
    recs = kb_abadmin.load_records(os.path.join(ROOT, P_ABADMIN_DIR))
    for r in recs:
        r["_src"] = f"{P_ABADMIN_DIR}/{r['file']}"
    return recs


def load_wiki():
    return json.loads(read(P_WIKI))


def load_classes():
    import kb_wiki_skills
    out = {c: (list(s), P_CLASSES + " CLASSES") for c, s in kb_wiki_skills.CLASSES.items()}
    out.update(EXTRA_CLASSES)
    return out


def load_venoms(affs):
    """{venom: {"affs": [...], "limbs": [...], "weapon": bool, "grade", "source"}} from venoms.yaml."""
    text = read(P_VENOMS)
    out, cur, inside = {}, None, False
    for line in text.splitlines():
        if re.match(r"^[a-z_]+:", line):
            inside = line.startswith("venoms:")
            cur = None
            continue
        if not inside:
            continue
        m = re.match(r"^  ([a-z]+):\s*$", line)
        if m:
            cur = m.group(1)
            out[cur] = {}
            continue
        m = re.match(r'^    (\w+):\s*"?(.*?)"?\s*$', line)
        if m and cur:
            out[cur][m.group(1)] = m.group(2)
    venoms = {}
    for v, f in out.items():
        a = f.get("affliction", "")
        if not a:
            continue
        got, limbs = [], []
        if a.startswith("crippled arm"):
            limbs = ["left arm", "right arm"]
        elif a.startswith("crippled leg"):
            limbs = ["left leg", "right leg"]
        elif not a.startswith(("none", "a random", "n/a")):
            for part in re.split(r"\s*\+\s*", a):
                k = canon(part.strip(), affs)
                got.append(k)
        venoms[v] = {"affs": got, "limbs": limbs, "weapon": f.get("weapon") == "true",
                     "grade": "CODE" if f.get("source") == "venom_to_aff" else "WIKI",
                     "source": f"{P_VENOMS} (venoms.{v})"}
    return venoms


def load_locks():
    """{lock: {"needs": [...] or "unknown", "source"}} from the yaml blocks of lock_types.md."""
    locks, cur, in_affs, start = {}, None, False, 0
    lines = read(P_LOCKS).splitlines()
    for i, line in enumerate(lines, 1):
        m = re.match(r"^## (.+?)\s*$", line)
        if m:
            name = m.group(1)
            if name.lower().startswith(("lock overview", "lock affliction", "cure herb", "serpent", "defensive")):
                cur = None
                continue
            cur, in_affs, start = name, False, i
            locks[cur] = {"needs": [], "source": f"{P_LOCKS} (## {name})"}
            continue
        if cur is None:
            continue
        if re.match(r"^afflictions:\s*$", line):
            in_affs = True
            continue
        if in_affs:
            m = re.match(r"^  ([a-z_]+):", line)
            if m:
                locks[cur]["needs"].append(m.group(1))
            elif re.match(r"^\S", line):
                in_affs = False
    for k, v in locks.items():
        if not v["needs"]:
            v["needs"] = "unknown"
    return locks


def lock_need_met(need, gives, limbs):
    if need in ("broken_arms", "mangled_arms"):
        return {"left arm", "right arm"} <= set(limbs)
    if need in ("broken_legs", "mangled_legs"):
        return {"left leg", "right leg"} <= set(limbs)
    return need in gives


CLASS_WORDS = {"fire lord": "Firelord", "water lord": "Waterlord", "earth lord": "Earthlord", "air lord": "Airlord"}


def classes_in_cell(cell, all_classes):
    low = cell.lower()
    got, spec = set(), None
    if re.search(r"two-handed knights", low):
        return set(KNIGHTS), "2H"
    if "knights" in low:
        got |= set(KNIGHTS)
    for w, c in CLASS_WORDS.items():
        if w in low:
            got.add(c)
    for c in all_classes:
        if re.search(rf"\b{c.lower()}\b", low):
            got.add(c)
    return got, spec


def load_class_cures(all_classes):
    """{class: [{"cure", "cures", "blocked_by", "kind", "spec", "source"}]}"""
    out = {}
    lines = read(P_CLASS_CURES).splitlines()
    section = None
    for i, line in enumerate(lines, 1):
        if line.startswith("#"):
            section = "active" if line.startswith("## Active cures") else ("passive" if line.startswith("## Passive cures") else None)
            continue
        if not section or not line.startswith("| ") or line.startswith("| Class") or line.startswith("|---"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 4:
            continue
        who, spec = classes_in_cell(cells[0], all_classes)
        row = {"cure": cells[1], "kind": section, "source": f"{P_CLASS_CURES} ({section} cures: {cells[0]} / {cells[1]})",
               "cures": cells[2] if section == "active" else "1 aff (passive, about every 10 s)",
               "blocked_by": re.sub(r"\*\*", "", cells[3]) if section == "active" else "not stated in the table",
               "grade": cells[-1]}
        if spec:
            row["spec"] = spec
        for c in who:
            out.setdefault(c, []).append(row)
    return out


def load_dossier(cls):
    """Kill routes from `.claude/classes/<class>.md` (### Primary|Alternative Kill: ...) and the logs it cites."""
    p = f"{P_DOSSIERS}/{cls.lower()}.md"
    if not os.path.exists(os.path.join(ROOT, p)):
        return "unknown", []
    lines = read(p).splitlines()
    routes, cur = [], None
    for i, line in enumerate(lines, 1):
        m = re.match(r"^###\s+(Primary|Alternative)\s+Kill:\s*(.+?)\s*$", line)
        if m:
            cur = {"title": m.group(2), "rank": m.group(1).lower(), "type": "unknown", "summary": "unknown",
                   "source": f"{p} ({line.strip()})", "grade": "DOSSIER"}
            routes.append(cur)
            continue
        if line.startswith("#"):
            cur = None
            continue
        if cur:
            m = re.match(r"^(type|summary):\s*(.+?)\s*$", line)
            if m and cur[m.group(1)] == "unknown":
                cur[m.group(1)] = m.group(2).strip('"')
    cited = set()
    for m in re.finditer(r"(?:kb/)?raw/logs/([\w.\-/]+?\.(?:txt|log))", "\n".join(lines)):
        path = f"{P_LOGS}/{m.group(1)}"
        if os.path.exists(os.path.join(ROOT, path)):
            cited.add(path)
    return routes, sorted(cited)


TOKEN_CLASS = {"airlord": ("Airlord", None), "earthlord": ("Earthlord", None), "firelord": ("Firelord", None),
               "waterlord": ("Waterlord", None), "shikudo": ("Monk", "Shikudo"), "tekura": ("Monk", "Tekura")}
SPEC_TOKENS = {"dwc": "DWC", "dwb": "DWB", "2h": "2H", "snb": "SnB"}


def load_evidence(all_classes):
    """{class: [{"path", "side", "spec"}]} from file names: `<logger class>-vs-<opponent class>`."""
    files = sorted(glob.glob(os.path.join(ROOT, P_LOGS, "*.txt")) + glob.glob(os.path.join(ROOT, P_FIGHTS, "*.md")))
    out = {}
    for f in files:
        name = os.path.basename(f).lower()
        if name == "readme.md":
            continue
        parts = name.split("-vs-")
        sides = [("logger" if len(parts) > 1 else "named", parts[0])] + ([("opponent", parts[1])] if len(parts) > 1 else [])
        for side, chunk in sides:
            toks = re.split(r"[_\-.]", chunk)
            for j, t in enumerate(toks):
                hit = TOKEN_CLASS.get(t)
                if not hit:
                    hit = next(((c, None) for c in all_classes if c.lower() == t or c.lower() + "s" == t), None)
                if not hit:
                    continue
                cls, spec = hit
                if j + 1 < len(toks) and toks[j + 1] in SPEC_TOKENS:
                    spec = SPEC_TOKENS[toks[j + 1]]
                e = {"path": rel(f), "side": side}
                if spec:
                    e["spec"] = spec
                lst = out.setdefault(cls, [])
                if e not in lst:
                    lst.append(e)
    return out


def code_classes():
    """The class names the code switches on: the keys of classDetect.curingsetMap."""
    text = read(P_DETECT)
    m = re.search(r"classDetect\.curingsetMap\s*=\s*classDetect\.curingsetMap\s+or\s+\{(.*?)\n\}", text, re.S)
    return sorted(re.findall(r'\["(\w+)"\]', m.group(1))) if m else []


def kb_class_pages():
    """Classes with a generated page in kb/classes (the '# <Class>: skills and abilities' pages)."""
    out = []
    for p in sorted(glob.glob(os.path.join(ROOT, "kb", "classes", "*.md"))):
        with open(p, encoding="utf-8") as fh:
            m = re.match(r"# (\w+): skills and abilities", fh.readline())
        if m:
            out.append(m.group(1))
    return out


def dossier_classes():
    skip = {"README", "_template", "lock_types"}
    return sorted(os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(ROOT, P_DOSSIERS, "*.md"))
                  if os.path.splitext(os.path.basename(p))[0] not in skip)


# ---------------------------------------------------------------------------- abilities per row

def entry_from_record(r):
    """One ABADMIN record (kb_abadmin.parse_record) as an ability entry."""
    text = " ".join(x for x in (r.get("blurb") or "", r.get("abfile") or "") if x)
    return {"skill": r["skill"], "ability": r.get("ability") or "", "id": r["id"], "target": r.get("target"),
            "spec": r.get("specialisation"), "text": text, "syntax": r.get("syntax") or [],
            "extra": r.get("extra") or [], "aggression": r.get("aggression"), "grade": "SOURCE",
            "source": r.get("_src", f"{P_ABADMIN_DIR}/{r.get('file', '?')}"), "wiki_names": []}


def ability_entries(recs, wiki, aff_re, affs):
    """Every ability as one entry: skill, name, record id or None, target, spec tag, text, grade, source,
    plus the wiki names its record's text lacks."""
    by_key = {}
    for r in recs:
        if r.get("skill"):
            by_key.setdefault((r["skill"], (r.get("ability") or "").lower()), r)
    entries, matched = [], set()
    for r in recs:
        if r.get("skill"):
            entries.append(entry_from_record(r))
    index = {(e["skill"], e["ability"].lower()): e for e in entries}
    for skill, block in wiki.items():
        for a in block.get("abilities", []):
            key = (skill, (a.get("skill") or "").lower())
            if key in index:
                e = index[key]
                if key not in matched:
                    matched.add(key)
                    own = {aff for aff, _k, _s in classify(e["text"], aff_re, affs)}
                    wtext = " ".join((a.get("description") or "", a.get("detail") or ""))
                    seen, names = set(), []
                    for aff, kind, sent in classify(wtext, aff_re, affs):
                        if aff not in own and (aff, kind) not in seen:
                            seen.add((aff, kind))
                            names.append((aff, kind, sent))
                    e["wiki_names"] = names
                continue
            target = (a.get("target") or "").lower() or None
            entries.append({"skill": skill, "ability": a.get("skill") or "", "id": None, "target": target,
                            "spec": None, "text": " ".join((a.get("description") or "", a.get("detail") or "")),
                            "syntax": [a.get("syntax") or ""], "extra": [], "aggression": None, "grade": "WIKI",
                            "source": block.get("source", P_WIKI), "wiki_names": []})
    return entries


KIND_ORDER = ("gives", "venom", "condition", "named", "cures", "self")


def ref_text(e):
    """'Skill: Ability <source>' -- the ability and the file that backs it."""
    return f"{e['skill']}: {e['ability']} {e['source']}"


def row_entries(cls, spec, skills, entries):
    out = []
    for e in entries:
        tag = e["spec"]
        if e["skill"] == "Attainment":
            if tag and (BR_CLASS.get(tag) == cls or tag == f"br_{cls.lower()}" or
                        (cls == "Dragon" and tag and tag.endswith("_dragon"))):
                out.append(e)
            continue
        if e["skill"] not in skills:
            continue
        if tag in KNIGHT_SPECS and spec and KNIGHT_SPECS[tag] != spec:
            continue
        if tag in RESTRICT:
            rc, rs = RESTRICT[tag]
            if rc != cls or (rs and spec and rs != spec):
                continue
        out.append(e)
    return out


def venom_routes(ents):
    """The class abilities that deliver a venom: ENVENOM records, BITE (Venom skill), claws, quivers."""
    routes = []
    for e in ents:
        syn = " ".join(e["syntax"]).upper()
        if "ENVENOM" in syn:
            routes.append((e, "weapon"))
        elif e["skill"] == "Venom" and re.search(r"\bBITE\b", syn):
            routes.append((e, "bite"))
    return routes


def build_row(key, cls, spec, skills, skills_src, entries, ctx):
    affs, aff_re, venoms = ctx["affs"], ctx["aff_re"], ctx["venoms"]
    ents = row_entries(cls, spec, skills, entries)
    row = {"key": key, "class": cls, "spec": spec,
           "code": {"attackerClass": "Shikudo" if spec == "Shikudo" else cls,
                    "attackerSpec": spec if spec in SPEC_TOKENS.values() else None},
           "skills": {"list": skills, "source": skills_src},
           "abilities_read": len(ents)}
    present = [s for s in skills if any(e["skill"] == s for e in ents)]
    missing = [s for s in skills if s not in present]
    if missing:
        row["skills"]["no_record"] = missing
    if not ents:
        for col in ("afflictions", "limbs", "locks", "kill", "defences"):
            row[col] = "unknown"
        row["own_cures"] = ctx["class_cures"].get(cls, "unknown")
        row["evidence"] = ctx["evidence"].get(cls, [])
        row["derived"] = {k: {"value": "unknown", "rule": "R-UNKNOWN: no ABADMIN record or wiki ability of this class's skills is in kb"}
                          for k in ("raise_cure", "ignore", "universal_only", "parry_targets")}
        return row

    found = {}  # aff -> {"kinds": set, "via": [...]}
    limbs = {}
    kills, strips, shield = [], {}, {"blocked": [], "bypasses": []}
    for e in ents:
        off = entry_offensive(e)
        if (e["target"] or "").lower() == "denizens":
            continue
        for aff, kind, sent in entry_affs(e, aff_re, ctx["key_re"], affs):
            f = found.setdefault(aff, {"kinds": set(), "via": []})
            f["kinds"].add(kind)
            ref = (KIND_ORDER.index(kind), f"{ref_text(e)} [{kind}, {e['grade']}] :: {sent}")
            if ref not in f["via"]:
                f["via"].append(ref)
        for aff, kind, sent in e["wiki_names"]:
            # The wiki's text, read by the same classifier, for an affliction the record's text lacks (Runelore
            # KENA: "Empower effect: delivers impatience"; the record has no empower text).
            if not off and kind in ("gives", "named", "condition"):
                kind = "self"
            f = found.setdefault(aff, {"kinds": set(), "via": []})
            f["kinds"].add(kind)
            f["via"].append((KIND_ORDER.index(kind), f"{e['skill']}: {e['ability']} {P_WIKI} [{kind}, WIKI] :: "
                             f"the wiki's text (the record's text does not name it): {sent}"[:260]))
        if not off:
            continue
        for limb in limbs_aimed(e["syntax"], e["extra"], e["text"]):
            limbs.setdefault(limb, []).append(f"{e['skill']}: {e['ability']}")
        for sent in SENT.split(e["text"]):
            sent = " ".join(sent.split())
            if KILL.search(sent):
                kills.append(f"{ref_text(e)} [{e['grade']}] :: {sent[:200]}")
                break
        for sent in SENT.split(e["text"]):
            for d, rx in DEFENCE.items():
                if rx.search(sent) and STRIP.search(sent):
                    ref = f"{e['skill']}: {e['ability']}"
                    lst = strips.setdefault(d, [])
                    if ref not in lst:
                        lst.append(ref)
        ag = e.get("aggression") or ""
        if "blocked by shield" in ag:
            shield["blocked"].append(f"{e['skill']}: {e['ability']}")
        elif "bypasses shield" in ag:
            shield["bypasses"].append(f"{e['skill']}: {e['ability']}")

    # Venoms the class can deliver.
    routes = venom_routes(ents)
    venom_affs = {}
    for e, how in routes:
        for v, vd in sorted(venoms.items()):
            if how == "weapon" and not vd["weapon"]:
                continue
            for aff in vd["affs"]:
                doubt = (" [doubtful: ENVENOM layers venoms on an edged weapon (record 1467); a DWB knight "
                         "wields blunt weapons]") if spec == "DWB" and e["skill"] == "Weaponmastery" else ""
                venom_affs.setdefault(aff, []).append(
                    f"{v} via {e['skill']}: {e['ability']} ({e['source']}" + (f", record {e['id']})" if e["id"] else ")")
                    + doubt)
            for limb in vd["limbs"]:
                limbs.setdefault(limb, [])
                tag = f"venom {v} ({e['skill']}: {e['ability']})"
                if tag not in limbs[limb]:
                    limbs[limb].append(tag)

    afflist = []
    for aff in sorted(set(found) | set(venom_affs)):
        f = found.get(aff, {"kinds": set(), "via": []})
        kinds = set(f["kinds"])
        if aff in venom_affs:
            kinds.add("venom")
        via = [t for _o, t in sorted(f["via"], key=lambda x: x[0])]
        afflist.append({"aff": aff, "kinds": [k for k in KIND_ORDER if k in kinds],
                        "via": via[:3] + ([f"+{len(via) - 3} more"] if len(via) > 3 else []),
                        "venoms": venom_affs.get(aff, [])[:2] + ([f"+{len(venom_affs[aff]) - 2} more"]
                                                                  if len(venom_affs.get(aff, [])) > 2 else []),
                        "cure": (cure_of(aff, affs) or {}).get("channels", "unknown") if aff in affs else "unknown"})
    row["afflictions"] = afflist
    can_give = {a["aff"] for a in afflist if {"gives", "venom"} & set(a["kinds"])}
    mentioned = {a["aff"] for a in afflist if set(a["kinds"]) - {"self"}}
    named = {a["aff"] for a in afflist if "named" in a["kinds"]} - can_give

    # Limbs.
    lr = ctx["dossier"].get(cls, ("unknown", []))[0]
    row["limbs"] = {"aims_at": {l: sorted(set(v))[:8] for l, v in sorted(limbs.items(), key=lambda kv: LIMBS.index(kv[0]))},
                    "source": "ABADMIN syntax/Extra/Abfile of the class's records (limbs_aimed), and venoms that cripple a limb",
                    "limb_route": [r for r in lr if isinstance(lr, list) and r["type"] == "limb"] if lr != "unknown" else "unknown"}

    # Locks.
    locks = {}
    for name, ld in ctx["locks"].items():
        if ld["needs"] == "unknown":
            locks[name] = {"buildable": "unknown"}
            continue
        miss = [n for n in ld["needs"] if not lock_need_met(n, can_give, limbs)]
        locks[name] = {"buildable": not miss, "missing": miss} if miss else {"buildable": True}
    row["locks"] = locks

    row["kill"] = {"abilities": kills[:6] + ([f"+{len(kills) - 6} more"] if len(kills) > 6 else []),
                   "routes": lr if lr else "unknown",
                   "rule": "R-KILL"}

    blunted = []
    if limbs:
        blunted.append({"defence": "parry", "rule": "R-BLUNT-PARRY: the class aims at limbs; attacks aimed at a body "
                        "part can be parried (kb/afflictions/limb-damage.md:27, HELP 9.28 PARRYING)"})
    for d in ("rebounding", "shield"):
        if d in strips:
            blunted.append({"defence": d, "rule": f"R-BLUNT-STRIP: the class has an ability whose text strips or "
                            f"passes {d} (strips.{d}); INFERRED that {d} otherwise blunts it"})
    if shield["blocked"]:
        blunted.append({"defence": "shield", "rule": f"R-BLUNT-SHIELD: {len(shield['blocked'])} records say a shield "
                        "blocks them (Aggression type; a record is data, not proof: kb/CONFLICTS.md #82)"})
    row["defences"] = {"blunted_by": blunted or "unknown", "strips": strips or "unknown",
                       "shield_records": {k: {"count": len(v), "first": v[:8]} for k, v in shield.items()},
                       "source": "ABADMIN Abfile text and Aggression type (kb/classes/shield.md)"}

    oc = [c for c in ctx["class_cures"].get(cls, []) if not c.get("spec") or not spec or c["spec"] == spec]
    if cls in KNIGHTS and not spec:
        oc = ctx["class_cures"].get(cls, [])
    row["own_cures"] = oc or "unknown"

    ev = ctx["evidence"].get(cls, [])
    cited = ctx["dossier"].get(cls, ("unknown", []))[1]
    evl = [dict(e) for e in ev if not spec or not e.get("spec") or e["spec"] == spec]
    have = {e["path"] for e in evl}
    evl += [{"path": p, "side": "cited by the dossier"} for p in cited if p not in have]
    row["evidence"] = evl

    # Derived values.
    raise_cure = [{"aff": a["aff"], "by": "/".join(k for k in a["kinds"] if k in ("gives", "venom")) or "named",
                   "rule": "R-RAISE" if a["aff"] in can_give else "R-RAISE-NAMED"}
                  for a in afflist if (a["aff"] in can_give or a["aff"] in named) and not LIMB_AFF.match(a["aff"])]
    universe = ctx["universe"]
    univ = ctx["universal"]
    ignore = sorted(universe - mentioned - set(univ) - set(NEVER_IGNORE))
    universal_only = sorted((set(univ) & universe) - mentioned)
    never_ignore = sorted((set(NEVER_IGNORE) & universe) - mentioned - set(univ))
    ranked = sorted(limbs, key=lambda l: (-len(limbs[l]), LIMBS.index(l)))
    if ranked:
        parry = {"value": ranked, "counts": {l: len(limbs[l]) for l in ranked},
                 "rule": "R-PARRY: limbs ranked by how many of the class's abilities (and venoms) aim at them; ties "
                         "in the order head, torso, left leg, right leg, left arm, right arm (a convention, not game evidence)"}
    else:
        parry = {"value": [], "rule": "R-PARRY-NONE: no ability of the class aims at a limb; only the Weaponry "
                                      "TARGETING open to all could, so parry buys little against it"}
    row["derived"] = {
        "raise_cure": {"value": raise_cure, "rule": "R-RAISE"},
        "ignore": {"value": ignore, "rule": "R-IGNORE"},
        "universal_only": {"value": universal_only, "rule": "R-UNIVERSAL"},
        "never_ignore": {"value": never_ignore, "rule": "R-NEVER-IGNORE"},
        "parry_targets": parry,
    }
    conflicts = []
    if cls == "Paladin":
        conflicts.append("ABADMIN holds Devotion records with `Skill specialisation: devo_paladin` (Damnation 1075, "
                         "Fervour 1070, Hellsight 1057), and class-cures.md lists Paladin Healing (Devotion), but the "
                         "wiki's Paladin skills (tools/kb_wiki_skills.py CLASSES) have no Devotion: they are not in this row")
    if conflicts:
        row["conflicts"] = conflicts
    return row


CONFIDENCE = ("BASE", "OURS", "ANOTHER PLAYER", "WIKI", "MAINTAINER", "UNVERIFIED")


def load_kill_limbs():
    """The hand-kept kill-limb table: {row key: [kill, ...]}."""
    return json.loads(read(P_KILL_LIMBS))["rows"]


def kill_limb_problems(rows, table):
    """[problem, ...]: a table key that is not a matrix row, a kill with a bad confidence, no source, a source file
    that does not exist, or steps and levels of different length."""
    problems = []
    for key, kills in table.items():
        if key not in rows:
            problems.append(f"{P_KILL_LIMBS}: row {key} is not a class or spec row of the matrix")
        for i, kl in enumerate(kills):
            where = f"{P_KILL_LIMBS}: {key}[{i}] {kl.get('kill', '?')}"
            if kl.get("confidence") not in CONFIDENCE:
                problems.append(f"{where}: confidence {kl.get('confidence')!r} is not one of {', '.join(CONFIDENCE)}")
            if not kl.get("sources"):
                problems.append(f"{where}: no source")
            for src in kl.get("sources") or []:
                if src.startswith("MAINTAINER"):
                    continue
                path, _, line = src.partition(":")
                full = os.path.join(ROOT, path)
                if not os.path.isfile(full):
                    problems.append(f"{where}: source {src} names no file")
                elif line.isdigit() and int(line) > len(read(path).splitlines()):
                    problems.append(f"{where}: source {src} is past the end of the file")
            if len(kl.get("steps", [])) != len(kl.get("levels", [])):
                problems.append(f"{where}: steps and levels differ in length")
            if not kl.get("steps") and kl.get("confidence") != "UNVERIFIED":
                problems.append(f"{where}: no limbs, so the confidence must be UNVERIFIED")
    return problems


def attach_kill_limbs(rows, table):
    """Put `kill_limbs` on every row: its table rows, a class row also those of its specs (tagged `spec`), a spec with none those of its class, else "unknown"."""
    for key, r in rows.items():
        kills = [dict(k, spec=r["spec"]) for k in table.get(key, [])]
        for sk in r.get("specs", []):
            kills += [dict(k, spec=rows[sk]["spec"]) for k in table.get(sk, []) if sk in rows]
        if not kills and "/" in key:  # a kill of the whole class is also the kill of each spec that has no row of its own
            kills = [dict(k, spec="") for k in table.get(key.split("/")[0], [])]
        r["kill_limbs"] = {"source": P_KILL_LIMBS, "kills": kills} if kills else "unknown"


def build():
    affs = load_affs()
    aff_re = aff_regex(affs)
    classes = load_classes()
    recs = load_records()
    wiki = load_wiki()
    entries = ability_entries(recs, wiki, aff_re, affs)
    venoms = load_venoms(affs)
    all_classes = sorted(classes)
    uni_rec = next((r for r in recs if r.get("skill") == "Weaponry" and (r.get("ability") or "").lower() == "envenom"), None)
    universal = sorted({a for v in venoms.values() if v["weapon"] for a in v["affs"]}) if uni_rec else []
    universe = {k for k, v in affs.items() if not v.get("alias_of") and not LIMB_AFF.match(k)
                and any(step.split()[0].lower() != "time" for opt in v.get("cure_options", []) for step in opt if step.split())}
    ctx = {"affs": affs, "aff_re": aff_re, "key_re": key_regex(affs), "venoms": venoms, "locks": load_locks(),
           "class_cures": load_class_cures(all_classes), "evidence": load_evidence(all_classes),
           "dossier": {c: load_dossier(c) for c in all_classes}, "universe": universe, "universal": universal,
           "universal_record": uni_rec["id"] if uni_rec else "none"}
    rows = {}
    for cls in all_classes:
        skills, src = classes[cls]
        specs = []
        if cls in KNIGHTS:
            specs = [(s, skills) for s in ("DWC", "DWB", "2H", "SnB")]
        elif cls in SKILL_SPECS:
            specs = [(s, [k for k in skills if k != drop]) for s, drop in SKILL_SPECS[cls].items()]
        rows[cls] = build_row(cls, cls, None, skills, src, entries, ctx)
        if specs:
            rows[cls]["specs"] = [f"{cls}/{s}" for s, _ in specs]
        for s, sk in specs:
            rows[f"{cls}/{s}"] = build_row(f"{cls}/{s}", cls, s, sk, src, entries, ctx)
    attach_kill_limbs(rows, load_kill_limbs())
    lookup = dict(CODE_ALIASES)
    inputs = [P_KILL_LIMBS, P_ABADMIN_DIR, P_WIKI, P_AFFS, P_VENOMS, P_LOCKS, P_CLASS_CURES, P_DOSSIERS, P_FIGHTS, P_LOGS,
              P_DETECT, P_CLASSES, P_HELP_WEAPONRY]
    return {
        "about": "GENERATED by tools/kb_threat_matrix.py. Do not edit: re-run the tool. One row per class and per "
                 "spec; a value no source backs is \"unknown\". Plan: docs/plans/class-threat-matrix.md",
        "inputs": inputs,
        "rules": RULES,
        "cures": {a: cure_of(a, affs) for a in sorted({x["aff"] for r in rows.values() if isinstance(r["afflictions"], list)
                                                        for x in r["afflictions"]}) if a in affs},
        "venoms": venoms,
        "locks": ctx["locks"],
        "lookup": lookup,
        "spec_names": {"knights": KNIGHT_SPECS, "skill_specs": SKILL_SPECS},
        "never_ignore": NEVER_IGNORE,
        "universal": {"afflictions": universal, "rule": "R-UNIVERSAL",
                      "source": f"{P_HELP_WEAPONRY} ('Weaponry is a skill available to all'); ABADMIN Weaponry Envenom "
                                f"record {ctx['universal_record']}; venoms with weapon: true in {P_VENOMS}"},
        "rows": rows,
    }


# Afflictions no row may lower, with the reason: the same exception as the Weaponry venoms (R-UNIVERSAL).
NEVER_IGNORE = {
    "indifference": "an affliction of the game (kb/afflictions/afflictions.json) whose giver no record names: no "
                    "text in kb/raw/abadmin holds the word, so absence in a class's text says nothing",
    "disrupted": "Runelore ISAZ (kb/raw/abadmin/runelore_isaz_1144.txt) speaks of 'the disruption to their "
                 "balance'; whether that is this affliction is unclear, and other records may give it in other words",
    "impatience": "hypochondria gives it 9.3 s later (kb/mechanics/foundations.md, the hypochondria chain, MEASURED), so a "
                  "class can give it and name only hypochondria (the Serpent: .claude/classes/serpent.md)",
    "unweavingbody": "the Psion's UNWEAVE gives it and its text names no affliction (OURS: 8 times in our Psion logs)",
    "unweavingmind": "the same (OURS: 22 times)",
    "unweavingspirit": "the same (OURS: 19 times)",
}

RULES = {
    "R-RAISE": "raise_cure holds each affliction the class GIVES (a giving verb leads to it in an ability's text) or "
               "delivers by a venom route of its own skills (by: gives, venom). Limb states are left to parry.",
    "R-RAISE-NAMED": "raise_cure also holds an affliction that an offensive ability's text names with no giving, curing "
                     "or conditional word (by: named): a list such as 'From the back: paralysis, generosity' is "
                     "usually a give. Raising one too many costs less than lowering one the class gives.",
    "R-IGNORE": "ignore holds each curable affliction (afflictions.json, a cure other than time; no limb state) that no "
                "text of the class's skills names in any way and that no venom of the class or of Weaponry gives. "
                "Absence in the text is not proof of absence in the game: lower, never zero.",
    "R-UNIVERSAL": "universal_only holds the afflictions only the Weaponry ENVENOM route gives: HELP 9.28 says Weaponry is "
                   "a skill available to all, so any class can wield an envenomed weapon (curare = paralysis, euphorbia "
                   "= nausea). Whether a class untrained in weapons lands it is 'another question' (HELP 9.28).",
    "R-NEVER-IGNORE": "never_ignore holds the afflictions of the top-level never_ignore list (each with its reason) "
                      "that the class's texts do not name: they stay out of ignore, like the Weaponry venoms.",
    "R-PARRY": "parry_targets ranks the limbs by how many class abilities and venoms aim at them; ties head, torso, "
               "left leg, right leg, left arm, right arm.",
    "R-PARRY-ROW": "the limbs our parry covers against the class (ataxiaThreat.rows): the limbs of kill_limbs in the order "
                   "the kill needs them; both legs join when that is one limb or none (they keep us standing, and every "
                   "weapon can aim at a leg).",
    "R-PARRY-NONE": "no class ability aims at a limb: parry_targets is empty.",
    "R-LOCK": "a lock of lock_types.md (top-level 'locks', with its needs) is buildable when the class gives (GIVES or "
              "venom) every affliction it needs; an arm or leg need is met by aiming at both limbs; a lock with no "
              "afflictions block is unknown.",
    "R-KILL": "kill.abilities: a sentence of an offensive record matches KILL (kill, slay, execute, behead, devour, "
              "death ...), with that sentence as the condition; kill.routes: the dossier's Primary/Alternative Kill "
              "sections (DOSSIER).",
    "R-BLUNT-PARRY": "a class that aims at limbs is blunted by parry (limb-damage.md:27).",
    "R-BLUNT-STRIP": "a class with an ability that strips or passes a defence is INFERRED to be blunted by it.",
    "R-BLUNT-SHIELD": "records whose Aggression type says a shield blocks them.",
    "R-UNKNOWN": "no record or wiki ability of the class's skills is in kb: every column is unknown.",
}


# ---------------------------------------------------------------------------- markdown

def short(lst, n=4):
    lst = list(lst)
    return ", ".join(lst[:n]) + (f" +{len(lst) - n}" if len(lst) > n else "")


def render_md(data):
    rows = data["rows"]
    out = ["# Class threat matrix", "",
           "GENERATED by `tools/kb_threat_matrix.py` from kb (the sources are listed in the tool's docstring and "
           "in `threat-matrix.json`, `inputs`). Do not edit: re-run the tool. `--check` fails on a class with no "
           "row, a row with no afflictions column, or a stale file. Plan for the package: "
           "`docs/plans/class-threat-matrix.md`.", "",
           "`kill limbs` (per row) = the limbs the class's kill needs, in order, hand-kept in `kb/classes/kill-limbs.json` "
           "(its own confidence and source per kill; `unknown` when no row); the input for the general pre-restore forecast "
           "(`.claude/projects/defense/README.md`, \"Restoration before a double leg break\"). "
           "Grades: SOURCE = the game's ABADMIN record; WIKI = the wiki only; CODE = the package's own venom table "
           "(`venom_to_aff`); DOSSIER = `.claude/classes/<class>.md`. A value no source backs is `unknown`.", "",
           "**Universal route.** " + data["universal"]["source"] + ": every class can give "
           + ", ".join(data["universal"]["afflictions"]) + " through an envenomed weapon (R-UNIVERSAL). Those "
           "afflictions are therefore never in a row's `ignore`; they are in `universal_only` when the class has no "
           "route of its own.", "",
           "**Never ignored** (R-NEVER-IGNORE): " + "; ".join(f"{k}: {v}" for k, v in data["never_ignore"].items()) + ".", "",
           "## Rules", ""]
    for k, v in data["rules"].items():
        out.append(f"- **{k}**: {v}")
    out += ["", "## Summary", "",
            "| Row | Gives or venom (R-RAISE) | Paralysis | Nausea | Parry targets | Locks buildable | Kill abilities | Evidence |",
            "|---|---|---|---|---|---|---|---|"]
    for key, r in rows.items():
        if r["afflictions"] == "unknown":
            out.append(f"| {key} | unknown | unknown | unknown | unknown | unknown | unknown | {len(r['evidence'])} |")
            continue
        rc = [a["aff"] for a in r["derived"]["raise_cure"]["value"] if a["rule"] == "R-RAISE"]
        rn = [a["aff"] for a in r["derived"]["raise_cure"]["value"] if a["rule"] == "R-RAISE-NAMED"]

        def has(aff):
            if aff in rc:
                return "yes"
            if aff in rn:
                return "named"
            if aff in r["derived"]["universal_only"]["value"]:
                return "Weaponry only"
            a = next((x for x in r["afflictions"] if x["aff"] == aff), None)
            return "named (" + "/".join(a["kinds"]) + ")" if a else "no"
        locks = [n for n, l in r["locks"].items() if l["buildable"] is True]
        kills = [k for k in r["kill"]["abilities"] if not k.startswith("+")]
        out.append(f"| {key} | {len(rc)} | {has('paralysis')} | {has('nausea')} | "
                   f"{', '.join(r['derived']['parry_targets']['value']) or '-'} | {short(locks, 3) or '-'} | "
                   f"{len(kills)} | {len(r['evidence'])} |")
    for key, r in rows.items():
        out += ["", f"## {key}", "",
                f"Skills: {', '.join(r['skills']['list'])} (`{r['skills']['source']}`)"
                + (f"; no record or wiki ability for: {', '.join(r['skills']['no_record'])}" if r['skills'].get('no_record') else "")
                + f". Code keys: class `{r['code']['attackerClass']}`, spec `{r['code']['attackerSpec']}`.", ""]
        if r.get("conflicts"):
            out += [f"CONFLICT: {c}" for c in r["conflicts"]] + [""]
        if r["afflictions"] == "unknown":
            out.append("Afflictions, limbs, locks, kill and defences: **unknown** (R-UNKNOWN).")
        else:
            out += ["| Affliction | Kind | Via (first) | Cure |", "|---|---|---|---|"]
            for a in r["afflictions"]:
                via = [re.sub(r" (?:kb|\.claude)/\S+", "", v.split(" :: ")[0]) for v in a["via"] if not v.startswith("+")]
                via += [f"venom {v.split(' (')[0]}" for v in a["venoms"] if not v.startswith("+")]
                cure = a["cure"] if isinstance(a["cure"], str) else ", ".join(a["cure"])
                out.append(f"| {a['aff']} | {'/'.join(a['kinds'])} | {short(via, 2)} | {cure} |")
            d = r["derived"]
            out += ["",
                    f"- raise_cure (R-RAISE): {', '.join(x['aff'] for x in d['raise_cure']['value'] if x['rule'] == 'R-RAISE') or '-'}",
                    f"- raise_cure (R-RAISE-NAMED): {', '.join(x['aff'] for x in d['raise_cure']['value'] if x['rule'] == 'R-RAISE-NAMED') or '-'}",
                    f"- universal_only: {', '.join(d['universal_only']['value']) or '-'}",
                    f"- never_ignore: {', '.join(d['never_ignore']['value']) or '-'}",
                    f"- ignore: {len(d['ignore']['value'])} afflictions: {short(d['ignore']['value'], 12)}",
                    f"- parry_targets: {', '.join(d['parry_targets']['value']) or '-'} ({d['parry_targets']['rule'].split(':')[0]})",
                    f"- locks buildable: {', '.join(n for n, l in r['locks'].items() if l['buildable'] is True) or '-'}",
                    f"- shield records: {r['defences']['shield_records']['blocked']['count']} blocked, "
                    f"{r['defences']['shield_records']['bypasses']['count']} bypass; strips: "
                    + (", ".join(f"{k} ({short(v, 2)})" for k, v in r['defences']['strips'].items())
                       if isinstance(r['defences']['strips'], dict) else "unknown")]
            routes = r["kill"]["routes"]
            if isinstance(routes, list) and routes:
                out.append("- kill routes (DOSSIER): " + "; ".join(f"{x['title']} ({x['type']}, `{x['source']}`)" for x in routes))
        kl = r["kill_limbs"]
        if kl == "unknown":
            out.append("- kill limbs: unknown (no row in `kb/classes/kill-limbs.json`)")
        else:
            for x in kl["kills"]:
                steps = " > ".join("+".join(st) for st in x["steps"]) or "none stated"
                lv = ",".join("?" if v is None else str(v) for v in x["levels"])
                out.append(f"- kill limbs{' (' + x['spec'] + ')' if x['spec'] else ''}: {x['kill']}: {steps}"
                           f"{' (levels ' + lv + ')' if lv else ''} [{x['confidence']}] (`{'`, `'.join(x['sources'])}`)")
        oc = r["own_cures"]
        out.append("- own cures: " + ("unknown" if oc == "unknown" else "; ".join(
            f"{c['cure']} [{c['kind']}] (`{c['source']}`)" for c in oc)))
        out.append("- evidence: " + (", ".join(f"`{e['path']}` ({e['side']})" for e in r["evidence"]) or "none filed"))
    return "\n".join(out) + "\n"


def _dump(obj, ind):
    """JSON with one item per line, and a dict or list of plain values on one line when it is short."""
    flat = json.dumps(obj, ensure_ascii=True)
    leaf = not isinstance(obj, (dict, list)) or all(not isinstance(v, (dict, list))
                                                    for v in (obj.values() if isinstance(obj, dict) else obj))
    if leaf and (len(flat) <= 120 or not isinstance(obj, (dict, list)) or not obj):
        return flat
    pad = " " * (ind + 1)
    if isinstance(obj, dict):
        body = [f"{pad}{json.dumps(k)}: {_dump(v, ind + 1)}" for k, v in obj.items()]
        return "{\n" + ",\n".join(body) + "\n" + " " * ind + "}"
    body = [f"{pad}{_dump(v, ind + 1)}" for v in obj]
    return "[\n" + ",\n".join(body) + "\n" + " " * ind + "]"


def dump(data):
    return _dump(data, 0) + "\n"


# ---------------------------------------------------------------------------- check

LUA_HEAD = """--[[mudlet
type: script
name: Threat Rows
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Class Detect
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- GENERATED by tools/kb_threat_matrix.py (gate: threat-matrix). Do not edit: change kb/classes/kill-limbs.json, run the tool.
-- One row per class and per spec of kb/classes/threat-matrix.json. `parry` = the limbs our parry covers against it (R-PARRY-ROW);
-- `known` = false when no source states its kill's limbs, and the list is then only our legs (what keeps us standing).
-- Read it with ataxiaThreat.row(class, spec).
"""


def kill_limb_order(row):
    """The limbs of the row's kills, in the order the kills need them; "any leg" and "any arm" are both sides."""
    out = []
    kl = row["kill_limbs"]
    for k in kl["kills"] if isinstance(kl, dict) else []:
        for step in k["steps"]:
            for l in step:
                for x in (f"left {l[4:]}", f"right {l[4:]}") if l.startswith("any ") else (l,):
                    if x not in out:
                        out.append(x)
    return out


def parry_limbs(row):
    """R-PARRY-ROW: the kill's limbs; both legs join a kill of one limb or of none on file."""
    limbs = kill_limb_order(row)
    return limbs if len(limbs) > 1 else limbs + [l for l in ("left leg", "right leg") if l not in limbs]


def render_lua(data):
    out = [LUA_HEAD, "ataxiaThreat = ataxiaThreat or {}", "ataxiaThreat.rows = {"]
    for key, r in data["rows"].items():
        limbs = ", ".join(f'"{l}"' for l in parry_limbs(r))
        out.append(f'  ["{key}"] = {{ known = {"true" if kill_limb_order(r) else "false"}, parry = {{ {limbs} }} }},')
    out += ["}", "local LOOKUP = { " + ", ".join(f'{k} = "{v}"' for k, v in data["lookup"].items()) + " }", "",
            "-- The row of a class: its spec's row first. nil for a class the matrix does not have. The second value is the row's key.",
            "function ataxiaThreat.row(class, spec)",
            "  if type(class) ~= \"string\" then return nil end",
            "  local key = spec and (class .. \"/\" .. tostring(spec))",
            "  if not (key and ataxiaThreat.rows[key]) then key = LOOKUP[class] or class end",
            "  return ataxiaThreat.rows[key], key",
            "end"]
    return "\n".join(out) + "\n"


def check(data, json_text_on_disk, md_on_disk, kill_table=None, lua_on_disk=None):
    """[problem, ...]: a class with no row, a row with no afflictions column, a bad kill-limb table, stale files."""
    problems = []
    problems += kill_limb_problems(data["rows"], load_kill_limbs() if kill_table is None else kill_table)
    rows = data["rows"]
    lookup = data["lookup"]

    def has_row(c):
        return c in rows or lookup.get(c) in rows
    for origin, names in (("kb/classes page", kb_class_pages()), ("dossier .claude/classes", dossier_classes()),
                          ("classDetect.curingsetMap", code_classes())):
        for n in names:
            c = n if n in rows or n in lookup else n.title()
            if not has_row(c):
                problems.append(f"no row for class {n} ({origin})")
    for k, r in rows.items():
        if "afflictions" not in r:
            problems.append(f"row {k} has no afflictions column")
        if "kill_limbs" not in r:
            problems.append(f"row {k} has no kill_limbs column")
    if json_text_on_disk != dump(data):
        problems.append(f"{OUT_JSON} is stale: run python -B tools/kb_threat_matrix.py")
    if problems:
        return problems  # a row without its columns cannot be rendered
    if md_on_disk != render_md(data):
        problems.append(f"{OUT_MD} is stale: run python -B tools/kb_threat_matrix.py")
    if (read_or_empty(OUT_LUA) if lua_on_disk is None else lua_on_disk) != render_lua(data):
        problems.append(f"{OUT_LUA} is stale: run python -B tools/kb_threat_matrix.py")
    return problems


def read_or_empty(p):
    full = os.path.join(ROOT, p)
    if not os.path.exists(full):
        return ""
    with open(full, encoding="utf-8", newline="") as fh:
        return fh.read()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="fail on a missing row or stale files")
    args = ap.parse_args(argv)
    data = build()
    if not args.check:
        bad = kill_limb_problems(data["rows"], load_kill_limbs())
        for p in bad:
            print("FAIL:", p)
        if bad:
            return 1
    if args.check:
        problems = check(data, read_or_empty(OUT_JSON), read_or_empty(OUT_MD))
        for p in problems:
            print("FAIL:", p)
        if problems:
            return 1
        print(f"OK: {len(data['rows'])} rows; every class has a row; {OUT_JSON}, {OUT_MD} and {OUT_LUA} are current")
        return 0
    for p, text in ((OUT_JSON, dump(data)), (OUT_MD, render_md(data)), (OUT_LUA, render_lua(data))):
        with open(os.path.join(ROOT, p), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
    unknown = [k for k, r in data["rows"].items() if r["afflictions"] == "unknown"]
    print(f"{len(data['rows'])} rows -> {OUT_JSON} + {OUT_MD} + {OUT_LUA}; afflictions unknown: {', '.join(unknown) or 'none'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
