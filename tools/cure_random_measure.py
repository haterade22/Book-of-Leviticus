"""Which affliction does one eat, smoke or salve cure, when we hold several that it can cure?

Measured on OUR cures: GMCP `=aff` (the full set), `+aff` and `-aff` rows of our raw wade records (.gz) and fight logs.
GMCP comes before the text, so the `-aff` of a cure is the row just BEFORE `You eat ...` (within 0.25 s).
Usage: python -B tools/cure_random_measure.py <file.log|file.log.gz> ...
First run 2026-12-16 (kb/afflictions/README.md, section 3): the same held set gives different cures, so the cure inside a
group is RANDOM, not the server's list order and not our curing priority.
Smoke (the pipe's mineral is in our own line) and salve (the spot is in our line, the salve is not: a row counts only when
every held candidate at that spot belongs to ONE salve) added the same day for the V3 fix (CONFLICTS #107).
"""
import gzip, re, sys, collections

CURES = {  # mineral -> afflictions it cures (kb/afflictions/catalog.md, the Eat rows)
    "aurum": {"asthma", "clumsiness", "weariness", "sensitivity", "healthleech", "parasite"},
    "plumbum": {"impatience", "stupidity", "dizziness", "shyness", "epilepsy", "depression", "shadowmadness", "laxity"},
    "argentum": {"recklessness", "vertigo", "hypochondria", "loneliness", "claustrophobia", "agoraphobia", "masochism", "paranoia", "hallucinations", "generosity", "pacifism", "dementia"},
    "ferrum": {"nausea", "addiction", "haemophilia", "darkshade", "lethargy", "flushings", "scytherus"},
    "magnesium": {"paralysis", "slickness"},
    "calamine": {"rebbies", "brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg"},
}
# The pipes (kb/afflictions/afflictions.json, cure_options "smoke <herb>").
SMOKES = {
    "realgar": {"disloyalty", "hellsight", "manaleech", "slickness"},
    "valerian": {"disloyalty", "hellsight", "manaleech", "slickness"},
    "cinnabar": {"aeon", "dazed", "deadening", "earworm", "tension", "unweavingspirit"},
    "elm": {"aeon", "dazed", "deadening", "earworm", "tension", "unweavingspirit"},
}
# The salves at each spot (afflictions.json, cure_options "apply <salve> to <spot>"); the line names the spot only.
SALVES = {
    "body": {"epidermal": {"anorexia", "itching"}, "mending": {"burning", "selarnia"},
             "restoration": {"calcifiedtorso", "heartseed", "hypothermia", "internalbleeding", "mildtrauma", "serioustrauma"}},
    "head": {"epidermal": {"blindness", "deafness", "slashedthroat", "stuttering"}, "mending": {"crushedthroat", "dazzled"},
             "restoration": {"calcifiedskull", "concussion", "damagedhead", "laceratedthroat", "mangledhead", "tonguetied"}},
    "skin": {"caloric": {"frostbite", "frozen", "shivering"}},
    "arms": {"mending": {"brokenleftarm", "brokenrightarm"}},
    "legs": {"mending": {"brokenleftleg", "brokenrightleg"}},
}
EAT = re.compile(r"You eat an? (aurum|plumbum|argentum|ferrum|magnesium|calamine)")
SMOKE = re.compile(r"You take a long drag of (\w+) off your pipe")
APPLY = re.compile(r"You take out some salve and quickly rub it on your (\w+)\.")
ROW = re.compile(r"^(\d\d):(\d\d):(\d\d)\.(\d{3}) (\S+) ?(.*)$")


def _group(x):
    """-> (label, the afflictions that one cure can take) for our own cure line, or None."""
    m = EAT.search(x)
    if m:
        return m.group(1), CURES[m.group(1)]
    m = SMOKE.search(x)
    if m and m.group(1) in SMOKES:
        return "smoke " + m.group(1), SMOKES[m.group(1)]
    m = APPLY.search(x)
    if m and m.group(1) in SALVES:
        return "apply " + m.group(1), set().union(*SALVES[m.group(1)].values())
    return None


def _one_salve(spot, cand):
    """The salve whose group holds every candidate, or None (then the salve, not the cure, was a choice)."""
    for salve, affs in SALVES[spot].items():
        if cand <= affs:
            return salve
    return None


def measure(paths):
    results = collections.defaultdict(collections.Counter)
    for path in paths:
        op = gzip.open if path.endswith(".gz") else open
        rows = []
        with op(path, "rt", encoding="utf-8", errors="replace") as f:
            for ln in f:
                m = ROW.match(ln.rstrip("\n"))
                if m:
                    rows.append((int(m[1]) * 3600 + int(m[2]) * 60 + int(m[3]) + int(m[4]) / 1000, m[5], m[6]))
        held, snap = set(), []
        for t, k, x in rows:
            if k == "=aff":
                held = set(x.split())
            elif k == "+aff":
                held.add(x.strip())
            elif k == "-aff":
                snap.append((t, set(held), x.strip()))
                held.discard(x.strip())
            elif k == "|":
                g = _group(x)
                if not g:
                    continue
                label, cures = g
                recent = [(st, hs, a) for st, hs, a in snap[-6:] if t - st <= 0.25 and a in cures]
                if len(recent) != 1:
                    continue
                st, hs, a = recent[0]
                cand = hs & cures
                if label.startswith("apply "):
                    salve = _one_salve(label[6:], cand)
                    if not salve:
                        continue
                    label = "%s (%s)" % (label, salve)
                if len(cand) >= 2:
                    results[(label, frozenset(cand))][a] += 1
    return results


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    for (label, cand), c in sorted(measure(argv).items(), key=lambda kv: -sum(kv[1].values())):
        n = sum(c.values())
        if n >= 3:
            print("%-22s held %-40s n=%3d  cured: %s" % (label, ",".join(sorted(cand)), n,
                                                       ", ".join("%s %d" % kv for kv in c.most_common())))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
