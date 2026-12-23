#!/usr/bin/env python3
"""PreToolUse hook: report (later: block) a recursive delete of a folder that holds shared or irreplaceable work.

The causes (docs/reviews of 2026-12-18, row 6 of "The changes, in priority order" of the TAOM lessons review): on 2026-12-17 a subagent's
clean-up emptied the PM session's whole shared scratchpad by a wildcard (its release helpers and a page); on 2026-12-04 a forced
`git worktree remove` deleted simulation data. The rule lived only in agent instructions (docs/ai-includes/agent-brief.md, "Clean up before
you report"). This hook is its control, in the style of tools/hook_python_stdin.py, whose command splitter it imports (tokenize, commands,
strip_prefixes, base, shell lists): quoted text, commit messages, heredoc bodies and comments are never commands.

MODE = "report" (since the first version). In report mode the hook never blocks: a finding writes one run line with result `report` and the
reason, prints nothing, and exits 0. An allowed delete and a call with no delete write `pass`; a hook error writes `error` and exits 0 (it FAILS
OPEN, like the other hook: a broken guard must not stop every shell call). The run lines go to the same record as hook_python_stdin's
(`.wades/repeats/<session>.jsonl`, control `delete-guard`, tools/repeats.py), outside git.

SWITCHING TO "block" (one constant, MODE below). After at least 7 days of run lines in which (1) the PM has read every `report` line and its
command in the record and none was a FALSE report (a delete that was right and is on neither list), and (2) the allow list has been extended for
each such case, set MODE = "block" in the main checkout, add a test of the block exit, and tell the PM to count `delete-guard` in tools/check_processes.py
(judge_hook counts only python-stdin and number-labels). One false report resets the week. In block mode exit 2 stops the call and the reason
reaches the model (stderr); `--judge` is unchanged.

WHAT IT FINDS  In each simple command (after the prefixes `VAR=x`, env, timeout, nohup, exec, time, command, sudo, `&`), also inside `bash -c`,
`cmd /c`, `pwsh -Command` and `$(...)`: `rm` with -r/-R/-rf/-fr/--recursive; `Remove-Item`, `ri`, `rm`, `rd`, `rmdir`, `del`, `erase` with
-Recurse (any abbreviation, PowerShell) or /s (cmd); `git worktree remove --force` (-f, -ff); `git clean` with -f and -d; and `shutil.rmtree(...)`,
`rmtree(...)`, `os.removedirs(...)` inside `python -c`. A `cd <dir>` earlier in the same call sets the folder that relative targets are joined to.

HOW IT JUDGES THE TARGET (first match wins)
  REPORT  an empty path; an unresolved variable (`$X`, `%X%`, `$(...)`, a Python name) in the path (`rm -rf "$X/"`); a drive root; a user home;
          `.`, `..` or a bare wildcard with no known folder; any path under D:/LEVI-Data, AppData/Local/LEVI, `.wades`, `.chat`, the Mudlet profile (a `mudlet*` folder),
          the Claude memory folder (`.claude/projects`) or `kb/raw`; a scratchpad itself or a wildcard at the root of a scratchpad
          (`E:/Temp/claude/**/scratchpad/*`); `git worktree remove --force` always; `git clean -fd` with no path.
  ALLOW   a path inside a folder made for the purpose: a `.tmp` folder, `__pycache__`, `muddler_project/build`, a named subfolder of a scratchpad.
  OTHER   a path on neither list is ALLOWED and the run line says so (`not on either list`): the hook cannot know who made a folder.
Not covered (UNVERIFIED as a gap, not tested): `find -delete`, `xargs rm`, a delete inside a script file, `git rm`, a worktree folder removed by plain `rm -rf lv-x`.

    python -B tools/hook_delete_guard.py --judge "rm -rf E:/Temp/claude/s/1/scratchpad/*"   # the verdict; exit 2 = it would be blocked
Tests: tools/test_hook_delete_guard.py.
"""
import json
import os
import posixpath
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hook_python_stdin as h          # noqa: E402  (its splitter; not copied)

MODE = "report"                        # "report": never blocks. "block": exit 2 on a report. The rule for switching is in the docstring.
CONTROL = "delete-guard"
RM_NAMES = {"rm", "ri", "rd", "rmdir", "del", "erase", "remove-item"}
PS_NAMES = {"ri", "remove-item"}       # their targets may be a comma list
CD_NAMES = {"cd", "pushd", "set-location", "sl", "chdir"}
PS_VALUE_FLAGS = {"include", "exclude", "filter", "stream", "credential", "path", "literalpath", "pspath"}
PS_PATH_FLAGS = {"path", "literalpath", "pspath"}
UNRESOLVED = re.compile(r"\$|%[A-Za-z_]\w*%|``")
HOME_VARS = re.compile(r"^(\$\{?(home|userprofile)\}?|\$env:(home|userprofile)|%userprofile%|%homepath%|~)(/\*?)?$", re.I)
PROTECTED = (
    (re.compile(r"^[a-z]:/levi-data(/|$)|^[a-z]:/.*/levi-data(/|$)"), "under D:/LEVI-Data"),
    (re.compile(r"(^|/)appdata/local/levi(/|$)"), "the local LEVI store (raw wades, share secrets, ledger backup)"),
    (re.compile(r"(^|/)\.wades(/|$)"), "under .wades"),
    (re.compile(r"(^|/)\.chat(/|$)"), "under .chat"),
    (re.compile(r"(^|/)\.?mudlet[^/]*(/|$)"), "the Mudlet profile or install"),
    (re.compile(r"(^|/)\.claude/projects(/|$)"), "the Claude memory folder"),
    (re.compile(r"(^|/)kb/raw(/|$)"), "kb/raw (evidence)"),
)


def norm(p):
    """A path in one form for comparing: forward slashes, /c/x as c:/x, lower case, `..` and `.` folded, no trailing slash."""
    p = p.strip().replace("\\", "/")
    p = re.sub(r"/{2,}", "/", p)
    p = re.sub(r"^/(?:mnt/)?([A-Za-z])(?=/|$)", lambda m: m.group(1) + ":", p)
    p = p.lower()
    m = re.match(r"^([a-z]:)(.*)$", p)
    drive, rest = (m.group(1), m.group(2)) if m else ("", p)
    if m and not rest:
        return drive + "/"                                    # a bare `c:` is the drive
    if rest.startswith("~"):
        return rest.rstrip("/") or "~"
    out = posixpath.normpath(rest) if rest else ""
    return drive + out


def segments(n):
    return [s for s in re.sub(r"^[a-z]:", "", n).split("/") if s]


def has_wild(s):
    return any(c in s for c in "*?[")


def judge_path(raw, cwd=None):
    """(verdict, reason): verdict is "report" or "allow"."""
    if raw is None or not raw.strip():
        return "report", "an empty path"
    if HOME_VARS.match(raw.strip()):
        return "report", "a user home (%s)" % raw
    if UNRESOLVED.search(raw):
        return "report", "an unresolved variable in the path (%s)" % raw
    joined = raw
    if cwd and not re.match(r"^([A-Za-z]:|[/\\~])", raw.strip()):
        joined = cwd.rstrip("/\\") + "/" + raw
    n = norm(joined)
    segs = segments(n)
    if re.match(r"^([a-z]:)?/\*?$", n) or re.match(r"^[a-z]:$", n):
        return "report", "a drive root (%s)" % raw
    if re.match(r"^(~|[a-z]:/users/[^/]+|/home/[^/]+)(/\*)?$", n):
        return "report", "a user home (%s)" % raw
    if n in (".", "..", "*", "../*") or re.match(r"^(\.\./)+(\.\.|\*)?$", n):
        return "report", "the current or parent folder, or a bare wildcard, with no known folder (%s)" % raw
    for rx, what in PROTECTED:
        if rx.search(n):
            return "report", "%s (%s)" % (what, raw)
    for i, s in enumerate(segs):
        if s == "scratchpad":
            rest = segs[i + 1:]
            if not rest:
                return "report", "a scratchpad itself (%s)" % raw
            if has_wild(rest[0]):
                return "report", "a wildcard at the root of a scratchpad (%s)" % raw
            return "allow", "a subfolder of a scratchpad (%s)" % raw
    if ".tmp" in segs:
        return "allow", "a .tmp folder (%s)" % raw
    if "__pycache__" in segs:
        return "allow", "__pycache__ (%s)" % raw
    if re.search(r"(^|/)muddler_project/build(/|$)", n):
        return "allow", "muddler_project/build output (%s)" % raw
    return "allow", "not on either list (%s)" % raw


def recursive_rm(prog, args):
    """True when the delete command is recursive: --recursive, a PowerShell -Recurse (any abbreviation, -r too), a bash cluster (-rf, -fr,
    -Rf), or cmd's /s."""
    for a in args:
        if a == "--recursive":
            return True
        if prog in ("rd", "rmdir", "del", "erase") and a.lower() == "/s":
            return True
        if a.startswith("-") and not a.startswith("--"):
            f = a[1:].split(":")[0]
            if f and f.isalpha() and "recurse".startswith(f.lower()):
                return True
            if prog == "rm" and re.fullmatch(r"[a-zA-Z]*[rR][a-zA-Z]*", f) and f.lower() != "force" and len(f) <= 5:
                return True
    return False


def targets_of(prog, args):
    """The paths a delete command names: no flags, no flag values, `-Path x` and `-LiteralPath x` included, a comma list split for PowerShell."""
    out, i, only = [], 0, False
    while i < len(args):
        a = args[i]
        name, _, val = a[1:].partition(":") if a.startswith("-") else ("", "", "")
        if only:
            out.append(a)
        elif a == "--":
            only = True
        elif a.startswith("-") and name.lower() in PS_VALUE_FLAGS:
            if val:
                if name.lower() in PS_PATH_FLAGS:
                    out.append(val)
            elif i + 1 < len(args):
                if name.lower() in PS_PATH_FLAGS:
                    out.append(args[i + 1])
                i += 1
        elif a.startswith("-") and len(a) > 1:
            pass
        elif prog in ("rd", "rmdir", "del", "erase") and re.fullmatch(r"/[A-Za-z]", a):
            pass
        else:
            out.append(a)
        i += 1
    if prog in PS_NAMES:
        out = [p for a in out for p in a.split(",")]
    return out


def git_args(rest):
    """(subcommand, its args) of a git call, after `-C dir` and `-c k=v`."""
    i = 0
    while i < len(rest) and rest[i].startswith("-"):
        i += 2 if rest[i] in ("-C", "-c", "--git-dir", "--work-tree", "--namespace") else 1
    return (rest[i], rest[i + 1:]) if i < len(rest) else (None, [])


def python_deletes(rest):
    """The findings of a `python -c "<code>"`: [(verdict, reason)]."""
    code = None
    for k, a in enumerate(rest):
        if a == "-c" or (re.fullmatch(r"-[A-Za-z]*c", a) and not a.startswith("--")):
            code = rest[k + 1] if k + 1 < len(rest) else None
            break
    if not code:
        return []
    out = []
    for m in re.finditer(r"(?<![\w.'\"])(?:shutil\.)?rmtree\s*\(\s*(.*)|(?<![\w.'\"])os\.removedirs\s*\(\s*(.*)", code):
        arg = m.group(1) if m.group(1) is not None else m.group(2)
        lit = re.match(r"""(?P<p>[rRbBuU]?)(?P<f>[fF]?)(?P<q>['"])(?P<s>.*?)(?P=q)""", arg)
        if lit and "f" not in lit.group("p").lower() + lit.group("f").lower() and "{" not in lit.group("s"):
            out.append(judge_path(lit.group("s")))
        elif lit:
            out.append(("report", "a Python f-string path in rmtree/removedirs: unresolved (%s)" % arg[:60]))
        else:
            out.append(("report", "a Python rmtree/removedirs of a name that is not a literal path: unresolved (%s)" % arg[:60]))
    return out


def findings(command, depth=0, cwd=None):
    """[(verdict, reason)] of every recursive delete in the command line. [] when there is none."""
    inners = []
    tokens = h.tokenize(command, inners)
    out = []
    if depth < 3:
        for inner in inners:
            out += findings(inner, depth + 1, cwd)
    for words, _redirs in h.commands(tokens):
        words = h.strip_prefixes(words)
        if not words:
            continue
        prog = h.base(words[0][0])
        prog = re.sub(r"\.exe$", "", prog)
        rest = [w for w, _q in words[1:]]
        if prog in CD_NAMES and rest:
            tgt = [a for a in rest if not a.startswith("-")]
            if tgt:
                t = tgt[0]
                cwd = t if (re.match(r"^([A-Za-z]:|[/\\~$%])", t) or not cwd) else cwd.rstrip("/\\") + "/" + t
            continue
        if prog in RM_NAMES and recursive_rm(prog, rest):
            for t in targets_of(prog, rest):
                out.append(judge_path(t, cwd))
            continue
        if prog == "git":
            sub, args = git_args(rest)
            if sub == "worktree" and args[:1] == ["remove"] and any(a in ("--force", "-f", "-ff") for a in args[1:]):
                out.append(("report", "git worktree remove --force: a forced removal deletes uncommitted and untracked files (2026-12-04)"))
            elif sub == "clean":
                letters = "".join(a[1:] for a in args if re.fullmatch(r"-[A-Za-z]+", a))
                if ("f" in letters or "--force" in args) and "d" in letters and "n" not in letters and "--dry-run" not in args:
                    paths = []
                    if "--" in args:
                        paths = args[args.index("--") + 1:]
                    paths += [a for a in args if not a.startswith("-") and a not in paths]
                    if not paths:
                        out.append(("report", "git clean -fd with no path: deletes every untracked folder of the tree"))
                    for t in paths:
                        out.append(judge_path(t, cwd))
            continue
        if h.PY_NAME.match(prog):
            out += python_deletes(rest)
            continue
        if depth < 3 and prog in h.SHELLS_C:
            k = next((k for k, a in enumerate(rest) if re.match(r"^-[A-Za-z]*c[A-Za-z]*$", a)), None)
            if k is not None and k + 1 < len(rest):
                out += findings(rest[k + 1], depth + 1, cwd)
        if depth < 3 and prog in h.SHELLS_CMD:
            k = next((k for k, a in enumerate(rest) if a.lower() in ("/c", "/k")), None)
            if k is not None and k + 1 < len(rest):
                out += findings(" ".join(rest[k + 1:]), depth + 1, cwd)
        if depth < 3 and prog in h.SHELLS_PS:
            for k, a in enumerate(rest):
                if a.lower() in ("-command", "-c") and k + 1 < len(rest):
                    out += findings(" ".join(rest[k + 1:]), depth + 1, cwd)
    return out


def judge(command):
    """(verdict, reason): ("report", why) when a delete is on the report list, ("allow", why) when every delete found is allowed,
    (None, "") when the call deletes nothing recursively."""
    found = findings(command)
    bad = [r for v, r in found if v == "report"]
    if bad:
        return "report", "; ".join(bad)[:280]
    if found:
        return "allow", "; ".join(r for _v, r in found)[:280]
    return None, ""


def record(session, result, detail, agent=None):
    try:
        import repeats
        repeats.add_run(CONTROL, result, session=session, detail=detail, agent=agent)
    except Exception as e:                                                  # the record must never decide the call
        sys.stderr.write("hook_delete_guard: run line not written: %s\n" % e)


MESSAGE = ("BLOCKED by tools/hook_delete_guard.py: %s. A recursive delete of shared or irreplaceable work cannot be undone. Delete a named "
           "subfolder that you made (a .tmp folder, a folder of your own in the scratchpad), never a wildcard at the root of a shared folder "
           "(docs/ai-includes/agent-brief.md, \"Clean up before you report\").\n")


def main(argv):
    if len(argv) >= 2 and argv[0] == "--judge":
        verdict, why = judge(" ".join(argv[1:]))
        if verdict == "report":
            print("WOULD BLOCK (mode %s): %s" % (MODE, why))
            return 2
        print("ALLOW: " + why if verdict else "PASS: no recursive delete")
        return 0
    session, agent = "unknown", None
    try:
        payload = json.loads(sys.stdin.read() or "{}")
        session = str(payload.get("session_id") or "unknown")
        agent = payload.get("agent_id")
        tool = payload.get("tool_name", "")
        command = (payload.get("tool_input") or {}).get("command")
        if tool not in ("Bash", "PowerShell") or not isinstance(command, str):
            record(session, "pass", "not a shell call: %s" % tool, agent)
            return 0
        verdict, why = judge(command)
    except Exception as e:                                                  # fail open, logged
        record(session, "error", "%s: %s" % (type(e).__name__, e), agent)
        sys.stderr.write("hook_delete_guard: error, the call goes on: %s\n" % e)
        return 0
    if verdict == "report":
        if MODE == "block":
            record(session, "block", "%s: %s" % (tool, why), agent)
            sys.stderr.write(MESSAGE % why)
            return 2
        record(session, "report", "%s: %s" % (tool, why), agent)
        return 0
    record(session, "pass", "%s: %s" % (tool, why) if verdict else tool, agent)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
