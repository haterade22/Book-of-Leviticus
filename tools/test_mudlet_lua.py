"""Tests of tools/mudlet_lua.py against a small server of our own. Nothing reaches Mudlet."""
import contextlib
import http.server
import io
import json
import os
import sys
import tempfile
import threading
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mudlet_lua  # noqa: E402

TOKEN = "not-a-real-token"


class Server(http.server.BaseHTTPRequestHandler):
    reply, seen = (200, ""), {}

    def do_POST(self):
        Server.seen = {"head": dict(self.headers), "body": json.loads(self.rfile.read(int(self.headers["Content-Length"])))}
        code, text = Server.reply
        self.send_response(code)
        self.end_headers()
        self.wfile.write(text.encode("utf-8"))

    def log_message(self, *a):
        pass


def result(text, failed=False):
    return json.dumps({"jsonrpc": "2.0", "id": 1, "result": {"content": [{"type": "text", "text": text}], "isError": failed}})


class MudletLua(unittest.TestCase):
    def setUp(self):
        self.server = http.server.HTTPServer(("127.0.0.1", 0), Server)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.dir = tempfile.TemporaryDirectory()
        self.lua = os.path.join(self.dir.name, "q.lua")
        config = os.path.join(self.dir.name, "c.json")
        with open(self.lua, "w", encoding="utf-8") as f:
            f.write("print(1)")
        with open(config, "w", encoding="utf-8") as f:
            json.dump({"port": self.server.server_port, "token": TOKEN}, f)
        self.saved, mudlet_lua.CONFIG = mudlet_lua.CONFIG, config

    def tearDown(self):
        mudlet_lua.CONFIG = self.saved
        self.server.shutdown()
        self.server.server_close()
        self.dir.cleanup()

    def run_tool(self, reply, *more):
        Server.reply = reply
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = mudlet_lua.main([self.lua, *more])
        self.assertNotIn(TOKEN, out.getvalue())
        return code, out.getvalue()

    def test_the_answer_plain_and_as_an_event(self):
        self.assertEqual(self.run_tool((200, result("one\u2192two")), "Prof"), (0, "one\u2192two\n"))
        self.assertEqual(Server.seen["body"]["params"]["arguments"], {"code": "print(1)", "profile": "Prof"})
        self.assertEqual(Server.seen["head"]["Authorization"], "Bearer " + TOKEN)
        self.assertEqual(self.run_tool((200, "event: message\ndata: " + result("x") + "\n"))[1], "x\n")

    def test_a_lua_error_is_1_and_a_refusal_is_2(self):
        self.assertEqual(self.run_tool((200, result("Lua error", True)))[0], 1)
        self.assertEqual(self.run_tool((401, "no"))[0], 2)
        self.assertEqual(self.run_tool((200, "no json"))[0], 2)
        self.assertEqual(self.run_tool((200, "{}"))[0], 2)
        mudlet_lua.CONFIG = os.path.join(self.dir.name, "none.json")
        self.assertEqual(self.run_tool((200, ""))[0], 2)

    def test_never_through_a_proxy(self):
        old = os.environ.get("http_proxy")
        os.environ["http_proxy"] = "http://127.0.0.1:9"
        try:
            self.assertEqual(self.run_tool((200, result("x")))[0], 0)
        finally:
            os.environ.pop("http_proxy") if old is None else os.environ.__setitem__("http_proxy", old)


if __name__ == "__main__":
    unittest.main()
