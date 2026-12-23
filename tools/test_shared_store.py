"""The shared store (tools/shared_store.py): what goes to OneDrive, and how the other computer reads it.

Run: python -B tools/test_shared_store.py

Every folder is a temporary one, given through the tool's environment variables: no real data is read or written.
"""
import contextlib
import gzip
import io
import json
import os
import shutil
import sqlite3
import sys
import tempfile
import time
import unittest
from unittest import mock

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shared_store as ss

ENV = ("LEVI_SHARE", "OneDrive", "COMPUTERNAME", "LEVI_TASKS", "CLAUDE_PROJECTS_DIR", "LOCALAPPDATA", "LEVI_WADES", "LEVI_TASKS_NOW")
START = ss.tl.PROJECT_FOLDER
HEAD = "# LEVI wade record | version 4.7.682 | started 2026-12-14 23:59:58 | epoch 1.000 | part 1\n"
RECORD = HEAD + "23:59:58.250 V bal=1\n# stopped: the wade ended | 1 rows\n"
NAME = "2026-12-14_235958_Serpent.log"
BROKEN = gzip.compress(b"x", mtime=0)[:10] + b"\xff" * 20     # gzip.decompress raises zlib.error


def task(ident, title, state="open"):
    return json.dumps({"ev": "task", "id": ident, "title": title, "p": 2, "state": state, "next": "go", "at": "2026-12-20T00:00:00Z"}) + "\n"


class Store(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp(prefix="sharedstore_")
        self.was = {k: os.environ.get(k) for k in ENV}
        for k in ENV:
            os.environ.pop(k, None)
        self.use("LAPTOP")
        os.environ["LEVI_SHARE"] = self.store = os.path.join(self.dir, "store")

    def use(self, name):
        """The folders of one computer."""
        here = os.path.join(self.dir, name)
        os.environ.update(COMPUTERNAME=name, LEVI_TASKS=os.path.join(here, "tasks"), LOCALAPPDATA=os.path.join(here, "local"),
                          CLAUDE_PROJECTS_DIR=os.path.join(here, "projects"), LEVI_WADES=os.path.join(here, "wades"))
        self.ledger = os.path.join(here, "tasks", "ledger.jsonl")
        self.notes = os.path.join(here, "projects", START, "memory")
        self.client = os.path.join(here, "local", "LEVI", "wades-raw", "Prof")
        self.stored = os.path.join(here, "wades", "raw")
        self.shared = os.path.join(here, "local", "LEVI", "wades-shared")

    def tearDown(self):
        for k, v in self.was.items():
            os.environ.pop(k, None)
            if v is not None:
                os.environ[k] = v
        shutil.rmtree(self.dir, ignore_errors=True)

    def put(self, path, data):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data.encode("utf-8") if isinstance(data, str) else data)
        return path

    def fill(self):
        self.put(self.ledger, task("T1", "first one"))
        self.put(os.path.join(self.notes, "MEMORY.md"), "note\n")
        self.put(os.path.join(self.client, NAME), RECORD)

    def run_tool(self, *argv):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            try:
                code = ss.main(list(argv))
            except SystemExit as e:
                code = e.code
        out = out.getvalue()
        out.encode("ascii")
        return code, out

    def mine(self, rel="", name="LAPTOP"):
        return os.path.join(self.store, name, rel)

    def bytes_of(self, path):
        with open(path, "rb") as f:
            return f.read()

    def tree(self, folder):
        return sorted(ss.files_in(folder))

    def test_push_layout_and_deterministic_gzip(self):
        self.fill()
        self.put(os.path.join(os.path.dirname(os.path.dirname(self.notes)), START + "-LEVI-Achaea", "memory", "x.md"), "x\n")
        code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.tree(self.mine()), ["manifest.json", "memory/LEVI-Achaea/x.md", "memory/MEMORY.md", "tasks/ledger.jsonl",
                                                  "wades-raw/Prof/%s.gz" % NAME])
        gz = self.bytes_of(self.mine("wades-raw/Prof/%s.gz" % NAME))
        self.assertEqual(gz[4:8], b"\0\0\0\0")
        self.assertEqual(gzip.decompress(gz), RECORD.encode())

    def test_an_open_record_stays_home(self):
        self.fill()
        self.put(os.path.join(self.client, "2026-12-15_000000_Serpent.log"), HEAD + "00:00:00.000 V x\n")
        out = self.run_tool("push")[1]
        self.assertIn("still written", out)
        self.assertEqual(os.listdir(self.mine("wades-raw/Prof")), [NAME + ".gz"])

    def test_the_wade_store_goes_too_and_a_moved_record_keeps_its_path(self):
        self.fill()
        self.put(os.path.join(self.stored, "2026-12-13_000000_Serpent.log.gz"), gzip.compress(RECORD.encode(), mtime=0))
        self.run_tool("push")
        self.assertTrue(os.path.isfile(self.mine("wades-raw/stored/2026-12-13_000000_Serpent.log.gz")))
        self.put(os.path.join(self.stored, NAME + ".gz"), ss.pack(RECORD.encode()))       # the timer's move
        os.remove(os.path.join(self.client, NAME))
        out = self.run_tool("push")[1]
        self.assertIn("0 written", out)
        self.assertNotIn("gone here", out)
        self.assertFalse(os.path.exists(self.mine("wades-raw/stored/%s.gz" % NAME)))

    def test_unchanged_is_not_written_again_and_a_broken_manifest_costs_only_time(self):
        self.fill()
        self.run_tool("push")
        with mock.patch.object(ss.os, "replace", side_effect=os.replace) as replace:
            self.assertIn("0 written, 3 unchanged", self.run_tool("push")[1])
            self.assertEqual([os.path.basename(c.args[1]) for c in replace.call_args_list], ["manifest.json"])
        self.put(self.mine("manifest.json"), "{broken")
        self.assertIn("3 written", self.run_tool("push")[1])
        os.remove(self.mine("manifest.json"))
        self.assertEqual(self.run_tool("push")[0], 0)

    def test_a_copy_damaged_in_the_store_is_written_again(self):
        self.fill()
        self.run_tool("push")
        self.put(self.mine("memory/MEMORY.md"), "")
        self.assertIn("1 written", self.run_tool("push")[1])

    def test_temporary_name_then_replace(self):
        self.fill()
        with mock.patch.object(ss.os, "replace", side_effect=OSError("busy")):
            code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("NOT written", out)
        self.assertEqual([n for _, _, names in os.walk(self.mine()) for n in names], [])    # a raw walk: files_in hides .tmp

    def test_missing_sources_are_lines(self):
        code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        for word in ("no task ledger", "no memory notes", "no closed wade record"):
            self.assertIn(word, out)

    def test_a_torn_last_line_never_goes(self):
        self.fill()
        self.put(self.ledger, task("T1", "a") + '{"ev":"task","id":"T2"')
        self.run_tool("push")
        self.assertEqual(self.bytes_of(self.mine("tasks/ledger.jsonl")), task("T1", "a").encode())

    def test_nothing_is_deleted_and_a_gone_source_is_told(self):
        self.fill()
        self.run_tool("push")
        os.remove(os.path.join(self.notes, "MEMORY.md"))
        os.remove(self.ledger)
        out = self.run_tool("push")[1]
        self.assertIn("gone here, kept in the store: 2", out)
        self.assertTrue(os.path.isfile(self.mine("memory/MEMORY.md")))
        self.assertTrue(os.path.isfile(self.mine("tasks/ledger.jsonl")))

    def test_one_writer_for_each_folder(self):
        self.fill()
        self.run_tool("push")
        before = {r: self.bytes_of(p) for r, p in ss.files_in(self.mine()).items()}
        self.use("DESKTOP")
        self.fill()
        self.put(self.ledger, task("T9", "desk"))
        self.run_tool("push")
        self.assertEqual(before, {r: self.bytes_of(p) for r, p in ss.files_in(self.mine()).items()})
        self.assertIn(b"T9", self.bytes_of(self.mine("tasks/ledger.jsonl", "DESKTOP")))

    def test_status_and_not_pushed(self):
        self.fill()
        self.put(self.ledger, task("T1", "a") + task("T2", "b", "done"))
        self.assertIn("not pushed yet: 3", self.run_tool("status")[1])
        self.run_tool("push")
        out = self.run_tool("status")[1]
        self.assertIn("LAPTOP (this one): pushed 2", out)
        self.assertIn("3 files, 1 open tasks", out)
        self.assertIn("not pushed yet: 0", out)

    def test_status_reports_conflict_copies(self):
        self.fill()
        self.put(os.path.join(self.notes, "about-LAPTOP.md"), "a real note, no original beside it\n")
        self.run_tool("push")
        self.assertNotIn("conflict", self.run_tool("status")[1])
        self.put(self.mine("memory/MEMORY-LAPTOP.md"), "copy\n")
        self.put(self.mine("tasks/ledger-laptop-2.jsonl"), "copy\n")
        out = self.run_tool("status")[1]
        self.assertIn("conflict copies in our folder: 2", out)
        self.assertIn("memory/MEMORY-LAPTOP.md", out)

    def test_tasks_of_the_other_computers_only_and_read_only(self):
        self.use("DESKTOP")
        self.put(self.ledger, task("T5", "desk work") + task("T6", "finished", "done"))
        self.run_tool("push")
        self.use("LAPTOP")
        self.put(self.ledger, task("T1", "lap work"))
        self.run_tool("push")
        copy = self.mine("tasks/ledger.jsonl", "DESKTOP")
        before = (self.bytes_of(copy), self.tree(self.mine(name="DESKTOP")))
        code, out = self.run_tool("tasks")
        self.assertEqual(code, 0, out)
        self.assertIn("T5", out)
        self.assertNotIn("T6", out)
        self.assertNotIn("lap work", out)
        self.assertIn("desk work", self.run_tool("tasks", "desktop")[1])
        self.assertEqual(self.run_tool("tasks", "NOPE")[0], 1)
        self.assertEqual(before, (self.bytes_of(copy), self.tree(self.mine(name="DESKTOP"))))

    def test_get_wades(self):
        self.use("DESKTOP")
        self.fill()
        self.run_tool("push")
        self.use("LAPTOP")
        self.fill()
        self.run_tool("push")
        code, out = self.run_tool("get", "wades", "--dry-run")
        self.assertIn("would write", out)
        self.assertFalse(os.path.exists(self.shared))
        self.assertIn("1 written", self.run_tool("get", "wades")[1])
        self.assertEqual(self.tree(self.shared), ["DESKTOP/Prof/" + NAME])
        self.assertEqual(self.bytes_of(os.path.join(self.shared, "DESKTOP", "Prof", NAME)), RECORD.encode())
        self.assertEqual(os.listdir(self.client), [NAME])
        self.assertIn("0 written, 1 unchanged", self.run_tool("get", "wades")[1])

    def test_dry_run_push_writes_nothing(self):
        self.fill()
        code, out = self.run_tool("push", "--dry-run")
        self.assertEqual(code, 0, out)
        self.assertIn("would write tasks/ledger.jsonl", out)
        self.assertFalse(os.path.exists(self.store))

    def test_where_the_store_is(self):
        del os.environ["LEVI_SHARE"]
        code, out = self.run_tool("push")
        self.assertEqual(code, 1)
        self.assertIn("OneDrive", out)
        os.environ["OneDrive"] = os.path.join(self.dir, "od")
        self.fill()
        code, out = self.run_tool("push")                       # signed out or moved: nothing is made, nothing is "pushed"
        self.assertEqual(code, 1, out)
        self.assertIn("is not there", out)
        self.assertFalse(os.path.exists(os.environ["OneDrive"]))
        os.makedirs(os.environ["OneDrive"])
        self.assertEqual(self.run_tool("push")[0], 0)
        self.assertTrue(os.path.isfile(os.path.join(self.dir, "od", "LEVI", "LAPTOP", "manifest.json")))

    def test_never_inside_a_git_tree(self):
        self.fill()
        os.makedirs(os.path.join(self.dir, "repo", ".git"))
        os.environ["LEVI_SHARE"] = os.path.join(self.dir, "repo", "share")
        for argv in (("push",), ("status",), ("tasks",), ("get", "wades")):
            code, out = self.run_tool(*argv)
            self.assertEqual(code, 1, out)
            self.assertIn("git work tree", out)
        self.assertFalse(os.path.exists(os.environ["LEVI_SHARE"]))

    def test_a_big_file_is_skipped(self):
        self.fill()
        self.put(os.path.join(self.notes, "big.md"), "x" * 5000)
        with mock.patch.object(ss, "BIG", 4000):
            code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertIn("over 100 MB: memory/big.md", out)
        self.assertFalse(os.path.exists(self.mine("memory/big.md")))
        self.assertEqual(ss.BIG, 100 * 1024 ** 2)

    def refuse(self, *ends):
        """ss.read fails for the files with these names."""
        real = ss.read

        def fake(path):
            if path.endswith(ends):
                raise PermissionError(13, "Permission denied")
            return real(path)
        return mock.patch.object(ss, "read", side_effect=fake)

    def both_computers(self):
        self.use("DESKTOP")
        self.fill()
        self.run_tool("push")
        self.use("LAPTOP")

    def replaced(self):
        return [r for r in self.tree(self.mine()) if r.startswith("tasks/ledger-replaced-")]

    def test_a_damaged_stored_record_does_not_stop_push_or_status(self):
        self.fill()
        self.put(os.path.join(self.stored, NAME + ".gz"), BROKEN)
        for argv in (("push",), ("status",)):
            code, out = self.run_tool(*argv)
            self.assertEqual(code, 0, out)
            self.assertIn("does not read as gzip", out)
        self.assertEqual(gzip.decompress(self.bytes_of(self.mine("wades-raw/Prof/%s.gz" % NAME))), RECORD.encode())

    def test_a_damaged_stored_record_never_goes_over_a_good_copy(self):
        path = self.put(os.path.join(self.stored, NAME + ".gz"), ss.pack(RECORD.encode()))
        self.run_tool("push")
        self.put(path, BROKEN)
        code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertEqual(self.bytes_of(self.mine("wades-raw/stored/%s.gz" % NAME)), ss.pack(RECORD.encode()))

    def test_get_goes_past_a_damaged_record_and_says_exit_1(self):
        self.both_computers()
        self.put(self.mine("wades-raw/Prof/2026-12-01_000000_Serpent.log.gz", "DESKTOP"), BROKEN)
        code, out = self.run_tool("get", "wades")
        self.assertEqual(code, 1, out)
        self.assertIn("not taken", out)
        self.assertIn("1 written, 0 unchanged, 1 failed", out)
        self.assertEqual(self.tree(self.shared), ["DESKTOP/Prof/" + NAME])

    def test_get_leaves_conflict_copies_out(self):
        self.both_computers()
        self.put(self.mine("wades-raw/Prof/2026-12-14_235958_Serpent-LAPTOP.log.gz", "DESKTOP"), ss.pack(b"copy"))
        self.assertIn("1 written", self.run_tool("get", "wades")[1])
        self.assertEqual(self.tree(self.shared), ["DESKTOP/Prof/" + NAME])

    def test_get_never_writes_inside_a_git_tree(self):
        self.both_computers()
        os.makedirs(os.path.join(os.environ["LOCALAPPDATA"], ".git"))
        code, out = self.run_tool("get", "wades")
        self.assertEqual(code, 1, out)
        self.assertIn("git work tree", out)
        self.assertFalse(os.path.exists(self.shared))

    def test_a_git_tree_in_our_folder(self):
        os.makedirs(self.mine(".git"))
        self.fill()
        code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("git work tree", out)

    def test_a_lost_ledger_and_an_emptied_note_do_not_take_the_good_copy(self):
        self.fill()
        self.run_tool("push")
        self.put(self.ledger, task("T1", "first one") + task("T3", "more"))     # a continuation: no second copy
        self.run_tool("push")
        self.assertEqual(self.replaced(), [])
        old = self.bytes_of(self.mine("tasks/ledger.jsonl"))
        self.put(self.ledger, task("T2", "new ledger"))
        self.put(os.path.join(self.notes, "MEMORY.md"), "")
        code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertIn("is kept as tasks/ledger-replaced-", out)
        self.assertIn("skipped, empty here but not in the store: memory/MEMORY.md", out)
        self.assertEqual(self.bytes_of(self.mine(self.replaced()[0])), old)
        self.assertEqual(self.bytes_of(self.mine("memory/MEMORY.md")), b"note\n")
        out = self.run_tool("push")[1]
        self.assertNotIn("gone here", out)
        self.assertEqual(len(self.replaced()), 1)

    def test_the_old_ledger_that_cannot_be_saved_is_not_written_over(self):
        self.fill()
        self.run_tool("push")
        self.put(self.ledger, task("T2", "new ledger"))
        with self.refuse(os.path.join("LAPTOP", "tasks", "ledger.jsonl")):
            code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn(b"first one", self.bytes_of(self.mine("tasks/ledger.jsonl")))

    def test_a_source_that_cannot_be_read_is_a_failure_and_not_gone(self):
        self.fill()
        self.run_tool("push")
        self.put(self.ledger, task("T1", "first one") + task("T2", "b"))
        self.put(os.path.join(self.client, NAME), RECORD + "# stopped: again\n")
        with self.refuse("ledger.jsonl", "MEMORY.md", NAME):
            code, out = self.run_tool("push")
            status = self.run_tool("status")[1]
        self.assertEqual(code, 1, out)
        for rel in ("tasks/ledger.jsonl", "memory/MEMORY.md", "wades-raw/Prof/%s.gz" % NAME):
            self.assertIn("not read: %s" % rel, out)
        self.assertIn("3 failed", out)
        self.assertNotIn("gone here", out)
        for word in ("no task ledger", "no memory notes", "no closed wade record"):   # there, only not read
            self.assertNotIn(word, out)
        self.assertIn("not pushed yet: 3", status)

    def test_a_record_whose_head_cannot_be_read_is_told(self):
        self.fill()
        with mock.patch.object(ss.wr, "is_record", side_effect=PermissionError(13, "Permission denied")):
            code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("not read: wades-raw/Prof", out)

    def test_a_pushed_record_that_is_written_again_is_not_gone(self):
        self.fill()
        self.run_tool("push")
        self.put(os.path.join(self.client, NAME), HEAD)
        out = self.run_tool("push")[1]
        self.assertIn("still written", out)
        self.assertNotIn("gone here", out)

    def test_a_note_edited_to_the_same_length_goes_again(self):
        self.fill()
        self.run_tool("push")
        self.put(os.path.join(self.notes, "MEMORY.md"), "vote\n")
        self.assertIn("1 written", self.run_tool("push")[1])
        self.assertEqual(self.bytes_of(self.mine("memory/MEMORY.md")), b"vote\n")

    def test_an_unchanged_record_is_not_read_again(self):
        self.fill()
        self.put(os.path.join(self.stored, "2026-12-13_000000_Serpent.log.gz"), ss.pack(RECORD.encode()))
        self.run_tool("push")
        with self.refuse(".log", ".log.gz"):
            for argv in (("push",), ("status",)):
                code, out = self.run_tool(*argv)
                self.assertEqual(code, 0, out)
                self.assertNotIn("not read", out)

    def test_in_both_places_the_longer_one_goes(self):
        longer = RECORD + "more\n"
        self.fill()
        self.put(os.path.join(self.stored, NAME + ".gz"), ss.pack(longer.encode()))
        self.run_tool("push")
        target = self.mine("wades-raw/Prof/%s.gz" % NAME)
        self.assertEqual(gzip.decompress(self.bytes_of(target)), longer.encode())
        self.put(os.path.join(self.client, NAME), longer + "and more\n# stopped: x\n")
        self.run_tool("push")
        self.assertIn(b"and more", gzip.decompress(self.bytes_of(target)))
        self.assertFalse(os.path.exists(self.mine("wades-raw/stored/%s.gz" % NAME)))

    def test_one_name_in_two_profiles(self):
        self.fill()
        other = HEAD + "other\n# stopped: y\n"
        self.put(os.path.join(os.path.dirname(self.client), "Second", NAME), other)
        self.put(os.path.join(self.stored, NAME + ".gz"), ss.pack((other + "tail\n").encode()))
        self.run_tool("push")
        for profile, text in (("Prof", RECORD), ("Second", other + "tail\n")):
            self.assertEqual(gzip.decompress(self.bytes_of(self.mine("wades-raw/%s/%s.gz" % (profile, NAME)))), text.encode())
        os.remove(os.path.join(self.client, NAME))                  # both client files gone: which copy is the stored one?
        os.remove(os.path.join(os.path.dirname(self.client), "Second", NAME))
        self.run_tool("push")                                       # it gets its own path, and overwrites neither
        self.assertEqual(gzip.decompress(self.bytes_of(self.mine("wades-raw/Prof/%s.gz" % NAME))), RECORD.encode())
        self.assertTrue(os.path.isfile(self.mine("wades-raw/stored/%s.gz" % NAME)))

    def test_only_records_with_a_record_name_and_head_go(self):
        self.fill()
        self.put(os.path.join(self.client, "notes.log"), RECORD)
        self.put(os.path.join(self.client, "2026-12-15_000000_Serpent.log"), "not a record\n# stopped: x\n")
        self.put(os.path.join(self.stored, "other.log.gz"), ss.pack(RECORD.encode()))
        self.run_tool("push")
        self.assertEqual([r for r in self.tree(self.mine()) if r.startswith("wades-raw/")], ["wades-raw/Prof/%s.gz" % NAME])

    def test_a_computer_with_no_usable_name(self):
        os.environ["COMPUTERNAME"] = "../up"
        code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("no usable name", out)
        self.assertFalse(os.path.exists(self.store))

    def test_a_file_is_synced_to_disk(self):
        self.fill()
        with mock.patch.object(ss.os, "fsync") as fsync:
            self.run_tool("push")
        self.assertEqual(fsync.call_count, 4)

    def test_a_busy_store_file_is_tried_again(self):
        self.fill()
        real, calls = os.replace, []

        def busy(src, dst):
            calls.append(dst)
            if len(calls) < 3:
                raise PermissionError(13, "Access is denied")
            return real(src, dst)
        with mock.patch.object(ss.os, "replace", side_effect=busy), mock.patch.object(ss, "RETRY_WAIT", 0):
            code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)

    def test_one_push_at_a_time(self):
        self.fill()
        with ss.tl.Lock(ss.lock_dir()), mock.patch.object(ss, "LOCK_WAIT", 0.05):
            code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("another push", out)
        self.assertFalse(os.path.exists(self.store))

    def test_a_real_note_is_not_a_conflict_copy(self):
        self.fill()
        for name in ("about.md", "about-LAPTOP.md"):
            self.put(os.path.join(self.notes, name), name)
        self.run_tool("push")
        self.assertNotIn("conflict", self.run_tool("status")[1])

    def test_a_ledger_that_is_not_read_whole_is_exit_1(self):
        self.both_computers()
        copy = self.mine("tasks/ledger.jsonl", "DESKTOP")
        self.put(copy, task("T5", "desk") + "{half\n")
        code, out = self.run_tool("tasks")
        self.assertEqual(code, 1, out)
        self.assertIn("1 broken lines", out)
        self.assertIn("T5", out)
        with mock.patch.object(ss.tl, "replay", side_effect=KeyError("p")):
            code, out = self.run_tool("tasks")
        self.assertEqual(code, 1, out)
        self.assertIn("ledger not read (KeyError)", out)

    def test_status_names_a_leftover_temporary_file(self):
        self.fill()
        self.run_tool("push")
        self.put(self.mine("memory/MEMORY.md.tmp123"), "half")
        self.assertIn("temporary files of a stopped push", self.run_tool("status")[1])

    # ------------------------------------------------------------------------------------------- databases and analysis

    def db(self, path, *values):
        """A database with the table t; the rows are committed."""
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with contextlib.closing(sqlite3.connect(path)) as c, c:
            c.execute("create table if not exists t(v)")
            c.executemany("insert into t values(?)", [(v,) for v in values])
        return path

    def rows(self, path):
        with contextlib.closing(sqlite3.connect(path)) as c:
            return [r[0] for r in c.execute("select v from t order by v")]

    def stored_rows(self, name, computer="LAPTOP"):
        out = os.path.join(self.dir, "unpacked.db")
        self.put(out, gzip.decompress(self.bytes_of(self.mine("db/%s.gz" % name, computer))))
        return self.rows(out)

    def wades(self, name):
        return os.path.join(os.environ["LEVI_WADES"], name)

    def levi(self, *parts):
        return os.path.join(os.environ["LOCALAPPDATA"], "LEVI", *parts)

    def test_databases_of_both_folders_and_wades_wins(self):
        self.db(self.wades("wades.db"), "w")
        self.db(self.levi("db", "wades.db"), "other")
        self.db(self.levi("db", "chat.db"), "c")
        self.db(os.path.join(os.environ["LEVI_WADES"], "deeper", "no.db"), "n")
        code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertEqual([r for r in self.tree(self.mine()) if r.startswith("db/")], ["db/chat.db.gz", "db/wades.db.gz"])
        self.assertIn("two databases named wades.db: the one in .wades is taken", out)
        self.assertEqual(self.stored_rows("wades.db"), ["w"])

    def test_a_database_that_is_written_to_gives_its_committed_rows(self):
        path = self.wades("live.db")
        os.makedirs(os.environ["LEVI_WADES"])
        with contextlib.closing(sqlite3.connect(path, isolation_level=None)) as writer:
            writer.execute("pragma journal_mode=wal")
            writer.execute("pragma wal_autocheckpoint=0")
            writer.execute("create table t(v)")
            writer.execute("insert into t values('committed')")
            writer.execute("begin immediate")
            writer.execute("insert into t values('open')")
            code, out = self.run_tool("push")
            self.assertEqual(code, 0, out)
            self.assertEqual(self.stored_rows("live.db"), ["committed"])
            writer.execute("commit")
            before = os.stat(path)
            writer.execute("insert into t values('later')")          # it goes into the -wal: the file itself stays as it was
            self.assertEqual((before.st_size, before.st_mtime_ns), (os.stat(path).st_size, os.stat(path).st_mtime_ns))
            self.assertIn("1 written", self.run_tool("push")[1])
            self.assertEqual(self.stored_rows("live.db"), ["committed", "later", "open"])
            self.assertIn("0 written, 1 unchanged", self.run_tool("push")[1])

    def test_a_locked_or_broken_database_leaves_the_good_copy(self):
        path = self.db(self.wades("a.db"), "good")
        self.run_tool("push")
        good = self.bytes_of(self.mine("db/a.db.gz"))
        self.db(path, "more")
        with contextlib.closing(sqlite3.connect(path, isolation_level=None)) as holder, mock.patch.object(ss, "BUSY_WAIT", 0.2):
            holder.execute("begin exclusive")
            code, out = self.run_tool("push")
        self.assertEqual(code, 1, out)
        self.assertIn("not read: db/a.db.gz", out)
        self.assertNotIn("gone here", out)
        self.assertEqual(self.bytes_of(self.mine("db/a.db.gz")), good)
        for broken in (b"not a database at all " * 100, b""):
            self.put(path, broken)
            code, out = self.run_tool("push")
            self.assertEqual(code, 1, out)
            self.assertIn("not read: db/a.db.gz", out)
            self.assertEqual(self.bytes_of(self.mine("db/a.db.gz")), good)

    def test_an_unchanged_database_is_not_copied_or_written_again(self):
        self.db(self.wades("a.db"), "x")
        self.run_tool("push")
        with mock.patch.object(ss, "snapshot", side_effect=AssertionError("read again")):
            code, out = self.run_tool("push")
            self.assertEqual(code, 0, out)
            self.assertIn("0 written, 1 unchanged", out)
            self.assertIn("not pushed yet: 0", self.run_tool("status")[1])
        os.utime(self.wades("a.db"), ns=(1, 1))                      # touched, the same bytes
        self.assertIn("0 written, 1 unchanged", self.run_tool("push")[1])
        self.assertIn("copied 2", self.run_tool("status")[1])

    def test_a_database_over_a_limit_is_skipped(self):
        self.db(self.wades("a.db"), "x")
        with mock.patch.object(ss, "DB_BIG", 100):
            self.assertIn("over 1 GB: db/a.db.gz", self.run_tool("push")[1])
        with mock.patch.object(ss, "BIG", 50):
            code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertIn("over 100 MB packed: db/a.db.gz", out)
        self.assertFalse(os.path.exists(self.mine("db/a.db.gz")))

    def test_status_shows_the_databases_and_reads_an_old_manifest(self):
        self.db(self.wades("a.db"), "x")
        self.run_tool("push")
        self.assertRegex(self.run_tool("status")[1], r"  a\.db: 0\.0 MB \(0\.0 MB packed\), copied 2\d\d\d-")
        data = json.loads(self.bytes_of(self.mine("manifest.json")))
        for row in data["files"].values():
            row.pop("at", None)
            row.pop("raw", None)
        self.put(self.mine("manifest.json"), json.dumps(data))
        out = self.run_tool("status")[1]
        self.assertIn("  a.db: ? MB", out)
        self.assertIn("copied %s" % data["pushed"], out)

    def test_analysis_files_and_what_stays_home(self):
        keep = ["reports/a.html", "reports/sub/b.MD", "analysis/c.jsonl", "analysis/deep/er/d.sql"]
        stay = ["reports/pic.png", "reports/.hidden.txt", "analysis/.git/x.txt"]
        secret = ["reports/api_token.txt", "reports/Secrets.json", "analysis/my-password.md", "analysis/.env",
                  "analysis/server.pem", "analysis/id.key", "analysis/credentials/plain.txt"]
        for rel in keep + stay + secret:
            self.put(self.levi(*rel.split("/")), "CONTENT-" + rel)
        code, out = self.run_tool("push")
        self.assertEqual(code, 0, out)
        self.assertEqual([r for r in self.tree(self.mine()) if r != "manifest.json"], sorted(keep))
        for rel in secret[:-1]:
            self.assertIn("looks like a credential: %s" % rel, out)
        self.assertIn("looks like a credential: analysis/credentials/", out)
        self.assertNotIn("CONTENT-", out)
        self.assertIn("0 written, 4 unchanged", self.run_tool("push")[1])
        with mock.patch.object(ss, "BIG", 4):
            self.assertIn("over 100 MB: reports/a.html", self.run_tool("push")[1])

    def desktop(self):
        self.use("DESKTOP")
        self.db(self.wades("a.db"), "desk")
        self.put(self.levi("reports", "sub", "r.html"), "<p>desk</p>")
        self.put(self.levi("analysis", "n.md"), "n")
        self.put(os.path.join(self.client, NAME), RECORD)
        self.run_tool("push")
        self.use("LAPTOP")
        self.db(self.wades("a.db"), "mine")
        return self.levi("shared", "DESKTOP")

    def test_get_databases_and_analysis(self):
        there = self.desktop()
        code, out = self.run_tool("get", "all", "--dry-run")
        self.assertEqual(code, 0, out)
        self.assertFalse(os.path.exists(self.levi("shared")))
        self.assertFalse(os.path.exists(self.shared))
        code, out = self.run_tool("get", "all")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.tree(there), ["analysis/n.md", "db/a.db", "reports/sub/r.html"])
        self.assertEqual(self.tree(self.shared), ["DESKTOP/Prof/" + NAME])
        self.assertEqual(self.rows(os.path.join(there, "db", "a.db")), ["desk"])
        self.assertEqual(self.rows(self.wades("a.db")), ["mine"])
        for what, count in (("db", 1), ("analysis", 2)):
            self.assertIn("0 written, %d unchanged" % count, self.run_tool("get", what)[1])
        self.put(os.path.join(there, "db", "a.db-wal"), "left by a reader that wrote")
        self.assertIn("1 written", self.run_tool("get", "db")[1])
        self.assertEqual(self.tree(os.path.join(there, "db")), ["a.db"])

    def test_get_keeps_the_good_database_and_leaves_conflict_copies(self):
        there = self.desktop()
        self.run_tool("get", "db")
        good = self.bytes_of(os.path.join(there, "db", "a.db"))
        self.put(self.mine("db/a-LAPTOP.db.gz", "DESKTOP"), ss.pack(b"copy"))
        self.assertEqual(self.run_tool("get", "db")[0], 0)
        for bad, word in ((ss.pack(b"not a database " * 100), "not a good database"), (BROKEN, "not taken")):
            self.put(self.mine("db/a.db.gz", "DESKTOP"), bad)
            code, out = self.run_tool("get", "db")
            self.assertEqual(code, 1, out)
            self.assertIn(word, out)
            self.assertEqual(self.bytes_of(os.path.join(there, "db", "a.db")), good)
            self.assertEqual([n for _, _, names in os.walk(there) for n in names], ["a.db"])

    def test_get_refuses_a_path_that_leaves_the_destination(self):
        self.desktop()
        source = self.put(os.path.join(self.dir, "payload.gz"), ss.pack(RECORD.encode()))
        outside = os.path.join(self.dir, "out").replace("\\", "/")
        for what, rel in (("db", "db/../../../x.db.gz"), ("db", "db/%s.db.gz" % outside), ("analysis", "reports/../../x.txt"),
                          ("analysis", "analysis//abs.txt"), ("analysis", "reports/C:x.txt"), ("wades", "wades-raw/../../x.log.gz")):
            with mock.patch.object(ss, "files_in", return_value={rel: source}), mock.patch.object(ss, "write") as write:
                code, out = self.run_tool("get", what)
            self.assertEqual(code, 1, (rel, out))
            self.assertIn("leaves the destination", out)
            write.assert_not_called()

    def test_get_takes_only_what_is_shared_and_no_git_tree(self):
        there = self.desktop()
        for rel in ("reports/.git/hooks.sh", "reports/token.txt", "reports/x.exe"):
            self.put(self.mine(rel, "DESKTOP"), "x")
        code, out = self.run_tool("get", "analysis")
        self.assertEqual(code, 0, out)
        self.assertEqual(self.tree(there), ["analysis/n.md", "reports/sub/r.html"])
        os.makedirs(os.path.join(os.environ["LOCALAPPDATA"], ".git"))
        for what in ("db", "analysis", "all"):
            code, out = self.run_tool("get", what)
            self.assertEqual(code, 1, out)
            self.assertIn("git work tree", out)

    def test_usage(self):
        self.assertEqual(self.run_tool()[0], 2)
        self.assertEqual(self.run_tool("get", "other")[0], 2)


if __name__ == "__main__":
    unittest.main()
