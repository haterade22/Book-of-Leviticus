#!/usr/bin/env python3
"""Our own secret scan: no private key, token, password, personal email or user-home path in git.

Never prints a value: a finding is `path:line:kind` only.

    python -B tools/check_secrets.py                       every file git tracks (CI)
    python -B tools/check_secrets.py --base REV --head REV the lines that the push adds (the pre-push hook)
Exit 0 clean, 1 a finding (lines start with `REFUSED:`), 2 NOT RUN (nothing to scan).

Kinds: pem, aws, github, google, openai, slack, discord, password, token-assign, mnemosyne-token, email, user-path, login-host, inbox,
own-name.
login-host: the game's line about the last login and its domain, which holds the internet address of the player of a raw log.
inbox: a row of the game's MSG LIST (a message number, a sender, a date). Both came in with raw logs until 2026-12-23. Replace the value
in place and keep the line count: pages cite raw logs by line number.
own-name: the maintainer's first name or user name. Only hashes stand here. Write "the maintainer".
mnemosyne-token: ataxia.settings.reporting.token is set in-game (`mnem token`) and defaults to nil
(src_new/.../001_Save_Load_Settings.lua); a literal of 12+ characters assigned to a `token` field is a finding.
user-path: a path under a named user home. docs/, kb/ (not kb/raw/) and .claude/ are judged by tools/check_doc_paths.py (PRIVATE), so
this kind skips them.
Allowlist: tools/secrets_allowlist.json. "entries": path (exact) + kind + pattern (a text that the line must hold) + reason.
"emails": an exact address + reason. A stale entry (it matches nothing in a full scan) fails a full scan.
Tests: tools/test_check_secrets.py.
"""
import argparse
import functools
import hashlib
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ALLOWLIST = os.path.join(HERE, "secrets_allowlist.json")

PLACEHOLDER = re.compile(r"(?i)(<[^>]*>|\$\{?\w|%\w+%|\{\{|x{4,}|\*{3,}|example|your|changeme|placeholder|dummy|fake|redacted|\.\.\.)")
USERS_OK = {"public", "default", "all users", "user", "you", "name", "username", "yourname", "runner", "me", "x", "<user>", "%username%",
            "default user", "someone", "player", "foo", "test", "levi"}

PATTERNS = [
    ("pem", re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY( BLOCK)?-----")),
    ("aws", re.compile(r"\b(AKIA|ASIA)[A-Z0-9]{16}\b")),
    ("github", re.compile(r"\b(gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{22,})")),
    ("google", re.compile(r"\bAIza[0-9A-Za-z_-]{35}\b")),
    ("openai", re.compile(r"\bsk-(ant-|proj-)?[A-Za-z0-9_-]{20,}")),
    ("slack", re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}|hooks\.slack\.com/services/T[A-Z0-9]+/B[A-Z0-9]+/\w+")),
    ("discord", re.compile(r"discord(app)?\.com/api/webhooks/\d+/[\w-]+|\b[MNO][A-Za-z\d_-]{23,25}\.[\w-]{6}\.[\w-]{27,}")),
]
PASSWORD = re.compile(r"""(?i)\b(password|passwd|pwd|secret|api[_-]?key)\w*["']?\s*[:=]\s*["']([^"'\s]{6,})["']""")
TOKEN_ASSIGN = re.compile(r"""(?i)\b(token|bearer)["']?\s*[:=]\s*["']([A-Za-z0-9_\-./+=]{20,})["']""")
MNEM_TOKEN = re.compile(r"""(?i)\breporting\b[^\n]{0,80}?\btoken["']?\s*[:=]\s*["']([^"']{12,})["']""")
EMAIL = re.compile(r"(?<![\w.%+-])[A-Za-z0-9._%+-]+@[A-Za-z][A-Za-z0-9-]*(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}\b")
LOGIN_HOST = re.compile(r"last login was from domain[:] (?!\[removed\])\S")
INBOX = re.compile(r"^\|\s+\d+\s+[A-Z]\w+\s+20\d\d/\d")
OWN_NAMES = {"64b4d0f47c93ce23", "002e9086b02462a1", "34550715062af006"}   # sha256, first 16 characters, of the lower-case word
OWN_WORD = re.compile(r"(?<![A-Za-z])[Mm](?:[A-Za-z]{3,4}|[A-Za-z]{6})(?![A-Za-z])")  # the lengths of those words: a cheap first look
USER_PATH = re.compile(r"(?i)(?:\b[a-z]:[\\/]+users[\\/]+|/c/users/|/home/)([A-Za-z0-9._-]+)")


@functools.lru_cache(maxsize=None)
def own_name(word):
    return hashlib.sha256(word.lower().encode("utf-8")).hexdigest()[:16] in OWN_NAMES


def load_allowlist(path=ALLOWLIST):
    if not os.path.exists(path):
        return {"entries": [], "emails": []}
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    for e in data.get("entries", []):
        if not (e.get("path") and e.get("kind") and e.get("pattern") and e.get("reason")):
            raise ValueError("allowlist entry needs path, kind, pattern and reason: %r" % e.get("path"))
        if "*" in e["path"] or e["pattern"] in ("", ".", ".*"):
            raise ValueError("allowlist entry is too broad: %r" % e["path"])
    for e in data.get("emails", []):
        if not (e.get("address") and e.get("reason")) or "*" in e["address"]:
            raise ValueError("allowlist email needs an exact address and a reason")
    return data


def in_doc_scope(path):
    return path.startswith(("docs/", ".claude/")) or (path.startswith("kb/") and not path.startswith("kb/raw/"))


def scan_line(path, text, allow=None, used=None):
    """[kind] for one line. The value is never returned."""
    allow = allow or {"entries": [], "emails": []}
    kinds = []
    for kind, rx in PATTERNS:
        if rx.search(text):
            kinds.append(kind)
    for m in PASSWORD.finditer(text):
        if not PLACEHOLDER.search(m.group(2)):
            kinds.append("password")
            break
    for m in MNEM_TOKEN.finditer(text):
        if not PLACEHOLDER.search(m.group(1)):
            kinds.append("mnemosyne-token")
            break
    for m in TOKEN_ASSIGN.finditer(text):
        if not PLACEHOLDER.search(m.group(2)) and "mnemosyne-token" not in kinds:
            kinds.append("token-assign")
            break
    ok_mail = {e["address"].lower(): e for e in allow.get("emails", [])}
    for m in EMAIL.finditer(text):
        a = m.group(0).lower()
        if a in ok_mail:
            if used is not None:
                used.add(("email", a))
            continue
        kinds.append("email")
        break
    if not in_doc_scope(path):
        for m in USER_PATH.finditer(text):
            if m.group(1).lower() not in USERS_OK and not m.group(1).lower().endswith((".json", ".txt")) and not PLACEHOLDER.search(m.group(1)):
                kinds.append("user-path")
                break
    if LOGIN_HOST.search(text):
        kinds.append("login-host")
    if INBOX.search(text):
        kinds.append("inbox")
    if any(own_name(w) for w in OWN_WORD.findall(text)):
        kinds.append("own-name")
    out = []
    for k in kinds:
        hit = None
        for i, e in enumerate(allow.get("entries", [])):
            if e["path"] == path and e["kind"] == k and e["pattern"] in text:
                hit = i
                break
        if hit is None:
            out.append(k)
        elif used is not None:
            used.add(("entry", hit))
    return out


def git(args, cwd=ROOT):
    p = subprocess.run(["git"] + args, cwd=cwd, capture_output=True, stdin=subprocess.DEVNULL)
    if p.returncode != 0:
        raise RuntimeError("git %s failed" % args[0])
    return p.stdout


def tracked_lines(cwd=ROOT):
    for rel in git(["ls-files", "-z"], cwd).decode("utf-8", "replace").split("\0"):
        if not rel:
            continue
        try:
            with open(os.path.join(cwd, rel), "rb") as f:
                data = f.read()
        except OSError:
            continue
        if b"\0" in data[:8000]:
            continue
        for n, line in enumerate(data.decode("utf-8", "replace").splitlines(), 1):
            yield rel, n, line


def added_lines(base, head, cwd=None):
    cwd = cwd or os.getcwd()  # the hook runs in the repository being pushed, not in the tree that holds this tool
    out = git(["diff", "--unified=0", "--no-color", "--no-ext-diff", "--diff-filter=AMR", base, head], cwd).decode("utf-8", "replace")
    path, n = None, 0
    for line in out.splitlines():
        if line.startswith("+++ "):
            path = line[6:] if line.startswith("+++ b/") else None
        elif line.startswith("@@"):
            m = re.search(r"\+(\d+)", line)
            n = int(m.group(1)) if m else 0
        elif line.startswith("+") and path:
            yield path, n, line[1:]
            n += 1


def scan(lines, allow):
    used, found = set(), []
    for path, n, text in lines:
        if len(text) > 20000:
            text = text[:20000]
        for k in scan_line(path, text, allow, used):
            found.append((path, n, k))
    return found, used


def stale(allow, used):
    s = [("entry", i) for i in range(len(allow.get("entries", []))) if ("entry", i) not in used]
    s += [("email", e["address"].lower()) for e in allow.get("emails", []) if ("email", e["address"].lower()) not in used]
    return s


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--base")
    ap.add_argument("--head")
    ap.add_argument("--allowlist", default=ALLOWLIST)
    a = ap.parse_args(argv)
    allow = load_allowlist(a.allowlist)
    full = not a.base
    try:
        lines = tracked_lines() if full else added_lines(a.base, a.head or "HEAD")
        found, used = scan(lines, allow)
    except RuntimeError as e:
        print("NOT RUN: %s" % e)
        return 2
    for path, n, kind in found:
        print("REFUSED: %s:%d:%s (value not shown; fix it, or add a reasoned row to tools/secrets_allowlist.json)" % (path, n, kind))
    bad = 0
    if full:
        for what, ref in stale(allow, used):
            print("REFUSED: stale allowlist %s %s matches nothing; delete it" % (what, ref))
            bad = 1
    if found or bad:
        return 1
    print("secret scan: clean (%s)" % ("every tracked file" if full else "the added lines"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
