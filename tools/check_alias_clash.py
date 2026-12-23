"""One typed command, one alias: Mudlet runs EVERY active alias whose pattern matches the line.

Two aliases that match the same command both act. `tpr` (empty the party's target list) also turned the automatic parry off
(v4.7.805), and the Undead alias of `qll` threw the Runewarden's sword hit out of the queue. Nothing in the client says so.

HOW: from each alias's own pattern a few commands are made that it matches (every alternative, optional parts in and out, one
word for a free slot). Each is tried on every other active alias. A pair that both match must be in ALLOWED, with the reason
that only one of them acts, or that both may. A row of ALLOWED that no longer clashes fails too.

NOT SEEN: two free patterns that meet only on words this tool does not make, and a pattern that Python cannot read (listed).
Pairs inside the mapper's own package (src_new/aliases/mudlet-mapper) are its author's.

    python -B tools/check_alias_clash.py [--check]
"""
import glob
import os
import re
import sys
import warnings

try:
    import re._parser as sre
except ImportError:
    import sre_parse as sre

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OURS = 'levi_ataxia/for_levi/levi_062424/'

# file, file (below OURS, or the mapper's whole path): why only one of the two acts, or why both may.
ALLOWED = [
    ('043_GUT.lua', 'egghunt/001_GET_EGG.lua', '`gu`: dragon form or not'),
    ('046_ENMESH.lua', 'blademaster/002_Evade_Direction.lua', '`en`: Blademaster or not'),
    ('047_REND_RL.lua', 'dragon/002_Rend.lua', '`rrl`: 047 acts at the second stage of ENMESH only'),
    ('048_REND_LL.lua', 'dragon/002_Rend.lua', '`rll`: as 047'),
    ('134_PROP.lua', 'sylvan_things/003_Do_Propagations.lua', '`prop`: Runewarden, Sylvan'),
    ('2h/001_Bastard_Hew.lua', 'undead/002_^q(ll_rl_t_h_ra_la)$.lua', '`qll`: Runewarden or not'),
    ('216_Room_Look.lua', 'mudlet-mapper/mudlet_mapper/010_Room_look.lua',
     '`rl`: both act. Ours sends the game\'s command and blinks our room (v4.7.771), the mapper prints its own record'),
    ('apostate/011_cath.lua', 'psionics/006_Catheris.lua', '`cath`: Apostate, Psion'),
    ('emulation/002_Upheaval.lua', 'oppression/001_Gravehands.lua', '`gr`: Psion; Infernal and Apostate'),
    ('locate_relay/001_Locate_City.lua', 'locate_relay/002_Locate_Enemies.lua', '001 returns at the word `enemies`'),
    ('locate_relay/001_Locate_City.lua', 'locate_relay/005_Locate_Summary.lua', '001 returns at the word `summary`'),
    ('serpent/006_Group_Damage.lua', 'shikudo/009_Group_Damage.lua', '`srd`: Serpent, Monk'),
    ('shaman_system/003_Profile_Switcher.lua', 'shaman_system/004_Create_New.lua', '003 leaves the word `create`'),
    ('shaman_system/003_Profile_Switcher.lua', 'shaman_system/005_Bashing_Type.lua', '003 leaves the word `bash`'),
]
CAP = 300  # commands made from one pattern


def commands(tokens):
    """Commands that a parsed pattern matches: a sample, not all."""
    out = ['']
    for op, arg in tokens:
        op = str(op)
        if op == 'LITERAL':
            part = [chr(arg)]
        elif op == 'BRANCH':
            part = [c for branch in arg[1] for c in commands(branch)]
        elif op == 'SUBPATTERN':
            part = commands(arg[3])
        elif op in ('MAX_REPEAT', 'MIN_REPEAT', 'POSSESSIVE_REPEAT'):
            low, _, inner = arg
            part = ([''] if low == 0 else []) + [c * max(low, 1) for c in commands(inner)]
        elif op == 'IN':
            part = []
            for kind, value in arg:
                kind = str(kind)
                if kind == 'NEGATE':
                    part = ['~']
                    break
                if kind == 'LITERAL':
                    part.append(chr(value))
                elif kind == 'RANGE':
                    part.append(chr(value[0]))
                else:
                    part.append({'CATEGORY_DIGIT': '7', 'CATEGORY_SPACE': ' ', 'CATEGORY_WORD': 'bob'}.get(str(value), '~'))
        elif op == 'ANY':
            part = ['bob']
        else:  # an anchor or a look-around: it takes no text (the caller tries each command on the pattern itself)
            part = ['']
        out = [a + b for a in out for b in part][:CAP]
    return out


def read_aliases(root):
    """[(path, regex text, compiled)], [paths that Python cannot read]"""
    out, bad, seen = [], [], set()
    base = os.path.join(root, 'src_new', 'aliases')
    for path in sorted(glob.glob(os.path.join(base, '**', '*.lua'), recursive=True)):
        with open(path, encoding='utf-8') as handle:
            whole = handle.read()
        head = whole.split(']]--')[0]
        name = os.path.relpath(path, base).replace('\\', '/')
        found = re.search(r'^regex: (.*)$', head, re.M)
        if not found or not re.search(r"^  isActive: ['\"]?yes", head, re.M):
            continue
        text = found.group(1).strip()
        if len(text) > 1 and text[0] == text[-1] == "'":
            text = text[1:-1].replace("''", "'")
        elif len(text) > 1 and text[0] == text[-1] == '"':
            text = text[1:-1].replace('\\\\', '\\')
        # echo/ is not shipped; the build ships one of two identical copies in one group.
        if not text or name.startswith('echo/') or (os.path.basename(name), whole) in seen:
            continue
        seen.add((os.path.basename(name), whole))
        flags = 0
        early = re.match(r'^(\^?)\(\?i\)', text)
        if early:
            text, flags = early.group(1) + text[early.end():], re.I
        try:
            out.append((name, text, re.compile(text, flags)))
        except re.error:
            bad.append(name)
    return out, bad


def clashes(aliases):
    """{(path, path): a command that both match}"""
    out = {}
    for name, text, pattern in aliases:
        with warnings.catch_warnings():
            warnings.simplefilter('ignore')
            made = commands(sre.parse(text))
        for command in made:
            if not pattern.search(command):
                continue
            for other, _, rival in aliases:
                if other == name or ('mudlet-mapper/' in name and 'mudlet-mapper/' in other):
                    continue
                if rival.search(command):
                    out.setdefault(tuple(sorted((name, other))), command)
    return out


def judge(found, allowed):
    """(clashes with no row, rows with no clash)"""
    def row_of(pair):
        for row in allowed:
            paths = [p if p.startswith('mudlet-mapper/') else OURS + p for p in row[:2]]
            if tuple(sorted(paths)) == pair:
                return row
        return None
    used = {pair: row_of(pair) for pair in found}
    return ({p: c for p, c in found.items() if not used[p]}, [r for r in allowed if r not in used.values()])


def main():
    aliases, bad = read_aliases(ROOT)
    if not aliases:
        print('check_alias_clash: NOT RUN -- no alias under src_new/aliases. Nothing was checked.')
        return 1
    new, stale = judge(clashes(aliases), ALLOWED)
    for (a, b), command in sorted(new.items()):
        print('  `%s` runs both %s and %s' % (command, a, b))
    for row in stale:
        print('  no clash any more, delete the row: %s, %s' % row[:2])
    for name in bad:
        print('  not read: %s' % name)
    if new or stale:
        print('check_alias_clash: FAIL -- %d command(s) with two aliases, %d stale row(s). Make one pattern leave the command to the '
              'other, or let each act for its own class and add the pair to ALLOWED.' % (len(new), len(stale)))
        return 1
    print('check_alias_clash: OK -- %d active aliases, %d allowed pairs, %d not read.' % (len(aliases), len(ALLOWED), len(bad)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
