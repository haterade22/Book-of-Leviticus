"""The chat filter for fight logs: other players' words never go into git or kb/raw.

A Python port of the chat rules of the fight-log Share cleaner (`S.clean` in
src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua; docs: .claude/projects/fight-log/README.md).
ONE helper for the importer (tools/fightlog_import.py), the one-time rewrite (`python tools/chat_filter.py --rewrite`)
and the gate (tools/check_chat_in_raw.py). The rules, in the order the Lua applies them, for each game row (kind `|`):

  1. a GMCP mark: a `C <channel>` row (no words) marks the next `|` or `P` row as a piece of a channel message; both go;
  2. speech: a row that opens with `(`, holds a quote (ASCII, backtick, curly, full-width) or a word of speech
     (say, tells, shouts, whispers, ...) goes. A quote that is open goes on to its closing quote (QUOTE_MAX rows, a prompt
     between does not close it); a line that ends in a comma has its words on the next rows to a prompt (COMMA_MAX);
     the speaker alone on the row before (a wrapped name, no closing punctuation) goes too;
  3. `Name: words` (a head of at most 30 characters that opens with a letter: a numbered list "3: a paragon" is not a speaker)
     except the game's system heads (COLON_OK) and the families of our own configuration;
  4. a row that opens with a bracket tag, except the game's own (TAG_OK) and the two server-side echoes of OUR configuration
     that the timing tools read (`[System]:` queue rows and `[Curing]:` rows: our own words, not another player's).

Not ported: the Share cleaner's families of the game's answers to our configuration (queue, curing, target) and the echo of
our own commands. They are our plan, not chat, and the analysis tools read them.

Prompts (`P`) are never judged, as in the Lua. Every other kind (`>`, `+aff`, `#` and so on) is never chat.
Everything is ASCII-folded in the test only: the rows are kept byte for byte.

    python tools/chat_filter.py --count            # rows that the filter would remove from kb/raw/logs/ours/*.log
    python tools/chat_filter.py --rewrite          # the one-time rewrite (docs/adrs/003-chat-out-of-raw-logs.md)
"""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OURS_DIR = os.path.join(ROOT, "kb", "raw", "logs", "ours")
NOTE = "# chat rows removed: "
QUOTE_MAX = 60   # S.QUOTE_MAX
COMMA_MAX = 6    # S.COMMA_MAX
ROW = re.compile(r"^(\d\d:\d\d:\d\d\.\d\d\d) (\S+) ?(.*)$")
TALK_WORDS = frozenset(
    "say says tell tells shout shouts yell yells whisper whispers exclaim exclaims ask asks sing sings mutter mutters "
    "scream screams reply replies emote utter utters murmur murmurs bellow bellows hiss hisses rasp rasps".split())
COLON_OK = frozenset(["Balance used", "Equilibrium used", "Health lost", "Mana lost", "Syntax", "Primary", "Conditionals",
                      "A trigger", "A result", "A bonus conditional", "A bonus result"])
TAG_OK = ("[Rage]: ", "[Type MORE if you wish to ", "[File continued via MORE")
TAG_OURS = ("[System]: ", "[Curing]")
# The Share cleaner's families of the game's answers to OUR configuration (S.OURS). Not chat, so not removed here; but the Lua
# drops them BEFORE it looks for a wrapped speaker, so they are never the row before a chat row. Used only for that test.
OURS = [re.compile(p) for p in (
    r"^\[System\]: .*?[Qq]ueue", r"^\[System\]: Running", r"^\[System\]: Added ", r"^\[System\]: Inserted", r"^\[System\]: .*?ommand",
    r" was added to your .+? queue\.$", r" was removed from your .+? queue\.$", r"^Your .+? queue is ", r"^You have no .+? queue",
    r"^Queued ", r"^Inserted ",
    r"^\[Curing\]", r"^You have set the '[^']*' [A-Za-z]+ to the -?\d+ priority\.$", r"^You may not set a priority",
    r"^All your [A-Za-z]+ priorities", r"^Now prioritising the ", r"^You will now ", r"^You will attempt to ",
    r"curing threshold set to", r"^Curing [A-Za-z]+\.$", r"^Curing aids:", r"^You are no longer parrying", r"^You will no longer ",
    r"^Your target is now: ", r" is already an enemy\.$", r" is now one of your enem", r" is not currently an ally\.$",
    r" is already one of your allies", r" is now one of your allies", r"^You declare that ",
    r"^You have reached your maximum of \d+ allies/enemies", r"^You have the following enemies:",
    r"^You have the following allies:", r"^You have currently used \d+ enem", r"^Enemies of the ", r"^Allies of the ",
    r" is no longer one of your enem", r" is no longer one of your allies")]
_ANSI = re.compile(r"\x1b\[[0-9;:?<=>]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*\x07|\x1b\][^\x07\x1b]*\x1b\\|\x1b.")
_QUOTES = re.compile("[\"`\u2018\u2019\u201c\u201d\uff02\uff07]")
_HEAD = re.compile(r"^([A-Za-z][A-Za-z0-9' .\-]*?): ")
_WORD = re.compile(r"[A-Za-z]+")


def norm(text):
    """The text the rules read: no ANSI/ESC codes, no blanks in front (S.norm), no line end (the logs have CRLF)."""
    return _ANSI.sub("", text).lstrip(" \t\r\n\f\v\u00a0").rstrip("\r\n")


def quote_count(t):
    return len(re.findall("[\"]", t))


ALIAS_ECHO = re.compile(r'^Alias "[^"]*" will now ')


def speech(t):
    if ALIAS_ECHO.search(t):   # our own alias, echoed by the game with quotes; no one's words
        return False
    if t.startswith("(") and ")" in t:
        return True
    if _QUOTES.search(t):
        return True
    if any(w in TALK_WORDS for w in (x.lower() for x in _WORD.findall(t))):
        # "say Duanatharan. was added to your equilibrium queue." is the game's echo of OUR queue, not a word of anyone's. The
        # Share cleaner drops it (its family `queue` comes in the same pass); here the timing tools count it, so only the verb is
        # forgiven, never a paren, a quote or an open quote.
        return not any(p.search(t) for p in OURS)
    return False


def colon_or_tag(t):
    """'colon' or 'tag' when the row is `Name: words` or an unreviewed bracket tag, else None (S.family, chat part only)."""
    if t.startswith("["):
        if t.startswith(TAG_OK) or t.startswith(TAG_OURS):
            return None
        return "tag"
    if any(p.search(t) for p in OURS):   # S.family tests the families of OUR configuration first: "Your target is now: X" is ours
        return None
    m = _HEAD.match(t)
    if m and len(m.group(1)) <= 30 and m.group(1) not in COLON_OK and not re.match(r"^Slot \d+$", m.group(1)):
        return "colon"
    return None


def never_a_speaker(t):
    """A row that the Lua drops by its other rules before the speaker test, so it is never `out[#out]` there."""
    if t.startswith("[") and not t.startswith(TAG_OK):
        return True
    return any(p.search(t) for p in OURS)


def filter_lines(lines, keep=None):
    """lines: the rows of one log (no line ends). Returns (kept lines, number of rows removed, {rule: count}).
    A kept row is returned unchanged (a trailing CR stays on it). A header line is never touched.
    `keep` (optional list) is filled with one bool for each input line: True when the line is kept."""
    out = []            # kept lines, with None for a removed speaker
    origin = []         # the input index of each entry of out
    gp = []             # indexes into out of the kept `|`/`P` rows, with kind and text
    rules = {}
    dropped = 0
    chat_next = False
    open_ = None        # {"quote": bool, "n": int}

    def count(rule):
        nonlocal dropped
        dropped += 1
        rules[rule] = rules.get(rule, 0) + 1

    for line_no, line in enumerate(lines):
        m = ROW.match(line) if not line.startswith("#") else None
        if not m:
            out.append(line)
            origin.append(line_no)
            continue
        kind, text = m.group(2), m.group(3)
        if kind == "C":
            chat_next = True
            count("mark")
            continue
        if kind not in ("|", "P"):
            out.append(line)
            origin.append(line_no)
            continue
        t = norm(text)
        chat = chat_next
        chat_next = False
        rule = None
        if kind == "P" and open_ is not None and not open_["quote"]:
            open_ = None
        if open_ is not None and kind == "|":
            rule = "continued"
            if open_["quote"]:
                open_ = {"quote": True, "n": open_["n"] - 1} if (quote_count(t) % 2 == 0 and open_["n"] > 1) else None
            else:
                open_ = {"quote": False, "n": open_["n"] - 1} if open_["n"] > 1 else None
        elif chat or (kind == "|" and speech(t)) or (kind == "P" and chat):
            rule = "mark" if chat else "speech"
            if quote_count(t) % 2 == 1:
                open_ = {"quote": True, "n": QUOTE_MAX}
            elif re.search(r",\s*$", t):
                open_ = {"quote": False, "n": COMMA_MAX}
            else:
                open_ = None
            if gp:
                idx, k, prev = gp[-1]
                if k == "|" and not re.search(r"[.!?:]\s*$", prev):
                    out[idx] = None
                    gp.pop()
                    count("wrapped speaker")
        elif kind == "|":
            rule = colon_or_tag(t)
        if rule:
            count(rule)
        else:
            out.append(line)
            origin.append(line_no)
            if not never_a_speaker(t):
                gp.append((len(out) - 1, kind, t))
    if keep is not None:
        keep[:] = [False] * len(lines)
        for x, i in zip(out, origin):
            if x is not None:
                keep[i] = True
    return [x for x in out if x is not None], dropped, rules


def filter_text(text):
    """A whole log as text. Returns (new text, removed, rules). An old `# chat rows removed:` line is folded into the new one.
    Every kept row keeps its own bytes and line end; with nothing removed and no old note the text is unchanged."""
    ends = text.endswith("\n")
    lines = text.split("\n")
    if ends:
        lines.pop()
    cr = "\r" if lines and lines[0].endswith("\r") else ""
    old = 0
    body = []
    for ln in lines:
        if ln.startswith(NOTE):
            old += int(ln[len(NOTE):].strip() or 0)
        else:
            body.append(ln)
    kept, dropped, rules = filter_lines(body)
    total = old + dropped
    if total:
        at = 0                       # right after the two header rows (`# LEVI fight log`, `# rows:`)
        while at < len(kept) and at < 2 and kept[at].startswith("# "):
            at += 1
        kept.insert(at, NOTE + str(total) + cr)
    return "\n".join(kept) + ("\n" if ends else ""), dropped, rules


def chat_rows(text):
    """How many rows of this log the filter classes as chat (the gate counts these)."""
    return filter_lines([ln for ln in text.split("\n") if not ln.startswith(NOTE)])[1]


def read(path):
    with open(path, "rb") as fh:
        return fh.read().decode("utf-8", errors="surrogateescape")


def write(path, text):
    with open(path, "wb") as fh:
        fh.write(text.encode("utf-8", errors="surrogateescape"))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--count", action="store_true", help="count the rows that would go; change nothing")
    ap.add_argument("--rewrite", action="store_true", help="the one-time rewrite of kb/raw/logs/ours/*.log")
    ap.add_argument("--dir", default=OURS_DIR)
    args = ap.parse_args()
    if not (args.count or args.rewrite):
        ap.error("give --count or --rewrite")
    total = 0
    by_rule = {}
    for path in sorted(glob.glob(os.path.join(args.dir, "*.log"))):
        new, n, rules = filter_text(read(path))
        for k, v in rules.items():
            by_rule[k] = by_rule.get(k, 0) + v
        total += n
        print(f"{os.path.basename(path)}: {n}")
        if args.rewrite and n:
            write(path, new)
    print(f"total rows {'removed' if args.rewrite else 'to remove'}: {total}; by rule: {by_rule}")


if __name__ == "__main__":
    main()
