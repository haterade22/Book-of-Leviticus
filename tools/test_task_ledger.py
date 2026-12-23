"""Tests for tools/task_ledger.py: temporary folders only, no network, none of his real data.

    python -B tools/test_task_ledger.py

Every transcript here is built from the shapes of the real rows (checked on 2026-12-18); no message text of his is in this file.
A secret is built at run time so that tools/check_secrets.py has no literal to flag.
"""
import contextlib
import io
import json
import os
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import task_ledger as tl  # noqa: E402

SCRIPT = os.path.join(HERE, "task_ledger.py")
SESSION = "11111111-aaaa-bbbb-cccc-000000000001"
ANS = "answer: given in the chat"
OTHER = "22222222-aaaa-bbbb-cccc-000000000002"
ENV_KEYS = ("LEVI_TASKS", "LEVI_TASKS_BACKUP", "CLAUDE_PROJECTS_DIR", "LEVI_TASKS_VIEW", "LEVI_TASKS_REPO",
            "LEVI_TASKS_SETTINGS", "LEVI_TASKS_NOW")


def ts(minute, hour=10, day=18):
    return "2026-12-%02dT%02d:%02d:00.000Z" % (day, hour, minute)


# ----------------------------------------------------------------------------------------------------- the row shapes

def user_human(session, uuid, text, minute, images=0, **more):
    content = [{"type": "text", "text": text}] + [{"type": "image", "source": {"type": "base64"}}] * images
    row = {"type": "user", "uuid": uuid, "sessionId": session, "timestamp": ts(minute), "isSidechain": False,
           "origin": {"kind": "human"}, "turnOrigin": "human", "message": {"role": "user", "content": content}}
    row.update(more)
    return row


def att_human(session, uuid, text, minute):
    return {"type": "attachment", "uuid": uuid, "sessionId": session, "timestamp": ts(minute), "isSidechain": False,
            "attachment": {"type": "queued_command", "origin": {"kind": "human"}, "source_uuid": "s" + uuid,
                           "prompt": [{"type": "text", "text": text}]}}


def att_notification(session, uuid, task_id, status, minute):
    body = "<task-notification>\n<task-id>%s</task-id>\n<status>%s</status>\n</task-notification>" % (task_id, status)
    return {"type": "attachment", "uuid": uuid, "sessionId": session, "timestamp": ts(minute), "isSidechain": False,
            "attachment": {"type": "queued_command", "origin": {"kind": "task-notification"}, "prompt": body}}


def qop(session, op, content, minute, reason=None):
    row = {"type": "queue-operation", "operation": op, "sessionId": session, "timestamp": ts(minute)}
    if content is not None:
        row["content"] = content
    if reason:
        row["reason"] = reason
    return row


def assistant(session, minute, blocks=None, second=0):
    when = ts(minute).replace(":00.000Z", ":%02d.000Z" % second)
    return {"type": "assistant", "uuid": "a%d%d" % (minute, second), "sessionId": session, "timestamp": when,
            "message": {"role": "assistant", "content": blocks or [{"type": "text", "text": "ok"}]}}


class Env(unittest.TestCase):
    def setUp(self):
        self.saved = {k: os.environ.get(k) for k in ENV_KEYS}
        self.tmp = tempfile.mkdtemp(prefix="ledger-test-")
        self.data = os.path.join(self.tmp, "data")
        self.backup = os.path.join(self.tmp, "backup")
        self.projects = os.path.join(self.tmp, "projects")
        self.project = os.path.join(self.projects, tl.PROJECT_FOLDER)
        self.repo = os.path.join(self.tmp, "repo")
        os.makedirs(self.project)
        os.makedirs(self.repo)
        self.memory = os.path.join(self.project, "memory")
        os.makedirs(self.memory)
        os.environ.update(LEVI_TASKS=self.data, LEVI_TASKS_BACKUP=self.backup, CLAUDE_PROJECTS_DIR=self.projects,
                          LEVI_TASKS_VIEW=os.path.join(self.memory, "open-tasks.md"), LEVI_TASKS_REPO=self.repo,
                          LEVI_TASKS_SETTINGS=os.path.join(self.tmp, "settings.json"), LEVI_TASKS_NOW="2026-12-18T18:00:00Z")

    def tearDown(self):
        for key, value in self.saved.items():
            if value is None:
                os.environ.pop(key, None)
            else:
                os.environ[key] = value
        def writable(func, path, _exc):                       # git objects are read-only on Windows: make them deletable
            os.chmod(path, 0o700)
            func(path)
        shutil.rmtree(self.tmp, onerror=writable)

    # transcripts
    def transcript(self, session=SESSION, folder=None):
        return os.path.join(folder or self.project, session + ".jsonl")

    def write(self, rows, session=SESSION, folder=None, mode="w"):
        with open(self.transcript(session, folder), mode, encoding="utf-8", newline="\n") as fh:
            for row in rows:
                fh.write(json.dumps(row, separators=(",", ":")) + "\n")

    def append_raw(self, text, session=SESSION):
        with open(self.transcript(session), "a", encoding="utf-8", newline="\n") as fh:
            fh.write(text)

    # the tool
    def sync(self, **kw):
        return tl.sync(**kw)

    def msgs(self):
        return tl.replay().msgs

    def cli(self, *words, stdin=None, env=None):
        full = dict(os.environ, **(env or {}))
        done = subprocess.run([sys.executable, "-B", SCRIPT] + list(words), input=stdin, capture_output=True, encoding="utf-8",
                              env=full, timeout=120)
        return done.returncode, done.stdout + done.stderr

    def call(self, *words):
        """Run a command in this process: (exit code, output)."""
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            code = tl.main(list(words))
        return code, buf.getvalue()

    def hook(self, name, payload):
        buf = io.StringIO()
        code = tl.run_hook(name, payload, buf)
        return code, buf.getvalue()

    def git_repo(self):
        """A repo with a commit on origin/main, a commit that is not, and a CHANGELOG.md. Returns (merged sha, unmerged sha)."""
        def g(*a):
            done = subprocess.run(["git", "-C", self.repo] + list(a), capture_output=True, encoding="utf-8", timeout=60)
            self.assertEqual(done.returncode, 0, done.stderr)
            return done.stdout.strip()
        g("init", "-q", "-b", "main")
        g("config", "user.email", "t@example.invalid")
        g("config", "user.name", "t")
        with open(os.path.join(self.repo, "CHANGELOG.md"), "w") as fh:
            fh.write("# Changelog\n\n## 2026-12-18 - v9.9.9: a test release\n\ntext\n")
        g("add", "CHANGELOG.md")
        g("commit", "-q", "-m", "one")
        merged = g("rev-parse", "HEAD")
        g("update-ref", "refs/remotes/origin/main", merged)
        with open(os.path.join(self.repo, "later.txt"), "w") as fh:
            fh.write("x")
        g("add", "later.txt")
        g("commit", "-q", "-m", "two")
        return merged, g("rev-parse", "HEAD")


class Shapes(Env):
    def test_every_shape_of_his_is_one_row(self):
        self.write([
            user_human(SESSION, "u1", "first typed message", 1),
            user_human(SESSION, "u2", "with a picture", 2, images=2),
            qop(SESSION, "enqueue", "typed while it worked", 3),
            att_human(SESSION, "u3", "typed while it worked", 3),
            qop(SESSION, "remove", "typed while it worked", 4, reason="absorbed_mid_turn"),
            user_human(SESSION, "u4", "", 5, images=1),
        ])
        result = self.sync()
        msgs = self.msgs()
        self.assertEqual(result["new"], 4)
        self.assertEqual(sorted(m["src"] for m in msgs.values()), ["queued", "user", "user", "user"])
        self.assertEqual(sorted(m["images"] for m in msgs.values()), [0, 0, 1, 2])
        self.assertEqual([m["id"] for m in msgs.values()], ["M1", "M2", "M3", "M4"])

    def test_queued_and_delivered_copies_are_one_row(self):
        text = "one message seen three times"
        self.write([qop(SESSION, "enqueue", text, 1), att_human(SESSION, "u1", text, 1),
                    qop(SESSION, "remove", text, 2, reason="absorbed_mid_turn"),
                    qop(SESSION, "dequeue", None, 2)])
        self.sync()
        self.assertEqual(len(self.msgs()), 1)

    def test_what_is_not_his_is_not_counted(self):
        timer_prompt = "the cron prompt text"
        rows = [
            user_human(SESSION, "p1", "from a peer", 1, origin={"kind": "peer"}, turnOrigin="peer"),
            user_human(SESSION, "p2", "a peer that says human", 1, origin={"kind": "peer", "note": "human"}, turnOrigin="peer"),
            {"type": "user", "uuid": "n1", "sessionId": SESSION, "timestamp": ts(2), "origin": {"kind": "task-notification"},
             "message": {"role": "user", "content": "<task-notification><task-id>x</task-id></task-notification>"}},
            att_notification(SESSION, "n2", "x", "completed", 3),
            user_human(SESSION, "m1", "meta row", 4, isMeta=True),
            user_human(SESSION, "c1", "a compact summary", 5, isCompactSummary=True),
            user_human(SESSION, "s1", "a sidechain row", 6, isSidechain=True),
            {"type": "user", "uuid": "t1", "sessionId": SESSION, "timestamp": ts(7), "origin": {"kind": "human"},
             "message": {"role": "user", "content": [{"type": "tool_result", "tool_use_id": "z", "content": "x"}]}},
            user_human(SESSION, "b1", "<agent-message from=x>a peer's words</agent-message>", 8),
            assistant(SESSION, 9, [{"type": "tool_use", "id": "cr", "name": "CronCreate", "input": {"prompt": timer_prompt}}]),
            user_human(SESSION, "k1", timer_prompt, 10),
            qop(SESSION, "enqueue", "<task-notification>x</task-notification>", 11),
            {"type": "user", "uuid": "o1", "sessionId": SESSION, "timestamp": ts(12), "message": {"role": "user",
             "content": "a row with no origin at all"}},
            user_human(SESSION, "r1", "<system-reminder>machine</system-reminder>", 13),
            user_human(SESSION, "ok", "the one real message", 14),
        ]
        self.write(rows)
        self.sync()
        self.assertEqual([m["uuid"] for m in self.msgs().values()], ["ok"])

    def test_machine_blocks_inside_a_message_are_dropped_and_his_text_kept(self):
        row = user_human(SESSION, "u1", "<browser_instruction>machine words</browser_instruction>", 1)
        row["message"]["content"].append({"type": "text", "text": "his words <system-reminder>drop me</system-reminder> end"})
        self.write([row])
        self.sync()
        self.assertEqual(list(self.msgs().values())[0]["text"], "his words end")

    def test_resync_adds_nothing(self):
        self.write([user_human(SESSION, "u1", "one", 1)])
        self.sync()
        size = os.path.getsize(os.path.join(self.data, "ledger.jsonl"))
        again = self.sync()
        self.assertEqual((again["new"], again["changed"]), (0, 0))
        self.assertEqual(os.path.getsize(os.path.join(self.data, "ledger.jsonl")), size)

    def test_new_rows_are_read_from_the_stored_offset_only(self):
        self.write([user_human(SESSION, "u1", "one", 1)])
        self.sync()
        self.write([user_human(SESSION, "u2", "two", 2)], mode="a")
        self.assertEqual(self.sync()["new"], 1)
        self.assertEqual([m["text"] for m in self.msgs().values()], ["one", "two"])

    def test_half_written_last_line_waits_for_the_next_run(self):
        self.write([user_human(SESSION, "u1", "one", 1)])
        full = json.dumps(user_human(SESSION, "u2", "two", 2), separators=(",", ":"))
        self.append_raw(full[:40])
        self.assertEqual(self.sync()["new"], 1)
        self.append_raw(full[40:] + "\n")
        self.assertEqual(self.sync()["new"], 1)
        self.assertEqual(len(self.msgs()), 2)

    def test_a_shrunk_file_is_read_again_without_duplicates(self):
        self.write([user_human(SESSION, "u1", "one", 1), user_human(SESSION, "u2", "two", 2)])
        self.sync()
        self.write([user_human(SESSION, "u1", "one", 1)])                      # the file got shorter
        again = self.sync()
        self.assertEqual(again["new"], 0)
        self.assertEqual(len(self.msgs()), 2)
        self.write([user_human(SESSION, "u1", "one", 1), user_human(SESSION, "u5", "five", 5)])
        self.assertEqual(self.sync()["new"], 1)

    def test_a_lost_state_file_costs_time_not_duplicates(self):
        self.write([user_human(SESSION, "u1", "one", 1), user_human(SESSION, "u2", "two", 2)])
        self.sync()
        os.remove(os.path.join(self.data, "sync-state.json"))
        self.assertEqual(self.sync()["new"], 0)
        self.assertEqual(len(self.msgs()), 2)

    def test_a_row_without_a_uuid_is_identified_by_its_line(self):
        row = user_human(SESSION, "", "no uuid here", 1)
        del row["uuid"]
        self.write([row])
        self.sync()
        os.remove(os.path.join(self.data, "sync-state.json"))
        self.sync()
        self.assertEqual(len(self.msgs()), 1)

    def test_all_project_folders_are_read_in_either_case_and_other_folders_are_not(self):
        upper = os.path.join(self.projects, tl.PROJECT_FOLDER[:1].upper() + tl.PROJECT_FOLDER[1:] + "-LEVI-Achaea")
        other = os.path.join(self.projects, tl.PROJECT_FOLDER.replace("Achaea", "OtherGame"))
        os.makedirs(upper)
        os.makedirs(other)
        self.write([user_human(SESSION, "u1", "main", 1)])
        self.write([user_human(OTHER, "u2", "worktree", 2)], session=OTHER, folder=upper)
        self.write([user_human("33333333", "u3", "another project", 3)], session="33333333", folder=other)
        self.sync()
        self.assertEqual(sorted(m["text"] for m in self.msgs().values()), ["main", "worktree"])

    def test_session_option_reads_only_that_chat(self):
        self.write([user_human(SESSION, "u1", "one", 1)])
        self.write([user_human(OTHER, "u2", "two", 2)], session=OTHER)
        self.assertEqual(self.sync(session=OTHER)["new"], 1)
        self.assertEqual(list(self.msgs().values())[0]["session"], OTHER)

    def test_a_queue_removal_that_was_never_delivered_is_kept_as_undelivered(self):
        self.write([user_human(SESSION, "u1", "delivered one", 1), qop(SESSION, "remove", "pulled back by him", 2, reason="user"),
                    qop(SESSION, "remove", "delivered one", 3, reason="user"),
                    qop(SESSION, "remove", "a note", 4, reason="absorbed_mid_turn")])
        self.sync()
        rows = list(self.msgs().values())
        self.assertEqual([(m["text"], bool(m.get("undelivered"))) for m in rows],
                         [("delivered one", False), ("pulled back by him", True)])

    def test_secrets_are_removed_from_the_stored_text(self):
        hook = "https://" + "discord" + ".com/api/web" + "hooks/123456789/" + "AbCdEf" * 6
        token = "gh" + "p_" + "A1b2C3d4E5" * 3
        key = "api" + "_key=" + "x9Y8z7W6" * 3
        long = "Zq9" * 20
        self.write([user_human(SESSION, "u1", "see %s and %s and %s and %s ok" % (hook, token, key, long), 1)])
        self.sync()
        text = list(self.msgs().values())[0]["text"]
        for secret in (hook, token, key, long, "AbCdEf" * 3):
            self.assertNotIn(secret, text)
        self.assertIn("[secret removed]", text)
        with open(os.path.join(self.data, "ledger.jsonl"), encoding="ascii") as fh:
            self.assertNotIn("AbCdEf", fh.read())

    def test_a_commit_hash_is_not_taken_for_a_secret(self):
        sha = "a" * 7 + "1234567890" * 3 + "abcd"
        self.write([user_human(SESSION, "u1", "fixed in %s today" % sha, 1)])
        self.sync()
        self.assertIn(sha, list(self.msgs().values())[0]["text"])

    def test_the_text_is_cut_at_2000_characters_and_the_ledger_is_ascii_lf(self):
        self.write([user_human(SESSION, "u1", "caf\u00e9 \u2014 " + "word " * 1000, 1)])
        self.sync()
        msg = list(self.msgs().values())[0]
        self.assertLessEqual(len(msg["text"]), 2000)
        self.assertGreater(msg["len"], 2000)
        with open(os.path.join(self.data, "ledger.jsonl"), "rb") as fh:
            raw = fh.read()
        raw.decode("ascii")
        self.assertNotIn(b"\r", raw)

    def test_an_agent_start_and_its_notification(self):
        use = {"type": "tool_use", "id": "toolu_1", "name": "Agent",
               "input": {"description": "check the thing", "model": "haiku", "subagent_type": "Explore", "prompt": "p"}}
        launched = {"type": "user", "uuid": "r1", "sessionId": SESSION, "timestamp": ts(2), "message": {"role": "user",
                    "content": [{"type": "tool_result", "tool_use_id": "toolu_1", "content": "Async agent launched"}]},
                    "toolUseResult": {"agentId": "agent-abc", "status": "async_launched", "isAsync": True}}
        self.write([assistant(SESSION, 1, [use]), launched])
        self.sync()
        state = tl.replay()
        self.assertEqual(state.agents["agent-abc"]["start"]["description"], "check the thing")
        self.assertIsNone(state.agents["agent-abc"]["end"])
        self.write([att_notification(SESSION, "n9", "agent-abc", "completed", 9)], mode="a")
        self.sync()
        self.assertEqual(tl.replay().agents["agent-abc"]["end"]["status"], "completed")


class Commands(Env):
    def setUp(self):
        super().setUp()
        self.write([user_human(SESSION, "u1", "first", 1), user_human(SESSION, "u2", "second", 2),
                    user_human(SESSION, "u3", "third request about the thing", 3)])
        self.sync()

    def test_a_task_without_a_next_step_is_refused(self):
        code, out = self.call("add", "A title")
        self.assertEqual(code, 1)
        self.assertIn("next", out)
        self.assertEqual(tl.replay().tasks, {})

    def test_add_with_from_gives_the_verdict_task(self):
        code, out = self.call("add", "Build the thing", "--next", "write the test", "--from", "M1,M2-M3", "--p", "1", "--due", "2026-12-30")
        self.assertEqual(code, 0, out)
        state = tl.replay()
        self.assertEqual(state.tasks["T1"]["p"], 1)
        self.assertEqual([state.msgs[m]["verdict"]["kind"] for m in ("M1", "M2", "M3")], ["task"] * 3)
        self.assertEqual(state.msgs["M2"]["verdict"]["value"], "T1")

    def test_each_verdict_kind_and_what_it_needs(self):
        self.assertEqual(self.call("add", "T", "--next", "x")[0], 1)               # title too short
        self.assertEqual(self.call("add", "Task one", "--next", "x")[0], 0)
        merged, _ = self.git_repo()
        with open(os.path.join(self.memory, "rule.md"), "w") as fh:
            fh.write("x")
        ok = [("M1", "task", "T1"), ("M2", "answered", ANS), ("M3", "context", "--of", "M1")]
        for words in ok:
            self.assertEqual(self.call("verdict", *words)[0], 0, words)
        bad = [("M1", "task", "T99"), ("M1", "task"), ("M1", "done"), ("M1", "done", "nothing-like-it"),
               ("M1", "rule", "no-such-file.md"), ("M1", "dropped"), ("M99", "answered", ANS), ("M1", "bogus"),
               ("M3-M1", "answered", ANS)]
        for words in bad:
            self.assertEqual(self.call("verdict", *words)[0], 1, words)
        for words in (("M1", "done", merged), ("M2", "rule", "rule.md", "--replaces", "none"), ("M3", "dropped", "he withdrew it", "--quote", "third request about"),
                      ("M1", "context", "--of", "M2")):
            self.assertEqual(self.call("verdict", *words)[0], 0, words)
        self.assertEqual(self.call("verdict", "M1", "answered", ANS, "--of", "M2")[0], 1)       # --of only goes with context
        state = tl.replay()
        self.assertEqual(state.msgs["M3"]["verdict"]["kind"], "dropped")
        self.assertEqual(len(state.msgs["M1"]["history"]), 3)                      # a later verdict replaces, history stays

    def test_a_range_of_ids_is_one_verdict(self):
        self.assertEqual(self.call("verdict", "M1-M3", "answered", ANS)[0], 0)
        self.assertTrue(all(m["verdict"] for m in tl.replay().msgs.values()))

    def test_update_changes_fields_and_renews_touched(self):
        self.call("add", "Task one", "--next", "first step")
        code, out = self.call("update", "T1", "--state", "running", "--next", "second step", "--p", "0", "--due", "2026-12-20",
                              "--note", "started")
        self.assertEqual(code, 0, out)
        task = tl.replay().tasks["T1"]
        self.assertEqual((task["state"], task["next"], task["p"], task["due"]), ("running", "second step", 0, "2026-12-20"))
        self.assertEqual(task["notes"][0]["text"], "started")
        for words in (("update", "T1"), ("update", "T1", "--next", ""), ("update", "T1", "--state", "done"),
                      ("update", "T1", "--p", "9"), ("update", "T1", "--due", "tomorrow"), ("update", "T9", "--note", "x")):
            self.assertEqual(self.call(*words)[0], 1, words)

    def test_close_needs_a_proof_that_resolves(self):
        merged, unmerged = self.git_repo()
        with open(os.path.join(self.repo, "exists.txt"), "w") as fh:
            fh.write("x")
        for n in range(1, 9):
            self.call("add", "Task %d" % n, "--next", "go")
        refused = ["", "deadbeef", unmerged, "v8.8.8", "9.9.8", "no-such-file.txt", "issue", "game: ''", "because I said so"]
        for proof in refused:
            code, out = self.call("close", "T1", "--proof", proof)
            self.assertEqual(code, 1, proof)
            self.assertIn("REFUSED", out)
        self.assertEqual(tl.replay().tasks["T1"]["state"], "open")
        accepted = {"T1": merged[:12], "T2": "v9.9.9", "T3": "9.9.9", "T4": "exists.txt", "T5": "issue #12",
                    "T6": 'game: "You have recovered balance."', "T7": os.path.join(self.repo, "exists.txt")}
        for tid, proof in accepted.items():
            code, out = self.call("close", tid, "--proof", proof)
            self.assertEqual(code, 0, (proof, out))
            self.assertEqual(tl.replay().tasks[tid]["state"], "done")
        self.assertIn("NOT checked", tl.replay().tasks["T5"]["proof_check"])
        self.assertEqual(self.call("close", "T1", "--proof", merged)[0], 1)         # already done

    def test_drop_needs_a_reason_and_a_closed_task_reopens_only_with_a_note(self):
        self.call("add", "Task one", "--next", "go")
        self.assertEqual(self.call("drop", "T1", "--reason", "")[0], 1)
        self.assertEqual(self.call("drop", "T1", "--reason", "he said to drop it")[0], 0)
        self.assertEqual(tl.replay().tasks["T1"]["state"], "dropped")
        self.assertEqual(self.call("update", "T1", "--state", "open")[0], 1)
        self.assertEqual(self.call("update", "T1", "--state", "open", "--note", "he wants it back")[0], 0)
        self.assertEqual(tl.replay().tasks["T1"]["state"], "open")

    def test_list_show_and_find(self):
        self.call("add", "Fix the zebra bug", "--next", "read the log", "--from", "M1")
        code, out = self.call("list")
        self.assertIn("T1 P2 open", out)
        self.assertIn("2 messages without a verdict", out)
        code, out = self.call("list", "--missing")
        self.assertIn("M2", out)
        self.assertNotIn("M1 ", out.replace("M1x", ""))
        self.assertEqual(self.call("find", "zebra")[0], 0)
        self.assertEqual(self.call("find", "nothing-matches-this")[0], 1)
        self.assertIn("title: Fix the zebra bug", self.call("show", "T1")[1])
        self.assertIn("text: second", self.call("show", "M2")[1])
        self.assertEqual(self.call("show", "M77")[0], 1)

    def test_due_times_are_central_and_overdue_shows(self):
        self.assertEqual(tl.parse_due("2026-12-18T12:00").isoformat(), "2026-12-18T18:00:00+00:00")            # CST, UTC-6
        self.assertEqual(tl.parse_due("2026-07-01T12:00").isoformat(), "2026-07-01T17:00:00+00:00")            # CDT, UTC-5
        self.assertEqual(tl.parse_due("2026-12-18").isoformat(), "2026-12-19T05:59:59+00:00")
        self.call("add", "Late one", "--next", "go", "--due", "2026-12-10")
        self.assertIn("OVERDUE", self.call("list")[1])

    def test_import_is_all_or_nothing(self):
        path = os.path.join(self.tmp, "import.jsonl")
        good = [{"cmd": "task", "title": "Imported one", "next": "go", "from": "M1", "ref": "a"},
                {"cmd": "verdict", "ids": "M2", "kind": "task", "value": "@a"},
                {"cmd": "verdict", "ids": "M3", "kind": "answered", "value": ANS}]
        with open(path, "w") as fh:
            fh.write("\n".join(json.dumps(r) for r in good))
        bad = good + [{"cmd": "verdict", "ids": "M1", "kind": "done", "value": "no-proof-like-this"}]
        with open(path + ".bad", "w") as fh:
            fh.write("\n".join(json.dumps(r) for r in bad))
        before = os.path.getsize(os.path.join(self.data, "ledger.jsonl"))
        code, out = self.call("import", path + ".bad")
        self.assertEqual(code, 1, out)
        self.assertIn("nothing was written", out)
        self.assertEqual(os.path.getsize(os.path.join(self.data, "ledger.jsonl")), before)
        code, out = self.call("import", path)
        self.assertEqual(code, 0, out)
        state = tl.replay()
        self.assertEqual(state.msgs["M2"]["verdict"]["value"], "T1")
        self.assertEqual(state.msgs["M3"]["verdict"]["kind"], "answered", ANS)

    def test_two_writers_at_once_lose_nothing(self):
        procs = []
        for who in range(3):
            code = ("import sys; sys.path.insert(0, %r); import task_ledger as t\n"
                    "for i in range(8):\n    t.main(['add', 'writer %d task %%d' %% i, '--next', 'go'])\n" % (HERE, who))
            procs.append(subprocess.Popen([sys.executable, "-B", "-c", code], env=dict(os.environ), stdout=subprocess.DEVNULL,
                                          stderr=subprocess.DEVNULL))
        for proc in procs:
            self.assertEqual(proc.wait(timeout=120), 0)
        state = tl.replay()
        self.assertEqual(len(state.tasks), 24)
        self.assertEqual(sorted(state.tasks), sorted("T%d" % n for n in range(1, 25)))


class Brief(Env):
    def test_the_brief_lists_what_is_open_and_says_what_it_left_out(self):
        rows = [user_human(SESSION, "u%d" % n, "message number %d " % n + "padding " * 30, n % 59) for n in range(1, 120)]
        self.write(rows)
        self.sync()
        for n in range(1, 40):
            self.call("add", "Task %d with a long title %s" % (n, "x" * 40), "--next", "the next step %d %s" % (n, "y" * 60),
                      "--p", str(n % 4))
        state = tl.replay()
        text = tl.build_brief(state, SESSION, cap=3000)
        self.assertLessEqual(len(text), 4600)
        self.assertIn("LEFT OUT", text)
        self.assertIn("list --missing", text)
        self.assertIn("HOW TO USE", text)
        self.assertIn("TASK LEDGER:", text.splitlines()[0])
        full = tl.build_brief(state, SESSION, cap=9000, hook=True)
        self.assertLessEqual(len(full), 10000)

    def test_this_sessions_messages_come_first_and_the_newest_first(self):
        self.write([user_human(SESSION, "u1", "mine old", 1), user_human(SESSION, "u2", "mine new", 5)])
        self.write([user_human(OTHER, "u3", "theirs newest", 9)], session=OTHER)
        self.sync()
        lines = [l for l in tl.build_brief(tl.replay(), SESSION).splitlines() if l.startswith("  M")]
        self.assertEqual([l.split()[0] for l in lines], ["M2", "M1", "M3"])

    def test_brief_shows_overdue_waiting_and_agents(self):
        self.write([user_human(SESSION, "u1", "x", 1)])
        self.sync()
        self.call("add", "Late task", "--next", "go", "--due", "2026-12-01")
        self.call("add", "Asked of him", "--next", "wait")
        self.call("update", "T2", "--state", "waiting-owner")
        text = tl.build_brief(tl.replay(), SESSION)
        self.assertIn("OVERDUE", text)
        self.assertIn("WAITING FOR THE MAINTAINER (1)", text)
        self.assertIn("THE SCHEDULED AUDIT HAS NEVER RUN", text)


class Hooks(Env):
    def setUp(self):
        super().setUp()
        self.write([user_human(SESSION, "u1", "typed one", 1), assistant(SESSION, 2)])
        self.payload = {"session_id": SESSION, "transcript_path": self.transcript(), "stop_hook_active": False}

    def test_stop_blocks_while_a_message_has_no_verdict_and_names_the_commands(self):
        code, out = self.hook("stop", self.payload)
        self.assertEqual(code, 0)
        reply = json.loads(out)
        self.assertEqual(reply["decision"], "block")
        self.assertIn("M1", reply["reason"])
        self.assertIn("verdict", reply["reason"])
        self.assertIn("task_ledger.py", reply["reason"])

    def test_stop_allows_after_the_verdict(self):
        self.hook("stop", self.payload)
        self.call("verdict", "M1", "answered", ANS)
        self.assertEqual(self.hook("stop", self.payload), (0, ""))

    def test_stop_allows_the_second_try_and_logs_it_as_escaped(self):
        self.hook("stop", self.payload)
        again = self.hook("stop", dict(self.payload, stop_hook_active=True))
        self.assertEqual(again, (0, ""))
        results = [r["result"] for r in tl.read_runs()]
        self.assertEqual(results, ["block", "escaped"])

    def test_stop_allows_on_an_error_and_logs_it(self):
        os.environ["LEVI_TASKS"] = os.path.join(self.tmp, "a-file")
        with open(os.environ["LEVI_TASKS"], "w") as fh:                       # a file where the folder should be
            fh.write("x")
        code, out = self.hook("stop", self.payload)
        self.assertEqual((code, out), (0, ""))
        os.environ["LEVI_TASKS"] = self.data

    def test_another_sessions_message_does_not_block_this_one(self):
        self.write([user_human(OTHER, "u2", "other chat", 3), assistant(OTHER, 4)], session=OTHER)
        self.sync()
        mine = [m["id"] for m in self.msgs().values() if m["session"] == SESSION][0]
        self.call("verdict", mine, "answered", ANS)
        self.assertEqual(self.hook("stop", self.payload), (0, ""))
        code, out = self.hook("stop", dict(self.payload, session_id=OTHER, transcript_path=self.transcript(OTHER)))
        self.assertEqual(json.loads(out)["decision"], "block")

    def test_a_message_that_arrived_after_the_final_reply_is_exempt_for_20_seconds_only(self):
        self.call("sync")
        self.call("verdict", "M1", "answered", ANS)
        late = user_human(SESSION, "u9", "typed as it finished", 2)
        late["timestamp"] = "2026-12-18T10:02:30.000Z"
        self.write([late], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T10:02:40Z"
        self.assertEqual(self.hook("stop", self.payload), (0, ""))
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T10:03:00Z"
        self.assertEqual(json.loads(self.hook("stop", self.payload)[1])["decision"], "block")

    def test_a_subagent_is_skipped(self):
        self.assertEqual(self.hook("stop", dict(self.payload, agent_id="a1")), (0, ""))
        self.assertEqual(self.hook("session-start", dict(self.payload, agent_id="a1")), (0, ""))
        self.assertEqual(tl.read_runs()[-1]["result"], "skipped")

    def test_session_start_syncs_and_prints_the_brief(self):
        code, out = self.hook("session-start", {"session_id": SESSION, "source": "compact", "transcript_path": self.transcript()})
        self.assertEqual(code, 0)
        self.assertIn("MESSAGES WITHOUT A VERDICT (1)", out)
        self.assertLessEqual(len(out), 10001)

    def test_a_transcript_outside_the_project_is_not_read(self):
        stray = os.path.join(self.tmp, "stray")
        os.makedirs(stray)
        path = os.path.join(stray, OTHER + ".jsonl")
        with open(path, "w") as fh:
            fh.write(json.dumps(user_human(OTHER, "u7", "elsewhere", 1)) + "\n")
        self.hook("stop", {"session_id": OTHER, "transcript_path": path})
        self.assertNotIn(OTHER, [m["session"] for m in self.msgs().values()])

    def test_the_hook_runs_as_a_process_and_fails_open_on_bad_input(self):
        code, out = self.cli("hook", "stop", stdin="not json at all")
        self.assertEqual((code, out), (0, ""))
        code, out = self.cli("hook", "stop", stdin=json.dumps(self.payload))
        self.assertEqual(code, 0)
        self.assertEqual(json.loads(out)["decision"], "block")


class Render(Env):
    BLOCK = ("<!-- tasks:begin (generated by tools/task_ledger.py render; do not edit here) -->\nold view\n"
             "<!-- tasks:end -->")

    def setUp(self):
        super().setUp()
        self.view = os.path.join(self.memory, "open-tasks.md")
        self.write([user_human(SESSION, "u1", "a message " + "very long " * 30, 1), user_human(SESSION, "u2", "second", 2)])
        self.sync()
        self.call("add", "Visible task", "--next", "do it", "--from", "M2")

    def put(self, text, newline="\n"):
        with open(self.view, "wb") as fh:
            fh.write(text.replace("\n", newline).encode("utf-8"))

    def raw(self):
        with open(self.view, "rb") as fh:
            return fh.read()

    def test_it_refuses_without_the_markers_and_changes_nothing(self):
        for text in ("# only text\n", "<!-- tasks:begin (x) -->\nno end\n", "<!-- tasks:end -->\n<!-- tasks:begin (x) -->\n"):
            self.put(text)
            code, out = self.call("render")
            self.assertEqual(code, 1)
            self.assertIn("markers", out)
            self.assertEqual(self.raw(), text.encode("utf-8"))

    def test_it_replaces_only_what_is_between_the_markers(self):
        before = "# Notes \u00e9\u2014\nkeep this line\n\n"
        after = "\n## after\n| a | b |\n"
        self.put(before + self.BLOCK + after)
        code, out = self.call("render")
        self.assertEqual(code, 0, out)
        raw = self.raw()
        self.assertTrue(raw.startswith(before.encode("utf-8")))
        self.assertTrue(raw.endswith(("<!-- tasks:end -->" + after).encode("utf-8")))
        text = raw.decode("utf-8")
        self.assertNotIn("old view", text)
        self.assertIn("| T1 | 2 | open | Visible task | do it |", text)
        self.assertIn("### Messages without a verdict (1)", text)
        for row in text.splitlines():
            if row.startswith("| M1 "):
                self.assertLessEqual(len(row.split("|")[4].strip()), 100)
        again = self.raw()
        self.call("render")
        self.assertEqual(self.raw(), again)

    def test_crlf_files_stay_crlf(self):
        self.put("head\n" + self.BLOCK + "\ntail\n", newline="\r\n")
        self.call("render")
        raw = self.raw()
        self.assertEqual(raw.count(b"\n"), raw.count(b"\r\n"))
        self.assertTrue(raw.endswith(b"tail\r\n"))

    def test_a_write_renders_by_itself_when_the_markers_are_there(self):
        self.put(self.BLOCK + "\n")
        self.call("verdict", "M1", "answered", ANS)
        self.assertIn("### Messages without a verdict (0)", self.raw().decode("utf-8"))
        self.assertNotIn("| M1 |", self.raw().decode("utf-8"))

    def test_a_write_does_not_create_or_touch_a_file_without_markers(self):
        self.put("no markers here\n")
        self.call("verdict", "M1", "answered", ANS)
        self.assertEqual(self.raw(), b"no markers here\n")
        os.remove(self.view)
        self.call("verdict", "M2", "answered", ANS)
        self.assertFalse(os.path.exists(self.view))

    def test_secrets_never_reach_the_view(self):
        token = "gh" + "p_" + "Q1w2E3r4T5" * 3
        self.write([user_human(SESSION, "u3", "token %s here" % token, 3)], mode="a")
        self.put(self.BLOCK + "\n")
        self.sync()
        self.assertNotIn(token, self.raw().decode("utf-8"))
        self.assertIn("[secret removed]", self.raw().decode("utf-8"))


class Repair(Env):
    def setUp(self):
        super().setUp()
        self.write([user_human(SESSION, "u1", "one", 1), user_human(SESSION, "u2", "two", 2)])
        self.sync()
        self.ledger = os.path.join(self.data, "ledger.jsonl")
        self.copy = os.path.join(self.backup, "ledger.jsonl")

    def alert_text(self, fn):
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            result = fn()
        return result, err.getvalue()

    def test_a_sync_with_new_events_copies_the_ledger_and_keeps_a_dated_copy(self):
        with open(self.ledger, "rb") as a, open(self.copy, "rb") as b:
            self.assertEqual(a.read(), b.read())
        self.assertTrue(os.path.exists(os.path.join(self.backup, "ledger-2026-12-18.jsonl")))

    def test_dated_copies_are_kept_for_60_days(self):
        for stamp in ("2026-10-01", "2026-10-20"):
            with open(os.path.join(self.backup, "ledger-%s.jsonl" % stamp), "w") as fh:
                fh.write("x")
        self.call("verdict", "M1", "answered", ANS)
        names = sorted(os.listdir(self.backup))
        self.assertNotIn("ledger-2026-10-01.jsonl", names)
        self.assertIn("ledger-2026-10-20.jsonl", names)

    def test_a_missing_ledger_is_restored_loudly_and_rescans_the_transcripts(self):
        self.write([user_human(SESSION, "u3", "three, after the backup", 3)], mode="a")
        os.remove(self.ledger)
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("MISSING", err)
        self.assertEqual(len(tl.replay().msgs), 2)
        self.assertTrue(os.path.exists(os.path.join(self.data, "repair-last.json")))
        self.assertEqual(self.sync()["new"], 1)                           # the third message comes back, the first two do not
        self.assertEqual(len(self.msgs()), 3)

    def test_a_truncated_ledger_is_restored_from_the_longer_backup(self):
        with open(self.ledger, "rb") as fh:
            data = fh.read()
        with open(self.ledger, "wb") as fh:
            fh.write(data[:len(data) // 2])
        (code, out), err = self.alert_text(lambda: self.call("add", "After damage", "--next", "go"))
        self.assertEqual(code, 0, out)
        self.assertIn("SHORTER", err)
        self.assertEqual(len(tl.replay().msgs), 2)
        self.assertEqual(list(tl.replay().tasks), ["T1"])
        self.assertTrue([n for n in os.listdir(self.data) if "damaged" in n])

    def test_a_broken_last_line_with_no_backup_is_cut_and_kept(self):
        shutil.rmtree(self.backup)
        with open(self.ledger, "ab") as fh:
            fh.write(b'{"ev":"verdict","ids":["M1"],"kind":"answ')
        (code, out), err = self.alert_text(lambda: self.call("verdict", "M1", "answered", ANS))
        self.assertEqual(code, 0, out)
        self.assertIn("BROKEN", err)
        self.assertEqual(tl.replay().msgs["M1"]["verdict"]["kind"], "answered", ANS)
        self.assertTrue([n for n in os.listdir(self.data) if "broken-tail" in n])

    def test_an_empty_ledger_is_restored_like_a_missing_one(self):
        with open(self.ledger, "wb") as fh:
            fh.write(b"")
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("EMPTY", err)
        self.assertEqual(len(tl.replay().msgs), 2)
        with open(self.ledger, "rb") as a, open(self.copy, "rb") as b:
            self.assertEqual(a.read(), b.read())
        self.assertEqual(self.sync()["new"], 0)
        task_code, task_out = self.call("add", "After the restore", "--next", "go")           # the next write extends the backup
        self.assertEqual(task_code, 0, task_out)
        with open(self.ledger, "rb") as fh:
            head = fh.read()[:200]
        with open(self.copy, "rb") as fh:
            self.assertEqual(head, fh.read()[:200])

    def test_a_ledger_of_blanks_only_is_restored_too(self):
        with open(self.ledger, "wb") as fh:
            fh.write(b"\n  \n")
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("EMPTY", err)
        self.assertEqual(len(tl.replay().msgs), 2)

    def test_an_empty_ledger_with_no_backup_says_so_once_and_a_new_one_is_silent(self):
        shutil.rmtree(self.backup)
        with open(self.ledger, "wb") as fh:
            fh.write(b"")
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("NO BACKUP", err)
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertEqual(err, "")                                         # told once; the offsets were reset
        self.assertEqual(self.sync()["new"], 2)
        shutil.rmtree(self.data)
        shutil.rmtree(self.backup, ignore_errors=True)
        os.makedirs(self.data)
        with open(self.ledger, "wb") as fh:
            fh.write(b"")
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertEqual(err, "", "a really new empty ledger, no state file, stays silent")

    def test_a_broken_line_in_the_middle_is_kept_aside_and_skipped_and_the_lines_after_it_stay(self):
        with open(self.ledger, "rb") as fh:
            lines = fh.read().split(b"\n")
        self.call("add", "After", "--next", "go")
        with open(self.ledger, "rb") as fh:
            lines = [l for l in fh.read().split(b"\n") if l]
        lines.insert(1, b'{"ev":"msg","id":"M9","tex')                 # a broken line between two good ones
        with open(self.ledger, "wb") as fh:
            fh.write(b"\n".join(lines) + b"\n")
        shutil.rmtree(self.backup)
        before = tl.replay()
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("MIDDLE", err)
        self.assertEqual(sorted(tl.replay().msgs), sorted(before.msgs))
        self.assertEqual(list(tl.replay().tasks), ["T1"], "the task after the broken line is still there")
        self.assertTrue([n for n in os.listdir(self.data) if "broken-line" in n])
        with open(self.ledger, "rb") as fh:
            self.assertIn(b'"id":"M9"', fh.read(), "the ledger itself was not cut")
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertEqual(err, "", "told once")
        self.assertEqual(tl.integrity_report(), ["there is no backup of the ledger (%s)" % tl.backup_ledger_path()])

    def test_a_torn_last_line_after_a_broken_middle_line_cuts_only_the_tail(self):
        shutil.rmtree(self.backup)
        with open(self.ledger, "rb") as fh:
            lines = [l for l in fh.read().split(b"\n") if l]
        lines.insert(1, b"not json at all")
        with open(self.ledger, "wb") as fh:
            fh.write(b"\n".join(lines) + b'\n{"ev":"verdict","ids":["M1"],"kind":"answ')
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("BROKEN", err)
        with open(self.ledger, "rb") as fh:
            data = fh.read()
        self.assertIn(b"not json at all", data)
        self.assertNotIn(b'"kind":"answ', data)
        self.assertEqual(len(tl.replay().msgs), 2, "the valid lines after the broken one stay")

    def test_a_last_line_without_its_line_end_gets_it_and_nothing_is_lost(self):
        shutil.rmtree(self.backup)
        with open(self.ledger, "rb") as fh:
            data = fh.read().rstrip(b"\n")
        with open(self.ledger, "wb") as fh:
            fh.write(data)
        self.call("add", "After", "--next", "go")
        self.assertEqual(len(tl.replay().msgs), 2)
        with open(self.ledger, "rb") as fh:
            self.assertEqual(len([l for l in fh.read().split(b"\n") if l]), 3)

    def test_a_lost_ledger_with_no_backup_starts_empty_only_with_a_loud_alert(self):
        shutil.rmtree(self.backup)
        os.remove(self.ledger)
        (code, out), err = self.alert_text(lambda: self.call("list"))
        self.assertIn("NO BACKUP", err)
        self.assertTrue(os.path.exists(os.path.join(self.data, "repair-last.json")))
        self.assertEqual(self.sync()["new"], 2)                           # every message is read again

    def test_a_first_run_is_silent(self):
        shutil.rmtree(self.data)
        shutil.rmtree(self.backup)
        result, err = self.alert_text(lambda: self.sync())
        self.assertEqual(err, "")
        self.assertEqual(len(self.msgs()), 2)

    def test_a_ledger_that_diverges_from_its_backup_is_reported_not_repaired(self):
        with open(self.copy, "wb") as fh:
            fh.write(b'{"ev":"msg","id":"M1","text":"another history"}\n' * 40)
        (code, out), err = self.alert_text(lambda: self.call("repair"))
        self.assertEqual(code, 1)
        self.assertIn("NOT repaired", err + out)
        self.assertEqual(len(tl.replay().msgs), 2)

    def test_repair_accept_takes_the_ledger_as_it_is_and_keeps_the_old_backup(self):
        with open(self.copy, "wb") as fh:
            fh.write(b'{"ev":"msg","id":"M1","text":"another history"}\n' * 40)
        self.alert_text(lambda: self.call("repair"))
        code, out = self.call("repair", "--accept")
        self.assertIn("backup replaced", out)
        with open(self.ledger, "rb") as a, open(self.copy, "rb") as b:
            self.assertEqual(a.read(), b.read())
        self.assertTrue([n for n in os.listdir(self.backup) if "replaced" in n])

    def test_the_repair_command_says_when_all_is_well(self):
        code, out = self.call("repair")
        self.assertEqual(code, 0)
        self.assertIn("whole", out)

    def test_the_brief_says_that_the_ledger_was_repaired(self):
        os.remove(self.ledger)
        self.alert_text(lambda: self.call("list"))
        self.assertIn("LEDGER REPAIRED", tl.build_brief(tl.replay(), SESSION).splitlines()[0])


class Audit(Env):
    HOOKS = {"hooks": {"SessionStart": [{"hooks": [{"type": "command", "command": "py x/task_ledger.py hook session-start"}]}],
                       "Stop": [{"hooks": [{"type": "command", "command": "py x/task_ledger.py hook stop"}]}]}}

    def setUp(self):
        super().setUp()
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T18:00:00Z"
        self.settings(self.HOOKS)
        self.write([user_human(SESSION, "u1", "an old question", 1), assistant(SESSION, 2)])
        self.sync()
        self.call("verdict", "M1", "answered", ANS)

    def settings(self, data):
        with open(os.environ["LEVI_TASKS_SETTINGS"], "w") as fh:
            json.dump(data, fh)

    def codes(self, **kw):
        findings, _ = tl.run_audit(**kw)
        return sorted(f["code"] for f in findings)

    def test_the_clean_case_has_no_finding_and_exit_0(self):
        self.assertEqual(self.codes(), [])
        code, out = self.cli("audit")
        self.assertEqual(code, 0, out)
        self.assertTrue(os.path.exists(os.path.join(self.data, "audit-last.json")))
        with open(os.path.join(self.data, "audit.log"), encoding="utf-8") as fh:
            self.assertIn("0 findings", fh.read())

    def test_a_message_without_a_verdict_for_2_hours(self):
        self.write([user_human(SESSION, "u2", "young", 59, ), user_human(SESSION, "u3", "old", 30)], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T10:58:00Z"                # 28 min after u2 (10:59 is later: not yet typed)
        self.assertEqual(self.codes(), [])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T12:45:00Z"
        findings, _ = tl.run_audit()
        self.assertEqual([f["key"] for f in findings], ["msg:M3"])

    def test_tasks_overdue_stale_waiting_and_without_a_next_step(self):
        for title, p in (("P1 task", 1), ("P2 task", 2), ("Late task", 2), ("Waits for him", 2), ("Fresh", 1)):
            self.call("add", title, "--next", "go", "--p", str(p), *(["--due", "2030-01-01"] if p == 1 else []),
                      *(["--keep", "T1"] if title == "Fresh" else []))
        os.environ["LEVI_TASKS_NOW"] = "2026-12-01T00:00:00Z"
        self.call("update", "T1", "--note", "touched")
        self.call("update", "T2", "--note", "touched")
        self.call("update", "T3", "--due", "2026-12-17")
        self.call("update", "T4", "--state", "waiting-owner")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-17T00:00:00Z"                  # 16 days after: all but T5 are old
        self.call("update", "T5", "--note", "just now")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T18:00:00Z"
        with open(os.path.join(self.data, "ledger.jsonl"), "ab") as fh:
            fh.write(b'{"ev":"task","id":"T6","title":"No next","p":2,"next":"","state":"open","at":"2026-12-18T17:00:00Z"}\n')
        findings, _ = tl.run_audit()
        keys = sorted(f["key"] for f in findings)
        self.assertEqual(keys, ["nonext:T6", "overdue:T3", "stale:T1", "stale:T2", "stale:T3", "waiting:T4"])

    def test_the_stale_limits_are_72_hours_for_p1_and_14_days_for_the_rest(self):
        self.call("add", "P1 task", "--next", "go", "--p", "1", "--due", "2030-01-01")
        self.call("add", "P3 task", "--next", "go", "--p", "3")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-21T17:00:00Z"                 # 71 h after the creation at 18:00 on 12-18
        self.assertEqual([f["key"] for f in tl.run_audit(do_sync=False)[0] if f["code"] == "task-stale"], [])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-21T19:00:00Z"
        self.assertEqual([f["key"] for f in tl.run_audit(do_sync=False)[0] if f["code"] == "task-stale"], ["stale:T1"])
        os.environ["LEVI_TASKS_NOW"] = "2027-01-02T19:00:00Z"
        self.assertEqual([f["key"] for f in tl.run_audit(do_sync=False)[0] if f["code"] == "task-stale"], ["stale:T1", "stale:T2"])

    def test_a_done_task_whose_proof_is_gone(self):
        path = os.path.join(self.repo, "proof.txt")
        with open(path, "w") as fh:
            fh.write("x")
        self.call("add", "Proved", "--next", "go")
        self.assertEqual(self.call("close", "T1", "--proof", "proof.txt")[0], 0)
        self.assertEqual(self.codes(), [])
        os.remove(path)
        self.assertEqual(self.codes(), ["proof-gone"])
        os.environ["LEVI_TASKS_NOW"] = "2027-02-01T00:00:00Z"                  # closed more than 30 days ago: not checked again
        self.assertEqual(self.codes(), [])

    def test_the_hooks_must_be_in_the_settings(self):
        self.settings({"hooks": {"Stop": self.HOOKS["hooks"]["Stop"]}})
        self.assertEqual([f["key"] for f in tl.run_audit()[0]], ["hook:session-start"])
        self.settings({})
        self.assertEqual(sorted(f["key"] for f in tl.run_audit()[0]), ["hook:session-start", "hook:stop"])
        os.remove(os.environ["LEVI_TASKS_SETTINGS"])
        self.assertEqual(len(tl.run_audit()[0]), 2)

    def test_hook_errors_and_escapes_since_the_last_audit(self):
        self.assertEqual(self.codes(), [])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T18:30:00Z"
        tl.log_run({"hook": "stop", "result": "error", "detail": "boom", "at": "2026-12-18T18:10:00Z"})
        tl.log_run({"hook": "stop", "result": "escaped", "at": "2026-12-18T18:11:00Z"})
        self.assertEqual(self.codes(), ["hook-errors", "hook-escapes"])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T19:00:00Z"
        self.assertEqual(self.codes(), [])                                     # they were counted once

    def test_a_background_agent_with_no_sign_of_life_is_unknown(self):
        start = {"ev": "agent", "op": "start", "id": "agent-1", "kind": "agent", "session": SESSION,
                 "at": "2026-12-18T15:00:00Z", "description": "long job"}
        with open(os.path.join(self.data, "ledger.jsonl"), "ab") as fh:
            fh.write((json.dumps(start) + "\n").encode())
        os.utime(self.transcript(), (1797000000, 1797000000))                    # the chat's transcript is old
        self.assertEqual(self.codes(), ["agent-unknown"])
        now = tl.now_utc().timestamp()
        os.utime(self.transcript(), (now - 600, now - 600))                      # a transcript with a new row: it runs
        self.assertEqual(self.codes(), [])

    def test_a_restarted_chat_makes_its_agents_unknown(self):
        start = {"ev": "agent", "op": "start", "id": "agent-1", "kind": "agent", "session": SESSION,
                 "at": "2026-12-18T15:00:00Z", "description": "long job"}
        with open(os.path.join(self.data, "ledger.jsonl"), "ab") as fh:
            fh.write((json.dumps(start) + "\n").encode())
        now = tl.now_utc().timestamp()
        os.utime(self.transcript(), (now - 60, now - 60))
        self.assertEqual(self.codes(), [])
        tl.log_run({"hook": "session-start", "session": SESSION, "source": "resume", "result": "pass", "at": "2026-12-18T17:00:00Z"})
        self.assertEqual(self.codes(), ["agent-unknown"])

    def test_ledger_damage_the_repair_and_a_failed_backup(self):
        with open(os.path.join(self.backup, "ledger.jsonl"), "wb") as fh:
            fh.write(b'{"ev":"msg","id":"M1","text":"another history"}\n' * 80)
        self.assertEqual(self.codes(), ["backup-failed", "ledger-damage", "ledger-repaired", "restore-drill"])      # the copy was refused: said so
        with open(os.path.join(self.backup, "ledger.jsonl"), "rb") as fh:
            self.assertIn(b"another history", fh.read(60))                       # a shorter ledger never replaces the backup
        shutil.rmtree(self.backup)
        with open(self.backup, "w") as fh:                                       # a file where the folder should be
            fh.write("x")
        findings, _ = tl.run_audit()
        self.assertIn("backup-failed", sorted(f["code"] for f in findings))
        os.remove(self.backup)
        os.remove(os.path.join(self.data, "ledger.jsonl"))
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            self.assertIn("ledger-repaired", self.codes())

    def test_a_failed_sync_is_a_finding(self):
        real = tl.sync
        tl.sync = lambda *a, **k: (_ for _ in ()).throw(RuntimeError("disk gone"))
        try:
            self.assertIn("sync-failed", self.codes())
        finally:
            tl.sync = real

    def _git_world(self):
        """The repo as the main checkout, with origin/main, an old worktree with unmerged work, an old dirty worktree, an old
        branch with no worktree and a young one."""
        def g(cwd, *a, when=None):
            env = dict(os.environ)
            if when:
                env.update(GIT_AUTHOR_DATE=when, GIT_COMMITTER_DATE=when)
            done = subprocess.run(["git", "-C", cwd] + list(a), capture_output=True, encoding="utf-8", env=env, timeout=60)
            self.assertEqual(done.returncode, 0, done.stderr)
        old = "2026-12-01T00:00:00Z"
        g(self.repo, "init", "-q", "-b", "main")
        g(self.repo, "config", "user.email", "t@example.invalid")
        g(self.repo, "config", "user.name", "t")
        with open(os.path.join(self.repo, "a.txt"), "w") as fh:
            fh.write("a")
        g(self.repo, "add", "a.txt")
        g(self.repo, "commit", "-q", "-m", "base", when=old)
        g(self.repo, "update-ref", "refs/remotes/origin/main", "HEAD")
        trees = {}
        for name, branch in (("lv-oldwork", "oldwork"), ("lv-dirty", "dirtywork"), ("lv-named", "namedwork")):
            trees[name] = os.path.join(self.tmp, name)
            g(self.repo, "worktree", "add", "-q", "-b", branch, trees[name])
        with open(os.path.join(trees["lv-oldwork"], "w.txt"), "w") as fh:
            fh.write("w")
        g(trees["lv-oldwork"], "add", "w.txt")
        g(trees["lv-oldwork"], "commit", "-q", "-m", "work", when=old)
        with open(os.path.join(trees["lv-named"], "n.txt"), "w") as fh:
            fh.write("n")
        g(trees["lv-named"], "add", "n.txt")
        g(trees["lv-named"], "commit", "-q", "-m", "work", when=old)
        dirty = os.path.join(trees["lv-dirty"], "scratch.txt")
        with open(dirty, "w") as fh:
            fh.write("d")
        os.utime(dirty, (1796100000, 1796100000))
        g(self.repo, "branch", "lonely-old", "oldwork")
        g(self.repo, "branch", "merged-branch", "main")
        return trees

    def test_old_worktrees_and_branches_that_no_open_task_names(self):
        self._git_world()
        self.call("add", "Finish the namedwork branch", "--next", "review lv-named")
        # a task that names a branch only by its worktree folder or branch name
        findings, _ = tl.run_audit()
        keys = sorted(f["key"] for f in findings)
        self.assertEqual(keys, ["branch:lonely-old", "worktree:lv-dirty", "worktree:lv-oldwork"])
        text = " ".join(f["text"] for f in findings)
        self.assertIn("uncommitted files", text)
        self.assertIn("unmerged commit", text)
        os.environ["LEVI_TASKS_NOW"] = "2026-12-03T12:00:00Z"                    # 2 days after the work: young
        self.assertEqual([f for f in tl.run_audit(do_sync=False)[0] if f["code"] in ("worktree-old", "branch-old")], [])

    def test_the_issue_is_opened_once_only_for_a_finding_older_than_24_hours(self):
        calls = []

        def gh(args):
            calls.append(args)
            if args[:2] == ["issue", "list"]:
                return 0, "[]"
            if args[:2] == ["issue", "create"]:
                return 0, "https://github.com/x/y/issues/41"
            return 0, ""
        his_words = "a-very-private-sentence-of-his"
        self.write([user_human(SESSION, "u2", his_words, 20)], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T12:30:00Z"                    # 2 h 10 min old: a finding, not yet 24 h
        findings, _ = tl.run_audit(issue=True, gh=gh)
        self.assertEqual([f["key"] for f in findings], ["msg:M2"])
        self.assertEqual([c[:2] for c in calls if c[:2] == ["issue", "create"]], [])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-19T12:30:00Z"                    # more than 24 h
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(len([c for c in calls if c[:2] == ["issue", "create"]]), 1)
        again = len(calls)
        tl.run_audit(issue=True, gh=gh)                                          # the same set: no new call at all
        self.assertEqual(len(calls), again)
        for call in calls:
            self.assertNotIn(his_words, " ".join(call))

    def test_the_issue_gets_a_comment_only_when_the_set_changes_and_once_a_day(self):
        calls = []

        def gh(args):
            calls.append(args)
            if args[:2] == ["issue", "list"]:
                return 0, "[]"
            if args[:2] == ["issue", "create"]:
                return 0, "https://github.com/x/y/issues/41"
            return 0, ""
        self.write([user_human(SESSION, "u2", "later one", 20)], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-20T12:00:00Z"
        tl.run_audit(issue=True, gh=gh)
        comments = lambda: len([c for c in calls if c[:2] == ["issue", "comment"]])
        self.assertEqual(comments(), 0)
        self.call("verdict", "M2", "answered", ANS)                                   # the set changes (a finding goes away)
        os.environ["LEVI_TASKS_NOW"] = "2026-12-20T13:00:00Z"
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(comments(), 0)                                          # the issue was commented on 1 h ago: wait
        self.write([user_human(SESSION, "u3", "another", 21)], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-21T13:30:00Z"
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(comments(), 1)

    def test_the_health_line_says_when_the_audit_has_not_run(self):
        self.assertIn("THE SCHEDULED AUDIT HAS NEVER RUN", tl.build_brief(tl.replay(), SESSION))
        tl.run_audit()
        self.assertIn("last audit 0 min ago", tl.build_brief(tl.replay(), SESSION).splitlines()[0])
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T20:30:00Z"
        self.assertIn("THE SCHEDULED AUDIT HAS NOT RUN FOR 2 H", tl.build_brief(tl.replay(), SESSION).splitlines()[0])

    def test_findings_exit_1_and_the_install_text_changes_nothing(self):
        self.call("add", "Overdue", "--next", "go", "--due", "2026-12-01")
        code, out = self.cli("audit")
        self.assertEqual(code, 1)
        self.assertIn("task-overdue", out)
        before = sorted(os.listdir(self.data))
        code, out = self.cli("install")
        self.assertEqual(code, 0)
        self.assertIn("Register-ScheduledTask", out)
        self.assertIn("pythonw.exe", out)
        block = out[out.index("{"):out.rindex("}") + 1]
        self.assertEqual(sorted(json.loads(block)["hooks"]), ["SessionStart", "Stop"])
        self.assertEqual(sorted(os.listdir(self.data)), before)


# ------------------------------------------------------------------------------- the displacement guard (2026-12-18)

class Guard(Env):
    """A big push may never push older work out of sight: the tool refuses, parks come back by themselves, the oldest work
    always has a place, and a check outside the chat finds what nobody moved."""

    HOOKS = Audit.HOOKS

    def setUp(self):
        super().setUp()
        with open(os.environ["LEVI_TASKS_SETTINGS"], "w") as fh:
            json.dump(self.HOOKS, fh)
        self.write([user_human(SESSION, "u%d" % i, "request number %d about the thing" % i, i) for i in range(1, 8)])
        self.sync()

    def at(self, stamp):
        os.environ["LEVI_TASKS_NOW"] = stamp

    def add(self, title, *more):
        return self.call("add", title, "--next", "go", *more)

    def brief(self, **kw):
        return tl.build_brief(tl.replay(), SESSION, now=tl.now_utc(), **kw)

    def codes(self):
        return sorted(f["code"] for f in tl.run_audit()[0])

    # -- the refusals
    def test_a_p0_or_p1_task_needs_a_due_date_and_p2_does_not(self):
        code, out = self.add("Urgent thing", "--p", "1")
        self.assertEqual(code, 1)
        self.assertIn("--due", out)
        self.assertEqual(self.add("Urgent thing", "--p", "0")[0], 1)
        self.assertEqual(self.add("Calm thing", "--p", "2")[0], 0)
        self.assertEqual(self.add("Urgent thing", "--p", "1", "--due", "2026-12-30")[0], 0)
        self.assertEqual(self.call("update", "T1", "--p", "1")[0], 1)                # raising a task to P1 needs a date as well

    def test_a_new_p1_task_is_refused_until_each_older_one_has_a_decision(self):
        self.assertEqual(self.add("First", "--p", "1", "--due", "2026-12-30")[0], 0)
        self.at("2026-12-18T19:00:00Z")
        code, out = self.add("Second", "--p", "1", "--due", "2026-12-30")
        self.assertEqual(code, 1)
        self.assertIn("T1", out)
        self.assertIn("--keep", out)
        self.assertEqual(sorted(tl.replay().tasks), ["T1"])                           # nothing was written
        self.assertEqual(self.add("Second", "--p", "1", "--due", "2026-12-30", "--keep", "T1")[0], 0)
        first = tl.replay().tasks["T1"]
        self.assertEqual(first["touched"], "2026-12-18T19:00:00Z")                   # a decision is a real change
        self.assertIn("decision for T2", first["notes"][-1]["text"])

    def test_tasks_of_the_same_message_do_not_displace_each_other(self):
        self.assertEqual(self.add("Part one", "--p", "1", "--due", "2026-12-30", "--from", "M1")[0], 0)
        self.assertEqual(self.add("Part two", "--p", "1", "--due", "2026-12-30", "--from", "M1")[0], 0)
        self.assertEqual(self.add("Other thing", "--p", "1", "--due", "2026-12-30", "--from", "M2")[0], 1)

    def test_a_program_needs_a_decision_for_every_older_p0_to_p2_task(self):
        self.add("Low old work")
        self.add("Calm old work", "--p", "3")                                         # P3 is not displaced
        code, out = self.add("Big push", "--program")
        self.assertEqual(code, 1)
        self.assertIn("T1", out)
        self.assertNotIn("T2 P3", out)
        self.assertEqual(len(tl.replay().tasks), 2)
        code, out = self.add("Big push", "--program", "--park", "T1=2026-12-25")
        self.assertEqual(code, 0, out)
        state = tl.replay()
        self.assertTrue(state.tasks["T3"]["program"])
        self.assertEqual((state.tasks["T1"]["state"], state.tasks["T1"]["until"]), ("parked", "2026-12-25"))
        self.assertIn("T3", state.tasks["T1"]["waits"])

    def test_the_program_command_and_update_record_the_decision_on_an_existing_task(self):
        self.add("Old work", "--p", "1", "--due", "2026-12-30")
        self.add("Old calm work")
        self.add("Later push", "--p", "3")
        self.assertEqual(self.call("program", "T3")[0], 1)
        self.assertEqual(self.call("update", "T3", "--program")[0], 1)
        code, out = self.call("program", "T3", "--before", "T1", "--park", "T2=2026-12-24")
        self.assertEqual(code, 0, out)
        state = tl.replay()
        self.assertEqual(state.tasks["T3"]["after"], ["T1"])
        self.assertEqual(state.tasks["T2"]["state"], "parked")
        code, out = self.call("update", "T3", "--state", "running")                  # it waits for T1: finish first
        self.assertEqual(code, 1)
        self.assertIn("T1", out)
        self.call("close", "T1", "--proof", __file__)
        self.assertEqual(self.call("update", "T3", "--state", "running")[0], 0)

    def test_at_most_three_p0_p1_tasks_run_at_once(self):
        for i in range(4):
            self.assertEqual(self.add("Part %d" % i, "--p", "1", "--due", "2026-12-30", "--from", "M1")[0], 0)
        for tid in ("T1", "T2", "T3"):
            self.assertEqual(self.call("update", tid, "--state", "running")[0], 0)
        code, out = self.call("update", "T4", "--state", "running")
        self.assertEqual(code, 1)
        self.assertIn("at most 3", out)

    def test_park_needs_a_date_a_reason_and_no_more_than_five_a_day(self):
        for i in range(7):
            self.add("Work %d" % i)
        self.assertEqual(self.call("park", "T1", "--until", "2026-12-17", "--waits", "the reply")[0], 1)    # not in the future
        self.assertEqual(self.call("park", "T1", "--until", "soon", "--waits", "the reply")[0], 1)
        self.assertEqual(self.call("park", "T1", "--until", "2026-12-24", "--waits", "x")[0], 1)            # no reason
        self.assertEqual(self.call("update", "T1", "--state", "parked")[0], 1)                              # update cannot park
        for n in range(1, 6):
            self.assertEqual(self.call("park", "T%d" % n, "--until", "2026-12-24", "--waits", "the reply")[0], 0)
        code, out = self.call("park", "T6", "--until", "2026-12-24", "--waits", "the reply")
        self.assertEqual(code, 1)
        self.assertIn("at most 5", out)
        self.assertEqual(self.call("park", "T6", "--until", "2026-12-25", "--waits", "the reply")[0], 0)

    # -- the return by itself
    def test_a_parked_task_is_open_again_on_its_day_and_stands_in_the_brief(self):
        self.add("Work to come back")
        self.assertEqual(self.call("park", "T1", "--until", "2026-12-20", "--waits", "the owner's reply")[0], 0)
        self.at("2026-12-19T18:00:00Z")
        text = self.brief()
        self.assertIn("PARKED (1)", text)
        self.assertNotIn("BACK FROM PARKING", text)
        self.assertFalse(tl.is_open_work(tl.replay().tasks["T1"], tl.now_utc()))
        self.at("2026-12-20T07:00:00Z")                                              # 01:00 Central on the day: nobody ran a job
        text = self.brief()
        self.assertIn("BACK FROM PARKING", text)
        self.assertIn("T1", text.split("BACK FROM PARKING")[1].split("MESSAGES")[0])
        self.assertTrue(tl.is_open_work(tl.replay().tasks["T1"], tl.now_utc()))
        self.assertEqual(self.call("update", "T1", "--state", "open", "--note", "doing it again")[0], 0)
        self.assertNotIn("BACK FROM PARKING", self.brief())

    def test_parked_twice_stands_in_the_brief_and_three_times_is_a_finding(self):
        self.add("Work parked again")
        self.call("park", "T1", "--until", "2026-12-20", "--waits", "the reply")
        self.at("2026-12-21T18:00:00Z")
        self.call("park", "T1", "--until", "2026-12-28", "--waits", "the reply again")
        self.assertIn("PARKED TWICE OR MORE (decide: do or drop) (1)", self.brief())
        self.assertIn("[parked 2x]", self.brief())
        self.assertNotIn("parked-3x", self.codes())
        self.at("2026-12-29T18:00:00Z")
        code, out = self.call("park", "T1", "--until", "2027-01-05", "--waits", "the reply a third time")
        self.assertIn("decide, do or drop", out)
        self.assertIn("parked-3x", self.codes())

    def test_a_task_back_from_parking_that_nobody_moved_is_a_finding(self):
        self.add("Work back")
        self.call("park", "T1", "--until", "2026-12-20", "--waits", "the reply")
        self.at("2026-12-20T20:00:00Z")
        self.assertNotIn("parking-expired", self.codes())
        self.at("2026-12-21T20:00:00Z")
        self.assertIn("parking-expired", self.codes())

    # -- the oldest work has a place
    def test_the_three_oldest_open_tasks_are_always_shown_whatever_the_cap(self):
        self.add("Ancient work", "--p", "3")
        for i in range(40):
            self.at("2026-12-18T%02d:%02d:00Z" % (19 + i // 60, i % 60))
            self.add("Newer work number %d with a longer title to fill the cap" % i, "--p", "1", "--due", "2026-12-30", "--from", "M1")
        text = self.brief(cap=1500)
        head = text.split("OLDEST OPEN TASKS")[1].split("\n", 4)
        self.assertIn("T1", head[1])
        self.assertIn("Ancient work", head[1])
        self.assertIn("untouched", head[1])
        self.assertIn("LEFT OUT", text)                                              # the cap cut other rows, said so, kept these

    def test_inside_a_priority_the_oldest_is_first_and_it_says_how_long_it_was_untouched(self):
        self.at("2026-12-10T12:00:00Z")
        self.add("Older work")
        self.at("2026-12-17T12:00:00Z")
        self.add("Younger work")
        self.at("2026-12-18T18:00:00Z")
        text = self.brief()
        tasks = text.split("TASKS (2):")[1]
        self.assertLess(tasks.index("Older work"), tasks.index("Younger work"))
        self.assertIn("untouched 8 d", tasks)

    def test_listing_and_briefing_do_not_renew_touched_but_a_real_change_does(self):
        self.add("Work")
        self.at("2026-12-19T18:00:00Z")
        for words in (("list",), ("list", "--all"), ("show", "T1"), ("brief",), ("render",), ("status",), ("find", "Work")):
            self.call(*words)
        self.sync()
        tl.run_audit()
        self.assertEqual(tl.replay().tasks["T1"]["touched"], "2026-12-18T18:00:00Z")
        self.call("update", "T1", "--note", "I did a step")
        self.assertEqual(tl.replay().tasks["T1"]["touched"], "2026-12-19T18:00:00Z")

    def test_an_older_task_while_a_program_runs_is_a_finding_after_48_hours_unless_parked_or_touched(self):
        self.add("Old one", "--p", "1", "--due", "2026-12-30")
        self.add("Old two")
        self.add("Old three")
        self.assertEqual(self.add("Big push", "--program", "--keep", "T1,T2,T3")[0], 0)
        self.at("2026-12-19T18:00:00Z")
        self.assertNotIn("displaced", self.codes())
        self.at("2026-12-20T19:00:00Z")                                              # 49 h after the decision
        findings = tl.run_audit()[0]
        self.assertEqual(sorted(f["key"] for f in findings if f["code"] == "displaced"),
                         ["displaced:T1", "displaced:T2", "displaced:T3"])
        self.call("update", "T1", "--note", "worked on it")
        self.call("park", "T2", "--until", "2026-12-28", "--waits", "the reply")
        self.assertEqual(sorted(f["key"] for f in tl.run_audit()[0] if f["code"] == "displaced"), ["displaced:T3"])
        self.call("close", "T4", "--proof", __file__)                                # the program ends: nothing is displaced
        self.assertEqual([f for f in tl.run_audit()[0] if f["code"] == "displaced"], [])

    def test_a_question_and_a_rule_are_not_open_work_and_do_not_displace(self):
        self.assertEqual(self.add("What is it", "--kind", "question", "--p", "1")[0], 0)      # no date needed: not a task
        self.assertEqual(self.add("Urgent work", "--p", "1", "--due", "2026-12-30")[0], 0)    # the question is not displaced
        self.assertFalse(tl.is_open_work(tl.replay().tasks["T1"], tl.now_utc()))

    # -- the silent exits
    def test_dropped_needs_words_that_really_occur_in_one_of_his_messages(self):
        for words in (("M1", "dropped", "he withdrew it"), ("M1", "dropped", "he withdrew it", "--quote", "invented words nobody typed"),
                      ("M1", "dropped", "he withdrew it", "--quote", "thing"), ("M1", "answered", ANS, "--quote", "number 1 about")):
            self.assertEqual(self.call("verdict", *words)[0], 1, words)
        code, out = self.call("verdict", "M1", "dropped", "he withdrew it", "--quote", "Number 1   ABOUT the thing")
        self.assertEqual(code, 0, out)
        self.assertEqual(tl.replay().msgs["M1"]["verdict"]["quote"], "Number 1 ABOUT the thing")

    def test_the_silent_exits_of_a_day_are_listed_for_a_second_reader(self):
        self.call("verdict", "M1", "answered", ANS)
        self.call("verdict", "M2", "context", "--of", "M1")
        self.call("verdict", "M3", "dropped", "he withdrew it", "--quote", "number 3 about")
        self.add("Real work")
        self.call("verdict", "M4", "task", "T1")
        code, out = self.call("verdicts", "--review")
        self.assertEqual(code, 0)
        self.assertEqual(out.count("\n"), 4)                                         # three exits and the count line
        self.assertIn("M3 dropped", out)
        self.assertIn("quote: number 3 about", out)
        self.assertNotIn("M4", out)
        self.assertIn("0 silent exits", self.call("verdicts", "--review", "--day", "2026-12-01")[1])
        self.assertIn("SILENT EXITS TODAY: 3", self.brief())
        self.assertIn("Silent exits today", tl.board_html(tl.replay(), tl.now_utc()))

    def test_a_rule_names_what_it_replaces_and_a_fault_names_the_check_that_missed_it(self):
        with open(os.path.join(self.memory, "rule.md"), "w") as fh:
            fh.write("x")
        self.assertEqual(self.call("verdict", "M1", "rule", "rule.md")[0], 1)
        self.assertEqual(self.call("verdict", "M1", "rule", "rule.md", "--replaces", "none")[0], 0)
        self.assertEqual(self.call("verdict", "M2", "answered", ANS, "--fault")[0], 1)
        self.assertEqual(self.call("verdict", "M2", "answered", ANS, "--missed-by", "the audit")[0], 1)
        self.assertEqual(self.call("verdict", "M2", "answered", ANS, "--fault", "--missed-by", "the audit")[0], 0)
        row = tl.replay().msgs["M2"]["verdict"]
        self.assertEqual((row["fault"], row["missed_by"]), (True, "the audit"))
        self.assertIn("FAULT", self.call("verdicts", "--review")[1])

    def test_one_message_with_several_requests_needs_a_part_for_each(self):
        self.write([user_human(SESSION, "m1", "1. fix the lamp 2. move the crate 3. count the oil", 20),
                    user_human(SESSION, "m2", "Can it run? Does it stop? Who owns it?", 21),
                    user_human(SESSION, "m3", "one plain request", 22)], mode="a")
        self.sync()
        self.assertEqual(tl.count_requests("1. fix the lamp 2. move the crate 3. count the oil"), 3)
        self.assertEqual(tl.count_requests("a 2. b 3. c"), 0)
        self.assertIn("WARNING: M8 holds about 3 requests", self.call("verdict", "M8", "answered", ANS)[1])
        self.assertNotIn("WARNING", self.call("verdict", "M10", "answered", ANS)[1])
        self.assertNotIn("WARNING", self.call("verdict", "M8", "answered", ANS, "--parts", "3")[1])
        self.assertEqual(tl.replay().msgs["M8"]["parts"], 3)
        for title in ("Lamp", "Crate"):
            self.add(title, "--from", "M9")
        self.assertEqual(len(tl.parts_warning(tl.replay(), ["M9"])), 1)                 # two tasks for three questions
        self.add("Oil", "--from", "M9")
        self.assertEqual(tl.parts_warning(tl.replay(), ["M9"]), [])                      # three tasks, three parts

    def test_question_marks_in_pasted_text_are_not_his_requests(self):
        self.assertEqual(tl.count_requests('is this ok? <pasted_content id="1"> a? b? c? </pasted_content id="1"> thanks'), 1)
        self.assertEqual(tl.count_requests('look <pasted_content id="1"> a? b? (cut at the cap)'), 0)
        self.assertEqual(tl.count_requests('what does <pasted_content mean? and why?'), 2)       # the words, not a tag

    def test_a_message_with_fewer_parts_than_requests_is_a_finding_for_three_days(self):
        self.write([user_human(SESSION, "m1", "1. fix the lamp 2. move the crate", 20)], mode="a")
        self.sync()
        self.call("verdict", "M8", "answered", ANS)
        self.assertIn("msg-parts", self.codes())
        self.at("2026-12-22T18:00:00Z")
        self.assertNotIn("msg-parts", self.codes())

    def test_the_kind_of_a_row_decides_the_proof_that_closes_it(self):
        self.add("What does it cost", "--kind", "question")
        self.add("Always do it so", "--kind", "rule")
        self.add("Real work")
        self.assertEqual(self.call("close", "T1", "--proof", "answer: short")[0], 1)
        self.assertEqual(self.call("close", "T1", "--proof", "answer: it costs about two units")[0], 0)
        self.assertEqual(self.call("close", "T2", "--proof", "answer: it costs about two units")[0], 1)       # a rule needs its file
        self.assertEqual(self.call("close", "T2", "--proof", "no-such-rule.md")[0], 1)
        with open(os.path.join(self.memory, "rule.md"), "w") as fh:
            fh.write("x")
        self.assertEqual(self.call("close", "T2", "--proof", "rule.md")[0], 0)
        self.assertEqual(self.call("close", "T3", "--proof", "answer: it costs about two units")[0], 1)       # a task needs a real proof
        self.assertEqual(self.call("close", "T3", "--proof", __file__)[0], 0)

    def test_closing_a_repeating_task_opens_the_next_one(self):
        self.assertEqual(self.add("Weekly check", "--every", "7d")[0], 0)
        self.assertEqual(self.add("Bad", "--every", "weekly")[0], 1)
        code, out = self.call("close", "T1", "--proof", __file__)
        self.assertIn("T2 opened", out)
        state = tl.replay()
        self.assertEqual((state.tasks["T2"]["title"], state.tasks["T2"]["state"], state.tasks["T2"]["due"], state.tasks["T2"]["every"]),
                         ("Weekly check", "open", "2026-12-25", "7d"))

    # -- what is captured
    def test_a_note_is_a_message_from_a_person_or_a_model_that_no_transcript_holds(self):
        code, out = self.call("note", "a request that came by phone")
        self.assertEqual(code, 0, out)
        row = tl.replay().msgs["M8"]
        self.assertEqual((row["src"], row["session"], row["verdict"]), ("note", "note", None))
        self.assertIn("M8", self.brief())
        self.assertEqual(self.call("note", "ab")[0], 1)
        self.assertEqual(self.sync()["new"], 0)

    def test_a_copy_of_a_message_in_a_forked_chat_is_one_row_not_two(self):
        rows = [user_human(OTHER, "f%d" % i, "request number %d about the thing" % i, i) for i in range(1, 4)]
        rows.append(user_human(OTHER, "f9", "a new request only here", 30))
        self.write(rows, session=OTHER)
        result = self.sync()
        self.assertEqual(result["new"], 1)
        self.assertEqual(len(self.msgs()), 8)
        self.assertEqual(self.sync()["new"], 0)
        os.remove(os.path.join(self.data, "sync-state.json"))                          # a lost cache: no duplicate either
        self.assertEqual(self.sync()["new"], 0)

    def test_the_adapter_table_holds_claude_and_a_second_reader_could_be_added(self):
        self.assertEqual([a["name"] for a in tl.ADAPTERS], ["claude"])
        self.assertEqual([os.path.basename(p) for _, p in tl.adapter_files()], [SESSION + ".jsonl"])

    def test_a_compaction_is_recorded_once_and_a_chat_that_got_no_brief_after_it_is_a_finding(self):
        row = {"type": "system", "subtype": "compact_boundary", "uuid": "c1", "sessionId": SESSION, "timestamp": ts(40),
               "isSidechain": False}
        self.write([row], mode="a")
        self.assertEqual(len(tl.replay().compacts), 0)
        self.sync()
        self.sync()
        self.assertEqual(len(tl.replay().compacts), 1)
        os.remove(os.path.join(self.data, "sync-state.json"))
        self.sync()
        self.assertEqual(len(tl.replay().compacts), 1)
        self.assertIn("compact-no-brief", self.codes())
        tl.log_run({"hook": "session-start", "session": SESSION, "source": "compact", "result": "pass", "at": "2026-12-18T10:41:00Z"})
        self.assertNotIn("compact-no-brief", self.codes())

    def test_a_typed_message_the_capture_missed_is_found_by_the_second_reader(self):
        self.assertNotIn("input-gap", self.codes())
        with open(self.transcript(), "a", encoding="utf-8", newline="\n") as fh:
            fh.write(json.dumps(user_human(SESSION, "late", "a request typed after the last sync", 50)) + "\n")
        findings = tl.run_audit(do_sync=False)[0]
        self.assertEqual([f["code"] for f in findings if f["code"] == "input-gap"], ["input-gap"])
        self.assertNotIn("input-gap", self.codes())                                  # the audit's own sync picks it up
        self.assertEqual(len(self.msgs()), 8)

    # -- the places that need no model
    def test_the_audit_writes_a_plain_page_that_needs_no_chat(self):
        long_text = "request <b>bold</b> " + "word " * 60
        self.write([user_human(SESSION, "h1", long_text, 31)], mode="a")
        tl.run_audit()
        with open(os.path.join(self.data, "board.html"), encoding="utf-8") as fh:
            page = fh.read()
        self.assertTrue(page.startswith("<!DOCTYPE html>"))
        self.assertNotIn("<script", page.lower())
        self.assertIn("viewport", page)
        self.assertNotIn("<b>bold", page)
        self.assertIn("&lt;b&gt;bold", page)
        self.assertNotIn("word " * 40, page)                                         # message text: 100 characters at most
        self.assertIn("Asked and finished per day", page)
        self.assertIn("M8", page)

    def test_the_status_line_for_a_tool_without_hooks(self):
        code, out = self.call("status")
        self.assertEqual(code, 0)
        self.assertIn("7 messages without a verdict", out)
        self.call("verdict", "M1-M7", "answered", ANS)
        self.assertIn("0 messages without a verdict, 0 overdue tasks, 0 back", self.call("status")[1])

    def test_the_restore_drill_restores_the_newest_copy_and_compares_it(self):
        self.call("verdict", "M1", "answered", ANS)
        code, out = self.call("restore-drill")
        self.assertEqual(code, 0, out)
        self.assertIn("OK", out)
        with open(os.path.join(self.backup, "ledger.jsonl"), "ab") as fh:
            fh.write(b"this is not an event\n")
        code, out = self.call("restore-drill")
        self.assertEqual(code, 1)
        self.assertIn("FAILED", out)
        self.assertIn("restore-drill", self.codes())
        self.assertEqual([n for n in os.listdir(tempfile.gettempdir()) if n.startswith("ledger-drill-")], [])

    def test_the_audit_task_exits_0_when_it_ran_and_the_issue_comments_again_at_an_age_step(self):
        self.assertEqual(self.cli("audit", "--exit0")[0], 0)
        self.assertEqual(self.cli("audit")[0], 1)
        calls = []

        def gh(args):
            calls.append(args)
            if args[:2] == ["issue", "list"]:
                return 0, "[]"
            if args[:2] == ["issue", "create"]:
                return 0, "https://github.com/x/y/issues/7"
            return 0, ""
        comments = lambda: len([c for c in calls if c[:2] == ["issue", "comment"]])
        self.at("2026-12-20T12:00:00Z")
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(len([c for c in calls if c[:2] == ["issue", "create"]]), 1)
        self.at("2026-12-20T13:00:00Z")
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(comments(), 0)                                              # the same set, the same step: said once
        self.at("2026-12-21T18:00:00Z")                                              # the findings passed an age step (3 days)
        tl.run_audit(issue=True, gh=gh)
        self.assertEqual(comments(), 1)


class Acceptance(Env):
    """The case that decides (maintainer, 2026-12-18): four requests were dropped when a big push took over the next day. Replay
    them with invented texts of the same shape, put a big program on top, move the clock forward: all four must come back with
    nobody and no model doing anything."""

    def setUp(self):
        super().setUp()
        with open(os.environ["LEVI_TASKS_SETTINGS"], "w") as fh:
            json.dump(Audit.HOOKS, fh)

    def at(self, stamp):
        os.environ["LEVI_TASKS_NOW"] = stamp

    def test_four_dropped_requests_come_back_by_themselves(self):
        rows = [user_human(SESSION, "a1", "keep the lantern oil count steady when the lamp rota changes", 5),
                user_human(SESSION, "b1", "adapt the shield timing to the foe pattern as it is seen", 5),
                user_human(SESSION, "b2", "wire the risk grid into the planner so it reads it", 10),
                user_human(SESSION, "b3", "sip a tonic when the pool is the pinch point of the plan", 15)]
        for row, (day, minute) in zip(rows, ((10, 5), (16, 5), (16, 10), (16, 15))):
            row["timestamp"] = ts(minute, 10, day)
        self.write(rows)
        # 1. 12-16: he typed them; the chat made a task for three of them (P1, a date) and judged nothing for the fourth.
        self.at("2026-12-16T22:00:00Z")
        self.sync()
        self.assertEqual(self.call("add", "Lantern oil count", "--next", "read the rota code", "--p", "1", "--due", "2026-12-24",
                                   "--from", "M1")[0], 0)
        self.assertEqual(self.call("add", "Shield timing", "--next", "find the pattern", "--p", "1", "--due", "2026-12-24",
                                   "--from", "M2", "--keep", "T1")[0], 0)
        self.assertEqual(self.call("add", "Risk grid wiring", "--next", "read the grid", "--p", "1", "--due", "2026-12-24",
                                   "--from", "M3", "--keep", "T1,T2")[0], 0)
        # the fourth message (M4) gets NO verdict and no task: the way it was dropped
        # 2. 12-17: a big program starts. The tool refuses it until each older task has a decision.
        self.at("2026-12-17T15:00:00Z")
        code, out = self.call("add", "All classes push", "--next", "wave one", "--p", "1", "--due", "2026-12-30", "--program")
        self.assertEqual(code, 1)
        self.assertTrue(all(t in out for t in ("T1", "T2", "T3")), out)
        self.assertEqual(len(tl.replay().tasks), 3)
        code, out = self.call("add", "All classes push", "--next", "wave one", "--p", "1", "--due", "2026-12-30", "--program",
                              "--park", "T1=2026-12-20", "--keep", "T2,T3")
        self.assertEqual(code, 0, out)
        # 3. the clock moves on; nobody touches the ledger, no model runs. A new chat starts on 12-23.
        self.at("2026-12-23T16:00:00Z")
        findings, _ = tl.run_audit()
        codes = {}
        for f in findings:
            codes.setdefault(f["code"], []).append(f["key"])
        with open(os.path.join(self.data, "board.html"), encoding="utf-8") as fh:
            board = fh.read()
        buf = io.StringIO()
        tl.run_hook("session-start", {"session_id": OTHER, "source": "startup"}, buf)
        brief = buf.getvalue()
        # T1 (parked until 12-20): back from parking, in the brief and on the board.
        self.assertIn("T1", brief.split("BACK FROM PARKING")[1].split("MESSAGES")[0])
        self.assertIn("parking-expired", codes)
        self.assertIn("back:T1", codes["parking-expired"])
        # T2 and T3 (kept, untouched while the program runs): findings by the audit, and the oldest open tasks of the brief.
        self.assertEqual(sorted(codes["displaced"]), ["displaced:T1", "displaced:T2", "displaced:T3"])
        oldest = brief.split("OLDEST OPEN TASKS")[1].split("\n", 4)
        self.assertTrue(all(t in " ".join(oldest) for t in ("T1", "T2", "T3")))
        # M4 (never judged): in the brief, in the audit, on the board.
        self.assertIn("M4", brief.split("MESSAGES WITHOUT A VERDICT")[1])
        self.assertIn("msg:M4", codes["msg-no-verdict"])
        for ident in ("T1", "T2", "T3", "M4"):
            self.assertIn(ident, board)
        self.assertEqual(len(tl.replay().msgs), 4)


class Review(Env):
    """The findings of the outside review of 2026-12-18 (docs/reference/task-ledger.md): one test, and one break-back, for each."""
    HOOKS = Audit.HOOKS

    def setUp(self):
        super().setUp()
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T18:00:00Z"
        self.settings(self.HOOKS)
        self.write([user_human(SESSION, "u1", "an old question", 1), assistant(SESSION, 2)])
        self.sync()
        self.call("verdict", "M1", "answered", ANS, "--note", "x")

    settings = Audit.settings
    codes = Audit.codes

    def texts(self):
        return [m["text"] for m in tl.replay().msgs.values()]

    def last_ids(self, n=1):
        return sorted(tl.replay().msgs, key=lambda i: int(i[1:]))[-n:]

    # -- 2: slash commands, IDE blocks and reminders
    def test_a_slash_command_with_arguments_is_recorded_and_a_bare_one_is_not(self):
        name = "<command-message>plan</command-message>\n<command-name>/plan</command-name>\n<command-args>fix the parser</command-args>"
        bare = "<command-name>/compact</command-name>\n<command-message>compact</command-message>\n<command-args></command-args>"
        out = "<local-command-stdout>Compacted</local-command-stdout>"
        self.write([user_human(SESSION, "c1", name, 10), user_human(SESSION, "c2", bare, 11), user_human(SESSION, "c3", out, 12)], mode="a")
        self.sync()
        self.assertIn("/plan fix the parser", self.texts())
        self.assertEqual(len([t for t in self.texts() if "compact" in t.lower() or "Compacted" in t]), 0)

    def test_an_ide_block_or_a_reminder_is_stripped_and_the_rest_of_his_words_are_kept(self):
        self.write([user_human(SESSION, "i1", "<ide_opened_file>foo.lua</ide_opened_file>\nfix line 42", 10),
                    user_human(SESSION, "i2", "<system-reminder>machine</system-reminder>\nthen do this", 11),
                    user_human(SESSION, "i3", "<ide_selection>x</ide_selection>", 12)], mode="a")
        self.sync()
        self.assertIn("fix line 42", self.texts())
        self.assertIn("then do this", self.texts())
        self.assertFalse([t for t in self.texts() if "foo.lua" in t or "machine" in t or "ide_" in t])

    # -- 19: Caveat only in the exact form
    def test_a_message_that_starts_with_caveat_is_his_unless_it_is_the_exact_machine_line(self):
        machine = "Caveat: The messages below were generated by the user while running local commands. DO NOT respond to them."
        self.write([user_human(SESSION, "v1", "Caveat: keep the old default", 10), user_human(SESSION, "v2", machine, 11),
                    user_human(SESSION, "v3", "", 12, images=1)], mode="a")
        self.sync()
        self.assertIn("Caveat: keep the old default", self.texts())
        self.assertFalse([t for t in self.texts() if t.startswith("Caveat: The messages below")])

    # -- 3: origin human first; a notice with list content
    def test_a_typed_message_that_mentions_a_task_id_is_his_and_makes_no_agent_event(self):
        text = "Why did <task-id>agent-1</task-id> with <status>completed</status> show up in the log?"
        self.write([user_human(SESSION, "k1", text, 10)], mode="a")
        self.sync()
        self.assertTrue([t for t in self.texts() if t.startswith("Why did")])
        self.assertNotIn("agent-1", tl.replay().agents)

    def test_a_task_notice_with_list_content_still_ends_the_agent(self):
        launched = {"type": "user", "uuid": "r1", "sessionId": SESSION, "timestamp": ts(5), "message": {"role": "user",
                    "content": [{"type": "tool_result", "tool_use_id": "toolu_1", "content": "x"}]},
                    "toolUseResult": {"agentId": "agent-9", "status": "async_launched", "isAsync": True}}
        notice = {"type": "user", "uuid": "n1", "sessionId": SESSION, "timestamp": ts(6), "origin": {"kind": "task-notification"},
                  "message": {"role": "user", "content": [{"type": "text", "text":
                              "<task-notification><task-id>agent-9</task-id><status>completed</status></task-notification>"}]}}
        self.write([launched, notice], mode="a")
        self.sync()
        self.assertEqual(tl.replay().agents["agent-9"]["end"]["status"], "completed")
        self.assertFalse([t for t in self.texts() if "agent-9" in t])

    # -- 8: the second reader
    def test_the_second_reader_sees_a_message_on_the_first_line_of_a_small_transcript(self):
        other = "33333333-aaaa-bbbb-cccc-000000000003"
        self.write([user_human(other, "f1", "the only line of a new chat", 30)], session=other)
        self.assertEqual(tl.newest_typed(tl.now_utc()).isoformat()[:16], "2026-12-18T10:30")

    def test_the_second_reader_leaves_out_what_a_timer_sent(self):
        prompt = "the cron prompt text again"
        self.write([assistant(SESSION, 40, [{"type": "tool_use", "id": "cr", "name": "CronCreate", "input": {"prompt": prompt}}]),
                    user_human(SESSION, "t1", prompt, 41)], mode="a")
        self.assertEqual(self.codes(do_sync=False).count("input-gap"), 0)

    # -- 19: the last reply is found behind a big screenshot
    def test_the_last_reply_is_found_behind_a_screenshot_bigger_than_the_first_window(self):
        big = user_human(SESSION, "big", "x" * 400000, 49)
        self.write([assistant(SESSION, 48), big], mode="a")
        self.assertIsNotNone(tl.last_assistant_time(self.transcript()))

    # -- 4: a failed backup is no fresh backup
    def test_a_failed_backup_keeps_the_time_of_the_last_good_one(self):
        path = os.path.join(self.data, "backup-last.json")
        with open(path, encoding="utf-8") as fh:
            good = json.load(fh)
        self.assertTrue(good["ok"])
        self.assertEqual(good["last_good"], good["at"])
        blocker = os.path.join(self.tmp, "a-file")
        with open(blocker, "w") as fh:
            fh.write("x")
        os.environ["LEVI_TASKS_BACKUP"] = os.path.join(blocker, "inside")           # a folder that cannot be made
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T20:00:00Z"
        self.call("add", "Another thing", "--next", "go")
        with open(path, encoding="utf-8") as fh:
            failed = json.load(fh)
        self.assertFalse(failed["ok"])
        self.assertTrue(failed["error"])
        self.assertEqual(failed["at"], "2026-12-18T20:00:00Z")
        self.assertEqual(failed["last_good"], good["last_good"], "the last good backup keeps its own time")
        self.assertIn("backup-failed", self.codes(do_sync=False))


    # -- helpers for the issue tests
    def fake_gh(self, calls, state="OPEN", listed="[]"):
        def gh(args):
            calls.append(args)
            if args[:2] == ["issue", "list"]:
                return 0, listed
            if args[:2] == ["issue", "view"]:
                return 0, json.dumps({"state": state})
            if args[:2] == ["issue", "create"]:
                return 0, "https://github.com/x/y/issues/41"
            return 0, ""
        return gh

    def body_of(self, calls):
        return " ".join(" ".join(c) for c in calls if c[:2] in (["issue", "create"], ["issue", "comment"]))

    # -- 5: the same proof check as close; nothing private in the issue
    def test_a_closed_question_and_a_closed_rule_are_not_a_proof_gone(self):
        self.call("add", "What is the answer", "--next", "answer it", "--kind", "question")
        self.assertEqual(self.call("close", "T1", "--proof", "answer: the answer was given in the chat")[0], 0)
        with open(os.path.join(self.memory, "a-rule.md"), "w") as fh:
            fh.write("x")
        self.call("add", "A rule to keep", "--next", "write it", "--kind", "rule")
        self.assertEqual(self.call("close", "T2", "--proof", "a-rule.md")[0], 0)
        self.assertNotIn("proof-gone", self.codes())
        os.remove(os.path.join(self.memory, "a-rule.md"))
        findings, _ = tl.run_audit()
        self.assertEqual([f["key"] for f in findings if f["code"] == "proof-gone"], ["proof:T2"])      # the rule file is gone: now it is

    def test_the_issue_holds_ids_and_titles_never_a_proof_a_path_or_his_words(self):
        his = "a-private-sentence-of-his-typed-today"
        self.write([user_human(SESSION, "u2", his, 20)], mode="a")
        self.call("add", "A question", "--next", "answer it", "--kind", "question")
        self.call("close", "T1", "--proof", "answer: the private answer text of the question")
        self.settings({})                                                              # hook-missing: its text names the settings file
        calls = []
        os.environ["LEVI_TASKS_NOW"] = "2026-12-19T12:30:00Z"
        tl.run_audit(issue=True, gh=self.fake_gh(calls))
        body = self.body_of(calls)
        self.assertIn("hook-missing", body)
        self.assertIn("msg-no-verdict", body)
        for private in (his, "private answer text", self.tmp, "settings.json", "ledger-test-", "Users"):
            self.assertNotIn(private, body)

    def test_a_title_with_a_secret_is_redacted_in_a_finding(self):
        secret = "sk" + "-" + "a1b2c3d4e5f6g7h8i9j0k1l2"
        self.call("add", "Use %s now" % secret, "--next", "go", "--due", "2026-12-10", "--p", "1")
        findings, _ = tl.run_audit()
        self.assertTrue([f for f in findings if f["code"] == "task-overdue"])
        self.assertFalse([f for f in findings if secret in f["text"]])
        self.assertNotIn(secret, tl.public_line({"code": "task-overdue", "text": "T1 (Use %s now) is overdue" % secret}))

    # -- 12: a closed issue, gh output, no needless call
    def test_a_closed_issue_is_found_and_a_new_one_opened_while_the_findings_stay(self):
        self.write([user_human(SESSION, "u2", "an open request", 20)], mode="a")
        calls = []
        os.environ["LEVI_TASKS_NOW"] = "2026-12-19T12:30:00Z"
        tl.run_audit(issue=True, gh=self.fake_gh(calls))
        self.assertEqual(len([c for c in calls if c[:2] == ["issue", "create"]]), 1)
        os.environ["LEVI_TASKS_NOW"] = "2026-12-21T12:30:00Z"
        tl.run_audit(issue=True, gh=self.fake_gh(calls, state="CLOSED"))
        self.assertEqual(len([c for c in calls if c[:2] == ["issue", "view"]]), 1)
        self.assertEqual(len([c for c in calls if c[:2] == ["issue", "create"]]), 2, "he closed it: the findings are still there")

    def test_gh_output_is_stdout_only_when_it_worked(self):
        class Done:
            returncode, stdout, stderr = 0, "[]\n", "a warning of gh\n"
        real = tl.subprocess.run
        tl.subprocess.run = lambda *a, **k: Done()
        try:
            self.assertEqual(tl.gh_run(["issue", "list"]), (0, "[]"))
            Done.returncode = 1
            code, out = tl.gh_run(["issue", "list"])
            self.assertEqual(code, 1)
            self.assertIn("a warning of gh", out)
        finally:
            tl.subprocess.run = real

    def test_no_gh_call_at_all_while_nothing_is_old_enough_for_an_issue(self):
        calls = []
        tl.run_audit(issue=True, gh=self.fake_gh(calls))                              # no finding
        self.write([user_human(SESSION, "u2", "young request", 59)], mode="a")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T13:30:00Z"                           # a finding, but not 24 h old
        tl.run_audit(issue=True, gh=self.fake_gh(calls))
        self.assertEqual(calls, [])

    # -- 14: a folder is no proof
    def test_a_folder_is_no_proof_and_no_rule_file(self):
        os.makedirs(os.path.join(self.repo, "tools"))
        for proof in (".", "tools", self.repo):
            self.assertFalse(tl.check_proof(proof)[0], proof)
            self.assertFalse(tl.rule_file_exists(proof), proof)
        with open(os.path.join(self.repo, "tools", "real.py"), "w") as fh:
            fh.write("x")
        self.assertTrue(tl.check_proof("tools/real.py")[0])
        self.call("add", "Task one", "--next", "go")
        self.assertEqual(self.call("close", "T1", "--proof", ".")[0], 1)

    # -- 15: an errored session-start run is no brief
    def test_a_session_start_run_that_failed_is_no_brief_after_a_compaction(self):
        row = {"type": "system", "subtype": "compact_boundary", "uuid": "c1", "sessionId": SESSION, "timestamp": ts(40), "isSidechain": False}
        self.write([row], mode="a")
        self.sync()
        tl.log_run({"hook": "session-start", "session": SESSION, "source": "compact", "result": "error", "at": "2026-12-18T10:41:00Z"})
        self.assertIn("compact-no-brief", self.codes())
        tl.log_run({"hook": "session-start", "session": SESSION, "source": "compact", "result": "partial", "at": "2026-12-18T10:42:00Z"})
        self.assertNotIn("compact-no-brief", self.codes())

    def test_a_compaction_from_before_the_hook_was_installed_is_no_finding(self):
        row = {"type": "system", "subtype": "compact_boundary", "uuid": "c1", "sessionId": SESSION, "timestamp": ts(40), "isSidechain": False}
        self.write([row], mode="a")
        self.sync()
        self.assertIn("compact-no-brief", self.codes())
        tl.log_run({"hook": "session-start", "session": "another", "source": "startup", "result": "pass", "at": "2026-12-18T10:50:00Z"})
        self.assertNotIn("compact-no-brief", self.codes())

    def test_in_a_long_run_file_the_install_is_still_the_first_row(self):
        row = {"type": "system", "subtype": "compact_boundary", "uuid": "c1", "sessionId": SESSION, "timestamp": ts(40), "isSidechain": False}
        self.write([row], mode="a")
        self.sync()
        tl.log_run({"hook": "session-start", "session": "another", "source": "startup", "result": "pass", "at": "2026-12-18T09:00:00Z"})
        with open(tl.runs_path(), "a", encoding="utf-8", newline="\n") as fh:
            fh.write((json.dumps({"hook": "stop", "session": "another", "pad": "x" * 900, "at": "2026-12-18T10:45:00Z"}) + "\n") * 450)
        tl.log_run({"hook": "session-start", "session": "another", "source": "startup", "result": "pass", "at": "2026-12-18T10:50:00Z"})
        self.assertIn("compact-no-brief", self.codes())

    def test_a_redirected_ledger_never_names_the_real_view_or_backup(self):
        for key in ("LEVI_TASKS_VIEW", "LEVI_TASKS_BACKUP", "CLAUDE_PROJECTS_DIR"):
            os.environ.pop(key, None)                                        # setUp's cleanup restores them
        home = os.path.normcase(tl.HOME)
        for path in (tl.view_path(), tl.backup_dir()):
            self.assertTrue(os.path.normcase(path).startswith(os.path.normcase(self.tmp)), path)
        os.environ.pop("LEVI_TASKS")
        self.assertFalse(tl.redirected())
        for path in (tl.view_path(), tl.backup_dir()):                        # the paths only: nothing is written here
            self.assertTrue(os.path.normcase(path).startswith(home), path)

    # -- 17: the code does what the document says
    def test_answered_needs_an_answer_or_a_proof_and_context_needs_a_message(self):
        self.write([user_human(SESSION, "u2", "second request", 20), user_human(SESSION, "u3", "third request", 21)], mode="a")
        self.sync()
        merged, _ = self.git_repo()
        for words in (("M2", "answered"), ("M2", "answered", "answer: short"), ("M2", "answered", "no-such-proof-anywhere"),
                      ("M2", "context"), ("M2", "context", "--of", "M2"), ("M2", "context", "--of", "M99")):
            self.assertEqual(self.call("verdict", *words)[0], 1, words)
        for words in (("M2", "answered", "answer: it was explained in the chat"), ("M2", "answered", merged),
                      ("M3", "context", "--of", "M2")):
            self.assertEqual(self.call("verdict", *words)[0], 0, words)
        self.assertEqual(tl.replay().msgs["M3"]["verdict"]["of"], "M2")

    # -- 21: ids in any case; the board is written under the lock
    def test_an_id_in_lower_case_works_for_update_close_and_drop(self):
        self.call("add", "Task one", "--next", "go")
        self.call("add", "Task two", "--next", "go")
        self.call("add", "Task three", "--next", "go")
        self.assertEqual(self.call("update", "t1", "--note", "n")[0], 0)
        self.assertEqual(self.call("drop", "t2", "--reason", "not needed")[0], 0)
        with open(os.path.join(self.repo, "x.txt"), "w") as fh:
            fh.write("x")
        self.assertEqual(self.call("close", "t3", "--proof", "x.txt")[0], 0)
        self.assertEqual(tl.replay().tasks["T3"]["state"], "done")
        self.assertEqual(tl.replay().tasks["T2"]["state"], "dropped")

    def test_the_view_and_the_board_are_written_under_the_lock(self):
        held = []
        real = tl.render_after_write

        def probe(state, why):
            try:
                with tl.Lock(tl.data_dir(), 0.2):
                    held.append(False)
            except tl.LockTimeout:
                held.append(True)
            return real(state, why)
        tl.render_after_write = probe
        try:
            tl.run_audit(do_sync=False)
        finally:
            tl.render_after_write = real
        self.assertEqual(held, [True])

    # -- 13: the guards of add hold for update
    def test_update_holds_the_guards_of_add(self):
        self.call("add", "Urgent one", "--next", "go", "--p", "1", "--due", "2030-01-01")        # T1
        self.call("add", "Plain two", "--next", "go")                                            # T2, P2
        code, out = self.call("update", "T1", "--due", "clear")
        self.assertEqual(code, 1, out)
        self.assertIn("needs --due", out)
        code, out = self.call("update", "T2", "--p", "1", "--due", "2030-01-02")                 # raising it displaces the older T1
        self.assertEqual(code, 1, out)
        self.assertIn("displace", out)
        self.assertEqual(self.call("update", "T2", "--p", "1", "--due", "2030-01-02", "--keep", "T1")[0], 0)

    def test_a_running_p2_cannot_be_raised_to_p1_past_the_limit_of_running_p1_tasks(self):
        ids = []
        for n in range(3):
            args = ["add", "Urgent %d" % n, "--next", "go", "--p", "1", "--due", "2030-01-01"]
            if ids:
                args += ["--keep", ",".join(ids)]
            self.assertEqual(self.call(*args)[0], 0)
            ids.append("T%d" % (n + 1))
            self.assertEqual(self.call("update", ids[-1], "--state", "running")[0], 0)
        self.call("add", "Plain", "--next", "go")                                                # T4, P2
        self.assertEqual(self.call("update", "T4", "--state", "running")[0], 0)
        code, out = self.call("update", "T4", "--p", "1", "--due", "2030-01-02", "--keep", ",".join(ids))
        self.assertEqual(code, 1, out)
        self.assertIn("already running", out)

    # -- 9: the same chat: the uuid decides; another chat: the millisecond and the whole text, or the picture
    def img_row(self, session, uuid, minute, data, ms=0):
        when = ts(minute).replace(".000Z", ".%03dZ" % ms)
        return {"type": "user", "uuid": uuid, "sessionId": session, "timestamp": when, "isSidechain": False,
                "origin": {"kind": "human"}, "turnOrigin": "human",
                "message": {"role": "user", "content": [{"type": "image", "source": {"type": "base64", "data": data}}]}}

    def test_two_messages_of_one_chat_in_one_second_with_the_same_words_are_two_rows(self):
        self.write([user_human(OTHER, "s1", "yes", 20), user_human(OTHER, "s2", "yes", 20)], session=OTHER)
        self.assertEqual(self.sync()["new"], 2)

    def test_a_copy_in_another_chat_is_no_new_row_but_another_millisecond_or_more_words_are(self):
        third, fourth = "33333333-aaaa-bbbb-cccc-000000000003", "44444444-aaaa-bbbb-cccc-000000000004"
        long = "the same first part of a long request " * 12
        self.write([user_human(OTHER, "o1", "hello there", 20), user_human(OTHER, "o2", long + "ends this way", 21)], session=OTHER)
        self.assertEqual(self.sync()["new"], 2)
        later = dict(user_human(third, "t1", "hello there", 20), timestamp=ts(20).replace(".000Z", ".500Z"))
        copy = user_human(third, "t2", long + "ends this way", 21)
        other_end = user_human(third, "t3", long + "ends another way", 21)       # the first 300 characters are the same, the end is not
        self.write([user_human(third, "t0", "hello there", 20), later, copy, other_end], session=third)
        self.assertEqual(self.sync()["new"], 2, "t0 is a copy and t2 is a copy; the other millisecond and the other end are new")
        self.assertEqual(sorted(m["text"][-12:].strip() for m in self.msgs().values() if m["session"] == third), ["another way", "hello there"])

    def test_a_picture_only_message_is_a_copy_only_with_the_same_picture(self):
        third, fourth = "33333333-aaaa-bbbb-cccc-000000000003", "44444444-aaaa-bbbb-cccc-000000000004"
        self.write([self.img_row(OTHER, "i1", 30, "AAAA")], session=OTHER)
        self.assertEqual(self.sync()["new"], 1)
        self.write([self.img_row(third, "i2", 30, "AAAA")], session=third)
        self.assertEqual(self.sync()["new"], 0, "the same picture at the same millisecond: a copy")
        self.write([self.img_row(fourth, "i3", 30, "BBBB")], session=fourth)
        self.assertEqual(self.sync()["new"], 1, "another picture is another message")

    # -- 10: a secret in a typed text: one row, not two
    def test_a_text_with_a_secret_is_one_row_when_a_queue_removal_follows(self):
        text = "use this key %s please" % ("sk" + "-" + "a1b2c3d4e5f6g7h8i9j0k1l2")
        self.write([att_human(SESSION, "q1", text, 20), qop(SESSION, "remove", text, 20)], mode="a")
        self.sync()
        self.assertEqual(len([m for m in self.msgs().values() if "use this key" in m["text"]]), 1)

    # -- 18: one file, however its path is written; a partial sync is no last sync
    @unittest.skipUnless(os.name == "nt", "paths ignore case on Windows only")
    def test_an_extra_transcript_path_in_another_case_is_the_same_file(self):
        result = self.sync(extra=[self.transcript().swapcase()])
        self.assertEqual(result["files"], 1)

    def test_a_sync_that_could_not_take_the_lock_is_partial_and_no_last_sync(self):
        before = tl.load_sync_state().get("last_sync")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T19:00:00Z"
        with tl.Lock(self.data):
            result = tl.sync(lock_wait=0.2)
        self.assertTrue(result["partial"] and result["locked"])
        self.assertEqual(tl.load_sync_state().get("last_sync"), before)
        tl.sync()
        self.assertEqual(tl.load_sync_state().get("last_sync"), "2026-12-18T19:00:00Z")

    def test_a_sync_that_ran_out_of_time_is_partial_and_no_last_sync(self):
        third = "33333333-aaaa-bbbb-cccc-000000000003"
        self.write([{"type": "progress", "n": n} for n in range(700)], session=third)           # 700 lines: the clock is read at line 500
        before = tl.load_sync_state().get("last_sync")
        os.environ["LEVI_TASKS_NOW"] = "2026-12-18T19:00:00Z"
        result = tl.sync(budget=0.000001)
        self.assertTrue(result["partial"])
        self.assertFalse(result["locked"])
        self.assertEqual(tl.load_sync_state().get("last_sync"), before)

    # -- 20: a transcript that was rewritten is read again from its start
    def test_a_transcript_rewritten_to_the_same_size_or_a_bigger_one_is_read_again(self):
        third = "33333333-aaaa-bbbb-cccc-000000000003"
        self.write([user_human(third, "w1", "alpha one request", 20)], session=third)
        self.assertEqual(self.sync()["new"], 1)
        self.write([user_human(third, "w2", "bravo two request", 20)], session=third)           # the same size, other words
        self.assertEqual(os.path.getsize(self.transcript(third)), tl.load_sync_state()["files"][
            self.transcript(third).replace("\\", "/")]["size"])
        self.assertEqual(self.sync()["new"], 1)
        self.write([user_human(third, "w3", "charlie three request", 21), user_human(third, "w4", "delta four request", 22),
                    user_human(third, "w5", "echo five request", 23)], session=third)           # bigger, and not the same start
        self.assertEqual(self.sync()["new"], 3)

    # -- 7: the hooks: a lock or a budget that ran out is never a pass
    def test_the_stop_hook_logs_partial_and_not_pass_when_the_lock_runs_out(self):
        saved = tl.HOOK_LOCK_WAIT
        tl.HOOK_LOCK_WAIT = 0.3
        try:
            with tl.Lock(self.data):
                started = time.monotonic()
                code, out = self.hook("stop", {"session_id": SESSION, "transcript_path": self.transcript()})
                took = time.monotonic() - started
        finally:
            tl.HOOK_LOCK_WAIT = saved
        row = tl.read_runs()[-1]
        self.assertEqual((code, row["hook"], row["result"]), (0, "stop", "partial"), row)
        self.assertLess(took, 5)

    def test_the_session_start_hook_still_prints_the_brief_and_logs_partial_when_the_lock_runs_out(self):
        saved = tl.HOOK_LOCK_WAIT
        tl.HOOK_LOCK_WAIT = 0.3
        try:
            with tl.Lock(self.data):
                code, out = self.hook("session-start", {"session_id": SESSION})
        finally:
            tl.HOOK_LOCK_WAIT = saved
        self.assertTrue(out.strip())
        self.assertEqual(tl.read_runs()[-1]["result"], "partial")

    def run_wrapper(self, main_text):
        """Run the hook command that `install` prints, against a main file with the given text (None: no file)."""
        main = os.path.join(self.tmp, "fake_main.py").replace("\\", "/")
        if main_text is not None:
            with open(main, "w") as fh:
                fh.write(main_text)
        argv = shlex.split(tl.hook_command(main, "stop"))
        argv[0] = sys.executable
        return subprocess.run(argv, capture_output=True, encoding="utf-8", timeout=60, env=dict(os.environ))

    def test_the_hook_command_writes_an_error_row_and_exits_0_when_the_file_is_missing_or_broken(self):
        for text in (None, "def broken(:\n", "raise RuntimeError('boom')\n"):
            before = len(tl.read_runs())
            done = self.run_wrapper(text)
            self.assertEqual(done.returncode, 0, (text, done.stderr))
            rows = tl.read_runs()
            self.assertEqual(len(rows), before + 1, text)
            self.assertEqual((rows[-1]["hook"], rows[-1]["result"]), ("stop", "error"))
        self.assertIn("boom", rows[-1]["detail"])
        before = len(tl.read_runs())
        self.assertEqual(self.run_wrapper("pass\n").returncode, 0)
        self.assertEqual(len(tl.read_runs()), before, "a file that runs is no error")

    def test_a_sync_takes_the_lock_once_for_each_file_and_not_once_for_the_whole_scan(self):
        for n in range(3):
            session = "5555555%d-aaaa-bbbb-cccc-000000000005" % n
            self.write([user_human(session, "p%d" % n, "request number %d here" % n, 20 + n)], session=session)
        entered = []
        real = tl.Ledger.__enter__

        def counting(this):
            entered.append(1)
            return real(this)
        tl.Ledger.__enter__ = counting
        try:
            self.assertEqual(self.sync()["new"], 3)
        finally:
            tl.Ledger.__enter__ = real
        self.assertGreaterEqual(len(entered), 4)                       # one for each file that changed, and one for the last sync

    # -- 11: the drill tests the copy that is restored from
    def test_the_restore_drill_tests_backup_ledger_jsonl_and_not_the_newest_file(self):
        junk = os.path.join(self.backup, "ledger-2026-12-17.jsonl")
        with open(junk, "wb") as fh:
            fh.write(b"not an event\n")
        future = time.time() + 3600
        os.utime(junk, (future, future))
        result = tl.restore_drill()
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["file"], "ledger.jsonl")

    def test_the_restore_drill_of_a_new_empty_ledger_is_fine(self):
        open(os.path.join(self.data, "ledger.jsonl"), "wb").close()
        open(os.path.join(self.backup, "ledger.jsonl"), "wb").close()
        self.assertTrue(tl.restore_drill()["ok"])

    def test_a_drill_that_cannot_take_the_lock_says_so_and_writes_no_result(self):
        path = os.path.join(self.data, "restore-drill.json")
        if os.path.exists(path):
            os.remove(path)
        with tl.Lock(self.data):
            result = tl.restore_drill(wait=0.2)
        self.assertFalse(result["ok"])
        self.assertIn("locked", result["problem"])
        self.assertFalse(os.path.exists(path))

    # -- 6: the install text is PowerShell, with the settings of wade_report
    def test_the_install_text_registers_the_task_with_powershell_and_the_script_agrees(self):
        text = tl.install_text()
        with open(os.path.join(HERE, "register_task_ledger.ps1"), encoding="utf-8") as fh:
            script = fh.read()
        for part in (text, script):
            for word in ("Register-ScheduledTask", "-StartWhenAvailable", "-AllowStartIfOnBatteries", "-DontStopIfGoingOnBatteries",
                         "-MultipleInstances IgnoreNew", "-ExecutionTimeLimit", "-WorkingDirectory", "pythonw.exe", "audit --issue --exit0"):
                self.assertIn(word, part)
            self.assertNotIn("--log", part)
            self.assertNotIn("schtasks", part)
        self.assertIn("register_task_ledger.ps1", text)


if __name__ == "__main__":
    unittest.main(verbosity=1)
