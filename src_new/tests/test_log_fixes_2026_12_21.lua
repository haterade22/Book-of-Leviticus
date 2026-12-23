--- test_log_fixes_2026_12_21.lua -- what the log of 2026-12-21 (2.2 hours, a Runewarden wade, wades-raw/.../2026-12-21_094634_Runewarden*.log) found:
--   B  both arms out: one attack each 2 s, the gold stays in the hand (236 refusals of "both of your arms must be whole and unbound")
--   C  the owl: the id comes from "[Curing]: VAULT 370833" (trigger 831); the mounted / on foot flip is quiet in the tower
--   D  Rage-Fuelled is said when its charge is new (trigger mnemosyne/137)
--   E  the boon autopick does not wait out the fight quiet where no denizen is here (mnemosyne/027)
-- REAL code: basher/001, 013, 027, the triggers 025, 831 and mnemosyne/137. The lines are the log's own. Every global is put back at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")

local ROOT = "src_new/"
local SCR = ROOT .. "scripts/levi_ataxia/levi/ataxia/"
local TRIG = ROOT .. "triggers/levi_ataxia/for_levi/leviticus/"
local RAN_TRIG = TRIG .. "clean-up/001_Queue_Scanning.lua"
local FULL_TRIG = TRIG .. "general/003_Clear_Queue.lua"
local HELD_TRIG = TRIG .. "001_QUEUE_COLOR_BALANCE.lua"
local CLEARED_TRIG = TRIG .. "clean-up/016_Bash_Queue_Cleared.lua"
local FLOOD_TRIG = TRIG .. "magi_offense_tracking/030_Flood_Cast.lua"
local GUST_TRIG = TRIG .. "magi_offense_tracking/036_Gust_Cast.lua"
local GAG_TRIG = TRIG .. "800_Gag_Round_Alias.lua"
local CMD_ALIAS = ROOT .. "aliases/levi_ataxia/for_levi/levi_062424/configs/039_Bash_Round.lua"

local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), p)) end

local now = 5000
getEpoch = function() return now end
cecho, decho = function() end, function() end
local echoed = {}
ataxiaEcho = function(s) echoed[#echoed + 1] = tostring(s) end
local timers = 0
local timerList, killedTimers = {}, {}
tempTimer = function(t, fn) timers = timers + 1; timerList[#timerList + 1] = { id = timers, t = t, fn = fn }; return timers end
killTimer = function(id) killedTimers[#killedTimers + 1] = id end
sendGMCP = function() end
local saves = 0
ataxia_saveSettings = function() saves = saves + 1 end
get_Battlerage = function() end
deleteFull, deleteLine, enableTrigger, disableTrigger = function() end, function() end, function() end, function() end
selectCurrentLine, fg, resetFormat = function() end, function() end, function() end
ataxia_isClass = function(c) return type(c) == "string" and c:lower() == gmcp.Char.Status.class:lower() end
ataxia_paused = function() return false end
local savedContains = table.contains
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
-- The real contract of affed (004_Aff_gains_losses).
function affed(what)
  local v = ataxia.afflictions[what:lower()]
  if v == nil or v == false then return false end
  if type(v) == "number" then return v > 0 end
  return true
end
local rows = {}
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })

-- Capture the event handlers the files register, by event and by the file that registered them.
local handlers, loading = {}, nil
registerAnonymousEventHandler = function(ev, fn)
  handlers[ev] = handlers[ev] or {}
  table.insert(handlers[ev], { fn = fn, file = loading })
  return #handlers[ev]
end
killAnonymousEventHandler = function() end
-- Only the handlers ataxia/003 registered: another file's handler for the same event sends its own lines.
local function fireOurs(ev, ...)
  local n = 0
  for _, h in ipairs(handlers[ev] or {}) do
    if h.file and h.file:find("003_Queueing_Related", 1, true) then
      local fn = type(h.fn) == "string" and _G[h.fn] or h.fn
      fn(ev, ...)
      n = n + 1
    end
  end
  assert(n == 1, "ataxia/003 registered " .. n .. " handlers for " .. ev)
end

-- The swarm needs a map and a config (mnemosyne/009), as test_hit_and_run_2026_12_01.lua builds them.
local MAP = {
  current = 200, rooms = {},
  OFFSETS = { north = {0,1}, south = {0,-1}, east = {1,0}, west = {-1,0} },
  OPPOSITE = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up" },
}
function MAP.normDir(d) return d end
function MAP.shortDir(d) return d end

gmcp = { Room = { Info = { area = "", num = 200, details = {} } },
         Char = { Status = { class = "Runewarden", level = "80 " }, Vitals = { bal = "1", eq = "1" }, Defences = {} },
         IRE = { Target = { Info = {} } } }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true }
ataxiaTemp = {}
ataxiaTables = {}
battleRage_Timers = {}
bashStats = {}
mmp = { speedWalkCounter = 0, paused = false }
target = 1

local cfg = { swarm = { enabled = true, threshold = 3 } }
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 30 },
  explore = { on = false, lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() return nil end,
  _cfg = function() return cfg end,
  _roomHasDenizens = function() return true end,
  _denizenCount = function() return 1 end,
  _scheduleTick = function() end,
  _tacticalArm = function() end,
  _disarmMove = function() end,
  _exploreEcho = function() end,
  echo = function() end,
  runHasAffix = function() return false end,
  roomIsLava = function() return false end,
  edgeIsLava = function() return false end,
}

-- The wrapper wraps what `send` is when 031 loads. An earlier file may have left a wrapper flag set.
ataxia_sendWrapped, ataxia_rawSend = nil, nil
send = mock.send

for _, f in ipairs({ SCR .. "ataxia/003_Queueing_Related.lua", SCR .. "misc_scripts/031_Traits.lua",
                     SCR .. "basher/001_Bashing_Functions.lua", SCR .. "basher/013_Mounts.lua", SCR .. "self_limb_tracking/002_Track_The_Damage.lua", SCR .. "genrunning/004_Autobashing_Functions.lua",
                     SCR .. "misc_scripts/001_Queue_Scanning.lua", SCR .. "mnemosyne/009_Swarm_Tactics.lua" }) do
  loading = f
  local ok, err = pcall(dofile, f)
  loading = nil
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end
local S = ataxia.mnemosyne.swarm

-- The class round is one command we choose; the danger level says attack. Restored at the end with the rest.
local attackCmd = "kill 1"
tAttack = function() return attackCmd end
ataxiaBasher_bashingFuncs = setmetatable({}, { __index = function() return "tAttack" end })
ataxiaBasher_dangerLevel = function() return "attack", "test" end
ataxiaBasher_checkPlayerFlee = function() return false end
ataxiaBasher_throttleCheck = function() return true end

local function IDLE() return "setalias lvbash " .. tostring(ataxiaBasher_BASH_IDLE_BODY) end

-- A Runewarden with the flag as given (nil = never set), balance and equilibrium up, nothing queued.
local function fresh(flag)
  ataxia.settings = { separator = ";", bashDelivery = flag and { runewarden = flag } or nil }
  ataxia.vitals = { bal = true, eq = true, hpp = 100, mp = 5000 }
  ataxia.afflictions = {}
  ataxia.defences = {}
  ataxia.denizensHere = {}
  ataxiaBasher = { enabled = true, targetList = {} }
  ataxiaTemp = { denizenState = {} } -- basher/008, when another file of the one Lua state loaded it
  gmcp.Char.Status.class = "Runewarden"
  target = 1
  found_target = true
  attackCmd = "kill 1"
  ataxiaBasher_atk, ataxiaBasher_atkTimer = false, nil
  ataxiaBasher_skipRoom = nil
  S.state, S.swarmRoom, S.backShort, S.mode, S._hitRun = "idle", nil, nil, nil, nil
  MAP.current = 200
  now = 5000
  echoed, rows, saves = {}, {}, 0
  timerList, killedTimers = {}, {}
  mock.reset()
end

-- The exact lines that reached Mudlet's own send, and the argument after each, without the mock's split.
local function rawCalls(fn)
  local calls, saved = {}, ataxia_rawSend
  ataxia_rawSend = function(cmd, echo) calls[#calls + 1] = { cmd = cmd, echo = echo } end
  local ok, err = pcall(fn)
  ataxia_rawSend = saved
  if not ok then error(err, 0) end
  return calls
end
local function lines(calls)
  local out = {}
  for i, c in ipairs(calls) do out[i] = c.cmd end
  return out
end
local function same(list, want)
  local a, b = table.concat(list, " | "), table.concat(want, " | ")
  if a ~= b then error("sent: [" .. a .. "]\nwant: [" .. b .. "]", 2) end
end
local function round() return lines(rawCalls(function() ataxiaBasher_assembleAttack() end)) end

-- Drive a real trigger's body with Mudlet's `matches` for this line.
local function runVault()
  matches = { "You easily vault onto the back of a giant spectral owl.", "a giant spectral owl" }
  return lines(rawCalls(function() body(TRIG .. "025_MOUNT.lua")() end))
end
local function runTrigger(path, text)
  local m = TL.captures(TL.patterns(path), text)
  assert(m, path .. " does not take: " .. text)
  matches, line = m, text
  return lines(rawCalls(function() body(path)() end))
end

-- Another file of the one Lua state may have defined the class battlerage: the shared one is the round here (restored with every global at the end).
ataxiaBasher_rwBattlerage, ataxiaBasher_psionBattlerage, ataxiaBasher_dwBattlerage = nil, nil, nil
local ARMS_REFUSAL = "You cannot do that because both of your arms must be whole and unbound."
local function armsOut(on)
  ataxia.afflictions.brokenleftarm = on or nil
  ataxia.afflictions.brokenrightarm = on or nil
end
local function has(list, text)
  for _, l in ipairs(list) do if l:find(text, 1, true) then return true end end
  return false
end
-- The game's refusal, through the real trigger 344.
local function refused()
  local p = TRIG .. "344_Broken_Arms.lua"
  local savedEcho = ataxiaEcho
  ataxiaEcho = function() end
  runTrigger(p, ARMS_REFUSAL)
  ataxiaEcho = savedEcho
end

describe("B: both arms out, one attack each 2 s", function()
  it("the gold stays in the hand and the claw goes once, while the refusal line is live (the log's 11:53:27 round)", function()
    fresh(nil)
    attackCmd = "claw 365035"
    ataxiaTemp.goldInRoom = true
    armsOut(true)
    local savedBr = ataxiaBasher_assembleBattlerage
    ataxiaBasher_assembleBattlerage = function() return "" end
    -- Before any refusal: the old round, gold and claw.
    local first = round()
    expect(has(first, "put gold in pack")).toBeTrue()
    expect(has(first, "claw 365035")).toBeTrue()
    refused()                                   -- the game: "You cannot do that because both of your arms ..."
    expect(ataxiaBasher_armsRefusing()).toBeTrue()
    now = now + 0.9                              -- the next recovery of the log (27.543 -> 28.423)
    local second = round()
    expect(has(second, "put gold")).toBeFalse()  -- the gold waits for the arms
    expect(has(second, "claw")).toBeTrue()       -- the gold was refused: nothing is known of the attack yet
    refused()                                    -- a round without gold: this refusal is the attack's
    now = now + 0.9
    expect(has(round(), "claw")).toBeFalse()     -- sent 0.9 s ago
    now = now + 1.2                              -- 2.1 s after the refusal
    local third = round()
    expect(has(third, "claw 365035")).toBeTrue() -- 2 s since the last one
    expect(has(third, "put gold")).toBeFalse()
    ataxiaBasher_assembleBattlerage = savedBr
  end)

  it("an attack that needs no arm is never held for the gold's refusal (Psion)", function()
    fresh(nil)
    attackCmd = "psi shatter 1"
    ataxiaTemp.goldInRoom = true
    armsOut(true)
    local saved = ataxiaBasher_assembleBattlerage
    ataxiaBasher_assembleBattlerage = function() return "" end
    for _ = 1, 30 do
      local l = round()
      expect(has(l, "psi shatter 1")).toBeTrue()
      if has(l, "put gold") then refused() end   -- only the gold needs the arms
      now = now + 0.4
    end
    ataxiaBasher_assembleBattlerage = saved
  end)

  it("the step out of a pull is never held", function()
    fresh(nil)
    attackCmd = "claw 1"
    armsOut(true)
    ataxiaTemp.armsRefusedAt, ataxiaTemp.armsSentAt = now - 0.5, now - 0.2
    local savedBr, savedP = ataxiaBasher_assembleBattlerage, S.pullHitPending
    ataxiaBasher_assembleBattlerage = function() return "" end
    expect(has(round(), "claw 1")).toBeFalse()
    S.pullHitPending = function() return true end
    local l = round()
    ataxiaBasher_assembleBattlerage, S.pullHitPending = savedBr, savedP
    expect(has(l, "claw 1")).toBeTrue()
  end)

  it("the free battlerage still goes in the held round; nothing is sent when there is none", function()
    fresh(nil)
    attackCmd = "claw 1"
    armsOut(true)
    ataxiaTemp.armsRefusedAt, ataxiaTemp.armsSentAt = now - 0.5, now - 0.2
    local saved = ataxiaBasher_assembleBattlerage
    ataxiaBasher_assembleBattlerage = function() return "BRAGE;" end
    local l = round()
    expect(has(l, "BRAGE;")).toBeTrue()
    expect(has(l, "claw")).toBeFalse()
    ataxiaBasher_assembleBattlerage = function() return "" end
    expect(#round()).toBe(0)                     -- a hold sends nothing
    ataxiaBasher_assembleBattlerage = saved
  end)

  it("an arm back, or a refusal older than 3 s: the whole round as before", function()
    fresh(nil)
    attackCmd = "claw 1"
    ataxiaTemp.goldInRoom = true
    armsOut(true)
    ataxiaTemp.armsRefusedAt, ataxiaTemp.armsSentAt = now - 3.5, now - 0.1
    local l = round()
    expect(has(l, "claw 1")).toBeTrue(); expect(has(l, "put gold")).toBeTrue()
    ataxiaTemp.armsRefusedAt, ataxiaTemp.armsSentAt = now - 0.5, now - 0.1
    armsOut(false)
    l = round()
    expect(has(l, "claw 1")).toBeTrue(); expect(has(l, "put gold")).toBeTrue()
  end)

  it("RESTORE is not starved: over 30 s of rounds every 0.3 s the claw goes once each 2 s and the refusal stays within 10 s", function()
    fresh(nil)
    attackCmd = "claw 1"
    armsOut(true)
    local savedBr = ataxiaBasher_assembleBattlerage
    ataxiaBasher_assembleBattlerage = function() return "" end
    local claws, lastRefusal = 0, nil
    for _ = 1, 100 do
      now = now + 0.3
      local l = round()
      if has(l, "claw 1") then claws = claws + 1; refused(); lastRefusal = now end
      expect(lastRefusal == nil or ataxiaBasher_weaponRefused()).toBeTrue()
    end
    ataxiaBasher_assembleBattlerage = savedBr
    expect(claws <= 16).toBeTrue()               -- 30 s / 2 s, plus the first
    expect(claws >= 13).toBeTrue()               -- not starved
  end)
end)

describe("C: the owl", function()
  local function say() return echoed end
  it("[Curing]: VAULT 370833 teaches the id of the owl the vault line names, once", function()
    fresh(nil)
    ataxiaBasher.mountIds = {}
    runTrigger(TRIG .. "831_Curing_Vault_Id.lua", "[Curing]: VAULT 370833")
    runVault()
    expect(ataxiaBasher.mountIds[370833]).toBe("a giant spectral owl")
    expect(ataxia.settings.user.mount).toBe("370833")
    expect(ataxiaBasher_isMount(370833)).toBeTrue()
    expect(has(echoed, "no id is known")).toBeFalse()
    local n = #echoed
    now = now + 1
    runTrigger(TRIG .. "831_Curing_Vault_Id.lua", "[Curing]: VAULT 370833")
    runVault()
    expect(#echoed).toBe(n)                      -- nothing more is said
  end)

  it("a new id in the curing line wins over the id that we learned for that name", function()
    fresh(nil)
    ataxiaBasher.mountIds = { [111] = "a giant spectral owl" }
    ataxia.settings.user = { mount = "111" }
    runTrigger(TRIG .. "831_Curing_Vault_Id.lua", "[Curing]: VAULT 370833")
    local sent = runVault()
    expect(ataxia.settings.user.mount).toBe("370833")
    expect(has(sent, "curing mount 111")).toBeFalse()
  end)

  it("with no curing line before it the old echo stays (no id to learn)", function()
    fresh(nil)
    ataxiaBasher.mountIds = {}
    runVault()
    expect(has(echoed, "no id is known")).toBeTrue()
  end)

  it("with no id the echo is said once a session for a name, again for another name, and lives on ataxiaTemp", function()
    fresh(nil)
    ataxiaBasher.mountIds = {}
    ataxiaTemp.vaultNoIdSaid = nil
    local function count()
      local c = 0
      for _, e in ipairs(echoed) do if tostring(e):find("no id is known", 1, true) then c = c + 1 end end
      return c
    end
    runVault(); runVault(); runVault()
    expect(count()).toBe(1)
    expect(ataxia.vaultNoIdSaid).toBeNil()       -- never the saved table
    ataxiaBasher_vaultedOnto("a lean grizzly bear")
    expect(count()).toBe(2)
  end)

  it("the mounted / on foot flip is quiet in the tower after the first reading", function()
    fresh(nil)
    ataxiaBasher.inMnemosyne = true
    ataxiaBasher_mountedSet(true, "vaulted on")
    local n = #echoed
    expect(n).toBe(1)
    ataxiaBasher_mountedSet(false, "off the mount")
    ataxiaBasher_mountedSet(true, "vaulted on")
    expect(#echoed).toBe(n)
    expect(ataxiaBasher_isMounted()).toBeTrue()  -- the belief itself still flips
    ataxiaBasher.inMnemosyne = false
    ataxiaBasher_mountedSet(false, "off the mount")
    expect(#echoed).toBe(n + 1)                  -- outside the tower it speaks
  end)
end)

describe("D: Rage-Fuelled is said when the charge is new", function()
  it("a second line while a charge is banked changes nothing and says nothing", function()
    fresh(nil)
    ataxiaBasher.inMnemosyne = true
    local alerts = {}
    local savedA, savedW = ataxiaBasher_dsAlert, ataxiaWades
    ataxiaBasher_dsAlert = function(t) alerts[#alerts + 1] = t end
    ataxiaWades = nil
    local P = TRIG .. "mnemosyne/137_Rage_Fuelled.lua"
    runTrigger(P, "Triumph suffuses you with incredible rage.")
    runTrigger(P, "Triumph suffuses you with incredible rage.")
    expect(#alerts).toBe(1)
    expect(ataxiaTemp.brFreeCharge).toBeTrue()
    ataxiaBasher_brSpendCharge()                 -- a battlerage went out
    runTrigger(P, "Triumph suffuses you with incredible rage.")
    expect(#alerts).toBe(2)
    ataxiaBasher_dsAlert, ataxiaWades = savedA, savedW
  end)
end)

describe("E: the boon autopick, no denizen here", function()
  it("a hit on us 1 s ago does not hold the claim with no denizen in the room; with one it does", function()
    fresh(nil)
    dofile(SCR .. "mnemosyne/027_Auto_Pick.lua")
    local M = ataxia.mnemosyne
    local denizens = 1
    M._denizenCount = function() return denizens end
    M.recommendOf = function(r) return r[1], nil, false end
    M.harmOf = function() return nil end
    local sent = {}
    local savedX, savedB = expandAlias, bashStats
    expandAlias = function(c) sent[#sent + 1] = c end
    ataxia.settings.mnemAutoPick = true
    ataxiaBasher.inMnemosyne = true
    local function screen()
      ataxiaTemp.autoPick = { screens = 1, claims = 0, screen = { open = true, state = "open", names = { "Alpha" },
        ranked = { { name = "Alpha", desc = "a boon", score = 9, parts = {} } } } }
    end
    bashStats = { lastIncomingAt = now - 1 }
    screen()
    local r, why = ataxiaAutoPick.decide("test")
    expect(r).toBe(false)
    expect(why).toContain("a fight is on")
    screen()
    denizens = 0
    r = ataxiaAutoPick.decide("test")
    expect(r).toBe("claimed")
    expect(sent[1]).toBe("boon claim Alpha")
    expandAlias, bashStats = savedX, savedB
  end)
end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
mock.reset()
