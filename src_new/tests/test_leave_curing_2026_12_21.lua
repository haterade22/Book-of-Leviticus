-- test_leave_curing_2026_12_21.lua -- when we must LEAVE, paralysis goes before the heartbeat's asthma and slickness
--
-- The death of 2026-12-18 13:40:34 (kb/raw/logs/ours/2026-12-18_133723_Proficy.log): the heartbeat ordered asthma at 26.104,
-- the advisor said LEAVE at 26.337, the aurum of 27.772 took sensitivity, seven moves were refused for paralysis.
-- The rows of that log run through the real advisor (054), the real door (algedonic 001), the real heartbeat (can(x)/003),
-- the real gain and loss handlers (ataxia/004) and the real triggers of determine_class and curing_bals/012.
-- docs/reviews/rca-leave-paralysis-2026-12-21.md. Every global this file changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableSave, tableLoad, ioExists, tableContains = table.save, table.load, io.exists, table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local LOG = "kb/raw/logs/ours/2026-12-18_133723_Proficy.log"
local MAX = 8300 -- MODEL: the pool that gives the 31% of our own LEAVE box from the health rows and the 50% before them

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert(loadstring(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end
local function secs(c) local h, m, s = c:match("^(%d+):(%d+):([%d.]+)$"); return h * 3600 + m * 60 + tonumber(s) end

local TRIGGERS = {}
for _, p in ipairs({ "determine_class/011_Knight_DWC_Class_Grab.lua", "determine_class/029_Knight_SnB_Class_Grab.lua",
  "determine_class/032_Someone_Hit_Us.lua", "curing_bals/012_Prioaff_Slot.lua" }) do
  TRIGGERS[#TRIGGERS + 1] = { pats = TL.patterns(TRIG .. p), body = body(TRIG .. p) }
end

local now, sent, timers, decisions, hp, answers

local function advance(t)
  now = t
  for id, x in pairs(timers) do
    if x.at <= now then
      timers[id] = nil
      if type(x.fn) == "string" then assert(loadstring(x.fn))() else x.fn() end
    end
  end
end

local function fresh(theirs)
  mock.reset()
  now, sent, timers, decisions, hp, answers = 1000, {}, {}, {}, 100, {}
  local ids = 0
  getEpoch = function() return now end
  tempTimer = function(d, fn) ids = ids + 1; timers[ids] = { at = now + d, fn = fn }; return ids end
  killTimer = function(id) timers[id] = nil end
  local handlers = {}
  registerAnonymousEventHandler = function(ev, fn)
    handlers[ev] = handlers[ev] or {}
    handlers[ev][#handlers[ev] + 1] = fn
    return ev .. #handlers[ev]
  end
  killAnonymousEventHandler = function() end
  raiseEvent = function(ev, ...)
    for _, fn in ipairs(handlers[ev] or {}) do
      if type(fn) == "string" then fn = _G[fn] end
      if fn then fn(ev, ...) end
    end
  end
  send = function(c)
    sent[#sent + 1] = { at = now, c = c }
    local aff = c:match("^curing prioaff (%w+)$")
    if aff then answers[#answers + 1] = { at = now + 0.13, text = "Now prioritising the " .. aff .. " affliction." } end
  end
  table.save, table.load = function() end, function() end
  io.exists = function() return false end
  table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
  cecho, echo, decho, ataxiaEcho, leviEcho, ataxia_boxEcho, playSoundFile = function() end, function() end, function() end,
    function() end, function() end, function() end, function() end
  ataxia = { settings = { separator = ";" }, playersHere = { "Proficy" }, afflictions = {}, defences = {}, channels = {},
    bals = { used = {} }, vitals = { bal = false, eq = true, bleed = 0 }, curingprio = {}, prioritySwaps = {}, parrying = {},
    mnemosyne = {} }
  ataxiaTemp = { class = "Serpent" }
  ataxiaTables, ataxiaBasher, pariah, partyrelay, engaged = {}, { enabled = false }, {}, true, nil
  classDetect, ataxiaDanger, ataxiaFightState, ataxiaLeave, serpent, selfLimbDamage = nil, nil, nil, nil, nil, nil
  attemptedPreLock, attemptedLockBreak, zgui = nil, nil, nil
  ataxiaNDB = { players = {} }
  ataxiaNDB_getClass = function(n) if n == target then return theirs or "Infernal" end end
  gmcp = { Char = { Status = { class = "Serpent" }, Name = { name = "Leviticus" }, Vitals = { hp = "100", maxhp = "100" },
    Afflictions = { Add = {}, Remove = {} } }, Room = { Info = { num = 1, name = "Room", exits = { d = 2 }, details = { "indoors" } } } }
  Algedonic = { whatcures = { kelp = { "asthma", "weariness", "sensitivity", "clumsiness", "healthleech", "hypochondria", "parasite" },
    bloodroot = { "paralysis", "slickness" }, ginseng = { "darkshade", "nausea", "haemophilia", "addiction", "lethargy" } } }
  target = "Proficy"
  ataxia_isClass = function(c) return c == "Serpent" end
  haveAff, isAffCertainV3 = function() return false end, function() return false end
  retardationOn, retardationOff, checkDamnationThreat, ataxia_tryVultureTalon = function() end, function() end, function() end, function() end
  ataxiaBasher_onDeath, getdirectionn, random_direction = function() end, function() end, nil
  ataxia_isMaintainer, ataxia_artefact = function() return false end, function() return nil end
  for _, f in ipairs({ "ataxia/ataxia/007_Pariah_things.lua", "levi_scripts/class_detect/001_Class_Detect_Engine.lua",
    "ataxia/004_Aff_gains_losses.lua", "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua",
    "levi_scripts/algedonic_defense_1.0/003_Kill_Alarms.lua", "ataxia/can(x)/003_Lock_breakers.lua",
    "ataxia/self_limb_tracking/002_Track_The_Damage.lua", "ataxia/misc_scripts/036_Group_Danger.lua",
    "ataxia/misc_scripts/038_Own_Items.lua", "ataxia/misc_scripts/054_Fight_State.lua", "ataxia/misc_scripts/055_Leave.lua" }) do
    dofile(LEVI .. f)
  end
  classDetect.config.apiLookupEnabled, classDetect.config.echoSwitches = false, false
  ataxia_switchCuringsetSend, ataxia_sendCuringPriority = function() end, function() end
  ataxia_setAffPrio, ataxia_restorePrio, ataxia_getPrio, ataxia_defaultPrioAff = function() end, function() end,
    function() return 3 end, function() return 3 end
  ataxia_decision = function(sys, act, why) decisions[#decisions + 1] = { at = now, text = sys .. "|" .. act .. "|" .. tostring(why) } end
  ataxia_curingsetHas = function() return true end
  sent = {}
end

local function vitals()
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = tostring(math.floor(hp / 100 * MAX)), tostring(MAX)
  raiseEvent("gmcp.Char.Vitals")
end
local function prompt() vitals(); ataxia_preLockEscalate() end
local function gain(a) gmcp.Char.Afflictions.Add = { name = a }; gotAff() end
local function lose(a) gmcp.Char.Afflictions.Remove = { a }; lostAff() end
local function gameLine(text)
  for _, t in ipairs(TRIGGERS) do
    local m = TL.captures(t.pats, text)
    if m then line, matches = text, m; t.body() end
  end
end
-- The game's answers to our own orders that are due by `t`.
local function answer(t)
  while answers[1] and answers[1].at <= t do
    local a = table.remove(answers, 1)
    advance(a.at)
    gameLine(a.text)
  end
end
local function orders(from, to)
  local out = {}
  for _, s in ipairs(sent) do
    local aff = s.c:match("^curing prioaff (%w+)$")
    if aff and s.at >= from and s.at <= to then out[#out + 1] = aff end
  end
  return table.concat(out, " ")
end

-- The rows of the log up to `to`; the afflictions we held at `from` are put on us first.
local function replay(from, to, opts)
  local f, t0, t1 = assert(io.open(LOG, "r")), secs(from), secs(to)
  local held, started = {}, false
  for row in f:lines() do
    local clock, kind, text = row:match("^(%d%d:%d%d:%d%d%.%d+) (%S+) ?(.-)\r?$")
    local t = clock and secs(clock)
    if t and t > t1 then break end
    if t and t < t0 then
      if kind == "+aff" then held[text] = true elseif kind == "-aff" then held[text] = nil end
    elseif t then
      if not started then
        started = true
        now, hp = t, 50
        for a in pairs(held) do ataxia.afflictions[a] = true; Algedonic.Stack_My_Affs(true, a) end
        -- The advisor's own row at 26.022: RECOVER since 24.805, "FOLLOWED: Proficy is here", hp=50.
        ataxiaTemp.fightState = { state = "RECOVER", since = t - 1.2, roomAt = t - 1.2, lastHit = t - 4, arrived = true,
          hp = {}, who = { proficy = true } }
        if opts and opts.start then opts.start(t) end
        vitals()
        ataxiaFightState.check()
      end
      answer(t)
      advance(t)
      if kind == "+aff" then gain(text)
      elseif kind == "-aff" then lose(text)
      elseif kind == "P" then prompt()
      elseif kind == "|" and not text:find("prioritising the") then
        local lost = text:match("^Health lost: (%d+)")
        if lost then hp = hp - lost / MAX * 100 end
        gameLine(text)
      end
    end
  end
  f:close()
  return held
end

local ok, err = pcall(function()
describe("the death of 2026-12-18: LEAVE while the asthma order holds the slot", function()
  it("the rows of 13:40:26.02 to 27.75: paralysis is ordered with the LEAVE, before the herb balance is back at 27.616", function()
    fresh()
    local held = replay("13:40:26.023", "13:40:27.750")
    expect(held.asthma and held.sensitivity).toBeTrue() -- the aurum was a draw
    expect(ataxiaTemp.fightState.state).toBe("LEAVE")
    expect(orders(secs("13:40:26.100"), secs("13:40:26.110"))).toBe("asthma") -- before the LEAVE nothing changed
    expect(orders(secs("13:40:26.330"), secs("13:40:27.616"))).toBe("paralysis")
    expect(orders(secs("13:40:27.617"), secs("13:40:27.750"))).toBe("") -- the log has `curing prioaff asthma` at 27.717
    expect(ataxia_prioSlot()).toBe("paralysis")
    local why
    for _, d in ipairs(decisions) do if d.text:find("curing|paralysis first|LEAVE", 1, true) then why = d end end
    expect(why ~= nil and why.text:find("the slot held asthma", 1, true) ~= nil).toBeTrue()
  end)

  it("the same rows with the advice off: no LEAVE, and the asthma order stays, as it was", function()
    fresh()
    replay("13:40:26.023", "13:40:27.750", { start = function() ataxia.settings.fightAdvice = { on = false } end })
    expect(ataxiaTemp.fightState.state).toBe("CALM")
    expect(orders(secs("13:40:26.100"), secs("13:40:27.750"))).toBe("asthma asthma")
    expect(ataxia_prioSlot()).toBe("asthma")
  end)
end)

local function prelock(theirs, ...)
  fresh(theirs)
  for _, a in ipairs({ ... }) do ataxia.afflictions[a] = true; Algedonic.Stack_My_Affs(true, a) end
end
-- on: he struck us just now, so the real advisor (it runs on each affliction) holds the LEAVE for its six seconds.
local function leaveState(on)
  ataxiaTemp.fightState = { state = on and "LEAVE" or "CALM", since = now, hp = {}, who = {}, over = 0, lastHit = on and now or nil }
end

describe("the heartbeat while we must leave", function()
  it("asthma gives way, and so does slickness with both anorexia cures shut; with no LEAVE they stand", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(true)
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("paralysis")
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(false)
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("asthma")
    prelock("Infernal", "slickness", "anorexia", "impatience", "paralysis"); leaveState(true)
    ataxia_lockEscapes = function() return { smoke = false, focus = false, fitness = false } end
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("paralysis")
  end)

  it("an asthma order sent before the LEAVE is taken back by the next heartbeat too", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(false)
    ataxia_preLockEscalate()
    leaveState(true)
    advance(now + 1.6)
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("asthma paralysis")
  end)

  it("`pvpleave` that waits counts as well", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(false)
    ataxia_leaving = function() return true end
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("paralysis")
  end)

  it("not paralysed: asthma is ordered, and a paralysis that comes takes the slot at once", function()
    prelock("Infernal", "asthma", "slickness"); leaveState(false)
    ataxia_preLockEscalate()
    leaveState(true)
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    expect(orders(0, 1e9)).toBe("asthma")
    gain("paralysis")
    expect(orders(0, 1e9)).toBe("asthma paralysis")
  end)

  it("the rule ends with the LEAVE: a paralysis that comes after it leaves the asthma order alone", function()
    prelock("Infernal", "asthma", "slickness"); leaveState(true)
    ataxia_preLockEscalate()
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    leaveState(false)
    gain("paralysis")
    expect(orders(0, 1e9)).toBe("asthma")
  end)
end)

describe("a class handler that orders asthma over paralysis gives way too", function()
  -- Three more afflictions after the LEAVE, a heartbeat after each: the handler runs on every one.
  local function more()
    for _, a in ipairs({ "clumsiness", "dizziness", "sensitivity" }) do
      advance(now + 1.6)
      gain(a)
      ataxia_preLockEscalate()
    end
  end
  local function case(theirs, ...)
    prelock(theirs, ...); leaveState(false)
    expect(ataxia_facingClass()).toBe(theirs)
    ataxia_prioAff("asthma")
    leaveState(true)
    expect(ataxia_leaveParalysisFirst()).toBeTrue()
    more()
    expect(orders(0, 1e9)).toBe("asthma paralysis")
    expect(ataxia_prioSlot()).toBe("paralysis")
  end

  it("Occultist: the handler and the heartbeat's pick", function()
    case("Occultist", "asthma", "slickness", "impatience", "weariness", "paralysis")
  end)

  it("Apostate: asthma with manaleech", function()
    case("Apostate", "asthma", "manaleech", "paralysis")
  end)

  it("Occultist and Apostate with no LEAVE: asthma stands over paralysis, as it did", function()
    for _, c in ipairs({ { "Occultist", "asthma", "slickness", "impatience", "weariness", "paralysis" },
      { "Apostate", "asthma", "manaleech", "paralysis" } }) do
      prelock(unpack(c)); leaveState(false)
      more()
      expect(orders(0, 1e9):find("paralysis", 1, true)).toBeNil()
      expect(ataxia_prioSlot()).toBe("asthma")
    end
  end)

  it("Alchemist at six phlegmatic tempers: a paralysis that comes during the LEAVE takes the slot from his asthma order", function()
    for _, leave in ipairs({ true, false }) do
      prelock("Alchemist", "asthma"); ataxia.afflictions.temperedphlegmatic = 6; leaveState(leave)
      gain("dizziness")
      expect(orders(0, 1e9)).toBe("asthma")
      gain("paralysis")
      expect(orders(0, 1e9)).toBe(leave and "asthma paralysis" or "asthma")
    end
  end)
end)

describe("the press of `pvpleave`", function()
  it("one lock piece is left, so the heartbeat is silent: the press itself takes the slot back, once", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(false)
    ataxia_preLockEscalate()
    lose("slickness")
    expect(ataxiaLeave.press()).toBeTrue()
    expect(ataxia_leaving()).toBeTrue()
    expect(orders(0, 1e9)).toBe("asthma paralysis")
    ataxiaLeave.press()
    for _ = 1, 4 do advance(now + 1.6); ataxia_preLockEscalate() end
    expect(orders(0, 1e9)).toBe("asthma paralysis")
  end)

  it("a second press takes back what came between", function()
    prelock("Infernal", "asthma", "paralysis"); leaveState(false)
    ataxiaLeave.press()
    expect(orders(0, 1e9)).toBe("")
    ataxiaTemp.prioSlot = { aff = "asthma", ours = true }
    ataxiaLeave.press()
    expect(orders(0, 1e9)).toBe("paralysis")
  end)
end)

-- The server eats in the same millisecond in which anorexia goes (OURS, kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:4201 and :4209:
-- `-aff anorexia` at 19:50:16.574, `[Curing]: RIFTEAT AURUM` at 16.576), so the order must be there before.
describe("anorexia is up when the LEAVE begins", function()
  it("the press of `pvpleave` takes our asthma order back at once, and it stands when anorexia is cured", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(false)
    ataxia_preLockEscalate()
    gain("anorexia")
    expect(ataxia_prioSlot()).toBe("asthma")
    ataxiaLeave.press()
    expect(ataxia_prioSlot()).toBe("paralysis")
    lose("anorexia")
    expect(ataxia_prioSlot()).toBe("paralysis")
    for _ = 1, 3 do advance(now + 1.6); ataxia_preLockEscalate() end
    expect(orders(0, 1e9)).toBe("asthma paralysis")
  end)
end)

describe("what a LEAVE leaves alone", function()
  it("a Psion's asthma under an unweaving spirit of two: only a smoke stops the FLURRY", function()
    prelock("Psion", "asthma", "slickness", "paralysis"); ataxia.afflictions.unweavingspirit = 2; leaveState(true)
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("asthma")
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    prelock("Psion", "asthma", "slickness", "paralysis"); ataxia.afflictions.unweavingspirit = 1; leaveState(true)
    ataxia_preLockEscalate()
    expect(orders(0, 1e9)).toBe("paralysis")
  end)

  it("a slot that is not our asthma or slickness, an order that the player typed, and a slot for anorexia itself", function()
    prelock("Infernal", "asthma", "slickness", "paralysis", "impatience"); leaveState(true)
    ataxia_prioAff("impatience")
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(true)
    gameLine("Now prioritising the asthma affliction.") -- nothing of ours was sent
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    prelock("Infernal", "asthma", "anorexia", "paralysis"); leaveState(false)
    ataxia_prioAff("anorexia") -- a salve or a focus: it opens the mouth
    leaveState(true)
    expect(ataxia_leaveParalysisFirst()).toBeFalse()
    expect(orders(0, 1e9)).toBe("anorexia")
  end)

  it("our death ends the LEAVE: the heartbeat's own choice is back", function()
    prelock("Infernal", "asthma", "slickness", "paralysis"); leaveState(true)
    ataxiaFightState.onDeath()
    expect(ataxia_mustLeave()).toBeFalse()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load, io.exists, table.contains = tableSave, tableLoad, ioExists, tableContains
if not ok then error(err, 0) end
