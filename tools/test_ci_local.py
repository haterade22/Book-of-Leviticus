"""Tests for tools/ci_local.py, tools/ci_steps.json and tools/run_lua_tests.py.

    python -B tools/test_ci_local.py

Three jobs. (1) Every step of build.yml's validate job is accounted for: a tool step is a row of the
table (matched by TOOL FILE and flags, never by a step's display name), an inline step holds a row's
marker text, or it is one of the two install steps. (2) Every test, check and --check tool under
tools/ is a row or has a written reason in not_in_ci. (3) The runner's verdicts: a step that cannot
run is NOT RUN, never PASS. Needs lupa (Lua 5.1) and pyyaml; without them the affected tests FAIL,
they do not skip.
"""
import contextlib
import glob
import io
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from unittest import mock

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ci_local as ci  # noqa: E402

ROOT = ci.ROOT
TABLE = ci.load_table()
STEPS = TABLE["steps"]
WORKFLOW = os.path.join(ROOT, ".github", "workflows", "build.yml")
TOOL_RE = re.compile(r"python3?(?:[ \t]+-B)?[ \t]+tools/([\w.]+\.py)((?:[ \t]+(?:--[\w-]+|\d+/\d+))*)")   # flags, and "2/3" of --part
CHECK_LITERAL_RE = re.compile(r"[\"']--check[\"']")
INSTALLS = ("sh .github/scripts/install-lua51.sh", "apt-get install -y lua5.1", "pip install lupa", "pip install jsonschema")   # run text of a step that only installs


def markers(step):
    found = step.get("ci_marker", [])
    return [found] if isinstance(found, str) else list(found)


def validate_steps():
    """The steps of the validate job, parsed as YAML: a commented-out step is not a step."""
    import yaml
    with open(WORKFLOW, encoding="utf-8") as fh:
        return yaml.safe_load(fh)["jobs"]["validate"]["steps"]


def classify(step):
    """('uses', None), ('tool', (file, flags)), ('marker', row id), ('install', None) or ('unknown', run text)."""
    run = step.get("run")
    if run is None:
        return "uses", None
    rows = [row.strip() for row in run.splitlines() if row.strip() and not row.strip().startswith("#")]
    if len(rows) == 1:
        tool = TOOL_RE.fullmatch(rows[0])
        if tool:
            return "tool", ("tools/" + tool.group(1), tuple(tool.group(2).split()))
    for row in STEPS:
        if markers(row) and all(text in run for text in markers(row)):
            return "marker", row["id"]
    if any(text in run for text in INSTALLS):
        return "install", None
    return "unknown", run


def row_tool(step):
    return step["argv"][0], tuple(step["argv"][1:])


def fake(code, **more):
    return dict({"id": "fake%d" % code, "what": "", "argv": ["-c", "import sys; print('said'); sys.exit(%d)" % code]}, **more)


def silent(*_):
    pass


def write(root, rel, text, binary=False):
    path = os.path.join(root, *rel.split("/"))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if binary:
        with open(path, "wb") as fh:
            fh.write(text)
    else:
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)


class Table(unittest.TestCase):
    def test_every_row_is_well_formed(self):
        ids = [step["id"] for step in STEPS]
        self.assertEqual(len(ids), len(set(ids)), "a step id repeats")
        for step in STEPS:
            self.assertTrue(step.get("what"), step["id"])
            self.assertEqual(("argv" in step) + ("builtin" in step), 1, step["id"])
            if "builtin" in step:
                self.assertIn(step["builtin"], ci.BUILTINS)
                self.assertTrue(markers(step), "a built-in step names the command text build.yml runs it by")
            else:
                self.assertTrue(os.path.isfile(os.path.join(ROOT, step["argv"][0])), step["argv"][0])
            for need in step.get("needs", []):
                self.assertIn(need, ("lupa", "yaml", "jsonschema"))
            if step.get("alone"):
                self.assertTrue(str(step.get("why", "")).strip(), "an alone step says why: " + step["id"])
            self.assertNotIn("why", {k for k in step if not step.get("alone")}, "a why belongs to an alone step: " + step["id"])
            self.assertIsInstance(step.get("secs", 0), (int, float), step["id"])
            if not step.get("quick"):
                self.assertGreaterEqual(step.get("secs", 0), 5, "a step that took under 5 s is part of --quick: " + step["id"])

    def test_the_quick_steps_are_a_real_subset(self):
        quick = [step["id"] for step in STEPS if step.get("quick")]
        self.assertTrue(0 < len(quick) < len(STEPS))


class Parity(unittest.TestCase):
    """build.yml and the table name the same checks. A hand-kept copy of the list fell three steps behind CI."""

    def kinds(self):
        return [(classify(step), step) for step in validate_steps()]

    def test_build_yml_was_read(self):
        tools = [what for (kind, what), _ in self.kinds() if kind == "tool"]
        self.assertGreaterEqual(len(tools), 15, "the validate job no longer parses into tool steps")

    def test_every_step_of_the_validate_job_is_accounted_for(self):
        # A new inline step (a shell check, a tool run in another form) must get a row, or it has no local counterpart.
        for (kind, what), step in self.kinds():
            self.assertNotEqual(kind, "unknown", "build.yml step %r is not a tool row, holds no row's ci_marker, and is "
                                "not an install step. Add a row to tools/ci_steps.json." % step.get("name"))

    def test_every_ci_tool_step_is_a_row_and_every_row_is_in_ci(self):
        rows = {row_tool(step) for step in STEPS if "argv" in step and not markers(step)}
        in_ci = {what for (kind, what), _ in self.kinds() if kind == "tool"}
        self.assertEqual(sorted(in_ci - rows), [], "build.yml runs these, tools/ci_steps.json has no row")
        self.assertEqual(sorted(rows - in_ci), [], "tools/ci_steps.json has these rows, build.yml does not run them")

    def test_a_step_ci_runs_in_another_form_is_one_step_of_build_yml(self):
        seen = [what for (kind, what), _ in self.kinds() if kind == "marker"]
        marked = [step["id"] for step in STEPS if markers(step)]
        self.assertTrue(marked)
        self.assertEqual(sorted(seen), sorted(marked), "each row with a ci_marker matches exactly one build.yml step")

    def test_no_checked_step_is_switched_off(self):
        for (kind, what), step in self.kinds():
            if kind in ("tool", "marker"):
                self.assertNotIn("if", step, step.get("name"))
                self.assertNotIn("continue-on-error", step, step.get("name"))

    def test_classify_refuses_the_forms_that_hide_a_failure(self):
        self.assertEqual(classify({"run": "python3 -B tools/check_wrap.py"})[0], "tool")
        self.assertEqual(classify({"run": "python3 -B tools/kb_sim.py --check"}), ("tool", ("tools/kb_sim.py", ("--check",))))
        self.assertEqual(classify({"run": "python3 -B tools/check_wrap.py || true"})[0], "unknown")
        self.assertEqual(classify({"run": "# python3 -B tools/check_wrap.py\necho skipped"})[0], "unknown")
        self.assertEqual(classify({"run": "python3 tools/check_wrap.py src_new/triggers"})[0], "unknown")
        self.assertEqual(classify({"run": "cd tools && python3 -B check_wrap.py"})[0], "unknown")
        self.assertEqual(classify({"uses": "actions/checkout@v4"})[0], "uses")

    def test_the_changelog_heading_check_escapes_the_dots(self):
        # ${V_TXT//./\.} inside double quotes loses its backslash in bash; a bracket class does not.
        with open(WORKFLOW, encoding="utf-8") as fh:
            text = fh.read()
        self.assertIn("v${V_TXT//./[.]}[: ]", text)


class Inventory(unittest.TestCase):
    """A check that nothing runs prevents nothing: each one is a row, or says why it is not."""

    def candidates(self):
        rel = lambda path: os.path.relpath(path, ROOT).replace(os.sep, "/")  # noqa: E731
        plain = set(glob.glob(os.path.join(glob.escape(ROOT), "tools", "test_*.py")))
        plain |= set(glob.glob(os.path.join(glob.escape(ROOT), "tools", "check_*.py")))
        checkers = set()
        for path in glob.glob(os.path.join(glob.escape(ROOT), "tools", "*.py")):
            if os.path.basename(path).startswith("test_"):
                continue   # a test passes "--check" TO a tool; it does not have the mode
            with open(path, encoding="utf-8") as fh:
                if CHECK_LITERAL_RE.search(fh.read()):
                    checkers.add(path)
        return {rel(p) for p in plain}, {rel(p) for p in checkers}

    def test_the_scan_found_the_tools(self):
        plain, checkers = self.candidates()
        self.assertIn("tools/test_ci_local.py", plain)
        self.assertIn("tools/check_orphans.py", plain)
        self.assertIn("tools/kb_sim.py", checkers)
        self.assertIn("tools/kb_log_import.py", checkers)

    def test_every_test_and_check_is_a_row_or_has_a_reason(self):
        plain, checkers = self.candidates()
        rows = {step["argv"][0] for step in STEPS if "argv" in step}
        with_check = {step["argv"][0] for step in STEPS if "argv" in step and "--check" in step["argv"]}
        excused = TABLE["not_in_ci"]
        for path in sorted(plain):
            self.assertTrue(path in rows or path in excused, "%s is not a step and has no not_in_ci reason" % path)
        for path in sorted(checkers):
            self.assertTrue(path in with_check or path in excused, "%s has --check, but no step runs it" % path)

    def test_no_reason_is_stale_or_empty(self):
        rows = {step["argv"][0] for step in STEPS if "argv" in step}
        for path, why in TABLE["not_in_ci"].items():
            self.assertTrue(os.path.isfile(os.path.join(ROOT, path)), "%s is gone: remove its not_in_ci row" % path)
            self.assertNotIn(path, rows, "%s is a step now: remove its not_in_ci row" % path)
            self.assertGreater(len(why), 30, path)


class Verdicts(unittest.TestCase):
    def test_exit_codes_map_to_three_verdicts(self):
        self.assertEqual(ci.run_step(fake(0))[0], ci.PASS)
        self.assertEqual(ci.run_step(fake(1))[0], ci.FAIL)
        self.assertEqual(ci.run_step(fake(2))[0], ci.NOT_RUN)
        self.assertEqual(ci.run_step(fake(3))[0], ci.FAIL)

    def test_the_output_of_a_step_is_kept(self):
        verdict, line, output = ci.run_step(fake(1))
        self.assertIn("said", output)
        self.assertIn("exit 1", line)

    def test_a_missing_module_is_not_run_and_the_step_never_starts(self):
        verdict, line, _ = ci.run_step(fake(0, needs=["lupa"]), importable=lambda name: False)
        self.assertEqual(verdict, ci.NOT_RUN)
        self.assertIn("lupa", line)

    def test_a_builtin_that_raises_is_a_fail_of_that_step(self):
        with tempfile.TemporaryDirectory() as empty:
            verdict, line, _ = ci.run_step({"id": "version", "what": "", "builtin": "version"}, root=empty)
        self.assertEqual(verdict, ci.FAIL)

    def test_a_program_that_cannot_start_is_not_run(self):
        verdict, _, _ = ci.run_step(fake(0), python=os.path.join(ROOT, "no-such-python"))
        self.assertEqual(verdict, ci.NOT_RUN)

    def test_a_failure_does_not_stop_the_run(self):
        results = ci.run_all([(fake(1), None), (fake(0), None)], out=silent)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.FAIL, ci.PASS])

    def test_exit_status(self):
        def results(*verdicts, left_out=()):
            return [({"id": str(i)}, v, "", i in left_out) for i, v in enumerate(verdicts)]
        self.assertEqual(ci.exit_status(results(ci.PASS, ci.PASS)), 0)
        self.assertEqual(ci.exit_status(results(ci.PASS, ci.NOT_RUN)), 2)
        self.assertEqual(ci.exit_status(results(ci.NOT_RUN, ci.FAIL, ci.PASS)), 1)
        self.assertEqual(ci.exit_status(results(ci.PASS, ci.NOT_RUN, left_out={1})), 0, "a left-out step is not a fault")
        self.assertEqual(ci.exit_status(results(ci.NOT_RUN, left_out={0})), 2, "nothing ran")
        self.assertEqual(ci.exit_status([]), 2, "nothing ran")

    def test_only_a_full_clean_run_is_ready(self):
        self.assertTrue(ci.ready(ci.run_all(ci.select([fake(0), fake(0)]), out=silent)))
        self.assertFalse(ci.ready(ci.run_all(ci.select([fake(0), fake(2)]), out=silent)))
        self.assertFalse(ci.ready(ci.run_all(ci.select([fake(0), fake(1)]), out=silent)))
        quick = ci.run_all(ci.select([fake(0, quick=True), fake(0)], quick=True), out=silent)
        self.assertEqual(ci.exit_status(quick), 0)
        self.assertFalse(ci.ready(quick), "a quick run leaves steps out")
        self.assertFalse(ci.ready([]))

    def test_select(self):
        steps = [fake(0, id="a", quick=True), fake(0, id="b")]
        self.assertEqual([why for _, why in ci.select(steps)], [None, None])
        self.assertEqual([bool(why) for _, why in ci.select(steps, quick=True)], [False, True])
        self.assertEqual([bool(why) for _, why in ci.select(steps, only={"b"})], [True, False])


class Main(unittest.TestCase):
    """What a person and an `&&` chain see: the exit status and the "Ready to push" row of a whole run."""

    def run_main(self, steps, flags=(), dirty=()):
        state = None if dirty is None else list(dirty)
        with mock.patch.object(ci, "load_table", lambda: {"steps": steps, "not_in_ci": {}}), \
                mock.patch.object(ci, "tree_state", lambda root: state), \
                contextlib.redirect_stdout(io.StringIO()) as out:
            status = ci.main(["--no-remote"] + list(flags))
        said = out.getvalue()
        return status, [row for row in said.splitlines() if row.startswith("Ready to push")], said

    def test_a_full_clean_run_on_a_clean_tree_is_ready(self):
        status, verdict, _ = self.run_main([fake(0, id="a"), fake(0, id="b")])
        self.assertEqual(status, 0)
        self.assertEqual(verdict, ["Ready to push: YES"])

    def test_a_failure_is_exit_1_and_not_ready(self):
        status, verdict, said = self.run_main([fake(0, id="a"), fake(1, id="b")])
        self.assertEqual(status, 1)
        self.assertEqual(verdict, ["Ready to push: NO (a step failed)"])
        self.assertIn("1 PASS, 1 FAIL, 0 NOT RUN", said)

    def test_a_step_that_could_not_run_is_exit_2_and_not_ready(self):
        status, verdict, _ = self.run_main([fake(0, id="a"), fake(2, id="b")])
        self.assertEqual(status, 2)
        self.assertEqual(verdict, ["Ready to push: NO (a step could not run)"])

    def test_uncommitted_or_untracked_files_are_not_yet_ready(self):
        # The run reads the files on disk; the push carries the commit. A new file left untracked passed here and failed on main.
        status, verdict, said = self.run_main([fake(0, id="a")], dirty=[" M src_new/x.lua", "?? tools/test_new.py"])
        self.assertEqual(status, 0, "the steps passed: a chain that commits next must go on")
        self.assertEqual(len(verdict), 1)
        self.assertTrue(verdict[0].startswith("Ready to push: NOT YET"), verdict)
        self.assertIn("2 differ from HEAD", verdict[0])
        self.assertIn("?? tools/test_new.py", said)

    def test_an_unreadable_git_state_is_not_ready(self):
        status, verdict, _ = self.run_main([fake(0, id="a")], dirty=None)
        self.assertEqual(status, 0)
        self.assertTrue(verdict[0].startswith("Ready to push: NO (every step passed, but git"), verdict)

    def test_quick_runs_the_quick_steps_only_and_is_never_ready(self):
        status, verdict, said = self.run_main([fake(0, id="fast", quick=True), fake(1, id="slow")], flags=["--quick"])
        self.assertEqual(status, 0)
        self.assertEqual(verdict, ["Ready to push: NO (this was not a full run)"])
        self.assertIn("Left out: slow", said)
        self.assertNotIn("FAIL     slow", said)

    def test_only_runs_the_named_steps(self):
        status, verdict, said = self.run_main([fake(1, id="a"), fake(0, id="b")], flags=["--only", "b"])
        self.assertEqual(status, 0)
        self.assertIn("PASS     b", said)
        self.assertIn("Left out: a", said)
        self.assertEqual(verdict, ["Ready to push: NO (this was not a full run)"])

    def test_an_unknown_step_name_is_refused(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            status = ci.main(["--only", "no-such-step"])
        self.assertEqual(status, 2)
        self.assertIn("no step named", out.getvalue())

    def test_a_broken_table_is_not_run_not_a_traceback(self):
        def broken():
            raise ValueError("bad json")
        with mock.patch.object(ci, "load_table", broken), contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(ci.main(["--no-remote"]), 2)
        self.assertIn("NOT RUN", out.getvalue())

    def test_list_names_every_step(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(ci.main(["--list"]), 0)
        for step in STEPS:
            self.assertIn(step["id"], out.getvalue())


class Builtins(unittest.TestCase):
    def version_tree(self, root, txt="1.2.3", mfile="1.2.3", yaml_v=("1.2.3",), heading="## 2026-01-01 - v1.2.3: a title"):
        write(root, "version.txt", txt + "\n")
        write(root, "muddler_project/mfile", '{"version": "%s"}' % mfile)
        write(root, "src_new/scripts/_groups.yaml", "".join('script: "ataxiaVersion = \\"%s\\"\\t--x"\n' % v for v in yaml_v))
        write(root, "CHANGELOG.md", "# Changelog\n\n%s\n\n- text\n" % heading)

    def test_version(self):
        with tempfile.TemporaryDirectory() as root:
            self.version_tree(root)
            self.assertEqual(ci.version(root)[0], ci.PASS)
            self.version_tree(root, mfile="1.2.2")
            self.assertEqual(ci.version(root)[0], ci.FAIL)
            self.version_tree(root, yaml_v=("1.2.4",))
            self.assertEqual(ci.version(root)[0], ci.FAIL)
            self.version_tree(root, yaml_v=("1.2.3", "1.2.3"))
            self.assertEqual(ci.version(root)[0], ci.FAIL, "two assignments fail CI's comparison, so they fail here")
            self.version_tree(root, yaml_v=("1.2.3", "9.9.9"))
            self.assertEqual(ci.version(root)[0], ci.FAIL)
            self.version_tree(root, heading="## 2026-01-01 - v1.2.2: the release before")
            verdict, line = ci.version(root)
            self.assertEqual(verdict, ci.FAIL)
            self.assertIn("CHANGELOG.md has no heading", line)
            self.version_tree(root, heading="## 2026-01-01 - v1.2.30: a longer number is another version")
            self.assertEqual(ci.version(root)[0], ci.FAIL)
            self.version_tree(root, heading="## 2026-01-01 - v1x2x3: a dot is a dot")
            self.assertEqual(ci.version(root)[0], ci.FAIL)

    def test_the_real_tree_has_one_version_and_its_heading(self):
        verdict, line = ci.version(ROOT)
        self.assertEqual(verdict, ci.PASS, line)

    def test_lua_syntax(self):
        self.assertTrue(ci.can_import("lupa"), "lupa with Lua 5.1 is missing for %s" % sys.executable)
        with tempfile.TemporaryDirectory(prefix="ci [x] ") as root:   # a '[' in the path must not hide the files
            self.assertEqual(ci.lua_syntax(root)[0], ci.NOT_RUN, "no file is not a pass")
            write(root, "src_new/a/001_Good.lua", "--[[mudlet\ntype: script\n]]--\nlocal x = 1\nreturn x\n")
            self.assertEqual(ci.lua_syntax(root), (ci.PASS, "1 files"))
            write(root, "src_new/a/002_Bad.lua", "local x = = 1\n")
            verdict, line = ci.lua_syntax(root)
            self.assertEqual(verdict, ci.FAIL)
            self.assertIn("src_new/a/002_Bad.lua:1", line)
            # goto is a keyword from Lua 5.2 on; in 5.1 it is a plain name. This proves which Lua compiled it.
            write(root, "src_new/a/002_Bad.lua", "local goto = 1\nreturn goto\n")
            self.assertEqual(ci.lua_syntax(root)[0], ci.PASS)
            # A file in a dot-folder: CI's `find` reads it, so this does.
            write(root, "src_new/.hid/003_Bad.lua", "local = 1\n")
            self.assertEqual(ci.lua_syntax(root)[0], ci.FAIL)

    def test_lua_syntax_reads_bytes_as_luac_does(self):
        # luac5.1 runs in the C locale: a byte above 127 is never a letter. In the user's locale 0xE9 would be one.
        with tempfile.TemporaryDirectory() as root:
            write(root, "src_new/a/001_Latin.lua", b"local x = \xe9\n", binary=True)
            verdict, line = ci.lua_syntax(root)
            self.assertEqual(verdict, ci.FAIL, line)
            self.assertIn("src_new/a/001_Latin.lua:1", line)
        with tempfile.TemporaryDirectory() as root:
            write(root, "src_new/a/001_Bom.lua", b"\xef\xbb\xbflocal x = 1\n", binary=True)
            write(root, "src_new/a/002_Quote.lua", "local x = \u201chi\u201d\n")
            verdict, line = ci.lua_syntax(root)
            self.assertEqual(verdict, ci.FAIL, line)
            self.assertIn("2 of 2 files", line, "the scan goes on after a message with a raw byte")
            self.assertIn("001_Bom.lua:1", line)
            self.assertIn("002_Quote.lua:1", line)

    def test_yaml(self):
        self.assertTrue(ci.can_import("yaml"), "pyyaml is missing for %s" % sys.executable)
        with tempfile.TemporaryDirectory(prefix="ci [x] ") as root:
            self.assertEqual(ci.yaml_files(root)[0], ci.NOT_RUN, "no file is not a pass")
            write(root, "src_new/scripts/_groups.yaml", "groups:\n- name: a\n")
            self.assertEqual(ci.yaml_files(root)[0], ci.PASS)
            write(root, "src_new/triggers/_groups.yaml", "groups:\n- name: [unclosed\n")
            self.assertEqual(ci.yaml_files(root)[0], ci.FAIL)


class Header(unittest.TestCase):
    LISTING = "\n".join(["aaa\trefs/tags/v4.7.99", "bbb\trefs/tags/v4.7.500", "ccc\trefs/tags/v4.7.500^{}",
                         "ddd\trefs/tags/dmap-v9.9.9", "eee\trefs/tags/v4.7.100"])

    def test_version_key(self):
        self.assertEqual(ci.version_key("v4.7.500"), (4, 7, 500))
        self.assertEqual(ci.version_key("4.7.99\n"), (4, 7, 99))
        self.assertLess(ci.version_key("4.7.99"), ci.version_key("4.7.100"))
        self.assertIsNone(ci.version_key("dmap-v1.0"))
        self.assertIsNone(ci.version_key(""))

    def test_top_tag_reads_ls_remote(self):
        self.assertEqual(ci.top_tag(self.LISTING), "v4.7.500")
        self.assertIsNone(ci.top_tag(""))
        self.assertIsNone(ci.top_tag(None))

    def test_tag_commit_prefers_the_peeled_row(self):
        self.assertEqual(ci.tag_commit(self.LISTING, "v4.7.500"), "ccc", "an annotated tag names its commit on the ^{} row")
        self.assertEqual(ci.tag_commit(self.LISTING, "v4.7.99"), "aaa")
        self.assertIsNone(ci.tag_commit(self.LISTING, "v9.9.9"))

    def test_version_notes(self):
        self.assertEqual(ci.version_notes("4.7.500", "v4.7.500", "4.7.500", True, True), [])
        self.assertEqual(ci.version_notes("4.7.500", None, None), [], "an unread remote is not a warning")
        self.assertEqual(ci.version_notes("4.7.500", "v4.7.500", "4.7.500"), [], "nothing known about the commits: no warning")
        self.assertEqual(len(ci.version_notes("4.7.499", "v4.7.500", "4.7.500")), 2)
        self.assertIn("tag v4.7.500", ci.version_notes("4.7.499", "v4.7.500", None)[0])
        self.assertEqual(len(ci.version_notes("", "v1.0", None)), 1)

    def test_the_same_number_on_another_commit_is_a_warning(self):
        # Two sessions bumped to the same number; the other one tagged first.
        notes = ci.version_notes("4.7.501", "v4.7.501", "4.7.500", tag_in_tree=False, main_in_tree=True)
        self.assertEqual(len(notes), 1)
        self.assertIn("that number is taken", notes[0])
        self.assertEqual(ci.version_notes("4.7.501", "v4.7.501", "4.7.501", tag_in_tree=True, main_in_tree=True), [])

    def test_a_main_that_moved_is_a_note(self):
        notes = ci.version_notes("4.7.500", "v4.7.500", "4.7.500", tag_in_tree=True, main_in_tree=False)
        self.assertEqual(len(notes), 1)
        self.assertTrue(notes[0].startswith("NOTE: origin/main"))

    def test_tree_state_and_the_ready_row(self):
        with mock.patch.object(ci, "git", lambda root, *args, **kw: " M a.lua\n?? b.py"):
            self.assertEqual(ci.tree_state("x"), [" M a.lua", "?? b.py"])
        with mock.patch.object(ci, "git", lambda root, *args, **kw: ""):
            self.assertEqual(ci.tree_state("x"), [])
        with mock.patch.object(ci, "git", lambda root, *args, **kw: None):
            self.assertIsNone(ci.tree_state("x"))

    def test_push_hook_line(self):
        self.assertTrue(ci.push_hook_line(".githooks", True).startswith("ACTIVE"))
        self.assertTrue(ci.push_hook_line(".githooks/", True).startswith("ACTIVE"))
        self.assertIn("core.hooksPath", ci.push_hook_line(None, True))
        self.assertIn("core.hooksPath", ci.push_hook_line(".git/hooks", True))
        self.assertIn("no .githooks/pre-push", ci.push_hook_line(".githooks", False))

    def test_git_run_keeps_its_time_limit(self):
        status, text = ci.git_run(ROOT, "rev-parse", "--git-dir")
        self.assertEqual(status, 0)
        self.assertTrue(text.strip())
        self.assertEqual(ci.git_run(ROOT, "no-such-git-command")[0] in (0, None), False)
        self.assertEqual(ci.git_run(os.path.join(ROOT, "no-such-folder"), "status")[0] in (0,), False)


class LuaRunner(unittest.TestCase):
    """src_new/tests/test_runner.lua: zero test files is exit 2, never "All tests passed!" (2026-11-13)."""

    GOOD = 'describe("x", function() it("holds", function() expect(1).toBe(1) end) end)\n'
    BAD = 'describe("x", function() it("breaks", function() expect(1).toBe(2) end) end)\n'

    def run_in(self, files, force_shim=False):
        with tempfile.TemporaryDirectory() as root:
            tests = os.path.join(root, "src_new", "tests")
            os.makedirs(tests)
            for name in ("test_runner.lua", "mock_mudlet.lua"):   # the runner requires the mock before it lists files
                shutil.copy(os.path.join(ROOT, "src_new", "tests", name), tests)
            for name, text in files.items():
                write(root, "src_new/tests/" + name, text)
            lua51 = shutil.which("lua5.1")
            if lua51 and not force_shim:
                command = [lua51, "src_new/tests/test_runner.lua"]     # what CI's unit step runs
            else:
                self.assertTrue(ci.can_import("lupa"), "lupa with Lua 5.1 is missing for %s" % sys.executable)
                code = ("import sys; sys.path.insert(0, %r); import run_lua_tests as r; "
                        "r.make_runtime(force_shim=%r).execute('dofile(\"src_new/tests/test_runner.lua\")')" % (HERE, force_shim))
                command = [sys.executable, "-B", "-c", code]
            done = subprocess.run(command, cwd=root, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  encoding="utf-8", errors="replace")
        return done.returncode, done.stdout

    def test_zero_test_files_is_not_run(self):
        status, said = self.run_in({})
        self.assertEqual(status, 2, said)
        self.assertIn("NO TESTS FOUND", said)
        self.assertNotIn("All tests passed", said)

    def test_one_passing_file_passes(self):
        status, said = self.run_in({"test_one.lua": self.GOOD})
        self.assertEqual(status, 0, said)
        self.assertIn("All tests passed!", said)
        self.assertIn("Passed: 1  Failed: 0", said)

    def test_one_failing_file_fails(self):
        status, said = self.run_in({"test_one.lua": self.GOOD, "test_two.lua": self.BAD})
        self.assertEqual(status, 1, said)
        self.assertNotIn("All tests passed", said)

    LEAKY = 'send = function() end\n' + GOOD
    TIDY = 'local real = send\nsend = function() end\n' + GOOD + 'send = real\n'

    def test_a_global_left_replaced_is_reported_and_does_not_fail_yet(self):
        status, said = self.run_in({"test_one.lua": self.LEAKY, "test_two.lua": self.GOOD})
        self.assertEqual(status, 0, said)
        self.assertIn("(report-only): 1 ===", said)
        self.assertRegex(said, r"LEAK \S*test_one\.lua: send")
        self.assertNotIn("test_two.lua: send", said, "the leak is charged to the file that made it, once")

    def test_a_global_put_back_is_not_a_leak(self):
        status, said = self.run_in({"test_one.lua": self.TIDY})
        self.assertEqual(status, 0, said)
        self.assertNotIn("LEAK", said)

    def test_the_python_backed_popen_lists_the_files(self):
        # The lupa wheels for Linux and macOS have no io.popen; run_lua_tests.py then supplies this one.
        status, said = self.run_in({"test_one.lua": self.GOOD, "test_two.lua": self.GOOD}, force_shim=True)
        self.assertEqual(status, 0, said)
        self.assertIn("Passed: 2  Failed: 0", said)
        status, said = self.run_in({}, force_shim=True)
        self.assertEqual(status, 2, said)

    def test_the_python_backed_popen_reads_a_command(self):
        import run_lua_tests
        lua = run_lua_tests.make_runtime(force_shim=True)
        read = lua.eval('function() local h = io.popen("echo shim-works") local s = h:read("*a") h:close() return s end')
        self.assertIn("shim-works", read())

    def test_each_run_has_its_own_temp_folder_and_deletes_it(self):
        # Two runs at once wrote the same file names into one folder and failed each other (2026-12-15).
        probe = ('describe("probe", function() it("writes", function()\n'
                 '  local d = os.getenv("TEMP")\n'
                 '  local f = assert(io.open(d .. "/probe.txt", "w")); f:write("x"); f:close()\n'
                 '  print("FOLDER=" .. d)\n'
                 'end) end)\n')
        folders = []
        with tempfile.TemporaryDirectory() as root:
            write(root, "test_probe.lua", probe)
            for _ in range(2):
                done = subprocess.run([sys.executable, "-B", os.path.join(HERE, "run_lua_tests.py"), os.path.join(root, "test_probe.lua")],
                                      stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")
                self.assertEqual(done.returncode, 0, done.stdout)
                folders.append(re.search(r"FOLDER=(.*)", done.stdout).group(1).strip())
        self.assertNotEqual(folders[0], folders[1])
        for folder in folders:
            self.assertNotEqual(os.path.normcase(folder), os.path.normcase(tempfile.gettempdir()))
            self.assertFalse(os.path.exists(folder), folder)


# A fake step that sleeps and writes "start|end <time>" to its own file in a folder: the times show which steps overlapped.
# One file for each step: two processes that append to one file lose lines on Windows.
SPY = ("import os, sys, time\n"
       "log, name, pause, code = sys.argv[1], sys.argv[2], float(sys.argv[3]), int(sys.argv[4])\n"
       "def note(what):\n"
       "    with open(os.path.join(log, name), 'a') as fh:\n"
       "        fh.write('%s %.4f\\n' % (what, time.time()))\n"
       "note('start')\n"
       "time.sleep(pause)\n"
       "note('end')\n"
       "sys.exit(code)\n")


def spy(log, name, pause=0.4, code=0, **more):
    return dict({"id": name, "what": "", "argv": ["-c", SPY, log, name, str(pause), str(code)]}, **more)


def spans(log):
    """{step id: (start, end)} from the folder of spy steps."""
    found = {}
    for name in os.listdir(log):
        with open(os.path.join(log, name), encoding="utf-8") as fh:
            t = dict(row.split() for row in fh)
        found[name] = (float(t["start"]), float(t["end"]))
    return found


def overlap(a, b):
    return a[0] < b[1] and b[0] < a[1]


class Parallel(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="ci-par-")
        self.addCleanup(shutil.rmtree, self.dir, True)
        self.log = os.path.join(self.dir, "spy")
        os.mkdir(self.log)

    def run_rows(self, steps, jobs, **more):
        rows = []
        results = ci.run_all([(step, None) for step in steps], out=rows.append, jobs=jobs, beat=0, **more)
        return results, rows

    def test_rows_come_out_in_table_order_whatever_finishes_first(self):
        steps = [spy(self.log, "slow", 1.0), spy(self.log, "mid", 0.5), spy(self.log, "fast", 0.0)]
        results, rows = self.run_rows(steps, 3)
        self.assertEqual([row.split()[1] for row in rows], ["slow", "mid", "fast"])
        self.assertEqual([step["id"] for step, _, _, _ in results], ["slow", "mid", "fast"])
        spent = spans(self.log)
        self.assertLess(spent["fast"][1], spent["slow"][1], "the fast step finished before the slow one: its row was held")

    def test_steps_really_run_at_the_same_time_with_jobs_and_one_after_another_without(self):
        steps = [spy(self.log, "a", 0.6), spy(self.log, "b", 0.6)]
        self.run_rows(steps, 2)
        spent = spans(self.log)
        self.assertTrue(overlap(spent["a"], spent["b"]), "--jobs 2 ran two steps beside each other")
        shutil.rmtree(self.log)
        os.mkdir(self.log)
        self.run_rows(steps, 1)
        spent = spans(self.log)
        self.assertFalse(overlap(spent["a"], spent["b"]), "--jobs 1 runs one step after another")
        self.assertLessEqual(spent["a"][1], spent["b"][0] + 0.01)

    def test_a_failure_beside_passing_steps_is_a_fail_row_and_stops_nothing(self):
        steps = [spy(self.log, "ok1", 0.2), spy(self.log, "bad", 0.1, code=1), spy(self.log, "nr", 0.1, code=2), spy(self.log, "ok2", 0.0)]
        results, rows = self.run_rows(steps, 4)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.PASS, ci.FAIL, ci.NOT_RUN, ci.PASS])
        self.assertEqual([row.split()[0] for row in rows if not row.startswith(" ")], ["PASS", "FAIL", "NOT", "PASS"])
        self.assertEqual(ci.exit_status(results), 1)

    def test_alone_never_overlaps_another_step(self):
        steps = [spy(self.log, "p%d" % n, 0.5) for n in range(4)]
        steps.insert(2, spy(self.log, "solo1", 0.5, alone=True, why="test"))
        steps.append(spy(self.log, "solo2", 0.5, alone=True, why="test"))
        results, _ = self.run_rows(steps, 4)
        self.assertTrue(all(verdict == ci.PASS for _, verdict, _, _ in results))
        spent = spans(self.log)
        for solo in ("solo1", "solo2"):
            for name, span in spent.items():
                if name != solo:
                    self.assertFalse(overlap(spent[solo], span), "%s ran beside %s" % (solo, name))
        self.assertTrue(any(overlap(spent["p%d" % a], spent["p%d" % b]) for a in range(4) for b in range(a)), "the others do run together")

    def test_a_step_that_hangs_is_killed_and_is_a_fail(self):
        steps = [spy(self.log, "hang", 60, timeout=1), spy(self.log, "ok", 0.0)]
        began = time.time()
        results, rows = self.run_rows(steps, 2)
        self.assertLess(time.time() - began, 30)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.FAIL, ci.PASS])
        self.assertIn("timed out", rows[0])
        self.assertEqual(ci.CHILDREN, set())

    def test_a_step_that_is_killed_is_a_fail(self):
        kill = {"id": "killed", "what": "", "argv": ["-c", "import os, signal, sys\nos._exit(137)"]}
        results, rows = self.run_rows([kill, spy(self.log, "ok", 0.0)], 2)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.FAIL, ci.PASS])
        self.assertIn("exit 137", rows[0])

    def test_a_runner_that_raises_on_a_step_gives_a_fail_row_not_silence(self):
        real = ci.run_step

        def flaky(step, *args, **kw):
            if step["id"] == "boom":
                raise RuntimeError("the runner broke")
            return real(step, *args, **kw)

        with mock.patch.object(ci, "run_step", flaky):
            results, rows = self.run_rows([spy(self.log, "a", 0.0), spy(self.log, "boom", 0.0), spy(self.log, "c", 0.0)], 3)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.PASS, ci.FAIL, ci.PASS])
        self.assertTrue(any("the runner broke" in row for row in rows))

    def test_a_worker_that_dies_leaves_a_fail_row_and_the_rows_after_it(self):
        real = ci.run_one

        def dying(step, *args, **kw):
            if step["id"] == "dead":
                raise SystemExit   # ends a worker thread without a word
            return real(step, *args, **kw)

        steps = [spy(self.log, "a", 0.0), spy(self.log, "dead", 0.0), spy(self.log, "c", 0.0), spy(self.log, "d", 0.0)]
        rows = []
        with mock.patch.object(ci, "run_one", dying):
            results = ci.run_all([(step, None) for step in steps], out=rows.append, jobs=2, beat=0)
        self.assertEqual([verdict for _, verdict, _, _ in results], [ci.PASS, ci.FAIL, ci.PASS, ci.PASS])
        self.assertEqual([row.split()[1] for row in rows], ["a", "dead", "c", "d"])
        self.assertIn("lost", rows[1])

    def test_every_row_of_the_table_runs_exactly_once(self):
        seen = []
        lock = threading.Lock()

        def record(step, *args, **kw):
            with lock:
                seen.append(step["id"])
            return ci.PASS, "ok", ""

        for jobs in (1, 8):
            seen.clear()
            with mock.patch.object(ci, "run_step", record):
                results = ci.run_all(ci.select(STEPS), out=silent, jobs=jobs, beat=0)
            self.assertEqual(sorted(seen), sorted(step["id"] for step in STEPS), "jobs %d" % jobs)
            self.assertEqual([step["id"] for step, _, _, _ in results], [step["id"] for step in STEPS])

    def test_built_in_steps_run_in_the_main_thread_one_at_a_time(self):
        where = []
        lock = threading.Lock()

        def record(step, *args, **kw):
            with lock:
                where.append((step["id"], threading.current_thread() is threading.main_thread(), "builtin" in step))
            time.sleep(0.05)
            return ci.PASS, "ok", ""

        steps = [spy(self.log, "x", 0.0), {"id": "b1", "what": "", "builtin": "version"}, spy(self.log, "y", 0.0),
                 {"id": "b2", "what": "", "builtin": "yaml"}]
        with mock.patch.object(ci, "run_step", record):
            ci.run_all([(step, None) for step in steps], out=silent, jobs=4, beat=0)
        for name, in_main, builtin in where:
            if builtin:
                self.assertTrue(in_main, name + " is a built-in step and ran in a worker")
            else:
                self.assertFalse(in_main, name + " ran in the main thread")

    def test_the_slowest_steps_start_first(self):
        began = []
        lock = threading.Lock()

        def record(step, *args, **kw):
            with lock:
                began.append(step["id"])
            time.sleep(0.2)
            return ci.PASS, "ok", ""

        steps = [dict(spy(self.log, "s%d" % n), secs=secs) for n, secs in enumerate((1, 50, 3, 40, 2))]
        with mock.patch.object(ci, "run_step", record):
            ci.run_all([(step, None) for step in steps], out=silent, jobs=2, beat=0)
        self.assertEqual(set(began[:2]), {"s1", "s3"})

    def test_left_out_steps_keep_their_place_and_print_no_row(self):
        steps = [spy(self.log, "a", 0.0), spy(self.log, "b", 0.0), spy(self.log, "c", 0.0)]
        rows = []
        results = ci.run_all(ci.select(steps, only={"c"}), out=rows.append, jobs=3, beat=0)
        self.assertEqual([(step["id"], left) for step, _, _, left in results], [("a", True), ("b", True), ("c", False)])
        self.assertEqual(len(rows), 1)

    def test_a_stopped_run_stops_its_children(self):
        steps = [spy(self.log, "w%d" % n, 60) for n in range(3)]
        beating = os.path.join(self.dir, "beat")
        loop = {"id": "loop", "what": "", "argv": ["-c", "import time, sys\nwhile True:\n    open(sys.argv[1], 'w').write(str(time.time()))\n    time.sleep(0.05)\n", beating]}
        got = {}

        def go():
            try:
                with mock.patch.dict(ci.BUILTINS, {"ctrlc": self.ctrl_c}):
                    ci.run_all([(step, None) for step in steps + [loop, {"id": "ctrlc", "what": "", "builtin": "ctrlc"}]], out=silent, jobs=4, beat=0)
            except KeyboardInterrupt:
                got["stopped"] = True

        self.started = threading.Event()
        runner = threading.Thread(target=go)
        runner.start()
        runner.join(60)
        self.assertFalse(runner.is_alive(), "run_all did not return after the interrupt")
        self.assertTrue(got.get("stopped"))
        time.sleep(0.5)
        self.assertEqual(ci.CHILDREN, set())
        before = os.path.getmtime(beating)
        time.sleep(0.5)
        self.assertEqual(os.path.getmtime(beating), before, "the looping step still ran after the interrupt")

    def ctrl_c(self, root):
        # wait until the workers have started their children, then act as the Ctrl-C of the person
        for _ in range(200):
            with ci.CHILDREN_LOCK:
                if len(ci.CHILDREN) >= 4:
                    break
            time.sleep(0.05)
        time.sleep(0.3)
        raise KeyboardInterrupt


class ParallelMain(unittest.TestCase):
    def run_main(self, steps, flags=()):
        with mock.patch.object(ci, "load_table", lambda: {"steps": steps, "not_in_ci": {}}), \
                mock.patch.object(ci, "tree_state", lambda root: []), \
                contextlib.redirect_stdout(io.StringIO()) as out:
            status = ci.main(["--no-remote"] + list(flags))
        return status, out.getvalue()

    def test_jobs_gives_the_same_rows_exit_status_and_ready_line_as_one_job(self):
        steps = [fake(0, id="a"), fake(1, id="b"), fake(0, id="c")]
        one = self.run_main(steps, ["--jobs", "1"])
        many = self.run_main(steps, ["--jobs", "3"])
        self.assertEqual(one[0], many[0])
        self.assertEqual(one[0], 1)

        def verdict_rows(text):
            return [re.sub(r"\s+[\d.]+s\s", " ", row) for row in text.splitlines() if row.split(" ")[0] in ("PASS", "FAIL", "NOT") or row.startswith(("Ready", "Left out"))]
        self.assertEqual(verdict_rows(one[1]), verdict_rows(many[1]))

    def test_the_sum_line_says_the_wall_time_and_the_jobs(self):
        status, text = self.run_main([fake(0, id="a"), fake(0, id="b")], ["--jobs", "2"])
        self.assertEqual(status, 0)
        self.assertRegex(text, r"2 PASS, 0 FAIL, 0 NOT RUN in \d+ s wall time \(--jobs 2;")
        self.assertIn("Ready to push: YES", text)

    def test_the_finish_line_is_printed_when_the_steps_pass_and_when_one_fails(self):
        for steps, status in (([fake(0, id="a")], 0), ([fake(1, id="a")], 1)):
            with mock.patch.object(ci, "live_line", lambda: "live checks: 7 open (cap 130), 0 added since the merge base, 0 closed"):
                got, text = self.run_main(steps, ["--jobs", "1"])
            self.assertEqual(got, status)
            self.assertIn("live checks: 7 open (cap 130)", text.splitlines()[-2], "the row sits with the Review row, before the closing note")

    def test_a_fault_in_the_count_does_not_end_the_run(self):
        import live_proof
        with mock.patch.object(live_proof, "count_line", side_effect=RuntimeError("boom")):
            self.assertTrue(ci.live_line().startswith("live checks: UNKNOWN (boom"))

    def test_a_bad_jobs_value_is_refused(self):
        with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            self.run_main([fake(0)], ["--jobs", "0"])

    def test_the_default_is_at_most_eight_and_half_the_cores(self):
        with mock.patch.object(os, "cpu_count", lambda: 32):
            self.assertEqual(ci.jobs_default(), 8)
        with mock.patch.object(os, "cpu_count", lambda: 8):
            self.assertEqual(ci.jobs_default(), 4)
        with mock.patch.object(os, "cpu_count", lambda: 1):
            self.assertEqual(ci.jobs_default(), 1)
        with mock.patch.object(os, "cpu_count", lambda: None):
            self.assertEqual(ci.jobs_default(), 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
