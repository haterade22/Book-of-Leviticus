#!/usr/bin/env python3
"""Publish the current files to the PUBLIC repository, with none of our history.

    python -B tools/publish_public.py             what would go out (nothing is sent)
    python -B tools/publish_public.py --go        push one commit, and make the release with the built package

The private repository stays private: its old commits hold personal data (2026-12-23). The public one gets the TREE of origin/main as one commit,
whose only parent is the last public commit, so no old commit or file can travel with it. Refused when the secret scan does not pass, when the
built package is another version, or when the repository is not public or runs workflows. The maintainer, 2026-12-23: a new public repository.
Test: tools/test_publish_public.py.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = "haterade22/Book-of-Leviticus"
WHO = {"NAME": "haterade22", "EMAIL": "36387120+haterade22@users.noreply.github.com"}
PACKAGE = os.path.join("muddler_project", "build", "Book_of_Leviticus.mpackage")


def run(args, env=None, ok=False):
    r = subprocess.run(args, cwd=ROOT, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", stdin=subprocess.DEVNULL)
    if r.returncode and not ok:
        sys.exit("STOPPED: %s\n%s" % (" ".join(args[:4]), (r.stderr or r.stdout).strip()[-600:]))
    return r.stdout.strip() if not ok else r


def snapshot(source, url, title):
    """One commit with the tree of `source` on top of the last public commit. (commit, parent or None); no parent when that tree is out already."""
    parent = run(["git", "ls-remote", url, "refs/heads/main"]).split("\t")[0] or None
    tree = run(["git", "rev-parse", source + "^{tree}"])
    if parent:
        run(["git", "fetch", "-q", url, "refs/heads/main"])
        if run(["git", "rev-parse", parent + "^{tree}"]) == tree:
            return parent, None
    env = dict(os.environ, **{"GIT_%s_%s" % (a, b): WHO[b] for a in ("AUTHOR", "COMMITTER") for b in WHO})
    return run(["git", "commit-tree", tree, "-m", title] + (["-p", parent] if parent else []), env), parent


def notes(version, last):
    """The bullets of the version in CHANGELOG.md, without the "How:" part, and the title of each version between it and `last`, the newest public release."""
    with open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8") as f:
        entries = re.split(r"(?m)^## [\d-]+ - (?=v[\d.]+:)", f.read())[1:]
    names = [e.split(":", 1)[0] for e in entries]
    if "v" + version not in names:
        return "See CHANGELOG.md."
    at = names.index("v" + version)
    out = re.split(r"(?m)^(?:\*\*How:|## )", entries[at].partition("\n")[2])[0].strip() or "See CHANGELOG.md."
    between = entries[at + 1:names.index(last)] if last in names else []
    if between:
        out += "\n\n**Also new since %s** (the details are in CHANGELOG.md):\n" % last + "\n".join("- " + e.partition("\n")[0].strip() for e in between)
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--go", action="store_true", help="push and make the release")
    go = ap.parse_args().go
    run(["git", "fetch", "-q", "origin"])
    if run(["git", "rev-parse", "HEAD"]) != run(["git", "rev-parse", "origin/main"]) or run(["git", "status", "--porcelain", "-uno"]):
        sys.exit("STOPPED: run this in a clean tree that stands on origin/main.")
    if run(["git", "status", "--porcelain", "--untracked-files=all", "--ignored", "--", "src_new"]):  # the build packs each Lua file it finds there
        sys.exit("STOPPED: an untracked file in src_new could be in the package.")
    if run([sys.executable, "-B", os.path.join("tools", "check_secrets.py")], ok=True).returncode:
        sys.exit("STOPPED: tools/check_secrets.py does not pass.")
    with open(os.path.join(ROOT, "version.txt"), encoding="utf-8") as f:
        version = f.read().strip()
    config = run(["unzip", "-p", PACKAGE, "config.lua"])
    if "[[%s]]" % version not in config or os.path.getmtime(PACKAGE) < int(run(["git", "log", "-1", "--format=%ct"])):
        sys.exit("STOPPED: the built package is not v%s of this commit. Run ./build.sh first." % version)
    state = run(["gh", "api", "repos/%s" % REPO, "--jq", ".visibility"])
    actions = run(["gh", "api", "repos/%s/actions/permissions" % REPO, "--jq", ".enabled"])
    if state != "public" or actions != "false":
        sys.exit("STOPPED: %s is %s, workflows enabled: %s." % (REPO, state, actions))
    files = len(run(["git", "ls-tree", "-r", "--name-only", "HEAD"]).splitlines())
    last = run(["gh", "release", "list", "-R", REPO, "--limit", "1", "--json", "tagName", "--jq", ".[].tagName"])
    print("v%s: %d files -> %s (the newest release there: %s)" % (version, files, REPO, last or "none"))
    if not go:
        print("Nothing sent. --go sends it.")
        return
    url = "https://github.com/%s.git" % REPO
    commit, parent = snapshot("HEAD", url, "The Book of Leviticus v%s" % version)
    run(["git", "push", "-q", "--no-verify", url, "%s:refs/heads/main" % commit])  # our hook judges pushes to origin
    print("main is %s (parent: %s)" % (commit[:10], (parent or "none, or these files were out already")[:40]))
    if run(["gh", "release", "view", "v" + version, "-R", REPO], ok=True).returncode:
        with tempfile.TemporaryDirectory() as folder:  # in a file: Windows cuts a command at 32,767 characters
            text = os.path.join(folder, "notes.md")
            with open(text, "w", encoding="utf-8") as f:
                f.write(notes(version, last))
            run(["gh", "release", "create", "v" + version, PACKAGE, "-R", REPO, "--target", commit, "-t", "v" + version, "-F", text])
        print("release v%s made" % version)
    elif parent:  # the same version from a later commit
        run(["gh", "release", "upload", "v" + version, PACKAGE, "-R", REPO, "--clobber"])
        print("release v%s: the package replaced" % version)


if __name__ == "__main__":
    main()
