#!/usr/bin/env python3
"""Every process of this repository that runs by itself, and whether it did what it should (docs/processes.md).

The maintainer, 2026-12-07: "there are processes and workflows that run, some at specific times or conditions and it should
make a note of all of them and ensure they are working as intended and keep track of that."

One row for each process of the register. Each row reads its evidence (the Windows task scheduler, the files that the
process writes) and prints one status:
  OK          the evidence shows that it ran when it should, and did its work
  LATE        it did not run or did not finish its work in its time, or it waits for a person
  FAIL        it ran and failed, or what it wrote is wrong
  UNVERIFIED  no evidence can say (a process that leaves no trace, or a source we cannot read here)

It only reads (an issue with --issue, and the log file with --log, are the only things it writes). It changes no schedule, no file of a process, and nothing in the game.

    python -B tools/check_processes.py            the table
    python -B tools/check_processes.py --json     the same as JSON
    python -B tools/check_processes.py --write    also put each status and today's date into docs/processes.md
    python -B tools/check_processes.py --issue    also open a GitHub issue for each FAIL row that has no open issue yet
    python -B tools/check_processes.py --log F    also add the table, with the time, to the file F

The Windows task "LEVI daily health check" runs `--issue --log` each day at 07:50 (docs/processes.md, row `task-check`).

Exit code: 1 when a row is FAIL, else 0 (LATE and UNVERIFIED are for a person to read, not a broken check).
Paths: LEVI_PROFILE (the Mudlet profile folder), LEVI_WADES (the .wades folder), LEVI_REFRESH_LOG (the review refresh log),
LEVI_TASKS (the task ledger's data folder).
"""
import calendar
import glob
import json
import os
import re
import subprocess
import sys
import time

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS)
import decision_import                                    # standard library only, like this file
import fightlog_import
import wade_raw

ROOT = os.path.dirname(TOOLS)
REGISTER = os.path.join(ROOT, "docs", "processes.md")
HOME = os.path.expanduser("~")
PROFILE = os.environ.get("LEVI_PROFILE", os.path.join(HOME, ".config", "mudlet", "profiles", "Leviticus Dom Profile"))
WADES = os.environ.get("LEVI_WADES", os.path.join(os.path.dirname(ROOT), ".wades"))
BOARD = os.environ.get("LEVI_BOARD", os.path.join(os.path.dirname(ROOT), ".board"))
REFRESH_LOG = os.environ.get("LEVI_REFRESH_LOG", "E:/LEVI-Review-Refresh/refresh.log")
HOUR, DAY = 3600, 86400
CHECK_TASK = "LEVI daily health check"
ISSUE_TITLE = "Process check FAIL: %s"
OK, LATE, FAIL, UNVERIFIED = "OK", "LATE", "FAIL", "UNVERIFIED"


# The Windows task runs this under pythonw.exe, which has no console: without this flag each gh and powershell opens its own
# window (the maintainer, 2026-12-15: "Can we stop all of the terminals from opening up 50 times").
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def run(argv, timeout=60):
    """(exit code, stdout) of a command, or (None, why) when it cannot run. A failed command also gives its stderr (gh writes
    "not logged in" there), and the text is read as UTF-8 (an issue title can hold any character)."""
    try:
        p = subprocess.run(argv, capture_output=True, encoding="utf-8", errors="replace", timeout=timeout,
                           stdin=subprocess.DEVNULL, cwd=ROOT, creationflags=NO_WINDOW)
        return p.returncode, p.stdout if p.returncode == 0 else (p.stdout or "") + (p.stderr or "")
    except (OSError, subprocess.TimeoutExpired) as e:
        return None, str(e)


def mtime(path):
    try:
        return os.path.getmtime(path)
    except OSError:
        return None


def newest(folder, pattern=r".*"):
    """(path, mtime) of the newest file in `folder` whose name matches, or (None, None)."""
    try:
        names = [n for n in os.listdir(folder) if re.match(pattern, n)]
    except OSError:
        return None, None
    best = max(names, key=lambda n: mtime(os.path.join(folder, n)) or 0, default=None)
    return (os.path.join(folder, best), mtime(os.path.join(folder, best))) if best else (None, None)


def age(t, now):
    if t is None:
        return "never"
    s = now - t
    return "%d min ago" % (s // 60) if s < 2 * HOUR else "%.1f h ago" % (s / HOUR) if s < 2 * DAY else "%.1f days ago" % (s / DAY)


# ----------------------------------------------------------------------------- the decisions (pure: the tests call these)
def judge_task(info, every, now):
    """A Windows task: {last: epoch or None, result: int, state}. `every`: seconds between two runs."""
    if info is None:
        return UNVERIFIED, "the task scheduler could not be read"
    if not info.get("found"):
        return FAIL, "the task is not installed"
    if info.get("state") == "Disabled":
        return LATE, "the task is disabled"
    text = "last run %s, result 0x%X" % (age(info.get("last"), now), info.get("result", 0))
    if info.get("result") == 0x41303:                            # 0x41303: it has not run yet
        return LATE, text
    if info.get("result", 0) not in (0, 0x41301):               # 0x41301: it runs now
        return FAIL, text
    if info.get("last") is None or now - info["last"] > 2 * every + 10 * 60:
        return LATE, text
    return OK, text


def judge_refresh(log_text, now):
    """tools/review_refresh.py: it runs each day and makes a review every 7 days. The log has '--- <date> <time> run' blocks."""
    if log_text is None:
        return UNVERIFIED, "no refresh log"
    blocks = re.findall(r"^--- (\d{4}-\d{2}-\d{2}) (\d{2}:\d{2}) run\n(.*?)(?=^--- |\Z)", log_text, re.M | re.S)
    if not blocks:
        return UNVERIFIED, "the log has no run"
    day, hm, body = blocks[-1]
    last = time.mktime(time.strptime(day + " " + hm, "%Y-%m-%d %H:%M"))
    real = [b for b in blocks if "not due" not in b[2]]
    if re.search(r"(?i)error|traceback|failed", body):
        return FAIL, "the run of %s says: %s" % (day, body.strip().splitlines()[-1][:120])
    m = re.search(r"the last run was (\d{4}-\d{2}-\d{2})", body)
    review = m.group(1) if m else (real[-1][0] if real else None)
    text = "last run %s; last review %s" % (day, review or "never")
    if now - last > 2 * DAY:
        return LATE, text
    if review and now - time.mktime(time.strptime(review, "%Y-%m-%d")) > 8 * DAY:
        return LATE, text
    return OK, text


def judge_wade_report(state, now):
    """The daily report of wade_report.py auto (from 07:40): state.json report_at."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    at = state.get("report_at")
    text = "report made %s" % age(at, now)
    if state.get("left_alone"):
        return LATE, text + "; the profile's analysis is by newer tools (%s) and was left alone: git pull in the main checkout" % state["left_alone"]
    return (OK if at and now - at < 26 * HOUR else LATE), text


def judge_deaths(game_deaths, explained, now):
    """Each death that the game wrote (profile wades/deaths/<id>.txt) has its explanation (.wades/deaths/<id>.md) within an hour."""
    if game_deaths is None:
        return UNVERIFIED, "the profile's death folder cannot be read"
    # out_<date>: a death outside the tower. tools/wade_death.py does not explain it (OUT_LOG there); tools/denizen_deaths.py reads it.
    game_deaths = {d: t for d, t in game_deaths.items() if not d.startswith("out_")}
    missing = [d for d, t in game_deaths.items() if d not in explained and now - t > HOUR]
    text = "%d deaths written, %d explained" % (len(game_deaths), sum(d in explained for d in game_deaths))
    return (LATE, text + "; not explained: " + ", ".join(sorted(missing))) if missing else (OK, text)


def judge_fixes(log_lines, deaths=None):
    """The fix of a death (wade_report.py auto): the last 'fix <id>: ...' line of .wades/auto.log. `deaths`: state.json deaths. A death
    that a person closed (`wade_report.py done`, fix = "done") is OK, whatever the automatic fix said before (issue 185)."""
    fix = [l for l in log_lines if re.match(r"fix \S+: ", l)]
    if not fix:
        return UNVERIFIED, "no fix line in auto.log"
    last = fix[-1].strip()
    row = (deaths or {}).get(re.match(r"fix (\S+): ", last).group(1)) or {}
    if row.get("fix") == "done":
        return OK, ("%s closed: %s" % (last.split(": ")[0], row.get("title")))[:200]
    if ": waits" in last:
        return LATE, last[:200]
    if re.search(r"(?i)error|failed", last):
        return FAIL, last[:200]
    return OK, last[:200]


def judge_review(log_lines):
    """The review by Claude (wade_report.py auto): the last 'review: ...' line of .wades/auto.log."""
    rev = [l for l in log_lines if l.startswith("review: ")]
    if not rev:
        return UNVERIFIED, "no review line in auto.log"
    last = rev[-1].strip()
    return (FAIL if re.search(r"(?i)error|failed", last) else OK), last[:200]


def judge_faults(state, now):
    """The fault detectors (tools/wade_faults.py scan, part of wade_report.py auto): state.json faults_scan_at, in a whole run (daily)."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    if state.get("faults") == "off":
        return UNVERIFIED, "the detectors are switched off (wade_report.py faults off)"
    at = state.get("faults_scan_at")
    if not at:
        return UNVERIFIED, "no scan yet (mode %s)" % state.get("faults", "report")
    text = "scan %s, mode %s" % (age(at, now), state.get("faults", "report"))
    return (OK if now - at < 26 * HOUR else LATE), text


def judge_flags(flag_files, records, now):
    """Each flag file of the game (profile wades/flags/<stem>.txt) has its record (.wades/faults/<stem>_flag.md) within an hour."""
    if flag_files is None:
        return UNVERIFIED, "no flag was ever written (no wades/flags folder in the profile)"
    missing = [f for f, t in flag_files.items() if f + "_flag" not in records and now - t > HOUR]
    text = "%d flags written, %d with a record" % (len(flag_files), sum(f + "_flag" in records for f in flag_files))
    return (LATE, text + "; no record: " + ", ".join(sorted(missing))) if missing else (OK, text)


def judge_handoff(state, records, now):
    """Each fault record is posted to the PM mailbox (state.json posted) within an hour; three refused tries is a FAIL."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    posted = state.get("posted") or {}
    # `wade_report.py faults exclude <id> <reason>`: a test flag is not handed off ({id, reason, at}; a bare id is read too)
    skip = {(r.get("id") if isinstance(r, dict) else r) for r in (state.get("faults_excluded") or [])}
    given = [k for k, r in posted.items() if not r.get("ok") and r.get("tries", 0) >= 3 and k not in skip]
    if given:
        return FAIL, "the mailbox refused 3 posts of: " + ", ".join(sorted(given)[:5])
    records = {k: t for k, t in records.items() if k not in skip}
    waiting = [k for k, t in records.items() if k not in posted and now - t > HOUR]
    text = "%d records, %d posted, %d excluded" % (len(records), sum(k in posted and posted[k].get("ok") for k in records), len(skip))
    return (LATE, text + "; not posted: " + ", ".join(sorted(waiting)[:5])) if waiting else (OK, text)


def judge_live_proof(state, now):
    """The live proof collector (tools/live_proof.py, part of wade_report.py auto): state.json live_proof.at, in a run that rebuilt the database (daily at least);
    three refused posts of a proven row is a FAIL."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    lp = state.get("live_proof") or {}
    if not lp.get("at"):
        return UNVERIFIED, "no run yet"
    rows = lp.get("rows") or {}
    done = {k: r for k, r in rows.items() if r.get("status") in ("PROVEN", "LINES-SEEN")}
    given = sorted(k for k, r in done.items() if not (r.get("posted") or {}).get("ok") and (r.get("posted") or {}).get("tries", 0) >= 3)
    if given:
        return FAIL, "the mailbox refused 3 posts of the proof of rows: " + ", ".join(given[:8]) + ". The PM: read the lines in .wades/live_proof.md, then `wade_report.py liveproof retry <row>`"
    text = "run %s; %d rows proven or lines seen, %d posted" % (age(lp["at"], now), len(done), sum(bool((r.get("posted") or {}).get("ok")) for r in done.values()))
    return (OK if now - lp["at"] < 26 * HOUR else LATE), text


def judge_news(news_state, now):
    """The news watcher (tools/news_watch.py, part of wade_report.py auto): .wades/news/state.json `ok_at` (the last run that had no error, or brought a post), within 26 h; it calls the API once an hour."""
    if news_state is None:
        return UNVERIFIED, "no .wades/news/state.json (the watcher has not run on this machine yet)"
    at = news_state.get("ok_at")
    errs = news_state.get("errors") or []
    if not at:
        return LATE, "no good run yet; errors: %s" % ("; ".join(errs[:2]) or "none stated")
    text = "last good run %s%s" % (age(at, now), ("; stated errors: " + "; ".join(errs[:2])) if errs else "")
    return (OK if now - at < 26 * HOUR else LATE), text


def judge_raw(waiting, stored, now):
    """The raw wade records (tools/wade_raw.py, part of wade_report.py auto). `waiting`: {name: time} of the CLOSED records that are still in the
    client's folder, None when that folder does not exist; `stored`: how many are in .wades/raw."""
    if waiting is None and not stored:
        return UNVERIFIED, "no wade was ever recorded line by line (`wadelog raw` in the game shows the switch)"
    late = sorted(n for n, t in (waiting or {}).items() if now - t > HOUR)
    text = "%d records stored, %d closed ones wait" % (stored, len(waiting or {}))
    return (LATE, text + "; not stored after an hour: " + ", ".join(late[:5]) + " (auto.log, lines `wade_raw:`)") if late else (OK, text)


def judge_fightlogs(logs, waiting):
    """The fight logs of the game against kb/raw/logs/ours. `waiting`: what `fightlog_import.py --dry-run` would copy."""
    if not logs:
        return UNVERIFIED, "no fight log in the profile"
    names = [os.path.basename(p) for p in waiting]
    if not names:
        return OK, "%d logs, 0 logs not filed; newest %s" % (len(logs), os.path.basename(logs[-1])[:10])
    return LATE, "%d log%s not filed: %s. Run tools/fightlog_import.py, then the generators that read the logs (kb_timing, kb_replay, kb_attack_map, kb_rules, fight_corpus, kb_sim)" % (
        len(names), "" if len(names) == 1 else "s", ", ".join(names[-5:]))


def judge_strategy(state, now):
    """The weekly strategy analyst (tools/wade_strategy.py): state.json strategy_at, within 8 days of the weekly page; a pick that was not posted says so."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    at = state.get("strategy_at")
    if not at:
        return UNVERIFIED, "no weekly strategy yet"
    last = state.get("strategy_last") or {}
    text = "week %s, choice %s%s" % (age(at, now), last.get("key") or "none", "" if last.get("posted") or not last.get("key") else " (NOT posted to the PM)")
    return (OK if now - at < 8 * DAY else LATE), text


def judge_weekly(state, now):
    """The weekly outcome check: state.json weekly_at, within 8 days."""
    if state is None:
        return UNVERIFIED, "no .wades/state.json"
    at = state.get("weekly_at")
    if not at:
        return UNVERIFIED, "no weekly page yet"
    return (OK if now - at < 8 * DAY else LATE), "weekly page %s" % age(at, now)


def judge_update(installed, latest):
    """The package in the game against the local build of the main checkout: the maintainer reimports it."""
    if not installed or not latest:
        return UNVERIFIED, "installed %s, latest %s" % (installed or "?", latest or "?")
    try:
        newer = [int(x) for x in installed.split(".")] >= [int(x) for x in latest.split(".")]
    except ValueError:
        return UNVERIFIED, "installed %s, latest %s: not a version number" % (installed, latest)
    if newer:
        return OK, "installed v%s = latest" % installed
    return LATE, "installed v%s, local build v%s: waits for a reimport" % (installed, latest)


def judge_hook(settings, copy, runs, now, script_exists):
    """The PreToolUse block of `python -` (tools/hook_python_stdin.py; debate A FINAL 2026-12-16). `settings`: the start folder's
    .claude/settings.json as a dict (None: unreadable); `copy`: tools/hook_settings.json; `runs`: the run lines of control python-stdin
    and number-labels (tools/repeats.py) as (epoch, result, "control: detail"); `script_exists`: the hook file the settings name is on disk.
    FAIL when the block is not installed, differs from its copy in git, names a missing file, or a run failed open in the last 26 h."""
    if settings is None:
        return FAIL, "the start folder's .claude/settings.json cannot be read"
    # Every hook event of the copy in git (PreToolUse: python-stdin; Stop: number-labels, 2026-12-16) must be installed as is.
    blocks = (copy or {}).get("hooks", {})
    if not blocks.get("PreToolUse"):
        return FAIL, "tools/hook_settings.json has no PreToolUse block"
    for event, want in sorted(blocks.items()):
        have = (settings.get("hooks") or {}).get(event) or []
        if any(w not in have for w in want):
            return FAIL, "the %s block of tools/hook_settings.json is not in the start folder's settings (not installed, or changed)" % event
    if not script_exists:
        return FAIL, "the hook file that the settings name is missing: every call fails open"
    recent = [r for r in runs if now - r[0] <= 26 * HOUR]
    errors = [r for r in recent if r[1] == "error"]
    if errors:
        return FAIL, "%d run lines say error in 26 h: the hook failed open (.wades/repeats/); last %s" % (
            len(errors), max(errors)[2][:120])
    if not recent:
        return LATE, "installed; no run line in 26 h: no shell call was made, or the hook does not fire"
    return OK, "installed; %d calls in 26 h, %d blocked" % (len(recent), sum(r[1] == "block" for r in recent))


def judge_ledger_task(info, every, now):
    """The Windows task "LEVI task ledger" (tools/task_ledger.py install). As judge_task, except that a task that is not installed
    yet is LATE, not FAIL: it waits for the maintainer's install, and the alarm below still says what is not running."""
    if info is not None and not info.get("found"):
        return LATE, "the task is not installed yet (tools/task_ledger.py install prints the command)"
    return judge_task(info, every, now)


def judge_ledger_alarm(audit_at, backup_at, board_at, now, data_home=True, backup_error=""):
    """The alarm of the alarm for the task ledger (tools/task_ledger.py): a second, independent age check that does not trust the
    ledger's own audit. Times are epoch seconds or None. FAIL when the audit is more than 90 minutes old (it runs every 30), the backup
    more than a day old (`backup_at` is the time of the last GOOD backup, and a failed last try is FAIL with its error at once), or the
    board page more than 2 h old; UNVERIFIED when the data folder is not on this machine or nothing was ever written."""
    if not data_home:
        return UNVERIFIED, "the ledger's data folder is not on this machine"
    if audit_at is None and backup_at is None and board_at is None:
        return UNVERIFIED, "no audit, backup or board page yet: the ledger task is not installed, or has not run once"
    late = []
    if audit_at is None:
        late.append("the audit has never run")
    elif now - audit_at > 90 * 60:
        late.append("the audit is %s old (limit 90 min)" % age(audit_at, now).replace(" ago", ""))
    if backup_error:
        late.append("the last backup FAILED: %s" % backup_error[:140])
    if backup_at is None:
        late.append("no good backup was ever made")
    elif now - backup_at > DAY:
        late.append("the backup is %s old (limit 1 day)" % age(backup_at, now).replace(" ago", ""))
    if board_at is None:
        late.append("the board page was never written")
    elif now - board_at > 2 * HOUR:
        late.append("the board page is %s old (limit 2 h)" % age(board_at, now).replace(" ago", ""))
    if late:
        return FAIL, "; ".join(late)
    return OK, "audit %s, backup %s, board %s" % (age(audit_at, now), age(backup_at, now), age(board_at, now))


def judge_ledger_hooks(settings, runs, now):
    """The two hooks of the task ledger in the start folder's .claude/settings.json. `settings`: dict, or None when unreadable;
    `runs`: (epoch, result) of hook-runs.jsonl. Not installed is LATE (it waits for the maintainer); an `error` run in 26 h is FAIL
    (the hook failed open and the chat is no longer guarded); no run line at all is UNVERIFIED."""
    if settings is None:
        return UNVERIFIED, "the start folder's .claude/settings.json cannot be read"

    def has(event):
        return any("task_ledger.py" in (h.get("command") or "") for b in (settings.get("hooks") or {}).get(event) or []
                   for h in b.get("hooks") or [])
    missing = [e for e in ("SessionStart", "Stop") if not has(e)]
    if missing:
        return LATE, "not installed in the settings: %s (tools/task_ledger.py install prints the block)" % ", ".join(missing)
    recent = [r for r in runs if now - r[0] <= 26 * HOUR]
    errors = [r for r in recent if r[1] == "error"]
    if errors:
        return FAIL, "%d hook runs say error in 26 h: a hook failed open (hook-runs.jsonl in the ledger folder)" % len(errors)
    if not runs:
        return UNVERIFIED, "installed; no run line yet: no session has started since"
    if not recent:
        return LATE, "installed; no run line in 26 h: no session was started, or the hooks do not fire"
    return OK, "installed; %d runs in 26 h, %d blocked a stop" % (len(recent), sum(r[1] == "block" for r in recent))


def judge_written(t, played, what, slack=DAY, home_seen=True):
    """A file that the game writes while it plays: written within `slack` of the last sign of play (the newest decision log).
    `home_seen`: the folder that holds it exists here. Without it the source cannot be read: UNVERIFIED (review 2026-12-07)."""
    if t is None:
        return (FAIL, "%s: no file" % what) if home_seen else (UNVERIFIED, "%s: its folder is not on this machine" % what)
    if played is None:
        return UNVERIFIED, "%s written %s; no sign of play to compare" % (what, time.strftime("%Y-%m-%d %H:%M", time.localtime(t)))
    text = "%s written %s, play seen %s" % (what, time.strftime("%Y-%m-%d %H:%M", time.localtime(t)),
                                             time.strftime("%Y-%m-%d %H:%M", time.localtime(played)))
    return (OK if played - t <= slack else LATE), text


def judge_tracker(page, chat):
    """The status page of all sessions (tools/tracker.py), against the last line that any chat of this project wrote."""
    if page is None:
        return UNVERIFIED, "no status page here: no session of this computer has run tools/tracker.py"
    return judge_written(page, chat, "the status page", slack=HOUR)


# ----------------------------------------------------------------------------- the evidence
def newest_chat():
    import task_ledger
    return max((mtime(p) or 0 for p in task_ledger.transcript_files()), default=None)


def win_task(name):
    if os.name != "nt":
        return None
    ps = ("$t = Get-ScheduledTask -TaskName '%s' -ErrorAction SilentlyContinue; if (-not $t) { '{\"found\":false}' } else { "
          "$i = $t | Get-ScheduledTaskInfo; [pscustomobject]@{found=$true; state=[string]$t.State; result=[int64]$i.LastTaskResult; "
          "last=if ($i.LastRunTime.Year -gt 2000) { ([DateTimeOffset]$i.LastRunTime).ToUnixTimeSeconds() } else { $null } } | ConvertTo-Json -Compress }") % name
    code, out = run(["powershell", "-NoProfile", "-NonInteractive", "-Command", ps])
    try:
        return json.loads(out) if code == 0 and out.strip() else None
    except ValueError:
        return None


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return None


def installed_version():
    text = read(os.path.join(PROFILE, "Book_of_Leviticus", "config.lua")) or ""
    m = re.search(r"\d+\.\d+\.\d+", text)
    return m.group(0) if m else None


def local_build_version():
    """The version of the local build in the main checkout (version.txt). Since 2026-12-16 the repository is private and
    releases are local only (no GitHub tag or release): the maintainer reimports muddler_project/build/ of this checkout."""
    m = re.search(r"\d+\.\d+\.\d+", read(os.path.join(ROOT, "version.txt")) or "")
    return m.group(0) if m else None


def death_files(folder, ext):
    try:
        return {os.path.splitext(n)[0]: mtime(os.path.join(folder, n)) for n in os.listdir(folder) if n.endswith(ext)}
    except OSError:
        return None


def hooks_path():
    code, out = run(["git", "-C", ROOT, "config", "core.hooksPath"])
    return out.strip() if code == 0 else None


def judge_repeats_read(reads, now):
    """The weekly read of the repeat-fault measure (tools/repeats.py `read` lines): [(epoch, calibration 'k/5')]. Within 8 days, calibrated 4/5."""
    if not reads:
        return UNVERIFIED, "no weekly read yet (tools/repeats.py read)"
    t, cal = max(reads)
    text = "last read %s, calibration %s" % (age(t, now), cal)
    if now - t > 8 * DAY:
        return LATE, text
    return (OK, text) if int(str(cal).split("/")[0] or 0) >= 4 else (FAIL, text + ": below 4/5, its C and T do not count")


def judge_sim_audit(audits, now):
    """The weekly simulator audit (.claude/projects/simulator/README.md, "The recurring audit"): [(epoch, result)] of the
    `tools/repeats.py run --control sim-audit` lines. Within 8 days, and passed."""
    if not audits:
        return UNVERIFIED, "no sim audit yet (tools/repeats.py run --control sim-audit); the first is due 2026-12-23"
    t, result = max(audits)
    text = "last audit %s, %s" % (age(t, now), result)
    if now - t > 8 * DAY:
        return LATE, text
    return (OK, text) if result == "pass" else (FAIL, text + ": re-check the parameters it names")


def sim_audit_evidence():
    """The `run` lines of control sim-audit in the repeat-fault record, for judge_sim_audit."""
    out = []
    for f in glob.glob(os.path.join(os.environ.get("LEVI_REPEATS") or os.path.join(WADES, "repeats"), "*.jsonl")):
        for line in (read(f) or "").splitlines():
            try:
                d = json.loads(line)
                if d.get("kind") == "run" and d.get("control") == "sim-audit":
                    out.append((time.mktime(time.strptime(d["time"][:19], "%Y-%m-%dT%H:%M:%S")), d.get("result")))
            except (ValueError, KeyError, TypeError):
                continue
    return out


def hook_evidence():
    """(settings, copy, runs, script_exists) for judge_hook, and the read lines for judge_repeats_read."""
    path = os.environ.get("LEVI_START_SETTINGS", os.path.join(os.path.dirname(ROOT), ".claude", "settings.json"))
    try:
        settings = json.loads(read(path) or "null")
    except ValueError:
        settings = None
    try:
        # The copy in git names no person: `C:/Users/<user>` there is this computer's home folder.
        home = os.path.expanduser("~").replace("\\", "/")
        copy = json.loads((read(os.path.join(TOOLS, "hook_settings.json")) or "{}").replace("C:/Users/<user>", home))
    except ValueError:
        copy = {}
    m = re.search(r"p='([^']+)'", json.dumps(copy))
    runs, reads = [], []
    for f in glob.glob(os.path.join(os.environ.get("LEVI_REPEATS") or os.path.join(WADES, "repeats"), "*.jsonl")):
        for line in (read(f) or "").splitlines():
            try:
                d = json.loads(line)
                t = time.mktime(time.strptime(d["time"][:19], "%Y-%m-%dT%H:%M:%S"))
                if d.get("kind") == "run" and d.get("control") in ("python-stdin", "number-labels", "delete-guard"):
                    runs.append((t, d.get("result"), "%s: %s" % (d.get("control"), d.get("detail"))))
                elif d.get("kind") == "read":
                    reads.append((t, d.get("calibration", "0/5")))
            except (ValueError, KeyError, TypeError):
                continue
    return settings, copy, runs, bool(m and os.path.exists(m.group(1))), reads


def ledger_home():
    return os.environ.get("LEVI_TASKS") or "D:/LEVI-Data/tasks"


def ledger_backup():
    """(time of the last good backup, error of the last try) from backup-last.json; an old file without last_good counts `at` when ok."""
    try:
        with open(os.path.join(ledger_home(), "backup-last.json"), encoding="utf-8") as f:
            info = json.load(f)
    except (OSError, ValueError):
        return None, ""
    text = info.get("last_good") or (info.get("at") if info.get("ok", True) else None)
    try:
        return calendar.timegm(time.strptime(text[:19], "%Y-%m-%dT%H:%M:%S")), "" if info.get("ok", True) else str(info.get("error") or "failed")
    except (ValueError, TypeError):
        return None, "" if info.get("ok", True) else str(info.get("error") or "failed")


def ledger_time(name, key="at"):
    """The `at` time (epoch) of a small JSON file of the ledger's data folder, or None."""
    try:
        with open(os.path.join(ledger_home(), name), encoding="utf-8") as f:
            text = json.load(f).get(key)
        return calendar.timegm(time.strptime(text[:19], "%Y-%m-%dT%H:%M:%S"))
    except (OSError, ValueError, TypeError, AttributeError):
        return None


def ledger_evidence():
    """(audit time, last good backup time, board time, runs, settings, error of the last backup try) for the ledger rows."""
    runs = []
    for line in (read(os.path.join(ledger_home(), "hook-runs.jsonl")) or "").splitlines()[-2000:]:
        try:
            d = json.loads(line)
            runs.append((calendar.timegm(time.strptime(d["at"][:19], "%Y-%m-%dT%H:%M:%S")), d.get("result")))
        except (ValueError, KeyError, TypeError):
            continue
    path = os.environ.get("LEVI_START_SETTINGS", os.path.join(os.path.dirname(ROOT), ".claude", "settings.json"))
    try:
        settings = json.loads(read(path) or "null")
    except ValueError:
        settings = None
    backup_at, backup_error = ledger_backup()
    return (ledger_time("audit-last.json"), backup_at, mtime(os.path.join(ledger_home(), "board.html")), runs, settings, backup_error)


def rows(now=None):
    now = now or time.time()
    out = []

    def add(rid, status_text):
        out.append({"id": rid, "status": status_text[0], "evidence": status_text[1]})

    add("task-wade", judge_task(win_task("LEVI wade analysis"), 15 * 60, now))
    log = (read(os.path.join(WADES, "auto.log")) or "").splitlines()
    state_text = read(os.path.join(WADES, "state.json"))
    try:
        state = json.loads(state_text) if state_text else None
    except ValueError:  # the task writes the file every 15 min: a torn read is possible (review 2026-12-07)
        state = None
    add("wade-report", judge_wade_report(state, now))
    game = death_files(os.path.join(PROFILE, "wades", "deaths"), ".txt")
    add("wade-deaths", judge_deaths(game, set(death_files(os.path.join(WADES, "deaths"), ".md") or {}), now))
    add("wade-fixes", judge_fixes(log, (state or {}).get("deaths")))
    add("wade-review", judge_review(log))
    add("wade-faults", judge_faults(state, now))
    flag_files = death_files(os.path.join(PROFILE, "wades", "flags"), ".txt")
    records = {k: t for k, t in (death_files(os.path.join(WADES, "faults"), ".md") or {}).items()}
    add("wade-flags", judge_flags(flag_files, set(records), now))
    add("fault-handoff", judge_handoff(state, records, now))
    add("wade-weekly", judge_weekly(state, now))
    add("live-proof", judge_live_proof(state, now))
    raw = wade_raw.client_folder(PROFILE)
    waiting = {os.path.basename(p): mtime(p) or now for p in glob.glob(os.path.join(raw, "*.log")) if wade_raw.closed(p, now)} if os.path.isdir(raw) else None
    add("wade-raw", judge_raw(waiting, len(glob.glob(os.path.join(wade_raw.folder(WADES), "*.log.gz"))), now))
    add("wade-strategy", judge_strategy(state, now))
    news_text = read(os.path.join(WADES, "news", "state.json"))
    try:
        news_state = json.loads(news_text) if news_text else None
    except ValueError:
        news_state = None
    add("news-watch", judge_news(news_state, now))
    add("task-refresh", judge_task(win_task("LEVI review refresh"), DAY, now))
    add("refresh-run", judge_refresh(read(REFRESH_LOG), now))
    add("task-check", judge_task(win_task(CHECK_TASK), DAY, now))
    hp = hooks_path()
    audit_at, backup_at, board_at, ledger_runs, ledger_settings, backup_error = ledger_evidence()
    add("task-ledger", judge_ledger_task(win_task("LEVI task ledger"), 30 * 60, now))
    add("ledger-alarm", judge_ledger_alarm(audit_at, backup_at, board_at, now, data_home=os.path.isdir(ledger_home()), backup_error=backup_error))
    add("ledger-hooks", judge_ledger_hooks(ledger_settings, ledger_runs, now))
    add("git-prepush", (OK, "core.hooksPath = .githooks") if hp == ".githooks" else (FAIL, "core.hooksPath is %r" % hp))
    settings, copy, runs, exists, reads = hook_evidence()
    add("hook-python-stdin", judge_hook(settings, copy, runs, now, exists))
    add("repeats-read", judge_repeats_read(reads, now))
    add("sim-audit", judge_sim_audit(sim_audit_evidence(), now))
    add("tracker", judge_tracker(mtime(os.path.join(BOARD, "STATUS.md")), newest_chat()))
    add("game-update", judge_update(installed_version(), local_build_version()))
    played = max((mtime(p) or 0 for p in decision_import.logs_in(os.path.join(PROFILE, "decisions"))), default=None)
    # The decision log against the other file that play writes: the saved settings (the profile saves at each change and at quit).
    add("game-decisions", judge_written(played, mtime(os.path.join(PROFILE, "ataxia")), "the decision log", home_seen=os.path.isdir(PROFILE)))
    add("game-save", judge_written(mtime(os.path.join(PROFILE, "ataxia")), played, "the saved settings (ataxia)", home_seen=os.path.isdir(PROFILE)))
    add("game-history", judge_written(mtime(os.path.join(PROFILE, "mnemosyne_history.lua")), played, "the Mnemosyne history", home_seen=os.path.isdir(PROFILE)))
    add("game-wadelog", judge_written(newest(os.path.join(PROFILE, "wades"), r".*\.jsonl$")[1], played, "the wade log", slack=7 * DAY, home_seen=os.path.isdir(PROFILE)))
    add("wade-import", judge_written(mtime(os.path.join(WADES, "wades.db")), newest(os.path.join(PROFILE, "wades"), r".*\.jsonl$")[1],
                                     "the wade database", slack=HOUR, home_seen=os.path.isdir(WADES)))
    fights = decision_import.without_copies(glob.glob(os.path.join(glob.escape(PROFILE), "fightlogs", "*.log")))
    try:
        add("game-fightlog", judge_fightlogs(fights, fightlog_import.not_filed(fights)))
    except OSError as e:                                    # locked, or in OneDrive only: this row says so and the others still come
        add("game-fightlog", (UNVERIFIED, "a fight log could not be read: %s" % os.path.basename(str(e.filename or e))))
    for rid in ("timer-bard", "timer-nightmare", "timer-mapper"):
        add(rid, (UNVERIFIED, "a game timer that writes nothing: only its source can be read (docs/processes.md)"))
    return out


# ----------------------------------------------------------------------------- the register
def write_register(results, today):
    text = read(REGISTER)
    if text is None:
        raise SystemExit("check_processes: no %s" % REGISTER)
    by = {r["id"]: r for r in results}
    lines = []
    for line in text.splitlines():
        m = re.match(r"^\| `([a-z0-9-]+)` \|", line)
        if m and m.group(1) in by:
            cells = line.split(" | ")
            r = by[m.group(1)]
            cells[-2] = "%s %s" % (r["status"], today)
            cells[-1] = re.sub(r"\s+", " ", r["evidence"]).replace("|", "/") + " |"
            line = " | ".join(cells)
        lines.append(line)
    with open(REGISTER, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


# ----------------------------------------------------------------------------- the issues
def open_issues(results, runner=None):
    """Open one GitHub issue for each FAIL row that has no open issue with its title. Returns one line for each FAIL row."""
    runner = runner or run
    fails = [r for r in results if r["status"] == FAIL]
    if not fails:
        return []
    code, out = runner(["gh", "issue", "list", "--state", "open", "--limit", "200", "--json", "title"])
    try:
        titles = {i["title"] for i in json.loads(out)} if code == 0 else None
    except ValueError:
        titles = None
    if titles is None:  # without the list a second issue for the same row is possible: open none, say why
        return ["issue: not opened for %s: the open issues could not be read (%s)" % (r["id"], (out or "").strip()[:200]) for r in fails]
    lines = []
    for r in fails:
        title = ISSUE_TITLE % r["id"]
        if title in titles:
            lines.append("issue: %s already has an open issue" % r["id"])
            continue
        body = ("The daily process check (`tools/check_processes.py`, Windows task \"%s\") found this row FAIL on %s.\n\n"
                "Evidence: %s\n\nThe row and how to judge it: `docs/processes.md`, row `%s`. Close this issue when the row is OK again."
                % (CHECK_TASK, time.strftime("%Y-%m-%d %H:%M"), r["evidence"], r["id"]))
        code, out = runner(["gh", "issue", "create", "--title", title, "--body", body])
        lines.append("issue: %s %s" % (r["id"], (out or "").strip() if code == 0 else "NOT opened (%s)" % (out or "").strip()[:200]))
    return lines


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    log = None
    if "--log" in argv:
        i = argv.index("--log")
        if i + 1 >= len(argv):
            raise SystemExit("check_processes: --log needs a file")
        log = argv[i + 1]
    results = rows()
    counts = {s: sum(r["status"] == s for r in results) for s in (OK, LATE, FAIL, UNVERIFIED)}
    table = ["%-11s %-15s %s" % (r["status"], r["id"], r["evidence"]) for r in results]
    table += ["", ", ".join("%d %s" % (n, s) for s, n in counts.items())]
    if "--issue" in argv:
        table += open_issues(results)
    if "--json" in argv:
        print(json.dumps(results, indent=1))
    else:
        print("\n".join(table))
    if log:
        try:
            os.makedirs(os.path.dirname(os.path.abspath(log)), exist_ok=True)
            with open(log, "a", encoding="utf-8") as f:
                f.write("--- %s\n%s\n" % (time.strftime("%Y-%m-%d %H:%M"), "\n".join(table)))
        except OSError as e:
            print("check_processes: the log %s could not be written: %s" % (log, e))
    if "--write" in argv:
        write_register(results, time.strftime("%Y-%m-%d"))
    if "--issue" in argv:
        # The issues are the alarm of the daily task. Its own exit code must stay 0: row task-check judges that code, and an
        # exit 1 for another row's FAIL would keep task-check FAIL every day after (review 2026-12-07).
        return 0
    return 1 if any(r["status"] == FAIL for r in results) else 0


if __name__ == "__main__":
    sys.exit(main())
