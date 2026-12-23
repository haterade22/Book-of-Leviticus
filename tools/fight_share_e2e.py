"""The whole way of a shared fight, with an invented fight: recorder -> cleaning -> upload -> Discord post -> delete.

    python -B tools/fight_share_e2e.py              # all scenarios; exit 0 = all pass, 1 = a failure, 2 = NOT RUN (no lupa)
    python -B tools/fight_share_e2e.py --qt         # the same over Qt's own network code, the library in Mudlet (needs PySide6)
    python -B tools/fight_share_e2e.py --show DIR   # also write what a reader would see: paste.txt and discord.txt

The REAL scripts run in Lua 5.1 (misc_scripts/026_Fight_Log.lua and 053_Fight_Share.lua). Their requests go over real HTTP to a
server on 127.0.0.1 that plays ada-young and Discord, checks each request against the contract, and can fail on purpose. NOTHING
leaves this machine: a request to any other host is refused here. The token and the webhook are built in this file and are no real ones.
src_new/tests/test_fight_share.lua tests the same scripts with mocked requests; this file tests what the mocks take for granted.

What it cannot prove: that ada-young and Discord themselves take the request (docs/live-checks.md 680-683: the first real click), and
Mudlet's own binding between postHTTP and Qt.
"""
import json
import os
import re
import shutil
import sys
import tempfile
import threading
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN = "tok_" + "E2EFAKE99" * 3                       # built, not written: the secret scan reads literal tokens
HOOK_ID, THREAD = "1" + "23456789" * 2 + "0", "9" + "87654321" * 2 + "0"
HOOK_TOKEN = "E2Efake_" + "Zz0-" * 15
HOSTS = {"ada-young.com": "ada", "discord.com": "discord"}

# Qt's text for a refused request (seen with --qt on 2026-12-18, Qt 6.12.1): 401 is the odd one.
QT_401 = "Host requires authentication"


class Server:
    """ada-young and Discord. `plan[site]` is a list of answers to give first; after them the normal answer."""

    def __init__(self):
        self.calls, self.faults, self.plan, self.pastes, self.messages = [], [], {"ada": [], "discord": []}, {}, []
        self.gate = threading.Event()
        outer = self

        class H(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def log_message(self, *a):
                pass

            def answer(self, code, body=b"", headers=None, reason=None):
                self.send_response(code, reason)
                for k, v in (headers or {}).items():
                    self.send_header(k, v)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def handle_one(self):
                raw = self.rfile.read(int(self.headers.get("Content-Length") or 0))
                _, site, rest = self.path.split("/", 2)
                outer.calls.append((site, self.command, "/" + rest))
                good = outer.check(site, self.command, "/" + rest, self.headers, raw)
                step = outer.plan[site].pop(0) if outer.plan[site] else None
                if step == "drop":                     # taken, and the connection dies before the answer
                    good()
                    self.close_connection = True
                    self.connection.shutdown(2)
                    return
                if step == "hold":                     # taken, the answer comes late
                    ans = good()
                    outer.gate.wait(20)
                    return self.answer(*ans)
                if step == "portal":
                    return self.answer(200, b"<html>Please log in to this network</html>", {"Content-Type": "text/html"})
                if step:
                    code, headers = step
                    return self.answer(code, b'{"message":"refused on purpose"}', headers)
                return self.answer(*good())

            do_POST = do_DELETE = do_GET = handle_one

        self.http = ThreadingHTTPServer(("127.0.0.1", 0), H)
        self.http.daemon_threads = True
        self.base = "http://127.0.0.1:%d" % self.http.server_port
        threading.Thread(target=self.http.serve_forever, daemon=True).start()

    def need(self, ok, what):
        if not ok:
            self.faults.append(what)

    def check(self, site, method, path, headers, raw):
        """The contract of one request. Returns the function that does the work and gives (code, body, headers)."""
        url = urllib.parse.urlsplit(path)
        js = {"Content-Type": "application/json"}
        if site == "ada":
            self.need(headers.get("Authorization") == "Bearer " + TOKEN, "ada: wrong Authorization header")
            if method == "DELETE":
                pid = url.path.rsplit("/", 1)[1]
                self.need(url.path.startswith("/pastebin/api/v1/"), "ada: delete path " + url.path)
                return lambda: (200, b'{"success":true}', js) if self.pastes.pop(pid, None) else (404, b"{}", js)
            self.need(method == "POST" and url.path == "/pastebin/api/v1/create", "ada: %s %s" % (method, url.path))
            self.need(headers.get("Content-Type") == "application/json", "ada: Content-Type")
            d = self.load(raw, "ada")
            self.need(set(d) <= {"content", "title", "tags", "format"} and d.get("content"), "ada: keys %s" % sorted(d))
            self.need(0 < len(d.get("title", "")) <= 50, "ada: title length")
            tags = d.get("tags", "").split()
            self.need(len(tags) <= 15 and all(len(t) <= 15 for t in tags), "ada: tags")

            def create():
                pid = "fake%d" % (len(self.calls))
                self.pastes[pid] = d
                return 201, json.dumps({"success": True, "paste_id": pid, "url": "https://ada-young.com/pastebin/" + pid}).encode(), js
            return create
        q = urllib.parse.parse_qs(url.query)
        self.need(method == "POST" and url.path == "/api/v10/webhooks/%s/%s" % (HOOK_ID, HOOK_TOKEN), "discord: %s path" % method)
        self.need(q.get("thread_id") == [THREAD] and q.get("wait") == ["true"], "discord: query")
        self.need(headers.get("Content-Type") == "application/json", "discord: Content-Type")
        self.need(headers.get("Authorization") is None, "discord: the ada token header was sent to Discord")
        d = self.load(raw, "discord")
        self.need(set(d) == {"content", "allowed_mentions"}, "discord: keys %s" % sorted(d))
        self.need(d.get("allowed_mentions") == {"parse": []}, "discord: a name could ping somebody")
        self.need(0 < len(d.get("content", "")) <= 2000 and "\n" not in d.get("content", ""), "discord: content")

        def post():
            self.messages.append(d.get("content"))
            return 200, json.dumps({"id": "15" + "0" * 16 + str(len(self.messages)), "content": d.get("content")}).encode(), js
        return post

    def load(self, raw, site):
        try:
            d = json.loads(raw.decode("utf-8"))
        except ValueError as e:
            self.faults.append("%s: the body is not JSON: %s" % (site, e))
            return {}
        return d if isinstance(d, dict) else {}


class Net:
    """postHTTP and deleteHTTP as Mudlet gives them: they return at once, and the answer is an event later (pump)."""

    def __init__(self, server, qt):
        self.server, self.done, self.open, self.offline = server, [], 0, False
        self.qt = None
        if qt:
            from PySide6 import QtCore, QtNetwork
            self.C, self.N = QtCore, QtNetwork
            self.qt = QtCore.QCoreApplication.instance() or QtCore.QCoreApplication([])
            Net.man = getattr(Net, "man", None) or QtNetwork.QNetworkAccessManager()     # one for all runs, as in Mudlet

    def local(self, url):
        u = urllib.parse.urlsplit(url)
        if u.scheme != "https" or u.hostname not in HOSTS:
            raise RuntimeError("the test refuses a request to " + str(u.hostname))
        base = "http://127.0.0.1:9" if self.offline else self.server.base      # port 9: nobody listens
        return "%s/%s%s%s" % (base, HOSTS[u.hostname], u.path, "?" + u.query if u.query else "")

    def send(self, method, data, url, headers):
        local = self.local(url)
        hs = {str(k): str(v) for k, v in headers.items()} if headers else {}
        body = data.encode("latin-1") if isinstance(data, str) else data
        self.open += 1
        if self.qt:
            req = self.N.QNetworkRequest(self.C.QUrl(local))
            for k, v in hs.items():
                req.setRawHeader(k.encode(), v.encode())
            rep = self.man.post(req, body) if method == "POST" else self.man.deleteResource(req)

            def finished():
                ok = rep.error() == self.N.QNetworkReply.NetworkError.NoError
                heads = {bytes(k.data()).decode(): bytes(rep.rawHeader(bytes(k.data()).decode()).data()).decode() for k in rep.rawHeaderList()}
                text = bytes(rep.readAll().data()).decode("latin-1")
                self.done.append((method, ok, None if ok else rep.errorString().replace(local, url), url, text, heads))
                rep.deleteLater()
            rep.finished.connect(finished)
        else:
            threading.Thread(target=self.urllib, args=(method, body, local, url, hs), daemon=True).start()

    def urllib(self, method, body, local, url, hs):
        try:
            with urllib.request.urlopen(urllib.request.Request(local, body, hs, method=method), timeout=25) as r:
                self.done.append((method, True, None, url, r.read().decode("latin-1"), dict(r.headers)))
        except urllib.error.HTTPError as e:
            msg = QT_401 if e.code == 401 else "Error transferring %s - server replied: %s" % (url, e.reason)
            self.done.append((method, False, msg, url, "", dict(e.headers)))
        except Exception as e:      # noqa: BLE001 - every other failure is Qt's connection text
            self.done.append((method, False, "Connection refused" if self.offline else "Connection closed", url, "", {}))

    def wait(self, lua_fire, want=1):
        """Give `want` answers to the scripts as Mudlet's events. Returns how many came."""
        got = 0
        import time
        end = time.time() + 20
        while got < want and time.time() < end:
            if self.qt:
                self.qt.processEvents()
            if not self.done:
                time.sleep(0.005)
                continue
            method, ok, err, url, text, heads = self.done.pop(0)
            self.open -= 1
            got += 1
            lua_fire("Post" if method == "POST" else "Delete", ok, err, url, text, heads)
        return got


HARNESS = r"""
local root, dir, py = ...
package.path = root .. "/src_new/tests/?.lua;" .. package.path
require("mock_mudlet")
local H = { shown = {}, links = {}, timers = {}, handlers = {}, now = 1797429401 }      -- a clock with 429 and 401 in it: it is part of our URL, and so of Qt's error text
getEpoch = function() return H.now end
registerAnonymousEventHandler = function(ev, fn)
  H.id = (H.id or 0) + 1
  H.handlers[H.id] = { ev = ev, fn = fn }
  return H.id
end
killAnonymousEventHandler = function(id) H.handlers[id] = nil end
tempTimer = function(d, fn) H.timers[#H.timers + 1] = { at = H.now + d, fn = fn } return #H.timers end
killTimer = function(id) if H.timers[id] then H.timers[id].fn = nil end end
tempRegexTrigger = function() return 1 end
killTrigger = function() end
isPrompt = function() return false end
ataxia, ataxiaTemp, ataxiaVersion = { settings = {}, playersHere = {} }, {}, "e2e"
gmcp = { Char = { Status = { class = "Serpent" }, Name = { name = "Testleviticus", fullname = "Testleviticus" }, Afflictions = {}, Defences = {} } }
local function show(t) H.shown[#H.shown + 1] = tostring(t) end
ataxiaEcho, cecho = show, show
leviEcho = function(_, t) show(t) end
cechoLink = function(t, code) show(t) H.links[#H.links + 1] = code end
postHTTP = function(data, url, headers) py.send("POST", data, url, headers) end
deleteHTTP = function(url, headers) py.send("DELETE", nil, url, headers) end
local S_DIR = root .. "/src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/"
function H.load()
  dofile(S_DIR .. "026_Fight_Log.lua")
  ataxiaFight.dir = function() return dir .. "/fightlogs" end
  ataxiaFight.wade.dir = function() return dir .. "/private" end
  dofile(S_DIR .. "053_Fight_Share.lua")
end
function H.reload()                       -- a reimport: the session's beliefs are gone, the files stay
  H.handlers, H.timers, ataxiaTemp = {}, {}, {}
  ataxiaFight, ataxiaFightShare = nil, nil
  H.load()
end
function H.fire(kind, ok, err, url, body, heads)
  local ev = "sys" .. kind .. "Http" .. (ok and "Done" or "Error")
  local list = {}
  for id, h in pairs(H.handlers) do if h.ev == ev then list[#list + 1] = { id, h.fn } end end
  table.sort(list, function(a, b) return a[1] < b[1] end)
  local response = { headers = heads, cookies = {} }
  for _, h in ipairs(list) do
    if ok then h[2](ev, url, body, response) else h[2](ev, err, url, response) end
  end
end
function H.pass(seconds)                  -- time goes by: the timers that are due run
  H.now = H.now + seconds
  for i = 1, #H.timers do
    local t = H.timers[i]
    if t.fn and t.at <= H.now then local f = t.fn; t.fn = nil; f() end
  end
end
function H.fight(opp, class, rows, how)
  H.now = H.now + 1000
  target = opp
  ataxiaFight.start(opp, "attacked by " .. class, true)
  for _, r in ipairs(rows) do H.now = H.now + 0.25; ataxiaFight.write(r[1], r[2]) end
  return (ataxiaFight.stop(how):match("([^/\\]+)$"))
end
H.load()
return H
"""

# An invented fight. Good rows must reach the reader; bad rows must never leave the machine.
GOOD = [
    ("|", "Fakeopponent razes your aura of rebounding with a gleaming scimitar."),
    ("P", "5120h, 4300m, 18000e, 16000w exdb-"),
    ("|", "You sink your fangs into Fakeopponent, injecting just the right amount of curare."),
    ("|", "Fakeopponent eats a bloodroot leaf."),
    ("P", "4810h, 4300m, 17950e, 16000w ex-"),
    ("|", "The wounds on your left leg crackle \\ and smoke / with 100% <red>heat<reset>."),
    ("|", "Health lost: 310 (physical cutting)."),
    ("|", "You have recovered balance on all limbs."),
    ("|", "You have slain Fakeopponent."),
]
BAD = [
    (">", "PLANTEDCMD queue addclear free"), ("#", "PLANTEDNOTE state"), ("+aff", "PLANTEDAFF asthma"), ("+tar", "PLANTEDTAR paralysis"),
    ("|", '(Party): Dame Fakefriend says, "PLANTEDPARTY target Fakeopponent"'), ("|", 'Fakefriend tells you, "PLANTEDTELL my secret"'),
    ("|", 'You tell Fakefriend, "PLANTEDREPLY ok"'), ("|", 'Fakeopponent says, "PLANTEDLONG a quote that'), ("|", 'goes on PLANTEDWRAP over two rows."'),
    ("|", "[System]: Running queued free command: PLANTEDQUEUE"), ("|", "[Curing]: PLANTEDCURING asthma"),
]


def fight_rows():
    """A private row after each game row; the two rows of the wrapped quote stay together, as the game prints them."""
    out, bad = [], list(BAD)
    for g in GOOD:
        out.append(g)
        if bad:
            out.append(bad.pop(0))
            if "PLANTEDLONG" in out[-1][1]:
                out.append(bad.pop(0))
    return out + bad


class Run:
    def __init__(self, qt):
        import lupa.lua51 as lupa
        self.dir = tempfile.mkdtemp(prefix="levi-share-e2e-").replace("\\", "/")
        os.makedirs(self.dir + "/fightlogs")
        os.makedirs(self.dir + "/private")
        for name, text in (("fightshare.token", TOKEN), ("fightshare.thread", THREAD),
                           ("fightshare.webhook", "https://discord.com/api/webhooks/%s/%s" % (HOOK_ID, HOOK_TOKEN))):
            with open("%s/private/%s" % (self.dir, name), "w", newline="") as f:
                f.write(text)
        self.lua = lupa.LuaRuntime(unpack_returned_tuples=True, encoding="latin-1")
        self.server = Server()
        self.net = Net(self.server, qt)
        self.h = self.lua.eval("function(src, ...) return assert(loadstring(src))(...) end")(HARNESS, ROOT.replace("\\", "/"), self.dir, self.net)
        self.n = 0

    def close(self):
        self.server.gate.set()
        self.server.http.shutdown()
        self.server.http.server_close()
        shutil.rmtree(self.dir, ignore_errors=True)

    def fight(self, how="we killed Fakeopponent"):
        self.n += 1
        rows = self.lua.table_from([self.lua.table_from(list(r)) for r in fight_rows()])
        return self.h.fight("Fakeopponent", "Runewarden", rows, how)

    def click(self, action, arg):
        self.lua.globals().ataxiaFightShare.click(action, arg)

    def answers(self, n=1):
        got = self.net.wait(lambda kind, ok, err, url, text, heads: self.h.fire(kind, ok, err, url, text, self.lua.table_from(heads)), n)
        assert got == n, "%d of %d answers came" % (got, n)

    def text(self):
        return "\n".join(self.h.shown.values())

    def new_text(self, mark):
        return "\n".join(list(self.h.shown.values())[mark:])

    def mark(self):
        return len(self.h.shown)

    def count(self, site, method=None):
        return sum(1 for c in self.server.calls if c[0] == site and (method is None or c[1] == method))

    def index(self):
        p = self.dir + "/fightlogs/shared.jsonl"
        if not os.path.exists(p):
            return []
        with open(p, encoding="utf-8") as f:
            return [json.loads(x) for x in f if x.strip()]


# ---------------------------------------------------------------------------------------------------------------------------------
def want(cond, what):
    if not cond:
        raise AssertionError(what)


def has(text, *words):
    for w in words:
        want(w in text, "missing %r in: %s" % (w, text[-400:]))


def share_ok(r):
    """Share one fight, with both answers. Returns the paste's id."""
    name = r.fight()
    r.click("share", name)
    r.answers(2)
    return name, r.index()[-1]["paste_id"]


def s_happy(r):
    """a shared fight: the cleaned log arrives, the link is posted once, and nothing private leaves"""
    name, pid = share_ok(r)
    paste = r.server.pastes[pid]
    for _, t in GOOD:
        want(t in paste["content"], "a game line is missing: " + t)
    want("PLANTED" not in json.dumps(paste), "a private row was uploaded: %s" % re.findall(r"PLANTED\w+", json.dumps(paste)))
    at = [paste["content"].index(t) for _, t in GOOD]
    want(at == sorted(at), "the rows changed their order")
    want(paste["title"] == "Testleviticus (Serpent) W vs Fakeopponent (Runewarden)"[:50], "title: " + paste["title"])
    want(r.server.messages == ["Testleviticus (Serpent) W vs Fakeopponent (Runewarden): https://ada-young.com/pastebin/" + pid],
         "message: %s" % r.server.messages)
    want([x["op"] for x in r.index()] == ["add", "posting", "post"], "index: %s" % r.index())
    has(r.text(), "SHARED", "POSTED")
    r.paste = paste


def s_no_click(r):
    """a fight that nobody clicks on uploads nothing"""
    r.fight()
    r.h["pass"](600)
    want(not r.server.calls, "a request without a click: %s" % r.server.calls)


def s_double(r):
    """two fast clicks, and a click a day later: one upload, one post"""
    name = r.fight()
    r.click("share", name)
    r.click("share", name)
    r.answers(2)
    r.h["pass"](86400)
    r.click("share", name)
    r.click("post", r.index()[0]["paste_id"])
    want(r.count("ada") == 1 and r.count("discord") == 1, "calls: %s" % r.server.calls)


def s_ada_refuses(r):
    """each refusal of ada-young: the reason in words, no Discord post, and the log can be shared again"""
    name = r.fight()
    for step, word in (((401, {}), "did not take the token"), ((429, {}), "50 pastes a day"), ((503, {"Retry-After": "5"}), "two uploads at once"),
                       ((413, {}), "too large"), ((400, {}), "did not accept"), ((500, {}), "Internal Server Error"), ("drop", "the paste may exist")):
        m = r.mark()
        r.server.plan["ada"] = [step]
        r.click("share", name)
        r.answers(1)
        has(r.new_text(m), word)
        want(r.count("discord") == 0 and not r.index(), "a refused upload went on to Discord (%s)" % (step,))
    m = r.mark()
    r.net.offline = True
    r.click("share", name)
    r.answers(1)
    has(r.new_text(m), "cannot reach ada-young.com")
    r.net.offline = False
    r.click("share", name)
    r.answers(2)
    want(len(r.server.messages) == 1, "messages: %s" % r.server.messages)


def s_discord_limit(r):
    """Discord asks to wait (429): one retry after that time, one message"""
    r.server.plan["discord"] = [(429, {"Retry-After": "3"})]
    name = r.fight()
    r.click("share", name)
    r.answers(2)
    want(r.count("discord") == 1, "a retry before the wait")
    r.h["pass"](2)
    want(r.net.open == 0, "a retry before the 3 s")
    r.h["pass"](2)
    r.answers(1)
    want(len(r.server.messages) == 1 and r.count("discord") == 2, "calls: %s" % r.server.calls)


def s_discord_refuses(r):
    """401, 403, 404, 400 from Discord: the right reason, nothing posted, and [post] works afterwards"""
    for step, word in (((401, {}), "does not accept the webhook token"), ((403, {}), "forbids this webhook"), ((404, {}), "the thread is wrong"),
                       ((400, {}), "did not accept the message")):
        m, before = r.mark(), len(r.server.messages)
        r.server.plan["discord"] = [step]
        _, pid = share_ok(r)
        shown = r.new_text(m)
        has(shown, word)
        want("MAY have arrived" not in shown, "%s is a certain refusal, but the line says it may have arrived" % step[0])
        r.click("post", pid)
        r.answers(1)
        want(len(r.server.messages) == before + 1, "%s: [post] did not post" % step[0])


def s_discord_unsure(r):
    """Discord fails after it took the post, or a hotel network answers: never posted twice without a second question"""
    for step, took in (("drop", 1), ((500, {}), 0), ("portal", 0)):
        m, before = r.mark(), len(r.server.messages)
        r.server.plan["discord"] = [step]
        _, pid = share_ok(r)
        has(r.new_text(m), "MAY have arrived", "post again")
        r.click("post", pid)
        want(r.net.open == 0 and len(r.server.messages) == before + took, "%s: [post] sent it again without asking" % (step,))
        r.click("postforce", pid)
        r.answers(1)
        want(len(r.server.messages) == before + took + 1, "%s: [post again] did not post" % (step,))


def s_late(r):
    """an answer after our own time limit is still filed, and nothing is sent twice"""
    r.server.plan["discord"] = ["hold"]
    name = r.fight()
    r.click("share", name)
    r.answers(1)
    r.h["pass"](61)
    has(r.text(), "no answer from Discord in 60 s")
    r.server.gate.set()
    r.answers(1)
    has(r.text(), "the answer came late")
    r.click("post", r.index()[0]["paste_id"])
    want(r.net.open == 0 and len(r.server.messages) == 1, "posted twice")


def s_reload(r):
    """a reimport between the send and the answer: the paste is UNCONFIRMED, not free to post again"""
    r.server.plan["discord"] = ["hold"]
    name = r.fight()
    r.click("share", name)
    r.answers(1)
    pid = r.index()[0]["paste_id"]
    r.h.reload()
    r.server.gate.set()
    r.answers(1)
    r.click("post", pid)
    want(r.net.open == 0 and len(r.server.messages) == 1, "posted twice after a reload")
    has(r.text(), "never answered")
    r.click("share", name)
    want(r.count("ada") == 1, "uploaded twice after a reload")


def s_delete(r):
    """Delete of a paste: gone on the server; a second delete says it was already gone"""
    _, pid = share_ok(r)
    r.click("unshare", pid)
    r.answers(1)
    want(pid not in r.server.pastes, "the paste is still there")
    has(r.text(), "is gone from ada-young.com")
    r.click("unshare", pid)
    r.answers(1)
    has(r.text(), "already gone on the server")


SCENARIOS = [s_happy, s_no_click, s_double, s_ada_refuses, s_discord_limit, s_discord_refuses, s_discord_unsure, s_late, s_reload, s_delete]


def main(argv):
    qt = "--qt" in argv
    show = argv[argv.index("--show") + 1] if "--show" in argv else None
    try:
        import lupa.lua51  # noqa: F401
        if qt:
            import PySide6.QtNetwork  # noqa: F401
    except ImportError as e:
        print("NOT RUN: %s" % e)
        return 2
    os.chdir(ROOT)
    bad = 0
    for s in SCENARIOS:
        r = Run(qt)
        try:
            s(r)
            # In every scenario: the requests kept the contract, and no secret was shown, uploaded or written to the list.
            want(not r.server.faults, "; ".join(r.server.faults))
            for where, text in (("on the screen", r.text()), ("in shared.jsonl", json.dumps(r.index())), ("in a paste", json.dumps(r.server.pastes)),
                                ("in a message", json.dumps(r.server.messages))):
                want(TOKEN not in text and HOOK_TOKEN not in text, "a secret " + where)
            print("  PASS  " + s.__doc__)
            if show and s is s_happy:
                os.makedirs(show, exist_ok=True)
                for name, text in (("paste.txt", r.paste["title"] + "\n\n" + r.paste["content"]), ("discord.txt", r.server.messages[0])):
                    with open(os.path.join(show, name), "w", encoding="utf-8", newline="\n") as f:
                        f.write(text)
        except Exception as e:      # noqa: BLE001 - an error in the Lua scripts is a failed scenario too
            bad += 1
            print("  FAIL  %s\n        %s: %s" % (s.__doc__, type(e).__name__, e))
        finally:
            r.close()
    print("fight_share_e2e (%s): %d of %d scenarios pass" % ("Qt's network code" if qt else "urllib", len(SCENARIOS) - bad, len(SCENARIOS)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
