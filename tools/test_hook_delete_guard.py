#!/usr/bin/env python3
"""Tests for tools/hook_delete_guard.py (the report-only PreToolUse guard of recursive deletes) and its entry in tools/hook_settings.json.

    python -B tools/test_hook_delete_guard.py

Both ways: the deletes on the report list are reported, the deletes in a folder made for the purpose are allowed, text that only MENTIONS a
delete (a commit message, an echo, a heredoc body, a grep) is no delete, `cd` joins a relative target, Windows and Git Bash paths agree. In
report mode the hook exits 0 and writes a `report` run line; with MODE "block" it exits 2. The run lines go to a temp folder (LEVI_REPEATS).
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
sys.path.insert(0, TOOLS)
import hook_delete_guard as g          # noqa: E402

HOOK = os.path.join(TOOLS, "hook_delete_guard.py")
SP = "E:/Temp/claude/s/926360482784/scratchpad"

REPORTED = [
    "rm -rf %s/*" % SP,                                        # the 2026-12-17 incident
    "rm -rf E:\\Temp\\claude\\s\\926360482784\\scratchpad\\*",
    "rm -rf /e/Temp/claude/s/926360482784/scratchpad/*",
    "rm -rf %s" % SP,
    "rm -rf %s/" % SP,
    "rm -r -f '%s'" % SP,
    "Remove-Item -Recurse -Force \"%s\\*\"" % SP.replace("/", "\\"),
    "Remove-Item -Path %s/* -Recurse" % SP,
    "ri -r -fo %s" % SP,
    "rd /s /q %s" % SP.replace("/", "\\"),
    "del /s /q %s\\*" % SP.replace("/", "\\"),
    "cd %s && rm -rf *" % SP,                                  # rm -rf after cd
    "cd %s; rm -rf ." % SP,
    "cd /e/Temp/claude/s/926360482784/scratchpad && rm -rf ./*",
    "git worktree remove --force ../lv-x",                     # the 2026-12-04 incident
    "git worktree remove ../lv-x --force",
    "git -C /c/Users/example/source/repos/Achaea/LEVI-Achaea worktree remove -f ../lv-x",
    "rm -rf C:/", "rm -rf /", "rm -rf /c/*", "rm -rf C:\\", "rm -rf c:/*",
    "rm -rf ~", "rm -rf ~/", "rm -rf $HOME", "rm -rf C:/Users/example", "rm -rf /c/Users/example/*", "Remove-Item -Recurse $env:USERPROFILE",
    "rm -rf D:/LEVI-Data", "rm -rf C:/Users/example/AppData/Local/LEVI", "rm -rf C:/Users/example/AppData/Local/LEVI/wades-raw/x", "rm -rf /d/LEVI-Data/reviews/old", "rm -rf D:\\LEVI-Data\\.pvp",
    "rm -rf .wades", "rm -rf C:/Users/example/source/repos/Achaea/.wades/weekly", "rm -rf ../.chat/x",
    "rm -rf C:/Users/example/AppData/Roaming/Mudlet/profiles/x", "rm -rf ~/.config/mudlet/profiles/LEVI",
    "rm -rf C:/Users/example/.claude/projects/c--Users-example-source-repos-Achaea/memory",
    "rm -rf kb/raw/logs", "rm -rf LEVI-Achaea/kb/raw",
    'rm -rf "$X/"', 'rm -rf "${DIR}/build"', "rm -rf $(mktemp -d)", "rm -rf %TEMPDIR%\\x", 'rm -rf ""', "rm -rf ''", "Remove-Item -Recurse $dir",
    "rm -rf *", "rm -rf .", "rm -rf ..", "rm -rf ./*",
    "git clean -fd", "git clean -fdx", "git clean -f -d", "git clean -xdf",
    "python -c \"import shutil; shutil.rmtree('D:/LEVI-Data/x')\"",
    "python -c \"import shutil; shutil.rmtree(path)\"",
    "python -c \"import os; os.removedirs('C:/')\"",
    "python -c \"from shutil import rmtree; rmtree(f'{base}/x')\"",
    "bash -c 'rm -rf %s/*'" % SP,
    "pwsh -Command \"Remove-Item -Recurse %s\\*\"" % SP.replace("/", "\\"),
    "cmd /c rd /s /q %s" % SP.replace("/", "\\"),
    "echo hi && sudo rm -rf %s/*" % SP,
    "timeout 30 rm -rf %s/*" % SP,
    "x=$(rm -rf %s/*)" % SP,
    "for d in a b; do rm -rf $d; done",
    "rm -rf %s/sub/../*" % SP,                                  # a `..` is folded before the judging
    "rm -rf a b %s/*" % SP,                                      # one bad target among several
]

ALLOWED = [
    "rm -rf .tmp/work", "rm -rf lv-x/.tmp", "rm -rf C:/Users/example/source/repos/Achaea/lv-x/.tmp/review-copy",
    "rm -rf tools/__pycache__", "rm -rf __pycache__", "Remove-Item -Recurse -Force tools\\__pycache__",
    "rm -rf muddler_project/build", "rm -rf C:/Users/example/source/repos/Achaea/LEVI-Achaea/muddler_project/build/x",
    "rm -rf %s/mytask" % SP, "rm -rf %s/mytask/*" % SP, "rm -rf '%s/my task'" % SP, "rm -rf /e/Temp/claude/s/926360482784/scratchpad/mytask",
    "Remove-Item -Recurse -Force %s\\mytask" % SP.replace("/", "\\"),
    "cd %s/mytask && rm -rf *" % SP, "cd %s && rm -rf mytask" % SP,
    "git clean -fd .tmp",
    "python -c \"import shutil; shutil.rmtree('%s/mytask')\"" % SP,
    "rm -rf some/other/folder",                                 # on neither list: allowed, and the run line says so
]

NOT_A_DELETE = [
    "rm file.txt", "rm -f file.txt", "rm -f %s/*" % SP, "rmdir empty", "del file.txt", "Remove-Item x.txt -Force", "ls -R %s" % SP,
    'git commit -m "never run rm -rf %s/*"' % SP,
    "git commit -m \"$(cat <<'EOF'\nfix: rm -rf /\n\nbody says rm -rf ~ and git worktree remove --force\nEOF\n)\"",
    "echo 'rm -rf /' > note.txt", 'echo "Remove-Item -Recurse C:\\"', "grep -rn 'rm -rf' docs", "Select-String -Pattern 'Remove-Item -Recurse' -Path x.md",
    "cat > x.sh <<'EOF'\nrm -rf /\ngit clean -fd\nEOF\nbash x.sh --help",
    "cat <<EOF\nrm -rf ~\nEOF",
    "python -c \"print('shutil.rmtree(x)')\"", "python x.py",
    "git rm -r --cached x", "git status", "# rm -rf /", "echo hi # rm -rf /",
    "python -c \"print(1)\"", "git clean -f file.txt", "cd /tmp && ls", "git clean -n -d", "git clean -nd", "git clean --dry-run -fd",
    "git worktree remove ../lv-x",                              # no --force: not on the list
]


def run_hook(payload, env_dir, argv=None, raw=None, code=None):
    env = dict(os.environ, LEVI_REPEATS=env_dir)
    cmd = [sys.executable, "-B", HOOK] + (argv or [])
    if code is not None:                                                    # a run with MODE changed, without editing the file
        cmd = [sys.executable, "-B", "-c", "import sys; sys.argv=['x']; import hook_delete_guard as g; g.MODE=%r; sys.exit(g.main([]))" % code]
        env["PYTHONPATH"] = TOOLS
    p = subprocess.run(cmd, input=raw if raw is not None else json.dumps(payload), capture_output=True, text=True, env=env, timeout=30)
    return p.returncode, p.stderr + p.stdout


def run_lines(folder):
    out = []
    for name in os.listdir(folder) if os.path.isdir(folder) else []:
        with open(os.path.join(folder, name), encoding="utf-8") as f:
            out += [json.loads(x) for x in f if x.strip()]
    return out


class Judge(unittest.TestCase):
    def test_every_report_is_reported(self):
        for cmd in REPORTED:
            with self.subTest(cmd=cmd):
                self.assertEqual(g.judge(cmd)[0], "report", "must be REPORTED: %r -> %r" % (cmd, g.judge(cmd)))

    def test_every_allowed_delete_is_allowed(self):
        for cmd in ALLOWED:
            with self.subTest(cmd=cmd):
                self.assertEqual(g.judge(cmd)[0], "allow", "must be ALLOWED: %r -> %r" % (cmd, g.judge(cmd)))

    def test_an_allowed_delete_names_why_it_is_allowed(self):
        """The default is also `allow`, so the reason is what tells a folder made for the purpose from one on neither list."""
        for cmd, why in (("rm -rf .tmp/x", ".tmp folder"), ("rm -rf tools/__pycache__", "__pycache__"), ("rm -rf muddler_project/build", "muddler_project/build"),
                         ("rm -rf %s/mytask" % SP, "subfolder of a scratchpad"), ("rm -rf some/other", "not on either list")):
            with self.subTest(cmd=cmd):
                self.assertIn(why, g.judge(cmd)[1])

    def test_text_that_only_mentions_a_delete_is_no_delete(self):
        for cmd in NOT_A_DELETE:
            with self.subTest(cmd=cmd):
                self.assertEqual(g.judge(cmd), (None, ""), "must find NO delete: %r" % cmd)

    def test_windows_and_git_bash_paths_agree(self):
        forms = ["E:\\Temp\\claude\\s\\1\\scratchpad\\*", "E:/Temp/claude/s/1/scratchpad/*", "/e/Temp/claude/s/1/scratchpad/*", "e:/temp/claude/s/1/SCRATCHPAD/*"]
        self.assertEqual({g.judge_path(p)[0] for p in forms}, {"report"})
        forms = ["D:\\LEVI-Data\\x", "D:/LEVI-Data/x", "/d/LEVI-Data/x", "d:/levi-data/x"]
        self.assertEqual({g.judge_path(p)[0] for p in forms}, {"report"})
        self.assertEqual(g.norm("/c/Users/example/../example/x/"), "c:/users/example/x")

    def test_the_reason_names_the_cause(self):
        self.assertIn("wildcard at the root of a scratchpad", g.judge("rm -rf %s/*" % SP)[1])
        self.assertIn("scratchpad itself", g.judge("rm -rf %s" % SP)[1])
        self.assertIn("worktree", g.judge("git worktree remove --force x")[1])
        self.assertIn("unresolved", g.judge('rm -rf "$X/"')[1])
        self.assertIn("drive root", g.judge("rm -rf C:/")[1])
        self.assertIn("home", g.judge("rm -rf ~")[1])


class Hook(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="hookdel-")
        self.addCleanup(shutil.rmtree, self.dir, True)

    def payload(self, command, tool="Bash", session="s1"):
        return {"tool_name": tool, "session_id": session, "tool_input": {"command": command}}

    def test_a_report_exits_0_prints_nothing_and_writes_a_report_line(self):
        self.assertEqual(g.MODE, "report", "the first week is report-only")
        code, out = run_hook(self.payload("rm -rf %s/*" % SP), self.dir)
        self.assertEqual((code, out), (0, ""))
        lines = run_lines(self.dir)
        self.assertEqual([(r["control"], r["result"], r["session"]) for r in lines], [("delete-guard", "report", "s1")])
        self.assertIn("wildcard at the root of a scratchpad", lines[0]["detail"])

    def test_an_allowed_delete_and_a_call_with_no_delete_write_pass(self):
        run_hook(self.payload("rm -rf .tmp/x"), self.dir)
        run_hook(self.payload("ls"), self.dir)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["pass", "pass"])

    def test_powershell_and_a_subagent_are_judged_and_recorded(self):
        p = self.payload("Remove-Item -Recurse -Force C:\\", tool="PowerShell")
        p["agent_id"] = "a1"
        code, _ = run_hook(p, self.dir)
        self.assertEqual(code, 0)
        self.assertEqual([(r["result"], r.get("agent")) for r in run_lines(self.dir)], [("report", "a1")])

    def test_another_tool_passes(self):
        self.assertEqual(run_hook({"tool_name": "Read", "tool_input": {"file_path": "x"}}, self.dir)[0], 0)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["pass"])

    def test_a_payload_it_cannot_read_fails_open_with_an_error_line(self):
        code, err = run_hook(None, self.dir, raw="{not json")
        self.assertEqual(code, 0, err)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["error"])

    def test_the_mode_block_refuses_with_exit_2_and_the_reason(self):
        code, err = run_hook(self.payload("rm -rf %s/*" % SP), self.dir, code="block")
        self.assertEqual(code, 2, err)
        self.assertIn("BLOCKED by tools/hook_delete_guard.py", err)
        self.assertIn("wildcard at the root of a scratchpad", err)
        self.assertEqual([r["result"] for r in run_lines(self.dir)], ["block"])
        self.assertEqual(run_hook(self.payload("rm -rf .tmp/x"), self.dir, code="block")[0], 0, "an allowed delete still goes in block mode")

    def test_judge_mode_says_would_block_with_exit_2_even_in_report_mode(self):
        code, out = run_hook(None, self.dir, argv=["--judge", "rm -rf %s/*" % SP], raw="")
        self.assertEqual(code, 2)
        self.assertIn("WOULD BLOCK (mode report)", out)
        self.assertEqual(run_hook(None, self.dir, argv=["--judge", "rm -rf .tmp/x"], raw="")[0], 0)
        self.assertEqual(run_hook(None, self.dir, argv=["--judge", "ls"], raw="")[0], 0)
        self.assertEqual(run_lines(self.dir), [], "--judge writes no run line")


class Settings(unittest.TestCase):
    """The entry of tools/hook_settings.json and its guard (the same wrapper as the python-stdin entry)."""

    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="hookdelguard-")
        self.addCleanup(shutil.rmtree, self.dir, True)
        with open(os.path.join(TOOLS, "hook_settings.json"), encoding="utf-8") as f:
            self.settings = json.load(f)
        self.entry = next(e for e in self.settings["hooks"]["PreToolUse"] if "hook_delete_guard.py" in e["hooks"][0]["command"])
        self.command = self.entry["hooks"][0]["command"]

    def test_the_entry_names_both_shells_the_main_checkout_and_the_report_mode(self):
        self.assertTrue(re.fullmatch(self.entry["matcher"], "Bash") and re.fullmatch(self.entry["matcher"], "PowerShell"))
        self.assertIn("/Achaea/LEVI-Achaea/tools/hook_delete_guard.py", self.command, "the MAIN checkout's file")
        self.assertIn("report mode", self.settings["about"].lower())
        self.assertIn("hook_delete_guard", self.settings["about"])

    def test_the_guard_is_the_wrapper_of_the_other_hook(self):
        other = next(e for e in self.settings["hooks"]["PreToolUse"] if "hook_python_stdin.py" in e["hooks"][0]["command"])
        same = other["hooks"][0]["command"].replace("hook_python_stdin.py", "hook_delete_guard.py").replace("'python-stdin'", "'delete-guard'")
        self.assertEqual(self.command, same)
        self.assertEqual(self.entry["hooks"][0]["timeout"], other["hooks"][0]["timeout"])

    @unittest.skipUnless(shutil.which("bash"), "no bash")
    def test_a_missing_hook_file_exits_0_and_logs_an_error(self):
        cmd = self.command.replace("C:/Python314/python.exe", sys.executable.replace("\\", "/"))
        cmd = re.sub(r"(?<=;p=')[^']*", lambda m: self.dir.replace("\\", "/") + "/gone.py", cmd)
        cmd = re.sub(r"(?<=;d=')[^']*", lambda m: self.dir.replace("\\", "/"), cmd)
        p = subprocess.run([shutil.which("bash"), "-c", cmd], input=json.dumps({"tool_name": "Bash", "tool_input": {"command": "rm -rf /"}}),
                           capture_output=True, text=True, env=dict(os.environ, LEVI_REPEATS=self.dir), timeout=30)
        self.assertEqual(p.returncode, 0, p.stderr)
        lines = run_lines(self.dir)
        self.assertEqual([(r["control"], r["result"]) for r in lines], [("delete-guard", "error")])
        self.assertIn("hook file missing", lines[0]["detail"])


if __name__ == "__main__":
    unittest.main()
