--- test_pvp_quiet.lua -- a quieter PvP press (v4.7.700; the maintainer, 2026-12-16: "Implement a less spammy PvP system
-- when I press buttons manually but keep it as effective as it needs to be").
--
-- The fight <profile>/fightlogs/2026-12-16_085948_Arcturus.log (Apostate, 532 s): 1,202 rounds sent against about 160 balances, 192 refused
-- party calls, 1,812 [APO] lines and 1,780 mode lines. This file runs the REAL zz / xx / sr aliases, the REAL Apostate
-- dispatcher (apostate/015), the REAL combatQueue and round-repeat rule (ataxia/003), the REAL send wrapper (031), the
-- REAL decision log (034), the REAL party gate (016) and the REAL trigger bodies that feed them: clean-up/001 (run and
-- clear lines), clean-up/002 (the party refusal) and 007_Party_Friends (a party line).
-- One shared Lua state: every global this file replaces is restored at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realIo = io
local savedContains = table.contains

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LS = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local function slurp(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p)
  return assert((loadstring or load)(assert(slurp(p):match("%]%]%-%-\r?\n(.*)$"), "no header: " .. p), "=" .. p))
end
local aliasFn = {
  zz = body(AL .. "152_First_Attack_(All_Classes).lua"),
  xx = body(AL .. "155_Second_Attack_(All_Classes).lua"),
  sr = body(AL .. "154_Group_(All_Classes).lua"),
}
local pvpAlias = body(AL .. "configs/041_PvP_Quiet.lua")
local queueTrig = body(TR .. "clean-up/001_Queue_Scanning.lua")
local deleteTrig = body(TR .. "clean-up/002_Line_Deletion.lua")
local friendsTrig = body(TR .. "party_targetting/007_Party_Friends.lua")
local TL = dofile("src_new/tests/trigger_lib.lua")
local DELETE_PATH, FRIENDS_PATH = TR .. "clean-up/002_Line_Deletion.lua", TR .. "party_targetting/007_Party_Friends.lua"
-- Read now: io is replaced below.
local QUEUE_PATH = TR .. "clean-up/001_Queue_Scanning.lua"
local LOGIN_TEXT = slurp(SCR .. "login/001_Login_Function.lua")
local PATS = { [DELETE_PATH] = TL.patterns(DELETE_PATH), [FRIENDS_PATH] = TL.patterns(FRIENDS_PATH),
  [QUEUE_PATH] = TL.patterns(QUEUE_PATH) }
local LIVE = { [DELETE_PATH] = (TL.isLive(DELETE_PATH)), [FRIENDS_PATH] = (TL.isLive(FRIENDS_PATH)) }

-- A game line through the trigger's REAL patterns: `matches` as Mudlet builds it, then the body. Nothing runs when no
-- pattern matches the line.
local function gameLine(path, fn, line)
  matches = TL.captures(PATS[path], line)
  if matches then fn() end
  return matches ~= nil
end

local clock = 1764345600.25
local timers, echoes, raw = {}, {}, {}
getEpoch = function() return clock end
tempTimer = function(d, fn) timers[#timers + 1] = { d = d, fn = fn, live = true }; return #timers end
killTimer = function(id) if timers[id] then timers[id].live = false end end
tempTrigger = function() return 7 end
killTrigger = function() end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
getMudletHomeDir = function() return "/home/levi" end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
echo = function(m) echoes[#echoes + 1] = tostring(m) end
expandAlias = function(a) raw[#raw + 1] = "ALIAS " .. tostring(a) end
deleteFull, deleteLine = function() end, function() end
queue_Scan = function() end
table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
ataxiaVersion = "test"
lfs = nil
ataxiaFight = nil
ataxiaWades, ataxiaBoonUse, ataxiaBasher_bashRan = nil, nil, nil
local saves = 0
ataxia_saveSettings = function() saves = saves + 1 end
io = setmetatable({
  open = function() return { write = function() end, close = function() end } end,
  exists = function() return false end,
}, { __index = realIo })

ataxia = { settings = { separator = ";", use = {} }, vitals = {}, defences = {}, afflictions = {}, denizensHere = {},
  parrying = {} }
ataxiaTemp = {}
target = "Bob"
gmcp = { Char = { Status = { class = "Apostate" }, Vitals = { eq = "1", bal = "1" } }, Room = { Info = { num = 1 } } }
function affed(what) return ataxia.afflictions[what] end

local P = {}
getAffProbabilityV3 = function(a) return P[a] or 0 end
haveAffV3 = function(a, th) return (P[a] or 0) >= (th or 0.3) end
haveAff = function(a) return (P[a] or 0) >= 0.3 end
isAffCertainV3 = function(a) return (P[a] or 0) >= 1 end
affConfigV3 = nil
getLockStatusV3 = nil
tAffs = {}
getLockingAffliction = function(what) if what == "name" then return "recklessness" end return "reckless" end

assert(pcall(dofile, SCR .. "misc_scripts/034_Decision_Log.lua"))
assert(pcall(dofile, SCR .. "ataxia/003_Queueing_Related.lua"))
local okT, errT = pcall(dofile, SCR .. "016_Targeting_Functions.lua")
assert(okT, "016: " .. tostring(errT))
local W = ataxiaWhy
local okApo, errApo = pcall(dofile, LS .. "apostate/015_CC_Apostate.lua")
assert(okApo, "apostate/015: " .. tostring(errApo))
-- The other readers of "in a party", the GMCP consumers and the ripple map's walk (a round of several lines).
local okRaid, errRaid = pcall(dofile, SCR .. "013_Raid_Mode_Things_(WIP).lua")
assert(okRaid, "013: " .. tostring(errRaid))
sendGMCP = function() end
local okG, errG = pcall(dofile, SCR .. "misc_scripts/030_GMCP_Consumers.lua")
assert(okG, "030: " .. tostring(errG))
local okMap, errMap = pcall(dofile, SCR .. "mnemosyne/006_Ripple_Map_Window.lua")
assert(okMap, "mnemosyne/006: " .. tostring(errMap))
local okCD, errCD = pcall(dofile, LS .. "class_detect/001_Class_Detect_Engine.lua")
assert(okCD, "class_detect/001: " .. tostring(errCD))

local function fire(d)
  for _, t in ipairs(timers) do
    if t.live and (d == nil or t.d == d) then t.live = false; t.fn() end
  end
end
local function pass() fire(0) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

local function loadWrapper()
  ataxia_sendWrapped, ataxia_rawSend = nil, nil
  send = function(c) raw[#raw + 1] = tostring(c); return true end
  dofile(SCR .. "misc_scripts/031_Traits.lua")
  ataxiaTemp.traitGateSaid = true
end

-- Off balance (true) or on both balances (false). ataxia.vitals is what update_stuff/004 writes from GMCP.
local function offBalance(off)
  ataxia.vitals.bal, ataxia.vitals.eq = not off, not off
end

local function fresh(probs, mode)
  clock = clock + 10
  timers, echoes, raw = {}, {}, {}
  ataxiaTemp = { traitGateSaid = true }
  ataxia.settings = { separator = ";", use = {} }
  ataxia.vitals = { hpp = 90, mp = 4000, maxmp = 5000 }
  ataxia.afflictions, ataxia.defences, ataxia.parrying = {}, {}, {}
  ataxia.playersHere = { "Bob" }
  ataxia.denizensHere = { "a baalzadeen" }
  ataxia.channels = {}
  ataxiaBasher = { enabled = false }
  ataxiagui, zgui = nil, {}
  tdeliverance, havebomb, jestercheese, myaeon, preventriftlock, stoplatency = nil, nil, nil, nil, nil, nil
  tChaseTimer, targetIshere, dir_left = nil, true, nil
  target = "Bob"
  P = {}
  for k, v in pairs(probs or {}) do P[k] = v end
  reboundHold = nil
  apostate.state.mode = mode or "lock"
  apostate.state.daeggerhere = true
  apostate.state.freshblood = false
  apostate.state.wantDisloyalty = false
  apostate.state.disfigureSent, apostate.state.pendingDisfigure = false, false
  apostate.state.disfigureTrigger, apostate.state.asthmaConfirmTimer = nil, nil
  apostate.state.baalzadeenSummonedAt = math.huge
  apostate.curses = {}
  pm = 100
  -- The opener (pentagram and nightmare, phase 2) has its own tests: test_apostate_phase2_2026_12_17.lua.
  apostate.config.opener = false
  -- These cases are about the repeat rule on raw queue lines. With the alias (the default since phase 2) the queue
  -- line names the alias and the body is rewritten by `setalias`: test_apostate_phase2_2026_12_17.lua covers that.
  ataxia.settings.roundDelivery = { apostate = "raw" }
  -- No class known for Bob: the kelp stack starts with clumsy (a FITNESS class would start with weariness).
  ataxia_targetClass = function() return "" end
  ataxiaTemp.apoSleep, ataxiaTemp.apoOpener = nil, nil
  ataxiaTemp.lastAssess = 100
  loadWrapper()
  return W.state()
end

local function press(key, dt)
  clock = clock + (dt or 0.15)
  local ok, err = pcall(aliasFn[key])
  if not ok then error(key .. " threw: " .. tostring(err), 2) end
  pass()
end

local function rounds()
  local n = 0
  for _, l in ipairs(raw) do if l:find("^queue addclear") then n = n + 1 end end
  return n
end

-- The game's queue lines for what reached it, off balance (the log's shape: one clear and one "Added" for the queue
-- line, then "You must regain balance first." and "... was added to your balance queue." for each raw piece).
local function gameQueueLines()
  local n = 0
  for _, l in ipairs(raw) do
    if l:find("^queue addclear") then
      local pieces = 0
      for _ in l:gmatch("[^;]+") do pieces = pieces + 1 end
      n = n + 2 + 2 * (pieces - 1)
    end
  end
  return n
end

local function apoEchoes()
  local n = 0
  for _, e in ipairs(echoes) do if has(e, "[APO]") then n = n + 1 end end
  return n
end
local function modeEchoes()
  local n = 0
  for _, e in ipairs(echoes) do if has(e, "Mode set to") then n = n + 1 end end
  return n
end

-- The game's lines, through the real patterns and bodies of clean-up/001. The run line's shape:
-- kb/raw/live/2026-12-15_lesser_water_elementals.txt:141; the free clear: the same file, :41.
local function runLine(cmd)
  expect(gameLine(QUEUE_PATH, queueTrig, "[System]: Running queued balance command: " .. cmd)).toBeTrue()
end
local function clearLine(text)
  expect(gameLine(QUEUE_PATH, queueTrig, text or "[System]: All queued commands cleared.")).toBeTrue()
end
local function roundLines()
  local out = {}
  for _, l in ipairs(raw) do if l:find("^queue addclear") then out[#out + 1] = l end end
  return out
end

local ok, err = pcall(function()

describe("a repeated round is not sent again (ataxia/003 ataxia_roundRepeat)", function()
  it("10 presses within one balance send ONE round, and the decision log records each skip", function()
    local w = fresh({})
    offBalance(true)
    press("zz")
    local first = clock
    for _ = 2, 10 do press("zz") end
    expect(clock - first < 1.5).toBeTrue() -- the tenth press is inside REPEAT_CAP of the first (ataxia/003)
    expect(rounds()).toBe(1)
    expect(ataxiaTemp.roundRepeat.skipped).toBe(9)
    local r = W._records(nil, 1)[1]
    expect(has(r.dropped, "repeat round: the same round waits in the game's queue")).toBeTrue()
    expect(w.repeats).toBeGreaterThan(0)
  end)

  it("the same 10 presses with `aconfig pvp repeat send` send 10 rounds (the old behaviour), and 5x the queue lines", function()
    fresh({})
    offBalance(true)
    matches = { "aconfig pvp repeat send", "repeat", "send" }
    pvpAlias()
    for _ = 1, 10 do press("zz") end
    expect(rounds()).toBe(10)
    local old = gameQueueLines()
    fresh({})
    offBalance(true)
    for _ = 1, 10 do press("zz") end
    local new = gameQueueLines()
    print(string.format("REPLAY 10 presses in one balance: rounds 10 -> %d, game queue lines %d -> %d", rounds(), old, new))
    expect(new * 5 <= old).toBeTrue()
  end)

  it("a press with a changed curse pair sends again at once", function()
    fresh({})
    offBalance(true)
    press("zz"); press("zz")
    expect(rounds()).toBe(1)
    P.clumsiness = 1 -- the pair moves on from clumsy
    press("zz")
    expect(rounds()).toBe(2)
    local r = roundLines()
    expect(r[1] ~= r[2]).toBeTrue()
  end)

  it("a key with another mode (xx after zz) is a new round and goes", function()
    fresh({})
    offBalance(true)
    press("zz"); press("xx")
    expect(rounds()).toBe(2)
  end)

  it("a run line (the queue ran at recovery) lets the next press go", function()
    fresh({})
    offBalance(true)
    press("zz"); press("zz")
    expect(rounds()).toBe(1)
    runLine("G BODY")
    press("zz")
    expect(rounds()).toBe(2)
  end)

  it("our own clear line keeps the skip; a clear we did not send ends it", function()
    fresh({})
    offBalance(true)
    press("zz")
    clearLine() -- the answer to our own queue addclearfull
    press("zz")
    expect(rounds()).toBe(1)
    clearLine() -- a typed cq: nobody of ours waits for this line
    press("zz")
    expect(rounds()).toBe(2)
  end)

  it("the captured free clear (Queued free commands cleared.) that we did not send ends the skip", function()
    fresh({})
    offBalance(true)
    press("zz")
    clearLine() -- ours
    clearLine("[System]: Queued free commands cleared.")
    press("zz")
    expect(rounds()).toBe(2)
  end)

  it("`queue clear` is not a clear (the game: Unknown queue specified.): the skip stays", function()
    fresh({})
    offBalance(true)
    press("zz")
    send("queue clear")
    press("zz")
    expect(rounds()).toBe(1)
  end)

  it("a bare `cq`, a `clearqueue all` and a `queue insert` each end the skip", function()
    for _, line in ipairs({ "cq", "clearqueue all", "queue insert free 1 stand" }) do
      fresh({})
      offBalance(true)
      press("zz")
      send(line)
      press("zz")
      expect(rounds()).toBe(2)
    end
  end)

  it("another line that clears the queue (cq all;touch shield) ends the skip", function()
    fresh({})
    offBalance(true)
    press("zz")
    send("cq all;touch shield")
    press("zz")
    expect(rounds()).toBe(2)
  end)

  it("with balance and equilibrium up every press goes (no balance is lost)", function()
    fresh({})
    offBalance(false)
    press("zz"); press("zz"); press("zz")
    expect(rounds()).toBe(3)
  end)

  it("a round sent ON balance ran at once: the first press after it, off balance, goes; the next waits", function()
    fresh({})
    offBalance(false)
    press("zz")
    offBalance(true)
    press("zz"); press("zz")
    expect(rounds()).toBe(2)
  end)

  it("the cap: after 1.5 s the same round goes again (a clear we cannot see)", function()
    fresh({})
    offBalance(true)
    press("zz")
    press("zz", 1.6)
    expect(rounds()).toBe(2)
  end)

  it("the basher's rounds are never skipped", function()
    fresh({})
    offBalance(true)
    ataxiaBasher.enabled = true
    send("queue addclearfull freestand kill 123")
    send("queue addclearfull freestand kill 123")
    expect(rounds()).toBe(2)
  end)

  it("a line that does not touch a queue passes and leaves the skip", function()
    fresh({})
    offBalance(true)
    press("zz")
    send("endure")
    press("zz")
    expect(rounds()).toBe(1)
  end)

  it("a line that adds to a queue without clearing it ends the skip (a round of several lines)", function()
    fresh({})
    offBalance(true)
    press("zz")
    send("queue prepend free summon baalzadeen")
    press("zz")
    expect(rounds()).toBe(2)
  end)

  it("a multi-line round (shikudo/011's blackout shape): the second press sends its clear again", function()
    fresh({})
    offBalance(true)
    for _ = 1, 2 do
      send("queue addclear free mind blackout")
      send("queue add free combo Bob sweep ruku nervestrike")
    end
    expect(rounds()).toBe(2)
  end)

  it("MAP.walkTo twice while off balance leaves the game's queue e,n,n (not e,n,n,n,n)", function()
    fresh({})
    offBalance(true)
    local MAP = ataxia.mnemosyne.map
    local savedPath, savedEcho = MAP.path, ataxia.mnemosyne.echo
    MAP.current, MAP.path = 1, function() return { "e", "n", "n" } end
    ataxia.mnemosyne.echo = function() end
    MAP.walkTo(7); MAP.walkTo(7)
    MAP.path, ataxia.mnemosyne.echo, MAP.current = savedPath, savedEcho, nil
    -- The game's free queue, from what reached it: ADDCLEAR empties it and adds, ADD appends.
    local q = {}
    for _, l in ipairs(raw) do
      local verb, what = l:match("^queue (%a+) free (.+)$")
      if verb == "addclear" then q = { what } elseif verb == "add" then q[#q + 1] = what end
    end
    expect(table.concat(q, ",")).toBe("e,n,n")
  end)
end)

describe("the [APO] line and the mode line print on a change (apostate/015)", function()
  it("10 presses with the same pair: one [APO] line and one mode line; the pick keeps the stuck list", function()
    fresh({})
    offBalance(true)
    for _ = 1, 10 do press("zz") end
    expect(apoEchoes()).toBe(1)
    expect(modeEchoes()).toBe(1)
    local r = W._records(nil, 2)
    local seen = false
    for _, x in ipairs(r) do if has(x.pickWhy, "stuck: none") then seen = true end end
    expect(seen).toBeTrue()
  end)

  it("a new pair prints again, and so does a new mode", function()
    fresh({})
    press("zz")
    P.clumsiness = 1
    press("zz")
    press("xx")
    expect(apoEchoes()).toBe(3)
    expect(modeEchoes()).toBe(2)
  end)

  it("`aconfig pvp echo full` prints on every press", function()
    fresh({})
    matches = { "aconfig pvp echo full", "echo", "full" }
    pvpAlias()
    expect(ataxia.settings.pvpEcho).toBe("full")
    for _ = 1, 4 do press("zz") end
    expect(apoEchoes()).toBe(4)
    expect(modeEchoes()).toBe(4)
    matches = { "aconfig pvp echo changes", "echo", "changes" }
    pvpAlias()
    expect(ataxia.settings.pvpEcho).toBeNil()
  end)

  it("`aconfig pvp` alone shows the counts", function()
    fresh({})
    offBalance(true)
    press("zz"); press("zz")
    echoes = {}
    matches = { "aconfig pvp" }
    pvpAlias()
    expect(has(echoes[1], "1 rounds sent, 1 repeats not sent")).toBeTrue()
  end)
end)

describe("a party call goes only in a party (ataxia/016 ataxia_inParty)", function()
  it("no channel list read yet: the call goes, as before", function()
    fresh({})
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("a channel list with no party: no call, with the reason", function()
    fresh({})
    ataxia.channels = { ct = "Mhaldor", newbie = "Newbie" }
    local okCall, why = ataxia_partyCallAllowed("Bob")
    expect(okCall).toBeFalse()
    expect(why).toBe("no party channel in GMCP Comm.Channel.List")
    ataxia.channels.party = "Party"
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("the game's refusal (clean-up/002) stops calls; a party line (007) starts them again", function()
    fresh({})
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    local okCall, why = ataxia_partyCallAllowed("Bob")
    expect(okCall).toBeFalse()
    expect(has(why, "the game said we are in no party")).toBeTrue()
    expect(gameLine(FRIENDS_PATH, friendsTrig, "You have joined Tabethys's party.")).toBeTrue()
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("a party WE formed: our own (Party) line turns the calls on again", function()
    fresh({})
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    expect(gameLine(FRIENDS_PATH, friendsTrig, '(Party): You say, "Form up."')).toBeTrue()
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("GMCP Comm.Channel.Text on the party channel turns the calls on again (misc_scripts/030)", function()
    fresh({})
    ataxia.channels = { ct = "Mhaldor" }
    expect((ataxia_partyCallAllowed("Bob"))).toBeFalse()
    gmcp.Comm = { Channel = { Text = { channel = "party", talker = "Leviticus", text = "(Party): You say, \"hi\"" } } }
    ataxiaGmcpConsumers_onChannelText()
    gmcp.Comm = nil
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("mindnet (013) reads the same: after the game's refusal it calls nobody, even with a stale party channel", function()
    fresh({})
    ataxia.channels = { ct = "Mhaldor", party = "Party" }
    ataxiaNDB = { cityEnemies = {} }
    ataxiaNDB_getCitizenship = function() return "Cyrene" end
    gmcp.Char.Status.name = "Leviticus"
    expect(ataxia_mindnetTellParty("Xylarys", "the Wilds")).toBeTrue()
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    expect(ataxia_mindnetTellParty("Xylarys", "the Wilds")).toBeFalse()
    gmcp.Char.Status.name = nil
  end)

  it("a party line, then the game's refusal: no call (the newer word wins)", function()
    fresh({})
    expect(gameLine(FRIENDS_PATH, friendsTrig, '(Party): Arcturus says, "hi"')).toBeTrue()
    clock = clock + 1
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    expect((ataxia_partyCallAllowed("Bob"))).toBeFalse()
  end)

  it("after a refusal the real Comm.Channel.List handler (030) decides: with party yes, without no", function()
    fresh({})
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    gmcp.Comm = { Channel = { List = { { name = "ct", caption = "Mhaldor" }, { name = "party", caption = "Party" } } } }
    ataxiaGmcpConsumers_onChannelList()
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    gmcp.Comm = { Channel = { List = { { name = "ct", caption = "Mhaldor" } } } }
    ataxiaGmcpConsumers_onChannelList()
    gmcp.Comm = nil
    expect((ataxia_partyCallAllowed("Bob"))).toBeFalse()
  end)

  it("levilogin's real reset lines forget a refusal: with no list read, calls go", function()
    fresh({})
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    expect((ataxia_partyCallAllowed("Bob"))).toBeFalse()
    -- The whole levilogin() needs the full client; its reset block runs as written (test_bash_alias_round does the same).
    local block = assert(LOGIN_TEXT:match('\n(ataxia_resetTargetBals%(%).-)\nataxia_loginTarget%(%)'))
    local savedReset = ataxia_resetTargetBals
    ataxia_resetTargetBals = function() end
    assert((loadstring or load)(block))()
    ataxia_resetTargetBals = savedReset
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("classDetect: a (Party) line does not make a party for the curing set; only the list or a refusal decides", function()
    fresh({})
    ataxia.channels = { ct = "Mhaldor" }
    expect(gameLine(FRIENDS_PATH, friendsTrig, '(Party): Arcturus says, "hi"')).toBeTrue()
    expect(classDetect.inParty()).toBeFalse()
    ataxia.channels.party = "Party"
    expect(classDetect.inParty()).toBeTrue()
    expect(gameLine(DELETE_PATH, deleteTrig, "You are not the member of any party.")).toBeTrue()
    expect(classDetect.inParty()).toBeFalse()
  end)

  it("both triggers run: every folder above them is on", function()
    expect(LIVE[DELETE_PATH]).toBeTrue()
    expect(LIVE[FRIENDS_PATH]).toBeTrue()
  end)

  it("another line of clean-up/002 does not stop the calls", function()
    fresh({})
    matches = { "You must regain balance first." }
    deleteTrig()
    expect((ataxia_partyCallAllowed("Bob"))).toBeTrue()
  end)

  it("PvE stays off without pvecalls, in a party or not", function()
    fresh({})
    ataxia.channels = { party = "Party" }
    expect((ataxia_partyCallAllowed("12345"))).toBeFalse()
    ataxia.settings.pvePartyCalls = true
    expect((ataxia_partyCallAllowed("12345"))).toBeTrue()
  end)
end)

end)
if not ok then
  it("pvp quiet suite loads", function() error(err, 0) end)
end

-- Restore the shared Lua state.
io = realIo
table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
