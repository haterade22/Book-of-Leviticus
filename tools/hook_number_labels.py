#!/usr/bin/env python3
"""Stop hook: block a final reply that carries a quantitative claim with no label.

The cause (repeat-fault record, cause `unchecked-number`, 3 escapes on 2026-12-16): numbers that back a decision reached the maintainer
before a blind re-derive. The rule lived only in docs/ai-includes/agent-brief.md ("Numbers that back a decision"). This hook is its nudge.

HOW IT RUNS  Claude Code starts it when the model is about to stop (settings: `Stop`), with JSON on stdin: `session_id`, `transcript_path`
(JSONL), `stop_hook_active`, `cwd`. It finds the last assistant text message of the transcript. Output `{"decision":"block","reason":...}`
on stdout (exit 0) makes the model continue with the reason; no output allows the stop. When `stop_hook_active` is true the model is already
continuing after a block: the hook allows, so it never loops.

WHAT IT FLAGS  `N of M`, `N/M` (not a path, date, time or version), `N%`, `N per wade|fight|hour`. A claim passes when its sentence (a
bullet or a table row is one unit) carries `[checked: ...]`, UNCHECKED, UNVERIFIED, OURS, BASE, ANOTHER PLAYER, or a source path (`kb/...`,
`docs/...`, `tools/...`, `file.py:123`). Exempt: code blocks and inline code, quoted lines (`>`), CI result rows (`Passed: N  Failed: 0`,
`N PASS, 0 FAIL`, `Ready to push`), version numbers, and counts of our own work items ("3 of 4 tests", "2 releases").

IT FAILS OPEN  Any error: allow, and one `error` run line. Every run writes one run line (control `number-labels`; result pass, block or
error) into `.wades/repeats/hook-number-labels.jsonl` (folder: env LEVI_REPEATS, else `<parent of the repository>/.wades/repeats`).
No network. Under 1 s (the transcript is read from its end).

    python -B tools/hook_number_labels.py --judge "text"        print the claims that would block (exit 2 = block)
    python -B tools/hook_number_labels.py --replay FILE [N]     the last N assistant text messages of a transcript: counts and phrases only
Tests: tools/test_hook_number_labels.py.
"""
import json
import os
import re
import sys
import time
import uuid

CONTROL = "number-labels"
MAX_CLAIMS = 5

CLAIM = [
    re.compile(r"(?<![\w./:-])\d(?:,\d{3}|\d)*(?:\.\d+)?\s+of\s+\d(?:,\d{3}|\d)*(?:\.\d+)?(?![\w/:-])"),                    # 10 of 15
    re.compile(r"(?<![\w./:\\-])\d{1,6}/\d{1,6}(?![\w/.:\\-])"),                                              # 10/15 (a path or a date has more parts)
    re.compile(r"(?<![\w.])\d(?:,\d{3}|\d)*(?:\.\d+)?\s?%"),                                                          # 40%
    re.compile(r"(?<![\w.])\d(?:,\d{3}|\d)*(?:\.\d+)?\s+(?:times\s+)?per\s+(?:wade|fight|hour)s?\b", re.I),           # 3 per wade
]
LABEL = re.compile(r"\[checked:|\bUNCHECKED\b|\bUNVERIFIED\b|\bOURS\b|\bBASE\b|\bANOTHER PLAYER\b"
                   r"|\b(?:kb|docs|tools|src_new|\.claude|\.wades)/[\w./-]+|\b[\w-]+\.(?:py|lua|md|json|jsonl|txt|yaml|yml|sh):\d+")
CI_ROW = re.compile(r"\bPassed:\s*\d+|\bFailed:\s*\d+|\b\d+\s+PASS\b|\b\d+\s+FAIL\b|Ready to push|^\s*Review:|\bNOT YET\b|\bexit (?:code )?\d+\b", re.I)
WORK = re.compile(r"^\W*(?:[a-z-]+\s+){0,2}(?:unit |lua |ci |new |more |failing |passing |test |python )*"
                  r"(?:tests?|test files?|releases?|files?|steps?|commits?|versions?|scripts?|hooks?|tasks?|rows?|checks?|gates?|docs?|edits?|"
                  r"tags?|agents?|sessions?|lines|runs?|cases?|controls?|changes|fixes|bugs?|findings?|claims?|numbers?|messages?|reviews?|"
                  r"proofs?|live|packages?|tools?|pages?|entries|sites?|callers?|consumers?|items?|sections?|phases?|stages?|waves?)\b", re.I)
PASSING = re.compile(r"\b(?:pass(?:es|ed)?|CI|suite|green|ok)\b", re.I)
SAME = re.compile(r"^(\d(?:,\d{3}|\d)*)\s+of\s+(\d(?:,\d{3}|\d)*)$")
VERSION = re.compile(r"\bv?\d+\.\d+\.\d+\b")
FENCE = re.compile(r"```.*?(?:```|\Z)", re.S)
INLINE = re.compile(r"`[^`\n]*`")
SENTENCE = re.compile(r"(?<=[.!?])\s+(?=[A-Z\[(\"'`*_])")
BULLET = re.compile(r"^\s*(?:[-*+]\s|\d+[.)]\s|\||#)")


def units(text):
    """Pieces of the reply that are judged on their own: a bullet, a table row, a heading, or one sentence of a prose line."""
    text = FENCE.sub("\n", text)
    out = []
    for line in text.split("\n"):
        if not line.strip() or line.lstrip().startswith(">"):
            continue
        if BULLET.match(line):
            out.append(line)
        else:
            out.extend(SENTENCE.split(line))
    return out


def claims(text):
    """The unlabeled quantitative claims of a reply: a list of matched phrases."""
    found = []
    for unit in units(text):
        if LABEL.search(unit) or CI_ROW.search(unit):
            continue
        plain = VERSION.sub(" ", unit)
        plain = INLINE.sub(" `` ", plain)
        for pat in CLAIM:
            for m in pat.finditer(plain):
                after = plain[m.end():m.end() + 40]
                if WORK.match(after) and "%" not in m.group(0):
                    continue                                   # a count of our own work items
                same = SAME.match(m.group(0))
                if same and same.group(1) == same.group(2) and PASSING.search(plain[max(0, m.start() - 60):m.end() + 20]):
                    continue                                   # "passed 75 of 75": a CI result, not a claim
                phrase = (plain[max(0, m.start() - 25):m.end() + 20]).strip()
                phrase = re.sub(r"\s+", " ", phrase)
                if phrase not in found:
                    found.append(phrase)
    return found


def message_text(blocks):
    return "\n".join(b.get("text", "") for b in blocks if isinstance(b, dict) and b.get("type") == "text")


def last_assistant_text(path, window=1 << 21):
    """The text of the last assistant message that has text (adjacent entries of one message id are joined). Reads from the end."""
    size = os.path.getsize(path)
    while True:
        start = max(0, size - window)
        with open(path, "rb") as f:
            f.seek(start)
            data = f.read()
        lines = data.split(b"\n")
        if start > 0:
            lines = lines[1:]                                    # the first line may be cut
        found, mid = [], None
        for raw in reversed(lines):
            raw = raw.strip()
            if not raw:
                continue
            try:
                rec = json.loads(raw)
            except ValueError:
                continue
            msg = rec.get("message") if isinstance(rec, dict) else None
            if rec.get("type") != "assistant" or not isinstance(msg, dict):
                if found:
                    break
                continue
            content = msg.get("content")
            text = content if isinstance(content, str) else message_text(content or [])
            if not text.strip():
                if found:
                    continue                                     # tool_use / thinking entry of the same turn
                continue
            if mid is not None and msg.get("id") != mid:
                break
            mid = msg.get("id")
            found.insert(0, text)
        if found:
            return "\n".join(found)
        if start == 0:
            return ""
        window *= 8


def assistant_texts(path):
    """Every assistant text message of a transcript, in order (entries of one message id joined). For the replay."""
    out, cur, mid = [], [], None
    with open(path, encoding="utf-8", errors="replace") as f:
        for raw in f:
            try:
                rec = json.loads(raw)
            except ValueError:
                continue
            msg = rec.get("message") if isinstance(rec, dict) else None
            if rec.get("type") != "assistant" or not isinstance(msg, dict):
                continue
            content = msg.get("content")
            text = content if isinstance(content, str) else message_text(content or [])
            if not text.strip():
                continue
            if cur and msg.get("id") != mid:
                out.append("\n".join(cur))
                cur = []
            mid = msg.get("id")
            cur.append(text)
    if cur:
        out.append("\n".join(cur))
    return out


def repeats_folder():
    return os.environ.get("LEVI_REPEATS") or os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                                                         ".wades", "repeats")


def record(session, result, detail):
    try:
        d = repeats_folder()
        os.makedirs(d, exist_ok=True)
        line = {"kind": "run", "id": "r-%s-%s" % (time.strftime("%Y%m%d%H%M%S"), uuid.uuid4().hex[:8]),
                "time": time.strftime("%Y-%m-%dT%H:%M:%S"), "session": session or "unknown", "control": CONTROL,
                "result": result, "detail": (detail or "")[:300]}
        with open(os.path.join(d, "hook-number-labels.jsonl"), "a", encoding="utf-8") as f:
            f.write(json.dumps(line, sort_keys=True) + "\n")
    except Exception as e:                                       # the record must never decide the stop
        sys.stderr.write("hook_number_labels: run line not written: %s\n" % e)


def reason(found):
    shown = "; ".join('"%s"' % c for c in found[:MAX_CLAIMS])
    return ("tools/hook_number_labels.py: this reply has quantitative claims with no label: %s. "
            "Label each one: `[checked: <run id>]` after a blind re-derive (docs/ai-includes/agent-brief.md, 'Numbers that back a decision'), "
            "or UNCHECKED, or its source (kb/..., path:line, OURS, BASE, ANOTHER PLAYER). Then answer again." % shown)


def main(argv):
    if len(argv) >= 2 and argv[0] == "--judge":
        found = claims(" ".join(argv[1:]))
        print("\n".join(found) if found else "PASS")
        return 2 if found else 0
    if len(argv) >= 2 and argv[0] == "--replay":
        texts = assistant_texts(argv[1])[-int(argv[2] if len(argv) > 2 else 30):]
        blocks = 0
        for k, t in enumerate(texts):
            found = claims(t)
            blocks += bool(found)
            if found:
                print("%d: %s" % (k, " | ".join(found[:MAX_CLAIMS])))
        print("would block %d of %d" % (blocks, len(texts)))
        return 0
    session = "unknown"
    try:
        payload = json.loads(sys.stdin.read() or "{}")
        session = str(payload.get("session_id") or "unknown")
        if payload.get("stop_hook_active"):
            record(session, "pass", "stop_hook_active: allowed")
            return 0
        # The final reply itself: `last_assistant_message` (code.claude.com/docs/en/hooks, Stop input). The transcript
        # "isn't guaranteed to include the final message at Stop time on all versions", so it is only the fallback.
        text = payload.get("last_assistant_message")
        if not isinstance(text, str):
            path = payload.get("transcript_path")
            if not isinstance(path, str) or not os.path.isfile(path):
                raise ValueError("no last_assistant_message and no readable transcript_path")
            text = last_assistant_text(path)
        found = claims(text)
    except Exception as e:                                       # fail open, logged
        record(session, "error", "%s: %s" % (type(e).__name__, e))
        sys.stderr.write("hook_number_labels: error, the stop goes on: %s\n" % e)
        return 0
    if found:
        record(session, "block", "%d claims: %s" % (len(found), " | ".join(found[:MAX_CLAIMS])))
        sys.stdout.write(json.dumps({"decision": "block", "reason": reason(found)}))
        return 0
    record(session, "pass", "no unlabeled claim")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
