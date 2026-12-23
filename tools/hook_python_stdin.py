#!/usr/bin/env python3
"""PreToolUse hook: block a shell call in which a Python takes its code from stdin (`python -`, `python <<EOF`, `... | python`).

The cause (debate A, the FINAL of 2026-12-16, section 4, row `python -`): six times on 2026-12-16 an agent ran `python -`; a Python that waits
on stdin uses a whole processor core for hours (2026-12-02). The rule lived only in agent instructions. This hook is its BLOCK.

HOW IT RUNS  Claude Code starts it for each Bash and PowerShell tool call (the start folder's `.claude/settings.json`, matcher
`Bash|PowerShell`), with the call as JSON on stdin (`tool_name`, `tool_input.command`, `session_id`; docs/reference/harness-facts.md,
section 3). Exit 2 blocks the call and its stderr reaches the model; exit 0 lets it go. Every run writes one run line into the record of
tools/repeats.py (`.wades/repeats/<session>.jsonl`, outside git): pass, block or error.

WHAT IT BLOCKS  In each simple command of the call (split at `;`, `&&`, `||`, `|`, `&` and new lines; quoted text, heredoc bodies and
comments are not commands), after the prefixes `VAR=x`, `env`, `timeout [-k N] N`, `nohup`, `exec`, `time`, `command` and PowerShell's
`&`, a program whose base name is python, pythonN, pythonN.M, pythonw or py (with or without `.exe`, any path) that takes its code from
stdin: the script is `-`, or there is no script, `-c` or `-m` at all (so `python <<EOF`, `python < x.py` and `cat x | python` too).
`--version`, `-V`, `--help` and `-h` read no stdin and pass. `bash -c '...'`, `sh -c '...'` and `powershell|pwsh -Command '...'` are judged inside.

ALSO JUDGED (review of 73dd5a25)  Shell keywords before a command (do, then, else, elif, if, while, until, !, {), `nice`, `uv run`,
`cmd /c`, `bash -lc`, and the text of every `$(...)` and backtick, in or out of double quotes. A heredoc body inside `$(...)` is data,
so `git commit -m "$(cat <<'EOF' ... EOF)"` with any quotes in the message passes.
LIMITS  It reads shell text, not a shell: an unbalanced quote in plain text can still hide a command or show text as one. A commit
message belongs in a file (`git commit -F <file>`), which never reaches the parser.

IT FAILS OPEN  A payload it cannot read, or an error of its own, exits 0 with an `error` run line: a broken guard must not stop every shell
call. The settings run it through a guard that exits 0 and logs an error when this file is missing.

    python -B tools/hook_python_stdin.py --judge "timeout 5 python - </dev/null"   # judge one command, print the verdict (exit 2 = block)
Tests: tools/test_hook_python_stdin.py.
"""
import json
import os
import re
import sys

PY_NAME = re.compile(r"^(python(\d+(\.\d+)*)?|pythonw|py)(\.exe)?$", re.I)
NO_STDIN = {"--version", "-V", "--help", "-h", "-?", "-VV"}
VALUE_FLAGS = set("WX")          # -W arg, -X opt (attached or separate)
CODE_FLAGS = set("cm")           # -c code, -m module: the code is not stdin
SEPARATORS = (";", "&&", "||", "|", "&", "|&", "\n")
PREFIX_WORDS = {"env", "nohup", "exec", "time", "command", "builtin", "&", "sudo", "start-process", "nice",
                "do", "then", "else", "elif", "!", "{", "while", "until", "if"}          # shell keywords start a command too
SHELLS_C = {"bash", "sh", "bash.exe", "sh.exe", "zsh", "dash"}
SHELLS_CMD = {"cmd", "cmd.exe"}
HEREDOC = re.compile(r"[ \t]*\\?(['\"]?)([^\s'\";&|<>()\\]+)\1")     # <<EOF, <<'EOF', <<"EOF", <<\EOF
SHELLS_PS = {"powershell", "powershell.exe", "pwsh", "pwsh.exe"}
CONTROL = "python-stdin"


def skip_bodies(text, i, pending):
    """The index after the heredoc bodies that start at i (just after a new line)."""
    n = len(text)
    for delim, strip in pending:
        while i < n:
            nl = text.find("\n", i)
            line = text[i:n if nl < 0 else nl].rstrip("\r")
            i = n if nl < 0 else nl + 1
            if (line.lstrip("\t") if strip else line) == delim:
                break
    return i


def close_backtick(text, i):
    """The index of the backtick that closes the one at i (n when none)."""
    j = i + 1
    while j < len(text):
        if text[j] == "\\":
            j += 2
            continue
        if text[j] == "`":
            return j
        j += 1
    return len(text)


def close_dquote(text, i, inners):
    """The index after the double quote that closes the one at i. A `$(...)` or a backtick inside is a command: its text goes to `inners`."""
    j, n = i + 1, len(text)
    while j < n:
        c = text[j]
        if c == "\\":
            j += 2
            continue
        if text.startswith("$(", j) and not text.startswith("$((", j):
            end = close_paren(text, j + 2, inners)
            inners.append(text[j + 2:end])
            j = end + 1
            continue
        if c == "`":
            end = close_backtick(text, j)
            inners.append(text[j + 1:end])
            j = end + 1
            continue
        if c == '"':
            return j + 1
        j += 1
    return n


def close_paren(text, i, inners):
    """The index of the `)` that closes a `$(` whose text starts at i: quotes, nested substitutions and heredoc bodies are skipped
    (a heredoc body may hold any quote, so `"$(cat <<'EOF' ... EOF)"` is one word; review of 73dd5a25)."""
    depth, j, n, pending = 1, i, len(text), []
    while j < n:
        c = text[j]
        if c == "\\":
            j += 2
            continue
        if c == "'":
            k = text.find("'", j + 1)
            j = n if k < 0 else k + 1
            continue
        if c == '"':
            j = close_dquote(text, j, inners)
            continue
        if c == "`":
            end = close_backtick(text, j)
            inners.append(text[j + 1:end])
            j = end + 1
            continue
        if text.startswith("<<", j) and not text.startswith("<<<", j):
            j += 3 if text.startswith("<<-", j) else 2
            m = HEREDOC.match(text, j)
            if m:
                pending.append((m.group(2), text[j - 1] == "-"))
                j = m.end()
            continue
        if c == "\n" and pending:
            j = skip_bodies(text, j + 1, pending)
            pending = []
            continue
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return j
        j += 1
    return n


def tokenize(text, inners=None):
    """Words and operators of a shell line. A word is [text, quoted]. Quoted text, here-strings and heredoc bodies are part of a word or
    dropped; a comment is dropped. Backslashes stay literal (Windows paths) except before a quote or a new line. The text of each
    `$(...)` and backtick, in or out of double quotes, goes to `inners`: it is a command of its own."""
    inners = [] if inners is None else inners
    out, i, n = [], 0, len(text)
    word, quoted, has = [], False, False
    pending = []                 # heredoc delimiters waiting for the next new line: (delimiter, strip tabs)

    def flush():
        nonlocal word, quoted, has
        if has:
            out.append(["".join(word), quoted])
        word, quoted, has = [], False, False

    while i < n:
        c = text[i]
        if c == "\\" and i + 1 < n and text[i + 1] == "\n":
            i += 2
            continue
        if c == "\\" and i + 1 < n and text[i + 1] in "\"' ":
            word.append(text[i + 1])
            has = True
            i += 2
            continue
        if c == "@" and not has and text[i + 1:i + 2] in ("'", '"') and text[i + 2:i + 3] in ("\n", "\r"):
            close = text.find("\n" + text[i + 1] + "@", i + 2)            # a PowerShell here-string: data, never a command
            end = n if close < 0 else close + 3
            word.append(text[i + 3:close if close >= 0 else n])
            quoted, has = True, True
            i = end
            continue
        if c == "'":
            close = text.find(c, i + 1)
            end = n if close < 0 else close
            word.append(text[i + 1:end])
            quoted, has = True, True
            i = end + 1
            continue
        if c == '"':
            end = close_dquote(text, i, inners)
            word.append(text[i + 1:end - 1])
            quoted, has = True, True
            i = end
            continue
        if text.startswith("$(", i) and not text.startswith("$((", i):
            end = close_paren(text, i + 2, inners)
            inners.append(text[i + 2:end])
            word.append("$()")
            has = True
            i = end + 1
            continue
        if c == "`":
            end = close_backtick(text, i)
            inners.append(text[i + 1:end])
            word.append("``")
            has = True
            i = end + 1
            continue
        if c == "#" and not has:
            nl = text.find("\n", i)
            i = n if nl < 0 else nl
            continue
        if c in " \t\r":
            flush()
            i += 1
            continue
        if c == "\n":
            flush()
            out.append(["\n", None])
            i = skip_bodies(text, i + 1, pending)                          # skip each heredoc body, in order
            pending = []
            continue
        if c in "<>" or (c.isdigit() and not has and re.match(r"\d+[<>]", text[i:])):
            flush()
            m = re.match(r"\d*(<<<|<<-|<<|>>|<>|>&|<&|&>>|&>|>\||<|>)", text[i:])
            op = m.group(1)
            i += m.end()
            if op in ("<<", "<<-"):
                m2 = HEREDOC.match(text[i:])
                if m2:
                    pending.append((m2.group(2), op == "<<-"))
                    i += m2.end()
                out.append(["<<", None])
                continue
            out.append([op, None])
            continue
        two = text[i:i + 2]
        if two in ("&&", "||", "|&"):
            flush()
            out.append([two, None])
            i += 2
            continue
        if c in ";|&()":
            flush()
            out.append([c if c not in "()" else ";", None])
            i += 1
            continue
        word.append(c)
        has = True
        i += 1
    flush()
    return out


def commands(tokens):
    """The simple commands: lists of [word, quoted], with the redirections as (op, target)."""
    cmds, cur, redirs = [], [], []
    skip_next = False
    for k, (w, q) in enumerate(tokens):
        if q is None and w in SEPARATORS:
            if cur or redirs:
                cmds.append((cur, redirs))
            cur, redirs = [], []
            continue
        if q is None:                                        # a redirection operator; its target is the next word (not for <<)
            redirs.append(w)
            skip_next = w not in ("<<",) and not w.endswith("&")
            if w in (">&", "<&"):
                skip_next = True
            continue
        if skip_next:
            skip_next = False
            continue
        cur.append((w, q))
    if cur or redirs:
        cmds.append((cur, redirs))
    return cmds


def base(word):
    return re.split(r"[\\/]", word.strip())[-1].lower()


def strip_prefixes(words):
    i = 0
    while i < len(words):
        w, q = words[i]
        lw = w.lower()
        if not q and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", w):
            i += 1
        elif not q and lw in PREFIX_WORDS:
            i += 1
            while lw == "env" and i < len(words) and words[i][0].startswith("-"):     # env -i, env -u NAME
                i += 2 if words[i][0] in ("-u", "--unset", "-C", "--chdir", "-S") else 1
            while lw == "nice" and i < len(words) and words[i][0].startswith("-"):    # nice -n 5, nice -5
                i += 2 if words[i][0] in ("-n", "--adjustment") else 1
        elif not q and lw in ("uv", "uv.exe") and i + 1 < len(words) and words[i + 1][0] == "run":
            i += 2
            while i < len(words) and words[i][0].startswith("-"):                    # uv run --with x python -
                i += 2 if words[i][0] in ("--with", "--python", "-p", "--project", "--directory", "--env-file", "--group", "--extra") else 1
        elif not q and base(lw) in ("timeout", "timeout.exe"):
            i += 1
            while i < len(words) and words[i][0].startswith("-"):           # -k 5, -s KILL, --signal=X, --foreground
                flag = words[i][0]
                i += 2 if flag in ("-k", "-s", "--kill-after", "--signal") else 1
            i += 1                                                          # the duration
        else:
            break
    return words[i:]


def python_reads_stdin(args):
    """args: the words after the Python program. True when the code comes from stdin."""
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--":
            return i + 1 >= len(args) or args[i + 1] == "-"
        if a == "-":
            return True
        if a in NO_STDIN:
            return False
        if a.startswith("--"):
            if a in ("--check-hash-based-pycs",):
                i += 2
                continue
            i += 1
            continue
        if a.startswith("-") and len(a) > 1:
            j = 1
            while j < len(a):
                ch = a[j]
                if ch in CODE_FLAGS:
                    return False
                if ch in VALUE_FLAGS:
                    if j == len(a) - 1:
                        i += 1                                              # the value is the next word
                    break
                j += 1
            i += 1
            continue
        return False                                                        # a script
    return True                                                             # no script, -c or -m: stdin


def judge(command, depth=0):
    """None when the command is allowed, else the reason (one line)."""
    inners = []
    tokens = tokenize(command, inners)
    if depth < 3:
        for inner in inners:                                                # $(...) and backticks, in or out of quotes
            why = judge(inner, depth + 1)
            if why:
                return why
    for words, _redirs in commands(tokens):
        words = strip_prefixes(words)
        if not words:
            continue
        prog = base(words[0][0])
        rest = [w for w, _q in words[1:]]
        if PY_NAME.match(prog):
            if python_reads_stdin(rest):
                return "a Python that takes its code from stdin: `%s`" % " ".join(w for w, _q in words)[:160]
            continue
        if depth < 3 and prog in SHELLS_C:
            k = next((k for k, a in enumerate(rest) if re.match(r"^-[A-Za-z]*c[A-Za-z]*$", a)), None)   # -c, -lc, -ec
            if k is not None and k + 1 < len(rest):
                inner = judge(rest[k + 1], depth + 1)
                if inner:
                    return inner
        if depth < 3 and prog in SHELLS_CMD:
            k = next((k for k, a in enumerate(rest) if a.lower() in ("/c", "/k")), None)
            if k is not None and k + 1 < len(rest):
                inner = judge(" ".join(rest[k + 1:]), depth + 1)
                if inner:
                    return inner
        if depth < 3 and prog in SHELLS_PS:
            for k, a in enumerate(rest):
                if a.lower() in ("-command", "-c") and k + 1 < len(rest):
                    inner = judge(" ".join(rest[k + 1:]), depth + 1)
                    if inner:
                        return inner
    return None


def record(session, result, detail, agent=None):
    try:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import repeats
        repeats.add_run(CONTROL, result, session=session, detail=detail, agent=agent)
    except Exception as e:                                                  # the record must never decide the call
        sys.stderr.write("hook_python_stdin: run line not written: %s\n" % e)


MESSAGE = ("BLOCKED by tools/hook_python_stdin.py: %s. A Python that waits on stdin can use a whole core for hours. "
           "Put the script in a file and run it as C:/Python314/python.exe -B <file> </dev/null with a timeout "
           "(docs/ai-includes/agent-brief.md). If this is text, not a command (a commit message), put it in a file: git commit -F <file>.\n")


def main(argv):
    if len(argv) >= 2 and argv[0] == "--judge":
        why = judge(" ".join(argv[1:]))
        print("BLOCK: " + why if why else "PASS")
        return 2 if why else 0
    session, agent = "unknown", None
    try:
        payload = json.loads(sys.stdin.read() or "{}")
        session = str(payload.get("session_id") or "unknown")
        agent = payload.get("agent_id")                                     # set in a subagent's call (probe 2026-12-16)
        tool = payload.get("tool_name", "")
        command = (payload.get("tool_input") or {}).get("command")
        if tool not in ("Bash", "PowerShell") or not isinstance(command, str):
            record(session, "pass", "not a shell call: %s" % tool, agent)
            return 0
        why = judge(command)
    except Exception as e:                                                  # fail open, logged
        record(session, "error", "%s: %s" % (type(e).__name__, e), agent)
        sys.stderr.write("hook_python_stdin: error, the call goes on: %s\n" % e)
        return 0
    if why:
        record(session, "block", "%s: %s" % (tool, why), agent)
        sys.stderr.write(MESSAGE % why)
        return 2
    record(session, "pass", tool, agent)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
