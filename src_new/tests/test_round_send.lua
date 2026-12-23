--- test_round_send.lua -- round delivery by server alias (ataxia/003, plan step 3, 2026-11-01).
--
-- Mudlet splits `;` on our side, so `queue addclear free a;b;c` queues only `a`. The shim sends
-- `setalias lvfree a/b/c`, then `queue addclear free lvfree`. It was off by default for Monk until
-- wave B3 (2026-12-17): a Monk round goes by alias now unless the player chose `aconfig rounds raw`. kb/mechanics/balance-and-queueing.md has the evidence.
--
-- Loads the REAL send wrapper (misc_scripts/031), the shim, combatQueue, the Shikudo offences, queue_Scan,
-- the fight log and the gag trigger. `send` here is the mock's own, which splits `;` as Mudlet does.
-- Every global these create or change is restored at the end (one shared Lua state for all test files).

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")

local ROOT = "src_new/"
local LEVI = ROOT .. "scripts/levi_ataxia/levi/"
local SH = LEVI .. "levi_scripts/shikudo/"
local QUEUEING = LEVI .. "ataxia/ataxia/003_Queueing_Related.lua"
local TRAITS = LEVI .. "ataxia/misc_scripts/031_Traits.lua"
local KAIKATA = LEVI .. "ataxia/monk/004_Kai_And_Kata.lua"
local SCAN = LEVI .. "ataxia/misc_scripts/001_Queue_Scanning.lua"
local FIGHTLOG = LEVI .. "ataxia/misc_scripts/026_Fight_Log.lua"
local TRIG = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/800_Gag_Round_Alias.lua"
local HELD_BAL = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/001_QUEUE_COLOR_BALANCE.lua"
local HELD_EQ = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/007_QUEQUE_COLOR_EQUILIBRIUM.lua"
local TARGETING = LEVI .. "ataxia/016_Targeting_Functions.lua"
local ALIAS = ROOT .. "aliases/levi_ataxia/for_levi/levi_062424/configs/033_Rounds.lua"
local SHIELD_KEY = ROOT .. "aliases/levi_ataxia/for_levi/levi_062424/combat_aliases/004_shielding_cward.lua"
local TAROT_LUST = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/lust/001_Tarot_Lust.lua"
local LOGIN = LEVI .. "ataxia/login/001_Login_Function.lua"

local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), p)) end

local now = 1000
getEpoch = function() return now end
cecho = function() end
local echoed = {}
ataxiaEcho = function(s) echoed[#echoed + 1] = s end
tempTimer = function() end
sendGMCP = function() end
local saves = 0
ataxia_saveSettings = function() saves = saves + 1 end
isTargeted = function(n) return type(n) == "string" and type(target) == "string" and n:lower() == target:lower() end
ataxia_isClass = function(c) return c:lower() == "monk" end
selectCurrentLine, fg, resetFormat = function() end, function() end, function() end
deleteFull, enableTrigger = function() end, function() end
ataxiaBasher = { enabled = false }
ataxia = { vitals = {}, settings = {}, afflictions = {} }
ataxiaTemp = {}
tAffs = {}
target = "Sadey"
lb = {}
tBals = { tree = true, timers = {} }
gmcp = { Char = { Status = { class = "Monk" }, Items = {} }, Room = {} }
local targetClass = "Unknown"
ataxiaNDB_getClass = function() return targetClass end

-- Capture the handlers monk/004 and the fight log register for what we send.
local handlers = {}
registerAnonymousEventHandler = function(ev, fn)
  handlers[ev] = handlers[ev] or {}
  table.insert(handlers[ev], fn)
  return #handlers[ev]
end
killAnonymousEventHandler = function() end

-- The wrapper wraps what `send` is when 031 loads. An earlier file may have left a wrapper flag set.
ataxia_sendWrapped, ataxia_rawSend = nil, nil
send = mock.send

for _, f in ipairs({ QUEUEING, TRAITS, KAIKATA, SCAN, SH .. "006_CC_Shikudo_Dispatch.lua",
                     SH .. "007_CC_Shikudo_Lock.lua", SH .. "010_Shikudo_Strike_Ledger.lua",
                     SH .. "011_Shikudo_Telepathy.lua", SH .. "013_Shikudo_Group_Damage.lua", FIGHTLOG }) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

local realCombatQueue = combatQueue

-- A Monk with the flag as given, no target state, an empty send record. nil = the flag OFF (`aconfig rounds raw`, which a
-- Monk had by default until wave B3); "unset" = no setting stored: the default, alias since wave B3 (ataxia/003
-- ROUND_DEFAULT_ALIAS).
local function fresh(flag)
  local rd = nil
  if flag ~= "unset" then rd = { monk = flag or "raw" } end
  ataxia.settings = { separator = ";", roundDelivery = rd }
  ataxia.vitals = { form = "Oak", kata = 0, eq = true, mpp = 90 }
  ataxia.playersHere = { "Sadey", "Akri" }
  ataxia.retardation, retardDropDetectionTimer = nil, nil
  ataxia.afflictions = {}
  ataxiaBasher = { enabled = false }
  ataxiaTemp = {}
  gmcp.Char.Status.class = "Monk"
  target = "Sadey"
  tAffs = {}
  tBals = { tree = true, timers = {} }
  haveAff = function(a) return tAffs[a] and true or false end
  combatQueue, reboundHold, tCity = realCombatQueue, nil, nil
  tChaseTimer, jestercheese, myaeon, preventriftlock, stoplatency = nil, nil, nil, nil, nil
  dir_left, targetIshere = nil, nil
  havebomb, tdeliverance = nil, nil
  lb = { Sadey = { hits = { head = 0, torso = 0, ["left arm"] = 0, ["right arm"] = 0,
    ["left leg"] = 0, ["right leg"] = 0 } } }
  gmcp.Char.Items.List = { location = "inv", items = {
    { id = "489282", name = "a twisted oaken staff" },
  } }
  shikudo.invEvent("gmcp.Char.Items.List")
  echoed = {}
  saves = 0
  mock.reset()
end

local function sent() return mock.sent_commands end

-- The exact lines that reached Mudlet's own send, and the argument after each, without the mock's split.
local function rawCalls(fn)
  local calls, saved = {}, ataxia_rawSend
  ataxia_rawSend = function(cmd, echo) calls[#calls + 1] = { cmd = cmd, echo = echo } end
  local ok, err = pcall(fn)
  ataxia_rawSend = saved
  if not ok then error(err, 0) end
  return calls
end

local function same(list, want)
  local a, b = table.concat(list, " | "), table.concat(want, " | ")
  if a ~= b then error("sent: [" .. a .. "]\nwant: [" .. b .. "]", 2) end
end

-- Lines that must leave unchanged with the flag off, and with it on when they are not a plain chain.
local ROUNDS = {
  "queue addclear free a;b;c",
  "queue addclearfull freestand stand;a;b",
  "queue addclear eqbal a;b",
  "queue addclear free combo Sadey a b c",
  "cq all;touch shield",
  "touch tree",
}

describe("flag off: every send is byte-identical", function()
  local function untouched(flag, setupFn)
    for _, line in ipairs(ROUNDS) do
      fresh(flag)
      if setupFn then setupFn() end
      local calls = rawCalls(function() send(line, false) end)
      expect(#calls).toBe(1)
      expect(calls[1].cmd).toBe(line)
      expect(calls[1].echo).toBe(false)
    end
  end

  it("the flag was set raw by the player (a Monk's default until wave B3)", function() untouched(nil) end)
  it("the flag says raw", function() untouched("raw") end)

  it("the second argument still reaches Mudlet's send, and a missing one stays missing", function()
    fresh(nil)
    local calls = rawCalls(function() send("queue addclear free a;b") end)
    expect(calls[1].echo).toBeNil()
  end)

  it("it leaves no state behind", function()
    fresh(nil)
    send("queue addclear free a;b;c")
    expect(ataxiaTemp.roundSend).toBeNil()
  end)

  it("the measured problem: Mudlet's split queues only the first command", function()
    fresh(nil)
    send("queue addclear free a;b;c")
    same(sent(), { "queue addclear free a", "b", "c" })
  end)
end)

describe("flag on: one alias, one queue line", function()
  it("sends exactly setalias, then the queue line, with no ; left", function()
    fresh("alias")
    send("queue addclear free a;b;c")
    same(sent(), { "setalias lvfree a/b/c", "queue addclear free lvfree" })
  end)

  it("setalias is silent, and the queue line keeps the caller's argument", function()
    fresh("alias")
    local calls = rawCalls(function() send("queue addclear free a;b", false) end)
    expect(calls[1].cmd).toBe("setalias lvfree a/b")
    expect(calls[1].echo).toBe(false)
    expect(calls[2].cmd).toBe("queue addclear free lvfree")
    expect(calls[2].echo).toBe(false)
    fresh("alias")
    calls = rawCalls(function() send("queue addclear free a;b") end)
    expect(calls[2].echo).toBeNil()
  end)

  it("sends no setalias when the text has not changed, and a new one when it has", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclear free a;b")
    same(sent(), { "queue addclear free lvfree" })
    mock.reset()
    send("queue addclear free a;c")
    same(sent(), { "setalias lvfree a/c", "queue addclear free lvfree" })
  end)

  it("keeps ADDCLEARFULL", function()
    fresh("alias")
    send("queue addclearfull eqbal a;b")
    same(sent(), { "setalias lveqbal a/b", "queue addclearfull eqbal lveqbal" })
  end)

  it("reads the verb and the type in any case", function()
    fresh("alias")
    send("QUEUE AddClear FREE a;b")
    same(sent(), { "setalias lvfree a/b", "queue addclear free lvfree" })
  end)

  it("joins on the package's own separator as well", function()
    fresh("alias")
    ataxia.settings.separator = "::"
    send("queue addclear free a::b;c")
    same(sent(), { "setalias lvfree a/b/c", "queue addclear free lvfree" })
  end)

  it("trims each command and drops empty ones", function()
    fresh("alias")
    send("queue addclear free  a ; ;combo Sadey b ;")
    same(sent(), { "setalias lvfree a/combo Sadey b", "queue addclear free lvfree" })
  end)

  it("takes ASSESS out first, when we lack the trait", function()
    fresh("alias")
    ataxia.settings.traits = { list = {} }
    send("queue addclear free wield x;combo Sadey a b c;assess Sadey")
    same(sent(), { "setalias lvfree wield x/combo Sadey a b c", "queue addclear free lvfree" })
  end)
end)

describe("flag on: what passes through unchanged", function()
  local LINES = {
    { "a / in the payload", "queue addclear free a/b;c" },
    { "a % in the payload", "queue addclear free a%b;c" },
    { "a { in the payload", "queue addclear free a{b;c" },
    { "stand;<dir>", "queue addclear free stand;n" },
    { "stand;<long dir>", "queue addclear free stand;northeast" },
    { "stand;tumble <dir>", "queue addclear free stand;tumble sw" },
    { "stand;mountjump <dir>", "queue addclear free stand;mountjump s" },
    { "a chase in the prefix", "queue addclear free g body;g gold;stand;w;combo Sadey a" },
    { "queue add", "queue add free a;b" },
    { "queue insert", "queue insert free 1 a;b" },
    { "queue prepend", "queue prepend free a;b" },
    { "a custom type", "queue addclear eb!p!w!t a;b" },
    { "an unknown type", "queue addclear swimming a;b" },
    { "no space after the type", "queue addclear free;stand;stand;wield staff;combo Sadey a" },
    { "one command", "queue addclear free combo Sadey a" },
    { "one command and a trailing ;", "queue addclear free combo Sadey a;" },
    { "stand alone", "queue addclear free stand;" },
    { "not a queue line", "cq all;touch shield" },
    { "a stand in full", "queue addclear full stand;a" },
  }
  for _, row in ipairs(LINES) do
    it(row[1], function()
      fresh("alias")
      local calls = rawCalls(function() send(row[2]) end)
      expect(#calls).toBe(1)
      expect(calls[1].cmd).toBe(row[2])
    end)
  end

  it("the length cap: 138 characters go by alias, 139 stay raw", function()
    local function chain(n)
      local a = string.rep("x", 60)
      return a .. ";" .. a .. ";" .. string.rep("y", n - 122)
    end
    fresh("alias")
    send("queue addclear free " .. chain(138))
    same(sent(), { "setalias lvfree " .. chain(138):gsub(";", "/"), "queue addclear free lvfree" })
    expect(#(sent()[1]:sub(#"setalias lvfree " + 1))).toBe(138)
    fresh("alias")
    local calls = rawCalls(function() send("queue addclear free " .. chain(139)) end)
    expect(#calls).toBe(1)
    expect(calls[1].cmd).toBe("queue addclear free " .. chain(139))
  end)
end)

describe("a pass-through leaves no stale alias queued", function()
  it("in the same queue the raw ADDCLEAR replaces it, so nothing more is sent", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclear free stand;n")
    same(sent(), { "queue addclear free stand", "n" })
    expect(ataxiaTemp.roundSend.queued.free).toBeNil()
  end)

  it("in another queue it is cleared first", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclear freestand stand;n")
    same(sent(), { "clearqueue free", "queue addclear freestand stand", "n" })
    expect(ataxiaTemp.roundSend.queued.free).toBeNil()
  end)

  it("so does a one-command line and a custom type", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclear eqbal combo Sadey a")
    same(sent(), { "clearqueue free", "queue addclear eqbal combo Sadey a" })
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclear eb!p!w!t combo Sadey a")
    same(sent(), { "clearqueue free", "queue addclear eb!p!w!t combo Sadey a" })
  end)

  it("ADDCLEARFULL wipes every queue itself", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue addclearfull eqbal stand;n")
    same(sent(), { "queue addclearfull eqbal stand", "n" })
    expect(ataxiaTemp.roundSend.queued.free).toBeNil()
  end)

  it("a line that only adds does not supersede the round, so the alias stays", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    send("queue add free c")
    same(sent(), { "queue add free c" })
    expect(ataxiaTemp.roundSend.queued.free).toBeTrue()
  end)

  it("an alias round in another queue clears the old alias too", function()
    fresh("alias")
    send("queue addclear eqbal a;b")
    mock.reset()
    send("queue addclear free c;f")
    same(sent(), { "clearqueue eqbal", "setalias lvfree c/f", "queue addclear free lvfree" })
  end)

  -- A run line cannot say which press it answers. Round B can replace round A while A's run line is
  -- in flight, so that line must not mark the queue empty: B would then fire beside the next line.
  it("a run line does not mark the queue empty, because a newer round may wait there", function()
    fresh("alias")
    send("queue addclear free a;b")
    send("queue addclear free c;f")
    ataxia_roundRan("LVFREE")
    mock.reset()
    send("queue addclear freestand combo Sadey a b c")
    same(sent(), { "clearqueue free", "queue addclear freestand combo Sadey a b c" })
    expect(ataxiaTemp.roundSend.queued.free).toBeNil()
  end)
end)

-- The next attack press rewrites `lvfree`, and the game reads the alias when it fires. So a line in
-- that slot only runs if recovery lands before the next press. These lines must not wait there.
describe("a line that must not wait in the attack's slot stays raw", function()
  local shieldKey = body(SHIELD_KEY)
  local function press(word)
    matches = { word, word }
    shieldKey()
  end
  local function sentBy(flag, fn)
    fresh(flag)
    fn()
    return table.concat(sent(), " | ")
  end

  it("ts sends the same lines with the flag on as with it off", function()
    local off = sentBy(nil, function() press("ts") end)
    expect(off).toBe("queue addclear freestand g body | g gold | touch shield")
    expect(sentBy("alias", function() press("ts") end)).toBe(off)
  end)

  it("cwd sends the same lines with the flag on as with it off", function()
    local off = sentBy(nil, function() press("cwd") end)
    expect(off).toBe("queue addclear freestand g body | g gold | curseward")
    expect(sentBy("alias", function() press("cwd") end)).toBe(off)
  end)

  -- v4.7.800: with nothing to pick up the prefix is empty. The shield must not take the queue's place: the next attack press
  -- would clear it (rawFilled, ROUND_RAW).
  it("ts with an empty prefix: a stand is queued and the shield still goes raw", function()
    fresh("alias")
    ataxiaTemp.roomLoot = {}
    press("ts")
    same(sent(), { "queue addclear freestand stand", "touch shield" })
  end)

  it("ts, then an attack press: the shield still goes out as its own line, and no alias holds it", function()
    fresh("alias")
    press("ts")
    shikudo.dispatch()
    local own = 0
    for _, line in ipairs(sent()) do
      if line == "touch shield" then own = own + 1 end
      if line:find("^setalias") and line:find("touch shield", 1, true) then error("an alias holds the shield: " .. line) end
    end
    expect(own).toBe(1)
  end)

  it("an attack waiting in free is cleared first, and the next press queues it again", function()
    fresh("alias")
    shikudo.dispatch()
    mock.reset()
    press("ts")
    same(sent(), { "clearqueue free", "queue addclear freestand g body", "g gold", "touch shield" })
    mock.reset()
    shikudo.dispatch()
    same(sent(), { "queue addclear free lvfree" })
  end)

  it("a tarot lust's reject stays raw, so its enemy cannot be rewritten away", function()
    fresh("alias")
    ataxia.lustedto = {}
    ataxia_needReject = function() return true end
    ataxia_boxEcho = function() end
    matches = { "the lust line", "Bob" }
    -- Mudlet's own helper, absent from the mock. It is not a global, so the end of this file cannot restore it.
    local savedContains = table.contains
    table.contains = function(t, v)
      for _, x in ipairs(t) do if x == v then return true end end
      return false
    end
    local ok, calls = pcall(rawCalls, body(TAROT_LUST))
    table.contains = savedContains
    if not ok then error(calls, 0) end
    expect(#calls).toBe(1)
    expect(calls[1].cmd).toBe("queue addclear free reject Bob;enemy Bob")
    expect(ataxiaTemp.roundSend == nil or ataxiaTemp.roundSend.aliases.lvfree == nil).toBeTrue()
  end)

  it("the words are read in any case, and a target's name is not one of them", function()
    fresh("alias")
    local calls = rawCalls(function() send("queue addclear free stand;TOUCH SHIELD") end)
    expect(#calls).toBe(1)
    fresh("alias")
    send("queue addclear free wield x;combo Reject a")
    same(sent(), { "setalias lvfree wield x/combo Reject a", "queue addclear free lvfree" })
  end)

  -- MIND BLACKOUT hides the combo behind it, and that combo goes by `queue add`, raw. With the
  -- blackout in an alias the two wait in different queues, so the combo could run first, unhidden.
  it("MIND BLACKOUT's press sends the same lines with the flag on as with it off", function()
    local function vv(flag)
      return sentBy(flag, function()
        ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
        tAffs = { paralysis = true }
        shikudo.tele.blackout = true
        local ok, err = pcall(shikudo.dispatchMind)
        shikudo.tele.blackout = false
        if not ok then error(err, 0) end
      end)
    end
    local off = vv(nil)
    expect(off:find("mind blackout", 1, true) ~= nil).toBeTrue()
    expect(off:find("queue add free wield staff489282", 1, true) ~= nil).toBeTrue()
    expect(vv("alias")).toBe(off)
  end)
end)

describe("the gates", function()
  it("another class stays raw, even with the flag in its slot", function()
    fresh("alias")
    gmcp.Char.Status.class = "Serpent"
    ataxia.settings.roundDelivery.serpent = "alias"
    expect(ataxia_roundMode()).toBe("raw")
    local calls = rawCalls(function() send("queue addclear free a;b") end)
    expect(calls[1].cmd).toBe("queue addclear free a;b")
    expect(#calls).toBe(1)
  end)

  it("no class known yet stays raw", function()
    fresh("alias")
    gmcp.Char.Status.class = nil
    expect(ataxia_roundMode()).toBe("raw")
    gmcp.Char.Status.class = "Monk"
  end)

  it("the basher stays raw", function()
    fresh("alias")
    ataxiaBasher.enabled = true
    expect(ataxia_roundMode()).toBe("raw")
    local calls = rawCalls(function() send("queue addclearfull freestand stand;a;b") end)
    expect(calls[1].cmd).toBe("queue addclearfull freestand stand;a;b")
    expect(#calls).toBe(1)
    ataxiaBasher.enabled = false
    expect(ataxia_roundMode()).toBe("alias")
  end)

  -- Wave B3 (2026-12-17, build rule 2): a Monk round is one queue entry by default. Break-back: take monk out of
  -- ROUND_DEFAULT_ALIAS (ataxia/003): roundMode is "raw" with no setting stored.
  it("the default is alias since wave B3: no setting exists until the user chooses", function()
    fresh("unset")
    expect(ataxia_roundMode()).toBe("alias")
    expect(ataxia.settings.roundDelivery).toBeNil()
    local src = read(LEVI .. "ataxia/002_Check_For_Any_Missing_Variables.lua")
      .. read(LEVI .. "ataxia/001_Save_Load_Settings.lua")
    expect(src:find("roundDelivery", 1, true)).toBeNil()
  end)
end)

describe("aconfig rounds", function()
  local run = body(ALIAS)
  local function press(arg)
    matches = { "aconfig rounds" .. (arg and (" " .. arg) or ""), arg }
    run()
  end

  it("alias saves it under the class, and raw puts it back", function()
    fresh(nil)
    press("alias")
    expect(ataxia.settings.roundDelivery.monk).toBe("alias")
    expect(ataxia_roundMode()).toBe("alias")
    expect(saves).toBe(1)
    press("raw")
    expect(ataxia.settings.roundDelivery.monk).toBe("raw")
    expect(ataxia_roundMode()).toBe("raw")
    expect(saves).toBe(2)
  end)

  it("with no argument it only shows the setting, and says it is not proven", function()
    fresh("unset")
    press(nil)
    expect(saves).toBe(0)
    expect(ataxia.settings.roundDelivery).toBeNil()
    expect(table.concat(echoed):find("one group fight", 1, true) ~= nil).toBeTrue()
  end)

  it("refuses alias on another class and stores nothing", function()
    fresh("unset")
    gmcp.Char.Status.class = "Serpent"
    press("alias")
    expect(ataxia.settings.roundDelivery).toBeNil()
    expect(saves).toBe(0)
    expect(table.concat(echoed):find("Monk, Bard, Magi, Apostate, Shaman, Runewarden, Blademaster, Alchemist, Infernal, Paladin, Unnamable and Dragon only", 1, true) ~= nil).toBeTrue()
  end)

  it("raw clears what the alias path queued", function()
    fresh("alias")
    send("queue addclear free a;b")
    mock.reset()
    press("raw")
    same(sent(), { "clearqueue free" })
  end)

  -- The run line's wording on this path is not yet seen. If an earlier raw round set runLine, 007 and
  -- 011 would no longer count at the press, and a wording we cannot read would stop the MIND cap.
  it("alias starts the press-time count again, until a run line matches on this path", function()
    fresh(nil)
    shikudoLock.state.runLine = true
    ataxiaTemp.shikTele = { burst = 0, runLine = true }
    press("alias")
    expect(shikudoLock.state.runLine).toBeNil()
    expect(ataxiaTemp.shikTele.runLine).toBeNil()
    shikudoLock.state.pending = nil
    shikudoLock.dispatch()
    expect(shikudoLock.state.pending.committed).toBeTrue()
    shikudoLock.state.pending = nil
  end)

  it("raw leaves those flags alone: the raw path's run line is known", function()
    fresh("alias")
    shikudoLock.state.runLine = true
    press("raw")
    expect(shikudoLock.state.runLine).toBeTrue()
    shikudoLock.state.runLine = nil
  end)

  it("tells the user when the basher holds it raw", function()
    fresh("alias")
    ataxiaBasher.enabled = true
    press(nil)
    expect(table.concat(echoed):find("raw while the basher is on", 1, true) ~= nil).toBeTrue()
  end)

  it("the regex takes alias, raw and nothing else", function()
    local src = read(ALIAS)
    expect(src:find("regex: ^aconfig rounds(?: (alias|raw))?$", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("alias names", function()
  it("every name is letters only and at most 12 characters", function()
    local n = 0
    for qtype in pairs(ataxia_ROUND_TYPES) do
      local name = "lv" .. qtype
      expect(name:match("^%a+$")).toBe(name)
      expect(#name <= 12).toBeTrue()
      n = n + 1
    end
    expect(n).toBe(7)
  end)

  it("the longest name fits", function()
    fresh("alias")
    send("queue addclear freestand a;b")
    same(sent(), { "setalias lvfreestand a/b", "queue addclear freestand lvfreestand" })
    expect(#"lvfreestand").toBe(11)
  end)
end)

describe("round order: stand first, and a chain that stands leaves freestand", function()
  it("a freestand chain that stands us up goes to free", function()
    fresh("alias")
    send("queue addclear freestand stand;x;y")
    same(sent(), { "setalias lvfree stand/x/y", "queue addclear free lvfree" })
  end)

  it("ADDCLEARFULL too", function()
    fresh("alias")
    send("queue addclearfull freestand stand;x")
    same(sent(), { "setalias lvfree stand/x", "queue addclearfull free lvfree" })
  end)

  it("a freestand chain with no stand stays in freestand", function()
    fresh("alias")
    send("queue addclear freestand x;y")
    same(sent(), { "setalias lvfreestand x/y", "queue addclear freestand lvfreestand" })
  end)

  it("moving to free clears an alias waiting in freestand", function()
    fresh("alias")
    send("queue addclear freestand x;y")
    mock.reset()
    send("queue addclear freestand stand;z")
    same(sent(), { "clearqueue freestand", "setalias lvfree stand/z", "queue addclear free lvfree" })
  end)

  it("full needs class balance, so its chain with no stand stays in full", function()
    fresh("alias")
    send("queue addclear full x;y")
    same(sent(), { "setalias lvfull x/y", "queue addclear full lvfull" })
  end)

  it("stand moves to the front, once, and the rest keep their order", function()
    fresh("alias")
    send("queue addclear free g body;g gold;stand;wield x;combo Sadey a")
    same(sent(), { "setalias lvfree stand/g body/g gold/wield x/combo Sadey a", "queue addclear free lvfree" })
    fresh("alias")
    send("queue addclear free stand;stand;wield x;combo Sadey a")
    same(sent(), { "setalias lvfree stand/wield x/combo Sadey a", "queue addclear free lvfree" })
  end)

  it("no stand is added to a chain that has none", function()
    fresh("alias")
    send("queue addclear free wield x;combo Sadey a")
    same(sent(), { "setalias lvfree wield x/combo Sadey a", "queue addclear free lvfree" })
  end)

  it("a spender is never moved: the offence owns that order", function()
    fresh("alias")
    send("queue addclear free combo Sadey a;kai choke Sadey;wield x")
    same(sent(), { "setalias lvfree combo Sadey a/kai choke Sadey/wield x", "queue addclear free lvfree" })
  end)
end)

describe("reload", function()
  it("an empty ataxiaTemp sets the alias again, with the same text", function()
    fresh("alias")
    send("queue addclear free a;b")
    ataxiaTemp = {}
    mock.reset()
    send("queue addclear free a;b")
    same(sent(), { "setalias lvfree a/b", "queue addclear free lvfree" })
  end)

  -- The real reset lines of levilogin(). The whole function needs the full client.
  local function loginResets()
    local block = assert(read(LOGIN):match('\n(ataxia_resetTargetBals%(%).-)\nataxia_loginTarget%(%)'))
    local saved = ataxia_resetTargetBals
    ataxia_resetTargetBals = function() end
    local ok, err = pcall(assert((loadstring or load)(block)))
    ataxia_resetTargetBals = saved
    if not ok then error(err, 0) end
  end

  it("a login sets the alias again: a press during a dropped link recorded text the server never got", function()
    fresh("alias")
    send("queue addclear free a;b")
    rawCalls(function() send("queue addclear free c;f") end)  -- the link is down: the setalias goes nowhere
    loginResets()
    mock.reset()
    send("queue addclear free c;f")
    same(sent(), { "setalias lvfree c/f", "queue addclear free lvfree" })
  end)

  it("re-running 031 keeps Mudlet's send and wraps it once, with the shim", function()
    local rawBefore = ataxia_rawSend
    dofile(TRAITS)
    dofile(TRAITS)
    expect(ataxia_rawSend).toBe(rawBefore)
    fresh("alias")
    send("queue addclear free a;b")
    same(sent(), { "setalias lvfree a/b", "queue addclear free lvfree" })
  end)

  it("a wrapper left by an older version is replaced, so the shim reaches the game without a restart", function()
    local rawBefore = ataxia_rawSend
    send = function(cmd, ...) return ataxia_rawSend(ataxia_traitFilter(cmd), ...) end -- the old wrapper
    dofile(TRAITS)
    expect(ataxia_rawSend).toBe(rawBefore)
    fresh("alias")
    send("queue addclear free a;b")
    same(sent(), { "setalias lvfree a/b", "queue addclear free lvfree" })
  end)

  it("re-running the shim's file keeps the text, so a reload sends no needless rewrite", function()
    fresh("alias")
    send("queue addclear free a;b")
    dofile(QUEUEING)
    mock.reset()
    send("queue addclear free a;b")
    same(sent(), { "queue addclear free lvfree" })
  end)
end)

describe("the readers", function()
  it("a run line naming the alias reads as the chain the offence built", function()
    fresh("alias")
    send("queue addclear free g body;g gold;stand;combo Sadey a")
    expect(ataxia_roundRan("LVFREE")).toBe("g body;g gold;stand;combo Sadey a")
    expect(ataxia_roundRan("lvfree")).toBe("g body;g gold;stand;combo Sadey a")
    expect(ataxia_roundRan("G BODY")).toBe("G BODY")
    expect(ataxia_roundRan("LVPROBE")).toBe("LVPROBE")
  end)

  it("with nothing sent, a run line stays as it is", function()
    fresh(nil)
    expect(ataxia_roundRan("LVFREE")).toBe("LVFREE")
    expect(ataxia_roundRan("G BODY")).toBe("G BODY")
  end)

  it("a sent queue line reads as the alias text, and any other line as itself", function()
    fresh("alias")
    send("queue addclear free a;combo Sadey b")
    expect(ataxia_roundSentText("queue addclear free lvfree")).toBe("a/combo Sadey b")
    expect(ataxia_roundSentText("queue addclear free combo Sadey b")).toBe("queue addclear free combo Sadey b")
    expect(ataxia_roundSentText("touch tree")).toBe("touch tree")
  end)

  it("queue_Scan reads the chain", function()
    fresh("alias")
    local ran = 0
    ataxia_extispicyRan = function() ran = ran + 1 end
    ataxiaTemp.dissectHold = true
    send("queue addclear free dissect rat;combo Sadey a")
    queue_Scan("lvfree")
    expect(ran).toBe(1)
    ataxia_extispicyRan = nil
  end)

  it("the fight log starts on a queue line that names the alias, as it does on the old line", function()
    fresh("alias")
    send("queue addclear free wield x;combo Sadey a")
    expect(ataxiaFight.isAttack("queue addclear free lvfree")).toBeTrue()
    target = "Akri"
    expect(ataxiaFight.isAttack("queue addclear free lvfree")).toBeFalse()
    target = "Sadey"
  end)

  it("the fight log's header says alias, and its first rows give the text", function()
    fresh("alias")
    send("queue addclear free wield x;combo Sadey a")
    local saved = ataxiaFight.dir
    ataxiaFight.dir = function() return "." end
    local started = ataxiaFight.start("Sadey", "test", false)
    local rows = table.concat(ataxiaTemp.fightlog.buf, "\n")
    ataxiaTemp.fightlog = nil
    ataxiaFight.dir = saved
    expect(started ~= nil).toBeTrue()
    expect(rows:find("| test | rounds alias\n", 1, true) ~= nil).toBeTrue()
    expect(rows:find("# alias lvfree holds: wield x/combo Sadey a", 1, true) ~= nil).toBeTrue()
  end)

  it("the fight log's idle clock sees the target through the alias", function()
    fresh("alias")
    send("queue addclear free wield x;combo Sadey a")
    local saved = ataxiaFight.write
    ataxiaFight.write = function() end
    ataxiaTemp.fightlog = { opp = "Sadey", lastAt = 1, buf = {}, rows = 0, path = "x" }
    ataxiaFight.onSent(nil, "queue addclear free lvfree")
    expect(ataxiaTemp.fightlog.lastAt).toBe(now)
    ataxiaFight.write = saved
    ataxiaTemp.fightlog = nil
  end)

  it("the form stamp sees a CRESCENT through the alias, on a press with unchanged text", function()
    fresh("alias")
    ataxia.settings.fightlog = { auto = false } -- this event also reaches the fight log
    send("queue addclear free wield x;combo Sadey crescent")
    expect(ataxiaTemp.shikFormSendAt).toBeNil()
    for _, fn in ipairs(handlers["sysDataSendRequest"]) do fn(nil, "queue addclear free lvfree") end
    expect(ataxiaTemp.shikFormSendAt).toBe(now)
  end)
end)

describe("the gag", function()
  local pats = TL.patterns(TRIG)

  it("gags the echo of every alias name the shim can write", function()
    for qtype in pairs(ataxia_ROUND_TYPES) do
      local echo = 'Alias "lv' .. qtype .. '" will now execute: "stand/wield staff/combo Sadey a"'
      expect(TL.anyMatches(pats, echo)).toBeTrue()
    end
  end)

  it("leaves other aliases alone: a test alias still shows", function()
    expect(TL.anyMatches(pats, 'Alias "lvprobe" will now execute: "say one"')).toBeFalse()
    expect(TL.anyMatches(pats, 'Alias "pk" will now execute: "stand"')).toBeFalse()
    expect(TL.anyMatches(pats, 'You have cleared alias "lvfree".')).toBeFalse()
  end)

  it("deletes the line and never the prompt after it", function()
    local deleted, full = 0, 0
    local savedFull = deleteFull
    deleteLine = function() deleted = deleted + 1 end
    deleteFull = function() full = full + 1 end
    body(TRIG)()
    deleteFull = savedFull
    expect(deleted).toBe(1)
    expect(full).toBe(0)
  end)
end)

-- Real rounds, built by the real offences and the real combatQueue, through the real wrapper.
describe("a real Shikudo round goes through it", function()
  local function chainOf(line)
    local text = line:match("^setalias lvfree (.+)$")
    local pieces = {}
    for piece in (text or ""):gmatch("[^/]+") do pieces[#pieces + 1] = piece end
    return pieces
  end

  local function lockState()
    local st = shikudoLock.state
    st.pending, st.runLine, st.lastRound, st.lastSay = nil, nil, nil, nil
    st.mindRun, st.prelude, st.choking = 0, 0, false
  end

  -- Reads the lines BEFORE the mock's split, which would hide a `;`.
  local function noSemicolon(fn)
    local calls = rawCalls(fn)
    expect(#calls > 0).toBeTrue()
    for _, c in ipairs(calls) do
      if c.cmd:find(";", 1, true) then error("left a ; on its way to the game: " .. c.cmd, 2) end
    end
  end

  it("flag off, the real round splits as it did: the setup goes out first and raw", function()
    fresh(nil)
    ataxia.afflictions.prone = true
    shikudo.dispatch()
    expect(sent()[1]).toBe("queue addclear free g body")
    expect(sent()[2]).toBe("g gold")
    expect(sent()[3]).toBe("stand")
  end)

  it("006 (zz): stand, the setup, wield, and the combo last", function()
    fresh("alias")
    ataxia.afflictions.prone = true
    shikudo.dispatch()
    expect(#sent()).toBe(2)
    expect(sent()[2]).toBe("queue addclear free lvfree")
    local c = chainOf(sent()[1])
    expect(c[1]).toBe("stand")
    expect(c[2]).toBe("g body")
    expect(c[3]).toBe("g gold")
    expect(c[4]).toBe("wield staff489282")
    expect(c[#c]:find("^combo Sadey ") ~= nil).toBeTrue()
    expect(#sent()[1] - #"setalias lvfree " <= 138).toBeTrue()
    fresh("alias")
    noSemicolon(shikudo.dispatch)
  end)

  it("006: standing, in a room with nothing to pick up, the round starts at the wield", function()
    fresh("alias")
    ataxiaTemp.roomLoot = {}
    shikudo.dispatch()
    expect(chainOf(sent()[1])[1]).toBe("wield staff489282")
  end)

  it("006: a second press with nothing changed sends only the queue line", function()
    fresh("alias")
    shikudo.dispatch()
    mock.reset()
    shikudo.dispatch()
    same(sent(), { "queue addclear free lvfree" })
  end)

  it("007 (sr): the round goes through, and the run line commits it", function()
    fresh("alias")
    lockState()
    ataxia.afflictions.prone = true
    shikudoLock.dispatch()
    expect(sent()[2]).toBe("queue addclear free lvfree")
    local c = chainOf(sent()[1])
    expect(c[1]).toBe("stand")
    expect(c[#c]:find("^combo Sadey ") ~= nil or c[#c]:find("^mind ") ~= nil).toBeTrue()
    expect(shikudoLock.state.pending ~= nil).toBeTrue()
    -- We expect the run line to name LVFREE, until the first alias fight confirms it. Without the
    -- translation, that key would never match, and the round would stay pending.
    expect(shikudoLock.onQueueRan("LVFREE")).toBeTrue()
    expect(shikudoLock.state.pending).toBeNil()
    expect(shikudoLock.state.runLine).toBeTrue()
  end)

  it("007: a run line that is not ours does not commit the pending round", function()
    fresh("alias")
    lockState()
    shikudoLock.dispatch()
    expect(shikudoLock.onQueueRan("LVEQBAL")).toBeFalse()
    expect(shikudoLock.state.pending ~= nil).toBeTrue()
  end)

  it("013 (srd) in Rain: MIND CRUSH is the spender and it comes last, with no combo", function()
    fresh("alias")
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    shikudoDmg.state = { breathHeld = {} }
    shikudoDmg.dispatch()
    expect(sent()[2]).toBe("queue addclear free lvfree")
    local c = chainOf(sent()[1])
    expect(c[#c]:find("^mind crush Sadey") ~= nil).toBeTrue()
    for _, piece in ipairs(c) do expect(piece:find("^combo ")).toBeNil() end
  end)

  it("011 (vv): a MIND round goes through, and the run line commits it", function()
    fresh("alias")
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    tAffs = { asthma = true, slickness = true, anorexia = true }
    ataxia.afflictions.prone = true
    local tele = ataxiaTemp.shikTele
    expect(tele).toBeNil()
    shikudo.dispatchMind()
    expect(sent()[2]).toBe("queue addclear free lvfree")
    local c = chainOf(sent()[1])
    expect(c[1]).toBe("stand")
    expect(c[#c]:find("^mind ") ~= nil).toBeTrue()
    expect(shikudo.onTeleQueueRan("LVFREE")).toBeTrue()
    expect(ataxiaTemp.shikTele.pending).toBeNil()
  end)

  it("011: a combo round that ran by alias ends the burst", function()
    fresh("alias")
    shikudo.dispatch()
    ataxiaTemp.shikTele = { burst = 2 }
    expect(shikudo.onTeleQueueRan("LVFREE")).toBeFalse()
    expect(ataxiaTemp.shikTele.burst).toBe(0)
  end)

  it("no round of 006, 007, 011 or 013 leaves a ; on its way to the game", function()
    fresh("alias")
    noSemicolon(shikudo.dispatch)
    fresh("alias")
    lockState()
    noSemicolon(shikudoLock.dispatch)
    fresh("alias")
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    tAffs = { asthma = true, slickness = true, anorexia = true }
    noSemicolon(shikudo.dispatchMind)
    fresh("alias")
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    shikudoDmg.state = { breathHeld = {} }
    noSemicolon(shikudoDmg.dispatch)
  end)

  it("with the flag off, the same read sees the `;`, so that check can fail", function()
    fresh(nil)
    local calls = rawCalls(shikudo.dispatch)
    expect(calls[1].cmd:find(";", 1, true) ~= nil).toBeTrue()
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- The 2026-11-03 group fight (fightlogs 081009_Froedine), the first alias fight with people attacking.
-- ---------------------------------------------------------------------------------------------

describe("group fight: TOUCH TENTACLE ends the round", function()
  local CHAIN = "queue addclear free g body;g gold;stand;touch tentacle Sadey;wield staff489282;combo Sadey a b c"

  it("nothing follows it in the alias, so nothing goes to the equilibrium queue", function()
    fresh("alias")
    send(CHAIN)
    same(sent(), { "setalias lvfree stand/g body/g gold/touch tentacle Sadey", "queue addclear free lvfree" })
  end)

  it("the real combatQueue and the real lock send that round while the target flies", function()
    fresh("alias")
    tChaseTimer, targetIshere, dir_left = 1, false, "fly"
    shikudoLock.state.pending, shikudoLock.state.runLine, shikudoLock.state.lastRound = nil, nil, nil
    shikudoLock.state.lastSay, shikudoLock.state.mindRun, shikudoLock.state.prelude = nil, 0, 0
    ataxia.afflictions.prone = true
    shikudoLock.dispatch()
    same(sent(), { "setalias lvfree stand/g body/g gold/touch tentacle Sadey", "queue addclear free lvfree" })
  end)

  it("the press after the chase sends the attack", function()
    fresh("alias")
    send(CHAIN)
    mock.reset()
    send("queue addclear free g body;g gold;stand;wield staff489282;combo Sadey a b c")
    same(sent(), { "setalias lvfree stand/g body/g gold/wield staff489282/combo Sadey a b c", "queue addclear free lvfree" })
  end)

  it("its run line does not count the attack the alias no longer holds", function()
    fresh("alias")
    send(CHAIN)
    expect(ataxia_roundRan("LVFREE")).toBe("LVFREE")
    send("queue addclear free g body;combo Sadey a")
    expect(ataxia_roundRan("LVFREE")).toBe("g body;combo Sadey a")
  end)

  it("a shield key in the chain still keeps the whole chain raw", function()
    fresh("alias")
    send("queue addclear free stand;touch tentacle Sadey;touch shield")
    same(sent(), { "queue addclear free stand", "touch tentacle Sadey", "touch shield" })
  end)

  it("the flag off leaves the chain as it was", function()
    fresh(nil)
    send(CHAIN)
    same(sent(), { "queue addclear free g body", "g gold", "stand", "touch tentacle Sadey",
      "wield staff489282", "combo Sadey a b c" })
  end)
end)

describe("group fight: a target switch clears what still names the old target", function()
  -- The real trigger bodies, as the game's line reaches them.
  local function heldLine(path, command, kind)
    local line = command .. " was added to your " .. kind .. " queue."
    assert(TL.anyMatches(TL.patterns(path), line), "the trigger no longer takes its line")
    matches = { line, command }
    body(path)()
  end

  it("clears our alias, once", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), { "clearqueue free" })
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), {})
  end)

  it("a held attack on the target clears everything: 'queue addclear' cannot reach it", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "combo Sadey risingkick torso livestrike ruku torso", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), { "clearqueue all" })
  end)

  it("the balance trigger notes a held attack too", function()
    fresh("alias")
    heldLine(HELD_BAL, "combo Sadey risingkick torso", "balance")
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), { "clearqueue all" })
  end)

  it("a held defence survives: `touch shield` names no target", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    heldLine(HELD_EQ, "wield staff489282", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), { "clearqueue free" })
  end)

  -- switchTarget passes both names since v4.7.648 (016). With a held defence the queue is mixed: the
  -- held shield stays, but our alias round still names the old target and must go, as before.
  it("the real switch path: a held defence survives and our alias round is still cleared", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
  end)

  it("the real switch path: a held attack on the old target clears everything", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "combo Sadey risingkick torso livestrike ruku torso", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue all" })
  end)

  -- Gemini review of v4.7.648. Trigger 114 records the game's answer to our own alias, "[System]: Added
  -- LVFREE to your free queue.", as a queue entry; it counts by the alias text (finding 1).
  local ADDED = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/mnemosyne/114_Escape_Move_Answer.lua"
  local function addedLine(text)
    assert(TL.anyMatches(TL.patterns(ADDED), text), "trigger 114 no longer takes its line")
    matches = { text, text:match("^%[System%]: %a+ (.+) to your "), text:match(" to your ([%w! ]+) queue%.$") }
    line = text
    body(ADDED)()
  end

  it("finding 1: our own LVFREE entry with a held defence: our round is cleared, the shield stays", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    addedLine("[System]: Added LVFREE to your free queue.")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
  end)

  it("finding 2: an escape in the balance queue keeps a round queued as bal", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    ataxiaTemp.roundSend.queued.bal = true
    ataxiaTemp.roundSend.aliases.lvbal = { text = "combo Sadey a" }
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    addedLine("[System]: Prepended TUMBLE SW to your balance queue.")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
  end)

  it("finding 3: an old shield stamp (past the hold, or the shield is up) no longer blocks the clear", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    ataxiaTemp.shieldQueuedAt = now - 60
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    ataxiaTemp.shieldQueuedAt = now
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    expect(#sent()).toBe(0)
  end)

  it("finding 4: with nothing cleared, the round's hold times stay", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    addedLine("[System]: Added TUMBLE SW to your free queue.")
    heldLine(HELD_EQ, "touch shield", "equilibrium")
    ataxiaTemp.roundSend.slowAt = now
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    expect(#sent()).toBe(0)
    expect(ataxiaTemp.roundSend.slowAt).toBe(now)
  end)

  it("a held attack that has had its recovery no longer costs a full clear", function()
    fresh("alias")
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "combo Sadey a", "equilibrium")
    now = now + 7
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), { "clearqueue free" })
  end)

  it("the flag off sends nothing and notes nothing", function()
    fresh(nil)
    send("queue addclear free g body;combo Sadey a")
    heldLine(HELD_EQ, "combo Sadey a", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged()
    same(sent(), {})
    expect(ataxiaTemp.roundSend).toBeNil()
  end)

  describe("through the real switchTarget", function()
    local loadErr
    local ok, err = pcall(dofile, TARGETING)
    if not ok then loadErr = tostring(err) end

    local STUBBED = { "matches", "pariah", "raiseEvent", "resetStatesV3", "setafflictionstackslevi",
      "twohanded_resetFractures", "disableTimer", "targetresetafflictionslevi" }
    local function retarget(who)
      if loadErr then error(loadErr, 0) end
      local saved = {}
      for i, k in ipairs(STUBBED) do saved[i] = _G[k] end
      matches = { "t " .. who:lower(), who:lower() }
      pariah = nil
      raiseEvent, resetStatesV3, setafflictionstackslevi = function() end, function() end, function() end
      twohanded_resetFractures, disableTimer, targetresetafflictionslevi = function() end, function() end, function() end
      tBals = {}
      ataxiaTemp.class = "Monk"
      local fine, e = pcall(switchTarget, who)
      for i, k in ipairs(STUBBED) do _G[k] = saved[i] end
      if not fine then error(e, 0) end
    end

    it("a new name clears before it says anything to the game", function()
      fresh("alias")
      send("queue addclear free g body;combo Sadey a")
      mock.reset()
      retarget("Akri")
      expect(sent()[1]).toBe("clearqueue free")
      expect(target).toBe("Akri")
    end)

    it("the same name, typed, clears nothing", function()
      fresh("alias")
      send("queue addclear free g body;combo Sadey a")
      mock.reset()
      retarget("Sadey")
      for _, c in ipairs(sent()) do
        if c:find("clearqueue", 1, true) then error("cleared on the same name: " .. c, 0) end
      end
    end)
  end)
end)

-- v4.7.800, the review of the merged release: with an empty prefix the round's own first command takes the queue's place.
describe("a raw round built on combatQueue gets one filler, and only then", function()
  -- What the game does off balance: it holds a raw command, and it runs what it holds and what is queued as ONE list, in the order in which
  -- they came. An addclear takes its queue's entry out and adds it again at the end (OURS, 3,128 pairs with the entry first, 618 with the held
  -- one first; kb/mechanics/balance-and-queueing.md, "One list, in the order of addition"). `presses`: the same round sent again (a held key).
  local function runOrder(presses)
    local list = {}
    for _ = 1, presses or 1 do
      for _, line in ipairs(sent()) do
        local verb, q, text = line:match("^queue (%a+) (%S+) (.+)$")
        if verb and verb ~= "add" then
          for i = #list, 1, -1 do if list[i].q == q then table.remove(list, i) end end
        end
        if verb or not line:find("^clearqueue") then list[#list + 1] = { text = text or line, q = q } end
      end
    end
    local out = {}
    for i, x in ipairs(list) do out[i] = x.text end
    return out
  end
  local function at(list, start)
    for i, x in ipairs(list) do if x:find(start, 1, true) == 1 then return i end end
    error("not sent: " .. start .. " in " .. table.concat(list, " | "))
  end
  -- Standing in a room with nothing to pick up. `raw`: the class's rounds are raw (`aconfig rounds raw`).
  local function bare(class, raw)
    fresh("unset")
    gmcp.Char.Status.class = class
    ataxiaTemp.roomLoot = {}
    if raw then ataxia.settings.roundDelivery = { [class:lower()] = "raw" } end
  end

  it("raw delivery: the setup runs before the attack; also with the basher on, and with another separator", function()
    bare("Blademaster", true)
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey left hamstring")
    same(sent(), { "queue addclear freestand stand", "infuse lightning", "legslash Sadey left hamstring" })
    same(runOrder(), { "stand", "infuse lightning", "legslash Sadey left hamstring" })
    same(runOrder(2), { "infuse lightning", "legslash Sadey left hamstring", "stand", "infuse lightning", "legslash Sadey left hamstring" })
    bare("Blademaster")
    ataxiaBasher.enabled = true
    ataxia.settings.separator = "::"
    local calls = rawCalls(function() send("queue addclear freestand " .. combatQueue() .. "infuse lightning::legslash Sadey") end)
    expect(calls[1].cmd).toBe("queue addclear freestand stand::infuse lightning::legslash Sadey")
  end)

  it("the default alias delivery sends no filler: the refused commands stay gone", function()
    bare("Blademaster")
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey left hamstring")
    same(sent(), { "setalias lvfreestand infuse lightning/legslash Sadey left hamstring", "queue addclear freestand lvfreestand" })
  end)

  it("one command needs none, and neither does a chain that a pickup leads", function()
    bare("Blademaster", true)
    send("queue addclear freestand " .. combatQueue() .. "pommelstrike Sadey neck")
    same(sent(), { "queue addclear freestand pommelstrike Sadey neck" })
    bare("Blademaster", true)
    ataxiaTemp.roomLoot = { ["1"] = "gold" }
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")
    same(sent(), { "queue addclear freestand g gold", "infuse lightning", "legslash Sadey" })
  end)

  -- A freestand entry cannot run while we are prone, so a `stand` alone in it would wait for ever.
  it("prone: the stand that we need goes raw behind the filler, for a raw round and for ts", function()
    bare("Blademaster", true)
    ataxia.afflictions.prone = true
    send("queue addclear freestand " .. combatQueue() .. "legslash Sadey")
    same(sent(), { "queue addclear freestand stand", "stand", "legslash Sadey" })
    bare("Blademaster")
    ataxia.afflictions.prone = true
    matches = { "ts", "ts" }
    body(SHIELD_KEY)()
    same(sent(), { "queue addclear freestand stand", "stand", "touch shield" })
  end)

  it("a Priest's ts (angel aura) stays out of the queue too", function()
    bare("Priest")
    local isClass = ataxia_isClass
    ataxia_isClass = function(c) return c:lower() == "priest" end
    matches = { "ts", "ts" }
    local ok, err = pcall(body(SHIELD_KEY))
    ataxia_isClass = isClass
    if not ok then error(err, 0) end
    same(sent(), { "queue addclear freestand stand", "angel aura" })
  end)

  it("MIND BLACKOUT runs before the combo it hides, in both deliveries", function()
    for _, raw in ipairs({ false, true }) do
      bare("Monk", raw)
      ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
      tAffs = { paralysis = true }
      shikudo.tele.blackout = true
      local ok, err = pcall(shikudo.dispatchMind)
      shikudo.tele.blackout = false
      if not ok then error(err, 0) end
      for presses = 1, 2 do
        local run = runOrder(presses)
        expect(at(run, "mind blackout") < at(run, "combo ")).toBeTrue()
      end
    end
  end)

  it("vv's chase walks before its MIND command, in the default delivery", function()
    bare("Monk")
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    tAffs = { asthma = true, slickness = true, anorexia = true }
    tChaseTimer, targetIshere, dir_left = true, false, "n"
    shikudo.dispatchMind()
    for presses = 1, 2 do
      local run = runOrder(presses)
      expect(at(run, "n") < at(run, "mind ")).toBeTrue()
    end
  end)

  it("007 and 011: the filler's run line commits their raw round; a stand of somebody else commits nothing", function()
    bare("Monk", true)
    ataxia.vitals = { form = "Rain", kata = 0, eq = true, mpp = 90 }
    tAffs = { asthma = true, slickness = true, anorexia = true }
    local shield = shikudo.tele.shield
    shikudo.tele.shield = "aegis"      -- `wield aegis;mind ...`: two commands
    local ok, err = pcall(shikudo.dispatchMind)
    shikudo.tele.shield = shield
    if not ok then error(err, 0) end
    expect(sent()[1]).toBe("queue addclear free stand")
    expect(shikudo.onTeleQueueRan("STAND")).toBeTrue()
    bare("Monk", true)
    local st = shikudoLock.state
    st.pending, st.runLine = nil, true
    shikudoLock.dispatch()
    expect(sent()[1]).toBe("queue addclear free stand")
    expect(shikudoLock.onQueueRan("STAND")).toBeTrue()
    bare("Monk", true)
    shikudoLock.dispatch()
    send("queue addclear free a;b")   -- another round took the queue
    expect(shikudoLock.onQueueRan("STAND")).toBeFalse()
    expect(ataxia_roundRan("STAND")).toBe("STAND")
    st.pending = nil
  end)

  it("a chain that is not built on combatQueue, the Serpent's own order, and an old press get no filler", function()
    bare("Blademaster", true)
    send("queue addclear freestand infuse lightning;legslash Sadey")
    same(sent(), { "queue addclear freestand infuse lightning", "legslash Sadey" })
    bare("Serpent", true)
    send("queue addclear freestand " .. combatQueue(true) .. "purge;dstab Sadey curare kalmia")
    same(sent(), { "queue addclear freestand purge", "dstab Sadey curare kalmia" })
    bare("Blademaster", true)
    combatQueue()                      -- its round was held
    now = now + 1
    send("queue addclear free swing x;swing y")
    same(sent(), { "queue addclear free swing x", "swing y" })
    bare("Blademaster", true)
    combatQueue()
    send("queue addclear free leap n")  -- the first queue line uses the mark up
    mock.reset()
    send("queue addclear free swing x;swing y")
    same(sent(), { "queue addclear free swing x", "swing y" })
  end)

  -- The Shaman's sr and the Blademaster's sr come down to one command, so they go raw in the default delivery.
  local ROUNDS = { { "Blademaster", "freestand", "pommelstrike Sadey neck" }, { "Shaman", "free", "swiftcurse Sadey impatience" },
    { "Shaman", "free", "swiftcurse" } }   -- the weave names nobody
  it("a target switch clears a round of ONE command: with another entry held, and before its Added line", function()
    for _, r in ipairs(ROUNDS) do
      for _, tree in ipairs({ true, false }) do
        bare(r[1])
        send("queue addclear " .. r[2] .. " " .. combatQueue() .. r[3])
        same(sent(), { "queue addclear " .. r[2] .. " " .. r[3] })
        if tree then ataxia_roundHeld("TOUCH TREE", "balance") end
        mock.reset()
        expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
        same(sent(), { "clearqueue " .. r[2] })
        mock.reset()
        local did, why = ataxia_roundTargetChanged("Dunn", "Akri")
        same(sent(), {})
        expect(did).toBeFalse()
        expect(type(why)).toBe("string")
      end
    end
  end)

  it("an attack typed for the target is cleared too; a command that names nobody, and a shield key, are not", function()
    bare("Monk")
    send("queue addclear free kai choke Sadey")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
    for _, line in ipairs({ "queue addclear freestand point wand at me", "queue addclear free touch crystal" }) do
      bare("Monk")
      send(line)
      mock.reset()
      local did = ataxia_roundTargetChanged("Sadey", "Dunn")
      expect(did).toBeFalse()
      same(sent(), {})
    end
    bare("Monk")
    matches = { "ts", "ts" }
    body(SHIELD_KEY)()
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), {})
  end)

  it("a round in another queue clears the one-command round, and leaves an attack that was typed", function()
    bare("Blademaster")
    send("queue addclear freestand " .. combatQueue() .. "pommelstrike Sadey neck")
    mock.reset()
    ataxia.afflictions.prone = true
    send("queue addclear freestand " .. combatQueue() .. "legslash Sadey")
    same(sent(), { "clearqueue freestand", "setalias lvfree stand/legslash Sadey", "queue addclear free lvfree" })
    bare("Blademaster")
    send("queue addclear free airfist Sadey")
    mock.reset()
    send("queue addclear freestand " .. combatQueue() .. "infuse ice;legslash Sadey")
    same(sent(), { "setalias lvfreestand infuse ice/legslash Sadey", "queue addclear freestand lvfreestand" })
  end)

  -- Review of 2026-12-21, finding 1. A one-command round is ours, so a target switch may empty the queue with it, seen or not.
  it("a weave that names nobody does not keep a held attack on the old target", function()
    bare("Shaman")
    send("queue addclear free " .. combatQueue() .. "swiftcurse")
    ataxia_roundHeld("engage Sadey", "equilibrium")
    mock.reset()
    expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
    same(sent(), { "clearqueue all" })
    -- The same after the game's Added line has recorded the weave; beside a cure only our own queue is cleared.
    for _, cure in ipairs({ false, true }) do
      bare("Shaman")
      send("queue addclear free " .. combatQueue() .. "swiftcurse")
      ataxia_roundHeld("SWIFTCURSE", "free")
      ataxia_roundHeld(cure and "touch tree" or "engage Sadey", "equilibrium")
      mock.reset()
      expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
      same(sent(), { cure and "clearqueue free" or "clearqueue all" })
    end
  end)

  it("attacks in free and in freestand are both cleared beside a held cure; a lust REJECT stays", function()
    bare("Runewarden")
    ataxia_roundHeld("slice Sadey", "free")
    ataxia_roundHeld("bisect Sadey", "freestand")
    ataxia_roundHeld("touch tree", "equilibrium")
    send("queue addclear free kai choke Sadey")
    mock.reset()
    expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
    local s = sent(); table.sort(s)
    same(s, { "clearqueue free", "clearqueue freestand" })
    expect(#ataxiaTemp.attackQueue.entries).toBe(1)
    for _, held in ipairs({ false, true }) do
      bare("Runewarden")
      send("queue addclear free reject Sadey;enemy Sadey")
      if held then ataxia_roundHeld("reject Sadey", "free") end
      ataxia_roundHeld("touch tree", "equilibrium")
      mock.reset()
      expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeFalse()
      same(sent(), {})
    end
  end)

  it("what a round with `queue addclearfull` would wipe: a cure, a TUMBLE, a parry; not our attack and its parts", function()
    bare("Runewarden")
    target = "Sadey"
    expect(ataxia_queueHoldsOther()).toBeNil()
    for _, c in ipairs({ "combination Sadey slice curare smash mid", "wield left longsword", "wipe longsword", "target nothing", "order falcon passive", "falcon slay Sadey" }) do
      ataxia_roundHeld(c, "balance")
    end
    expect(ataxia_queueHoldsOther()).toBeNil()
    ataxia_roundHeld("tumble north", "balance")
    expect(ataxia_queueHoldsOther()).toBe("tumble north")
    ataxia_attackQueueCleared("all")
    expect(ataxia_queueHoldsOther()).toBeNil()
    ataxiaTemp.shieldQueuedAt = getEpoch()
    expect(ataxia_queueHoldsOther()).toBe("a shield")
    ataxiaTemp.shieldQueuedAt = nil
  end)

  it("an ALIAS round that does not name the old target still keeps the other queues", function()
    bare("Monk")
    send("queue addclear free wield staff489282;touch tree")
    ataxia_roundHeld("engage Sadey", "equilibrium")
    mock.reset()
    ataxia_roundTargetChanged("Sadey", "Dunn")
    same(sent(), { "clearqueue free" })
  end)

  it("`aconfig rounds raw` clears a typed attack that waits, not only forgets it", function()
    bare("Monk")
    send("queue addclear free kai choke Sadey")
    mock.reset()
    ataxia_roundCommand("raw")
    local cleared = 0
    for _, c in ipairs(sent()) do if c == "clearqueue free" then cleared = cleared + 1 end end
    ataxia_roundCommand("alias")
    expect(cleared).toBe(1)
  end)

  it("a typed attack is forgotten when a chain, an ADDCLEARFULL or `aconfig rounds raw` takes its place", function()
    for _, after in ipairs({
      function() send("queue addclear free stand;n") end,
      function() send("queue addclearfull freestand stand;n") end,
      function() ataxia_roundCommand("raw"); ataxia_roundCommand("alias") end,
    }) do
      bare("Monk")
      send("queue addclear free kai choke Sadey")
      after()
      mock.reset()
      expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeFalse()
      same(sent(), {})
    end
  end)

  it("a round that went by alias leaves no filler and no chain behind it", function()
    bare("Blademaster")
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")
    mock.reset()
    now = now + 0.1
    send("queue addclear freestand swing x;n")
    same(sent(), { "queue addclear freestand swing x", "n" })
    bare("Blademaster", true)
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")
    expect(ataxia_roundRan("STAND", true)).toBe("infuse lightning;legslash Sadey")
    ataxia.settings.roundDelivery = nil
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")
    expect(ataxia_roundRan("STAND", true)).toBe("STAND")
  end)

  -- Finding 2: the mark goes with the round it was made for (031 `dropped`, and the 0 s timer of combatQueue).
  it("a round that the wrapper drops takes its filler with it; a dropped ASSESS does not", function()
    bare("Blademaster")
    ataxia.retardation, retardDropDetectionTimer = true, 1
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")
    mock.reset()
    now = now + 0.1
    send("queue addclear freestand " .. combatQueue() .. "infuse lightning;legslash Sadey")   -- inside the slow gap
    same(sent(), {})
    send("queue addclear freestand touch shield")
    expect(sent()[#sent()]).toBe("queue addclear freestand touch shield")
    bare("Blademaster", true)
    local pre = combatQueue()
    send("assess Sadey")
    send("queue addclear freestand " .. pre .. "infuse lightning;legslash Sadey")
    same(sent(), { "queue addclear freestand stand", "infuse lightning", "legslash Sadey" })
  end)

  it("QUAKE with no parry and shape 2 or 3 sends nothing and says why", function()
    for _, n in ipairs({ 2, 3 }) do
      bare("Earth Elemental Lord")
      shape, ataxiaTemp.parriedLimb = n, "none"
      body(ROOT .. "aliases/levi_ataxia/for_levi/levi_062424/earth_lord/010_QUAKE.lua")()
      shape = nil
      same(sent(), {})
      expect(#echoed).toBe(1)
      expect(echoed[1]:find("QUAKE: nothing sent", 1, true) ~= nil).toBeTrue()
    end
  end)
end)

describe("group fight: a slowed round is one command", function()
  local function slow() ataxia.retardation, retardDropDetectionTimer = true, 1 end
  local ROUND = "queue addclear free g body;g gold;stand;wield staff489282;transition to oak form;combo Sadey a b c"
  local PLAIN = "queue addclear free g body;g gold;stand;wield staff489282;combo Sadey a b c"

  it("the transition goes alone: a combo before it is refused from the old form", function()
    fresh("alias")
    slow()
    send(ROUND)
    same(sent(), { "setalias lvfree transition to oak form", "queue addclear free lvfree" })
  end)

  it("a slowed Runewarden round sends its attack, never a preparation (wave B2 review)", function()
    fresh("alias")
    slow()
    send("queue addclear free g body;g gold;stand;grip;wield left scimitar1;wield right scimitar2;dsl Bob kalmia curare")
    same(sent(), { "setalias lvfree dsl Bob kalmia curare", "queue addclear free lvfree" })
    fresh("alias")
    slow()
    send("queue addclear free stand;battlefury focus precision;wield bastard3;wipe bastard3;envenom bastard3 with kalmia;hew Bob;assess Bob")
    same(sent(), { "setalias lvfree hew Bob", "queue addclear free lvfree" })
  end)

  it("a slowed finisher sends the finisher: BISECT, PULP, IMPALE, and OVERWHELM (wave B2 fix review)", function()
    local cases = {
      { "queue addclear free sizeup Bob;wield 123;bisect Bob;assess Bob", "bisect Bob" },
      { "queue addclear free wield 456;dismount;pulp Bob;sizeup Bob;assess Bob", "pulp Bob" },
      { "queue addclear free wield 123 789;wipe 123;wipe 789;assess Bob;fury on;impale Bob", "impale Bob" },
      { "queue addclear free wield 456;battlefury overwhelm Bob;assess Bob;falcon slay Bob;engage Bob", "battlefury overwhelm Bob" },
      { "queue addclear free wield 456;battlefury upset Bob;wipe 456;envenom 456 with kalmia;overhand Bob;assess Bob", "overhand Bob" },
    }
    for _, c in ipairs(cases) do
      fresh("alias")
      slow()
      send(c[1])
      same(sent(), { "setalias lvfree " .. c[2], "queue addclear free lvfree" })
    end
  end)

  -- Wave B3 review (HIGH): Monk rounds go by alias by default, and every Tekura round is `unwield all;dismount;<attack>`
  -- (tekura/002). Break-back: take `unwield` out of ROUND_SLOW_SKIP (ataxia/003): the slowed round sends `unwield all`.
  it("a slowed Tekura round sends its combo, never `unwield all` or `dismount`", function()
    fresh("alias")
    slow()
    send("queue addclear free g body;g gold;stand;unwield all;dismount;combo Sadey sdk left ucp right ucp left")
    same(sent(), { "setalias lvfree combo Sadey sdk left ucp right ucp left", "queue addclear free lvfree" })
    fresh("alias")
    slow()
    send("queue addclear free unwield all;dismount;combo Sadey sdk spp left spp right;hrs")
    same(sent(), { "setalias lvfree combo Sadey sdk spp left spp right", "queue addclear free lvfree" })
  end)

  -- The first command that is not a preparation goes: in `bb` that is KAI TRANSITION BEAR (BBT next press, in Bear), in
  -- TK6's parry bypass the dismount KAI SURGE (the sweep next press). Break-back: take `unwield` (or `dismount`) out of
  -- ROUND_SLOW_SKIP: the bypass round sends `unwield all`.
  it("a slowed Tekura step goes first: KAI TRANSITION before BBT, KAI SURGE before the sweep; KAI CRIPPLE alone is the attack", function()
    fresh("alias")
    slow()
    send("queue addclear free kai transition bear;bbt Sadey")
    same(sent(), { "setalias lvfree kai transition bear", "queue addclear free lvfree" })
    fresh("alias")
    slow()
    send("queue addclear free unwield all;dismount;kai surge Sadey;combo Sadey swk spp left spp left")
    same(sent(), { "setalias lvfree kai surge Sadey", "queue addclear free lvfree" })
    fresh("alias")
    slow()
    send("queue addclear free g body;g gold;stand;kai cripple Sadey")
    same(sent(), { "setalias lvfree kai cripple Sadey", "queue addclear free lvfree" })
  end)

  -- 2026-12-18. Break-back: drop the `dismount` branch of roundSlowPick (the attack goes from the mount, refused); drop the
  -- stamp in ataxia_roundDeliver (a belief that stays wrong sends `dismount` for ever).
  it("known to be mounted: the dismount goes first, once, and then the attack", function()
    local realEpoch, clock = getEpoch, 5000
    getEpoch = function() return clock end
    local ok, err = pcall(function()
      fresh("alias")
      slow()
      ataxiaTemp.mounted = true
      local R = "queue addclear free wield shield;dismount;vivisect Sadey;assess Sadey"
      send(R); clock = clock + 1.3; send(R)
      same(sent(), { "setalias lvfree dismount", "queue addclear free lvfree",
        "setalias lvfree vivisect Sadey", "queue addclear free lvfree" })
    end)
    getEpoch = realEpoch
    if not ok then error(err, 0) end
  end)

  -- Break-back: drop the `attack ~= "summon daegger"` test: the wield goes first, with no daegger to wield, and the
  -- ELIMINATE two presses later goes with none in hand.
  it("no daegger here: the summon, the wield, and then the attack", function()
    local realEpoch, clock = getEpoch, 5000
    getEpoch = function() return clock end
    local function bodies()
      local out = {}
      for _, c in ipairs(sent()) do out[#out + 1] = c:match("^setalias lvfree (.+)$") end
      return table.concat(out, " | ")
    end
    local tail = "wield daegger shield;wield shield;daegger eliminate Sadey"
    local ok, err = pcall(function()
      fresh("alias"); slow()
      ataxiaTemp.wieldedItems = { ["7"] = "a tower shield" }
      send("queue addclear free summon daegger;" .. tail); clock = clock + 1.3
      send("queue addclear free " .. tail); clock = clock + 1.3
      send("queue addclear free " .. tail)
      expect(bodies()).toBe("summon daegger | wield daegger shield | daegger eliminate Sadey")
    end)
    getEpoch = realEpoch
    if not ok then error(err, 0) end
  end)

  -- Break-back: read only the first number of a wield (both places: the slowed pick, and roundFit).
  it("a wield of two items goes while one of them is not in hand", function()
    local R = "queue addclear free wield scimitar388157 scimitar405320;wipe scimitar388157;wipe scimitar405320;"
      .. "empower priority set kena mannaz sleizak;dsl Sadey curare kalmia;assess Sadey"
    local function body()
      for _, c in ipairs(sent()) do local b = c:match("^setalias lv%a+ (.+)$"); if b then return b end end
    end
    fresh("alias"); ataxiaTemp.wieldedItems = { ["388157"] = "a scimitar" }
    send(R)
    expect(body():find("wield 388157 ?%a*405320") ~= nil).toBeTrue()
    fresh("alias"); ataxiaTemp.wieldedItems = { ["388157"] = "a scimitar", ["405320"] = "a scimitar" }
    send((R:gsub("sleizak", "sleizak inguz wunjo sowulu fehu uruz berkana laguz"))) -- too long also with the numbers alone
    expect(body():find("wield", 1, true)).toBeNil()
    fresh("alias"); slow(); ataxiaTemp.wieldedItems = { ["388157"] = "a scimitar" }
    send(R)
    expect(body()).toBe("wield scimitar388157 scimitar405320")
  end)

  -- Break-back: `return attack or pieces[#pieces], true`: the run line counts a round that never ran.
  it("a slowed round with only a refused opener is not counted as run", function()
    fresh("alias"); slow()
    ataxia.vitals = { eq = false }
    send("queue addclear free hellforge invest exploit;assess Sadey")
    local st = ataxiaTemp.roundSend
    local raw
    for _, a in pairs(st.aliases) do raw = raw or a.raw end
    expect(raw).toBeNil()
  end)

  -- Break-back: take `dedication` out of ROUND_SLOW_SKIP: a paralysed knight sends it at each press and never attacks.
  it("a slowed knight round with DEDICATION sends the combination", function()
    fresh("alias"); slow()
    send("queue addclear free stand;falcon slay Sadey;dedication;combination Sadey slice curare smash high;assess Sadey")
    same(sent(), { "setalias lvfree combination Sadey slice curare smash high", "queue addclear free lvfree" })
  end)

  -- Break-back: drop the roundSlowSetup line of the wield branch: ELIMINATE goes with no daegger in hand, refused.
  it("no daegger in hand: the wield goes first, once; with one in hand the ELIMINATE goes", function()
    local realEpoch, clock = getEpoch, 5000
    getEpoch = function() return clock end
    local R = "queue addclear free wield daegger shield;daegger eliminate Sadey"
    local ok, err = pcall(function()
      fresh("alias")
      slow()
      ataxiaTemp.wieldedItems = { ["7"] = "a tower shield" }
      send(R); clock = clock + 1.3; send(R)
      same(sent(), { "setalias lvfree wield daegger shield", "queue addclear free lvfree",
        "setalias lvfree daegger eliminate Sadey", "queue addclear free lvfree" })
      fresh("alias")
      slow()
      ataxiaTemp.wieldedItems = { ["7"] = "a crimson-hued daegger" }
      send(R)
      same(sent(), { "setalias lvfree daegger eliminate Sadey", "queue addclear free lvfree" })
    end)
    getEpoch = realEpoch
    if not ok then error(err, 0) end
  end)

  it("with no transition, the attack goes alone", function()
    fresh("alias")
    slow()
    send(PLAIN)
    same(sent(), { "setalias lvfree combo Sadey a b c", "queue addclear free lvfree" })
  end)

  it("a prone body stands first", function()
    fresh("alias")
    slow()
    ataxia.afflictions.prone = true
    send(ROUND)
    same(sent(), { "setalias lvfree stand", "queue addclear free lvfree" })
  end)

  it("the staff goes first only if GMCP says it is not in hand", function()
    fresh("alias")
    slow()
    ataxiaTemp.wieldedItems = { ["1"] = "a shield" }
    send(ROUND)
    same(sent(), { "setalias lvfree wield staff489282", "queue addclear free lvfree" })
    now = now + 2
    mock.reset()
    ataxiaTemp.wieldedItems = { ["489282"] = "a twisted oaken staff" }
    send(ROUND)
    same(sent(), { "setalias lvfree transition to oak form", "queue addclear free lvfree" })
  end)

  it("a parry and an assess do not take the slot", function()
    fresh("alias")
    slow()
    send("queue addclear free parry head;g body;combo Sadey a;assess Sadey")
    same(sent(), { "setalias lvfree combo Sadey a", "queue addclear free lvfree" })
  end)

  it("a press inside the gap sends nothing: a new run would restart the delay", function()
    fresh("alias")
    slow()
    send(PLAIN)
    mock.reset()
    now = now + 0.3
    send(PLAIN)
    same(sent(), {})
    now = now + 0.8
    send(PLAIN)
    same(sent(), {})
    now = now + 0.2
    send(PLAIN)
    same(sent(), { "queue addclear free lvfree" })
  end)

  it("the gap holds back no shield key and no movement", function()
    fresh("alias")
    slow()
    send(PLAIN)
    mock.reset()
    send("queue addclear free stand;touch shield")
    same(sent(), { "queue addclear free stand", "touch shield" })
    mock.reset()
    send("queue addclear free stand;n")
    same(sent(), { "queue addclear free stand", "n" })
  end)

  it("a target switch lifts the gap", function()
    fresh("alias")
    slow()
    send(PLAIN)
    ataxia_roundTargetChanged()
    mock.reset()
    target = "Akri"
    send("queue addclear free g body;combo Akri a")
    same(sent(), { "setalias lvfree combo Akri a", "queue addclear free lvfree" })
  end)

  -- A slowed round runs only its kept command, so its run line hands queue_Scan that command alone, not the chain (the
  -- Alchemist wave B3 review, M1: the chain made queue_Scan read commands that never ran). The attack still counts.
  it("the run line counts the attack (the command that ran), but not a transition", function()
    fresh("alias")
    slow()
    send(PLAIN)
    expect(ataxia_roundRan("LVFREE")).toBe("combo Sadey a b c")
    now = now + 2
    send(ROUND)
    expect(ataxia_roundRan("LVFREE")).toBe("LVFREE")
  end)

  it("a one-command line in the gap waits too, and a chain out of retardation is whole", function()
    fresh("alias")
    slow()
    send("queue addclear free combo Sadey a")
    same(sent(), { "setalias lvfree combo Sadey a", "queue addclear free lvfree" })
    ataxia.retardation = false
    mock.reset()
    send(PLAIN)
    same(sent(), { "setalias lvfree stand/g body/g gold/wield staff489282/combo Sadey a b c", "queue addclear free lvfree" })
  end)

  it("a saved flag with no timer behind it does not slow the round", function()
    fresh("alias")
    ataxia.retardation = true
    send(PLAIN)
    same(sent(), { "setalias lvfree stand/g body/g gold/wield staff489282/combo Sadey a b c", "queue addclear free lvfree" })
  end)

  it("the flag off is not slowed", function()
    fresh(nil)
    slow()
    send(PLAIN)
    same(sent(), { "queue addclear free g body", "g gold", "stand", "wield staff489282", "combo Sadey a b c" })
  end)

  it("the real lock holds its round's count until the attack runs", function()
    fresh("alias")
    slow()
    ataxia.vitals = { form = "Oak", kata = 0, eq = true, mpp = 90 }
    local st = shikudoLock.state
    st.pending, st.runLine, st.lastRound, st.lastSay = nil, true, nil, nil
    st.mindRun, st.prelude, st.choking = 0, 0, false
    shikudoLock.dispatch()
    expect(#sent()).toBe(2)
    expect(sent()[1]:find("/", 1, true)).toBeNil()
  end)
end)

-- Review of 2026-12-21, finding 1: the first queue line of a Runewarden group round is only `wield ...`. The REAL rounds (dwc_runie/007 to
-- 009) through the real wrapper and shim, in the default alias mode.
describe("a Runewarden group round and a target switch", function()
  local RW = LEVI .. "levi_scripts/"
  local loaded, loadErr = pcall(function()
    for _, f in ipairs({ LEVI .. "ataxia/misc_scripts/022_User_Config.lua", LEVI .. "ataxia/class_things/008_Bisect_Threshold.lua",
      RW .. "rw_2h/001_RW_2H_Logic.lua", RW .. "dwc/003_Runewarden_Group_Lock.lua", RW .. "dwc_runie/007_Runewarden_Dual_Cutting_Group.lua",
      RW .. "dwc_runie/008_Runewarden_SnB_Decision.lua", RW .. "dwc_runie/009_Runewarden_Group_Lock.lua" }) do dofile(f) end
  end)
  -- The game's answers to the press: each queue line is added, and with `ran` it has run; the ENGAGE is held for equilibrium
  -- (OURS, kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:8547).
  local function press(round, knight, ran)
    if not loaded then error(loadErr, 0) end
    fresh("unset")
    gmcp.Char.Status.class, gmcp.Char.Vitals = "Runewarden", { bal = "1", eq = "1" }
    ataxia.settings.weapons, ataxia.settings.use = {}, {}
    ataxia.vitals = { knight = knight, class = 0, hpp = 90, bal = true, eq = true }
    ataxiaTemp.roomLoot, engaged, falconattack, partyrelay = {}, false, true, false
    affConfigV3 = { enabled = true }
    haveAffV3 = function() return false end
    haveAff = haveAffV3
    local contains = table.contains   -- Mudlet's own; the mock has none
    table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
    local fine, e = pcall(_G[round])
    table.contains = contains
    if not fine then error(e, 0) end
    local entries, engage = {}, nil
    for _, c in ipairs(sent()) do
      local text = c:match("^queue add%a* free (.+)$")
      if text then entries[#entries + 1] = text elseif c:find("^engage ") then engage = c end
    end
    expect(entries[1]:find("^wield ") ~= nil).toBeTrue()
    expect(#entries >= 4).toBeTrue()
    if knight == "Sword and Shield" then expect(engage).toBe("engage Sadey") end
    for _, e in ipairs(entries) do ataxia_roundHeld(e, "free") end
    if ran then for _, e in ipairs(entries) do ataxia_attackQueueRan(e:upper(), "free") end end
    ataxia_roundHeld("engage Sadey", "equilibrium")   -- typed by hand beside the Dual Cutting round, which sends none
    mock.reset()
  end
  local ROUNDS = { { "rwsnbGroup_dispatch", "Sword and Shield" }, { "rwdwcGroup_dispatch", "Dual Cutting" } }

  it("the held ENGAGE on the old target is cleared, with the round waiting and after it ran", function()
    for _, r in ipairs(ROUNDS) do
      for _, ran in ipairs({ true, false }) do
        press(r[1], r[2], ran)
        expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
        same(sent(), { "clearqueue all" })
      end
    end
  end)

  it("a held cure stays, and the round that waits for the old target goes", function()
    for _, r in ipairs(ROUNDS) do
      press(r[1], r[2], false)
      ataxia_roundHeld("touch tree", "equilibrium")
      expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeTrue()
      same(sent(), { "clearqueue free" })
      press(r[1], r[2], false)
      ataxia_roundHeld("touch tree", "free")             -- the cure waits in the round's own queue: nothing goes
      expect((ataxia_roundTargetChanged("Sadey", "Dunn"))).toBeFalse()
      same(sent(), {})
    end
  end)

  it("ts sends no clearqueue: the attack that waits stays", function()
    for _, r in ipairs(ROUNDS) do
      press(r[1], r[2], false)
      matches = { "ts", "ts" }
      body(SHIELD_KEY)()
      same(sent(), { "queue addclear freestand stand", "touch shield" })
    end
  end)
end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
mock.reset()
