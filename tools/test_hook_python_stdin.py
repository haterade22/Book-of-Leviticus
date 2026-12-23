#!/usr/bin/env python3
"""Tests for tools/hook_python_stdin.py (the PreToolUse block of `python -`) and its settings guard (tools/hook_settings.json).

    python -B tools/test_hook_python_stdin.py

Both ways: the forms that must be blocked exit 2, the forms that must pass exit 0, every Python command form that docs/ and tools/ show
passes, a payload the hook cannot read fails OPEN with an `error` run line, and the guard of the settings exits 0 with an `error` run line
when the hook file is missing. The run lines go to a temp folder (LEVI_REPEATS), never into the real record.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(TOOLS)
sys.path.insert(0, TOOLS)
import hook_python_stdin as h          # noqa: E402

HOOK = os.path.join(TOOLS, "hook_python_stdin.py")

BLOCKED = [
    "timeout 5 /c/Python314/python - </dev/null",
    "python -",
    "python3 - <<'EOF'\nprint(1)\nEOF",
    "C:/Python314/python.exe -B - < x.py",
    "python <<EOF\nimport os\nEOF",
    "cat script.py | python",
    "echo 'print(1)' | /c/Python314/python -B",
    "cd /x && FOO=1 timeout -k 5 60 python3 -u -",
    "& \"C:\\Python314\\python.exe\" -",
    "Get-Content x.py | C:/Python314/python.exe -B",
    "nohup python - &",
    "env -i PATH=/usr/bin python3.14 -",
    "py -3 -",
    "python -W ignore",
    "python -Wignore -",
    "python -X utf8 -- -",
    "bash -c 'python - </dev/null'",
    "pwsh -Command \"python -\"",
    "x=$(python -)",
    "python <<< 'print(1)'",
    "ls; python",
    "python.exe -B -E",
    # the review of 73dd5a25: shell keywords, -*c clusters, substitutions in quotes and backticks, cmd /c, nice, uv run, <<\\EOF
    "for f in a b; do python - <<EOF\nprint(1)\nEOF\ndone",
    "if true; then python -; fi",
    "if false; then :; else python -; fi",
    "if false; then :; elif python -; then :; fi",
    "if python -; then :; fi",
    "while true; do python -; done",
    "until false; do python -; done",
    "{ python -; }",
    "! python -",
    "bash -lc 'python -'",
    "sh -ec 'python -'",
    "echo \"$(python - <<'EOF'\nprint(1)\nEOF\n)\"",
    "echo \"$(python -)\"",
    "x=`python -`",
    "echo \"`python -`\"",
    "cmd /c python -",
    "cmd.exe /C \"python -\"",
    "nice python -",
    "nice -n 5 python -",
    "uv run python -",
    "uv run --with requests python -",
    "cat <<\\EOF\nhello\nEOF\npython -",
]

PASSED = [
    "python -c \"x\" </dev/null",
    "/c/Python314/python -B tools/ci_local.py --quick",
    "timeout 60 C:/Python314/python.exe -B tools/x.py </dev/null",
    "python -m pytest -q",
    "python -Bc 'print(1)'",
    "python -W ignore x.py",
    "python --version",
    "python -V",
    "echo \"python -\" > notes.txt",
    "grep -n 'python -' docs/a.md",
    "git commit -m \"never run python - again\"",
    "cat > f.py <<'EOF'\npython -\ncat x | python\nEOF\npython f.py </dev/null",
    "# python -\nls",
    "Get-Command python",
    "which python3",
    "python tools/x.py - </dev/null",
    "pythonic - x",
    "$env:TEMP='E:/Temp'; & C:/Python314/python.exe -B tools/x.py",
    "python -c 'import sys; print(sys.stdin.read())' < data.txt",
    "C:\\Python314\\python.exe -B tools\\x.py 2>&1 | tail -3",
    "bash -c 'python x.py'",
    "$s = @'\npython -\n'@\nWrite-Output $s",
    "cat <<\\EOF\npython -\nEOF",
    "git commit -m \"$(cat <<'EOF'\nfix: the \"odd quote\n\npython - was the cause\nEOF\n)\"",
    "echo \"$(python x.py)\" and `python y.py`",
    "for f in *.py; do python \"$f\" </dev/null; done",
    "nice -n 5 python x.py",
    "uv run python x.py",
    "cmd /c python x.py",
    "bash -lc 'python x.py'",
    "echo \"don't run python - ever\"",
]


def run_hook(payload, env_dir, argv=None, raw=None):
    env = dict(os.environ, LEVI_REPEATS=env_dir)
    p = subprocess.run([sys.executable, "-B", HOOK] + (argv or []), input=raw if raw is not None else json.dumps(payload),
                       capture_output=True, text=True, env=env, timeout=30)
    return p.returncode, p.stderr + p.stdout


def run_lines(folder):
    out = []
    for name in os.listdir(folder) if os.path.isdir(folder) else []:
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            out += [json.loads(x) for x in f if x.strip()]
    return out


class Judge(unittest.TestCase):
    def test_every_violation_is_blocked(self):
        for cmd in BLOCKED:
            with self.subTest(cmd=cmd):
                self.assertIsNotNone(h.judge(cmd), "must be BLOCKED: %r" % cmd)

    def test_every_compliant_form_passes(self):
        for cmd in PASSED:
            with self.subTest(cmd=cmd):
                self.assertIsNone(h.judge(cmd), "must PASS: %r" % cmd)

    def test_the_forms_in_docs_and_tools_pass(self):
        out = subprocess.run(["git", "grep", "-hE", r"^\s*(\$ )?(timeout [0-9]+ )?(/c/Python314/python|C:/Python314/python(\.exe)?|python3?|py) ",
                              "--", "docs", "tools", ".claude", "CLAUDE.md", "CONTRIBUTING.md", ".githooks"],
                             cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
        lines = sorted(set(re.sub(r"\s+#.*$", "", l.strip().lstrip("$ ")) for l in out.splitlines()))
        self.assertGreater(len(lines), 50, "the census of forms found too few lines: is this a git checkout?")
        bad = [l for l in lines if h.judge(l)]
        self.assertEqual(bad, [], "a documented form would be blocked")


class Hook(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="hookpy-")
        self.addCleanup(shutil.rmtree, self.dir, True)

    def test_a_violation_exits_2_with_its_reason_and_a_block_line(self):
        code, err = run_hook({"tool_name": "Bash", "session_id": "s1", "tool_input": {"command": "timeout 5 /c/Python314/python - </dev/null"}}, self.dir)
        self.assertEqual(code, 2, err)
        self.assertIn("BLOCKED by tools/hook_python_stdin.py", err)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["block"])
        self.assertEqual(run_lines(self.dir)[0]["session"], "s1")

    def test_a_subagent_call_is_recorded_with_its_agent(self):
        code, _ = run_hook({"tool_name": "Bash", "session_id": "s4", "agent_id": "a1", "agent_type": "general-purpose",
                            "tool_input": {"command": "echo hi"}}, self.dir)
        self.assertEqual((code, run_lines(self.dir)[0].get("agent")), (0, "a1"))

    def test_powershell_is_judged_too(self):
        code, err = run_hook({"tool_name": "PowerShell", "session_id": "s2", "tool_input": {"command": "Get-Content a.py | python"}}, self.dir)
        self.assertEqual(code, 2, err)

    def test_a_compliant_call_exits_0_with_a_pass_line(self):
        code, err = run_hook({"tool_name": "Bash", "session_id": "s3", "tool_input": {"command": "python -c \"x\" </dev/null"}}, self.dir)
        self.assertEqual((code, [r["result"] for r in run_lines(self.dir)]), (0, ["pass"]), err)

    def test_another_tool_passes(self):
        code, _ = run_hook({"tool_name": "Read", "tool_input": {"file_path": "x"}}, self.dir)
        self.assertEqual(code, 0)

    def test_a_payload_it_cannot_read_fails_open_with_an_error_line(self):
        code, err = run_hook(None, self.dir, raw="{not json")
        self.assertEqual(code, 0, err)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["error"])

    def test_judge_mode(self):
        self.assertEqual(run_hook(None, self.dir, argv=["--judge", "python -"], raw="")[0], 2)
        self.assertEqual(run_hook(None, self.dir, argv=["--judge", "python x.py"], raw="")[0], 0)


class Guard(unittest.TestCase):
    """The command of tools/hook_settings.json, with its two paths pointed at a temp folder, run as the harness runs it (bash -c)."""

    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="hookguard-")
        self.addCleanup(shutil.rmtree, self.dir, True)
        with open(os.path.join(TOOLS, "hook_settings.json"), encoding="utf-8") as f:
            self.settings = json.load(f)
        self.command = self.settings["hooks"]["PreToolUse"][0]["hooks"][0]["command"]
        self.bash = shutil.which("bash")

    def guard(self, script, payload):
        cmd = self.command.replace("C:/Python314/python.exe", sys.executable.replace("\\", "/"))
        cmd = cmd.replace("C:/Users/<user>/source/repos/Achaea/LEVI-Achaea/tools/hook_python_stdin.py", script.replace("\\", "/"))
        cmd = cmd.replace("C:/Users/<user>/source/repos/Achaea/.wades/repeats", self.dir.replace("\\", "/"))
        p = subprocess.run([self.bash, "-c", cmd], input=json.dumps(payload), capture_output=True, text=True,
                           env=dict(os.environ, LEVI_REPEATS=self.dir), timeout=30)
        return p.returncode, p.stderr

    def test_the_block_names_both_shells(self):
        entry = self.settings["hooks"]["PreToolUse"][0]
        self.assertTrue(re.fullmatch(entry["matcher"], "Bash") and re.fullmatch(entry["matcher"], "PowerShell"))
        self.assertIn("C:/Users/<user>/source/repos/Achaea/LEVI-Achaea/tools/hook_python_stdin.py", self.command, "the MAIN checkout's file")

    @unittest.skipUnless(shutil.which("bash"), "no bash")
    def test_a_missing_hook_file_exits_0_and_logs_an_error(self):
        code, err = self.guard(os.path.join(self.dir, "gone.py"), {"tool_name": "Bash", "tool_input": {"command": "python -"}})
        self.assertEqual(code, 0, err)
        lines = run_lines(self.dir)
        self.assertEqual([(r["control"], r["result"]) for r in lines], [("python-stdin", "error")])
        self.assertIn("hook file missing", lines[0]["detail"])

    @unittest.skipUnless(shutil.which("bash"), "no bash")
    def test_the_guard_runs_the_hook_and_passes_its_exit_code(self):
        self.assertEqual(self.guard(HOOK, {"tool_name": "Bash", "tool_input": {"command": "python -"}})[0], 2)
        self.assertEqual(self.guard(HOOK, {"tool_name": "Bash", "tool_input": {"command": "python x.py"}})[0], 0)
        self.assertEqual(sorted(r["result"] for r in run_lines(self.dir)), ["block", "pass"])


if __name__ == "__main__":
    unittest.main()
