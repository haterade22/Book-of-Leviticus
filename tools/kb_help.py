"""The game's HELP scrolls as evidence: file them, index them, search them, ask for them again.

    python -B tools/kb_help.py import --file <capture> [--dry-run] [--full-diff]
    python -B tools/kb_help.py index [--check]     (`kb_help.py --check` is the same, the form CI's table lists)
    python -B tools/kb_help.py find <words...> [--limit N] [--all-lines]
    python -B tools/kb_help.py todo [--section N] [--per-line N]

IMPORT. A `kbcapture help a | help b | ...` run (Mudlet, misc_scripts/025_KB_Capture.lua) records blocks
    ##### KBCAPTURE <utc> | help <key>
    ...the game's answer...
    ##### END
Each answer that is ONE scroll is filed as kb/raw/help/<number>_<slug of the title>.txt: the text verbatim
(trailing spaces kept, CRLF line ends as in the 24 files that were there first; the game's MORE prompts are
not part of the answer and are left out). The number and the title come from the answer's OWN first line
("13.7.8 Curing Scenarios"), never from the command: `help riding` and `help excision` both answer as 9.17.
Two scrolls can share one number (13.7.8, 9.17, 9.24, 9.29, 12.16.2, 19.3.2): both are filed, the slug tells
them apart. Not filed, and counted: the "There are multiple matches" list, "No match found" answers, a
stray game line, an empty answer, and a second capture of one scroll in the same file (the newest block that
did not time out wins). A line that lists who is online now ("[CURRENTLY IN THE REALM]", "Able to induct:
names") is presence data of players, not a rule: it is replaced by ONE marked line. An EXAMPLE of such a
block in a rule ("..." or ". . ." on the line above it) is text of the rule and stays.

The date of each capture is in kb/raw/help/_manifest.json (file -> captured, command, sha256), not in the
scroll: a header line would move every `file:line` citation of the scrolls.

CHANGES. The newest capture wins. When its words differ from the file in force, it is filed as a NEW dated file
(<number>_<slug>@YYYY-MM-DD.txt; the old file stays as history; kb/raw/help/README.md) and the tool prints what changed
(each change of words with context, 12 a file; --full-diff for all; a different line wrapping or PREV/NEXT box is `layout only`). That is how a later run finds a changed
rule. A scroll that is in the manifest or in the folder but not in the capture is NEVER deleted: it is
reported as "not in this capture". A capture that is older than the one on file for a scroll is not filed.

INDEX. `index` GENERATES kb/help/INDEX.md (number, title, one line from the section's own index rows,
link to the raw file; grouped by section). `index --check` is the CI gate: the page is current, each file
named in the manifest exists and has the recorded hash (a hand edit of evidence is a finding), and no
scroll lies in the folder without a manifest row.

FIND / TODO. `find` lists the scrolls that hold all the words, with the matching lines. `todo` prints the
`kbcapture help a | help b` line(s) that ask for every known scroll again (the command that produced each).
"""
import argparse
import difflib
import hashlib
import json
import os
import re
import sys

sys.dont_write_bytecode = True
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "kb", "raw", "help")
MANIFEST = os.path.join(RAW, "_manifest.json")
INDEX = os.path.join(ROOT, "kb", "help", "INDEX.md")

HEAD = re.compile(r"^##### KBCAPTURE (\S+) \| (.+?)( \| TIMEOUT)?$")
PAGER = re.compile(r"^\[(Type MORE if you wish to continue reading|File continued via MORE)")
NUMBERED = re.compile(r"^(\d+(?:\.\d+)*)\s+(\S.*)$")
PRESENCE_HEAD = re.compile(r"^\s*\[CURRENTLY IN THE REALM\]\s*$")
PRESENCE_LINE = re.compile(r"^\s*Able to induct[^:]*:\s*\S")
EXAMPLE_MARK = ("...", ". . .")
PRESENCE_MARKER = "[presence data of players omitted by tools/kb_help.py]"
LIST_ROW = re.compile(r"^\s*\d+\)\s*\[(\S+)\s*\]\s*>\s*(.+)$")
TITLE_ROW = re.compile(r"^\s*Title:\s*(.+)$")
ROW = re.compile(r"^\s*(\d+(?:\.\d+)*)\s{2,}(\S.*?)\s{2,}(\S.*)$")
LEGACY_CAPTURED = "before 2026-12-15 (no date kept)"


# ---------------------------------------------------------------------------------------------
# Reading a capture
# ---------------------------------------------------------------------------------------------


def parse(text):
    """[{stamp, cmd, timeout, lines}] for each complete block. Lines are verbatim but for the line end."""
    blocks, cur = [], None
    for raw in text.split("\n"):
        raw = raw.rstrip("\r")
        m = HEAD.match(raw)
        if m:
            cur = {"stamp": m.group(1), "cmd": m.group(2).strip(), "timeout": bool(m.group(3)), "lines": []}
        elif raw == "##### END" and cur is not None:
            while cur["lines"] and not cur["lines"][-1].strip():
                cur["lines"].pop()
            while cur["lines"] and not cur["lines"][0].strip():
                cur["lines"].pop(0)
            blocks.append(cur)
            cur = None
        elif cur is not None and not PAGER.match(raw):
            cur["lines"].append(raw)
    return blocks


def strip_presence(lines):
    """(lines, count): who is online now becomes one marked line. An example inside a rule stays."""
    out, n, i = [], 0, 0
    while i < len(lines):
        l = lines[i]
        prev = [x.strip() for x in out if x.strip()][-2:]
        if (PRESENCE_HEAD.match(l) or PRESENCE_LINE.match(l)) and not any(x in EXAMPLE_MARK for x in prev):
            i += 1
            while i < len(lines) and lines[i].strip():
                i += 1
            if not out or out[-1] != PRESENCE_MARKER:
                out.append(PRESENCE_MARKER)
            n += 1
            continue
        out.append(l)
        i += 1
    return out, n


def is_header(lines, i, number):
    """A second scroll header inside one block: `N Title` alone between blank lines, another number."""
    m = NUMBERED.match(lines[i].strip())
    return bool(m and m.group(1) != number and i > 0 and not lines[i - 1].strip() and i + 1 < len(lines)
                and not lines[i + 1].strip() and m.group(2)[:1].isalpha() and len(lines[i].strip()) <= 80 and "  " not in lines[i].strip())


AB_HEADER = re.compile(r"\bABADMIN ID:\s*\d+")  # the first line of an AB answer


def split_block(block):
    """(kind, parts, dropped). kind: scroll | multi | nomatch | empty | stray.
    parts = [{number, title, lines}]: the numbered header must be within the first 3 lines (lines before it are
    `dropped`: a game line that landed in the answer); a second numbered header splits the block (an index row, with its columns of spaces, is not a header); a scroll with no
    number is kept only when the command names it (`help conditional afflictions` for CONDITIONAL AFFLICTIONS ...)."""
    lines = block["lines"]
    if not lines:
        return "empty", [], []
    first = lines[0].strip()
    if first.startswith("There are multiple matches"):
        return "multi", [], []
    if first.startswith("No match found"):
        return "nomatch", [], []
    h = next((i for i in range(min(3, len(lines))) if NUMBERED.match(lines[i].strip())), None)
    if h is None and AB_HEADER.search(first):
        return "stray", [], []  # an ability record (`help envenom` can answer with AB ENVENOM), not a scroll
    if h is None:
        key = norm_title(re.sub(r"^help\s+", "", block["cmd"], flags=re.I))
        if len(lines) >= 3 and len(first) <= 80 and len(key) >= 4 and set(key.split()) <= set(norm_title(first).split()):
            return "scroll", [{"number": "", "title": first, "lines": lines}], []
        return "stray", [], []
    number = NUMBERED.match(lines[h].strip()).group(1)
    starts = [h] + [i for i in range(h + 1, len(lines)) if is_header(lines, i, number)]
    parts = []
    for k, st in enumerate(starts):
        seg = lines[st:starts[k + 1] if k + 1 < len(starts) else len(lines)]
        while seg and not seg[-1].strip():
            seg.pop()
        m = NUMBERED.match(seg[0].strip())
        parts.append({"number": m.group(1), "title": m.group(2).strip(), "lines": seg})
    return "scroll", parts, [x for x in lines[:h] if x.strip()]


def norm_title(t):
    return re.sub(r"[^a-z0-9]+", " ", t.lower()).strip()


def slug_of(title):
    s = re.sub(r"[^a-z0-9]+", "-", title.lower().replace("'", "")).strip("-")
    return s[:60].strip("-") or "scroll"


def num_key(n):
    return tuple(int(x) for x in n.split(".")) if n else (10 ** 6,)


def text_of(lines):
    return "\n".join(lines) + "\n"


def sha_of(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


# A raw file is never edited (kb/raw/help/README.md). A scroll the game has CHANGED is filed again as
# <number>_<slug>@YYYY-MM-DD.txt (the day of the capture); the older file stays as history, and the newest
# dated file of a scroll is the one in force. Same rule as tools/kb_abadmin.py (file_date, capture_order).
DATED = re.compile(r"@(\d{4}-\d{2}-\d{2})\.txt$")


def file_date(name):
    """'15.4_x@2026-12-16.txt' -> '2026-12-16'; '15.4_x.txt' -> '' (sorts before every date)."""
    m = DATED.search(name)
    return m.group(1) if m else ""


def stem_of(name):
    return DATED.sub(".txt", name)


def in_force(names):
    """The set of the file names that are in force: for each stem the newest capture (capture order: date, name)."""
    best = {}
    for n in names:
        k = stem_of(n)
        if k not in best or (file_date(n), n) > (file_date(best[k]), best[k]):
            best[k] = n
    return set(best.values())


def read_file(path):
    with open(path, "rb") as fh:
        raw = fh.read().decode("utf-8", errors="replace")
    return raw.replace("\r\n", "\n")


def write_file(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(text.replace("\n", "\r\n").encode("utf-8"))


def load_manifest(path=None):
    path = path or MANIFEST
    if not os.path.isfile(path):
        return {}
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def save_manifest(m, path=None):
    path = path or MANIFEST
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(m, fh, indent=1, sort_keys=True, ensure_ascii=True)
        fh.write("\n")
    os.replace(tmp, path)  # a crash leaves the old manifest, never half of a new one


# ---------------------------------------------------------------------------------------------
# Import
# ---------------------------------------------------------------------------------------------


def collect(blocks):
    """({(number, normalised title): scroll}, counts, notes, unfiled). Same scroll twice: the newest non-timeout block.
    unfiled = [(command, kind, first line)] for each stray and empty answer."""
    multi, unfiled = [], []
    scrolls = {}
    counts = {"multi": 0, "nomatch": 0, "empty": 0, "stray": 0, "duplicate": 0, "presence": 0, "split": 0, "dropped": 0}
    notes = []
    for b in blocks:
        if not b["cmd"].lower().startswith("help "):
            continue
        kind, parts, dropped = split_block(b)
        if kind != "scroll":
            counts[kind] += 1
            if kind in ("stray", "empty"):
                unfiled.append((b["cmd"], kind, (b["lines"][0].strip()[:70] if b["lines"] else "")))
            if kind == "multi":
                lst = b["lines"]
                for i, l in enumerate(lst):
                    m = LIST_ROW.match(l)
                    t = TITLE_ROW.match(lst[i + 1]) if m and i + 1 < len(lst) else None
                    if m and t:
                        multi.append((m.group(1), m.group(2).strip(), t.group(1).strip()))
            continue
        if dropped:
            counts["dropped"] += 1
            notes.append(f"`{b['cmd']}`: left out {len(dropped)} line(s) before the header: {dropped[0].strip()[:60]!r}")
        if len(parts) > 1:
            counts["split"] += 1
            notes.append(f"`{b['cmd']}` held {len(parts)} scrolls: " + ", ".join(f"{q['number']} {q['title']}" for q in parts))
        for q in parts:
            number, title = q["number"], q["title"]
            lines, hidden = strip_presence(q["lines"])
            counts["presence"] += hidden
            key = (number, norm_title(title))
            new = {"number": number, "title": title, "stamp": b["stamp"], "cmd": b["cmd"], "timeout": b["timeout"],
                   "lines": lines, "presence": hidden}
            old = scrolls.get(key)
            if old is not None:
                counts["duplicate"] += 1
                if text_of(old["lines"]) != text_of(lines):
                    notes.append(f"{number} {title}: captured twice with different text ({old['cmd']} and {b['cmd']}); "
                                 f"kept the {'newer' if not (new['timeout'] and not old['timeout']) else 'earlier, complete'} one")
                if new["timeout"] and not old["timeout"]:
                    continue
            scrolls[key] = new
    for number, kw, title in multi:
        if (number, norm_title(title)) not in scrolls:
            notes.append(f"a multiple-match list names {number} {title} (`help {kw}`), but no answer of that scroll is in "
                         f"this capture: ask `help {kw}`")
    return scrolls, counts, notes, unfiled


def existing_files(raw=None):
    """{(number, normalised first line title): filename} of the files in the folder, from their own first line."""
    raw = raw or RAW
    out = {}
    if not os.path.isdir(raw):
        return out
    for f in sorted(os.listdir(raw)):
        if not f.endswith(".txt"):
            continue
        first = read_file(os.path.join(raw, f)).split("\n", 1)[0].strip()
        m = NUMBERED.match(first)
        out[f] = (m.group(1), norm_title(m.group(2))) if m else ("", norm_title(first))
    return out


def plan_names(scrolls, files):
    """{key: filename}. A file that already holds the scroll keeps its name (citations point at it)."""
    names, taken = {}, set()
    by_number = {}
    for f, (n, t) in files.items():
        by_number.setdefault(n, []).append((f, t))
    new_by_number = {}
    for (n, t) in scrolls:
        new_by_number.setdefault(n, []).append(t)
    for key in sorted(scrolls, key=lambda k: (num_key(k[0]), k[1])):
        n, t = key
        cands = by_number.get(n, [])
        hit = sorted((f for f, ft in cands if ft == t), key=lambda f: (file_date(f), f), reverse=True)
        if not hit and n and len(cands) == 1 and len(new_by_number[n]) == 1:
            hit = [cands[0][0]]  # the title changed, the number did not: the same scroll
        if hit and hit[0] not in taken:
            names[key] = hit[0]
            taken.add(hit[0])
    for key in sorted(scrolls, key=lambda k: (num_key(k[0]), k[1])):
        if key in names:
            continue
        n = key[0]
        base = (f"{n}_" if n else "") + slug_of(scrolls[key]["title"])
        name, i = base + ".txt", 2
        while name in taken or name in files:
            name, i = f"{base}-{i}.txt", i + 1
        names[key] = name
        taken.add(name)
    return names


NAV = re.compile(r"^\s*PREV\b.*\|.*\bNEXT\b")


def words_of(text):
    """The words of a scroll without its PREV/NEXT box (two lines): wrapping and spacing do not count."""
    lines, out, i = text.split("\n"), [], 0
    while i < len(lines):
        if NAV.match(lines[i]):
            i += 2
            continue
        out.extend(lines[i].split())
        i += 1
    return out


def diff_summary(old, new, full=False, label=""):
    """(kind, text). kind: same | layout | text. `layout` = the same words (line wrapping, spacing, the
    PREV/NEXT box differ); `text` lists each change of words with five words of context."""
    if old == new:
        return "same", ""
    a, b = words_of(old), words_of(new)
    if a == b:
        return "layout", f"  {label}: same words; line wrapping, spacing or the PREV/NEXT box differ"
    sm = difflib.SequenceMatcher(None, a, b, autojunk=False)
    ch = []
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "equal":
            continue
        pre, post = " ".join(a[max(0, i1 - 5):i1]), " ".join(a[i2:i2 + 5])
        ch.append(f"    ...{pre} [{' '.join(a[i1:i2]) or '-'}] -> [{' '.join(b[j1:j2]) or '-'}] {post}...")
    cut = ch if full else ch[:12]
    more = "" if full or len(ch) <= 12 else f"\n    ... {len(ch) - 12} more change(s) (--full-diff)"
    return "text", f"  {label}: {len(ch)} change(s) of words\n" + "\n".join(cut) + more


def run_import(text, dry=False, full_diff=False, raw=None, manifest_path=None, out=print):
    """File the help blocks of a capture. Returns a dict of counts and the changed files."""
    raw = raw or RAW
    manifest_path = manifest_path or os.path.join(raw, "_manifest.json")
    blocks = [b for b in parse(text) if b["cmd"].lower().startswith("help ")]
    scrolls, counts, notes, unfiled = collect(blocks)
    files = existing_files(raw)
    manifest = load_manifest(manifest_path)
    names = plan_names(scrolls, files)
    res = {"new": [], "changed": [], "whitespace": [], "same": [], "older": [], "missing": [], "timedout": [], "shorter": [],
           "blocks": len(blocks), "counts": counts, "notes": notes, "unfiled": unfiled}
    report = []
    for key in sorted(scrolls, key=lambda k: (num_key(k[0]), k[1])):
        s, name = scrolls[key], names[key]
        path = os.path.join(raw, name)
        new_text = text_of(s["lines"])
        entry = manifest.get(name)
        if entry and entry.get("captured", "") > s["stamp"] and entry.get("captured") != LEGACY_CAPTURED:
            res["older"].append(name)
            continue
        label = f"{s['number']} {s['title']} ({name})".strip()
        if s["timeout"] and os.path.isfile(path):
            res["timedout"].append(name)  # a cut answer never replaces a file
            continue
        if os.path.isfile(path):
            ow, nw = words_of(read_file(path)), words_of(new_text)
            if len(nw) < len(ow) and ow[:len(nw)] == nw:
                res["shorter"].append(name)  # the new text is the start of the filed text: a cut answer
                continue
            kind, summary = diff_summary(read_file(path), new_text, full_diff, label)
            res[{"same": "same", "layout": "whitespace", "text": "changed"}[kind]].append(name)
            if summary:
                report.append(summary)
        else:
            res["new"].append(name)
        if not dry:
            if os.path.isfile(path) and kind == "text" and not (entry or {}).get("cut"):
                # the words changed: the old file stays as history, the new text is a dated file (a CUT file is replaced)
                day = s["stamp"][:10]
                if file_date(name) != day:
                    name = stem_of(name)[:-4] + "@" + day + ".txt"
                    path = os.path.join(raw, name)
                    res["changed"][-1] = name
            if not os.path.isfile(path) or kind != "same":
                write_file(path, new_text)
            manifest[name] = {"number": s["number"], "title": s["title"], "captured": s["stamp"],
                              "command": s["cmd"], "sha256": sha_of(new_text)}
            if s["timeout"]:
                manifest[name]["cut"] = True  # nothing else holds the scroll; ask again
    filed = {names[k] for k in scrolls}
    known = set(manifest) | set(files)
    filed = filed | {stem_of(f) for f in filed}
    res["missing"] = sorted(f for f in in_force(known) if stem_of(f) not in filed and f not in filed
                            and os.path.isfile(os.path.join(raw, f)))
    if not dry:
        for f in res["missing"]:  # a legacy file keeps a row, so the index and the gate know it
            if f not in manifest:
                body = read_file(os.path.join(raw, f))
                first = body.split("\n", 1)[0].strip()
                m = NUMBERED.match(first)
                manifest[f] = {"number": m.group(1) if m else "", "title": m.group(2).strip() if m else first,
                               "captured": LEGACY_CAPTURED, "command": "help " + (m.group(1) if m else first.lower()),
                               "sha256": sha_of(body)}
        os.makedirs(raw, exist_ok=True)
        save_manifest(manifest, manifest_path)
    out(f"kb_help import: {len(blocks)} help answer(s)")
    out(f"  filed: {len(res['new'])} new, {len(res['changed'])} changed text, {len(res['whitespace'])} layout only, "
        f"{len(res['same'])} unchanged" + (" (dry run: nothing written)" if dry else ""))
    out(f"  not filed: {counts['multi']} multiple-match list(s), {counts['nomatch']} 'No match found', "
        f"{counts['stray']} stray game line(s), {counts['empty']} empty, {counts['duplicate']} repeat capture(s) of a scroll"
        + (f", {len(res['older'])} older than the file on record" if res["older"] else ""))
    for name in res["timedout"]:
        out(f"  timed out, kept: {name} (the capture's only block of it was cut by a timeout)")
    for name in res["shorter"]:
        out(f"  shorter capture, not filed: {name} (its words are the start of the filed text)")
    for cmd, kind, first in unfiled:
        out(f"  {kind}, not filed: `{cmd}` -> {first!r}")
    cut = [f for f, e in manifest.items() if e.get("cut")]
    if cut:
        out(f"  filed CUT by a timeout (marked in the manifest, ask again): {', '.join(sorted(cut))}")
    out(f"  presence data replaced by a marker: {counts['presence']} block(s)")
    for n in notes:
        out(f"  note: {n}")
    if report:
        out("  CHANGES against the files on record:")
        for r in report:
            out(r)
    if res["missing"]:
        out(f"  NOT IN THIS CAPTURE (kept, never deleted): {len(res['missing'])}")
        for f in res["missing"][:25]:
            out(f"    {f}")
        if len(res["missing"]) > 25:
            out(f"    ... {len(res['missing']) - 25} more")
    return res


# ---------------------------------------------------------------------------------------------
# Index
# ---------------------------------------------------------------------------------------------


def summaries(raw, manifest):
    """{number: one line} from the index rows ('13.7.8  Name  Description') that the PARENT scroll holds for it.
    Only the parent's rows count: a table of terrain or prices elsewhere has rows that look the same."""
    out = {}
    for name, e in manifest.items():
        path = os.path.join(raw, name)
        parent = e.get("number", "")
        if not parent or not os.path.isfile(path):
            continue
        for l in read_file(path).split("\n"):
            m = ROW.match(l)
            if (m and not l.lstrip().startswith(("PREV", "NEXT")) and m.group(1).startswith(parent + ".")
                    and m.group(1).count(".") == parent.count(".") + 1 and m.group(1) not in out
                    and re.search(r"[A-Za-z]{3}", m.group(3))):
                out[m.group(1)] = m.group(3).strip()
    return out


def prose_line(lines):
    for l in lines[1:]:
        s = l.strip()
        if not s or "|" in s or s.startswith(("PREV", "NEXT", "(See also", "---", "===")):
            continue
        return s
    return ""


def cell(t, n=110):
    t = re.sub(r"\s+", " ", t).strip().replace("|", "/")
    return t if len(t) <= n else t[: n - 3].rstrip() + "..."


def build_index(raw=None, manifest=None):
    raw = raw or RAW
    manifest = manifest if manifest is not None else load_manifest(os.path.join(raw, "_manifest.json"))
    manifest = {k: v for k, v in manifest.items() if k in in_force(manifest)}
    rows = summaries(raw, manifest)
    per_number = {}
    for e in manifest.values():
        per_number[e.get("number", "")] = per_number.get(e.get("number", ""), 0) + 1
    items = sorted(manifest.items(), key=lambda kv: (num_key(kv[1].get("number", "")), kv[1].get("title", "").lower()))
    stamps = sorted(e.get("captured", "") for e in manifest.values() if e.get("captured", "") != LEGACY_CAPTURED)
    sections, order = {}, []
    for name, e in items:
        sec = e.get("number", "").split(".")[0] if e.get("number", "") else "-"
        if sec not in sections:
            sections[sec] = []
            order.append(sec)
        sections[sec].append((name, e))
    lines = ["# HELP scrolls of the game (GENERATED)", "",
             "Generated by `python -B tools/kb_help.py index` from `kb/raw/help/_manifest.json` and the scrolls "
             "themselves. Do not edit; CI runs `index --check`. The text is evidence (`kb/raw/help/`, verbatim); "
             "HELP can be stale and live output wins (`kb/README.md`, confidence tags). Search: "
             "`python -B tools/kb_help.py find <words>`. Ask the game again: `python -B tools/kb_help.py todo`.", "",
             f"{len(manifest)} scrolls." + (f" Captured {stamps[0][:10]} to {stamps[-1][:10]}." if stamps else ""), ""]
    for sec in order:
        top = next((e.get("title", "") for _, e in sections[sec] if e.get("number", "") == sec), "")
        lines += [f"## {sec} {top}".rstrip() if sec != "-" else "## No number", "",
                  "| Number | Title | Summary | File |", "|---|---|---|---|"]
        for name, e in sections[sec]:
            n = e.get("number", "")
            summary = rows.get(n, "") if per_number[n] == 1 else ""
            if not summary and ("." in n or not n):
                summary = prose_line(read_file(os.path.join(raw, name)).split("\n")) if os.path.isfile(os.path.join(raw, name)) else ""
            lines.append(f"| {n or '-'} | {cell(e.get('title', '') + (' (CUT by a timeout)' if e.get('cut') else ''), 70)} | {cell(summary)} | [{name}](../raw/help/{name}) |")
        lines.append("")
    return "\n".join(lines)


def check_index(raw=None, index=None, out=print):
    raw, index = raw or RAW, index or INDEX
    manifest = load_manifest(os.path.join(raw, "_manifest.json"))
    if not manifest:
        out("kb_help index --check: NOT RUN -- no manifest (run `import` first)")
        return 2
    bad = []
    for name, e in sorted(manifest.items()):
        p = os.path.join(raw, name)
        if not os.path.isfile(p):
            bad.append(f"manifest names {name}, which is not in the folder")
        else:
            body = read_file(p)
            if not e.get("sha256"):
                bad.append(f"{name}: the manifest row has no sha256")
            elif sha_of(body) != e["sha256"]:
                bad.append(f"{name}: text differs from the manifest hash (evidence edited by hand? import again instead)")
            first = body.split("\n", 1)[0].strip()
            m = NUMBERED.match(first)
            number, title = (m.group(1), m.group(2).strip()) if m else ("", first)
            if (e.get("number", ""), e.get("title", "")) != (number, title):
                bad.append(f"{name}: the manifest says {e.get('number', '')!r} {e.get('title', '')!r}, the file's first line says "
                           f"{number!r} {title!r}")
    for f in sorted(os.listdir(raw)):
        if f.endswith(".txt") and f not in manifest:
            bad.append(f"{f}: in the folder, not in the manifest")
    want = build_index(raw, manifest)
    have = read_file(index).rstrip("\n") if os.path.isfile(index) else None
    if have is None or have != want.rstrip("\n"):
        bad.append("kb/help/INDEX.md is not current (run `python -B tools/kb_help.py index`)")
    for b in bad:
        out("FAIL: " + b)
    if not bad:
        out(f"kb_help index --check: PASS ({len(manifest)} scrolls)")
    return 1 if bad else 0


# ---------------------------------------------------------------------------------------------
# Find, todo
# ---------------------------------------------------------------------------------------------


def find(words, raw=None, limit=25, all_lines=False, out=print):
    raw = raw or RAW
    manifest = load_manifest(os.path.join(raw, "_manifest.json"))
    ws = [w.lower() for w in words]
    hits = []
    names = sorted(manifest, key=lambda n: (num_key(manifest[n].get("number", "")), n)) if manifest else \
        sorted(f for f in os.listdir(raw) if f.endswith(".txt"))
    force = in_force(names)
    for name in names:
        path = os.path.join(raw, name)
        if name not in force or not os.path.isfile(path):
            continue
        lines = read_file(path).split("\n")
        low = "\n".join(lines).lower()
        if all(w in low for w in ws):
            hits.append((name, [(i + 1, l) for i, l in enumerate(lines) if any(w in l.lower() for w in ws)]))
    for name, ls in hits[:limit]:
        e = manifest.get(name, {})
        out(f"{e.get('number', '')} {e.get('title', '')}  [{name}]".strip())
        for i, l in (ls if all_lines else ls[:4]):
            out(f"  {i}: {l.strip()[:150]}")
    out(f"{len(hits)} scroll(s) hold: {' '.join(words)}" + (f" (showing {limit})" if len(hits) > limit else ""))
    return hits


# Scrolls that a multiple-match list names and that no capture has held yet (2026-12-15: 19.3.2 and 19.10.37).
# `todo` asks for them whatever the manifest says, until a capture holds them (the command is then in the manifest).
NEVER_CAPTURED = [("19.3.2", "help flashclient"), ("19.3.2", "help android"),
                  ("19.10.37", "help paladin artefacts"), ("19.10.37", "help psion artefacts")]


def todo(section=None, per_line=30, raw=None, out=print):
    raw = raw or RAW
    manifest = load_manifest(os.path.join(raw, "_manifest.json"))
    pairs = []
    force = in_force(manifest)
    for name, e in manifest.items():
        if name not in force:
            continue
        c = e.get("command", "")
        pairs.append((e.get("number", ""), c if c.lower().startswith("help ") else "help " + c, name))
    have = {c.lower() for _, c, _ in pairs}
    pairs += [(n, c, "") for n, c in NEVER_CAPTURED if c.lower() not in have]
    pairs.sort(key=lambda t: (num_key(t[0]), t[1].lower()))
    cmds = [c for n, c, _ in pairs if not section or n == section or n.startswith(section + ".")]
    seen, uniq = set(), []
    for c in cmds:
        if c.lower() not in seen:
            seen.add(c.lower())
            uniq.append(c)
    for i in range(0, len(uniq), per_line):
        out("kbcapture " + " | ".join(uniq[i:i + per_line]))
    out(f"-- {len(uniq)} command(s); then: python -B tools/kb_help.py import --file <kb_capture.txt>")
    return uniq


def main(argv=None):
    if list(argv if argv is not None else sys.argv[1:]) == ["--check"]:  # the CI row form: `kb_help.py --check` = `index --check`
        return check_index()
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("import")
    p.add_argument("--file", required=True)
    p.add_argument("--dry-run", action="store_true")
    p.add_argument("--full-diff", action="store_true")
    p = sub.add_parser("index")
    p.add_argument("--check", action="store_true")
    p = sub.add_parser("find")
    p.add_argument("words", nargs="+")
    p.add_argument("--limit", type=int, default=25)
    p.add_argument("--all-lines", action="store_true")
    p = sub.add_parser("todo")
    p.add_argument("--section")
    p.add_argument("--per-line", type=int, default=30)
    a = ap.parse_args(argv)
    if a.cmd == "import":
        with open(a.file, encoding="utf-8", errors="replace") as fh:
            run_import(fh.read(), dry=a.dry_run, full_diff=a.full_diff)
        return 0
    if a.cmd == "index":
        if a.check:
            return check_index()
        os.makedirs(os.path.dirname(INDEX), exist_ok=True)
        text = build_index()
        with open(INDEX, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text.rstrip("\n") + "\n")
        print(f"wrote {INDEX}")
        return 0
    if a.cmd == "find":
        find(a.words, limit=a.limit, all_lines=a.all_lines)
        return 0
    todo(a.section, a.per_line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
