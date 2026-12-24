"""The raw wade records: store them, limit them, read them.

The client (misc_scripts/026_Fight_Log.lua, "THE WADE RECORD") writes every line of a wade to a folder OUTSIDE the Mudlet profile, because
the profile can be in OneDrive: %LOCALAPPDATA%/LEVI/wades-raw/<profile name>/ (with no such variable: <profile>/wades/raw). This tool takes the
CLOSED files into <repo>/../.wades/raw/<name>.gz and deletes the client's copy only after the stored one was read back and is the same.

    python -B tools/wade_raw.py store [--profile DIR] [--out DIR] [--dry]   # what `wade_report.py auto` does every 15 minutes
    python -B tools/wade_raw.py list                                        # the stored records
    python -B tools/wade_raw.py show <name> [--from HH:MM:SS] [--to HH:MM:SS] [--kinds "|P>"]
    python -B tools/wade_raw.py lag <name>                                  # answers of the game, and stalls of our client
    python -B tools/wade_raw.py sips <name>                                 # the server's sip line, and the seconds under 80% with the sip free

A FILE IS CLOSED when its last row is `# stopped: ...`, or when nothing wrote to it for ABANDONED seconds (Mudlet was killed). An open one is left.

THE LIMIT is LIMIT bytes for the stored files. A record goes as a whole, with all its parts, and the OLDEST record first, by the date in the name.
The newest KEEP records never go, and a record with a name in raw/keep.txt (one a line, any of its parts) never goes. Each deletion is a line in auto.log.

ONE RUN AT A TIME: `store` takes the same lock as the scheduled run (wade_report.Lock). A stored file is never opened for writing: a new one is written
beside it, read back, and only then put in its place.

PRIVACY. The client leaves chat out (026). The files still name the players we met, so they stay on this machine: this tool refuses a store inside a
git work tree, sends nothing, and tools/fightlog_import.py refuses a wade record, so no tool puts one into kb/raw.

THE FORMAT is the fight log's: "<HH:MM:SS.mmm> <kind> <text>", the kinds in the head of 026. `rows(path)` gives (epoch, line number, kind, text): the
head of each part has the epoch of its start, and the day changes when the clock goes back.
"""
import argparse
import glob
import gzip
import os
import re
import sys
import time
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ABANDONED = 12 * 3600
LIMIT = 2 * 1024 ** 3
KEEP = 20
ORPHAN = 3600              # a half-written `.new` file of a run that was killed is deleted after this long
NAME = re.compile(r"^(\d{4}-\d\d-\d\d_\d{6}_\w+?)(?:_part(\d+))?\.log$")
HEAD = "# LEVI wade record | version "
HEADER = re.compile(r"^# LEVI (wade record|fight log) \| version (\S+) \| started (\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)(?: \| epoch ([\d.]+))?")
ROW = re.compile(r"^(\d\d):(\d\d):(\d\d)\.(\d\d\d) (\S+) ?(.*)$")


def key(path):
    """(record, part) of a record's file: the order in time. Part 10 is after part 2."""
    name = os.path.basename(path)
    m = NAME.match(name[:-3] if name.endswith(".gz") else name)
    return (m.group(1), int(m.group(2) or 1)) if m else (name, 0)


def log(out, text):
    try:
        with open(os.path.join(out, "auto.log"), "a", encoding="utf-8") as f:
            f.write("wade_raw: %s\n" % text)
    except OSError:
        pass


def client_folder(profile):
    """The folder the client writes to: 026 W.dir(). LEVI_WADE_RAW wins (tests)."""
    if os.environ.get("LEVI_WADE_RAW"):
        return os.environ["LEVI_WADE_RAW"]
    base = os.environ.get("LOCALAPPDATA")
    if not base:
        return os.path.join(profile, "wades", "raw")
    return os.path.join(base, "LEVI", "wades-raw", os.path.basename(os.path.normpath(profile)))


def folder(out):
    return os.path.join(out, "raw")


def shared_folder():
    """Where `shared_store.py get wades` puts the other computer's records: <folder>/<computer>/<profile, or "stored">/<name>.log.
    LEVI_WADE_SHARED wins (tests)."""
    if os.environ.get("LEVI_WADE_SHARED"):
        return os.environ["LEVI_WADE_SHARED"]
    base = os.environ.get("LOCALAPPDATA")
    return os.path.join(base, "LEVI", "wades-shared") if base else None


def every_record(profile=None, stores=(), shared=True, extra=(), closed_only=False, now=None):
    """{name: path} of every raw record this computer can read, in the order of time; the name has no .gz. One entry a name, so that no record
    counts twice: the client's own file (it can still grow), else the stored one, else the other computer's. `stores`: folders with a raw/ (.wades).
    `extra`: more folders of records, the weakest. `closed_only`: without a file that the client still writes."""
    found = {}

    def take_in(pattern, good=lambda p: True):
        for p in glob.glob(os.path.join(pattern, "*.log")) + glob.glob(os.path.join(pattern, "*.log.gz")):
            name = os.path.basename(p)
            if good(p):
                found[name[:-3] if name.endswith(".gz") else name] = p
    for f in extra:
        take_in(glob.escape(f))
    if shared and shared_folder():
        take_in(os.path.join(glob.escape(shared_folder()), "*", "*"))
    for s in stores:
        take_in(glob.escape(folder(s)))
    if profile:
        take_in(glob.escape(client_folder(profile)), (lambda p: closed(p, now or time.time())) if closed_only else (lambda p: True))
    return {n: found[n] for n in sorted(found, key=key)}


def in_git(path):
    """Is this folder inside a git work tree? (.wades is beside the worktrees; a link is followed)"""
    at = os.path.realpath(path)
    while True:
        if os.path.exists(os.path.join(at, ".git")):
            return True
        up = os.path.dirname(at)
        if up == at:
            return False
        at = up


def last_row(path):
    with open(path, "rb") as f:
        f.seek(0, 2)
        f.seek(max(0, f.tell() - 4096))
        tail = f.read().decode("utf-8", "replace").rstrip("\n")
    return tail.rsplit("\n", 1)[-1]


def closed(path, now):
    try:
        return last_row(path).startswith("# stopped: ") or now - os.path.getmtime(path) > ABANDONED
    except OSError:
        return False


def pack(data, dst):
    """Write `data` compressed to a new file, read that file back, and put it in the place of dst only when it holds the same bytes. Whatever
    goes wrong, dst is as it was and no half file stays."""
    tmp = "%s.%d.new" % (dst, os.getpid())
    good = False
    try:
        with open(tmp, "wb") as f:
            f.write(gzip.compress(data, 9, mtime=0))
            f.flush()
            os.fsync(f.fileno())
        if unpacked(tmp) == data:
            os.replace(tmp, dst)
            good = True
        return good
    finally:
        if not good and os.path.exists(tmp):
            try:
                os.remove(tmp)
            except OSError:
                pass                                     # prune() takes it later


def unpacked(path):
    try:
        with gzip.open(path, "rb") as f:
            return f.read()
    except (OSError, EOFError, ValueError, zlib.error):    # damaged data raises zlib.error
        return None


def is_record(path):
    """The head is the first row; after a refused write of the client there can be half a row before it."""
    with open(path, encoding="utf-8", errors="replace") as f:
        return any(f.readline().startswith(HEAD) for _ in range(5))


def take(src, dst, out):
    """One closed file into the store. True when the client's copy is gone."""
    name = os.path.basename(src)
    with open(src, "rb") as f:
        data = f.read()
    before = unpacked(dst) if os.path.exists(dst) else None
    if os.path.exists(dst) and (before is None or not data.startswith(before)):    # never write over a record that the new file does not hold
        log(out, "%s: another record with this name is stored%s; the client's file stays" % (name, "" if before is not None else " and does not read"))
        return False
    if before != data and not pack(data, dst):
        log(out, "%s: the stored copy does not read back the same; the client's file stays" % name)
        return False
    if unpacked(dst) != data:                            # what is in the store now, not what we meant to put there
        log(out, "%s: the store does not read back; the client's file stays" % name)
        return False
    try:
        os.remove(src)
    except OSError as e:                                 # the client still holds it (Windows): the next run takes what it has then
        log(out, "%s is stored, but the client's file could not be deleted yet: %s" % (name, e))
        return False
    log(out, "%s stored, %d KB" % (name, os.path.getsize(dst) // 1024))
    return True


def store(profile, out, now, dry=False):
    """Returns the names that were stored. The client's copy is deleted only after the read-back."""
    src_dir, dst_dir = client_folder(profile), folder(out)
    if in_git(dst_dir if os.path.isdir(dst_dir) else out):
        raise RuntimeError("the store %s is inside a git work tree: a raw record never goes there" % dst_dir)
    done = []
    for src in sorted(glob.glob(os.path.join(src_dir, "*.log")), key=key):
        name = os.path.basename(src)
        if not NAME.match(name) or not closed(src, now):
            continue
        try:
            if not is_record(src):
                log(out, "%s is not a wade record: left alone" % name)
                continue
            if dry:
                done.append(name)
                continue
            os.makedirs(dst_dir, exist_ok=True)
            if take(src, os.path.join(dst_dir, name + ".gz"), out):
                done.append(name)
        except OSError as e:                             # a full disk, a drive that is away: the client's file stays, the others go on
            log(out, "%s not stored: %s" % (name, e))
    return done


def prune(out, limit=None, keep=None, now=None):
    """Delete the oldest stored records, each with all its parts, until the store fits. Returns the names of the files."""
    limit, keep = LIMIT if limit is None else limit, KEEP if keep is None else keep
    for p in glob.glob(os.path.join(folder(out), "*.log.gz.*.new")):
        try:
            if (now or time.time()) - os.path.getmtime(p) > ORPHAN:
                os.remove(p)
        except OSError:
            pass
    records = {}
    for p in glob.glob(os.path.join(folder(out), "*.log.gz")):
        if NAME.match(os.path.basename(p)[:-3]):
            records.setdefault(key(p)[0], []).append((p, os.path.getsize(p)))
    try:
        with open(os.path.join(folder(out), "keep.txt"), encoding="utf-8") as f:
            named = {key(line.strip())[0] for line in f if line.strip()}
    except OSError:
        named = set()
    total, gone = sum(size for parts in records.values() for _, size in parts), []
    for stem in sorted(records)[:max(0, len(records) - keep)]:
        if total <= limit:
            break
        if stem in named:
            continue
        for p, size in sorted(records[stem], key=lambda x: key(x[0])):
            try:
                os.remove(p)
            except OSError as e:
                log(out, "%s could not be deleted: %s" % (os.path.basename(p), e))
                continue
            total -= size
            gone.append(os.path.basename(p))
            log(out, "%s deleted: the store is over its limit of %d MB" % (os.path.basename(p), limit // 1024 ** 2))
    return gone


def after_import(profile, out, now):
    """From wade_report.py, each run of the timer. Never stops the run; returns the names stored."""
    done = []
    for step in ((lambda: done.extend(store(profile, out, now))) if profile else None, lambda: prune(out, now=now)):
        try:                                             # each alone: a full disk is the time when prune() must run
            if step:
                step()
        except Exception as e:
            log(out, "the raw store step broke: %s" % e)
    return done


def lines_of(path):
    opener = gzip.open if path.endswith(".gz") else open
    with opener(path, "rt", encoding="utf-8", errors="replace") as f:
        for n, raw in enumerate(f, 1):
            yield n, raw.rstrip("\r\n")


def clock(day0, days, h, m, sec):
    """The epoch of a clock time `days` days after the day `day0` (a struct_time). By the calendar, so a day of 23 or 25 hours is right."""
    return time.mktime((day0.tm_year, day0.tm_mon, day0.tm_mday + days, h, m, int(sec), 0, 0, -1)) + sec % 1


def rows(path):
    """(epoch, line number, kind, text) of a wade record or a fight log. The header is a row of kind "head"."""
    day0, prev, day = None, None, 0
    for n, line in lines_of(path):
        m = HEADER.match(line)
        if m:
            start = time.mktime(time.strptime(m.group(3), "%Y-%m-%d %H:%M:%S"))
            day0 = time.strptime(m.group(3)[:10], "%Y-%m-%d")
            prev, day = None, 0
            yield float(m.group(4) or start), n, "head", line
            continue
        m = ROW.match(line)
        if not m or day0 is None:
            continue
        sec = int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3)) + int(m.group(4)) / 1000
        if prev is not None and sec < prev - 43200:      # midnight; a clock that is set back by an hour is not a day
            day += 1
        prev = sec
        yield clock(day0, day, int(m.group(1)), int(m.group(2)), int(m.group(3)) + int(m.group(4)) / 1000), n, m.group(5), m.group(6)


def spread(v):
    v = sorted(v)
    return "n %d, median %d ms, p95 %d ms, worst %d ms" % (len(v), v[len(v) // 2], v[int(0.95 * (len(v) - 1))], v[-1]) if v else "none"


def lag_text(path):
    """The `L` and `S` rows of one record (misc_scripts/011_Lag.lua)."""
    own, burst, mudlet, any_, stalls, thrown = [], [], [], [], [], {}
    for _, _, kind, text in rows(path):
        m = re.match(r"own (\d+) busy (\d+) burst (\d+)(?: mud (\d+))?", text) if kind == "L" else None
        if m:
            (burst if int(m.group(3)) else own).append(int(m.group(1)))
            if m.group(4):
                mudlet.append(int(m.group(4)))
        elif kind == "L" and text.startswith("not "):
            why = text.split()[1]
            thrown[why] = thrown.get(why, 0) + 1
        elif kind == "L" and text.startswith("any "):
            any_.append(int(text.split()[1]))
        elif kind == "S":
            stalls.append(int(text.split()[0]))
    return "\n".join(["the game's own answer, alone:      " + spread(own), "the game's own answer, in a burst: " + spread(burst),
                      "answers thrown away:               " + (", ".join("%s %d" % x for x in sorted(thrown.items())) or "none"), "stalls of our client:              " + spread(stalls),
                      "the first line after a send:       " + spread(any_) + "  (mostly not an answer)", "Mudlet's getNetworkLatency():      " + spread(mudlet)])


def sips_text(path, under=80, before=15):
    """Did the server use the health sip? In the wades of 2026-12-21/22 its line stood at 30% and nobody saw it for a day and a half. An
    estimate: a health that the game hides reads as full (recklessness) or as the last one shown (blackout), and a sip that anorexia or a boon forbids counts as free."""
    lines, sips, server, free, prev, ready, hp, top, deaths, recent = [], 0, 0, 0.0, None, True, None, None, [], []
    first = last = None
    for t, _, kind, text in rows(path):
        if kind == "head":
            continue
        first, last = first or t, t
        if prev is not None and ready and hp and top and 0 < 100 * hp / top < under:
            step = min(1.0, max(0.0, t - prev))          # a pause in the record is not a second of waiting
            free += step
            recent.append((t, step))
        prev = t
        if kind == "V":
            m, n = re.search(r"(?:^| )hp=(\d+)", text), re.search(r"maxhp=(\d+)", text)
            hp, top = int(m.group(1)) if m else hp, int(n.group(1)) if n else top
        elif kind == "|":
            m = re.match(r"Sip health at:\s+(\d+)%", text)
            if m:
                lines.append("%s %s%%" % (time.strftime("%H:%M:%S", time.localtime(t)), m.group(1)))
            elif text.startswith("The elixir heals and soothes you"):
                sips, ready = sips + 1, False
            elif text.startswith("Your mind feels stronger and more alert") or re.match(r"You take some elixir from .+ and rub it into your ", text):
                ready = False                            # a mana sip and an applied elixir take the same balance (balances/002)
            elif text.startswith("You may drink another health or mana elixir"):
                ready = True
            elif text.startswith("[Curing]: SIP HEALTH"):
                server += 1
            elif text.startswith("You have been slain by"):
                deaths.append("%s %.1f s" % (time.strftime("%H:%M:%S", time.localtime(t)), sum(s for at, s in recent if t - at <= before)))
    return "\n".join(["the server's sip line:             " + (", ".join(lines) or "not in this record"),
                      "health sips:                       %d in %d min, %d of them by the server" % (sips, ((last or 0) - (first or 0)) // 60, server),
                      "under %d%% with the sip free:       %.0f s" % (under, free),
                      "of that in the %d s before a death: %s" % (before, ", ".join(deaths) or "no death")])


def main(argv=None):
    import wade_db
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("command", choices=["store", "list", "show", "lag", "sips"])
    ap.add_argument("name", nargs="?")
    ap.add_argument("--profile")
    ap.add_argument("--out", default=wade_db.OUT)
    ap.add_argument("--from", dest="lo", default="")
    ap.add_argument("--to", dest="hi", default="99")
    ap.add_argument("--kinds", default="")
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args(argv)
    if a.command == "store":
        profile = a.profile or wade_db.find_profile()
        if not profile:
            print("no Mudlet profile")
            return 2
        if a.dry:
            print("would store: " + (", ".join(store(profile, a.out, time.time(), True)) or "nothing"))
            return 0
        import wade_report                               # its lock, and here only: it imports this file
        if not wade_report.is_live(a.out):               # it would take the client's only copy into a folder that is thrown away
            print("nothing stored: --out is not the default folder. `--dry` shows what would be stored")
            return 2
        os.makedirs(a.out, exist_ok=True)
        with wade_report.Lock(a.out):
            print("stored: " + (", ".join(after_import(profile, a.out, time.time())) or "nothing") + " (auto.log says why a file stays)")
        return 0
    if a.command == "list":
        total = 0
        for p in sorted(glob.glob(os.path.join(folder(a.out), "*.log.gz")), key=key):
            total += os.path.getsize(p)
            print("%8d KB  %s" % (os.path.getsize(p) // 1024, os.path.basename(p)))
        print("%d MB of %d MB" % (total // 1024 ** 2, LIMIT // 1024 ** 2))
        return 0
    if not a.name:
        ap.error("%s needs a name" % a.command)
    path = next((p for p in (a.name, os.path.join(folder(a.out), a.name), os.path.join(folder(a.out), a.name + ".gz")) if os.path.isfile(p)), None)
    if not path:
        print("no such record: " + a.name)
        return 2
    if a.command == "lag":
        print(lag_text(path))
        return 0
    if a.command == "sips":
        print(sips_text(path))
        return 0
    for t, n, kind, text in rows(path):
        at = time.strftime("%H:%M:%S", time.localtime(t))
        if a.lo <= at <= a.hi and (not a.kinds or kind in a.kinds):
            print("%d %s.%03d %s %s" % (n, at, int(t * 1000 + 0.5) % 1000, kind, text))
    return 0


if __name__ == "__main__":
    sys.exit(main())
