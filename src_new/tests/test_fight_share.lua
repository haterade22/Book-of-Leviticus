--- test_fight_share.lua -- [Keep] [Delete] [Share] at the end of a fight (misc_scripts/053_Fight_Share.lua)
--
-- Loads the REAL recorder (026) and the REAL share script (053). postHTTP and deleteHTTP are mocks and the answers are
-- events that the test fires: the real API is never called. The fights are written by the real recorder, with a row
-- of EVERY kind, so the cleaning is tested on the real format. Every global this file creates or replaces is restored
-- at the end (one shared Lua state for all test files).

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 2000000.25
local handlers, timers, trigs = {}, {}, {}
getEpoch = function() return clock end
local handlerId = 0
registerAnonymousEventHandler = function(ev, fn)
  handlerId = handlerId + 1
  handlers[ev] = handlers[ev] or {}
  table.insert(handlers[ev], { id = handlerId, fn = fn })
  return handlerId
end
killAnonymousEventHandler = function(id)
  for _, list in pairs(handlers) do
    for i = #list, 1, -1 do if list[i].id == id then table.remove(list, i) end end
  end
end
tempTimer = function(d, fn) timers[#timers + 1] = { d = d, fn = fn, live = true }; return #timers end
killTimer = function(id) if timers[id] then timers[id].live = false end end
tempRegexTrigger = function(p, fn) trigs[#trigs + 1] = { p = p, fn = fn, live = true }; return #trigs end
killTrigger = function(id) if trigs[id] then trigs[id].live = false end end
isPrompt = function() return false end
ataxia = { settings = {}, playersHere = { "Agathon" } }
ataxiaTemp = {}
ataxiaVersion = "test"
target = "Agathon"
gmcp = { Char = { Status = { class = "Monk" }, Name = { name = "Leviticus", fullname = "Leviticus the Test" }, Afflictions = {}, Defences = {} } }

-- What the player sees: every echo, and every link with the code behind it.
local shown, links = {}, {}
ataxiaEcho = function(t) shown[#shown + 1] = tostring(t) end
leviEcho = function(tag, t) shown[#shown + 1] = tostring(t) end
cecho = function(t) shown[#shown + 1] = tostring(t) end
cechoLink = function(text, code, tip) shown[#shown + 1] = tostring(text); links[#links + 1] = { text = text, code = code, tip = tip } end
display = nil

-- The network: a request is recorded, and the answer is an event that the test fires.
local posts, deletes = {}, {}
postHTTP = function(data, url, headers) posts[#posts + 1] = { data = data, url = url, headers = headers } end
deleteHTTP = function(url, headers) deletes[#deletes + 1] = { url = url, headers = headers } end

dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/026_Fight_Log.lua")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua")
local F, S = ataxiaFight, ataxiaFightShare

local DIR
do
  local name = os.tmpname()
  if name:sub(1, 1) == "\\" and name:sub(2, 2) ~= "\\" then
    local d = os.getenv("TEMP") or os.getenv("TMP")
    if d then name = d .. name end
  end
  os.remove(name)
  DIR = name:match("^(.*)[/\\]")
end
F.dir = function() return DIR end
S.tokenPath = function() return DIR .. "/token.txt" end

local TOKEN = "tok_" .. string.rep("TESTSECRET01", 2)   -- built, not written: the secret scan reads a literal token
local made = { DIR .. "/shared.jsonl", DIR .. "/token.txt" }

-- Load 053 again as a reload does, but first drop the handlers of the earlier loads: a test that reset ataxiaTemp lost their ids, and
-- the script cannot kill what it no longer knows (053 owns the sys...Http events here; the recorder owns the gmcp ones).
local function reload053()
  for ev, list in pairs(handlers) do
    if ev:find("^sys%a+Http") then for i = #list, 1, -1 do killAnonymousEventHandler(list[i].id) end end
  end
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua")
end
local function fire(ev, ...) for _, h in ipairs(handlers[ev] or {}) do h.fn(ev, ...) end end
local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
local function has(text, s) return text ~= nil and text:find(s, 1, true) ~= nil end
local function allShown() return table.concat(shown, "\n") end
local function linkTo(action)
  for i = #links, 1, -1 do if links[i].code:find("'" .. action .. "'", 1, true) then return links[i] end end
end
local function click(action, arg) S.click(action, arg) end
local function reset()
  shown, links, posts, deletes, timers = {}, {}, {}, {}, {}
  ataxiaTemp = {}
  ataxia.settings = {}
  os.remove(S.indexPath())
  os.remove(DIR .. "/fightshare.webhook"); os.remove(DIR .. "/fightshare.thread")
end

-- Rows of chat, our commands' echoes and the like, as in kb/raw/logs/ours (the party line, a tell, the city and web channels).
local CHAT = {
  '(Party): You say, "Sadey: Resonance Earth (broken right leg)."',
  '(Party): Dame Sadey says, "SECRETPARTY call"',
  'Zorvek tells you, "SECRETTELL meet me"',
  'You tell Zorvek, "SECRETTELL2 ok"',
  '(City): Someone shouts, "SECRETCITY hello"',
  '(Web): Another says, "SECRETWEB hi"',
  'You say, "SECRETSAY words"',
  'Agathon says, "SECRETOPEN a quote that',
  'goes on SECRETCONT over two rows and',
  'ends here."',
  'Dame Ysolde, the old speaker',
  'whispers to you, SECRETWRAP',
  'Zorvek tells you in a distorted voice,',
  'SECRETNOQUOTE the words with no quote',
  "(Order): Mara asks, SECRETORDER where",
  "[System]: Running queued free command: SECRETSYS E",
  "[System]: Added SKETCH JERA ON AGATHON to your free queue.",
  "[Curing]: SECRETCURE Curing asthma.",
  "SECRETCMD queue addclear free",
}
-- One fight, recorded by the real recorder, with a row of every kind in it. Returns the file name.
local seq = 0
local function fight(opp, how, class)
  seq = seq + 1
  clock = clock + 100 + seq
  ataxiaTemp = ataxiaTemp or {}
  target = opp
  F.start(opp, "attacked by " .. (class or "Serpent"), true)
  F.write("|", "Agathon bites you viciously.")
  F.write("P", "4000h, 3000m ex-")
  F.write(">", "SECRETCMD queue addclear free")
  F.write("+aff", "SECRETAFF asthma")
  F.write("-aff", "SECRETAFF asthma")
  F.write("+def", "SECRETDEF rebounding")
  F.write("-def", "SECRETDEF rebounding")
  F.write("+tar", "SECRETTAR asthma")
  F.write("-tar", "SECRETTAR asthma")
  F.write("#", "SECRETNOTE state {}")
  F.write("L", "SECRETLAG 1.2 s")
  F.write("S", "SECRETSTALL 0.4 s")
  F.write("R", "SECRETROUND repeat")
  -- What the game prints that is NOT game text: the recorder keeps all of it (only the wade record filters chat).
  for _, row in ipairs(CHAT) do F.write("|", row) end
  F.write("|", "You feel your mind slow.")
  F.write("P", "3900h, 3000m ex-")
  local path = F.stop(how or ("we killed " .. opp))
  local name = path:match("([^/\\]+)$")
  made[#made + 1] = path
  return name, path
end

-- The answer of the LAST upload: its own URL (with the nonce of the job), as Mudlet gives it back.
local function lastUrl() return posts[#posts].url end
local function answerOk(url)
  fire("sysPostHttpDone", lastUrl(), '{"success":true,"paste_id":"abc123","url":"' .. (url or "https://ada-young.com/pastebin/abc123") .. '"}')
end

-- ---------------------------------------------------------------------------
describe("fight share: the token's place and our name", function()
  it("the token file is in the wade-record folder, never the profile folder; an old one is moved once", function()
    local keepTok, keepOld, keepWade = S.tokenPath, S.oldTokenPath, F.wade.dir
    S.tokenPath, S.oldTokenPath = nil, nil
    -- reload the two functions from the script: they are replaced above for the other tests
    reload053()
    local realTok, realOld = S.tokenPath, S.oldTokenPath
    F.wade.dir = function() return DIR .. "/local" end
    local home = getMudletHomeDir()
    expect(realTok()).toBe(DIR .. "/local/fightshare.token")
    expect(realOld()).toBe(home .. "/fightshare.token")
    expect(realTok() ~= realOld()).toBeTrue()
    -- migration, with the paths pointed into the test folder
    S.oldTokenPath = function() return DIR .. "/old.token" end
    S.tokenPath = function() return DIR .. "/new.token" end
    os.remove(DIR .. "/new.token")
    local f = io.open(DIR .. "/old.token", "wb"); f:write(TOKEN .. "\n"); f:close()
    made[#made + 1] = DIR .. "/old.token"; made[#made + 1] = DIR .. "/new.token"
    S.migrate()
    expect(read(DIR .. "/new.token")).toBe(TOKEN .. "\n")
    expect(read(DIR .. "/old.token")).toBe(nil)
    -- the new file wins and the stray old copy goes
    f = io.open(DIR .. "/old.token", "wb"); f:write("tok_OTHEROTHER12345"); f:close()
    S.migrate()
    expect(read(DIR .. "/new.token")).toBe(TOKEN .. "\n")
    expect(read(DIR .. "/old.token")).toBe(nil)
    -- a token set later removes an old file too
    f = io.open(DIR .. "/old.token", "wb"); f:write("tok_OLDOLDOLD12345"); f:close()
    S.setToken("tok_NEWNEWNEW12345")
    expect(read(DIR .. "/old.token")).toBe(nil)
    expect(read(DIR .. "/new.token")).toBe("tok_NEWNEWNEW12345")
    S.tokenPath, S.oldTokenPath, F.wade.dir = keepTok, keepOld, keepWade
  end)

  it("the name in the title is the character's (GMCP), never the OS user, a profile or a path", function()
    reset()
    local keep = gmcp.Char.Name
    gmcp.Char.Name = { name = "Thessaly" }
    local _, path = fight("Agathon")
    expect(has(read(path), "| name Thessaly |")).toBeTrue()
    gmcp.Char.Name = nil
    gmcp.Char.Status.name = "Fallbackname"
    local _, path2 = fight("Bryn")
    expect(has(read(path2), "| name Fallbackname |")).toBeTrue()
    gmcp.Char.Status.name = nil
    local n3, p3 = fight("Cade")
    expect(has(read(p3), "| name ? |")).toBeTrue()
    expect(S.title(S.read(n3))).toBe("?" .. " (Monk) W vs Cade (Serpent)")
    gmcp.Char.Name = keep
    local home = tostring(os.getenv("USERNAME") or os.getenv("USER") or "")
    local n4, p4 = fight("Dara")
    expect(S.title(S.read(n4)):find("^Leviticus %(Monk%)") ~= nil).toBeTrue()
    if #home > 3 then expect(has(S.title(S.read(n4)):lower(), home:lower())).toBeFalse() end
  end)
end)

describe("fight share: the end-of-fight line", function()
  it("prints Keep, Delete and Share for a saved fight, and uploads nothing", function()
    reset()
    local name = fight("Agathon")
    expect(has(allShown(), "FIGHT LOG")).toBeTrue()
    expect(has(allShown(), "Agathon W")).toBeTrue()
    for _, a in ipairs({ "keep", "delete", "share" }) do
      local l = linkTo(a)
      expect(l ~= nil).toBeTrue()
      expect(has(l.code, name)).toBeTrue()
    end
    expect(#posts).toBe(0)
    expect(#deletes).toBe(0)
  end)

  it("`fightlog prompt off` removes the line, `fightlog last` shows it again", function()
    reset()
    F.command("prompt off")
    expect(ataxia.settings.fightlog.prompt).toBeFalse()
    local name = fight("Agathon")
    expect(linkTo("share")).toBe(nil)
    expect(has(allShown(), "FIGHT LOG")).toBeFalse()
    F.command("last")
    expect(linkTo("share") ~= nil).toBeTrue()
    expect(has(linkTo("share").code, name)).toBeTrue()
    F.command("prompt on")
    expect(ataxia.settings.fightlog.prompt).toBeTrue()
    expect(#posts).toBe(0)
  end)

  it("a disconnect or a closed Mudlet shows no line (nobody can click it)", function()
    reset()
    fight("Agathon", "disconnected")
    fight("Agathon", "Mudlet closed")
    expect(linkTo("share")).toBe(nil)
  end)
end)

describe("fight share: Share", function()
  it("sends only the game's own rows (| and P), the token in the header, a title and the tags", function()
    reset()
    S.setToken(TOKEN)
    local name = fight("Agathon")
    click("share", name)
    expect(#posts).toBe(1)
    local p = posts[1]
    expect(p.url:find("^https://ada%-young%.com/pastebin/api/v1/create%?j=") ~= nil).toBeTrue()
    expect(p.headers["Authorization"]).toBe("Bearer " .. TOKEN)
    expect(p.headers["Content-Type"]).toBe("application/json")
    expect(has(p.data, TOKEN)).toBeFalse()
    local d = S.dec(p.data)
    expect(d.format).toBe("log")
    expect(d.title).toBe("Leviticus (Monk) W vs Agathon (Serpent)")
    expect(d.tags).toBe("monk serpent")
    local rows = {}
    for line in d.content:gmatch("[^\n]+") do rows[#rows + 1] = line end
    expect(#rows).toBe(4)
    for _, r in ipairs(rows) do
      expect(r:find("^%d%d:%d%d:%d%d%.%d%d%d [|P] ") ~= nil).toBeTrue()
    end
    expect(has(d.content, "Agathon bites you viciously.")).toBeTrue()
    expect(has(d.content, "You feel your mind slow.")).toBeTrue()
    expect(has(d.content, "4000h, 3000m ex-")).toBeTrue()
    for _, secret in ipairs({ "SECRETPARTY", "SECRETTELL", "SECRETCITY", "SECRETWEB", "SECRETSAY", "SECRETOPEN", "SECRETCONT",
      "SECRETWRAP", "SECRETNOQUOTE", "SECRETORDER", "SECRETSYS", "SECRETCURE", "Sadey", "Zorvek", "Ysolde", "(Party)", "[System]",
      "[Curing]", "SECRETCMD", "SECRETAFF", "SECRETDEF", "SECRETTAR", "SECRETNOTE", "SECRETLAG", "SECRETSTALL",
      "SECRETROUND", "LEVI fight log", "# result", "stopped" }) do
      expect(has(d.content, secret)).toBeFalse()
    end
  end)

  it("a title of at most 50 characters, and tags that are alphanumeric, 15 long at most", function()
    local m = { ourname = "Averyveryverylongnamethatgoeson", ourclass = "Dwc", result = "L", opp = "Anotherverylongopponentname",
      oppclass = "Dual Cutting-Edge Wielder Of Swords" }
    expect(#S.title(m) <= 50).toBeTrue()
    expect(S.tags(m)).toBe("dwc dualcuttingedge")
    expect(S.tags({ ourclass = "Monk", oppclass = "Monk" })).toBe("monk")
    expect(S.tags({ ourclass = "?", oppclass = "?" })).toBe("")
  end)

  it("success prints the URL as a clickable link with a delete link, and writes the index", function()
    reset()
    S.setToken(TOKEN)
    local name = fight("Agathon")
    click("share", name)
    answerOk()
    expect(has(allShown(), "SHARED")).toBeTrue()
    local open
    for _, l in ipairs(links) do if has(l.code, "openUrl(") and has(l.code, "https://ada-young.com/pastebin/abc123") then open = l end end
    expect(open ~= nil).toBeTrue()
    expect(linkTo("unshare") ~= nil).toBeTrue()
    local list = S.index()
    expect(#list).toBe(1)
    expect(list[1].url).toBe("https://ada-young.com/pastebin/abc123")
    expect(list[1].paste_id).toBe("abc123")
    expect(list[1].file).toBe(name)
    expect(list[1].opponent).toBe("Agathon")
    expect(list[1].ourclass).toBe("Monk")
    expect(list[1].oppclass).toBe("Serpent")
    expect(list[1].result).toBe("W")
    expect(list[1].date ~= nil).toBeTrue()
    -- shared again: no second upload, the same link
    posts = {}
    click("share", name)
    expect(#posts).toBe(0)
    expect(has(allShown(), "already shared")).toBeTrue()
  end)

  it("a relative URL from the server gets the host; a URL with anything odd is refused", function()
    reset()
    S.setToken(TOKEN)
    click("share", (fight("Bryn")))
    answerOk("/pastebin/xyz")
    expect(S.index()[1].url).toBe("https://ada-young.com/pastebin/xyz")
    reset()
    click("share", (fight("Cade")))
    answerOk("javascript:alert(1)")
    expect(has(allShown(), "no usable URL")).toBeTrue()
    expect(#S.index()).toBe(0)
  end)

  it("every error prints its reason on one line, and the next try is free", function()
    local cases = {
      { "Error transferring: server replied: Too Many Requests", "50 pastes a day" },
      { "server replied: Service Unavailable", "two uploads at once" },
      { "server replied: Unauthorized", "did not take the token" },
      { "server replied: Forbidden", "did not take the token" },
      { "server replied: Payload Too Large", "too large" },
      { "server replied: Bad Request", "bad request" },
      { "Operation timed out", "no answer in time" },
      { "Host ada-young.com not found", "cannot reach ada-young.com" },
      { "HTTP 429", "50 pastes a day" },
      { "Something Odd", "Something Odd" },
    }
    for _, c in ipairs(cases) do
      reset()
      S.setToken(TOKEN)
      local name = fight("Dara")
      click("share", name)
      expect(#posts).toBe(1)
      fire("sysPostHttpError", c[1], lastUrl())
      expect(has(allShown(), c[2])).toBeTrue()
      expect(ataxiaTemp.fightShare.inflight).toBe(nil)
      expect(#S.index()).toBe(0)
      click("share", name)           -- not blocked by the failure
      expect(#posts).toBe(2)
    end
  end)

  it("an answer of another request, an unparseable answer and a silent server", function()
    reset()
    S.setToken(TOKEN)
    local name = fight("Eryx")
    click("share", name)
    fire("sysPostHttpDone", "https://example.com/other", '{"success":true,"url":"https://ada-young.com/x"}')
    expect(ataxiaTemp.fightShare.inflight ~= nil).toBeTrue()
    fire("sysPostHttpDone", lastUrl(), "<html>oops</html>")
    expect(has(allShown(), "no usable URL")).toBeTrue()
    expect(ataxiaTemp.fightShare.inflight).toBe(nil)
    -- a second click while one runs
    shown = {}
    click("share", name)
    click("share", name)                                   -- the same log again: it waits for its own answer
    expect(has(allShown(), "has not been answered yet")).toBeTrue()
    click("share", (fight("Eryx2")))                       -- another log while one is running
    expect(has(allShown(), "still running")).toBeTrue()
    expect(#posts).toBe(2)
    -- no answer: the watchdog says so, and a late answer is still recorded
    shown = {}
    for _, t in ipairs(timers) do if t.d == S.WAIT then t.fn() end end
    expect(has(allShown(), "no answer in")).toBeTrue()
    answerOk()
    expect(#S.index()).toBe(1)
  end)

  it("a late answer is filed under ITS OWN log, however late, by the URL it answers (a nonce in the create URL)", function()
    reset()
    S.setToken(TOKEN)
    local a = fight("Late")
    click("share", a)
    local urlA = lastUrl()
    expect(urlA:find("^https://ada%-young%.com/pastebin/api/v1/create%?j=%w+$") ~= nil).toBeTrue()
    for _, t in ipairs(timers) do if t.d == S.WAIT then t.fn() end end       -- no answer in time
    local b = fight("Other")
    click("share", b)                                                         -- a new Share is free
    expect(#posts).toBe(2)
    expect(lastUrl() ~= urlA).toBeTrue()
    click("share", a)                                                         -- the same log again: refused while it waits
    expect(#posts).toBe(2)
    expect(has(allShown(), "has not been answered yet")).toBeTrue()
    clock = clock + 5000                                                      -- far past any wait: nothing expires
    fire("sysPostHttpDone", urlA, '{"success":true,"paste_id":"late1","url":"https://ada-young.com/pastebin/late1"}')
    answerOk("https://ada-young.com/pastebin/other2")                         -- the answer of the second
    local list = S.index()
    expect(#list).toBe(2)
    expect(list[1].file).toBe(a)
    expect(list[1].paste_id).toBe("late1")
    expect(list[2].file).toBe(b)
    expect(list[2].url).toBe("https://ada-young.com/pastebin/other2")
    fire("sysPostHttpDone", urlA, '{"success":true,"paste_id":"dup","url":"https://ada-young.com/pastebin/dup"}')   -- twice: ignored
    expect(#S.index()).toBe(2)
  end)

  it("the token in the text of a log: nothing is uploaded", function()
    reset()
    S.setToken(TOKEN)
    ataxiaTemp = {}
    target = "Agathon"
    F.start("Agathon", "attacked by Serpent", true)
    F.write("|", "A line that holds " .. TOKEN .. " plainly.")
    local name = F.stop("we killed Agathon"):match("([^/\\]+)$")
    click("share", name)
    expect(#posts).toBe(0)
    expect(has(allShown(), "the token is in the text")).toBeTrue()
    expect(has(allShown(), TOKEN)).toBeFalse()
  end)

  it("no token: the instructions, and nothing is sent", function()
    reset()
    os.remove(S.tokenPath())
    local name = fight("Fenn")
    click("share", name)
    expect(#posts).toBe(0)
    expect(has(allShown(), "fightlog token")).toBeTrue()
    expect(has(allShown(), "https://ada-young.com/pastebin/api/v1/about")).toBeTrue()
    expect(ataxiaTemp.fightShare.inflight).toBe(nil)
  end)

  it("a name that is not a fight log is refused", function()
    reset()
    S.setToken(TOKEN)
    for _, bad in ipairs({ "../token.txt", "shared.jsonl", "2026-12-17_101010_X.txt", "x" }) do
      click("share", bad)
    end
    expect(#posts).toBe(0)
  end)
end)

describe("fight share: chat and our own commands never leave", function()
  it("S.clean drops channels, quotes, tells, says, open quotes, the wrapped speaker, system queue rows and our sends", function()
    local function rows(...) local t = {} for i, x in ipairs({ ... }) do t[i] = { time = string.format("10:00:%02d.000", i), kind = "|", text = x } end return t end
    local kept, dropped = S.clean(rows(
      "Agathon bites you.", "(Clan): Mara: hi", "(Web): x", "(City): x", "You say, hello", "Mara emotes SECRETEMOTE",
      "Mara says hello there", "[Curing]: x", "[System]: Running queued free command: E", "You are afraid.",
      "Zorvek tells you in a distorted voice,", "words with no quote", "more words"), {})
    kept[#kept + 1] = "x"
    -- the words after a comma go to a prompt, and a prompt ends them
    local k2 = S.clean({ { time = "10:00:01.000", kind = "|", text = "Zorvek tells you in a distorted voice," },
      { time = "10:00:02.000", kind = "|", text = "words with no quote" }, { time = "10:00:03.000", kind = "P", text = "100h, 100m ex-" },
      { time = "10:00:04.000", kind = "|", text = "Next game line." } }, {})
    expect(table.concat(k2, "|")).toBe("10:00:03.000 P 100h, 100m ex-|10:00:04.000 | Next game line.")
    expect(table.concat(kept, "|", 1, 2)).toBe("10:00:01.000 | Agathon bites you.|10:00:10.000 | You are afraid.")
    expect(dropped >= 7).toBeTrue()
  end)

  it("any line with a quote goes, even with no word of speech in it", function()
    local kept = S.clean({ { time = "10:00:01.000", kind = "|", text = 'The sign reads "SECRETSIGN".' },
      { time = "10:00:02.000", kind = "|", text = "A plain line." } }, {})
    expect(#kept).toBe(1)
    expect(has(kept[1], "A plain line.")).toBeTrue()
  end)

  it("a row that holds a command we sent (with arguments) is dropped; a short word of ours is not", function()
    local kept = S.clean({ { time = "10:00:01.000", kind = "|", text = "You take dstab agathon curare to heart." },
      { time = "10:00:02.000", kind = "|", text = "You stand up." } }, { "dstab agathon curare", "stand" })
    expect(#kept).toBe(1)
    expect(has(kept[1], "You stand up.")).toBeTrue()
  end)

  it("the file on disk keeps the chat (only the upload is cleaned), and the cleaned count is told", function()
    reset()
    S.setToken(TOKEN)
    local name, path = fight("Agathon")
    expect(has(read(path), "SECRETPARTY")).toBeTrue()
    click("share", name)
    expect(has(allShown(), "rows of chat and commands left out")).toBeTrue()
    expect(has(posts[1].data, "SECRET")).toBeFalse()
  end)
end)

-- A message of gmcp Comm.Channel.Text, then its rows as the game prints them. The texts have no quote and no word of speech: only the
-- mark of the recorder can take them out (the second layer is not what these tests test).
local function chatEvent(channel, text)
  gmcp.Comm = { Channel = { Text = { channel = channel, text = text } } }
  fire("gmcp.Comm.Channel.Text")
end
local function gameFight(opp, feed)
  reset()
  clock = clock + 100 + seq
  seq = seq + 1
  ataxiaTemp = {}
  target = opp
  F.start(opp, "attacked by Serpent", true)
  feed()
  local path = F.stop("we killed " .. opp)
  made[#made + 1] = path
  return path:match("([^/\\]+)$"), path
end

describe("fight share: channel text from gmcp is marked by the recorder", function()
  it("a say, a tell and a party line, each with gmcp BEFORE the row, are marked, drop from the copy and leave no words in the mark", function()
    local name, path = gameFight("Agathon", function()
      F.onLine("Agathon sweeps at your legs.")
      chatEvent("say", "Dame Ysolde: SECRETGMSAY on the east side")
      F.onLine("Dame Ysolde: SECRETGMSAY on the east side")
      chatEvent("tell Agathon", "Zorvek: SECRETGMTELL meet at the gate")
      F.onLine("Zorvek: SECRETGMTELL meet at the gate")
      chatEvent("party", "Sadey: SECRETGMPARTY Resonance Earth")
      F.onLine("Sadey: SECRETGMPARTY Resonance Earth")
      F.onLine("You feel your mind slow.")
    end)
    local text = read(path)
    expect(text:find(" C say[\r\n]") ~= nil).toBeTrue()
    expect(text:find(" C tell[\r\n]") ~= nil).toBeTrue()
    expect(text:find(" C party[\r\n]") ~= nil).toBeTrue()
    for line in text:gmatch("[^\r\n]+") do
      if line:find("^%S+ C ") then expect(line:find("^%S+ C %a+$") ~= nil).toBeTrue() end
    end
    local m = S.read(name)
    if #m.rows ~= 2 then error(table.concat(m.rows, " ## ") .. " ## FILE " .. text:gsub("\r", ""), 0) end
    expect(#m.rows).toBe(2)
    expect(has(m.rows[1], "Agathon sweeps at your legs.")).toBeTrue()
    expect(has(m.rows[2], "You feel your mind slow.")).toBeTrue()
  end)

  it("a message that comes AFTER its row marks the row still in memory", function()
    local name, path = gameFight("Bryn", function()
      F.onLine("Bryn lunges.")
      F.onLine("Mara: SECRETLATEGM wait for me")
      chatEvent("clt", "Mara: SECRETLATEGM wait for me")
      F.onLine("Another game line.")
    end)
    local text = read(path)
    expect(text:find(" C clt[\r\n]") ~= nil).toBeTrue()
    local m = S.read(name)
    expect(#m.rows).toBe(2)
    expect(has(table.concat(m.rows, "\n"), "SECRETLATEGM")).toBeFalse()
  end)

  it("a multi-row message: every piece is marked, and the next game line is not", function()
    local name, path = gameFight("Cade", function()
      chatEvent("party", "Sadey: SECRETMULTI a long call about the plan for the group that the server wraps over three rows of the screen")
      F.onLine("Sadey: SECRETMULTI a long call about the plan for the group")
      F.onLine("that the server wraps over three rows")
      F.onLine("of the screen")
      F.onLine("Cade casts a spell.")
    end)
    local m = S.read(name)
    expect(#m.rows).toBe(1)
    expect(has(m.rows[1], "Cade casts a spell.")).toBeTrue()
    local _, n = read(path):gsub(" C party", "")
    expect(n).toBe(3)
  end)

  it("an emote that is not channel text stays: a room action everybody saw", function()
    local name = gameFight("Dara", function()
      F.onLine("Dara grins.")
      chatEvent("say", "Mara: SECRETELSE hello")
      F.onLine("Mara: SECRETELSE hello")
      F.onLine("Dara grins at you.")
    end)
    local m = S.read(name)
    expect(#m.rows).toBe(2)
    expect(has(m.rows[1], "Dara grins.")).toBeTrue()
    expect(has(m.rows[2], "Dara grins at you.")).toBeTrue()
  end)

  it("a message from before (older than 5 s) marks nothing; a row of a log with no mark is left to the second layer", function()
    local name = gameFight("Eryx", function()
      chatEvent("say", "SECRETOLDGM here at the gate")
      clock = clock + 6
      F.onLine("SECRETOLDGM here at the gate")
    end)
    expect(#S.read(name).rows).toBe(1)
  end)
end)

describe("fight share: the game's answers to OUR OWN configuration never leave (one rule per family)", function()
  local function rows(list, kind)
    local t = {}
    for i, x in ipairs(list) do t[i] = { time = string.format("10:00:%02d.000", i), kind = kind or "|", text = x } end
    return t
  end
  -- Every line below is a line of kb/raw/logs/ours (the file and line in the review, docs/reviews/review-fightshare-2026-12-17.md).
  local FAMILIES = {
    queue = { "combo Lauryyn risingkick torso livestrike ruku torso was added to your equilibrium queue.",
      "stand was added to your balance queue.", "mind crush Titonus was added to your equilibrium queue.",
      "[System]: Added LVFREE to your free queue.", "[System]: Queued free commands cleared.", "[System]: Running queued free command: E" },
    curing = { "You will now cure using the knights set.", "You will now cure one thing at a time.",
      "You have set the 'rebounding' defence to the 0 priority.", "You have set the 'paralysis' affliction to the 3 priority.",
      "You may not set a priority for the 'avoid' defence.", "All your defence priorities have been reset to defaults.",
      "Now prioritising the asthma affliction.", "Health curing threshold set to 70%.", "Moss mana curing threshold set to 40%.",
      "Curing disabled.", "Curing activated.", "You will now attempt to parry attacks to your right leg.",
      "You will attempt to parry attacks to your left leg.", "[Curing]: Curing asthma." },
    target = { "Your target is now: Tharonus (an adventurer)", "Akri is already an enemy.", "Kutcher is now one of your enemies.",
      "Mizik is not currently an ally.", "You have reached your maximum of 20 allies/enemies.",
      "You declare that Akri will no longer be one of your allies.", "You have the following enemies:" },
    colon = { "Sadey: hold the gate", "Mara: SECRET", "Dame Ysolde: meet me", "NOTE: the classes are listed next to the BEST armour" },
  }
  for fam, list in pairs(FAMILIES) do
    it("family " .. fam .. ": every row of it is dropped from the copy", function()
      for _, t in ipairs(list) do
        expect(S.family(t)).toBe(fam)
        local kept, dropped = S.clean(rows({ t }), {})
        if #kept ~= 0 then error("kept: " .. t, 0) end
      end
    end)
  end

  it("the game's own system rows stay: balance, health lost, a slot list, syntax, a prompt", function()
    local keep = { "Balance used: 2.31s.", "Equilibrium used: 3.00s.", "Health lost: 301 (physical cutting).",
      "Slot 4:                  Monk", "Primary:                 Blademaster", "Syntax: SKETCH <rune> ON <ground/player>",
      "You may eat another plant or mineral.", "You will that Kushy should burn, and so he does.", "Agathon bites you." }
    local kept = S.clean(rows(keep), {})
    expect(#kept).toBe(#keep)
    local k2 = S.clean(rows({ "H: Full, M: High, E: Full, W: High cxkdb-", "3900h, 3000m ex-" }, "P"), {})
    expect(#k2).toBe(2)
  end)

  it("our command is dropped as a whole row or at word bounds, never inside a word", function()
    local sent = { "st akri", "follow tabethys" }
    local kept = S.clean(rows({ "You turn against akri and strike.", "st akri", "A rival st akri stands.", "You feel no pain.",
      "You follow Tabethys north." }), sent)
    expect(#kept).toBe(2)
    expect(has(kept[1], "against akri")).toBeTrue()
    expect(has(kept[2], "You feel no pain.")).toBeTrue()
  end)

  it("the words after a line that ends in a comma go for COMMA_MAX rows, not 2", function()
    local list = { "Zorvek tells you in a distorted voice," }
    for i = 1, S.COMMA_MAX do list[#list + 1] = "SECRETC" .. i .. " more words" end
    list[#list + 1] = "A plain game line."
    local kept = S.clean(rows(list), {})
    expect(#kept).toBe(1)
    expect(has(kept[1], "A plain game line.")).toBeTrue()
  end)

  it("a quote that a server wraps over many rows is dropped to its closing quote, with a prompt between", function()
    local list = { 'Sadey shouts, "SECRETW1' }
    for i = 2, 20 do list[#list + 1] = "SECRETW" .. i .. " words of the long quote" end
    local r = rows(list)
    table.insert(r, 12, { time = "10:00:12.500", kind = "P", text = "3900h, 3000m ex-" })
    r[#r + 1] = { time = "10:00:40.000", kind = "|", text = 'and the end of it." ' }
    r[#r + 1] = { time = "10:00:41.000", kind = "|", text = "A plain game line." }
    local kept = S.clean(r, {})
    expect(#kept).toBe(2)
    expect(has(kept[1], "3900h")).toBeTrue()
    expect(has(kept[2], "A plain game line.")).toBeTrue()
  end)
end)

describe("fight share: hardening (the independent check of 32b7df10e)", function()
  local function rows(list)
    local t = {}
    for i, x in ipairs(list) do t[i] = { time = string.format("10:00:%02d.000", i), kind = "|", text = x } end
    return t
  end
  local function dropped(text) return #S.clean(rows({ text }), {}) == 0 end

  it("blanks and ANSI/ESC codes in front do not hide a row", function()
    for _, t in ipairs({ "  (Party): Sadey: hold", "\t(City): x", "\27[31m(City)\27[0m: x", "\27[1;33m[system]: Running queued free command: E",
      "   [Curing]: SIP HEALTH", "\27[32m  Your target is now: Akri (an adventurer)", "\194\160 Akri is already an enemy." }) do
      if not dropped(t) then error("kept: " .. t, 0) end
    end
    local kept = S.clean(rows({ "\27[31m  You are hit.\27[0m" }), {})
    expect(kept[1]).toBe("10:00:01.000 | You are hit.")
  end)

  it("a row that opens with a bracket tag goes, in any case; the game's own reviewed ones stay", function()
    for _, t in ipairs({ "[SYSTEM]: Added X to your free queue.", "[system]: x", "[curing]: sip health", "[Levi] hello", "[LEVI] x", "[V3] x",
      "[Mnem] x", "[Ada]: hi there", "[Whatever]" }) do
      if not dropped(t) then error("kept: " .. t, 0) end
    end
    local keep = { "[Rage]: +0.2. Total: 0.2", "[Type MORE if you wish to continue reading. (50% shown)]", "[File continued via MORE]" }
    expect(#S.clean(rows(keep), {})).toBe(3)
  end)

  it("curly single quotes, full-width quotes and unlisted verbs of speech are speech", function()
    for _, t in ipairs({ "He \226\128\152SECRETQ1\226\128\153", "She says \239\188\130SECRETQ2\239\188\130", "It \239\188\135SECRETQ3\239\188\135",
      "Ficus utters, SECRETQ4", "Ada murmurs something", "Ada hisses at you", "Ada rasps SECRETQ5" }) do
      if not dropped(t) then error("kept: " .. t, 0) end
    end
  end)

  it("`Name: words` with digits, lower case or a dot in the name goes; the game's system heads and slots stay", function()
    for _, t in ipairs({ "Ada1: x", "ada: SECRETN1", "Mara.K: x", "Sadey the Bold: hold the gate", "x2: hello" }) do
      if not dropped(t) then error("kept: " .. t, 0) end
    end
    expect(#S.clean(rows({ "Balance used: 2.0s.", "Slot 10:                 Apostate", "Health lost: 5 (raw)." }), {})).toBe(3)
  end)

  it("the token in any case, or 12 or more letters of it, stops the upload; shorter pieces do not", function()
    reset()
    S.setToken(TOKEN)
    for _, piece in ipairs({ TOKEN:upper(), TOKEN:lower(), TOKEN:sub(3, 16), TOKEN:sub(10, 22):upper(), "x" .. TOKEN:sub(1, 12) .. "y" }) do
      ataxiaTemp = {}
      posts = {}
      clock = clock + 1000
      target = "Agathon"
      F.start("Agathon", "attacked by Serpent", true)
      F.write("|", "A line that holds " .. piece .. " plainly.")
      local name = F.stop("we killed Agathon"):match("([^/\\]+)$")
      made[#made + 1] = DIR .. "/" .. name
      click("share", name)
      if #posts ~= 0 then error("uploaded with " .. piece, 0) end
    end
    ataxiaTemp = {}
    clock = clock + 1000
    F.start("Agathon", "attacked by Serpent", true)
    F.write("|", "A line that holds " .. TOKEN:sub(1, 11) .. " only.")
    local name = F.stop("we killed Agathon"):match("([^/\\]+)$")
    made[#made + 1] = DIR .. "/" .. name
    click("share", name)
    expect(#posts).toBe(1)
    -- the echo hides the token in any case
    shown = {}
    F.command("token Bearer " .. TOKEN)
    expect(has(allShown():lower(), TOKEN:lower())).toBeFalse()
    -- an error text that carries it in lower case is scrubbed too
    shown = {}
    click("share", name)
    fire("sysPostHttpError", "Mystery " .. TOKEN:lower(), lastUrl())
    expect(has(allShown():lower(), TOKEN:lower())).toBeFalse()
    expect(has(allShown(), "***")).toBeTrue()
  end)
end)

describe("fight share: Keep and Delete", function()
  it("Keep marks the log once and leaves its rows", function()
    reset()
    local name, path = fight("Gale")
    click("keep", name)
    click("keep", name)
    local text = read(path)
    local _, n = text:gsub("# kept ", "")
    expect(n).toBe(1)
    expect(has(text, "Agathon bites you viciously.")).toBeTrue()
    expect(has(allShown(), "KEPT")).toBeTrue()
    expect(S.read(name).kept).toBeTrue()
  end)

  it("Delete asks first; the second click within 10 s removes that file and no other", function()
    reset()
    local a, pa = fight("Hale")
    local b, pb = fight("Iven")
    click("delete", a)
    expect(read(pa) ~= nil).toBeTrue()
    expect(has(allShown(), "Click again within 10 s")).toBeTrue()
    clock = clock + 5
    click("delete", a)
    expect(read(pa)).toBe(nil)
    expect(read(pb) ~= nil).toBeTrue()
    expect(has(allShown(), "DELETED")).toBeTrue()
  end)

  it("a second click after 10 s asks again; a click on another file does not confirm this one", function()
    reset()
    local a, pa = fight("Jory")
    local b, pb = fight("Kane")
    click("delete", a)
    clock = clock + 11
    click("delete", a)
    expect(read(pa) ~= nil).toBeTrue()
    click("delete", b)
    click("delete", a)
    expect(read(pa)).toBe(nil)
    expect(read(pb) ~= nil).toBeTrue()
  end)

  it("never deletes a wade record, a file that is not a fight log, or a fight that is recording", function()
    reset()
    local wade = DIR .. "/2026-12-17_101010_wade.log"
    local f = io.open(wade, "wb"); f:write("# LEVI wade record | part 1\n"); f:close()
    made[#made + 1] = wade
    local fake = DIR .. "/2026-12-17_101011_Zed.log"
    f = io.open(fake, "wb"); f:write("something else\n"); f:close()
    made[#made + 1] = fake
    for _, n in ipairs({ "2026-12-17_101010_wade.log", "2026-12-17_101011_Zed.log", "../x.log", "shared.jsonl" }) do
      click("delete", n)
      clock = clock + 1
      click("delete", n)
    end
    expect(read(wade) ~= nil).toBeTrue()
    expect(read(fake) ~= nil).toBeTrue()
    ataxiaTemp.fightlog = nil
    target = "Lark"
    local path = F.start("Lark", "started by hand", false)
    local name = path:match("([^/\\]+)$")
    made[#made + 1] = path
    F.write("|", "a game line")
    F.flush(true)
    click("delete", name)
    clock = clock + 1
    click("delete", name)
    expect(read(path) ~= nil).toBeTrue()
    expect(has(allShown(), "still being recorded")).toBeTrue()
    F.stop("test")
  end)
end)

describe("fight share: the list and the delete link", function()
  it("`fightlog shared` lists each paste with its link and a delete link; the delete calls the API", function()
    reset()
    os.remove(S.indexPath())
    S.setToken(TOKEN)
    click("share", (fight("Mara")))
    answerOk("https://ada-young.com/pastebin/one")
    fire("sysPostHttpDone", S.CREATE_URL, "{}")   -- the URL of no job: ignored
    click("share", (fight("Nero", "we died", "Magi")))
    fire("sysPostHttpDone", lastUrl(), '{"success":true,"paste_id":"two2","url":"https://ada-young.com/pastebin/two"}')
    expect(#S.index()).toBe(2)
    expect(S.index()[2].result).toBe("L")
    expect(S.index()[2].oppclass).toBe("Magi")
    shown, links = {}, {}
    F.command("shared")
    expect(has(allShown(), "2 pastes")).toBeTrue()
    local n = 0
    for _, l in ipairs(links) do if has(l.code, "'unshare'") then n = n + 1 end end
    expect(n).toBe(2)
    -- click the delete of the newest
    local l
    for _, k in ipairs(links) do if has(k.code, "'unshare'") then l = k; break end end
    expect(has(l.code, "two2")).toBeTrue()
    S.click("unshare", "two2")
    expect(#deletes).toBe(1)
    expect(deletes[1].url).toBe("https://ada-young.com/pastebin/api/v1/two2")
    expect(deletes[1].headers["Authorization"]).toBe("Bearer " .. TOKEN)
    fire("sysDeleteHttpDone", "https://ada-young.com/pastebin/api/v1/two2", "")
    expect(has(allShown(), "DELETED")).toBeTrue()
    expect(#S.index()).toBe(1)
    expect(S.index()[1].paste_id).toBe("abc123")
  end)

  it("a delete that fails prints its reason and keeps the entry; a 404 means it is gone", function()
    reset()
    S.setToken(TOKEN)
    click("share", (fight("Rhea")))
    answerOk()
    S.click("unshare", "abc123")
    fire("sysDeleteHttpError", "server replied: Unauthorized", "https://ada-young.com/pastebin/api/v1/abc123")
    expect(has(allShown(), "did not take the token")).toBeTrue()
    expect(#S.index()).toBe(1)
    S.click("unshare", "abc123")
    fire("sysDeleteHttpError", "server replied: Not Found", "https://ada-young.com/pastebin/api/v1/abc123")
    expect(has(allShown(), "already gone")).toBeTrue()
    expect(#S.index()).toBe(0)
    F.command("shared")
    expect(has(allShown(), "nothing shared yet")).toBeTrue()
  end)

  it("a bad paste id or no token sends nothing; a bad line of the list is skipped and counted", function()
    reset()
    S.click("unshare", "../../x")
    S.click("unshare", "a b")
    expect(#deletes).toBe(0)
    os.remove(S.tokenPath())
    S.click("unshare", "abc123")
    expect(#deletes).toBe(0)
    expect(has(allShown(), "fightlog token")).toBeTrue()
    local f = io.open(S.indexPath(), "ab"); f:write("this is not json\n"); f:close()
    local list, bad = S.index()
    expect(bad).toBe(1)
  end)
end)

describe("fight share: the token is a secret", function()
  it("`fightlog token` stores it in its own file and echoes nothing of it; clear removes it", function()
    reset()
    os.remove(S.tokenPath())
    F.command("token " .. TOKEN)
    expect(read(S.tokenPath())).toBe(TOKEN)
    expect(has(allShown(), "SET")).toBeTrue()
    expect(has(allShown(), TOKEN)).toBeFalse()
    expect(has(allShown(), "tok_")).toBeFalse()
    expect(ataxia.settings.fightlog and ataxia.settings.fightlog.token).toBe(nil)
    F.command("token")
    F.command("status")
    expect(has(allShown(), TOKEN)).toBeFalse()
    F.command("token clear")
    expect(read(S.tokenPath())).toBe(nil)
    shown = {}
    F.command("token")
    expect(has(allShown(), "MISSING")).toBeTrue()
  end)

  it("`fightlog token paste` takes the token from the clipboard, without typing it", function()
    reset()
    os.remove(S.tokenPath())
    getClipboardText = function() return "  Bearer " .. TOKEN .. "\n" end
    F.command("token paste")
    expect(read(S.tokenPath())).toBe(TOKEN)
    expect(has(allShown(), TOKEN)).toBeFalse()
    os.remove(S.tokenPath())
    getClipboardText = function() return "" end
    F.command("token paste")
    expect(read(S.tokenPath())).toBe(nil)
    expect(has(allShown(), "clipboard is empty")).toBeTrue()
    getClipboardText = nil
    F.command("token paste")
    expect(has(allShown(), "no getClipboardText")).toBeTrue()
  end)

  it("without a folder outside the profile the token is refused, with the reason, and not stored anywhere", function()
    local keepTok, keepWade = S.tokenPath, F.wade.dir
    S.tokenPath = nil
    reload053()
    local real = S.tokenPath
    S.tokenPath = keepTok
    local home = getMudletHomeDir()
    F.wade.dir = function() return home .. "/wades/raw" end        -- what W.dir gives with no LOCALAPPDATA
    expect(real()).toBe(nil)
    F.wade.dir = function() return home end
    expect(real()).toBe(nil)
    F.wade.dir = function() return nil end
    expect(real()).toBe(nil)
    F.wade.dir = function() return "C:/Elsewhere/LEVI/wades-raw/x" end
    expect(real()).toBe("C:/Elsewhere/LEVI/wades-raw/x/fightshare.token")
    F.wade.dir = keepWade
    -- the command, with the real function and no folder
    reset()
    S.tokenPath = function() return nil end
    local before = read(home .. "/fightshare.token")
    F.command("token " .. TOKEN)
    expect(has(allShown(), "REFUSED")).toBeTrue()
    expect(has(allShown(), "LOCALAPPDATA")).toBeTrue()
    expect(has(allShown(), TOKEN)).toBeFalse()
    expect(read(home .. "/fightshare.token")).toBe(before)
    S.tokenPath = keepTok
  end)

  it("a value that is no token is refused and not stored; Bearer in front is dropped", function()
    reset()
    os.remove(S.tokenPath())
    for _, bad in ipairs({ "short", "has space inside it ok", "bad<char>token123456", "quote\"token123456" }) do
      F.command("token " .. bad)
    end
    expect(read(S.tokenPath())).toBe(nil)
    F.command("token Bearer " .. TOKEN)
    expect(read(S.tokenPath())).toBe(TOKEN)
  end)

  it("the token is in no echo, no fight log, no index and no saved setting after a whole share, an error and a delete", function()
    reset()
    F.command("token " .. TOKEN)
    ataxiaTemp = {}
    local name, path = fight("Odin")
    click("share", name)
    -- an error text that carries the token (as a proxy could echo a header) is scrubbed
    fire("sysPostHttpError", "server replied: Forbidden Bearer " .. TOKEN, lastUrl())
    click("share", name)
    answerOk()
    click("keep", name)
    S.click("unshare", "abc123")
    fire("sysDeleteHttpError", "Mystery Bearer " .. TOKEN, "https://ada-young.com/pastebin/api/v1/abc123")
    expect(has(allShown(), "Mystery Bearer ***")).toBeTrue()
    F.command("shared")
    F.command("status")
    expect(has(allShown(), TOKEN)).toBeFalse()
    expect(has(read(path), TOKEN)).toBeFalse()
    expect(has(read(S.indexPath()) or "", TOKEN)).toBeFalse()
    expect(has(S.enc(ataxia), TOKEN)).toBeFalse()
    for _, p in ipairs(posts) do expect(has(p.data, TOKEN)).toBeFalse() end
    -- the only file that holds it is its own
    expect(read(S.tokenPath())).toBe(TOKEN)
  end)
end)

describe("fight share: the recorder's rows", function()
  it("the log ends with the result, our name and the opponent's class; a stop by idle says ?", function()
    reset()
    local name, path = fight("Pike")
    local text = read(path)
    expect(has(text, "# result W | name Leviticus | oppclass Serpent")).toBeTrue()
    local name2, path2 = fight("Quin", "nothing naming Quin for 60 s")
    expect(has(read(path2), "# result ? | name Leviticus | oppclass Serpent")).toBeTrue()
    local m = S.read(name2)
    expect(m.result).toBe("?")
    expect(S.title(m)).toBe("Leviticus (Monk) ? vs Quin (Serpent)")
  end)

  it("JSON codec: strings, escapes, nesting", function()
    local t = S.dec(S.enc({ a = "x\"y\\z\n\t", b = { 1, 2, 3 }, c = { d = true }, e = "caf\195\169" }))
    expect(t.a).toBe("x\"y\\z\n\t")
    expect(#t.b).toBe(3)
    expect(t.c.d).toBeTrue()
    expect(t.e).toBe("caf??")
    expect(S.dec('{"u":"\\u0041","n":-1.5e2}').u).toBe("A")
    expect(S.dec('{"n":-1.5e2}').n).toBe(-150)
    expect(pcall(S.dec, '{"a":')).toBeFalse()
    expect(pcall(S.dec, '{"a":1} x')).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------
-- The Discord step: the webhook, the thread, the post after a Share
-- ---------------------------------------------------------------------------
local WID = "123456789012345678"
local WTOK = string.rep("Wh00kSecret", 6)                -- built, not written: the secret scan reads a literal token
local THREAD = "223456789012345678"
local WURL = "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK
local DW = "https://discord.com/api/" .. "webhooks/"   -- built: the secret scan reads a literal webhook
local OTHERHOOK = "https://discord.com/api/" .. "webhooks/" .. "999999999999999999/" .. "other" .. "token"   -- built: the secret scan reads a literal webhook
local CLIP = ""
local function paste(text) CLIP = text; getClipboardText = function() return CLIP end end
local function dpaths() return S.webhookPath(), S.threadPath() end
local function dfresh()
  reset()
  os.remove((S.webhookPath())); os.remove((S.threadPath()))
  made[#made + 1] = S.webhookPath(); made[#made + 1] = S.threadPath()
  S.setToken(TOKEN)
end
local function dsetup(withThread)
  dfresh()
  paste(WURL); F.command("discord paste")
  if withThread then paste("https://discord.com/channels/323456789012345678/" .. THREAD); F.command("discord thread paste") end
  shown = {}
end
local function dposts()
  local n = 0
  for _, p in ipairs(posts) do if p.url:find("^https://discord") then n = n + 1 end end
  return n
end
local function dUrl()
  for i = #posts, 1, -1 do if posts[i].url:find("^https://discord") then return posts[i].url end end
end
local function dOk(msg) fire("sysPostHttpDone", dUrl(), msg or '{"id":"333456789012345678"}') end
local function shareDone(opp)
  local name = fight(opp or "Agathon")
  click("share", name)
  answerOk()
  return name
end
local function lastTimer(d)
  for i = #timers, 1, -1 do if timers[i].live and (not d or timers[i].d == d) then return timers[i] end end
end
local function noHook(label)
  expect(has(allShown(), WTOK)).toBeFalse()
  expect(has(allShown(), WURL)).toBeFalse()
end

describe("discord: validating the webhook URL and the thread", function()
  it("good webhook URLs: the six hosts, a thread_id is kept, wait is ignored", function()
    for _, h in ipairs({ "discord.com", "discordapp.com", "ptb.discord.com", "canary.discord.com", "ptb.discordapp.com", "canary.discordapp.com" }) do
      local w = S.parseWebhook("https://" .. h .. "/api/webhooks/" .. WID .. "/" .. WTOK)
      expect(w ~= nil).toBeTrue()
      expect(w.host).toBe(h)
      expect(w.id).toBe(WID)
      expect(w.token).toBe(WTOK)
    end
    local w = S.parseWebhook("  " .. WURL .. "?thread_id=" .. THREAD .. "&wait=true\n")
    expect(w.thread).toBe(THREAD)
    expect(w.threadErr).toBe(nil)
  end)

  it("bad webhook URLs say precisely what is wrong, and never repeat the token", function()
    local cases = {
      { "http://discord.com/api/webhooks/" .. WID .. "/" .. WTOK, "not https" },
      { "https://evil.example.com/api/webhooks/" .. WID .. "/" .. WTOK, "is not discord.com" },
      { "https://discord.com.evil.com/api/webhooks/" .. WID .. "/" .. WTOK, "is not discord.com" },
      { "https://user" .. "@" .. "discord.com/api/webhooks/" .. WID .. "/" .. WTOK, "@ in front" },
      { "https://discord.com/api/v10/webhooks/" .. WID .. "/" .. WTOK, "path must be /api/webhooks" },
      { "https://discord.com/channels/" .. WID .. "/" .. THREAD, "thread link" },
      { "https://discord.com/api/webhooks/12345/" .. WTOK, "webhook id has 5 digits" },
      { "https://discord.com/api/webhooks/abc/" .. WTOK, "webhook id is not a number" },
      { "https://discord.com/api/webhooks/" .. WID, "token part" },
      { "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "/extra", "extra text" },
      { "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "/", "extra text" },
      { "https://discord.com/api/webhooks/" .. WID .. "/short", "5 characters" },
      { "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "?x=1", "only thread_id" },
      { "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "#frag", "# part" },
      { WTOK, "not a link" },
      { "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. " and more", "spaces" },
      { "", "empty" },
    }
    for _, c in ipairs(cases) do
      local w, why = S.parseWebhook(c[1])
      expect(w).toBe(nil)
      expect(has(why, c[2])).toBeTrue()
      expect(has(why, WTOK)).toBeFalse()
    end
  end)

  it("a thread link, with or without a message id, or a bare id; bad ones say why", function()
    local base = "https://discord.com/channels/323456789012345678/" .. THREAD
    expect(S.parseThread(base)).toBe(THREAD)
    expect(S.parseThread(base .. "/423456789012345678")).toBe(THREAD)
    expect(S.parseThread(THREAD)).toBe(THREAD)
    expect(S.parseThread("  " .. THREAD .. "\n")).toBe(THREAD)
    expect(S.parseThread("https://ptb.discord.com/channels/323456789012345678/" .. THREAD)).toBe(THREAD)
    local cases = {
      { "1234567890123", "thread id has 13 digits, a real one has 17 to 20" },
      { "123456789012345678901", "thread id has 21 digits" },
      { "http://discord.com/channels/323456789012345678/" .. THREAD, "not https" },
      { "https://example.com/channels/323456789012345678/" .. THREAD, "is not discord.com" },
      { "https://discord.com/channels/@me/" .. THREAD, "direct messages" },
      { "https://discord.com/channels/323456789012345678", "no thread id" },
      { "https://discord.com/channels/323456789012345678/12345", "thread id has 5 digits" },
      { "https://discord.com/channels/32345/" .. THREAD, "server id has 5 digits" },
      { base .. "/12345", "message id has 5 digits" },
      { base .. "/423456789012345678/x", "extra text" },
      { WURL, "webhook URL" },
      { "hello", "not a link" },
    }
    for _, c in ipairs(cases) do
      local t, why = S.parseThread(c[1])
      expect(t).toBe(nil)
      expect(has(why, c[2])).toBeTrue()
      expect(has(why, WTOK)).toBeFalse()
    end
  end)
end)

describe("discord: setup commands", function()
  it("`discord paste` stores the plain URL in its own file; the thread file stays unset; the URL is not shown", function()
    dfresh()
    paste(WURL .. "\n")
    F.command("discord paste")
    expect(read((S.webhookPath()))).toBe(WURL)
    expect(read((S.threadPath()))).toBe(nil)
    expect(has(allShown(), "fightlog discord thread paste")).toBeTrue()
    noHook()
    F.command("discord")
    expect(has(allShown(), "webhook SET")).toBeFalse()      -- colour tags sit between the words
    expect(has(allShown(), "SET")).toBeTrue()
    noHook()
  end)

  it("`discord paste` with ?thread_id= stores both parts, and the webhook file has no thread_id in it", function()
    dfresh()
    paste(WURL .. "?thread_id=" .. THREAD .. "&wait=true")
    F.command("discord paste")
    expect(read((S.webhookPath()))).toBe(WURL)
    expect(has(read((S.webhookPath())), "thread_id")).toBeFalse()
    expect(read((S.threadPath()))).toBe(THREAD)
    expect(S.readThread()).toBe(THREAD)
    noHook()
  end)

  it("a thread_id with the wrong number of digits is refused with the count, and the webhook part is still stored", function()
    dfresh()
    paste(WURL .. "?thread_id=1234567890123")
    F.command("discord paste")
    expect(read((S.webhookPath()))).toBe(WURL)
    expect(read((S.threadPath()))).toBe(nil)
    expect(has(allShown(), "the thread id has 13 digits, a real one has 17 to 20")).toBeTrue()
    expect(has(allShown(), "webhook part is stored")).toBeTrue()
    shown = {}
    paste(WURL .. "?thread_id=abc")
    F.command("discord paste")
    expect(has(allShown(), "the thread id is not a number")).toBeTrue()
    expect(read((S.threadPath()))).toBe(nil)
  end)

  it("a bad paste stores nothing and keeps an older good webhook; the reason is named", function()
    dsetup(true)
    local before = read((S.webhookPath()))
    paste("https://example.com/api/webhooks/" .. WID .. "/" .. WTOK)
    F.command("discord paste")
    expect(has(allShown(), "REFUSED")).toBeTrue()
    expect(has(allShown(), "is not discord.com")).toBeTrue()
    expect(read((S.webhookPath()))).toBe(before)
    noHook()
    shown = {}
    paste("")
    F.command("discord paste")
    expect(has(allShown(), "clipboard is empty")).toBeTrue()
    getClipboardText = nil
    F.command("discord paste")
    expect(has(allShown(), "no getClipboardText")).toBeTrue()
  end)

  it("`discord thread paste` stores the id; a bad one is refused and the old one stays", function()
    dsetup(true)
    paste("https://discord.com/channels/323456789012345678/323456789012345679/423456789012345678")
    F.command("discord thread paste")
    expect(read((S.threadPath()))).toBe("323456789012345679")
    paste("https://discord.com/channels/323456789012345678/12345")
    F.command("discord thread paste")
    expect(has(allShown(), "thread id has 5 digits")).toBeTrue()
    expect(read((S.threadPath()))).toBe("323456789012345679")
  end)

  it("a URL typed as an argument is refused, not echoed, not stored, not sent to the game", function()
    dfresh()
    F.command("discord " .. WURL)
    F.command("discord paste " .. WURL)
    F.command("discord thread " .. WURL)
    F.command("discord thread " .. THREAD)
    expect(has(allShown(), "fightlog discord paste")).toBeTrue()
    expect(has(allShown(), "REFUSED")).toBeTrue()
    noHook()
    expect(has(allShown(), THREAD)).toBeFalse()
    expect(read((S.webhookPath()))).toBe(nil)
    expect(read((S.threadPath()))).toBe(nil)
  end)

  it("`on`, `off`, `clear` and the status", function()
    dsetup(true)
    F.command("discord off")
    expect(ataxia.settings.fightlog.discord).toBeFalse()
    F.command("discord on")
    expect(ataxia.settings.fightlog.discord).toBeTrue()
    F.command("discord clear")
    expect(read((S.webhookPath()))).toBe(nil)
    expect(read((S.threadPath()))).toBe(nil)
    shown = {}
    F.command("discord")
    expect(has(allShown(), "MISSING")).toBeTrue()
    F.command("discord bogus")
    expect(has(allShown(), "Usage")).toBeTrue()
  end)

  it("a webhook file that is already there is read as it is (also after a reload), with a trailing newline", function()
    dfresh()
    local f = io.open((S.webhookPath()), "wb"); f:write(WURL .. "\r\n"); f:close()
    ataxiaTemp = {}
    local w = S.readWebhook()
    expect(w.id).toBe(WID)
    expect(w.token).toBe(WTOK)
    f = io.open((S.threadPath()), "wb"); f:write(THREAD .. "\n"); f:close()
    expect(S.readThread()).toBe(THREAD)
    f = io.open((S.webhookPath()), "wb"); f:write("garbage"); f:close()
    local w2, why = S.readWebhook()
    expect(w2).toBe(nil)
    expect(has(why, "invalid")).toBeTrue()
    F.command("discord")
    expect(has(allShown(), "INVALID")).toBeTrue()
  end)
end)

describe("discord: the post after a Share", function()
  it("no webhook stored: Share posts nothing to Discord and says nothing about it", function()
    dfresh()
    shareDone()
    expect(#S.index()).toBe(1)
    expect(dposts()).toBe(0)
    expect(has(allShown():lower(), "discord")).toBeFalse()
    expect(has(allShown():lower(), "webhook")).toBeFalse()
  end)

  it("a webhook but no thread: nothing is posted, and the message says how to set the thread", function()
    dsetup(false)
    shareDone()
    expect(dposts()).toBe(0)
    expect(has(allShown(), "NOT POSTED")).toBeTrue()
    expect(has(allShown(), "fightlog discord thread paste")).toBeTrue()
    expect(S.index()[1].posted).toBe(nil)
    expect(S.index()[1].pending).toBe(nil)
  end)

  it("success: one POST with thread_id and wait=true, one line of content, no mentions, then POSTED is on file", function()
    dsetup(true)
    shareDone()
    expect(dposts()).toBe(1)
    local url = dUrl()
    expect(url:find("^https://discord%.com/api/v10/webhooks/" .. WID .. "/" .. WTOK .. "%?thread_id=" .. THREAD .. "&wait=true&j=%d+x%d+$") ~= nil).toBeTrue()
    local p = posts[#posts]
    expect(p.headers["Content-Type"]).toBe("application/json")
    local d = S.dec(p.data)
    expect(d.content).toBe("Leviticus (Monk) W vs Agathon (Serpent): https://ada-young.com/pastebin/abc123")
    expect(d.allowed_mentions ~= nil).toBeTrue()
    expect(#d.allowed_mentions.parse).toBe(0)
    expect(has(p.data, '"parse":[]')).toBeTrue()
    expect(has(p.data, WTOK)).toBeFalse()
    expect(S.index()[1].pending ~= nil).toBeTrue()          -- written BEFORE the request
    dOk()
    local e = S.index()[1]
    expect(e.posted ~= nil).toBeTrue()
    expect(e.pending).toBe(nil)
    expect(has(allShown(), "POSTED")).toBeTrue()
    noHook()
    -- a later click: already posted, no second request
    click("post", e.paste_id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "already posted")).toBeTrue()
    -- the list shows it as posted and offers no [post]
    shown, links = {}, {}
    F.command("shared")
    expect(has(allShown(), "posted")).toBeTrue()
    expect(linkTo("post")).toBe(nil)
  end)

  it("a result that is not W or L is written as - ; the content line uses the classes of S.title", function()
    local e = { ourname = "Leviticus", ourclass = "Monk", oppclass = "Serpent", opponent = "Quin", result = "?", url = "https://ada-young.com/pastebin/x" }
    expect(S.postLine(e)).toBe("Leviticus (Monk) - vs Quin (Serpent): https://ada-young.com/pastebin/x")
    e.result = "L"
    expect(S.postLine(e):find("^Leviticus %(Monk%) L vs Quin") ~= nil).toBeTrue()
    expect(S.postLine({ title = "Thessaly (Monk) W vs A (B)", result = "W", opponent = "A", ourclass = "Monk", oppclass = "B", url = "u" })
      :find("^Thessaly %(Monk%) W vs A %(B%): u$") ~= nil).toBeTrue()
    expect(has(S.postLine({ ourname = "@everyone", opponent = "<@123>", ourclass = "x", oppclass = "y", result = "W", url = "u" }), "@")).toBeFalse()
  end)

  it("a [post] link in `fightlog shared` for a paste that was never posted; it posts once", function()
    dsetup(false)
    shareDone()
    expect(dposts()).toBe(0)
    paste("https://discord.com/channels/323456789012345678/" .. THREAD); F.command("discord thread paste")
    shown, links = {}, {}
    F.command("shared")
    local l = linkTo("post")
    expect(l ~= nil).toBeTrue()
    S.click("post", S.index()[1].paste_id)
    expect(dposts()).toBe(1)
  end)

  it("a double click posts once; a click after the answer posts nothing", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    click("post", id)
    click("post", id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "not been answered yet")).toBeTrue()
    dOk()
    click("post", id)
    click("postforce", id)
    expect(dposts()).toBe(1)
  end)

  it("a late answer (after the wait) is still filed under its paste, and the paste is not posted again", function()
    dsetup(true)
    shareDone()
    local url = dUrl()
    local t = lastTimer(S.POST_WAIT)
    expect(t ~= nil).toBeTrue()
    t.fn()
    expect(has(allShown(), "MAY have arrived")).toBeTrue()
    fire("sysPostHttpDone", url, '{"id":"333456789012345678"}')
    expect(S.index()[1].posted ~= nil).toBeTrue()
    expect(has(allShown(), "came late")).toBeTrue()
    click("post", S.index()[1].paste_id)
    expect(dposts()).toBe(1)
    -- the same answer twice files once
    local lines = 0
    for _ in (read(S.indexPath()) or ""):gmatch('"op":"post"') do lines = lines + 1 end
    fire("sysPostHttpDone", url, "{}")
    local lines2 = 0
    for _ in (read(S.indexPath()) or ""):gmatch('"op":"post"') do lines2 = lines2 + 1 end
    expect(lines2).toBe(lines)
  end)

  it("a timeout leaves the paste UNCONFIRMED: [post] asks first, and [post again] posts", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    fire("sysPostHttpError", "Error transferring " .. dUrl() .. " - timed out", dUrl())
    expect(has(allShown(), "MAY have arrived")).toBeTrue()
    noHook()
    expect(S.index()[1].pending ~= nil).toBeTrue()
    expect(#S.index()).toBe(1)                                -- the ada-young link stays shared
    shown = {}
    click("post", id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "never answered")).toBeTrue()
    expect(linkTo("postforce") ~= nil).toBeTrue()
    click("postforce", id)
    expect(dposts()).toBe(2)
  end)

  it("a reload with a post in flight: the paste is unconfirmed, never free; after a filed post, a reload still says posted", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    ataxiaTemp = {}                                           -- the reload: the session state is gone, the files are not
    click("post", id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "never answered")).toBeTrue()
    -- the answer of the old request arrives after the reload: no job of ours, ignored
    fire("sysPostHttpDone", dUrl(), "{}")
    expect(S.index()[1].posted).toBe(nil)
    click("postforce", id)
    expect(dposts()).toBe(2)
    dOk()
    ataxiaTemp = {}
    click("post", id)
    click("postforce", id)
    expect(dposts()).toBe(2)
    expect(has(allShown(), "already posted")).toBeTrue()
  end)

  it("`off`: Share posts nothing and says so; `on` and a click then post", function()
    dsetup(true)
    F.command("discord off")
    shown = {}
    shareDone()
    expect(dposts()).toBe(0)
    expect(has(allShown(), "posting is off")).toBeTrue()
    F.command("discord on")
    click("post", S.index()[1].paste_id)
    expect(dposts()).toBe(1)
  end)

  it("each failure says its reason, the ada-young link stays, and [post] can be clicked again", function()
    local cases = {
      { "server replied: Bad Request", "400" },
      { "server replied: Unauthorized", "401" },
      { "server replied: Forbidden", "403" },
      { "server replied: Not Found", "wrong (404)" },
      { "Host discord.com not found", "cannot reach Discord" },
      { "Connection refused", "cannot reach Discord" },
    }
    for _, c in ipairs(cases) do
      dsetup(true)
      shareDone()
      local id = S.index()[1].paste_id
      local url = dUrl()
      fire("sysPostHttpError", "Error transferring " .. url .. " - " .. c[1], url)
      expect(has(allShown(), c[2])).toBeTrue()
      noHook()
      expect(#S.index()).toBe(1)
      expect(S.index()[1].pending).toBe(nil)
      expect(S.index()[1].posted).toBe(nil)
      shown = {}
      click("post", id)
      expect(dposts()).toBe(2)
    end
  end)

  it("a token that holds 404 is not read as a 404; the digits of the URL never pick the reason", function()
    expect(has(S.discordReason("Error transferring " .. DW .. "1/abc404def - timed out"), "MAY have arrived")).toBeTrue()
    expect(has(S.discordReason(DW .. "1/x500x - server replied: Forbidden"), "403")).toBeTrue()
    expect(has(S.discordReason("something odd " .. DW .. "1/" .. WTOK), WTOK)).toBeFalse()
  end)

  it("429: one retry after retry_after, then no more; a long retry_after is not waited for", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    local url = dUrl()
    fire("sysPostHttpError", "server replied: Too Many Requests", url, '{"message":"rate","retry_after":2.0}')
    expect(dposts()).toBe(1)
    local t = lastTimer(2.5)
    expect(t ~= nil).toBeTrue()
    t.fn()
    expect(dposts()).toBe(2)
    expect(dUrl() ~= url).toBeTrue()                          -- its own nonce
    local url2 = dUrl()
    fire("sysPostHttpError", "server replied: Too Many Requests", url2, '{"retry_after":1}')
    expect(dposts()).toBe(2)                                  -- one retry at most
    expect(has(allShown(), "also refused")).toBeTrue()
    expect(S.index()[1].pending).toBe(nil)
    -- retry that works
    shown = {}
    click("post", id)
    local u3 = dUrl()
    fire("sysPostHttpError", "server replied: Too Many Requests", u3)          -- no body: the default wait
    local t2 = lastTimer(S.RETRY_DEFAULT + 0.5)
    expect(t2 ~= nil).toBeTrue()
    t2.fn()
    dOk()
    expect(S.index()[1].posted ~= nil).toBeTrue()
    -- a retry_after past the bound: no retry
    dsetup(true)
    shareDone("Bryn")
    local n = dposts()
    fire("sysPostHttpError", "server replied: Too Many Requests", dUrl(), '{"retry_after":3600}')
    expect(dposts()).toBe(n)
    expect(has(allShown(), "click [post] later")).toBeTrue()
  end)

  it("a foreign HTTP event is ignored: another script's URL, a Discord URL with no job of ours, another job's nonce", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    local before = read(S.indexPath())
    shown = {}
    fire("sysPostHttpDone", "https://example.com/hook", '{"id":"1"}')
    fire("sysPostHttpError", "server replied: Forbidden", "https://example.com/hook")
    fire("sysPostHttpDone", "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "?thread_id=" .. THREAD .. "&wait=true", "{}")
    fire("sysPostHttpError", "server replied: Forbidden", "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "?j=1x99")
    fire("sysPostHttpDone", OTHERHOOK .. "?j=1x1", "{}")
    expect(read(S.indexPath())).toBe(before)
    expect(allShown()).toBe("")
    expect(S.index()[1].posted).toBe(nil)
    -- an event with the job's nonce but another webhook id is not ours either
    local nonce = dUrl():match("j=(%d+x%d+)")
    fire("sysPostHttpDone", OTHERHOOK .. "?j=" .. nonce, "{}")
    expect(S.index()[1].posted).toBe(nil)
    dOk()
    expect(S.index()[1].posted ~= nil).toBeTrue()
  end)

  it("the webhook is in no echo, no log, no list, no saved or session table, no upload and no body after a whole flow with every error", function()
    dsetup(true)
    paste(WURL .. "?thread_id=" .. THREAD); F.command("discord paste")
    local name, path = fight("Odin")
    click("share", name)
    answerOk()
    local url = dUrl()
    -- an error text that carries the whole URL, and a bare token
    fire("sysPostHttpError", "Error transferring " .. url .. " - server replied: Forbidden " .. WTOK, url)
    click("post", S.index()[1].paste_id)
    fire("sysPostHttpError", "weird " .. dUrl() .. " " .. WURL .. " " .. WTOK:lower(), dUrl())
    expect(has(allShown(), "REFUSED") or has(allShown(), "FAILED")).toBeTrue()
    click("post", S.index()[1].paste_id)
    dOk()
    F.command("discord"); F.command("shared"); F.command("status"); F.command("discord thread")
    click("keep", name)
    local hay = { allShown(), read(path) or "", read(S.indexPath()) or "", S.enc(ataxia), S.enc(ataxiaTemp) }
    for _, l in ipairs(links) do hay[#hay + 1] = l.code .. " " .. tostring(l.tip) end
    for _, p in ipairs(posts) do hay[#hay + 1] = p.data end
    for i, h in ipairs(hay) do
      expect(has(h, WTOK)).toBeFalse()
      expect(has(h:lower(), WTOK:lower())).toBeFalse()
      expect(has(h, "/api/webhooks/")).toBeFalse()
    end
    -- the only files that hold it are its own; the ada-young body never carries it
    expect(read((S.webhookPath()))).toBe(WURL)
    expect(S.leaks("x " .. WTOK .. " y")).toBeTrue()
    expect(S.leaks("nothing here")).toBeFalse()
  end)

  it("the webhook is not stored where the profile folder syncs; without a folder it is refused", function()
    dfresh()
    local keep = S.tokenPath
    S.tokenPath = function() return nil end
    paste(WURL); F.command("discord paste")
    expect(has(allShown(), "LOCALAPPDATA")).toBeTrue()
    expect(S.webhookPath()).toBe(nil)
    S.tokenPath = keep
    expect(read((S.webhookPath()))).toBe(nil)
  end)
end)

-- ---------------------------------------------------------------------------
-- The Discord step: the review of 2026-12-18 (late job and [post again], reasons, secrets, the 429 retry, the guards)
-- ---------------------------------------------------------------------------
-- Every mock that a test here replaces is put back also when an assertion throws (one shared Lua state).
local function guarded(fn)
  local keepPost = postHTTP
  local ok, err = pcall(fn)
  postHTTP = keepPost
  if not ok then error(err, 0) end
end
local function fightRows(opp, rows)
  seq = seq + 1
  clock = clock + 100 + seq
  ataxiaTemp = ataxiaTemp or {}
  target = opp
  F.start(opp, "attacked by Serpent", true)
  for _, r in ipairs(rows) do F.write("|", r) end
  F.write("P", "3900h, 3000m ex-")
  local path = F.stop("we killed " .. opp)
  made[#made + 1] = path
  return path:match("([^/\\]+)$")
end
local function adaShare(name, pid)
  click("share", name)
  local url = posts[#posts].url
  fire("sysPostHttpDone", url, '{"success":true,"paste_id":"' .. pid .. '","url":"https://ada-young.com/pastebin/' .. pid .. '"}')
end
local function e429(url, resp, body) fire("sysPostHttpError", "server replied: Too Many Requests", url, resp, body) end
local function dstateOf() return ataxiaTemp.fightShare end
local function opsOf(op)
  local n = 0
  for _ in (read(S.indexPath()) or ""):gmatch('"op":"' .. op .. '"') do n = n + 1 end
  return n
end
-- A in flight at Discord, B shared and blocked by the in-flight guard. Returns the ids.
local function twoFights()
  dsetup(true)
  adaShare(fight("Agathon"), "abc123")
  adaShare(fight("Bryn"), "def456")
  return "abc123", "def456"
end

describe("discord review: [post again] after our own timeout", function()
  it("the watchdog fired, then [post again] posts; the old job stays filed; its late answer posts nothing more", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    local old = dUrl()
    lastTimer(S.POST_WAIT).fn()                              -- our own 60 s timeout, through the real timer
    expect(has(allShown(), "MAY have arrived")).toBeTrue()
    expect(dposts()).toBe(1)
    shown = {}
    click("postforce", id)
    expect(dposts()).toBe(2)
    expect(dUrl() ~= old).toBeTrue()
    expect(has(allShown(), "not been answered yet")).toBeFalse()
    -- its late answer counts, and nothing posts again
    fire("sysPostHttpDone", old, '{"id":"333456789012345678"}')
    expect(S.index()[1].posted ~= nil).toBeTrue()
    click("post", id); click("postforce", id)
    expect(dposts()).toBe(2)
  end)

  it("the old late job's refusal must not clear the pending mark of the job that is out now", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    local old = dUrl()
    lastTimer(S.POST_WAIT).fn()
    click("postforce", id)
    expect(dposts()).toBe(2)
    fire("sysPostHttpError", "server replied: Forbidden", old)
    expect(S.index()[1].pending ~= nil).toBeTrue()
  end)

  it("[post again] while the job is NOT late still answers WAIT", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    click("postforce", id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "not been answered yet")).toBeTrue()
  end)
end)

describe("discord review: the reason of a failure, and which failures are certain", function()
  it("Qt's offline text is `Host discord.com not found`: cannot reach Discord, not a deleted webhook", function()
    expect(has(S.discordReason("Host discord.com not found"), "cannot reach Discord")).toBeTrue()
    expect(has(S.discordReason("Error transferring " .. DW .. "1/x - Host discord.com not found"), "cannot reach Discord")).toBeTrue()
    expect(has(S.discordReason("Host discord.com not found"), "404")).toBeFalse()
    expect(has(S.discordReason("server replied: Not Found"), "wrong (404)")).toBeTrue()
  end)

  it("only a refusal that is certain is filed postfail; every other failure stays UNCONFIRMED with [post again]", function()
    local certain = { "server replied: Bad Request", "server replied: Unauthorized", "server replied: Forbidden", "server replied: Not Found",
      "Host discord.com not found", "Connection refused", "SSL handshake failed" }
    local maybe = { "server replied: Internal Server Error", "server replied: Bad Gateway", "Connection closed", "Operation canceled",
      "Error transferring - timed out", "something nobody has seen" }
    for _, c in ipairs(certain) do
      dsetup(true)
      shareDone()
      fire("sysPostHttpError", c, dUrl())
      expect(S.index()[1].pending).toBe(nil)
      expect(opsOf("postfail")).toBe(1)
      expect(has(allShown(), "MAY have arrived")).toBeFalse()
    end
    for _, c in ipairs(maybe) do
      dsetup(true)
      shareDone()
      local id = S.index()[1].paste_id
      fire("sysPostHttpError", c, dUrl())
      expect(S.index()[1].pending ~= nil).toBeTrue()
      expect(opsOf("postfail")).toBe(0)
      expect(has(allShown(), "MAY have arrived")).toBeTrue()
      expect(linkTo("postforce") ~= nil).toBeTrue()
      shown = {}
      click("post", id)
      expect(dposts()).toBe(1)
      expect(has(allShown(), "never answered")).toBeTrue()
    end
  end)
end)

describe("discord review: S.leaks reads the token strings, not the URL", function()
  it("a log with a discord.gg link and a stored webhook uploads; a log with a piece of the webhook token is refused", function()
    dsetup(true)
    local ok1 = fightRows("Cyr", { "Agathon bites you viciously.", "A banner reads https://discord.gg/invite123 here.",
      "A sign reads https://discord.com/channels/1/2 and nothing else." })
    click("share", ok1)
    expect(#posts).toBe(1)
    expect(has(allShown(), "REFUSED")).toBeFalse()
    fire("sysPostHttpDone", posts[1].url, '{"success":true,"paste_id":"abc123","url":"https://ada-young.com/pastebin/abc123"}')
    expect(dposts()).toBe(1)
    local nAda = #posts
    shown = {}
    local bad = fightRows("Dov", { "Agathon bites you viciously.", "A sign reads " .. WTOK:sub(10, 30) .. " here." })
    click("share", bad)
    expect(#posts).toBe(nAda)
    expect(has(allShown(), "REFUSED")).toBeTrue()
    -- the ada-young token is still checked
    shown = {}
    local bad2 = fightRows("Eli", { "Agathon bites you viciously.", "A sign reads " .. TOKEN:sub(3, 20) .. " here." })
    click("share", bad2)
    expect(#posts).toBe(nAda)
    expect(has(allShown(), "REFUSED")).toBeTrue()
  end)
end)

describe("discord review: the 429 retry", function()
  it("the retry is not posted when `fightlog discord off` was typed during the wait", function()
    dsetup(true)
    shareDone()
    e429(dUrl(), {}, '{"retry_after":2}')
    F.command("discord off")
    shown = {}
    lastTimer(2.5).fn()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "off")).toBeTrue()
    expect(S.index()[1].pending).toBe(nil)
    expect(dstateOf().dinflight).toBe(nil)
  end)

  it("the retry is not posted when the paste was deleted during the wait", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    e429(dUrl(), {}, '{"retry_after":2}')
    local f = io.open(S.indexPath(), "ab"); f:write('{"op":"del","paste_id":"' .. id .. '"}\n'); f:close()
    shown = {}
    lastTimer(2.5).fn()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "deleted")).toBeTrue()
    expect(dstateOf().dinflight).toBe(nil)
  end)

  it("retry-after is read from the headers of Mudlet 5.1.2's response table, in any letter case, or from a body string in either place", function()
    local cases = {
      { { headers = { ["Retry-After"] = "3" } }, nil, 3.5 },
      { { headers = { ["retry-after"] = "7" } }, nil, 7.5 },
      { { headers = { ["RETRY-AFTER"] = 2 } }, nil, 2.5 },
      { '{"retry_after":4}', nil, 4.5 },                                         -- the body in the fourth place
      { { headers = {} }, '{"retry_after":6}', 6.5 },                           -- the body one place later (development branch)
      { { headers = { ["Retry-After"] = "nonsense" } }, nil, S.RETRY_DEFAULT + 0.5 },
      { { headers = {} }, nil, S.RETRY_DEFAULT + 0.5 },
      { nil, nil, S.RETRY_DEFAULT + 0.5 },
    }
    for i, c in ipairs(cases) do
      dsetup(true)
      shareDone()
      e429(dUrl(), c[1], c[2])
      expect(lastTimer(c[3]) ~= nil).toBeTrue()
    end
    -- the bound holds for a header too
    dsetup(true)
    shareDone()
    e429(dUrl(), { headers = { ["retry-after"] = "3600" } })
    expect(dposts()).toBe(1)
    expect(has(allShown(), "click [post] later")).toBeTrue()
  end)

  it("the URL we send is on discord.com/api/v10 whatever host was pasted, and its answer is matched", function()
    dfresh()
    paste("https://ptb.discordapp.com/api/webhooks/" .. WID .. "/" .. WTOK); F.command("discord paste")
    paste("https://discord.com/channels/323456789012345678/" .. THREAD); F.command("discord thread paste")
    expect(read((S.webhookPath()))).toBe("https://ptb.discordapp.com/api/webhooks/" .. WID .. "/" .. WTOK)   -- stored as the player gave it
    shareDone()
    expect(dUrl():find("^https://discord%.com/api/v10/webhooks/" .. WID .. "/" .. WTOK .. "%?thread_id=" .. THREAD .. "&wait=true&j=%d+x%d+$") ~= nil).toBeTrue()
    dOk()
    expect(S.index()[1].posted ~= nil).toBeTrue()
  end)

  it("the first watchdog cannot free the slot during the retry wait: no second send goes out", function()
    dsetup(true)
    shareDone()
    local id = S.index()[1].paste_id
    local first = lastTimer(S.POST_WAIT)
    e429(dUrl(), {}, '{"retry_after":2}')
    shown = {}
    first.fn()
    expect(has(allShown(), "no answer from Discord")).toBeFalse()
    click("postforce", id)
    expect(dposts()).toBe(1)
    expect(has(allShown(), "still running")).toBeTrue()
    lastTimer(2.5).fn()
    expect(dposts()).toBe(2)
  end)

  it("a 429 for a job that is already late does not retry (not job.late)", function()
    dsetup(true)
    shareDone()
    local url = dUrl()
    lastTimer(S.POST_WAIT).fn()
    e429(url, {}, '{"retry_after":1}')
    expect(lastTimer(1.5)).toBe(nil)
    expect(dposts()).toBe(1)
    expect(S.index()[1].pending).toBe(nil)                  -- a 429 is a certain refusal
  end)

  it("stale timers: after the answer the old timer says nothing; after a retry the first send's timer does nothing", function()
    dsetup(true)
    shareDone()
    local t = lastTimer(S.POST_WAIT)
    dOk()
    shown = {}
    t.fn()
    expect(allShown()).toBe("")
    -- second job, a retry
    dsetup(true)
    shareDone()
    local first = lastTimer(S.POST_WAIT)
    e429(dUrl(), {}, '{"retry_after":2}')
    lastTimer(2.5).fn()
    expect(dposts()).toBe(2)
    shown = {}
    first.fn()
    expect(allShown()).toBe("")
    expect(dstateOf().dinflight ~= nil).toBeTrue()
  end)

  it("the webhook file replaced, or the thread file deleted, between the 429 and the retry: no post, and it says why", function()
    dsetup(true)
    shareDone()
    e429(dUrl(), {}, '{"retry_after":2}')
    local f = io.open(S.webhookPath(), "wb"); f:write(DW .. "999999999999999999/" .. string.rep("Other", 8)); f:close()   -- a valid webhook, another id
    expect(S.readWebhook() ~= nil).toBeTrue()
    shown = {}
    lastTimer(2.5).fn()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "changed")).toBeTrue()
    expect(S.index()[1].pending).toBe(nil)
    dsetup(true)
    shareDone()
    e429(dUrl(), {}, '{"retry_after":2}')
    os.remove(S.threadPath())
    shown = {}
    lastTimer(2.5).fn()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "changed")).toBeTrue()
    expect(S.index()[1].pending).toBe(nil)
  end)
end)

describe("discord review: nothing sent", function()
  it("postHTTP that returns nil, message: the slot is cleared, the reason is given, a later click posts", function()
    guarded(function()
      dsetup(true)
      local gone = true
      postHTTP = function(data, url, headers)
        if gone and url:find("^https://discord") then return nil, "no network manager" end
        posts[#posts + 1] = { data = data, url = url, headers = headers }
      end
      shareDone()
      expect(dposts()).toBe(0)
      expect(has(allShown(), "no network manager")).toBeTrue()
      expect(dstateOf().dinflight).toBe(nil)
      expect(S.index()[1].pending).toBe(nil)
      expect(opsOf("postfail")).toBe(1)
      gone = false
      click("post", S.index()[1].paste_id)
      expect(dposts()).toBe(1)
    end)
  end)

  it("S.share: postHTTP returns nil, message: the slot and the job are cleared, and the same log can be shared again", function()
    guarded(function()
      reset()
      S.setToken(TOKEN)
      local gone = true
      postHTTP = function(data, url, headers)
        posts[#posts + 1] = { data = data, url = url, headers = headers }
        if gone then return nil, "no network manager" end
      end
      local name = fight("Agathon")
      click("share", name)
      expect(has(allShown(), "no network manager")).toBeTrue()
      expect(has(allShown(), "SHARED")).toBeFalse()
      expect(dstateOf().inflight).toBe(nil)
      expect(next(dstateOf().jobs)).toBe(nil)
      gone = false
      click("share", name)
      expect(#posts).toBe(2)
      expect(has(allShown(), "still running")).toBeFalse()
    end)
  end)

  it("postHTTP that raises, on the first send: slot cleared, postfail written, a later click posts", function()
    guarded(function()
      dsetup(true)
      local boom = true
      postHTTP = function(data, url, headers)
        if boom and url:find("^https://discord") then error("boom", 0) end
        posts[#posts + 1] = { data = data, url = url, headers = headers }
      end
      shareDone()
      expect(dposts()).toBe(0)
      expect(has(allShown(), "boom")).toBeTrue()
      expect(dstateOf().dinflight).toBe(nil)
      expect(next(dstateOf().djobs)).toBe(nil)
      expect(opsOf("postfail")).toBe(1)
      boom = false
      click("post", S.index()[1].paste_id)
      expect(dposts()).toBe(1)
    end)
  end)

  it("postHTTP that raises on the retry: slot cleared, postfail written, a later click posts", function()
    guarded(function()
      dsetup(true)
      local boom = false
      postHTTP = function(data, url, headers)
        if boom and url:find("^https://discord") then error("boom", 0) end
        posts[#posts + 1] = { data = data, url = url, headers = headers }
      end
      shareDone()
      e429(dUrl(), {}, '{"retry_after":2}')
      boom = true
      lastTimer(2.5).fn()
      expect(dposts()).toBe(1)
      expect(has(allShown(), "boom")).toBeTrue()
      expect(dstateOf().dinflight).toBe(nil)
      expect(opsOf("postfail")).toBe(1)
      expect(S.index()[1].pending).toBe(nil)
      boom = false
      click("post", S.index()[1].paste_id)
      expect(dposts()).toBe(2)
    end)
  end)
end)

describe("discord review: the guards", function()
  it("in-flight guard: two fights, one post and `still running`; after the answer B posts", function()
    local a, b = twoFights()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "still running")).toBeTrue()
    click("post", b)
    expect(dposts()).toBe(1)
    dOk()
    click("post", b)
    expect(dposts()).toBe(2)
  end)

  it("onDiscordDone clears the in-flight mark: A answered, then B posts", function()
    local a, b = twoFights()
    dOk()
    expect(dstateOf().dinflight).toBe(nil)
    shown = {}
    click("post", b)
    expect(dposts()).toBe(2)
    expect(has(allShown(), "still running")).toBeFalse()
  end)

  it("onDiscordError clears the in-flight mark: A refused, then B posts", function()
    local a, b = twoFights()
    fire("sysPostHttpError", "server replied: Forbidden", dUrl())
    expect(dstateOf().dinflight).toBe(nil)
    shown = {}
    click("post", b)
    expect(dposts()).toBe(2)
    expect(has(allShown(), "still running")).toBeFalse()
  end)

  it("an error or answer event with no URL argument: no crash, no job matched", function()
    dsetup(true)
    shareDone()
    local before = read(S.indexPath())
    shown = {}
    fire("sysPostHttpError", "server replied: Forbidden")
    fire("sysPostHttpDone")
    fire("sysPostHttpError")
    fire("sysDeleteHttpError", "server replied: Forbidden")
    expect(allShown()).toBe("")
    expect(read(S.indexPath())).toBe(before)
    expect(S.index()[1].posted).toBe(nil)
    dOk()
    expect(S.index()[1].posted ~= nil).toBeTrue()
  end)
end)

describe("discord review 2: the list, what is echoed, what counts as an answer, the thread, the folder", function()
  it("`fightlog shared`: the link of an unconfirmed paste is [post], whose click says when it was sent; only the link in THAT message posts", function()
    dsetup(true)
    shareDone()
    fire("sysPostHttpError", "Error transferring - timed out", dUrl())
    shown, links = {}, {}
    F.command("shared")
    expect(has(allShown(), "unconfirmed")).toBeTrue()
    expect(linkTo("postforce")).toBe(nil)
    local l = linkTo("post")
    expect(l ~= nil).toBeTrue()
    shown, links = {}, {}
    loadstring(l.code)()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "never answered")).toBeTrue()
    expect(has(allShown(), "may already be in the thread")).toBeTrue()
    local again = linkTo("postforce")
    expect(again ~= nil).toBeTrue()
    loadstring(again.code)()
    expect(dposts()).toBe(2)
  end)

  it("a refusal of a pasted text never echoes any part of it, in the setup commands and in the status", function()
    dfresh()
    local pastes = { "https://" .. WTOK, "http://" .. WTOK .. "/x", WTOK .. "://a", "https://" .. WTOK .. ".example.com/api/webhooks/1/2",
      "https://discord.com/api/webhooks/" .. WID .. "/" .. WTOK .. "?" .. WTOK .. "=1", "ftp://" .. WTOK }
    for _, text in ipairs(pastes) do
      shown = {}
      paste(text); F.command("discord paste")
      paste(text); F.command("discord thread paste")
      local f = io.open(S.webhookPath(), "wb"); f:write(text); f:close()
      F.command("discord"); F.command("status")
      click("post", "nope")
      for _, w in ipairs({ WTOK:sub(1, 8), WTOK:sub(12, 22) }) do expect(has(allShown():lower(), w:lower())).toBeFalse() end
      expect(has(allShown(), "REFUSED") or has(allShown(), "INVALID")).toBeTrue()
    end
  end)

  it("an answer with no message id is not a post: a captive portal page, an empty body, a 204 stay UNCONFIRMED with [post again]", function()
    for _, body in ipairs({ "<html>Sign in to the wifi</html>", "", "{}", '{"id":12345}', '{"id":"abc"}' }) do
      dsetup(true)
      shareDone()
      fire("sysPostHttpDone", dUrl(), body)
      expect(S.index()[1].posted).toBe(nil)
      expect(S.index()[1].pending ~= nil).toBeTrue()
      expect(opsOf("post")).toBe(0)
      expect(has(allShown(), "POSTED")).toBeFalse()
      expect(has(allShown(), "MAY have arrived")).toBeTrue()
      expect(linkTo("postforce") ~= nil).toBeTrue()
      expect(dstateOf().dinflight).toBe(nil)
    end
  end)

  it("the thread changed during the 429 wait: the retry does not go to the new thread", function()
    dsetup(true)
    shareDone()
    e429(dUrl(), {}, '{"retry_after":2}')
    local f = io.open(S.threadPath(), "wb"); f:write("999999999999999998"); f:close()
    shown = {}
    lastTimer(2.5).fn()
    expect(dposts()).toBe(1)
    expect(has(allShown(), "changed")).toBeTrue()
    expect(S.index()[1].pending).toBe(nil)
  end)

  it("a fresh install: the folder is made from the top down, one level at a time, as lfs.mkdir does", function()
    local keepLfs, keepTok = lfs, S.tokenPath
    local ok, err = pcall(function()
      local made2, exists = {}, {}
      local acc = ""
      for part in (DIR .. "/"):gmatch("([^/\\]*)[/\\]") do acc = (acc == "" and part) or (acc .. "/" .. part); exists[acc] = true end
      lfs = {
        attributes = function(p) return exists[p] and { mode = "directory" } or nil end,
        mkdir = function(p)
          local parent = p:match("^(.*)/[^/]+$")
          if exists[p] then return nil, "exists" end
          if parent and not exists[parent] then return nil, "no parent" end
          exists[p] = true; made2[#made2 + 1] = p
          return true
        end,
      }
      local base = DIR:gsub("\\", "/") .. "/LEVIfresh/wades-raw/prof"
      S.tokenPath = function() return base .. "/fightshare.token" end
      S.setToken(TOKEN)
      expect(made2[1]).toBe(DIR:gsub("\\", "/") .. "/LEVIfresh")
      expect(made2[#made2]).toBe(base)
      expect(#made2).toBe(3)
    end)
    lfs, S.tokenPath = keepLfs, keepTok
    if not ok then error(err, 0) end
  end)

  it("a reload kills the old handlers: a second load adds none", function()
    local function count() local n = 0 for ev, l in pairs(handlers) do if ev:find("^sys%a+Http") then n = n + #l end end return n end
    local keepTok, keepOld = S.tokenPath, S.oldTokenPath
    reload053()                                              -- a clean start; ataxiaTemp keeps the ids of this load
    local before = count()
    expect(before > 0).toBeTrue()
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua")
    S.tokenPath, S.oldTokenPath = keepTok, keepOld
    expect(count()).toBe(before)
  end)
end)

describe("discord review 3: the way back after a timeout, and an earlier post that may have arrived", function()
  local function follow(action)
    local l = linkTo(action)
    expect(l ~= nil).toBeTrue()
    shown, links = {}, {}
    loadstring(l.code)()
  end
  local function pendingOf() return S.index()[1].pending end

  it("our own timeout: its message carries [post again], and that link posts", function()
    dsetup(true); shareDone()
    shown, links = {}, {}
    lastTimer(S.POST_WAIT).fn()
    follow("postforce")
    expect(dposts()).toBe(2)
  end)

  it("our own timeout, and the link scrolled away: fightlog shared -> [post] warns and sends nothing -> [post again] posts", function()
    dsetup(true); shareDone()
    lastTimer(S.POST_WAIT).fn()
    shown, links = {}, {}
    F.command("shared")
    follow("post")
    expect(dposts()).toBe(1)
    expect(has(allShown(), "may already be in the thread")).toBeTrue()
    follow("postforce")
    expect(dposts()).toBe(2)
  end)

  it("a refused second post does not erase the doubt about the first", function()
    dsetup(true); shareDone()
    fire("sysPostHttpError", "Connection closed", dUrl())
    shown, links = {}, {}
    F.command("shared"); follow("post"); follow("postforce")
    expect(dposts()).toBe(2)
    fire("sysPostHttpError", "server replied with status code 403", dUrl())
    expect(has(allShown(), "EARLIER post")).toBeTrue()
    expect(linkTo("postforce") ~= nil).toBeTrue()
    expect(pendingOf() ~= nil).toBeTrue()
    shown, links = {}, {}
    F.command("shared"); follow("post")
    expect(dposts()).toBe(2)
  end)

  it("a forced post stopped by `off` during the 429 wait, or never sent: the paste stays unconfirmed", function()
    dsetup(true); shareDone()
    lastTimer(S.POST_WAIT).fn()
    shown, links = {}, {}
    F.command("shared"); follow("post"); follow("postforce")
    e429(dUrl(), { headers = { ["retry-after"] = "3" } })
    F.command("discord off")
    lastTimer(3.5).fn()
    expect(dposts()).toBe(2)
    expect(pendingOf() ~= nil).toBeTrue()
    expect(opsOf("postfail")).toBe(0)
    F.command("discord on")
    local keep = postHTTP
    local ok, err = pcall(function()
      postHTTP = function() return false end                 -- refused without an error: nothing was sent
      shown, links = {}, {}
      F.command("shared"); follow("post"); follow("postforce")
      expect(has(allShown(), "nothing was sent")).toBeTrue()
    end)
    postHTTP = keep
    if not ok then error(err, 0) end
    expect(pendingOf() ~= nil).toBeTrue()
    expect(opsOf("postfail")).toBe(0)
  end)

  it("HTTP/2 refusals carry only a number (Qt 6.10.1 and later): each gets its own reason", function()
    for code, want in pairs({ ["400"] = "(400)", ["401"] = "(401)", ["403"] = "(403)", ["404"] = "(404)", ["429"] = "(429)", ["502"] = "(5xx)" }) do
      local why, certain = S.discordReason("Error transferring https://discord.com/x - server replied with status code " .. code)
      expect(has(why, want)).toBeTrue()
      expect(certain).toBe(code ~= "502")
    end
  end)
end)

-- Clean up and restore the shared Lua state.
if F.isRecording() then made[#made + 1] = F.stop("end of tests") end
for _, p in ipairs(made) do os.remove(p) end
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
