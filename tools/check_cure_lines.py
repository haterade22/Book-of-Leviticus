"""One target cure line, one cure charge: no two live triggers charge the same eat, smoke or apply line.

A trigger CHARGES a cure when its body takes an affliction off the target for that line: it calls a V3 cure
(BRANCHERS below) or erases one (erAff / removeAffV3) of something that the line does not simply prove absent
(PROOFS). Two charges on one line cure two afflictions with one action: the 2026-12-16 review case was a
magnesium eat branched by herbs/005 and a second trigger erasing slickness on the same eat.
A Mudlet AND trigger (isMultiline 'yes') fires only when ALL its patterns match within its line delta, so it is
not a handler of one line, and is left out. A trigger that is off, or under an off folder, is left out
(the folder tree of src_new/triggers/_groups.yaml, as src_new/tests/trigger_lib.lua isLive reads it).
The lines: every herb and mineral eat, the smoke, the salve at each spot, quicksilver and sileris.

Usage: python -B tools/check_cure_lines.py        exit 0 = clean, 1 = a line with two charges (each is printed)
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRIG = os.path.join(ROOT, "src_new", "triggers")
DISSOLVED = {"For Levi", "LEVI", "Levitax", "Levi_062424", "Levi Ataxia", "leviticus"}
WHO = "Agathon"
FOODS = ["a goldenseal root", "a plumbum flake", "a piece of kelp", "a withered piece of kelp", "an aurum flake",
         "a magnesium chip", "a bloodroot leaf", "some prickly ash bark", "a stannum flake", "a ginseng root",
         "a ferrum flake", "a cuprum flake", "a bellwort flower", "a lobelia seed", "an argentum flake",
         "a hawthorn berry", "a calamine crystal", "some bayberry bark", "an arsenic pellet", "an antimony flake",
         "a ginger root", "a potash crystal"]
LINES = ([f"{WHO} eats {f}." for f in FOODS] + [f"{WHO} takes a long drag off his pipe."]
         + [f"{WHO} takes some salve from a vial and rubs it on his {s}." for s in
            ("body", "skin", "head", "torso", "arms", "legs")]
         + [f"{WHO} applies a quicksilver droplet to himself.", f"{WHO} applies a sileris berry to himself."])
# What each kind of line proves absent: erasing these is a proof, not a cure (cure-channels.md, "Blocked by";
# mercury goes with any eat, the herbs triggers).
PROOFS = {"eats": {"anorexia", "mercury"}, "long drag": {"asthma"}, "rubs it on": {"slickness", "bloodfire"},
          "applies a": {"slickness"}}
BRANCHERS = ("onHerbCureV3", "targetAteWrapper", "onSmokeCureV3", "onSalveCureV3", "onTargetTreeV3",
             "onTargetFocusV3", "onPassiveCureV3", "onClassCureV3")
# A line that a pattern matches as well as this one is a catch-all (the prompt trigger, "(.*)"), not a handler.
CONTROL = f"{WHO} whistles a jaunty tune."
# Two charging triggers on one line by design, each with its reason. Keyed by the line and the set of files.
ALLOW = {
    (f"{WHO} takes some salve from a vial and rubs it on his body.",
     frozenset({"src_new/triggers/levi_ataxia/for_levi/leviticus/391_Applied_Body_Skin.lua",
                "src_new/triggers/levi_ataxia/for_levi/leviticus/393_Applied_Torso.lua"})):
        "391 charges the body salve only when neither hypothermia nor a calcified torso is held (391's guard); "
        "393 charges exactly those restorations, with their delay. One application, one cure.",
}
ERASE = re.compile(r"\b(?:erAff|removeAffV3)\(\s*\"(\w+)\"")


def folders(trig=TRIG):
    tree, stack = {}, []
    with open(os.path.join(trig, "_groups.yaml"), encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\r\n")
            m = re.match(r"^(\s*)- name: (.*?)\s*$", line)
            m2 = re.match(r"^(\s*)isActive: (.*?)\s*$", line)
            if m:
                ind, name = len(m.group(1)), m.group(2).strip("'\"")
                while stack and stack[-1]["ind"] >= ind:
                    stack.pop()
                up = stack[-1] if stack else None
                node = {"ind": ind, "path": (up["path"] + "/" if up else "") + name, "on": True, "up": up}
                stack.append(node)
                tree[node["path"]] = node
            elif m2:
                ind = len(m2.group(1))
                while stack and stack[-1]["ind"] >= ind:
                    stack.pop()
                if stack:
                    stack[-1]["on"] = m2.group(2).strip("'\"") in ("yes", "true")
    return tree


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        src = f.read()
    m = re.match(r"^--\[\[mudlet(.*?)\]\]--\r?\n(.*)$", src, re.S)
    return (m.group(1), m.group(2)) if m else (None, None)


def live(head, tree):
    if not re.search(r"\n\s*isActive: 'yes'", head):
        return False
    hm = re.search(r"hierarchy:\r?\n(.*?)\r?\n[A-Za-z]", head, re.S)
    parts = [p for p in re.findall(r"- ([^\r\n]+)", hm.group(1) if hm else "") if p not in DISSOLVED]
    node = tree.get("/".join(parts))
    if node is None:
        return False
    while node:
        if not node["on"]:
            return False
        node = node["up"]
    return True


def patterns(head):
    out = []
    for m in re.finditer(r"^- pattern: (.*)\r?\n\s*type: (\d+)", head, re.M):
        raw = m.group(1).strip()
        if raw.startswith("'") and raw.endswith("'"):
            raw = raw[1:-1].replace("''", "'")
        out.append((raw, int(m.group(2))))
    return out


def matches(pat, typ, line):
    if typ == 0:
        return pat in line
    if typ == 2:
        return line.startswith(pat)
    if typ == 3:
        return line == pat
    try:
        return re.search(pat, line) is not None
    except re.error:
        return False


def kind(line):
    return next(k for k in PROOFS if k in line)


def charges(body, line):
    """What the body charges on this line: the branch calls, and the erases that are not the line's proof."""
    code = "\n".join(l for l in body.splitlines() if not l.strip().startswith("--"))
    got = [b for b in BRANCHERS if re.search(r"\b" + b + r"\b", code)]
    got += [f"erAff({a})" for a in ERASE.findall(code) if a not in PROOFS[kind(line)]]
    return got


def scan(trig=TRIG, root=ROOT):
    tree = folders(trig)
    by = {}
    for path in sorted(glob.glob(os.path.join(trig, "**", "*.lua"), recursive=True)):
        head, body = read(path)
        if head is None or "isMultiline: 'yes'" in head or not live(head, tree):
            continue
        pats = [(p, t) for p, t in patterns(head) if t != 7 and not matches(p, t, CONTROL)]
        for line in LINES:
            if any(matches(p, t, line) for p, t in pats):
                c = charges(body, line)
                if c:
                    by.setdefault(line, []).append((os.path.relpath(path, root).replace("\\", "/"), c))
    return by


def duplicates(by):
    return {line: fs for line, fs in by.items()
            if len(fs) > 1 and (line, frozenset(f for f, _ in fs)) not in ALLOW}


def main():
    bad = duplicates(scan())
    for line, fs in sorted(bad.items()):
        print(f"TWO CHARGES: {line}")
        for f, c in fs:
            print(f"    {f}: {', '.join(c)}")
    print(f"check_cure_lines: {len(LINES)} cure lines, {len(bad)} with more than one charging trigger")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
