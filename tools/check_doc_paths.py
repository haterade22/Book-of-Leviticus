#!/usr/bin/env python3
"""A doc line that cites a file must cite one that exists in the repository, and never a private place (debate A FINAL 2026-12-16, section 4).

The cause: twice on 2026-12-16 a doc cited a log path that is not in the repo. This check judges only the ADDED lines of the change, under
docs/, kb/ (not kb/raw/, which is evidence) and .claude/:
  MISSING  a literal path whose first folder is a folder of the repository (tools/, docs/, src_new/, ...), or a `./` or `../` markdown link, that
           names no file or folder of the tree being judged. A `path:line` or `path#anchor` is judged by its path.
  PRIVATE  a path under a user home (C:/Users/..., /c/Users/..., /home/..., ~/...), the Mudlet profile (mudlet/profiles), an lv-* worktree
           (lv-steer/...) or a .tmp/ folder: such a file is on one machine only, so a doc must not send a reader there.
Not judged: a path that .gitignore names (a build product), a URL, a glob (`*`, `?`, `{}`), a `<placeholder>`, `$VAR`/`%VAR%`, and a word whose first folder is not a folder of the repo
(`and/or`, `Book_of_Leviticus/config.lua` in the profile). Name a place outside the repository with a placeholder: `<profile>/decisions/`.

    python -B tools/check_doc_paths.py                         the working tree (and new untracked files) against merge-base(origin/main, HEAD)
    python -B tools/check_doc_paths.py --base REV --head REV   two commits (the pre-push hook: the outgoing commit, read with git)
    python -B tools/check_doc_paths.py --all                   the backlog: every line already in the tree (a list, never a gate)
Exit 1 on a finding, 0 when clean; a line "NOT checked: ..." when the base cannot be found (exit 0: what it cannot read it does not judge).
Tests: tools/test_check_doc_paths.py.
"""
import argparse
import os
import posixpath
import re
import subprocess
import sys

SCOPE = ("docs/", "kb/", ".claude/")
EXCLUDE = ("kb/raw/",)
URL = re.compile(r"\b[a-z][a-z0-9+.-]*://\S+", re.I)
CODE = re.compile(r"`([^`]+)`")
LINK = re.compile(r"\]\(([^)\s]+)\)")                       # a markdown link target: relative to the doc
SPLIT_CODE = re.compile(r"[\s\"'|,;]+")                  # inside a code span: a file name may hold ( )
SPLIT_TEXT = re.compile(r"[\s\[\]\"'|,;]+")                # ( ) are trimmed below: a file name may hold them
SKIP_CHARS = set("*?<>{}$%")
ANCHOR = re.compile(r"(::[\w.-]+|:\d[\d,/-]*|#[\w.-]*)$")
PRIVATE = [
    (re.compile(r"(?i)^([a-z]:[\\/]+users[\\/]|/c/users/|/home/\w|~[\\/])"), "a user home"),
    (re.compile(r"(?i)mudlet[\\/]+profiles|\.config[\\/]+mudlet"), "the Mudlet profile"),
    (re.compile(r"(?i)(^|[\\/])lv-[a-z0-9][a-z0-9-]*[\\/]"), "an lv-* worktree"),
    (re.compile(r"(^|[\\/])\.tmp[\\/]"), "a .tmp/ folder"),
]


def git(args, cwd):
    p = subprocess.run(["git"] + args, cwd=cwd, capture_output=True, stdin=subprocess.DEVNULL)
    return p.returncode, p.stdout.decode("utf-8", "replace")


def in_scope(path):
    return path.startswith(SCOPE) and not path.startswith(EXCLUDE)


def added_lines(base, head, cwd):
    """{path: [(line number, text)]} of the lines that the change adds under the scope."""
    args = ["diff", "--unified=0", "--no-color", "--no-ext-diff", "--diff-filter=AMR", base] + ([head] if head else []) + ["--", "docs", "kb", ".claude"]
    code, out = git(args, cwd)
    if code != 0:
        raise RuntimeError("git diff failed")
    res, path, n = {}, None, 0
    for line in out.splitlines():
        if line.startswith("+++ "):
            p = line[4:].strip()
            path = p[2:] if p.startswith("b/") else None
            continue
        m = re.match(r"^@@ -\S+ \+(\d+)", line)
        if m:
            n = int(m.group(1))
            continue
        if path and line.startswith("+") and in_scope(path):
            res.setdefault(path, []).append((n, line[1:]))
            n += 1
    if head is None:                                                        # new files that are not yet added
        code, out = git(["ls-files", "--others", "--exclude-standard", "--", "docs", "kb", ".claude"], cwd)
        for p in out.splitlines():
            if in_scope(p):
                try:
                    with open(os.path.join(cwd, p), encoding="utf-8", errors="replace") as f:
                        res[p] = [(i, t.rstrip("\n")) for i, t in enumerate(f, 1)]
                except OSError:
                    pass
    return res


def tree(head, cwd):
    """(files and folders of the tree, the top folders)."""
    if head:
        code, out = git(["ls-tree", "-r", "--name-only", head], cwd)
        files = out.splitlines()
    else:
        files = git(["ls-files", "--cached", "--others", "--exclude-standard"], cwd)[1].splitlines()
        files = [f for f in files if os.path.exists(os.path.join(cwd, f))]
    have = set(files)
    for f in files:
        parts = f.split("/")
        for k in range(1, len(parts)):
            have.add("/".join(parts[:k]))
    tops = {f.split("/")[0] for f in files if "/" in f}
    return have, tops


def chunks(text):
    """The words of a line that may be paths: each word of a code span (a name in it may hold parentheses), and each word outside.
    A `./` or `../` word counts only as a markdown link target; in prose it names a place beside the repository (`../.wades/`)."""
    text = URL.sub(" ", text)
    links = set(LINK.findall(text))
    out = list(links)
    for m in CODE.finditer(text):
        out += SPLIT_CODE.split(m.group(1))
    out += SPLIT_TEXT.split(CODE.sub(" ", text))
    for chunk in out:
        if "/" not in chunk and "\\" not in chunk and chunk not in links:
            continue
        if SKIP_CHARS & set(chunk) or "..." in chunk.split("/") or "\u2026" in chunk:
            continue
        c = chunk.strip("`").rstrip(".:,;!`").lstrip(":,;!")             # never a leading dot: .tmp/, ./x, ../x
        while c.startswith("(") and c.count("(") > c.count(")"):
            c = c[1:]
        while c.endswith(")") and c.count(")") > c.count("("):
            c = c[:-1]
        c = ANCHOR.sub("", c.rstrip("/")).rstrip("/")
        if c.startswith(("./", "../")) and chunk not in links:
            continue
        if c:
            yield c, chunk in links


def judge_line(doc, text, have, tops):
    """The findings of one added line: [(kind, path, why)]."""
    out = []
    for c, link in chunks(text):
        private = next((what for rx, what in PRIVATE if rx.search(c)), None)
        if private:
            out.append(("PRIVATE", c, "cites %s: name it with a <placeholder>, or file what it holds in the repository" % private))
            continue
        c = c.replace("\\", "/")
        if not link and c.split("/")[0] not in tops:
            continue
        local = posixpath.normpath(posixpath.join(posixpath.dirname(doc), c))
        if posixpath.normpath(c) in have or local in have:
            continue
        out.append(("MISSING", c, "no such file or folder in the tree"))
    return out


def all_lines(cwd):
    """Every line of every tracked file under the scope: the backlog of breaches already in the tree (never a gate)."""
    res = {}
    for p in git(["ls-files", "--", "docs", "kb", ".claude"], cwd)[1].splitlines():
        if in_scope(p) and p.endswith((".md", ".json", ".txt", ".yaml", ".yml")):
            try:
                with open(os.path.join(cwd, p), encoding="utf-8", errors="replace") as f:
                    res[p] = [(i, t.rstrip("\n")) for i, t in enumerate(f, 1)]
            except OSError:
                pass
    return res


def check(base, head, cwd, everything=False):
    lines = all_lines(cwd) if everything else added_lines(base, head, cwd)
    have, tops = tree(head, cwd)
    if base:
        tops |= tree(base, cwd)[1]                      # a folder that the change empties is still a folder of the repository
    found = []
    for doc, rows in sorted(lines.items()):
        for n, text in rows:
            for kind, what, why in judge_line(doc, text, have, tops):
                found.append((doc, n, kind, what, why))
    generated = ignored({w for _d, _n, k, w, _y in found if k == "MISSING"}, cwd)
    findings = ["%s:%d: %s %s (%s)" % f for f in found if not (f[2] == "MISSING" and f[3] in generated)]
    return findings, sum(len(r) for r in lines.values())


def ignored(paths, cwd):
    """The paths that .gitignore names (a build product such as muddler_project/build/): never in a commit, so not judged."""
    if not paths:
        return set()
    probe = {}
    for p in paths:
        probe[p] = p
        probe[p + "/_"] = p                                 # a folder pattern (`muddler_project/src/`) matches only what is under it
    proc = subprocess.run(["git", "check-ignore", "--no-index", "--stdin"], cwd=cwd, input="\n".join(probe).encode("utf-8"),
                          capture_output=True)
    return {probe[x] for x in proc.stdout.decode("utf-8", "replace").splitlines() if x in probe}


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--base", help="the commit to compare with (default: merge-base origin/main HEAD)")
    ap.add_argument("--head", help="the commit to judge (default: the working tree)")
    ap.add_argument("--cwd", default=os.getcwd())
    ap.add_argument("--all", action="store_true", help="the backlog: judge every line of the working tree, not only the added ones (exit 0)")
    a = ap.parse_args(argv)
    if a.all:
        findings, n = check(None, None, a.cwd, everything=True)
        print("\n".join("backlog: " + f for f in findings))
        print("doc paths backlog: %d lines read, %d breaches already in the tree (not a gate)" % (n, len(findings)))
        return 0
    base = a.base
    if not base:
        code, out = git(["merge-base", "origin/main", "HEAD"], a.cwd)
        base = out.strip() if code == 0 else None
    if not base:
        print("NOT checked: no merge-base with origin/main (fetch origin, or pass --base)")
        return 0
    try:
        findings, n = check(base, a.head, a.cwd)
    except RuntimeError as e:
        print("NOT checked: %s" % e)
        return 0
    for f in findings:
        print("REFUSED: " + f)
    print("doc paths: %d added lines under docs/, kb/ (not kb/raw/) and .claude/; %d findings (base %s, head %s)" % (
        n, len(findings), base[:10], (a.head or "working tree")[:12]))
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
