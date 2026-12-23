#!/usr/bin/env python3
"""Gate chat-in-raw: no row of kb/raw/logs/ours/*.log is chat (the maintainer's standing rule, 2026-12-17; ADR-003).

Other players' words (channels, tells, says, quotes, `Name: words`, the rows a GMCP `C` mark tags) stay out of git and out of
kb/raw. tools/fightlog_import.py files a log without them; the one-time rewrite cleaned the logs already filed. This gate
runs the same filter (tools/chat_filter.py, the Python port of the Share cleaner's chat rules) over every filed log and
fails when it would still remove a row. It prints file and row count, never the words.

    python -B tools/check_chat_in_raw.py --check            # exit 1 on a breach
    python -B tools/check_chat_in_raw.py --check --dir DIR  # another folder (the tests)

A branch that files its own logs (a spar, a fight) with an old importer fails here at the merge: run
`python tools/chat_filter.py --rewrite` on the new logs, or re-file them with the current tools/fightlog_import.py.
"""
import argparse
import glob
import os
import sys

import chat_filter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def breaches(folder):
    """[(file name, rows of chat)] for every log in the folder that still holds chat."""
    bad = []
    for path in sorted(glob.glob(os.path.join(folder, "*.log"))):
        n = chat_filter.chat_rows(chat_filter.read(path))
        if n:
            bad.append((os.path.basename(path), n))
    return bad


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="exit 1 when a filed log holds chat")
    ap.add_argument("--dir", default=chat_filter.OURS_DIR)
    args = ap.parse_args()
    if not args.check:
        ap.error("give --check")
    bad = breaches(args.dir)
    total = len(glob.glob(os.path.join(args.dir, "*.log")))
    if not bad:
        print(f"chat-in-raw: OK ({total} logs, no chat row)")
        return 0
    for name, n in bad:
        print(f"chat-in-raw: {name}: {n} chat row(s)")
    print(f"chat-in-raw: FAIL, {sum(n for _, n in bad)} row(s) in {len(bad)} of {total} logs. "
          "Run python tools/chat_filter.py --rewrite (or file the log again with tools/fightlog_import.py).")
    return 1


if __name__ == "__main__":
    sys.exit(main())
