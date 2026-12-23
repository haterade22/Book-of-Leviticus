-- test_client_version.lua -- the run tracker is told which client reports (POST /client_version, v4.7.779).
-- REAL code: mnemosyne/001, 002, 003. Globals put back at the end.
require("mock_mudlet")

local KEYS = { "ataxia", "ataxiaTemp", "ataxiaVersion", "yajl", "postHTTP", "getHTTP", "tempTimer", "killTimer",
  "registerAnonymousEventHandler", "killAnonymousEventHandler", "ataxia_saveSettings" }
local saved = {}
for _, k in ipairs(KEYS) do saved[k] = _G[k] end

local wire, handlers, timers, decode = {}, {}, {}, nil
local last
ataxia, ataxiaTemp = { settings = {} }, {}
yajl = { to_string = function(t) last = t; return "JSON" end, to_value = function() return decode end }
postHTTP = function(_, url) wire[#wire + 1] = { url = url, p = last } end
getHTTP = function() end
tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
killTimer = function() end
registerAnonymousEventHandler = function(e, f) handlers[e] = f; return e end
killAnonymousEventHandler = function() end
ataxia_saveSettings = function() end

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "003_Commands" }) do dofile(DIR .. f .. ".lua") end
local M = ataxia.mnemosyne
M.echo = function() end

local function reset(enabled, token)
  ataxia.settings = { reporting = { enabled = enabled, token = token, url = M.DEFAULT_URL } }
  ataxiaTemp, wire, timers, decode = {}, {}, {}, nil
  ataxiaVersion = "4.7.779"
  M._queue, M._busy = {}, false
  M.run = { active = false, ripple = 0, pendingMonsters = {}, lastOffered = {} }
end
-- The server answers each request in turn; the endpoints in the order they went out.
local function drain(answer)
  local out = {}
  for _ = 1, 10 do
    local head = M._queue[1]
    if not head then break end
    out[#out + 1] = head.endpoint
    decode = answer or { ok = true, exists = false, public_id = "x" }
    M._onDone(nil, M._baseUrl() .. head.endpoint, "BODY")
  end
  return table.concat(out, " ")
end

describe("The client version goes to the run tracker", function()
  it("posts token and version, and nothing else", function()
    reset(true, "T")
    M.reportClientVersion()
    expect(wire[1].url).toContain("/client_version")
    expect(wire[1].p.version).toBe("LEVI 4.7.779"); expect(wire[1].p.token).toBe("T")
    local n = 0; for _ in pairs(wire[1].p) do n = n + 1 end
    expect(n).toBe(2)
  end)
  it("behind a run that the server started", function()
    reset(true, "T")
    M.startRun()
    expect(drain()).toBe("/run_start /client_version")
  end)
  it("at load, with reporting on", function()
    reset(true, "T")
    handlers.sysLoadEvent(); timers[#timers].f()
    expect(drain()).toBe("/run_exists /client_version")
  end)
  it("at load, with reporting off: nothing", function()
    reset(false, "T")
    handlers.sysLoadEvent(); timers[#timers].f()
    expect(drain()).toBe("")
  end)
  it("on `mnem on`", function()
    reset(false, "T")
    M.command("on")
    expect(drain()).toBe("/run_exists /client_version")
  end)
  it("a failed post is tried once more, then the queue goes on", function()
    reset(true, "T")
    M.reportClientVersion(); M.reportRunPause()
    local url = M._baseUrl() .. "/client_version"
    M._onError(nil, "down", url); expect(M._queue[1].endpoint).toBe("/client_version")
    M._onError(nil, "down", url); expect(M._queue[1].endpoint).toBe("/run_pause")
  end)
  it("no token, or no version known: nothing", function()
    reset(true, nil); M.reportClientVersion(); expect(#wire).toBe(0)
    reset(true, "T"); ataxiaVersion = nil; M.reportClientVersion(); expect(#wire).toBe(0)
  end)
end)

for _, k in ipairs(KEYS) do _G[k] = saved[k] end
