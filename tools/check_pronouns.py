"""A pronoun is any pronoun: a line about another player must not name he/she/his/her only.

The game has THREE genders. Its own emote table (kb/raw/help/3.6_emoting-and-the-emote-command.txt,
lines 74-78) gives every form:  he/she/fae,  him/her/faen,  himself/herself/faenself,  his/her/faes,
his/hers/faes.  Captured lines show them: "Faes features are obscured", "fae lets out a wail of
torment", "faes horrified expression" (kb/raw/logs).  A trigger that lists he/she or his/her only
never fires on a fae player, and fails silently (the damage-tracking trigger of the Blademaster did
exactly that until it was changed to `\\w+`: .claude/classes/blademaster.md, "faes").

THE CONVENTION (the maintainer, 2026-12-17: "we should just regex them to capture it not matter the
sex"): in a regex, EVERY slot lists the game's three forms, and nothing wider:
    he|she|fae      his|her|faes      him|her|faen      himself|herself|faenself      hers: hers|faes
An existing group keeps its capturing-ness and its order: `(his|her)` becomes `(his|her|faes)`, and
`(?:he|she)` becomes `(?:he|she|fae)`, so every later capture keeps its number.  `\\w+` is NOT used:
it matches any word and the match would no longer be about a pronoun.  In a Lua pattern (no
alternation) the slot is `%a+`.  "they" is not added: the game never sends it (UNCAPTURED).

WHAT IT FINDS (all under src_new/triggers and src_new/scripts):
  1. TRIGGER PATTERNS (the YAML `patterns:` of each trigger header) of type 1 (regex) that name
     a gendered pronoun in a line about another player: a player slot (`\\w+`, `(.+)`, ...) or an explicit
     he|she choice makes it a player line.  A bare pronoun in fixed text with no player slot is
     about a denizen or about us and is counted as FIXED, not flagged.  Types 0, 2 and 3 are plain text:
     they cannot hold a player name, so they are FIXED too (tools/check_wrap.py already refuses regex
     text in them, so a `(his|her)` there cannot hide).
  2. LUA STRING LITERALS in code (comments skipped) that are compared or matched:  `x == name .. " ... his ..."`,
     `:match("... her ...")`, `find`, `gmatch`, `gsub`, `rex`, a `temp*Trigger` pattern.  A gendered word in
     one is a violation: write `%a+` in the slot.

A slot is agnostic when the same or an enclosing group also holds the fae form (or `\\w+` / `%a+`).

    python -B tools/check_pronouns.py            # the census: counts and a list by file:line
    python -B tools/check_pronouns.py --check    # the gate: fails on a violation that is not in EXEMPT
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'src_new'
SCAN_DIRS = (SRC / 'triggers', SRC / 'scripts')

# A gendered word, or the compact forms the patterns use for one.
GEN = re.compile(r"(?<![A-Za-z])(?:he|she|his|her|hers|him|himself|herself)(?![A-Za-z])|h\(\?:is\|er\)", re.I)
# The fae family: what makes a slot agnostic.
FAE = re.compile(r"(?<![A-Za-z])(?:fae|faes|faen|faenself)(?![A-Za-z])|\\w\+|%a\+", re.I)
# A slot that names a player: the capture of a name.
PLAYER_SLOT = re.compile(r"\\w\+|\(\.[+*]\??\)|\[\\w'\\-\]\+|\\S\+|\[A-Z\]\[a-z\]\+|(?<!\\)\.[+*]")
BRANCH_WORD = re.compile(r"^(?:\?:)?\s*(?:he|she|his|her|hers|him|himself|herself)\s*$", re.I)

# Reviewed lines that stay gendered on purpose: (file relative to src_new, the text) -> why.
EXEMPT = {}

YAML_PATTERN = re.compile(r"- pattern: ('(?:[^']|'')*'|[^\n]*(?:\n[ \t]+(?!type:)[^\n]*)*)\n\s+type: (\d)")


def groups(text):
    """[(start, end)] of every (...) in a regex, innermost last; escapes and [classes] skipped."""
    out, stack, i, in_cls = [], [], 0, False
    while i < len(text):
        c = text[i]
        if c == '\\':
            i += 2
            continue
        if in_cls:
            in_cls = c != ']'
        elif c == '[':
            in_cls = True
        elif c == '(':
            stack.append(i)
        elif c == ')' and stack:
            out.append((stack.pop(), i + 1))
        i += 1
    return out


def regex_slots(raw):
    """[(start, end, word, ok, in_choice)] for each gendered token of a regex pattern."""
    spans = groups(raw)
    res = []
    for m in GEN.finditer(raw):
        enclosing = [s for s in spans if s[0] <= m.start() and m.end() <= s[1]]
        ok = any(FAE.search(raw[s[0]:s[1]]) for s in enclosing)
        choice = False
        for s, e in enclosing:
            body = re.sub(r'^\((?:\?:)?', '', raw[s:e])[:-1]
            if '|' in body and sum(1 for b in body.split('|') if BRANCH_WORD.match(b)) >= 2:
                choice = True
        res.append((m.start(), m.end(), m.group(0), ok, choice))
    return res


def trigger_findings(path, text):
    """(line, kind, status, pattern) for each trigger pattern of this file that names a gendered pronoun."""
    header = text.split(']]--')[0]
    inactive = bool(re.search(r"isActive: '?no\b", header))
    found = []
    for m in YAML_PATTERN.finditer(header):
        raw, typ = m.group(1), m.group(2)
        if raw.startswith("'"):
            raw = raw[1:-1].replace("''", "'")
        line = header.count('\n', 0, m.start()) + 1
        if not GEN.search(raw):
            continue
        shown = re.sub(r'\s*\n\s*', ' ', raw)
        if typ != '1':
            found.append((line, 'trigger type ' + typ, 'FIXED', shown))
            continue
        slots = regex_slots(raw)
        player = bool(PLAYER_SLOT.search(raw)) or any(s[4] for s in slots)
        bad = [s for s in slots if not s[3]]
        if not bad:
            found.append((line, 'trigger regex', 'OK', shown))
        elif not player:
            found.append((line, 'trigger regex', 'FIXED', shown))
        else:
            found.append((line, 'trigger regex', 'VIOLATION', shown))
    return found


def code_lines(body, first_line):
    """(line number, code without comments) for a Lua body."""
    block = False
    for n, line in enumerate(body.split('\n'), first_line):
        out, i, q = [], 0, None
        while i < len(line):
            two = line[i:i + 2]
            if block:
                if line[i:i + 2] == ']]':
                    block, i = False, i + 2
                else:
                    i += 1
                continue
            c = line[i]
            if q:
                out.append(c)
                if c == '\\':
                    out.append(line[i + 1:i + 2])
                    i += 1
                elif c == q:
                    q = None
            elif two == '--':
                if line[i:i + 4] == '--[[':
                    block, i = True, i + 4
                    continue
                break
            else:
                out.append(c)
                if c in '"\'':
                    q = c
            i += 1
        yield n, ''.join(out)


LITERAL = re.compile(r'"((?:[^"\\]|\\.)*)"|\'((?:[^\'\\]|\\.)*)\'')
MATCH_CALL = re.compile(r"(?:match|find|gmatch|gsub|Trigger|Regex|rex\.\w+)\s*\(\s*(?:[^\"'()]*,\s*)?$")
COMPARE = re.compile(r"(?:==|~=)\s*(?:[\w\.\[\]]+\s*\.\.\s*)?$")


def lua_findings(path, text):
    """(line, kind, status, literal) for each compared or matched string literal with a gendered word."""
    if text.startswith('--[[mudlet'):
        head, _, body = text.partition(']]--')
        first = head.count('\n') + 1
    else:
        body, first = text, 1
    found = []
    for n, code in code_lines(body, first):
        for m in LITERAL.finditer(code):
            lit = m.group(1) if m.group(1) is not None else m.group(2)
            if not GEN.search(lit):
                continue
            before = code[:m.start()]
            if MATCH_CALL.search(before) or COMPARE.search(before):
                found.append((n, 'lua literal', 'VIOLATION', lit))
    return found


def census():
    rows = []
    for base in SCAN_DIRS:
        for path in sorted(base.rglob('*.lua')):
            text = path.read_text(encoding='utf-8', errors='replace')
            rel = path.relative_to(SRC).as_posix()
            found = lua_findings(path, text)
            if '/triggers/' in '/' + rel:
                found += trigger_findings(path, text)
            for line, kind, status, shown in found:
                if status == 'VIOLATION' and (rel, shown) in EXEMPT:
                    status = 'EXEMPT'
                rows.append((rel, line, kind, status, shown))
    return rows


def main(argv):
    rows = census()
    counts = {}
    for _, _, _, status, _ in rows:
        counts[status] = counts.get(status, 0) + 1
    bad = [r for r in rows if r[3] == 'VIOLATION']
    stale = sorted(k for k in EXEMPT if not any(r[0] == k[0] and r[4] == k[1] and r[3] == 'EXEMPT' for r in rows))
    if '--check' in argv:
        if not sum(1 for b in SCAN_DIRS for _ in b.rglob('*.lua')):
            print('check_pronouns: NOT RUN -- no .lua file under src_new/triggers and src_new/scripts. Nothing was checked.')
            return 2
        for rel, line, kind, _, shown in bad:
            print('  %s:%d  %s  %s' % (rel, line, kind, shown[:100]))
        for rel, shown in stale:
            print('  EXEMPT row with no such line (remove it): %s  %s' % (rel, shown[:80]))
        if bad or stale:
            print('check_pronouns: FAIL -- %d slot(s) name he/she (his/her, him/her) and not the fae form. The game has three genders '
                  '(kb/raw/help/3.6_emoting-and-the-emote-command.txt): write (?:he|she|fae), (?:his|her|faes), (?:him|her|faen), '
                  '(?:himself|herself|faenself) in a regex, %%a+ in a Lua pattern. tools/check_pronouns.py has the convention.' % len(bad))
            return 1
        print('check_pronouns: OK -- %d agnostic, %d fixed text (denizen, us, plain text), %d exempt; no gendered-only slot.'
              % (counts.get('OK', 0), counts.get('FIXED', 0), counts.get('EXEMPT', 0)))
        return 0
    print('check_pronouns census: %s' % ', '.join('%s %d' % kv for kv in sorted(counts.items())))
    for rel, line, kind, status, shown in rows:
        if status in ('VIOLATION', 'EXEMPT') or '--all' in argv:
            print('%-9s %s:%d  [%s]  %s' % (status, rel, line, kind, shown[:110]))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
