#!/usr/bin/env python3
"""The shared store: what is not in OneDrive yet, copied there so the other computer can read it (docs/plans/shared-store.md).

The maintainer, 2026-12-21: computer resources he "can reach regardless of if we are on a laptop, or computer or desktop".

    python -B tools/shared_store.py push [--dry-run]        # this computer's files into <store>/<COMPUTERNAME>/
    python -B tools/shared_store.py status                  # each computer in the store, and what of ours is not pushed
    python -B tools/shared_store.py tasks [computer]        # the open tasks of the OTHER computers
    python -B tools/shared_store.py get wades [--dry-run]   # their wade records into %LOCALAPPDATA%/LEVI/wades-shared/
    python -B tools/shared_store.py get db|analysis|all     # their databases, reports into %LOCALAPPDATA%/LEVI/shared/<computer>/

STORE    env LEVI_SHARE, else %OneDrive%/LEVI. Never inside a git work tree: these are private files.
COPIED   tasks/ledger.jsonl            the task ledger (tools/task_ledger.py, LEVI_TASKS), up to its last whole line
         memory/*.md                   the Claude memory notes of the start folder; another folder's are memory/<folder>/*.md
         wades-raw/<profile>/*.log.gz  CLOSED raw wade records: the client's folder, and the store of tools/wade_raw.py
                                       (<repo>/../.wades/raw, env LEVI_WADES), whose records are under wades-raw/stored/
         db/<name>.db.gz               *.db in <repo>/../.wades (LEVI_WADES) and %LOCALAPPDATA%/LEVI/db (.wades wins a shared name):
                                       a snapshot by SQLite's backup from a read-only connection, never the live file's bytes
         reports/..., analysis/...     the same two folders of %LOCALAPPDATA%/LEVI, text suffixes only (SUFFIXES), no name that
                                       looks like a credential
RULES    One writer for each folder: a computer writes only into its own. A file goes to a temporary name and then os.replace; an
         unchanged one is not written again (size and sha256 in manifest.json; for a wade record also size and time of its source,
         so it is not read again; the same for a report, and for a database with no content in a -wal file). push deletes nothing from the store. A ledger that does not continue the stored one is written only
         after the stored one was saved as tasks/ledger-replaced-<time>.jsonl; an empty note never goes over a note with text.
         One push of a computer at a time (a lock outside the store).
EXIT     0 done, 1 cannot run (or a file could not be read or written), 2 usage.
Tests: tools/test_shared_store.py.
"""
import argparse
import contextlib
import glob
import gzip
import hashlib
import json
import os
import platform
import re
import shutil
import sqlite3
import sys
import tempfile
import time
import zlib
from pathlib import Path

sys.dont_write_bytecode = True
TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import task_ledger as tl                                    # standard library only, and read-only here
import wade_raw as wr                                       # standard library only

BIG = 100 * 1024 ** 2                                       # for a database: of the packed copy
DB_BIG = 1024 ** 3                                          # for a database: of the source
BUSY_WAIT = 2.0                                             # how long a locked database is waited for
SIDECARS = ("-wal", "-shm", "-journal")
ANALYSIS = ("reports", "analysis")                          # folders of %LOCALAPPDATA%/LEVI, and of the store
SUFFIXES = (".html", ".md", ".json", ".jsonl", ".csv", ".py", ".lua", ".sh", ".sql", ".txt")
CREDENTIAL = re.compile(r"token|secret|password|credential|\.env|\.key|\.pem", re.I)
LEDGER = "tasks/ledger.jsonl"
MANIFEST = "manifest.json"
TMP = re.compile(r"\.tmp\d+$")
REPLACED = "tasks/ledger-replaced-"
TRIES, RETRY_WAIT = 3, 0.5                                  # OneDrive holds a file for a moment while it syncs it
LOCK_WAIT = 60.0
BAD_GZIP = (OSError, EOFError, ValueError, zlib.error)      # damaged data raises zlib.error, which is none of the others


class Cannot(Exception):
    pass


def say(text):
    print(str(text).encode("ascii", "replace").decode("ascii"))


def some(names, cap=5):
    names = sorted(names)
    return ", ".join(names[:cap]) + (" and %d more" % (len(names) - cap) if len(names) > cap else "")


def computer():
    name = os.environ.get("COMPUTERNAME") or platform.node()
    if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", name or ""):
        raise Cannot("this computer has no usable name (COMPUTERNAME)")
    return name


def store_dir():
    path = os.environ.get("LEVI_SHARE")
    if not path:
        base = os.environ.get("OneDrive")
        if not base:
            raise Cannot("no store: set LEVI_SHARE, or sign in to OneDrive (no OneDrive variable here)")
        if not os.path.isdir(base):                         # signed out, or moved: a folder made here would not be shared
            raise Cannot("no store: the OneDrive folder %s is not there (sign in to OneDrive, or set LEVI_SHARE)" % base)
        path = os.path.join(base, "LEVI")
    if wr.in_git(os.path.join(path, computer())):           # this also sees a tree at the store or above it
        raise Cannot("the store %s is inside a git work tree: private files never go there" % path)
    return path


def local_app():
    base = os.environ.get("LOCALAPPDATA")
    return os.path.join(base, "LEVI") if base else None


def wades_dir():
    return os.environ.get("LEVI_WADES") or os.path.join(os.path.dirname(os.path.dirname(TOOLS)), ".wades")


def read(path):
    with open(path, "rb") as fh:
        return fh.read()


def write(path, data, check=None):
    """Temporary name in the same folder, then os.replace: a reader never sees half a file. `check(tmp)` may refuse it."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = "%s.tmp%d" % (path, os.getpid())
    try:
        with open(tmp, "wb") as fh:
            fh.write(data)
            fh.flush()
            os.fsync(fh.fileno())
        if check:
            check(tmp)
        for attempt in range(1, TRIES + 1):
            try:
                os.replace(tmp, path)
                break
            except OSError:
                if attempt == TRIES:
                    raise
                time.sleep(RETRY_WAIT)
    finally:
        if os.path.exists(tmp):
            try:
                os.remove(tmp)
            except OSError:
                pass


def files_in(folder):
    """{relative path with "/": full path} of every file under a folder, leftover temporary files left out."""
    found = {}
    for at, _, names in os.walk(folder):
        for name in names:
            if not TMP.search(name):
                full = os.path.join(at, name)
                found[os.path.relpath(full, folder).replace("\\", "/")] = full
    return found


def leftovers(folder):
    """Temporary files of a push that was killed."""
    return sorted(os.path.relpath(os.path.join(at, n), folder).replace("\\", "/")
                  for at, _, names in os.walk(folder) for n in names if TMP.search(n))


def conflicts(rels, computers):
    """OneDrive's conflict copies: "-<COMPUTERNAME>" (and maybe "-2") before an extension, beside the file it is a copy of."""
    if not computers:
        return []
    mark = re.compile(r"-(?:%s)(?:-\d+)?(?=\.)" % "|".join(re.escape(c) for c in computers), re.I)
    low = {r.lower() for r in rels}
    out = []
    for rel in rels:
        head, _, name = rel.rpartition("/")
        plain = mark.sub("", name)
        if plain != name and ((head + "/" if head else "") + plain).lower() in low:
            out.append(rel)
    return sorted(out)


def computers_in(store):
    try:
        return sorted(n for n in os.listdir(store) if os.path.isdir(os.path.join(store, n)))
    except OSError:
        return []


def others(store):
    me = computer().lower()
    return [n for n in computers_in(store) if n.lower() != me]


# ------------------------------------------------------------------------------------------------------------ our files

def unpack(data):
    """The bytes of a gzip, or None when it is damaged."""
    try:
        return gzip.decompress(data)
    except BAD_GZIP:
        return None


def pack(data):
    return gzip.compress(data, 9, mtime=0)                  # no time in the header: the same record gives the same bytes


class Item:
    """One file of ours. A note and the ledger are read at once. A wade record is read only when it has to be, one at a time:
    all of them together can be 2 GB. `stamp` is the size and time of its source."""

    def __init__(self, path, data=None, packed=False, stamp=None):
        self.path, self.data, self.packed, self.stamp = path, data, packed, stamp

    def load(self):
        if self.data is not None:
            return self.data
        data = read(self.path)
        return pack(data) if self.packed else data


def wal_has_content(path):
    try:
        return os.path.getsize(path + "-wal") > 0
    except FileNotFoundError:
        return False
    except OSError:
        return True


def sqlite_uri(path, mode):
    return Path(os.path.abspath(path)).as_uri() + "?mode=" + mode


def quick_check(db):
    rows = db.execute("PRAGMA quick_check").fetchall()
    if rows != [("ok",)]:
        raise sqlite3.DatabaseError("fails quick_check")


def snapshot(path):
    """The bytes of a consistent copy of a live database, made in a temporary folder outside the store. OSError when the source
    is not a readable SQLite database or stays locked."""
    if not os.path.getsize(path):                           # SQLite would take it for an empty database
        raise OSError("an empty file")
    folder = tempfile.mkdtemp(prefix="levi-db-")
    try:
        copy, until = os.path.join(folder, "copy.db"), time.monotonic() + BUSY_WAIT

        def waited(status, remaining, total):               # backup() itself retries a locked database without end
            if status != 101 and time.monotonic() > until:      # 101 = SQLITE_DONE; a locked one has no "remaining"
                raise OSError("locked: tried for %g s" % BUSY_WAIT)
        try:
            with contextlib.closing(sqlite3.connect(sqlite_uri(path, "ro"), uri=True, timeout=BUSY_WAIT)) as src, \
                    contextlib.closing(sqlite3.connect(copy)) as dst:
                src.backup(dst, progress=waited, sleep=0.1)
                dst.execute("PRAGMA journal_mode=DELETE")    # one file that needs no -wal beside it
                quick_check(dst)
        except sqlite3.Error as e:
            raise OSError("not a readable database: %s" % e)
        return read(copy)
    finally:
        shutil.rmtree(folder, ignore_errors=True)


class DbItem(Item):
    """A database. The stamp is left out while a -wal file has content: a commit there does not touch the source's time."""

    raw = None

    def load(self):
        data = snapshot(self.path)
        self.raw = len(data)
        return pack(data)


class Found:
    """What this computer has: `files` {store path: Item}, `lines` to say, `unread` (a source that is there and could not be read,
    a failure) and `kept` (store paths whose source is still here, although this run does not take it)."""

    def __init__(self, held):
        self.held, self.files, self.lines, self.unread, self.kept = held, {}, [], set(), set()

    def not_read(self, rel, why):
        self.lines.append("not read: %s (%s)" % (rel, getattr(why, "strerror", None) or why))
        self.unread.add(rel)
        self.kept.add(rel)

    def too_big(self, rel):
        self.lines.append("skipped, over 100 MB: %s" % rel)
        self.kept.add(rel)


def read_source(rel, path, found):
    try:
        if os.path.getsize(path) > BIG:
            found.too_big(rel)
            return None
        return read(path)
    except FileNotFoundError:                               # moved or deleted since it was listed
        return None
    except OSError as e:
        found.not_read(rel, e)
        return None


def ledger_source(found):
    data = read_source(LEDGER, tl.ledger_path(), found) if os.path.isfile(tl.ledger_path()) else None
    if data is not None:
        data = data[:data.rfind(b"\n") + 1]                 # to the last whole line: a torn last line never goes
    if data and data.strip():
        found.files[LEDGER] = Item(tl.ledger_path(), data)
    elif LEDGER not in found.kept:
        found.lines.append("missing: no task ledger on this computer (LEVI_TASKS)")


def listing(folder, rel, found, kept_prefix):
    """The names in a folder. A folder that cannot be listed is not an empty one."""
    try:
        return sorted(os.listdir(folder))
    except (FileNotFoundError, NotADirectoryError):
        return []
    except OSError as e:
        found.not_read(rel, e)
        found.kept.update(r for r in found.held if r.startswith(kept_prefix))
        return []


def memory_source(found):
    root = tl.projects_root()
    any_note = False
    for name in listing(root, "memory", found, "memory/"):
        if not name.lower().startswith(tl.PROJECT_PREFIX):
            continue
        extra = name[len(tl.PROJECT_PREFIX):].strip("-")
        folder = os.path.join(root, name, "memory")
        prefix = "/".join(p for p in ("memory", extra) if p) + "/"
        for note in listing(folder, prefix.rstrip("/"), found, prefix):
            if note.startswith(".") or not note.lower().endswith(".md"):
                continue
            any_note = True
            path = os.path.join(folder, note)
            data = read_source(prefix + note, path, found)
            if data is not None:
                found.files[prefix + note] = Item(path, data)
    if not any_note:
        found.lines.append("missing: no memory notes on this computer")


def stamped_item(rel, path, packed, found):
    try:
        st = os.stat(path)
    except FileNotFoundError:
        return None
    except OSError as e:
        found.not_read(rel, e)
        return None
    if st.st_size > BIG:
        found.too_big(rel)
        return None
    return Item(path, packed=packed, stamp=[st.st_size, st.st_mtime_ns])


def wade_source(found):
    """A record that the timer moved from the client's folder into .wades/raw keeps the path it got first."""
    have = {}                                               # name.log.gz -> the paths our store folder holds for it
    for rel in sorted(found.held):
        if rel.startswith("wades-raw/"):
            have.setdefault(rel.rsplit("/", 1)[-1], []).append(rel)
    client = {}                                             # name.log.gz -> the paths of the client's records (one a profile)
    base, now, any_record = local_app(), time.time(), False
    live = os.path.join(base, "wades-raw") if base else None
    for path in sorted(glob.glob(os.path.join(glob.escape(live), "*", "*.log")) if live else []):
        name, profile = os.path.basename(path), os.path.basename(os.path.dirname(path))
        if not wr.NAME.match(name):
            continue
        gz = name + ".gz"
        rel = "wades-raw/%s/%s" % (profile, gz)
        if rel not in found.held and have.get(gz) == ["wades-raw/stored/" + gz]:
            rel = have[gz][0]
        try:
            if not wr.closed(path, now):
                with open(path, "rb") as fh:                # closed() says False for a file that it cannot read too
                    fh.read(1)
                found.lines.append("still written, left for later: %s" % name)
                found.kept.update([rel] + have.get(gz, []))
                continue
            if not wr.is_record(path):
                found.kept.add(rel)
                continue
        except FileNotFoundError:
            continue
        except OSError as e:
            found.not_read(rel, e)
            continue
        item = stamped_item(rel, path, True, found)
        if item:
            found.files[rel] = item
            client.setdefault(gz, []).append(rel)
            any_record = True
    store = wr.folder(wades_dir())
    for name in listing(store, "wades-raw/stored", found, "wades-raw/"):
        if not (name.endswith(".log.gz") and wr.NAME.match(name[:-3])):
            continue
        any_record = True
        path = os.path.join(store, name)
        held = have.get(name, [])
        rel = held[0] if len(held) == 1 else "wades-raw/stored/" + name
        if name in client:                                  # in both places: the longer one, when it is the same record
            try:
                long = unpack(read(path))
                if long is None:
                    found.lines.append("does not read as gzip, the client's copy goes: %s" % name)
                    continue
                short = {r: read(found.files[r].path) for r in client[name]}
            except OSError as e:
                found.not_read("wades-raw/stored/" + name, e)
                continue
            if any(data.startswith(long) for data in short.values()):
                continue                                    # the client's copy holds all of it
            rel = next((r for r, data in short.items() if long.startswith(data)), "wades-raw/stored/" + name)
        item = stamped_item(rel, path, False, found)
        if item:
            found.files[rel] = item
    if not any_record:
        found.lines.append("missing: no closed wade record on this computer")


def db_source(found):
    base, taken, unlisted = local_app(), {}, False
    for folder, label in ((wades_dir(), ".wades"), (os.path.join(base, "db") if base else None, "LEVI/db")):
        for name in listing(folder, "db (%s)" % label, found, "db/") if folder else []:
            path = os.path.join(folder, name)
            if not name.lower().endswith(".db") or not os.path.isfile(path):
                continue
            rel = "db/%s.gz" % name
            if name.lower() in taken:
                found.lines.append("two databases named %s: the one in %s is taken, not the one in %s"
                                   % (name, taken[name.lower()], label))
                continue
            taken[name.lower()] = label
            if CREDENTIAL.search(name):
                found.lines.append("skipped, looks like a credential: %s" % rel)
                found.kept.add(rel)
                continue
            try:
                st = os.stat(path)
            except FileNotFoundError:
                continue
            except OSError as e:
                found.not_read(rel, e)
                continue
            if st.st_size > DB_BIG:
                found.lines.append("skipped, the database is over 1 GB: %s" % rel)
                found.kept.add(rel)
                continue
            found.files[rel] = DbItem(path, packed=True,
                                      stamp=None if wal_has_content(path) else [st.st_size, st.st_mtime_ns])
    if not taken:
        found.lines.append("missing: no database on this computer")


def analysis_source(found):
    base, other, any_file = local_app(), [], False
    for top in ANALYSIS:
        root = os.path.join(base, top) if base else None
        if not root or not os.path.isdir(root):
            continue

        def failed(e, top=top, root=root):
            if not isinstance(e, FileNotFoundError):
                rel = os.path.relpath(e.filename or root, root).replace("\\", "/")
                rel = top if rel == "." else "%s/%s" % (top, rel)
                found.not_read(rel, e)
                found.kept.update(r for r in found.held if r.startswith(rel + "/"))
        for at, folders, names in os.walk(root, onerror=failed):
            inside_rel = os.path.relpath(at, root).replace("\\", "/")
            head = top if inside_rel == "." else "%s/%s" % (top, inside_rel)
            for name in sorted(folders):
                if name.startswith(".") or CREDENTIAL.search(name):
                    folders.remove(name)
                    if CREDENTIAL.search(name):
                        found.lines.append("skipped, looks like a credential: %s/%s/" % (head, name))
                        found.kept.update(r for r in found.held if r.startswith("%s/%s/" % (head, name)))
            for name in sorted(names):
                rel = "%s/%s" % (head, name)
                if CREDENTIAL.search(name):
                    found.lines.append("skipped, looks like a credential: %s" % rel)
                    found.kept.add(rel)
                elif name.startswith(".") or TMP.search(name):
                    continue
                elif not name.lower().endswith(SUFFIXES):
                    other.append(rel)
                else:
                    any_file = True
                    item = stamped_item(rel, os.path.join(at, name), False, found)
                    if item:
                        found.files[rel] = item
    if other:
        found.lines.append("skipped, a suffix that is not copied: %d (%s)" % (len(other), some(other)))
    if not any_file:
        found.lines.append("missing: no report or analysis file on this computer")


def sources(mine):
    found = Found(files_in(mine))
    ledger_source(found)
    memory_source(found)
    wade_source(found)
    db_source(found)
    analysis_source(found)
    return found


def manifest(folder):
    try:
        with open(os.path.join(folder, MANIFEST), "rb") as fh:
            data = json.loads(fh.read())
        return data if isinstance(data.get("files"), dict) else {"files": {}}
    except (OSError, ValueError, AttributeError):
        return {"files": {}}


def entry(data, stamp=None):
    out = {"size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
    if stamp:
        out["src"] = stamp
    return out


def compare(record, rel, item, held):
    """None when the store holds this file already, else (data, its manifest entry). `record` gets the new source stamp of a
    file whose bytes did not change. OSError when the source cannot be read."""
    old = record.get(rel)
    try:
        there = rel in held and isinstance(old, dict) and os.path.getsize(held[rel]) == old.get("size")
    except OSError:
        there = False
    if there and item.stamp and old.get("src") == item.stamp:
        return None
    data = item.load()
    new = entry(data, item.stamp)
    if there and (old.get("size"), old.get("sha256")) == (new["size"], new["sha256"]):
        record[rel] = dict({k: old[k] for k in ("at", "raw") if k in old}, **new)
        return None
    return data, new


def empty_over_text(rel, data, held):
    try:
        return rel.startswith("memory/") and not data and rel in held and os.path.getsize(held[rel]) > 0
    except OSError:
        return True


def bad_copies(found, computers):
    """Conflict copies in our folder. A file that we have under that name is ours, not a copy."""
    return [r for r in conflicts(found.held, computers) if r not in found.files and r not in found.kept]


def gone_from_here(found, computers):
    skip = set(bad_copies(found, computers)) | set(found.files) | found.kept | {MANIFEST}
    return [r for r in found.held if r not in skip and not r.startswith(REPLACED)]


def keep_old_ledger(mine, data, held, dry, lines):
    """Before a ledger that does not continue the stored one goes over it (a lost or replaced ledger): save the stored one."""
    if LEDGER not in held:
        return
    old = read(held[LEDGER])
    if data.startswith(old):
        return
    stem = REPLACED + tl.now_utc().strftime("%Y%m%d-%H%M%S")
    rel, n = stem + ".jsonl", 1
    while os.path.exists(os.path.join(mine, rel)):
        n += 1
        rel = "%s-%d.jsonl" % (stem, n)
    if not dry:
        write(os.path.join(mine, rel), old)
    lines.append("the ledger here does not continue the stored one: the stored one %s as %s"
                 % ("would be kept" if dry else "is kept", rel))


# ------------------------------------------------------------------------------------------------------------- commands

def lock_dir():
    """On this computer, never in the store."""
    return os.path.join(local_app() or tempfile.gettempdir(), "shared-store")


def cmd_push(args):
    store = store_dir()
    if args.dry_run:
        return push(store, True)
    try:
        with tl.Lock(lock_dir(), LOCK_WAIT):
            return push(store, False)
    except tl.LockTimeout:
        raise Cannot("another push of this computer is running: try again")


def push(store, dry):
    mine = os.path.join(store, computer())
    found = sources(mine)
    held, lines = found.held, found.lines
    record = dict(manifest(mine)["files"])
    wrote, same, failed = 0, 0, 0
    for rel in sorted(found.files):
        item = found.files[rel]
        try:
            new = compare(record, rel, item, held)
        except FileNotFoundError:
            lines.append("moved during the push, left for later: %s" % rel)
            continue
        except OSError as e:
            found.not_read(rel, e)
            continue
        if new is None:
            same += 1
            continue
        data, row = new
        if rel.startswith("db/"):
            if len(data) > BIG:
                found.lines.append("skipped, over 100 MB packed: %s" % rel)
                found.kept.add(rel)
                continue
            row.update(at=tl.iso(tl.now_utc()), raw=item.raw)
        if empty_over_text(rel, data, held):
            lines.append("skipped, empty here but not in the store: %s" % rel)
            continue
        if rel.startswith("wades-raw/") and not item.packed and unpack(data) is None:
            found.not_read(rel, "does not read as gzip")     # never over a copy in the store that may be good
            continue
        try:
            if rel == LEDGER:
                keep_old_ledger(mine, data, held, dry, lines)
            if not dry:
                write(os.path.join(mine, rel), data)
        except OSError as e:
            lines.append("NOT written: %s (%s)" % (rel, e.strerror or e))
            failed += 1
            continue
        if dry:
            lines.append("would write %s (%d bytes)" % (rel, len(data)))
        record[rel] = row
        wrote += 1
    for line in lines:
        say(line)
    failed += len(found.unread)
    gone = gone_from_here(found, computers_in(store))
    if gone:
        say("gone here, kept in the store: %d (%s)" % (len(gone), some(gone)))
    if dry:
        say("dry run: %d to write, %d unchanged, %d failed, nothing written" % (wrote, same, failed))
        return 1 if failed else 0
    try:
        write(os.path.join(mine, MANIFEST), json.dumps({"pushed": tl.iso(tl.now_utc()), "files": record}, indent=1,
                                                       sort_keys=True).encode("ascii"))
    except OSError as e:
        say("NOT written: %s (%s)" % (MANIFEST, e.strerror or e))
        failed += 1
    say("pushed to %s: %d written, %d unchanged, %d failed" % (mine, wrote, same, failed))
    return 1 if failed else 0


def open_tasks(path):
    state, now = tl.replay(path), tl.now_utc()
    return sorted((t for t in state.tasks.values() if tl.is_open_work(t, now)), key=lambda t: (t["p"], tl._num(t["id"])))


def ledger_rows(folder):
    """(text for the computer's line, its open tasks, False when the ledger is there and was not read whole)."""
    path = os.path.join(folder, LEDGER)
    if not os.path.isfile(path):
        return "no ledger", [], True
    try:
        state, now = tl.replay(path), tl.now_utc()
        rows = sorted((t for t in state.tasks.values() if tl.is_open_work(t, now)), key=lambda t: (t["p"], tl._num(t["id"])))
    except Exception as e:                                  # a ledger of a newer tool, or half synced: the other rows go on
        return "ledger not read (%s)" % type(e).__name__, [], False
    text = "%d open tasks" % len(rows)
    if state.bad_lines:
        text += ", %d broken lines not read" % len(state.bad_lines)
    return text, rows, not state.bad_lines


def megabytes(size):
    return "%.1f MB" % (size / 1024 ** 2) if isinstance(size, int) else "? MB"


def database_lines(folder, held):
    """The databases of one computer, from its manifest (an old one has no "raw" and no "at")."""
    data = manifest(folder)
    out = []
    for rel in sorted(data["files"]):
        row = data["files"][rel]
        if rel.startswith("db/") and rel in held and isinstance(row, dict):
            out.append("  %s: %s (%s packed), copied %s" % (rel[3:-3], megabytes(row.get("raw")), megabytes(row.get("size")),
                                                          row.get("at") or data.get("pushed") or "?"))
    return out


def cmd_status(args):
    store = store_dir()
    me = computer()
    names = computers_in(store)
    mine = os.path.join(store, me)
    found = sources(mine)
    bad = bad_copies(found, names + [me])
    say("store: %s" % store)
    for name in names:
        folder = os.path.join(store, name)
        held = files_in(folder)
        copies = bad if name.lower() == me.lower() else conflicts(held, names + [me])
        count = len([r for r in held if r != MANIFEST and r not in copies])
        say("%s%s: pushed %s, %d files, %s" % (name, " (this one)" if name.lower() == me.lower() else "",
                                             manifest(folder).get("pushed") or "never (no manifest)", count,
                                             ledger_rows(folder)[0]))
        for line in database_lines(folder, held):
            say(line)
    record = manifest(mine)["files"]
    waiting = []
    for rel in sorted(found.files):
        try:
            new = compare(record, rel, found.files[rel], found.held)
        except FileNotFoundError:
            continue
        except OSError as e:
            found.not_read(rel, e)
            continue
        if new is None:
            continue
        if rel.startswith("db/") and len(new[0]) > BIG:
            found.lines.append("skipped, over 100 MB packed: %s" % rel)
        elif empty_over_text(rel, new[0], found.held):
            found.lines.append("skipped, empty here but not in the store: %s" % rel)
        else:
            waiting.append(rel)
    waiting = sorted(set(waiting) | found.unread)
    say("not pushed yet: %d%s" % (len(waiting), " (%s)" % some(waiting) if waiting else ""))
    for line in found.lines:
        say(line)
    if bad:
        say("OneDrive conflict copies in our folder: %d (%s)" % (len(bad), some(bad)))
    left = leftovers(mine)
    if left:
        say("temporary files of a stopped push in our folder, delete them by hand: %d (%s)" % (len(left), some(left)))
    return 0


def cmd_tasks(args):
    store = store_dir()
    names = others(store)
    if args.computer:
        names = [n for n in names if n.lower() == args.computer.lower()]
        if not names:
            raise Cannot("no other computer of that name in the store: %s" % args.computer)
    if not names:
        say("no other computer in the store yet")
    code = 0
    for name in names:
        folder = os.path.join(store, name)
        text, rows, whole = ledger_rows(folder)
        say("%s (pushed %s): %s" % (name, manifest(folder).get("pushed") or "?", text))
        code = code if whole else 1
        for t in rows:
            say("  %s P%d %s | %s | next: %s" % (t["id"], t["p"], t["state"], tl.clip(t["title"], 80), tl.clip(t["next"], 80)))
    return code


class Refused(ValueError):
    pass


def inside(folder, rel):
    """The path of `rel` under `folder`, or None when it would leave it ("..", absolute, a drive letter, a link)."""
    parts = rel.replace("\\", "/").split("/")
    if any(p in ("", ".", "..") or ":" in p for p in parts):
        return None
    target = os.path.join(folder, *parts)
    base = os.path.normcase(os.path.realpath(folder))
    return target if os.path.normcase(os.path.realpath(target)).startswith(os.path.join(base, "")) else None


def check_database(tmp, target):
    """Before a fetched database takes its place: it must pass, and no -wal of the old copy may be applied to it."""
    try:
        with contextlib.closing(sqlite3.connect(sqlite_uri(tmp, "rw"), uri=True)) as db:
            quick_check(db)
    except sqlite3.Error as e:
        raise Refused("not a good database: %s" % e)
    finally:
        for ext in SIDECARS:
            if os.path.exists(tmp + ext):
                os.remove(tmp + ext)
    for ext in SIDECARS:
        if os.path.exists(target + ext):
            os.remove(target + ext)


def wanted(what, rel):
    """(the folder under the destination, the path below it) for a store path that `get <what>` takes, else None."""
    top, _, rest = rel.partition("/")
    if what == "wades" and top == "wades-raw" and rel.endswith(".log.gz"):
        return "", rest[:-3]
    if what == "db" and top == "db" and rel.endswith(".db.gz"):
        return "db", rest[:-3]
    if what == "analysis" and top in ANALYSIS:
        return top, rest
    return None


def fetch(what, store, base, dry):
    # beside wades-raw, never in it; and never over this computer's own databases
    dest = os.path.join(base, "wades-shared" if what == "wades" else "shared")
    if wr.in_git(dest):
        raise Cannot("%s is inside a git work tree" % dest)
    wrote, same, failed = 0, 0, 0
    names = others(store)
    for name in names:
        held = files_in(os.path.join(store, name))
        bad = set(conflicts(held, names + [computer()]))
        for rel in sorted(held):
            want = wanted(what, rel)
            if not want or rel in bad:
                continue
            sub, rest = want
            root = os.path.join(dest, name, sub) if sub else os.path.join(dest, name)
            target = inside(root, rest)
            if not target:
                say("refused, the path leaves the destination: %s/%s" % (name, rel))
                failed += 1
                continue
            if what == "analysis" and (not rel.lower().endswith(SUFFIXES) or CREDENTIAL.search(rel)
                                       or any(p.startswith(".") for p in rest.split("/"))):
                say("not taken, not a file that is shared: %s/%s" % (name, rel))
                continue
            try:
                data = read(held[rel])
                if rel.startswith(("wades-raw/", "db/")):
                    data = gzip.decompress(data)
                if os.path.isfile(target) and read(target) == data and not (what == "db" and wal_has_content(target)):
                    same += 1
                    continue
                if dry:
                    say("would write %s" % target)
                else:
                    write(target, data, (lambda tmp, t=target: check_database(tmp, t)) if what == "db" else None)
                wrote += 1
            except BAD_GZIP as e:
                say("not taken: %s/%s (%s)" % (name, rel, e if isinstance(e, Refused) else type(e).__name__))
                failed += 1
    say("%s%s%s: %d written, %d unchanged, %d failed" % ("dry run, " if dry else "", dest,
                                                       "" if what == "wades" else " (%s)" % what, wrote, same, failed))
    return 1 if failed else 0


def cmd_get(args):
    store = store_dir()
    base = local_app()
    if not base:
        raise Cannot("no LOCALAPPDATA variable: nowhere to put the files")
    whats = ("wades", "db", "analysis") if args.what == "all" else (args.what,)
    return max([fetch(what, store, base, args.dry_run) for what in whats])


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="command", required=True)
    sub.add_parser("push").add_argument("--dry-run", action="store_true")
    sub.add_parser("status")
    sub.add_parser("tasks").add_argument("computer", nargs="?")
    get = sub.add_parser("get")
    get.add_argument("what", choices=["wades", "db", "analysis", "all"])
    get.add_argument("--dry-run", action="store_true")
    a = ap.parse_args(argv)
    try:
        return {"push": cmd_push, "status": cmd_status, "tasks": cmd_tasks, "get": cmd_get}[a.command](a)
    except Cannot as e:
        say(e)
        return 1
    except OSError as e:
        say("cannot run: %s" % e)
        return 1


if __name__ == "__main__":
    sys.exit(main())
