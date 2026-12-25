-- test_hit_and_run_2026_12_01.lua -- hit and run where the denizens hit hard (mnemosyne/009,
-- S._maybeHitRun; the danger level's hook in basher/001).
--
-- User, 2026-12-01: "Starting around level 30 (wades), the denizens start hitting very hard depending
-- on your boons, when we see that it is better to do hit and run tactics. Hit, run, heal quickly, go
-- back in hit, run, heal. Time for one sip and go back in." The bar: "I mean 4K a hit here", on the
-- user's screenshot (2026-12-01, Leviticus, Magi; to be filed under kb/raw/live/ by the parent session):
--   As a lesser fire elemental flares brightly, the area is blanketed with a thick cloud of ash and
--   smoke, making it hard to breathe and causing your eyes to water.
--   Health lost: 2364 (fire).
--   Health lost: 2631 (asphyxiation).
--   11:44:37:504 [4263] [100] |(632219|73%)|[ [ hal AST burning (1) ]]
-- One attack of 4995 that left us at 4263 health.
--
-- REAL code: ataxia/003, basher/001, 002, 003 (bash stats), 017, mnemosyne/009, 018; the `Health lost:`
-- lines through the REAL trigger 351, the sip line through the REAL trigger balances/002 ("The elixir
-- heals and soothes you.", ours: kb/raw/logs/ours/2026-11-03_081009_Froedine.log:3372). One shared
-- Lua state: every global is restored at the end.
ataxia_isMaintainer = function() return true end -- the maintainer's items (misc_scripts/038); the runner puts it back

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local HEALTH = TRIG .. "351_Health_Lost_By_Type.lua"
local SIP = TRIG .. "balances/002_Sip_Used.lua"
local SIP_LINE = "The elixir heals and soothes you."

local clock = 70000
getEpoch = function() return clock end

local echoes, sent, rows = {}, {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
send = function(c) sent[#sent + 1] = tostring(c) end
local timers = 0
tempTimer = function() timers = timers + 1; return timers end
killTimer = function() end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
-- The decision log is on (S._why records), with no frame open; any other field is a no-op.
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })

gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = { hp = 9400, maxhp = 9400, bal = "1", eq = "1" },
                  Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = 9400, maxhp = 9400, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp = {}
bashStats = {}
target = nil

local cfg = { swarm = { enabled = true, threshold = 3 } }
local MAP = {
  current = 200, rooms = {},
  OFFSETS = { north = {0,1}, south = {0,-1}, east = {1,0}, west = {-1,0} },
  OPPOSITE = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up" },
}
local LONG = { n = "north", s = "south", e = "east", w = "west", u = "up", d = "down" }
local SHORT = {}
for s, l in pairs(LONG) do SHORT[l] = s end
function MAP.normDir(d) return LONG[d] or (SHORT[d] and d) or nil end
function MAP.shortDir(d) return SHORT[d] or d end
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
local armed = {}
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 30 },
  explore = { on = true, fromRoom = 100, fromDir = "n", lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() return nil end,
  _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end,
  _denizenCount = count,
  _scheduleTick = function() end,
  _tacticalArm = function(dir, timeout) armed[#armed + 1] = { dir = dir, timeout = timeout } end,
  _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end,
  roomIsLava = function(k) return k ~= nil and ataxia.mnemosyne.explore.lavaRooms[k] == true end,
  edgeIsLava = function(num, dir)
    local nd = MAP.normDir(dir)
    local r = MAP.rooms[num]
    local dest = nd and r and r.exits and r.exits[nd]
    return type(dest) == "number" and ataxia.mnemosyne.explore.lavaRooms[dest] == true
  end,
}

local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "basher/002_Class_Bashing.lua")
load(SCR .. "basher/003_Bash_Stats_Functions.lua")
load(SCR .. "basher/005_Falcon_Cooldowns.lua")
load(SCR .. "basher/011_Battlerage_Ready_Lines.lua")
load(SCR .. "basher/017_Magi_Reflection.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/018_Magi_Kite.lua")
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
local SWARM_LOAD_H = ataxiaTemp.mnemSwarmLoadH -- kept: world() makes a new ataxiaTemp
function ataxiaBasher_assembleBattlerage() return "" end
ataxiaBasher_magiStormPrep = function() end
ataxiaBasher_magiShouldBloodboil = function() return false end
ataxiaBasher_validTargets = function() return 0 end

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function sentHas(part)
  for _, c in ipairs(sent) do if has(c, part) then return true end end
  return false
end
local function echoed(part)
  for _, e in ipairs(echoes) do if has(e, part) then return true end end
  return false
end
local function row(sys, act, part)
  for _, r in ipairs(rows) do
    if r.sys == sys and (act == nil or r.act == act) and (part == nil or has(r.why, part)) then return r end
  end
  return nil
end

-- Our health, raw, against a 9,400 maximum (OURS: the Tsol'dasi death, as test_tsoldasi_death reads it).
local function setRaw(hp)
  ataxia.vitals.hp, ataxia.vitals.maxhp = hp, 9400
  ataxia.vitals.hpp = math.floor(hp * 100 / 9400)
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = hp, 9400
end
-- One game line through the real trigger 351.
local function healthLost(text)
  local n, t = text:match("^Health lost: (%d+) %(([^)]+)%)%.?$")
  assert(n, "not a Health lost line: " .. text)
  matches, line = { text, n, t }, text
  dofile(HEALTH)
end
-- The screenshot's attack: the two lines of one flare (one packet: the same clock).
local function flare()
  healthLost("Health lost: 2364 (fire).")
  healthLost("Health lost: 2631 (asphyxiation).")
end
-- The sip line through the real trigger balances/002.
-- (No basher target next door: the trigger's bash-window echo is not this test's.)
local function sip()
  local t = target
  target = nil
  matches, line = { SIP_LINE }, SIP_LINE
  dofile(SIP)
  target = t
end
local function at(room)
  MAP.current = room
  gmcp.Room.Info.num = room
end

-- The fight room 200 (one denizen unless `opts.n`), the cleared room 100 south of it (we came north).
local function world(opts)
  opts = opts or {}
  clock = clock + 1000 -- every test far from the last one's samples
  if K.active() then K.stop("fixture") end
  S.onRipple()
  sent, echoes, rows, armed = {}, {}, {}, {}
  -- denizenState: basher/008 (loaded by an earlier test file in the shared Lua state) indexes it from
  -- the target pick; the live package creates it at load and never replaces ataxiaTemp.
  ataxiaTemp = { denizenState = {} }
  bashStats = {}
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  S._lastEmergencyAt, S._lastDisengageAt, S._lastPanicAt, S._dyingFastAt, S._leftAt = nil, nil, nil, nil, nil
  S.state = "idle"
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  -- hitRunRate = 0: this file tests the big-hit rule alone. The room rate (2026-12-04: 30% of our health
  -- in 6 s) would start the cycle on every flare here (4995 of 9400 = 53%); test_wade_map_escape_2026_12_04
  -- tests it.
  cfg.swarm = { enabled = true, threshold = 3, hitRunRate = 0 }
  if opts.from then cfg.swarm.hitRunFrom = opts.from end
  if opts.off then cfg.swarm.hitRun = false end
  MAP.rooms = {
    [100] = { visited = opts.unexplored ~= true, exits = { north = 200 } },
    [200] = { visited = true, exits = { south = 100 } },
  }
  at(200)
  M.run.ripple, M.run.lives, M._heldBoons = opts.ripple or 30, nil, nil
  M.explore.on, M.explore.moving, M.explore.settling = true, nil, nil
  M.explore.fromRoom, M.explore.fromDir = 100, "n"
  M.explore.lavaRooms = {}
  gmcp.Room.Info.area = ""
  gmcp.Room.Info.details = { "indoors" }
  gmcp.Char.Status.class = opts.class or "Runewarden"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
  ataxia.afflictions, ataxia.defences = {}, {}
  mnemRollHide, mnemTerrorSkies, mnemDeluge, magiHotSprings = false, false, nil, nil
  mnemMaklaksPromise = nil
  S.pursuedAt, S.wallRaised, S.icyRooms, M.run.boss = nil, {}, {}, nil
  S.grounded, S.flying, S.flightConfirmed = nil, nil, nil
  ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
  for i = 2, (opts.n or 1) do ataxia.denizensHere[tostring(9000 + i)] = "a lesser fire elemental" end
  target = 9001
  setRaw(opts.hp or 9400)
end

local ok, err = pcall(function()

-- 2026-12-21: rooms of 1 and 2 in the shadow record (S._standShadow, `small`): a row, nothing done.
describe("the stand rule in shadow for a room of 1 or 2", function()
  local function small()
    local t = {}
    for _, r in ipairs(rows) do if r.sys == "swarm" and r.act:find("^small room: ") then t[#t + 1] = r end end
    return t
  end
  local function old()
    return row("swarm", "would stand") or row("swarm", "would not stand") or row("swarm", "stand unknown")
  end
  local function start(opts)
    world(opts)
    for i = 1, 5 do MAP.rooms[300 + i] = { visited = true, exits = {} } end
    M.run.lives = opts and opts.lives or 3
    gmcp.IRE = { Target = { Info = { id = "9001", hpperc = "62%" } } }
    flare()
    setRaw(8000)
    S.onVitals()
  end
  it("the big hit starts the cycle: one row, with the target's health; the count's own rows stay out of it", function()
    start()
    expect(S.state).toBe("pulling")
    local t = small()
    expect(#t).toBe(1)
    expect(has(t[1].why, "SHADOW 1-2, nothing done (the big hit): 1 here at wade 30, the target at 62%")).toBe(true)
    expect(old()).toBeNil()
    S.state, S._hitRun = "idle", nil -- the same visit, a second cycle
    S.onVitals()
    expect(#small()).toBe(1)
  end)
  it("each blow known: the verdict and its margin; the room rate names itself", function()
    local kb = K.knownBlow
    K.knownBlow = function() return 500, 30 end
    start()
    local r = small()[1]
    world()
    for i = 1, 5 do MAP.rooms[300 + i] = { visited = true, exits = {} } end
    M.run.lives = 3
    M.run.ripple = 25 -- under the big hit's wade: only the room rate can start it
    cfg.swarm.hitRunRate = 30
    flare()
    setRaw(8000)
    S.onVitals()
    K.knownBlow = kb
    expect(r.act).toBe("small room: stand")
    expect(has(r.why, "margin ")).toBe(true)
    expect(#small()).toBe(1)
    expect(has(small()[1].why, "(the room rate): 1 here at wade 25, the target at 62%")).toBe(true)
  end)
  it("v4.7.847: the study's own limits are notes, the verdict stands, and the row names why the live rule did not stay", function()
    local kb, perm = K.knownBlow, M.runPermanentAffs
    K.knownBlow = function() return 500, 45 end
    M.runPermanentAffs = function() return { nausea = true } end
    start({ ripple = 45, lives = 1 })
    local r, n = small()[1], #small()
    K.knownBlow = nil -- the blow is not known: that stays unknown, with its notes
    start({ ripple = 45, lives = 1 })
    local u = small()[1]
    K.knownBlow, M.runPermanentAffs = kb, perm
    expect(n).toBe(1)
    expect(r.act).toBe("small room: stand")
    expect(has(r.why, "; the stay rule: our last life; with wade 45 is 40 or more, our last life, a permanent affliction -- margin ")).toBe(true)
    expect(u.act).toBe("small room: unknown")
    expect(has(u.why, "with wade 45 is 40 or more, our last life, a permanent affliction -- ")).toBe(true)
    expect(has(u.why, "blows are not known by their own")).toBe(true)
  end)
  it("nothing is sent for it, and a fault in it does not stop the way out", function()
    local shadow = S._standShadow
    start({ n = 2 })
    local with = table.concat(sent, "|")
    expect(#small()).toBe(1)
    S._standShadow = function() error("a fault in the record") end
    local okS = pcall(start, { n = 2 })
    local state = S.state
    S._standShadow = shadow
    expect(okS).toBe(true)
    expect(state).toBe("pulling")
    expect(table.concat(sent, "|")).toBe(with)
  end)
  it("no small row under wade 20, for 3 here, nor for the player's press", function()
    start({ ripple = 15, from = 10 })
    expect(S.state).toBe("pulling")
    expect(#small()).toBe(0)
    start({ n = 3 })
    expect(#small()).toBe(0)
    world()
    S.hitRunToggle()
    S.onVitals()
    expect(#small()).toBe(0)
    ataxiaTemp.mnemHitRunForce = nil
    gmcp.IRE = nil
  end)
end)

describe("hit and run: when it starts", function()
  it("replays the screenshot: one flare of 4995 into 4263 at wade 30 -- out first, no hit (the next one kills)", function()
    world()
    flare()
    setRaw(4263)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._hitRun ~= nil).toBe(true)
    expect(S._hitRun.big).toBe(4995)
    expect(ataxiaTemp.swarmPullDir).toBeNil()        -- no hit rides a round
    expect(sentHas("cq all")).toBe(true)
    expect(sentHas("setalias lvmove stand/s")).toBe(true)
    expect(ataxiaTemp.escapeMode).toBe(true)        -- attacks held until we are out
    expect(row("swarm", "hit and run", "one attack here took 4995") ~= nil).toBe(true)
    expect(row("swarm", "hit and run", "out first, no hit") ~= nil).toBe(true)
  end)

  it("a hard hit we can take twice, no alarm: the next round carries the hit, then the step out", function()
    world()
    flare()
    clock = clock + 10                               -- the 5 s rate window is past: no DYING FAST
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(ataxiaTemp.swarmPullDir).toBe("s")
    local cmd = S.decorate("attack", ";")
    expect(cmd).toBe("attack;queue addclear free lvmove")
    expect(sentHas("setalias lvmove stand/s")).toBe(true)
    expect(row("swarm", "hit and run", "hit once and step out") ~= nil).toBe(true)
  end)

  it("no alarm, but the next flare kills (4995 against 4500): out first, no hit, LETHAL said", function()
    world()
    flare()
    clock = clock + 10                               -- the rate window is past: no DYING FAST
    setRaw(4500)                                     -- 47%: above the escape line
    expect(ataxiaBasher_isDamageRateExtreme()).toBe(false)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(ataxiaTemp.swarmPullDir).toBeNil()
    expect(row("swarm", "hit and run", "LETHAL") ~= nil).toBe(true)
  end)

  it("below the wade: nothing changes (wade 29, the default bar 30)", function()
    world({ ripple = 29 })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(row("swarm", "hit and run") == nil).toBe(true)
  end)

  it("the wade is a setting: from 29, wade 29 starts it", function()
    world({ ripple = 29, from = 29 })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("pulling")
  end)

  it("hits that are not hard: one attack of 3500 at wade 30 changes nothing", function()
    world()
    healthLost("Health lost: 2000 (fire).")
    healthLost("Health lost: 1500 (asphyxiation).")
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
  end)

  it("two separate attacks of 2500 are not one hard hit (the sum is per attack)", function()
    world()
    healthLost("Health lost: 2500 (fire).")
    clock = clock + 1
    healthLost("Health lost: 2500 (fire).")
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
  end)

  it("switched off: nothing", function()
    world({ off = true })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
  end)

  it("at the escape line it is the ladder's, not the cycle's", function()
    world()
    flare()
    clock = clock + 10
    setRaw(3000)                                     -- 31%
    expect(S._maybeHitRun(31)).toBe(false)
    expect(S.hitRunOwnsAlarm(31)).toBe(false)
    expect(row("swarm", "hold", "the escape ladder owns it") ~= nil).toBe(true)
  end)
end)

describe("hit and run: the cycle", function()
  local function startAndLand(hp)
    world()
    flare()
    clock = clock + 10
    setRaw(hp or 9000)
    S.onVitals()
    S.decorate("attack", ";")
    at(100)
    ataxia.denizensHere = {}
    S.onTick()                                       -- pulling -> funnel
    expect(S.state).toBe("funnel")
  end

  it("one sip next door, then straight back in -- not 85% and cured", function()
    startAndLand()
    setRaw(5000)                                     -- 53%
    clock = clock + 2.5                              -- the follow window is over, no heal yet
    S.onTick()
    expect(S.state).toBe("funnel")                   -- waits for one heal
    expect(echoed("waiting for one heal")).toBe(true)
    clock = clock + 0.5
    sip()                                            -- "The elixir heals and soothes you."
    setRaw(6100)                                     -- 64%: far below 85
    sent = {}
    S.onTick()
    expect(S.state).toBe("reenter")
    expect(sentHas("setalias lvmove stand/n")).toBe(true) -- a walk, no wall on the door (S._reentryWalks, 2026-12-21)
    expect(row("swarm", "back in", "one health sip") ~= nil).toBe(true)
    at(200)
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
    S.onTick()                                       -- back in: the cycle ends, the assess starts the next
    expect(S.state).toBe("pulling")
    expect(ataxiaTemp.swarmPullDir).toBe("s")
  end)

  -- 2026-12-22 17:33:34 (OURS): the hit killed the last fire wyrm, the step out behind it went, and we waited 4.6 s for a heal at 99%, went
  -- back in to hit nobody, and did it once more: 13.5 s.
  local function emptied(hp)
    world()
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    S.decorate("attack", ";")
    ataxia.denizensHere = {}
    S.onVitals()                                     -- the prompt behind the kill, still in there
    at(100)
    setRaw(hp)
    S.onTick()                                       -- pulling -> funnel
    expect(S.state).toBe("funnel")
    expect(S._hitRunEmptied()).toBe(true)
    sent = {}
    clock = clock + 0.2
    return S.onTick()
  end
  local function wentIn() return sentHas("stand/n") or row("swarm", "back in") ~= nil or row("swarm", "walk") ~= nil end

  it("our hit killed the last one in there: no wait, no way back in, the sweep has the tick", function()
    expect(emptied(9000)).toBe(false)
    expect(S.state).toBe("idle"); expect(S._hitRun).toBeNil()
    expect(row("swarm", "go on", "the room is empty") ~= nil).toBe(true)
    expect(wentIn()).toBe(false); expect(sentHas("cq all")).toBe(false)
  end)

  it("and the retreat is ours again: a crowd in the next room gets its own hit and run, and did not follow us", function()
    emptied(9000)
    expect(S._retreatSpent()).toBe(false); expect(S._retreat).toBeNil()
    clock = clock + 2
    at(300)
    ataxia.denizensHere = { [31] = "a fire wyrm", [32] = "a fire wyrm", [33] = "a fire wyrm", [34] = "a fire wyrm" }
    S.onVitals()
    expect((S._pursued())).toBe(false)
    expect(row("swarm", "fight here")).toBeNil()
  end)

  it("the same at 53%: it heals next door to 85% first, then the sweep with its retreat, not the empty room", function()
    expect(emptied(5000)).toBe(true)
    expect(S.state).toBe("recovering"); expect(S._hitRun).toBeNil()
    clock = clock + 1
    sip(); setRaw(6100)
    expect(S.onTick()).toBe(true)                    -- 64%: not yet
    clock = clock + 1
    setRaw(9000)
    S.onTick(); S.onTick()
    expect(S.state).toBe("idle"); expect(S._retreatSpent()).toBe(false); expect(wentIn()).toBe(false)
  end)

  it("a nightmare that formed in there, or an empty room next door, is no emptied room", function()
    startAndLand()
    S._hitRun.count, S._hitRun.kinds = 0, {}
    expect(S._hitRunEmptied()).toBe(true)
    S._hitRun.count = 1
    expect(S._hitRunEmptied()).toBe(false)
    S._hitRun.count, S._hitRun.kinds = 0, { "a manifested nightmare" }
    expect(S._hitRunEmptied()).toBe(false)
    startAndLand()                                   -- next door is empty, the room in there was not
    expect(S._hitRunEmptied()).toBe(false)
  end)

  it("no sip comes: one sip clock (4.4 s) is the heal", function()
    startAndLand()
    setRaw(7000)                                     -- 74%: the ordinary bar (85%) would heal on
    clock = clock + 4.5
    S.onTick()
    expect(S.state).toBe("reenter")
    expect(row("swarm", "back in", "one sip clock") ~= nil).toBe(true)
  end)

  it("after the sip one blow would still kill: wait, then the ordinary recovery decides", function()
    startAndLand()
    clock = clock + 2.5
    sip()
    setRaw(4500)                                     -- below the 4995 attack
    S.onTick()
    expect(S.state).toBe("funnel")
    expect(echoed("one blow would kill")).toBe(true)
    clock = clock + 12                               -- HIT_RUN_WAIT_MAX
    S.onTick()
    expect(S.state).toBe("recovering")
    expect(S._hitRun).toBeNil()
    expect(row("swarm", "hold", "hit and run ends here") ~= nil).toBe(true)
  end)

  it("at the escape line next door: the ordinary recovery at once", function()
    startAndLand()
    setRaw(3000)
    clock = clock + 2.5
    S.onTick()
    expect(S.state).toBe("recovering")
    expect(row("swarm", "hold", "the escape ladder owns it") ~= nil).toBe(true)
  end)

  it("a Hot Springs heal counts as the one heal", function()
    startAndLand()
    setRaw(7000)
    clock = clock + 2.5
    ataxiaTemp.hotSpringsHealAt = clock
    S.onTick()
    expect(S.state).toBe("reenter")
    expect(row("swarm", "back in", "one Hot Springs heal") ~= nil).toBe(true)
  end)

  it("a new ripple drops the cycle", function()
    startAndLand()
    S.onRipple()
    expect(S._hitRun).toBeNil()
    expect(S.state).toBe("idle")
  end)
end)

describe("hit and run: the one-retreat latch and the refusals", function()
  it("the one retreat already spent: it steps out anyway, says so, and the exemption lives only for that start", function()
    world()
    flare()
    clock = clock + 10
    setRaw(9000)
    S.retreatSpentAt = clock - 1
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(echoed("stepping out although we already left one room (hit and run")).toBe(true)
    expect(S._hitRunLeaving).toBeNil()
    S.reset("test")
    S.retreatSpentAt = clock
    expect(S._retreatBlock("s")).toBe("we already left one room -- what is in this one we kill")
  end)

  it("Prey: no step out, and it says why", function()
    world()
    M.runHasAffix = function(n) return n == "Prey" end
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    M.runHasAffix = function() return false end
    expect(S.state).toBe("idle")
    expect(echoed("NOT stepping out: Prey")).toBe(true)
  end)

  it("bound: no step out, and it says why", function()
    world()
    ataxia.afflictions.webbed = true
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoed("NOT stepping out: bound")).toBe(true)
  end)

  it("the room behind us was never cleared: no step out into it", function()
    world({ unexplored = true })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoed("not a room we cleared")).toBe(true)
  end)

  it("the room behind us is lava: no way back, said", function()
    world()
    M.explore.lavaRooms[100] = true
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoed("no validated way back")).toBe(true)
  end)

  it("the Magi kite running owns the room: the cycle does not start", function()
    world({ class = "Magi" })
    flare()
    clock = clock + 10
    setRaw(9000)
    ataxiaTemp.magiKite = { phase = "cast", fight = 200, cycles = 0, follows = 0, misses = 0 }
    expect(S._maybeHitRun(95)).toBe(false)
    ataxiaTemp.magiKite = nil
    expect(row("swarm", "hold", "the Magi kite owns the room") ~= nil).toBe(true)
  end)
end)

describe("hit and run: the dying-fast alarm is the cycle's above the escape line", function()
  it("the danger level: the flare trips DYING FAST at 4263 -- the cycle steps out, not the disengage", function()
    world()
    flare()
    setRaw(4263)
    expect(ataxiaBasher_isDamageRateExtreme()).toBe(true)
    local lvl, why = ataxiaBasher_dangerLevel()
    expect(lvl).toBe("wait")
    expect(has(why, "the hit and run steps out first")).toBe(true)
    expect(S._hitRun ~= nil).toBe(true)
    expect(row("swarm", "disengage") == nil).toBe(true)
  end)

  it("one 4995 attack at full health still trips the watchdog (why the cycle must own it)", function()
    world()
    flare()
    setRaw(9400) -- 4995 / 3 s = 1665 a second; 9400 / 1665 = 5.6 s, under the 6 s dangerTTL
    expect(ataxiaBasher_isDamageRateExtreme()).toBe(true)
  end)

  it("below the wade the same alarm is the disengage's, as before", function()
    world({ ripple = 29 })
    flare()
    setRaw(4263)
    local lvl = ataxiaBasher_dangerLevel()
    expect(lvl).toBe("wait")
    expect(S._hitRun).toBeNil()
    expect(row("swarm", "disengage") ~= nil).toBe(true)
  end)

  it("the alarm on the prompt (S.onVitals): the cycle, not the ladder's retreat", function()
    world()
    flare()
    setRaw(6000)                                     -- 63%: one more flare does not kill
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._hitRun ~= nil).toBe(true)
    expect(ataxiaTemp.swarmPullDir).toBeNil()        -- dying fast: out first
    expect(row("swarm", "hit and run", "DYING FAST") ~= nil).toBe(true)
  end)

  it("DYING FAST after the hit went: the cycle keeps stepping out; no ladder reset, no 85% retreat", function()
    world()
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    S.decorate("attack", ";")                        -- the hit and the step out are queued
    flare()                                          -- the elemental answers before we are out
    setRaw(5500)
    sent = {}
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._hitRun ~= nil).toBe(true)
    expect(sentHas("cq all")).toBe(false)            -- the queued step is not flushed
    expect(row("swarm", "disengage") == nil).toBe(true)
    expect(row("swarm", "hold", "already stepping out") ~= nil).toBe(true)
  end)

  it("DYING FAST while the cycle's hit is still armed: the hit is dropped, out first", function()
    world()
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(ataxiaTemp.swarmPullDir).toBe("s")
    flare()                                          -- another flare before our round went
    setRaw(5000)
    local owns = S.hitRunOwnsAlarm(53)
    expect(owns).toBe(true)
    expect(ataxiaTemp.swarmPullDir).toBeNil()
    expect(sentHas("setalias lvmove stand/s")).toBe(true)
  end)
end)

describe("hit and run: the Magi's hit is the pull's hit", function()
  it("two denizens: the staffcast rides the round, then the step out", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    expect(S.state).toBe("pulling")
    sent = {}
    ataxiaBasher_assembleAttack()
    local last = sent[#sent] or ""
    expect(has(last, "staff cast horripilation")).toBe(true)
    expect(has(last, "queue addclear free lvmove")).toBe(true)
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- The user's second word on it, 2026-12-01: "Denizens can follow us out, but if we have specific
-- boons it will work out well. Roll Hide, Maklak's Promise, etc. Our hit lands first if you queue it
-- like this, go directional;hit;go back out. However we have to monitor the go back out because we
-- might get paralysed, entangled, etc. So we may have to keep trying to go out. Try reflections and
-- stand, but if we are taking too much damage (they attack faster than our reflections) you can also
-- try activate bloodshield (any class it is a talisman we have)."
-- ---------------------------------------------------------------------------------------------

-- A hard hit taken a while ago (no DYING FAST), health we can spend: the cycle starts on the prompt.
local function hardRoom(opts)
  world(opts)
  flare()
  clock = clock + 10
  setRaw(9000)
end

-- The maintainer, 2026-12-22: "We need to walk out to get them to follow ... if we are trying to funnel, then walk out, else if we are
-- trying to escape then tumble or whatever we have the boon for" (S._outTumbles, S.onShed; trigger mnemosyne/162).
describe("Roll Hide: a pull walks out, an escape tumbles (v4.7.814)", function()
  local SHED = "Your inelegant departure sends your pursuers reeling in confusion."
  local function shed() matches, line = { SHED }, SHED; dofile(TRIG .. "mnemosyne/162_Roll_Hide_Shed.lua") end
  local function hit(n) healthLost("Health lost: " .. n .. " (fire).") end
  -- A hit and run for a hard hit (the bar at 1000 here), 9400 health at the most.
  local function hard(big, hp)
    world(); cfg.swarm.hitRunHit = 1000
    mnemRollHide = true
    hit(big); setRaw(hp or 9400)
    S.onVitals()
    expect(S.state).toBe("pulling"); expect(S._hitRun ~= nil).toBe(true)
  end
  local function out() sent = {}; S.decorate("attack", ";", "kill 9001") end

  it("a Monk's round that only adopts a form is no hit to carry back in", function()
    hard(1500); S.decorate("attack", ";", ";adopt rain form;")
    expect(S._hitRun.hit).toBeNil()
    hard(1500); S.decorate("attack", ";", "combo 9001 jab kick")
    expect(S._hitRun.hit).toBe("combo 9001 jab kick")
  end)
  it("indoors a pull walls the door and leaps it; when it must get away it tumbles and raises no wall", function()
    world({ n = 3, off = true }); mnemRollHide = true
    S.onTick(); out()
    expect(sentHas("point ")).toBe(true); expect(sentHas("leap s")).toBe(true); expect(sentHas("tumble")).toBe(false)
    expect(row("swarm", "wall and leap out", "fight them next door") ~= nil).toBe(true)
    world({ n = 3, off = true }); mnemRollHide = true
    S.onTick(); expect(S.mode).toBe("wall"); S._dyingFastAt = clock; out()
    expect(sentHas("tumble s")).toBe(true); expect(sentHas("point ")).toBe(false)
    expect(S.wallRaised[200]).toBeNil(); expect(S.mode).toBe("pull")
    world({ n = 3, off = true }); mnemRollHide = true; S.wallRaised = { [200] = "south" }
    S.onTick(); S._dyingFastAt = clock; out()          -- our wall stands there: a leap sheds nobody, a tumble goes through
    expect(sentHas("tumble s")).toBe(true); expect(S.mode).toBe("wall")
    world({ n = 3, off = true }); mnemRollHide = true; mnemMaklaksPromise = true; S.wallRaised = { [200] = "south" }
    S.onTick(); S._dyingFastAt = clock; out()          -- Maklak's Promise: that wall holds them
    expect(sentHas("leap s")).toBe(true); expect(sentHas("tumble")).toBe(false)
    world({ n = 3, off = true }); mnemRollHide = true; mnemMaklaksPromise = true; S.wallRaised = { [200] = "east" }
    expect(S._beginEscape("test")).toBe(true); expect(sentHas("tumble s")).toBe(true) -- that wall is on another door
    mnemMaklaksPromise = nil
    world({ n = 3, off = true }); mnemRollHide = true; S.wallRaised = { [200] = "south" }
    expect(S._beginEscape("test")).toBe(true); expect(sentHas("tumble s")).toBe(true)
    mnemMaklaksPromise = nil
  end)
  it("they came through our wall: the tumble is still ours", function()
    world({ n = 3, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
    S.onTick(); out(); S.onVitals(); clock = clock + 1; at(100); S.onTick(); clock = clock + 2; S.onTick()
    setRaw(2350); expect(S.panicTumbleReady(25)).toBe("n")
    expect(S._retreatBlock("n")).toBeNil()
  end)
  it("a pull of three through an open door walks, and the row says why", function()
    world({ n = 3, off = true }); mnemRollHide = true; cfg.swarm.icewall = false
    S.onTick(); expect(S.state).toBe("pulling"); expect(S._hitRun).toBeNil()
    out()
    expect(sentHas("setalias lvmove stand/s")).toBe(true); expect(sentHas("tumble")).toBe(false)
    expect(row("swarm", "walk out", "fight them next door") ~= nil).toBe(true)
  end)
  it("a pull whose next round reaches the escape line tumbles", function()
    world({ n = 3, off = true }); mnemRollHide = true
    hit(2100); S.onTick(); out()                     -- 3 x 2100 of 9400: 32% left, the line is 35
    expect(sentHas("setalias lvmove stand/tumble s")).toBe(true)
    expect(row("swarm", "tumble out", "1 round(s) of the 3") ~= nil).toBe(true)
  end)
  it("a hit and run walks while two rounds leave us above the escape line, and tumbles when they do not", function()
    hard(1500); expect(echoed("no tumble, so they can come")).toBe(true)
    out(); expect(sentHas("setalias lvmove stand/s")).toBe(true); expect(sentHas("tumble")).toBe(false)
    hard(3200); expect(echoed("Roll Hide sheds them")).toBe(true)
    out(); expect(sentHas("setalias lvmove stand/tumble s")).toBe(true)
  end)
  -- ONE MORE SWING BEFORE THE TUMBLE (v4.7.849, S._againNow). The real "Balance used" trigger gives the hit's price; `fire` is its timer.
  local fire, fireAt
  local function used(sec) matches = { "Balance used: " .. sec .. "s.", tostring(sec) }; dofile(TRIG .. "825_Balance_Used.lua") end
  -- In the room, the hit is out, the tumble waits for the balance; `big` is the blow that we know of each denizen in here.
  local function hitOut(o)
    o = o or {}
    fire, fireAt = nil, nil
    world({ n = o.n }); cfg.swarm.hitRunHit = 1000
    mnemRollHide, M.run.lives = true, 5
    M._heldBoons = function() return o.acrobat ~= false and { Acrobat = true } or {} end
    for id in pairs(ataxia.denizensHere) do healthLost("Health lost: " .. (o.big or 3200) .. " (fire).") clock = clock + 1 end
    clock = clock + 7
    setRaw(9400); S.onVitals()
    expect(S.state).toBe("pulling")
    S.decorate("attack", ";", "kill 9001")
    expect(S._moveWatch.verb == "tumble").toBe(not o.walks)
    gmcp.Char.Vitals.bal = "0"
    local realTimer = tempTimer
    tempTimer = function(sec, f) if type(f) == "function" and sec < 0.76 and sec > 0.26 then fire, fireAt = f, sec end return realTimer() end
    clock = clock + 0.1
    used(o.sec or 1.1)
    tempTimer = realTimer
    setRaw(o.hp or 9000)
    if o.set then o.set() end
    sent, rows, echoes = {}, {}, {}
    clock = clock + 0.6
    if fire then fire() end
    return sentHas("setalias lvmove stand/kill 9001/stand/tumble s")
  end
  local function why() for _, r in ipairs(rows) do if r.act == "hold" and has(r.why, "no second hit: ") then return r.why end end return "no row" end

  it("the opening blows left us well: one more swing goes in front of the tumble, before the balance is back", function()
    expect(hitOut()).toBe(true)
    expect(fireAt > 0.59 and fireAt < 0.61).toBe(true)
    local at = {}
    for i, c in ipairs(sent) do at[c:match("^%S+ %S+")] = i end
    expect(at["setalias lvmove"] < at["cq all"] and at["cq all"] < at["queue addclear"]).toBe(true)
    expect(sent[#sent]).toBe("queue addclear free lvmove")
    expect(row("swarm", "hit again", "one more swing, then the tumble s (95%; 1 in here, ~3200 a round: 1 round(s) leave 61%") ~= nil).toBe(true)
    expect(S.state).toBe("pulling"); expect(S._moveWatch.verb).toBe("tumble"); expect(S._moveWatch.sentAt).toBe(clock)
    expect(S._retreat.at).toBe(clock); expect(ataxiaTemp.swarmHold).toBe(true)
  end)
  it("asked again after each swing, three more at the most; the landing begins a new count", function()
    expect(hitOut()).toBe(true)
    for i = 2, 4 do
      S._moveWatch.ranAt = clock
      local realTimer = tempTimer
      tempTimer = function(sec, f) if type(f) == "function" and sec < 0.76 then fire = f end return realTimer() end
      clock = clock + 0.5; used(1.1); tempTimer = realTimer
      sent, rows = {}, {}; clock = clock + 0.6; fire()
      expect(sentHas("queue addclear free lvmove")).toBe(i < 4)
    end
    expect(why()).toContain("4 hits are enough for one way in")
    at(100); S.state = "pulling"; S._enterFunnel()
    expect(S._hitRun.again).toBeNil()
  end)
  it("what a further swing carried counts as used from the balance line of that swing, once", function()
    expect(hitOut()).toBe(true)
    local ran, real = {}, ataxiaBasher_hitRan
    ataxiaBasher_hitRan = function(stamps) ran[#ran + 1] = stamps end
    local stamps = { { "reapAt", 20 } }
    S._hitRun.againStamps = stamps
    local realTimer = tempTimer
    tempTimer = function() return 1 end
    used(1.1); used(1.1)
    tempTimer, ataxiaBasher_hitRan = realTimer, real
    expect(#ran).toBe(1); expect(ran[1]).toBe(stamps); expect(S._hitRun.againStamps).toBeNil()
  end)
  it("no second swing when we have to heal, when one round would reach the escape line, or when the way out is no tumble", function()
    expect(hitOut({ hp = 7400 })).toBe(false); expect(why()).toContain("78%, under 80%: we leave to heal"); expect(#sent).toBe(0)
    expect(hitOut({ hp = 7600, big = 4400 })).toBe(false); expect(why()).toContain("1 round(s) leave 34%")
    expect(hitOut({ big = 2100, walks = true })).toBe(false); expect(why()).toContain("the step out is no tumble that waits")
    expect(hitOut({ sec = 0.7 })).toBe(false); expect(fire).toBeNil() -- no time to look
    expect(hitOut({ sec = 4.2, set = function() ataxiaTemp.tumbleBal = nil end })).toBe(false) -- a slow hit: its timer is longer than this test's
  end)
  it("each reason to be careful keeps the one hit", function()
    local lock, dying, prey, deadly, lethal, bound, lava = S._lockStage, S.dyingFastRecent, M.runHasAffix, S._knownDeadly, S._lethalHit, S._bound, M.roomLava
    for _, c in ipairs({
      { "our last life", function() M.run.lives = 1 end }, { "our last life", function() M.run.lives = nil end },
      { "the boss", function() M.run.boss = "a lesser fire elemental" end },
      { "a lock", function() S._lockStage = function() return 1, "a lock" end end },
      { "dying fast", function() S.dyingFastRecent = function() return true end end },
      { "Prey", function() M.runHasAffix = function(a) return a == "Prey" or a == "Prey on the Weak" end end },
      { "about 200%", function() S._knownDeadly = function() return true, "about 200%" end end },
      { "one attack", function() S._lethalHit = function() return true, "one attack" end end },
      { "our health is not known", function() mnemBravado = true end },
      { "the player's ESCAPE", function() ataxiaTemp.mnemOut = { at = clock, ripple = M.run.ripple, room = 200 } end },
      { "an escape is under way", function() S._escaping = true end },
      { "the basher is off or paused", function() ataxiaBasher.paused = true end },
      { "the basher is off or paused", function() ataxiaBasher.enabled = false end },
      { "nobody is left", function() ataxia.denizensHere = {} end },
      { "a blow in there is not known", function() ataxia.denizensHere["9009"] = "a stone giant" end },
      { "the step goes now", function() gmcp.Char.Vitals.bal = "1" end },
      { "held (webbed)", function() S._bound = function() return true, "webbed" end end },
      { "held (paralysis)", function() ataxia.afflictions.paralysis = true end },
      { "held (stunned)", function() ataxia.afflictions.stun = true end },
      { "standing in lava", function() M.roomLava = function() return true end end },
      { "we leave with no hit", function() S._hitRun.outFirst = "DYING FAST" end },
      { "no hit was recorded", function() S._hitRun.hit = nil end },
      { "the step out is no tumble", function() S._moveWatch.lost = "a wall" end },
      { "the tumble costs 2.0 s", function() ataxiaTemp.tumbleBal = { sec = 2, acro = true, last = { 2, 2, 2 } } end },
    }) do
      local went, said, n = hitOut({ set = c[2] }), tostring(why()), #sent
      S._lockStage, S.dyingFastRecent, M.runHasAffix, S._knownDeadly, S._lethalHit, S._bound, M.roomLava = lock, dying, prey, deadly, lethal, bound, lava
      mnemBravado, M.run.boss = nil, nil
      ataxiaTemp.mnemOut, S._escaping, ataxiaBasher.paused, ataxiaBasher.enabled = nil, nil, nil, true
      expect(c[1] .. ": " .. tostring(went) .. " " .. n).toBe(c[1] .. ": false 0"); expect(said).toContain(c[1])
    end
    expect(hitOut({ set = function() cfg.swarm.hitRunAgain = 0 end })).toBe(false); expect(#rows).toBe(0) -- switched off: nothing, no row
    expect(hitOut({ set = function() at(100) end })).toBe(false); expect(#sent).toBe(0)
    expect(hitOut({ set = function() S._hitRun = { room = 200, hit = "kill 9001" } end })).toBe(false); expect(#sent).toBe(0) -- another cycle's timer
  end)
  it("without Acrobat the tumble's own 4 s count", function()
    expect(hitOut({ acrobat = false })).toBe(false); expect(why()).toContain("3 round(s) leave")
  end)
  it("the first swing killed its target: the second goes to the next one in here", function()
    hitOut({ n = 2, set = function() ataxia.denizensHere = { [9002] = "a lesser fire elemental" }; target = 9002; K.noteBlow("lesser fire elemental", 1600, "fire", clock); S._hitRunNoteRoom() end })
    expect(sentHas("setalias lvmove stand/kill 9002/stand/tumble s")).toBe(true)
    expect(S._hitRun.aim).toBe(9002)
  end)
  it("too late, the tumble had begun: the entry comes out of the queue again, and an entry that ran stays", function()
    expect(hitOut()).toBe(true)
    sent = {}; clock = clock + 0.4; S.onTumbleStart("s")
    expect(sentHas("cq all")).toBe(true); expect(S._hitRun.againAt).toBeNil()
    expect(hitOut()).toBe(true)                      -- the old step out has the same queue line: it says nothing about our entry
    sent = {}; clock = clock + 0.4; S.onMoveLine("[System]: Running queued free command: LVMOVE"); S.onTumbleStart("s")
    expect(sentHas("cq all")).toBe(true)
    expect(hitOut()).toBe(true)                      -- the swing's own balance line: it ran
    clock = clock + 0.5; used(1.1)
    sent = {}; clock = clock + 1; S.onTumbleStart("s")
    expect(sentHas("cq all")).toBe(false)
    expect(hitOut()).toBe(true)                      -- it ran, and the game did not see the target: no balance line
    clock = clock + 0.5; S.onTargetMissing()
    sent = {}; S.onTumbleStart("s")
    expect(sentHas("cq all")).toBe(false)
    S.reset("test")
  end)
  -- The review of v4.7.849.
  it("the balance line of the swing BEFORE our round starts no second swing: the game says that our round waits", function()
    local QUEUED = TRIG .. "001_QUEUE_COLOR_BALANCE.lua"
    local realHeld, realDel = ataxia_roundHeld, deleteFull
    ataxia_roundHeld, deleteFull = function() end, function() end
    local function waits(what) matches = { what .. " was added to your balance queue.", what }; dofile(QUEUED) end
    local killed, realKill = {}, killTimer
    killTimer = function(id) killed[#killed + 1] = id end
    hitOut({ set = function() S._againT = 77 end })
    S._againT = 77; waits("diagnose"); expect(S._againT).toBe(77)            -- another command
    waits("kill 9001"); expect(S._againT).toBeNil(); expect(killed[#killed]).toBe(77)
    S._againT = 78; S.state = "funnel"; waits("kill 9001"); expect(S._againT).toBe(78)
    S._againT = nil; S.state = "pulling"
    killTimer, ataxia_roundHeld, deleteFull = realKill, realHeld, realDel
  end)
  it("on the way in the hit's balance line can come before the room's message: the look starts on arrival, with the time that is left", function()
    hitOut({ set = function() S._hitRun.hit = nil end })
    local hr, armedAt = S._hitRun, nil
    hr.hit, hr.inHit, hr.arrivedIn = "kill 9001", true, nil
    local realTimer = tempTimer
    tempTimer = function(sec, f) if type(f) == "function" and sec > 0.555 and sec < 0.61 then armedAt = sec end return realTimer() end
    MAP.current = 100; used(1.1)
    expect(armedAt).toBeNil(); expect(hr.usedEarly.sec).toBe("1.1")
    clock = clock + 0.04; MAP.current = 200
    expect(S._hitRunArrived()).toBe(true)
    expect(armedAt ~= nil and armedAt < 0.565).toBe(true); expect(hr.usedEarly).toBeNil() -- 1.1 - 0.04 - 0.5
    armedAt, hr.arrivedIn, hr.inHit, S.state = nil, nil, true, "pulling"
    hr.usedEarly = { sec = 1.1, at = clock - 5 }; expect(S._hitRunArrived()).toBe(true); expect(armedAt).toBeNil() -- an old one
    tempTimer = realTimer
  end)
  it("the further swing goes to another one: the progress of the trip is measured on him", function()
    hitOut({ n = 2, set = function() ataxia.denizensHere = { [9002] = "a lesser fire elemental" }; target = 9002; K.noteBlow("lesser fire elemental", 1600, "fire", clock); S._hitRunNoteRoom() end })
    expect(S.entrySnap[200].id).toBe(9002); expect(S.entrySnap[200].hp).toBe(100)
  end)
  it("the command names the condition: no balance line from the game, no second swing", function()
    local said, realEcho, seen, set = nil, M.echo, ataxiaTemp.balanceLineSeen, ataxia.settings.seebalances
    dofile(SCR .. "mnemosyne/003_Commands.lua")
    M.echo = function(m) said = tostring(m) end
    local save = ataxia_saveSettings
    ataxia_saveSettings = function() end
    cfg.swarm.hitRunAgain, ataxiaTemp.balanceLineSeen, ataxia.settings.seebalances = 3, nil, false
    M.command("swarm hitrun"); local without = said
    ataxiaTemp.balanceLineSeen = true; M.command("swarm hitrun"); local with = said
    ataxiaTemp.balanceLineSeen, ataxia.settings.seebalances = nil, true; M.command("swarm hitrun"); local set2 = said
    M.echo, ataxia_saveSettings, ataxiaTemp.balanceLineSeen, ataxia.settings.seebalances = realEcho, save, seen, set
    expect(without).toContain("aconfig seebalances on"); expect(with).toContain("more swings before a tumble out."); expect(set2).toBe(with)
  end)
  it("a hit and run under the return line leaves to heal: a tumble", function()
    hard(1500, 7900)                                 -- 84%
    out(); expect(sentHas("setalias lvmove stand/tumble s")).toBe(true)
    expect(row("swarm", "tumble out", "we leave to heal (84%") ~= nil).toBe(true)
  end)
  it("each reason to get away tumbles, also in a pull at full health", function()
    local realHidden, realStage = ataxia_healthHidden, ataxia_lockStage
    local function why(set)
      world({ n = 3, off = true }); mnemRollHide = true
      S.onTick(); expect((S._outTumbles())).toBe(false)
      set()
      local tumbles, reason = S._outTumbles()
      M.runHasAffix = function() return false end
      ataxia_healthHidden, ataxia_lockStage = realHidden, realStage
      expect(tumbles).toBe(true); return reason
    end
    expect(has(why(function() M.runHasAffix = function(n) return n == "Prey" end end), "Prey")).toBe(true)
    expect(has(why(function() S.pursuedAt = clock end), "followed")).toBe(true)
    expect(has(why(function() ataxia_lockStage = function() return 1 end end), "PRE-LOCK")).toBe(true)
    expect(has(why(function() ataxia_healthHidden = function() return "recklessness" end end), "hidden")).toBe(true)
    expect(has(why(function() S._dyingFastAt = clock end), "dying")).toBe(true)
    expect(has(why(function() S._hitRun = { room = 200, outFirst = "LETHAL" } end), "no hit")).toBe(true)
    expect(has(why(function()
      ataxiaTemp.mnemSummoner = { key = S._kindsHere()[1], name = "It", ripple = 30 }
    end), "summons")).toBe(true)
  end)
  it("after the game's shed line nobody is waited for; without it the window stands", function()
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1
    S.onTick(); expect(S.state).toBe("funnel"); expect(S._funnelWindow() > 0).toBe(true)
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1
    shed(); clock = clock + 0.5
    S.onTick(); expect(S.state).toBe("funnel"); expect((S._funnelWindow())).toBe(0)
    expect(echoed("Roll Hide shed them, so nobody is waited for")).toBe(true)
    S.peakFollowers = 1; expect(S._funnelWindow() > 0).toBe(true) -- somebody came all the same
  end)
  it("a shed line that comes after the funnel began wakes it, and an old one says nothing", function()
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1; S.onTick()
    local real, delay = S._armFunnelTimer, nil
    S._armFunnelTimer = function(d) delay = d end
    shed(); S._armFunnelTimer = real
    expect(delay).toBe(0.1); expect((S._funnelWindow())).toBe(0)
    S.funnelAt = clock + 10; clock = clock + 10
    expect(S._funnelWindow() > 0).toBe(true)
  end)
  it("the chase record counts a walk under Roll Hide, and not a tumble that shed", function()
    world(); mnemRollHide = true; S._retreat = nil
    S._noteRetreat(200); expect(type(S._retreat.chaseIds)).toBe("table")
    at(100); S._noteLanding(); expect(S._chasePend ~= nil).toBe(true)
    shed(); expect(S._chasePend).toBeNil(); expect(S._retreat.chaseIds).toBeNil()
    world(); mnemTerrorSkies = true; S._retreat = nil
    S._noteRetreat(200); expect(S._retreat.chaseIds).toBeNil()
    S._retreat = nil
  end)
  -- The review of v4.7.814. A walk of three, and they stand with us next door.
  local function followed(n)
    world({ n = n or 3, off = true }); mnemRollHide = true; cfg.swarm.icewall = false
    S._retreat = nil; S._restoreRetreat()
    S.onTick(); out(); expect(sentHas("tumble")).toBe(false); S.onVitals()
    clock = clock + 1; at(100); S.onTick(); expect(S.state).toBe("funnel")
    clock = clock + 2; S.onTick()
    expect(S._retreatSpent()).toBe(true)
  end
  it("they followed the walk: at the panic floor the tumble is still ours, once", function()
    followed(); expect((S._pursued())).toBe(true)
    cfg.swarm.leaveLow = 0                           -- low with two or more here is a rule of its own (test_low_and_crowded_2026_12_24.lua)
    setRaw(2350); sent = {}                          -- 25%
    expect(S.panicTumbleReady(25)).toBe("n")
    S.onVitals()
    expect(sentHas("setalias lvmove stand/tumble n")).toBe(true)
    expect(row("swarm", "retreat anyway", "still sheds them") ~= nil).toBe(true)
    clock = clock + 1; at(200); S._noteLanding()     -- the tumble landed: used
    expect((S._tumbleUnused())).toBe(false); expect(S._spentRefuses()).toBe(true)
  end)
  it("they followed the walk: the ladder's escape goes too, and it is a tumble", function()
    followed(); setRaw(3100); sent = {}              -- 32%
    M.explore.fromRoom, M.explore.fromDir = 200, "s"
    expect(S._retreatBlock("n")).toBeNil()
    S.reset("test"); sent = {}
    expect(S._beginEscape("test")).toBe(true)
    expect(sentHas("setalias lvmove stand/tumble n")).toBe(true)
  end)
  it("only some followed: no tumble back to the rest; a cleared room next door is a way out", function()
    local function part(east)
      world({ n = 5, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
      if east then MAP.rooms[100].exits.east = 300; MAP.rooms[300] = { visited = true, exits = { west = 100 } } end
      S.onTick(); out(); S.onVitals(); clock = clock + 1; at(100)
      ataxia.denizensHere = { ["9001"] = "a lesser fire elemental", ["9002"] = "a lesser fire elemental" }
      S.onTick(); clock = clock + 5; S.onTick(); setRaw(2350)
      M.explore.fromRoom, M.explore.fromDir = 200, "s"
    end
    local realOwn = ataxiaBasher_isOwnDenizen
    ataxiaBasher_isOwnDenizen = function(n) return n == "a falcon" end
    part(false); ataxia.denizensHere["77"] = "a falcon"; S._checkPursuit() -- ours: it did not follow from there
    ataxiaBasher_isOwnDenizen = realOwn
    local dir, why = S.panicTumbleReady(25)
    expect(dir).toBeNil(); expect(has(why, "back to 3 that did not follow")).toBe(true)
    expect(has(S._retreatBlock("n"), "back to 3 that did not follow")).toBe(true)
    S.reset("test"); expect(S._retreatBlock("n") ~= nil).toBe(true)
    ataxia.denizensHere = { ["9003"] = "a lesser fire elemental", ["9004"] = "a lesser fire elemental", ["9005"] = "a lesser fire elemental" }
    S._checkPursuit(); expect(S.panicTumbleReady(25)).toBe("n") -- the other three came later: nobody is left there
    part(true)
    expect(S.panicTumbleReady(25)).toBe("e")
    expect(S._retreatBlock("e")).toBeNil(); expect(S._retreatBlock()).toBeNil()
    S.reset("test"); sent = {}; expect(S._beginEscape("test")).toBe(true) -- the ladder takes the door that was promised
    expect(sentHas("tumble e")).toBe(true)
  end)
  it("who stayed is known by id: a kill by our hit is not left there, and a roamer next door never was", function()
    local function pull3()
      world({ n = 3, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
      S.onTick(); out(); S.onVitals()
    end
    pull3(); S.onSlain(9001); ataxia.denizensHere["9001"] = nil; S.onVitals()
    clock = clock + 1; at(100); S.onTick(); clock = clock + 2; S.onTick(); setRaw(2350)
    expect(S.panicTumbleReady(25)).toBe("n")
    pull3(); clock = clock + 1; at(100)
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental", ["8001"] = "a rat", ["8002"] = "a rat" }
    S.onTick(); clock = clock + 2; S.onTick(); setRaw(2350)
    local dir, why = S.panicTumbleReady(25)
    expect(dir).toBeNil(); expect(has(why, "back to 2 that did not follow")).toBe(true)
    S.onSlain(9002); S.onSlain(9003); expect(S.panicTumbleReady(25)).toBe("n")
    pull3(); ataxia.denizensHere["9002"] = nil; S.onVitals() -- another one of them died: no id is named, the list is the witness
    clock = clock + 1; at(100); S.onTick(); clock = clock + 2
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental", ["9003"] = "a lesser fire elemental" }
    S.onTick(); setRaw(2350); expect(S.panicTumbleReady(25)).toBe("n")
    pull3(); clock = clock + 1                          -- the next room's list, some ms before the room itself
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }; S._checkPursuit(); clock = clock + 0.003
    at(100); S.onTick(); clock = clock + 2; S.onTick(); setRaw(2350)
    expect(has(select(2, S.panicTumbleReady(25)), "back to 2 that did not follow")).toBe(true)
    local realOwn = ataxiaBasher_isOwnDenizen           -- a falcon of ours that stayed there is not one of them
    ataxiaBasher_isOwnDenizen = function(n) return n == "a falcon" end
    world({ n = 3, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
    ataxia.denizensHere["77"] = "a falcon"
    S.onTick(); out(); S.onVitals(); ataxia.denizensHere["77"] = nil
    clock = clock + 1; at(100); S.onTick(); clock = clock + 2; S.onTick(); setRaw(2350)
    local open = S.panicTumbleReady(25)
    ataxiaBasher_isOwnDenizen = realOwn
    expect(open).toBe("n")
  end)
  it("a panic soon after the landing keeps its hold until the tumble goes", function()
    world({ n = 2, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
    cfg.swarm.threshold = 2; S.onTick(); expect(S.state).toBe("pulling"); out(); cfg.swarm.threshold = 3; S.onVitals()
    clock = clock + 1; at(100); S.onTick(); clock = clock + 3.5; S.onTick()
    expect(S._retreat ~= nil and S._retreat.landedAt ~= nil).toBe(true) -- not judged yet
    setRaw(2350); gmcp.Char.Vitals.bal = "0"; S.onVitals()
    expect(S.state).toBe("recovering"); expect(S._retreatInFlight()).toBe(true)
    clock = clock + 0.5; S.onTick()
    expect(S.state).toBe("recovering"); expect(ataxiaTemp.swarmHold).toBe(true)
    gmcp.Char.Vitals.bal = "1"
  end)
  it("an escape that healed in its funnel room does not take the tumble from the next pull", function()
    world({ n = 3, off = true }); mnemRollHide = true; S._retreat = nil; S._restoreRetreat()
    expect(S._beginEscape("test")).toBe(true); expect(S._escaping).toBe(true)
    clock = clock + 1; at(100); local mobs = ataxia.denizensHere; ataxia.denizensHere = {}
    S.onTick(); expect(S._escaping).toBeNil(); expect(ataxiaTemp.mnemWalkedOut).toBeNil()
    S._escaping = true                               -- and a pull clears it too
    S.state = "idle"; S._retreat = nil; S._restoreRetreat(); at(200); ataxia.denizensHere = mobs
    M.explore.fromRoom, M.explore.fromDir = 100, "n"; clock = clock + 20
    S.onTick(); expect(S.state).toBe("pulling"); expect(S._escaping).toBeNil()
  end)
  it("a step out that chose to tumble is sent again as a tumble, a walk as a jump", function()
    hard(3200); out(); expect(S.moveVerb("s")).toBe("tumble")
    hard(1500); out(); expect(S.moveVerb("s")).toBe("leap")
    S._noteTumbleSent("tumble s"); S._watchMove("s", function() end, "mountjump"); expect(S.tumbleSentRecently()).toBe(false)
    S._stopMoveWatch("test")
  end)
  it("nobody there, another room, another ripple, no boon, or an escape's landing: the retreat is spent as before", function()
    local function gone(set) followed(); expect((S._tumbleUnused())).toBe(true); set(); expect((S._tumbleUnused())).toBe(false) end
    gone(function() ataxia.denizensHere = {} end)
    gone(function() at(300) end)
    gone(function() M.run.ripple = 31 end)
    gone(function() mnemRollHide = false end)
    gone(function() mnemTerrorSkies = true end); mnemTerrorSkies = false
    world(); mnemRollHide = true; S._retreat = nil; S._escaping = true
    S._noteRetreat(200); at(100); S._noteLanding(); S._escaping = nil
    expect((S._tumbleUnused())).toBe(false)
  end)
  it("a hit and run from a kind that is known to follow tumbles, also at full health", function()
    hard(1500); expect((S._outTumbles())).toBe(false)
    local real = S.chases
    S.chases = function() return true, "it follows" end
    local tumbles, why = S._outTumbles()
    S._hitRun.countOnly = true
    local count = S._outTumbles()                    -- for the count alone they may follow
    S.chases = real
    expect(tumbles).toBe(true); expect(has(why, "it follows")).toBe(true); expect(count).toBe(false)
  end)
  it("after a shed the way back in waits for our own balance", function()
    -- The real M._balEqUp, cut out of the explorer (008 is not loaded in this file).
    local fh = assert(io.open(SCR .. "mnemosyne/008_Explorer.lua", "rb"))
    local src = fh:read("*a"):gsub("\r\n", "\n"); fh:close()
    local body = assert(src:match("\n(function M%._balEqUp%(%).-\nend)\n"), "M._balEqUp moved")
    assert(loadstring("local M = ...\n" .. body))(M)
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1; shed()
    gmcp.Char.Vitals.bal = "0"
    S.onTick(); clock = clock + 0.3; sent = {}; S.onTick()
    expect(S.state).toBe("funnel"); expect(sentHas("lvmove")).toBe(false)
    expect(row("swarm", "hold", "until our balance is back") ~= nil).toBe(true)
    gmcp.Char.Vitals.bal = "1"; setRaw(9400); clock = clock + 5
    S.onTick(); expect(S.state == "funnel").toBe(false)
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1; shed()
    gmcp.Char.Vitals.bal = "0"; S.onTick(); clock = clock + 8.1
    expect(S._shedBalanceWait()).toBe(false)         -- a reading that never comes back does not hold us
    gmcp.Char.Vitals.bal = "1"; M._balEqUp = nil
  end)
  it("the next cycle counts its own followers", function()
    hard(3200); out(); at(100); ataxia.denizensHere = {}; clock = clock + 1; S.onTick()
    S.peakFollowers, S.announcedFollow = 1, true     -- one came after this step out
    expect(S._hitRunGoIn()).toBe(true)
    expect(S.peakFollowers).toBe(0); expect(S.announcedFollow).toBe(false)
  end)
  it("a tumble with no shed line says nothing about who follows, and a walk after a tumble is a walk", function()
    world(); mnemRollHide = true; S._retreat = nil
    S._noteRetreat(200); S._noteTumbleSent("tumble s")
    at(100); S._noteLanding(); expect(S._chasePend).toBeNil(); expect(ataxiaTemp.mnemWalkedOut).toBeNil()
    world({ n = 3, off = true }); mnemRollHide = true; S._noteTumbleSent("tumble s")
    S.onTick(); out(); expect(S.tumbleSentRecently()).toBe(false)
    S._retreat = nil
  end)
  it("one denizen next door: at 95% the sip is not waited for, at 94% it is", function()
    world(); hit(1500)
    local hr = { room = 200, kinds = S._kindsHere(), count = 1 }
    setRaw(8930); expect(type(S._hitRunNeedMet(hr))).toBe("string") -- 95%
    setRaw(8900); expect(S._hitRunNeedMet(hr)).toBeNil()
  end)
end)

describe("the Sowulu nails", function()
  it("the line is light purple", function()
    local got, real = nil, leviHighlight
    leviHighlight = function(f, l) got = f .. "|" .. tostring(l) end
    line = "Your sowulu rune flares in a flash of earthen magic, causing ethereal nails to strike at Ramean, the Arcadian gatekeeper."
    dofile(TRIG .. "highlighting/084_Sowulu_Nails.lua")
    leviHighlight = real
    expect(got).toBe("rune|" .. line)
  end)
end)

describe("hit and run: followers and the boons that shed them", function()
  it("followed, no boon: the cycle does not start (as before), and says why", function()
    hardRoom()
    S.pursuedAt = clock
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoed("the swarm follows every retreat")).toBe(true)
  end)

  it("followed, with Roll Hide: the cycle starts, and the step out is the tumble that sheds them", function()
    hardRoom()
    S.pursuedAt = clock
    mnemRollHide = true
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._hitRun.shedBy).toBe("Roll Hide")
    S.decorate("attack", ";", "kill 9001")
    expect(sentHas("setalias lvmove stand/tumble s")).toBe(true)
    expect(row("swarm", "hit and run", "Roll Hide sheds them") ~= nil).toBe(true)
  end)

  it("followed, with Maklak's Promise: one denizen, and still the door is walled (the wall holds them)", function()
    hardRoom()
    S.pursuedAt = clock
    mnemMaklaksPromise = true
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S.mode).toBe("wall")                      -- one denizen: without the boon this is a plain step
    expect(S._hitRun.shedBy).toBe("Maklak's Promise")
    S.decorate("attack", ";", "kill 9001")
    expect(sentHas("setalias lvmove stand/point bracers417868 south/leap s")).toBe(true)
  end)

  it("Prey with Maklak's Promise: the cycle starts and walls the door (v4.7.581)", function()
    hardRoom()
    M.runHasAffix = function(n) return n == "Prey" end
    mnemMaklaksPromise = true
    S.onVitals()
    M.runHasAffix = function() return false end
    expect(S.state).toBe("pulling")
    expect(S.mode).toBe("wall")
    expect(S._hitRun.shedBy).toBe("Maklak's Promise")
  end)

  it("Maklak's Promise, not followed: one denizen still gets the wall", function()
    hardRoom()
    mnemMaklaksPromise = true
    S.onVitals()
    expect(S.mode).toBe("wall")
  end)

  it("Maklak's Promise does not hold a boss: followed by the boss, no cycle", function()
    hardRoom()
    S.pursuedAt = clock
    mnemMaklaksPromise = true
    M.run.boss = "lesser fire elemental"
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(echoed("the swarm follows every retreat")).toBe(true)
  end)

  it("Maklak's Promise, out first (no hit, no new wall): a followed swarm refuses, but not in a deadly room", function()
    local function go(rate)
      world()
      S._cfg().leaveRate = rate
      flare()
      setRaw(4263)                                     -- the next flare kills: out first
      S.pursuedAt = clock
      mnemMaklaksPromise = true
      S.onVitals()
      S._cfg().leaveRate = nil
      return S._hitRun, row("swarm", "hold", "the swarm follows every retreat")
    end
    local run, held = go(0)                            -- the rule of v4.7.833 off: as before
    expect(run).toBeNil()
    expect(held ~= nil).toBe(true)
    run, held = go(nil)                                -- 4,995 health in this moment: left again
    expect(run ~= nil).toBe(true)
    expect(held).toBeNil()
  end)
end)

-- v4.7.847. The kept hit is a TEXT, and no rotation builds the way in: OURS, 2026-12-22 15:45:24, "stand/w/reap 466900/falcon rake 466900/
-- frenzy/stand/e" 8 s after all three had run: three refusals, no hit, and out again.
describe("in, hit, out: the kept hit goes in without what is on its cooldown", function()
  local FIRED = {
    reap = { "342_Culling_Blade", "You swing the culling blade in a great arc, black energy leaping from the blade." },
    rake = { "370_Runewarden_Falcon_Rake_Cooldown", "You whistle to your falcon, commanding it to assail a lesser fire elemental." },
    frenzy = { "824_Attack_Line", "With a bestial howl you surrender to lycanthropic fury, tearing into everything around you." },
    onslaught = { "331_Battlerage_Large", "You unleash a ferocious onslaught on a lesser fire elemental, relentlessly pounding it with Valafar, a longsword." },
    thrash = { "330_Battlerage_Small", "You crack a whip over your head before repeatedly lashing a lesser fire elemental with it." },
  }
  local function game(what)
    clock = clock + 0.2
    matches, line = { FIRED[what][2], "a lesser fire elemental" }, FIRED[what][2]
    dofile(TRIG .. FIRED[what][1] .. ".lua")
  end
  local function ready(verb)
    matches, line = { "You can use " .. verb .. " again.", verb }, "You can use " .. verb .. " again."
    dofile(TRIG .. "328_Battlerage_Ready.lua")
  end
  -- The pull's round, built by the REAL basher (or `hit`, for a class whose rotation this file does not load), then next door, healed.
  local stubs = { "deleteFull", "deselect", "resetFormat", "selectString", "fg", "bashConsoleEcho", "bashConsoleEchom", "battleRage_Timers",
    "mnemLycFury", "mnemLycClaws", "mnemLycFangs", "ataxiaBasher_validTargets" }
  local function cycle(o)
    hardRoom(o)
    battleRage_Timers = {}
    bashStats.attacks = 0
    ataxiaBasher.battlerage = { Runewarden = { raze = "fragment 9001" } }
    ataxiaBasher.falconRakeReady = true
    mnemLycFury, mnemLycClaws, mnemLycFangs = o.fury, o.claws, o.fangs
    if o.set then o.set() end
    if o.guest == "first" then ataxiaTemp.giftGiver = 315982 end -- he is here when the trip starts, and no other prompt comes in this room
    S.onVitals()
    if o.guest == "first" then ataxiaTemp.giftGiver = nil end
    expect(S.state).toBe("pulling")
    sent = {}
    if o.hit then S.decorate("x", ";", o.hit) else ataxiaBasher_assembleAttack() end
    local round = table.concat(sent, "|")
    for _, what in ipairs(o.fired or {}) do game(what) end
    if o.guest and o.guest ~= "first" then -- Ironbeard stands in the room on a prompt; "left": he goes before we do. The next room's list takes the flag down.
      ataxiaTemp.giftGiver = 315982; S._hitRunNoteRoom()
      if o.guest == "left" then ataxiaTemp.giftGiver = nil; S._hitRunNoteRoom() end
      ataxiaTemp.giftGiver = nil
    end
    at(100)
    ataxia.denizensHere = {}
    S.onTick()
    expect(S.state).toBe("funnel")
    clock = clock + 2.5
    sip()
    setRaw(9400)
    if o.next then o.next() end
    sent, rows = {}, {}
    S.onTick()
    return round
  end
  local function case(name, fn)
    it(name, function()
      local kept = {}
      for _, k in ipairs(stubs) do kept[k] = _G[k] end
      for i = 1, 7 do _G[stubs[i]] = function() end end
      local rage = ataxia.vitals.rage
      local okC, e = pcall(fn)
      ataxia.vitals.rage = rage
      for _, k in ipairs(stubs) do _G[k] = kept[k] end
      gmcp.IRE = nil
      if not okC then error(e, 0) end
    end)
  end
  local function noBulwark() ataxiaTemp.rwBrAt, ataxia.vitals.rage = { bulwark = clock }, 47 end
  local function blade() ataxiaBasher.cullingBlade, ataxia.vitals.rage = true, 47 end

  case("the record: REAP, the falcon and FRENZY all ran: CLAW goes in, and nothing that the game refuses", function()
    local round = cycle({ fury = true, claws = true, set = blade, fired = { "reap", "rake", "frenzy" } })
    expect(has(round, "reap 9001;falcon rake 9001;frenzy")).toBe(true)
    expect(sentHas("setalias lvmove stand/n/claw 9001/stand/s")).toBe(true)
    expect(row("swarm", "in, hit, out", "left out: reap 9001 (on its cooldown), falcon rake 9001 (on its cooldown), frenzy") ~= nil).toBe(true)
    -- the entry is lost and sent again: the same rule
    sent = {}
    expect((S._hitRunSendInHit(true))).toBe(true)
    expect(sentHas("reap")).toBe(false); expect(sentHas("frenzy")).toBe(false); expect(sentHas("claw 9001")).toBe(true)
    -- the basher has another target by then: the trip keeps its own
    sent, target = {}, 9555
    expect((S._hitRunSendInHit(true))).toBe(true)
    expect(sentHas("claw 9001")).toBe(true); expect(sentHas("9555")).toBe(false)
  end)

  case("at 15% and less DEVOUR goes in for the spent FRENZY", function()
    gmcp.IRE = { Target = { Info = { id = "9001", hpperc = "62%" } } }
    cycle({ fury = true, claws = true, fangs = true, hit = "frenzy", fired = { "frenzy" },
      next = function() gmcp.IRE.Target.Info.hpperc = "14%" end })
    expect(sentHas("setalias lvmove stand/n/devour 9001/stand/s")).toBe(true)
    -- sent again while the basher has another target at 14%: that is not the health of the trip's own
    sent, target = {}, 9555
    gmcp.IRE.Target.Info.id = "9555"
    expect((S._hitRunSendInHit(true))).toBe(true)
    expect(sentHas("claw 9001")).toBe(true); expect(sentHas("devour")).toBe(false)
  end)

  case("a kept CLAW is chosen again: DEVOUR at 15% and less, else a FRENZY that is ready (v4.7.847)", function()
    local function goes(piece, hp, frenzyAgo, set)
      world({})
      ataxiaBasher.inMnemosyne, target = true, 9001
      mnemLycClaws, mnemLycFury, mnemLycFangs, mnemHaemophiliac = true, true, true, nil
      if set then set() end
      gmcp.IRE = { Target = { Info = { id = "9001", hpperc = hp and hp .. "%" or nil } } }
      ataxiaTemp.lycFrenzyAt = frenzyAgo and clock - frenzyAgo or nil
      local a, b = ataxiaBasher_refreshHit(piece, clock)
      mnemLycClaws, mnemLycFury, mnemLycFangs, mnemHaemophiliac = nil, nil, nil, nil
      return a, b
    end
    expect((goes("claw 9001", 14, 5))).toBe("devour 9001")
    expect((goes("frenzy", 14))).toBe("devour 9001")
    expect((goes("claw 9001", 60, 5))).toBe("claw 9001")
    expect((goes("claw 9001", 60, 31))).toBe("frenzy")
    expect((goes("devour 9001", 60, 5))).toBe("claw 9001")                                     -- it healed next door
    expect((goes("devour 9001", nil, 5))).toBe("devour 9001")                                  -- its health is not known
    expect((goes("claw 9001", 60, nil, function() mnemHaemophiliac = true end))).toBe("claw 9001") -- an area hit: the room's count decides there
    local none, why = goes("devour 9001", 60, 5, function() mnemLycClaws = nil end)
    expect(none).toBeNil(); expect(has(why, "the target is at 60%")).toBe(true)
    expect((goes("devour 9001", 60, 5, function() mnemLycClaws, mnemLycFury, mnemLycFangs = nil, nil, nil end))).toBe("devour 9001") -- a class's own
  end)

  -- 2026-12-23 16:13:44: he strikes us for 20 s when an attack on the whole room hits him. Next door the room's list takes our own flag down.
  case("Ironbeard is a guest in the room that the kept hit goes into: nothing in it hits the whole room", function()
    local thunder, claws, fury = mnemThunderclap, mnemLycClaws, mnemLycFury
    local function goes(hit, guest)
      world({})
      ataxiaBasher.inMnemosyne, target, ataxia.vitals.rage = true, 9001, 60
      ataxiaTemp.lycFrenzyAt = nil
      return ataxiaBasher_refreshHit(hit, clock, 9001, guest)
    end
    local okG, errG = pcall(function()
      for _, h in ipairs({ "arc", "belch", "cast deepfreeze", "tailsweep", "trample", "simultaneity",
          "cast hellfumes", "cast quake", "cast flood", "cast gust" }) do
        local none, why = goes(h, true)
        expect(none).toBeNil(); expect(has(why, "the kept hit is " .. h .. ", and Ironbeard is a guest in there")).toBe(true)
      end
      expect((goes("arc", false))).toBe("arc")
      expect((goes("collide 9001;arc", true))).toBeNil() -- never the battlerage alone
      for _, r in ipairs({ "reap 9001", "shin thunderstorm", "shin blizzard", "conjure lightwall n", "sketch sowulu on ground", "kai choke 9001" }) do
        local hit, left = goes(r .. ";strike 9001", true)
        expect(hit).toBe("strike 9001"); expect(has(left, r .. " (Ironbeard is a guest in there)")).toBe(true)
      end
      expect((goes("shin thunderstorm;strike 9001", nil))).toBe("shin thunderstorm;strike 9001")
      mnemThunderclap = true
      expect((goes("bisect 9001", true))).toBeNil(); expect((goes("bisect 9001", false))).toBe("bisect 9001")
      mnemThunderclap = nil
      expect((goes("bisect 9001", true))).toBe("bisect 9001") -- the execute alone hits one
      mnemLycClaws, mnemLycFury = true, true
      expect((goes("claw 9001", true))).toBe("claw 9001"); expect((goes("claw 9001", false))).toBe("frenzy")
      expect((goes("frenzy", true))).toBe("claw 9001")
      mnemLycClaws = nil
      local none, why = goes("frenzy", true)
      expect(none).toBeNil(); expect(has(why, "FRENZY, and Ironbeard is a guest in there")).toBe(true)
    end)
    mnemThunderclap, mnemLycClaws, mnemLycFury = thunder, claws, fury
    if not okG then error(errG, 0) end
  end)

  case("the trip remembers him: he stood in there on the last prompt, and he stays 20 s (the kept CLAW does not become FRENZY)", function()
    local round = cycle({ fury = true, claws = true, hit = "claw 9001", guest = true })
    expect(sentHas("setalias lvmove stand/n/claw 9001/stand/s")).toBe(true)
    expect(ataxiaTemp.giftGiver).toBeNil()               -- next door: our own flag is down
    expect((S._hitRunHit())).toBe("claw 9001")
    clock = S._hitRun.guestAt + 20.9
    expect((S._hitRunHit())).toBe("claw 9001")
    clock = S._hitRun.guestAt + 21
    expect((S._hitRunHit())).toBe("frenzy")              -- he has gone
    ataxiaTemp.giftGiver = 315982                        -- he stands where we are: a step in that fails runs the hit here
    expect((S._hitRunHit())).toBe("claw 9001")
    ataxiaTemp.giftGiver = nil
    -- Dying fast or in lethal danger we leave first: the trip starts and goes on one prompt (review of 2026-12-24: such a trip took FRENZY to him).
    cycle({ fury = true, claws = true, hit = "claw 9001", guest = "first" })
    expect(sentHas("setalias lvmove stand/n/claw 9001/stand/s")).toBe(true)
    cycle({ fury = true, claws = true, hit = "claw 9001", guest = "left" })
    expect(sentHas("setalias lvmove stand/n/frenzy/stand/s")).toBe(true) -- he went while we were in there
  end)

  case("an ability with no fire line: its cooldown counts from the trip that took it in (v4.7.847)", function()
    for _, c in ipairs({ { "Psion", "psi devastate 9001", 23 }, { "Magi", "cast windlash at 9001", 16, { small = "cast windlash at 9001" } },
                         { "Bard", "cyclone 9001", 23 } }) do
      local o = { class = c[1], hit = c[2] .. ";strike 9001", set = function()
        ataxia.vitals.rage = 60
        ataxiaBasher.battlerage = { [c[1]] = c[4] }
      end }
      cycle(o)
      expect(sentHas("/" .. c[2] .. "/strike 9001/")).toBe(true)
      expect((ataxiaBasher_refreshHit(o.hit, 0))).toBe(o.hit)       -- sent, not yet in: nothing is spent
      at(200)
      ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
      S.onVitals()
      expect(S._hitRun.arrivedIn ~= nil).toBe(true)
      expect(S._hitRun.stamps).toBeNil()                            -- set once
      expect((ataxiaBasher_refreshHit(o.hit, 0))).toBe("strike 9001")
      clock = clock + c[3] + 1
      expect((ataxiaBasher_refreshHit(o.hit, 0))).toBe(o.hit)
    end
  end)

  case("FRENZY spent and no CLAW: the kept round has no attack, so we step in and the room's own round decides", function()
    cycle({ fury = true, hit = "falcon rake 9001;frenzy", fired = { "rake", "frenzy" } })
    expect(sentHas("frenzy")).toBe(false); expect(sentHas("rake")).toBe(false)
    expect(sentHas("setalias lvmove stand/")).toBe(true)
    expect(S._hitRun == nil or S._hitRun.inHit == nil).toBe(true)
    expect(row("swarm", "hold", "FRENZY, and it is on its 30 s") ~= nil).toBe(true)
  end)

  case("a round that never ran keeps its abilities: the send stamp of ONSLAUGHT and of the blade is no use", function()
    local round = cycle({ set = noBulwark })
    expect(has(round, "onslaught 9001")).toBe(true)
    expect(ataxiaTemp.rwBrAt.onslaught ~= nil).toBe(true)
    expect(sentHas("/onslaught 9001/")).toBe(true)
    cycle({ set = blade })
    expect(sentHas("/reap 9001/")).toBe(true)
  end)

  case("ONSLAUGHT ran: left out; the game's ready line puts it back, and only when the rage pays for it", function()
    local spent = { set = noBulwark, fired = { "onslaught" } }
    cycle(spent)
    expect(S._hitRun.inHit).toBe(true)
    expect(sentHas("onslaught")).toBe(false); expect(sentHas("combination 9001 slice smash")).toBe(true)
    spent.next = function() ready("Onslaught") end
    cycle(spent)
    expect(sentHas("/onslaught 9001/")).toBe(true)
    spent.next = function() ready("Onslaught"); ataxia.vitals.rage = 11 end
    cycle(spent)
    expect(S._hitRun.inHit).toBe(true); expect(sentHas("onslaught")).toBe(false)
  end)

  case("a class on the shared slots: the Serpent's THRASH, by its fire line and its ready line", function()
    local o = { class = "Serpent", hit = "thrash 9001;purge;secrete camus;bite 9001", fired = { "thrash" }, set = function()
      ataxia.vitals.rage = 40
      ataxiaBasher.battlerage = { Serpent = { small = "thrash 9001", large = "throatrip 9001", special = "obliviate 9001" } }
    end }
    cycle(o)
    expect(sentHas("setalias lvmove stand/n/purge/secrete camus/bite 9001/stand/s")).toBe(true)
    o.next = function() ready("Thrash") end
    cycle(o)
    expect(sentHas("setalias lvmove stand/n/thrash 9001/purge/secrete camus/bite 9001/stand/s")).toBe(true)
  end)

  case("the Magi's stamps, and an alias of two slots with one command (the Apostate)", function()
    local function left(class, hit, br, prep)
      world({ class = class })
      battleRage_Timers, ataxia.vitals.rage = {}, 60
      ataxiaBasher.battlerage = { [class] = br }
      prep()
      return (ataxiaBasher_refreshHit(hit, clock))
    end
    expect(left("Magi", "cast windlash at 9001;staff cast horripilation at 9001", { small = "cast windlash at 9001" },
      function() ataxiaTemp.magiWindlashReadyAt = clock + 9 end)).toBe("staff cast horripilation at 9001")
    expect(left("Magi", "cast windlash at 9001;staff cast horripilation at 9001", { small = "cast windlash at 9001" },
      function() ataxiaTemp.magiWindlashReadyAt = clock - 1 end)).toBe("cast windlash at 9001;staff cast horripilation at 9001")
    expect(left("Apostate", "possess 9001;deadeyes 9001", { special = "possess 9001", specialafflict = "possess 9001" },
      function() battleRage_Timers.special = 5 end)).toBe("deadeyes 9001")
  end)
end)

describe("hit and run: in, hit, out as one queue entry", function()
  -- The first cycle: the round carries the hit (kept) and the step out; we land next door, one sip.
  local function cycleToSip(opts)
    hardRoom(opts)
    if opts and opts.maklak then mnemMaklaksPromise = true end
    S.onVitals()
    expect(S.state).toBe("pulling")
    S.decorate("attack", ";", "kill 9001")
    if opts and opts.maklak then S.onIcewall("south") end -- the game's line: "... and summon an icewall to the south."
    at(100)
    ataxia.denizensHere = {}
    S.onTick()
    expect(S.state).toBe("funnel")
    clock = clock + 2.5
    sip()
    setRaw(7000)
    sent, rows, echoes, armed = {}, {}, {}, {}
  end

  it("back in: step in, the hit, then the step out -- one alias, one queue entry", function()
    cycleToSip()
    S.onTick()
    expect(S.state).toBe("pulling")
    expect(S._hitRun.inHit).toBe(true)
    expect(sentHas("setalias lvmove stand/n/kill 9001/stand/s")).toBe(true)
    expect(sent[#sent]).toBe("queue addclear free lvmove")
    for _, c in ipairs(sent) do                      -- never a `;` chain Mudlet would split
      expect(has(c, "n;kill")).toBe(false)
    end
    expect(ataxiaTemp.swarmHold).toBe(true)          -- no attack round may wipe it
    expect(ataxiaTemp.escapeMode).toBe(true)
    expect(S.pulls[200]).toBe(2)
    expect(row("swarm", "in, hit, out", "in, hit, out as one queue entry") ~= nil).toBe(true)
  end)

  it("in the room: the step out is watched and armed; next door again, the next heal decides", function()
    cycleToSip()
    S.onTick()
    at(200)
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
    S.onVitals()                                     -- the prompt after the room change
    expect(S._hitRun.arrivedIn ~= nil).toBe(true)
    expect(S._moveWatch ~= nil and S._moveWatch.dir).toBe("s")
    expect(armed[#armed].dir).toBe("s")
    expect(ataxiaTemp.swarmHold).toBe(true)
    at(100)
    ataxia.denizensHere = {}
    S.onTick()
    expect(S.state).toBe("funnel")
    expect(S._hitRun ~= nil).toBe(true)
    expect(S._hitRun.inHit).toBeNil()
  end)

  it("KEEP TRYING TO GET OUT: paralysed after the hit -- said, then re-sent the moment we can move", function()
    cycleToSip()
    S.onTick()
    at(200)
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
    S.onVitals()
    ataxia.afflictions.paralysis = true
    local st, why = S._checkMoveWatch()
    expect(st).toBe("waiting")
    expect(why).toBe("bound (paralysis)")
    expect(row("swarm", "hold", "move s held") ~= nil).toBe(true)
    ataxia.afflictions.paralysis = nil
    expect((S._checkMoveWatch())).toBe("pending")
    clock = clock + 1.1
    sent = {}
    expect((S._checkMoveWatch())).toBe("resent")
    expect(sentHas("cq all")).toBe(true)
    expect(sentHas("setalias lvmove stand/leap s")).toBe(true)
  end)

  it("KEEP TRYING: entangled -- the refusal parks the step out until we are free", function()
    cycleToSip()
    S.onTick()
    at(200)
    ataxia.denizensHere = { ["9001"] = "a lesser fire elemental" }
    S.onVitals()
    ataxia.afflictions.entangled = true
    S.onMoveRefusedBound()                           -- "You are too tangled up to do that." (trigger 107)
    expect(S._pendingFree ~= nil and S._pendingFree.dir).toBe("s")
    ataxia.afflictions.entangled = nil
    sent = {}
    S._resendWhenFree()
    expect(sentHas("setalias lvmove stand/leap s")).toBe(true)
  end)

  it("the entry never took us in: next door again, the cycle refunded, counted once", function()
    cycleToSip()
    S.onTick()
    S.onMoveFailed()                                 -- the explorer's timeout, still next door
    expect(S.state).toBe("funnel")
    expect(S._hitRun.inHitLost).toBe(1)
    expect(S.pulls[200]).toBe(1)
    expect(ataxiaTemp.swarmHold).toBeNil()
    expect(row("swarm", "hold", "in, hit, out lost") ~= nil).toBe(true)
  end)

  it("the real Magi round: its staffcast is the hit the way back in carries", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    S.onVitals()
    ataxiaBasher_assembleAttack()
    at(100)
    ataxia.denizensHere = {}
    S.onTick()
    clock = clock + 2.5
    sip()
    -- Two of them (n = 2): one round of both (2 x 4995, 2026-12-14 S._hitRunReady) needs full health to go back in.
    setRaw(9400)
    sent = {}
    S.onTick()
    -- The class's part is what the round sent: the Magi wield rule rides every cast (basher/002).
    expect(sentHas("setalias lvmove stand/n/wield left staff569815/wield right shield45368/staff cast horripilation at 9001/stand/s")).toBe(true)
  end)

  it("with Maklak's Promise: the first cycle walls the door; back in, leap in over it, hit, leap out", function()
    cycleToSip({ maklak = true })
    expect(S.wallRaised[200]).toBe("south")          -- the first cycle's `point bracers417868 south`
    S.onTick()
    expect(sentHas("setalias lvmove stand/leap n/kill 9001/stand/leap s")).toBe(true)
  end)

  -- v4.7.550: ACTIVATE BLOODSHIELD costs equilibrium (0.78 s OURS, the maintainer's screen 2026-12-01,
  -- filed by the parent session as kb/raw/live/bloodshield_eq_2026-12-01.txt). Inside the alias it held
  -- the step in, the hit and the step out behind it. Now it goes alone, just before the queue line.
  it("a Blood Maiden charge ready: the bloodshield goes alone before the entry, never inside it", function()
    cycleToSip()
    ataxiaBasher.bloodMaiden, ataxiaTemp.bloodshieldReady = true, true
    ataxiaBasher.targetList = ataxiaBasher.targetList or {} -- the live basher always has one
    S.onTick()
    expect(sentHas("setalias lvmove stand/n/kill 9001/stand/s")).toBe(true)
    for _, c in ipairs(sent) do                      -- never a piece of the alias, never in a chain
      if has(c, "bloodshield") then expect(c).toBe("activate bloodshield") end
    end
    local iCq, iShield, iQueue
    for i, c in ipairs(sent) do
      if c == "cq all" then iCq = i end
      if c == "activate bloodshield" then iShield = i end
      if c == "queue addclear free lvmove" then iQueue = i end
    end
    expect(iShield ~= nil and iCq ~= nil and iQueue ~= nil).toBe(true)
    expect(iCq < iShield and iShield < iQueue).toBe(true) -- after the clear, before the entry
    expect(ataxiaTemp.bloodshieldReady).toBe(true)        -- the raise line confirms it, not the send
    expect(ataxiaTemp.bloodshieldSentAt ~= nil).toBe(true)
    expect(row("swarm", "in, hit, out", "a bloodshield first") ~= nil).toBe(true)
  end)

  -- v4.7.815, OURS (2026-12-22 09:50:37, 10:07:39): off balance the game held the shield and ran it and the entry in one tick, so the
  -- step in, the hit and the step out were each refused and held.
  it("off balance no bloodshield goes in front of the entry", function()
    for _, down in ipairs({ "bal", "eq" }) do
      cycleToSip()
      ataxiaBasher.bloodMaiden, ataxiaTemp.bloodshieldReady = true, true
      ataxiaBasher.targetList = ataxiaBasher.targetList or {}
      sent = {}
      local saved = M._balEqUp
      M._balEqUp = function() return false, down end
      local went, _, shield = S._hitRunSendInHit(false)
      M._balEqUp = saved
      expect(went).toBe(true)
      expect(shield).toBe(false)
      expect(sentHas("queue addclear free lvmove")).toBe(true)
      expect(sentHas("activate bloodshield")).toBe(false)
    end
  end)

  it("v4.7.849: the target died before we left: the hit goes to the one that came", function()
    hardRoom()
    S.onVitals()
    S.decorate("attack", ";", "kill 9001")
    ataxia.denizensHere = { ["9002"] = "a lesser fire elemental" } -- 9001 slain, another came
    S.onTick()                                       -- still in the room, the step out pending
    at(100)
    ataxia.denizensHere = {}
    S.onTick()
    clock = clock + 2.5
    sip()
    setRaw(7000)
    sent = {}
    S.onTick()
    expect(S.state).toBe("pulling")
    expect(sentHas("setalias lvmove stand/n/kill 9002/stand/s")).toBe(true)
    expect(S._hitRun.aim).toBe(9002); expect(S._hitRun.hit).toBe("kill 9001")
    expect(row("swarm", "in, hit, out", "left out: at a lesser fire elemental now") ~= nil).toBe(true)
  end)

  it("the old way when nobody that we saw in there is left to hit (said)", function()
    cycleToSip()
    S._hitRun.gone = { [9001] = true }
    S._hitRun.seen = { [9001] = true }
    sent = {}
    S.onTick()
    expect(S.state).toBe("reenter")
    expect(sentHas("setalias lvmove stand/n")).toBe(true) -- a walk, no wall on the door (S._reentryWalks, 2026-12-21)
    expect(row("swarm", "hold", "was not in the room when we left, and we saw no other") ~= nil).toBe(true)
  end)

  it("the old way when a failed step in would send the step out into an unexplored room", function()
    cycleToSip()
    MAP.rooms[100].exits.south = 300                 -- room 300: never visited
    S.onTick()
    expect(S.state).toBe("reenter")
    expect(row("swarm", "hold", "would go into unexplored") ~= nil).toBe(true)
  end)

  it("the old way when the hits are no longer hard (no attack of the bar in 30 s)", function()
    cycleToSip()
    clock = clock + 30
    local blows = ataxiaTemp.magiKiteBlows
    ataxiaTemp.magiKiteBlows = nil                   -- and no blow of its own on record this ripple
    S.onTick()
    ataxiaTemp.magiKiteBlows = blows
    expect(S.state ~= "pulling").toBe(true)
    expect(row("swarm", "hold", "the hits are no longer hard") ~= nil).toBe(true)
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- v4.7.849: the death of 2026-12-24 14:58:43, ripple 55 (OURS): three cycles took 1%, 2% and 2% off a denizen of about 131,000 health, "3 hit-and-run
-- cycles made no progress -- back in to fight that room in place", and the next 8 ways in were 8 panics.
describe("the budget, the aim and the hard blows of the way back in (v4.7.849)", function()
  local FIRE = "lesser fire elemental"
  local function blow(n, key) K.noteBlow(key or FIRE, n, "fire", clock) end
  -- One cycle done, next door, healed; `n` of them in there.
  local function nextDoor(o)
    o = o or {}
    hardRoom({ n = o.n })
    M.run.lives = 5
    if o.big ~= false then blow(o.big or 4995) end
    S.onVitals()
    expect(S.state).toBe("pulling")
    S.decorate("attack", ";", o.hit or "kill 9001")
    S.onVitals()
    if o.leave then o.leave() S.onVitals() end
    at(100); ataxia.denizensHere = {}
    S.onTick()
    expect(S.state).toBe("funnel")
    clock = clock + 2.5
    sip(); setRaw(9400)
    sent, rows, echoes = {}, {}, {}
  end
  local function entry() for _, c in ipairs(sent) do local m = c:match("^setalias lvmove (.+)$") if m then return m end end return "nothing" end

  it("spent, and three rounds of them put us under the escape line: the cycles go on, three budgets more at the most", function()
    for again = 1, 3 do
      nextDoor()
      S.pulls[200], S._spentAgain[200] = 3, again > 1 and again - 1 or nil
      S.onTick()
      expect(S.state).toBe("pulling"); expect(entry()).toBe("stand/n/kill 9001/stand/s")
      expect(S.noTactics[200]).toBeNil(); expect(S.pulls[200]).toBe(1); expect(S._spentAgain[200]).toBe(again)
      expect(row("swarm", "hit-and-run continues", "we cannot stand in there (1 in there, ~4995 a round: 3.0 rounds leave -60%, the escape line is 35%)") ~= nil).toBe(true)
    end
    -- Then the sweep takes every other door first: never "in place" where we cannot stand (its review).
    nextDoor()
    S.pulls[200], S._spentAgain[200] = 3, 3
    S.onTick()
    expect(S.noTactics[200]).toBeNil(); expect(S.state).toBe("idle"); expect(entry()).toBe("nothing")
    expect(ataxiaTemp.mnemPanicRooms[200]).toBe(2); expect(S.pulls[200]).toBe(0); expect(S._spentAgain[200]).toBeNil()
    local said; for _, r in ipairs(rows) do if has(r.why, "NOT going back in") then said = r.why end end
    expect(said).toContain("12 cycles made no progress, and we cannot stand in there")
    ataxiaTemp.mnemPanicRooms = nil
    -- In the room itself: one step out more, and next door gives the room to the sweep, also without a hit and run.
    hardRoom(); blow(4995); M.run.lives = 5
    S.pulls[200], S._spentAgain[200] = 4, 3
    expect((S._budgetSpent(200, { FIRE }, 1, false))).toBe(false)
    expect(S._spentAgain[200]).toBe(4); expect(S.pulls[200]).toBe(1); expect(S.noTactics[200]).toBeNil()
  end)
  -- An ordinary pull starts in the room, so only the room itself asks for its budget (the second review of v4.7.849: 40 of 40 pulls went in).
  it("an ordinary pull without progress ends too: after its fourth budget the way back in gives the room to the sweep", function()
    nextDoor()
    S.pulls[200], S._spentAgain[200], S._hitRun = nil, nil, nil
    local trips, left = 0, nil
    while trips < 40 and not left do
      trips = trips + 1
      S.pulls[200] = (S.pulls[200] or 0) + 1
      if S.pulls[200] > 3 then expect(S._budgetSpent(200, { FIRE }, 1, false)).toBe(false) end
      S.state, S.swarmRoom = "funnel", 200
      setRaw(9400); rows = {}
      expect(S._beginReenter()).toBe(true)
      left = S.state == "idle"
    end
    expect(trips).toBe(13); expect(left).toBe(true)
    expect(ataxiaTemp.mnemPanicRooms[200]).toBe(2); expect(S.pulls[200]).toBe(0); expect(S._spentAgain[200]).toBeNil(); expect(S.noTactics[200]).toBeNil()
    ataxiaTemp.mnemPanicRooms = nil
    S.swarmRoom, S._spentAgain[200] = 200, 4
    MAP.current = 200; expect(S._spentLeave()).toBe(false); MAP.current = 100 -- not from inside it
    S._spentAgain[200] = nil
  end)
  it("spent, we can stand: in place, as before", function()
    nextDoor({ big = 4995 })
    S.pulls[200] = 3; ataxiaTemp.magiKiteBlows = nil  -- a blow that we do not know
    S.onTick()
    expect(S.noTactics[200]).toBe(true); expect(S.state).toBe("reenter")
    expect(row("swarm", "hold", "3 hit-and-run cycles made no progress") ~= nil).toBe(true)
  end)
  it("a panic tumble that we took back is no flight: the room is fought in place as before", function()
    hardRoom()
    S.noTactics[200], S.pulls[200], S._spentAgain[200] = true, 4, 2
    S._noteEscape(200); expect(S.noTactics[200]).toBeNil()
    S._undoPanic(200, nil, nil)
    expect(S.noTactics[200]).toBe(true); expect(S.pulls[200]).toBe(4); expect(S._spentAgain[200]).toBe(2)
    S.noTactics[200] = nil; S._undoPanic(200, nil, nil); expect(S.noTactics[200]).toBeNil() -- once
    S.noTactics[200] = true; S._noteEscape(200); S._noteEscape(100); S._undoPanic(200, nil, nil); expect(S.noTactics[200]).toBeNil()
    S._spentAgain[200] = nil
  end)

  it("spent, and we can stand, or a blow is not known: the room is fought in place, as before; the same for the pull", function()
    nextDoor()
    expect(S._budgetSpent(200, { FIRE }, 1, true)).toBe(false)
    S.noTactics[200], S._spentAgain[200] = nil, nil
    expect(S._budgetSpent(200, { "unheard of" }, 1, true)).toBe(true); expect(S.noTactics[200]).toBe(true)
    S.noTactics[200] = nil
    expect(S._budgetSpent(200, {}, 0, true)).toBe(true); S.noTactics[200] = nil
    blow(1500, "small thing"); S._spentAgain[200] = nil
    expect(S._budgetSpent(200, { "small thing" }, 1, true)).toBe(true)  -- 3 x 1,500 of 9,400: we stand
    S.noTactics[200] = nil
    expect(S._budgetSpent(200, { "small thing" }, 5, true)).toBe(true)  -- four that we do not know
    hardRoom({ n = 3 }); blow(4995); M.run.lives = 5
    S.pulls[200] = 3
    expect(S._beginPull("s", "south", "n", 3, "pull")).toBe(true); expect(S.noTactics[200]).toBeNil(); expect(S.pulls[200]).toBe(1)
    hardRoom({ n = 3 }); S.pulls[200] = 3; ataxiaTemp.magiKiteBlows = nil
    expect(S._beginPull("s", "south", "n", 3, "pull")).toBe(false); expect(S.noTactics[200]).toBe(true)
  end)

  it("a room that we fought in place and had to flee gets its cycles back", function()
    hardRoom()
    S.noTactics[200], S.pulls[200], S._spentAgain[200] = true, 4, 3
    expect(has(S._hitRunRefusal(95), "no tactics in this room")).toBe(true)
    S._noteEscape(200)
    expect(S.noTactics[200]).toBeNil(); expect(S.pulls[200]).toBe(0); expect(S._spentAgain[200]).toBeNil()
    expect(has(S._hitRunRefusal(95), "no tactics in this room")).toBe(false)
    expect(row("swarm", "note", "we fought it in place and had to flee") ~= nil).toBe(true)
    S._noteEscape(100)                                  -- a room with its tactics: nothing said
    expect(#rows).toBe(1)
    S.noTactics[200], S._spentAgain[200] = true, 2
    S.onRipple()
    expect(S.noTactics[200]).toBeNil(); expect(S._spentAgain[200]).toBeNil()
  end)

  it("progress: the last target is gone and another stands in its place; not while it stands, and not with no target on record", function()
    local function judged(snap, here)
      hardRoom()
      ataxia.denizensHere, S.pulls[200], S._spentAgain[200] = here, 2, 1
      S.entrySnap[200] = snap
      target = 9002
      return S._pullProgress(200, 2, 0)
    end
    local two = { [9002] = "an assassin", [9003] = "an assassin" }
    expect(judged({ n = 2, id = 9001, hp = 60 }, two)).toBe(true)
    expect(S.pulls[200]).toBe(0); expect(S._spentAgain[200]).toBeNil()
    expect(row("swarm", "hit-and-run continues", "the last target is gone") ~= nil).toBe(true)
    expect(judged({ n = 2, id = 9001, hp = 60 }, { [9001] = "an assassin", [9002] = "an assassin" })).toBe(false)
    expect(judged({ n = 2 }, two)).toBe(false)
  end)

  it("a pull decided with a target of the last room remembers nobody, so his absence is no progress", function()
    hardRoom(); target = 4711
    S.onVitals()
    expect(S.entrySnap[200].id).toBeNil()
    S.decorate("attack", ";", "kill 9001")
    target = 9001
    S.decorate("attack", ";", "kill 9001")              -- no pull is armed any more: the record stays
    expect(S._hitRun.hitTarget).toBe(4711)
  end)

  it("the basher turned to another one: the hit goes to that one; to the last one when the new one is not in there", function()
    nextDoor({ n = 2 }); target = 9002
    S.onTick()
    expect(entry()).toBe("stand/n/kill 9002/stand/s")
    expect(S._hitRun.hitTarget).toBe(9001); expect(S._hitRun.aim).toBe(9002)
    expect(row("swarm", "in, hit, out", "left out: at a lesser fire elemental now") ~= nil).toBe(true)
    at(200); ataxia.denizensHere = { [9001] = "a lesser fire elemental", [9002] = "a lesser fire elemental" }; target = 9001
    S.onVitals()
    expect(S.entrySnap[200].id).toBe(9002)              -- progress is measured on the one that the hit goes to
    nextDoor({ n = 2 }); target = 4711
    S.onTick()
    expect(entry()).toBe("stand/n/kill 9001/stand/s")
  end)

  it("both are gone: the best of those we saw in there, a spawn before the others", function()
    local left = { [9005] = "a barrow bat", [9004] = "a manifested nightmare", [9003] = "a barrow bat" }
    local function gone() ataxia.denizensHere = left end
    nextDoor({ leave = gone }); S.onTick()
    expect(entry()).toBe("stand/n/kill 9003/stand/s")   -- nothing known: the first by number
    local affix, prio = M.spawnAffixOf, ataxiaTargetPrio
    M.spawnAffixOf = function(name) return has(name, "nightmare") and "Dreambound" or nil end
    nextDoor({ leave = gone }); S.onTick()
    M.spawnAffixOf = affix
    expect(entry()).toBe("stand/n/kill 9004/stand/s")
    ataxiaTargetPrio = { pick = function(c) return c[#c] end }
    nextDoor({ leave = gone }); S.onTick()
    ataxiaTargetPrio = prio
    expect(entry()).toBe("stand/n/kill 9005/stand/s")
  end)

  it("what is for one denizen only does not go to another: a killing blow, a shield strip, a text with a third one", function()
    local function aimed(hit, kept, mine)
      hardRoom(); target = mine or 9002
      S._hitRun = { room = 200, hit = hit, hitTarget = kept or 9001, hitAt = clock, seen = { [9001] = true, [9002] = true }, names = {} }
      ataxiaTemp.mnemLastHit = nil
      local id, text = S._hitRunAim()
      return id and text or "no: " .. tostring(text)
    end
    expect(aimed("purge;secrete camus;garrote 9001")).toBe("purge;secrete camus;garrote 9002")
    expect(aimed("reap 9001;falcon rake 9001;combination 9001 slice smash")).toBe("reap 9002;falcon rake 9002;combination 9002 slice smash")
    expect(aimed("wield left staff569815;wield right shield45368;staff cast horripilation at 9001")).toBe("wield left staff569815;wield right shield45368;staff cast horripilation at 9002")
    expect(aimed("wield bastard123456;slaughter 9001 speed")).toBe("wield bastard123456;slaughter 9002 speed")
    expect(aimed("garrote 77", 77)).toBe("garrote 9002") -- a short id
    expect(aimed("spend 1500 at 9001 for 3")).toBe("spend 1500 at 9002 for 3") -- a number that is no denizen of the room (synthetic text)
    expect(aimed("arc")).toBe("arc"); expect(aimed("frenzy")).toBe("frenzy")
    for _, one in ipairs({ "bisect 9001", "devour 9001", "flay 9001 shield", "razeslash 9001", "raze 9001", "purge;secrete camus",
      "thrash 9001;bisect 9001", "falcon rake 9001;devour 9001", "thrash 9001;flay 9001 shield" }) do -- never the battlerage or the pet order alone
      expect(aimed(one)).toBe("no: the kept hit is for 9001 only, and the target is 9002 now")
      expect(aimed(one, 9001, 9001)).toBe(one)          -- at the same one it goes in as it is
    end
    mnemThunderclap = true                              -- BISECT is the ordinary swing then
    local thunder = aimed("falcon rake 9001;bisect 9001"); mnemThunderclap = nil
    expect(thunder).toBe("falcon rake 9002;bisect 9002")
  end)

  it("a strip or a killing blow is for one: the last ordinary swing goes in its place", function()
    local function aimed(o)
      hardRoom(); target = o.mine or 9001; ataxiaBasher.shielded = o.shielded
      S._hitRun = { room = 200, hit = o.hit, hitTarget = 9001, hitAt = clock, hitStrip = o.strip, seen = { [9001] = true, [9002] = true }, names = {} }
      ataxiaTemp.mnemLastHit = { hit = "purge;secrete camus;bite 9001", target = 9001, at = clock - 5, class = gmcp.Char.Status.class }
      local id, text, _, swing = S._hitRunAim()
      ataxiaBasher.shielded = nil
      return id .. " " .. text, swing
    end
    expect(aimed({ hit = "carve 9001 speed", strip = true, mine = 9002 })).toBe("9002 purge;secrete camus;bite 9002") -- any class's strip, by the round
    expect(aimed({ hit = "falcon rake 9001;devour 9001", mine = 9002 })).toBe("9002 purge;secrete camus;bite 9002")
    local text, swing = aimed({ hit = "carve 9001 speed", strip = true })
    expect(text).toBe("9001 purge;secrete camus;bite 9001"); expect(swing).toBe(true)   -- the shield is down
    expect(aimed({ hit = "carve 9001 speed", strip = true, shielded = true })).toBe("9001 carve 9001 speed") -- it is up: strip again
    expect(aimed({ hit = "bite 9001" })).toBe("9001 bite 9001")
    nextDoor({ hit = "carve 9001 speed" })              -- the whole way: it is this cycle's hit from here on
    S._hitRun.hitStrip = true; ataxiaTemp.mnemLastHit = { hit = "bite 9001", target = 9001, at = clock, class = gmcp.Char.Status.class }
    S.onTick()
    expect(entry()).toBe("stand/n/bite 9001/stand/s"); expect(S._hitRun.hit).toBe("bite 9001"); expect(S._hitRun.hitStrip).toBeNil()
  end)

  -- The pull's own round through S.decorate, then what the way in would carry: the text, true for the last swing, the mark. `mine`: the target by then.
  local function keptRound(round, last, mine)
    S.state, S.swarmRoom, M.map.current, S.backShort, ataxiaTemp.swarmPullDir = "pulling", 200, 200, "s", "s"
    S._hitRun = { room = 200 }
    S.decorate("attack", ";", round)
    ataxiaTemp.mnemLastHit = last and { hit = last, target = 9001, at = clock - 5, class = gmcp.Char.Status.class } or nil
    S._hitRun.seen = { [mine or 9001] = true, [9002] = true }
    S._hitRun.names = { [mine or 9001] = "a guard", [9002] = "a guard" }
    target = mine or 9001
    local id, text, _, swing = S._hitRunAim()
    return id and id .. " " .. text or "nothing", swing, S._hitRun.hitBlank
  end

  it("a round with no blow at a denizen is no hit: the last swing goes in its place (v4.7.859)", function()
    local function kept(round, last, mine) hardRoom(); return keptRound(round, last, mine) end
    for _, round in ipairs({ "weave secondskin", "psi transcend;weave secondskin", "dance hawkstep", "tailsweep", "stand;wield shield;swiftcurse" }) do
      local text, swing, blank = kept(round, "kill 9001")
      expect(text).toBe("9001 kill 9001"); expect(swing).toBe(true); expect(blank).toBe(true)
      expect(kept(round)).toBe("9001 " .. round)        -- no last swing: as before
    end
    local class, slots = gmcp.Char.Status.class, ataxiaBasher.battlerage -- a battlerage in front of it is no swing, a Bard's CYCLONE neither (in no slot)
    for c, round in pairs({ Bard = "cyclone 9001;dance hawkstep", Psion = "psi barbedblade 9001;weave secondskin" }) do
      hardRoom(); gmcp.Char.Status.class, ataxiaBasher.battlerage = c, { Psion = { small = "psi barbedblade 9001" } }
      expect((keptRound(round, "kill 9001"))).toBe("9001 kill 9001")
    end
    gmcp.Char.Status.class, ataxiaBasher.battlerage = class, slots
    -- A round that nobody knows is a hit: one with no target in its text can hit everybody.
    for _, round in ipairs({ "bite 9001", "arc", "frenzy", "bisect 9001", "sketch uruz on ground;combination 9001 slice smash", "elemental surge", "educe salt",
      "kai choke 9001", "hyena maul 9001", "breathstorm", "chrono deteriorate 9001", "some new thing", "weave secondskin;some new thing" }) do
      local text, swing, blank = kept(round, "kill 9001")
      expect(text).toBe("9001 " .. round); expect(swing).toBeNil(); expect(blank).toBeNil()
    end
    -- The target turned to another one: a hit on the whole room goes in as it is, a round with no blow and no last swing at the new one.
    expect(kept("wield left staff1;elemental surge", "kill 9001", 9002)).toBe("9002 wield left staff1;staff cast horripilation at 9002") -- one left (v4.7.860)
    expect(kept("wield shield;educe salt", "kill 9001", 9002)).toBe("9002 wield shield;educe salt")
    S._hitRun.hit, S._hitRun.hitBlank, ataxiaTemp.mnemLastHit = "kai rest 9001", true, nil
    local id, text = S._hitRunAim()
    expect(id .. " " .. text).toBe("9002 kai rest 9002")
    nextDoor({ hit = "weave secondskin" })              -- the whole way, S.decorate to the entry: the swing is this cycle's hit from here on
    expect(S._hitRun.hitBlank).toBe(true)
    ataxiaTemp.mnemLastHit = { hit = "kill 9001", target = 9001, at = clock, class = gmcp.Char.Status.class }
    S.onTick()
    expect(entry()).toBe("stand/n/kill 9001/stand/s"); expect(S._hitRun.hit).toBe("kill 9001"); expect(S._hitRun.hitBlank).toBeNil()
  end)

  -- v4.7.860: a stormhammer names three denizens, and a surge wants two. Until then the first of the three dead was "the kept hit is for 9001 only" and we
  -- went in with nothing; with the others dead it went at one denizen, 4.69 s (OURS) against the staffcast's 1.56 s.
  it("a kept Magi room cast is counted again for those who still live in there", function()
    local STORM, SURGE = "wield left staff1;cast stormhammer at 9001 and 9002 and 9003", "wield left staff1;elemental surge"
    local function aimed(hit, mine, alive, own)
      hardRoom(); target = mine
      local pets, here, cur = ataxiaBasher_isOwnDenizen, ataxia.denizensHere, M.map.current
      ataxiaBasher_isOwnDenizen = function(name) return name == "a blazing ashbeast" end
      ataxia.denizensHere, M.map.current = {}, 200
      for id = 9001, 9005 do ataxia.denizensHere[tostring(id)] = id == own and "a blazing ashbeast" or "a guard " .. id end
      S._hitRun = { room = 200, hit = hit, hitTarget = 9001, hitAt = clock, gone = {} }
      expect(S._hitRunNoteRoom()).toBe(true)              -- the real note of who stands there: `seen` has our ashbeast, `names` does not
      expect(S._hitRun.seen[own or 9001]).toBeTrue()
      for id = 9001, 9005 do if not alive[id] then S._hitRun.gone[id] = clock end end
      ataxia.denizensHere, M.map.current = here, cur
      ataxiaTemp.mnemLastHit = nil
      local id, text = S._hitRunAim()
      ataxiaBasher_isOwnDenizen = pets
      return tostring(id) .. " " .. tostring(text)
    end
    local function of(...) local o = {}; for _, id in ipairs({ ... }) do o[id] = true end return o end
    -- all alive, at the same one: the same text; the first dead: three of those who live
    expect(aimed(STORM, 9001, of(9001, 9002, 9003))).toBe("9001 " .. STORM)
    expect(aimed(STORM, 9002, of(9002, 9003, 9004, 9005))).toBe("9002 wield left staff1;cast stormhammer at 9002 and 9003 and 9004")
    expect(aimed(STORM, 9001, of(9001, 9002, 9004))).toBe("9001 wield left staff1;cast stormhammer at 9001 and 9002 and 9004")
    -- under three: the staffcast, also at the same one
    expect(aimed(STORM, 9002, of(9002, 9003))).toBe("9002 wield left staff1;staff cast horripilation at 9002")
    expect(aimed(STORM, 9001, of(9001))).toBe("9001 wield left staff1;staff cast horripilation at 9001")
    expect(aimed(STORM, 9002, of(9002, 9003, 9004), 9004)).toBe("9002 wield left staff1;staff cast horripilation at 9002") -- the ashbeast is no third
    -- the surge from two on
    expect(aimed(SURGE, 9001, of(9001, 9002))).toBe("9001 " .. SURGE)
    expect(aimed(SURGE, 9002, of(9002, 9003))).toBe("9002 " .. SURGE)
    expect(aimed(SURGE, 9001, of(9001))).toBe("9001 wield left staff1;staff cast horripilation at 9001")
    expect(aimed(SURGE, 9001, of(9001, 9002), 9002)).toBe("9001 wield left staff1;staff cast horripilation at 9001") -- nor a second
    -- no Magi's piece: untouched at the same one
    expect(aimed("falcon rake 9001;combination 9001 slice smash", 9001, of(9001))).toBe("9001 falcon rake 9001;combination 9001 slice smash")
  end)

  it("a kept surge with no ashbeast here goes in as the staffcast (the second review of v4.7.859)", function()
    hardRoom(); gmcp.Char.Status.class = "Magi"
    local boon = magiKkractle
    magiKkractle = true
    local got = {}
    for _, try in ipairs({ {}, { away = true }, { restUntil = clock + 5 } }) do
      ataxiaTemp.surgeTry = try
      got[#got + 1] = (ataxiaBasher_refreshHit("wield left staff1;elemental surge", clock - 5, 9002))
    end
    magiKkractle = boon
    expect(table.concat(got, " | ")).toBe("wield left staff1;elemental surge | wield left staff1;staff cast horripilation at 9002 | wield left staff1;staff cast horripilation at 9002")
  end)

  -- The review of v4.7.859: rounds typed by hand did not show that a Magi's surge counted as no blow. So the rounds come from the builders.
  it("the rounds that the classes really build: which of them are a hit", function()
    local names = { "magiKkractle", "mnemPurifyingSalt", "mnemKaiUnleashed", "dragonSweep", "dragonRampage", "infArmyOfDead", "mnemSongstep", "shaman", "curseCharge",
      "swiftcursing", "getDragonBreath", "ataxiaBasher_bardDancePick" }
    local was = {}
    for _, n in ipairs(names) do was[n] = _G[n] end
    local knight, stance, form, kata = ataxia.vitals.knight, ataxia.vitals.stance, ataxia.vitals.form, ataxia.vitals.kata
    local got = {}
    local function try(class, set)
      world({ class = class, n = 3 })
      for _, n in ipairs(names) do if n ~= "getDragonBreath" and n ~= "ataxiaBasher_bardDancePick" then _G[n] = nil end end
      ataxiaBasher.battlerage = setmetatable({}, { __index = function() return {} end })
      ataxia.vitals.knight, ataxia.vitals.stance, ataxia.vitals.form, ataxia.vitals.kata = "Dual Cutting", "None", "Rain", 0
      getDragonBreath, ataxiaTemp.class = function() return "dragonfire" end, class
      set()
      S.state, S.swarmRoom, M.map.current, S.backShort, ataxiaTemp.swarmPullDir = "pulling", 200, 200, "s", "s" -- the builders ask for the pull
      local round = _G[ataxiaBasher_bashingFuncs[class]]()
      local _, swing = keptRound(round, "kill 9001")
      got[#got + 1] = class .. ": " .. tostring(S._hitRun.hit):gsub("[;%s]+$", ""):match("[^;]*$") .. (swing and ", the last swing" or ", goes in")
    end
    local ok, no = pcall(function()
      try("Magi", function() magiKkractle = true end)
      try("Alchemist", function() mnemPurifyingSalt = true end)
      try("Monk", function() mnemKaiUnleashed, ataxiaBasher.monkMindCrush = true, "on" end)
      try("Psion", function() ataxiaTemp.psionSecondskinAt = nil end)
      try("Red Dragon", function() dragonSweep = true end)
      try("Red Dragon", function() dragonRampage = true end)
      try("Infernal", function() infArmyOfDead = true end)
      try("Apostate", function() infArmyOfDead = true end)
      try("Bard", function() mnemSongstep = true; ataxiaBasher_bardDancePick = function() return "hawkstep", true, "test" end end)
      try("Shaman", function() shaman, curseCharge = { spiritlore = { bashType = "swiftcurse" }, spiritisbound = function() return false end }, 0 end)
    end)
    for _, n in ipairs(names) do _G[n] = was[n] end
    ataxia.vitals.knight, ataxia.vitals.stance, ataxia.vitals.form, ataxia.vitals.kata = knight, stance, form, kata
    if not ok then error(no, 0) end
    expect(table.concat(got, "\n")).toBe(table.concat({ "Magi: elemental surge, goes in", "Alchemist: educe salt, goes in", "Monk: kai choke 9001, goes in",
      "Psion: weave secondskin, the last swing", "Red Dragon: tailsweep, the last swing", "Red Dragon: trample, the last swing", "Infernal: tyranny, the last swing",
      "Apostate: summon hands of the grave, the last swing", "Bard: blade flick 9001 nomos, goes in", "Shaman: swiftcurse, the last swing" }, "\n"))
  end)

  it("the last swing is the bare swing: no rider that costs equilibrium or balance, no battlerage, no strip, no killing blow", function()
    ataxiaBasher.battlerage = ataxiaBasher.battlerage or {}
    local slots = ataxiaBasher.battlerage.Serpent
    ataxiaBasher.battlerage.Serpent = { small = "thrash", large = "excoriate" }
    local class = gmcp.Char.Status.class
    gmcp.Char.Status.class = "Serpent"
    local function swing(hit) return (ataxiaBasher_swingOf(hit, 9001)) or "none" end
    local got = {}
    for i, hit in ipairs({ "conjure lightwall s;purge;secrete camus;bite 9001", "conjure lightwall s;;garrote 9001", "sketch uruz on ground;;combination 9001 slice smash",
      "reap 9001;falcon rake 9001;combination 9001 slice smash;thrash 9001", "educe iron 9001;wrack 9001 paralysis", "kai choke 9001; unwield all;combo 9001 sdk ucp ucp; ",
      "psi transcend;weave cleave 9001", "wield left staff569815;staff cast horripilation at 9001", "sketch uruz on ground;frenzy",
      "bisect 9001", "falcon rake 9001;devour 9001", "flay 9001 shield", "falcon rake 9001", "conjure lightwall s", "bite 9002", "" }) do got[i] = swing(hit) end
    mnemThunderclap = true; got[#got + 1] = swing("falcon rake 9001;bisect 9001"); mnemThunderclap = nil
    -- a Dragon's blast spends the breath and his round ends with the next one's summon: both stay; a summon alone is no swing (v4.7.849)
    got[#got + 1] = swing("overwhelm 9001;blast 9001;summon acid"); got[#got + 1] = swing("gut 9001;summon acid"); got[#got + 1] = swing("summon acid")
    ataxiaBasher.battlerage.Serpent, gmcp.Char.Status.class = slots, class
    expect(table.concat(got, " | ")).toBe(table.concat({ "purge;secrete camus;bite 9001", "garrote 9001", "combination 9001 slice smash", "combination 9001 slice smash",
      "educe iron 9001", "unwield all;combo 9001 sdk ucp ucp", "weave cleave 9001", "wield left staff569815;staff cast horripilation at 9001", "frenzy",
      "none", "none", "none", "none", "none", "none", "none", "bisect 9001", "blast 9001;summon acid", "gut 9001", "none" }, " | "))
  end)

  it("the real round of a crowded room, then DYING FAST: the way in carries the swing without the rune", function()
    world({ n = 3, off = true })
    mnemMightOfTheRunes, ataxia.vitals.knight = true, "SwordandShield"
    local uruz, rage = ataxiaBasher_rwUruz, ataxiaBasher.battlerage
    ataxiaBasher.battlerage = { Runewarden = { small = "collide", large = "onslaught", raze = "fragment" } }
    ataxiaBasher_rwUruz = function(sp) return "sketch uruz on ground" .. sp end
    ataxiaBasher_assembleAttack()
    ataxiaBasher_rwUruz, ataxiaBasher.battlerage = uruz, rage
    local round
    for _, c in ipairs(sent) do if has(c, "sketch uruz") then round = c end end
    expect(round ~= nil).toBe(true)                     -- the rune was in the round
    expect(has(ataxiaTemp.mnemLastHit.hit, "sketch")).toBe(false)
    expect(has(ataxiaTemp.mnemLastHit.hit, "9001")).toBe(true); expect(ataxiaTemp.mnemLastHit.class).toBe("Runewarden")
    local kept = ataxiaTemp.mnemLastHit
    ataxiaBasher.shielded = true; S.decorate("attack", ";", "combination 9001 raze smash"); ataxiaBasher.shielded = nil
    expect(ataxiaTemp.mnemLastHit).toBe(kept)           -- a round against a shield is not kept
  end)

  it("he 'cannot be seen' only until a later list of the room names him", function()
    nextDoor({ n = 2 }); S._hitRun.inHit, S.state = true, "pulling"
    S.onTargetMissing(); expect(S._hitRun.gone[9001]).toBe(clock)
    S.state, S._hitRun.inHit = "funnel", nil
    expect((S._hitRunAim())).toBe(9002)
    at(200); ataxia.denizensHere = { [9001] = "a lesser fire elemental", [9002] = "a lesser fire elemental" }
    ataxiaTemp.denizensRoomAt = clock; S._hitRunNoteRoom(); expect(S._hitRun.gone[9001]).toBe(clock) -- the list of that moment
    clock = clock + 2; ataxiaTemp.denizensRoomAt = clock; S._hitRunNoteRoom()
    expect(S._hitRun.gone[9001]).toBeNil(); expect((S._hitRunAim())).toBe(9001)
    ataxiaTemp.denizensRoomAt = nil
  end)

  -- T142. 2026-12-23 15:17:32.613 (OURS): "You have slain an imposing cockatrice." next door, and 3.2 s later "stand/n/reap 487450/.../bite 487450/stand/s".
  describe("our target dies next door while we wait (T142)", function()
    local FE = "a lesser fire elemental"
    local function short(name) line = "You have slain " .. name .. "."; matches = { line, name }; dofile(TRIG .. "mnemosyne/144_Slain_Away.lua"); line, matches = nil, nil end
    local function form() line = "A twisted nightmare forms in the wake of fresh death, nebulous dreamflames giving way to a haunting melody."
      matches = { line }; dofile(TRIG .. "mnemosyne/143_Nightmare_Forms.lua"); line, matches = nil, nil end
    it("the way in goes to another one, and the room is priced without him", function()
      nextDoor({ n = 3 }); expect((S._hitRunAim())).toBe(9001)
      short(FE)
      expect(S._hitRun.count).toBe(2); expect(#S._hitRun.kinds).toBe(2)
      expect((S._hitRunAim())).toBe(9002)
      expect(row("swarm", "note", "died next door: no hit goes in for it, 2 left in there") ~= nil).toBe(true)
      short(FE); expect(S._hitRun.count).toBe(2)          -- the same one is counted once
      S.onTick(); expect(entry()).toBe("stand/n/kill 9002/stand/s")
    end)
    it("the last one: no way in and no wait, on with the sweep", function()
      nextDoor()
      local arm, wait = S._armFunnelTimer, nil
      S._armFunnelTimer = function(sec) wait = sec end
      short(FE)
      S._armFunnelTimer = arm
      expect(S._hitRunEmptied()).toBe(true); expect(wait).toBe(0.15)
      S.onTick()
      expect(entry()).toBe("nothing"); expect(S.state).toBe("idle"); expect(S._hitRun).toBeNil()
      expect(row("swarm", "go on", "the room is empty") ~= nil).toBe(true)
    end)
    it("a nightmare of that kill is one more in there: the room is not empty, and nobody alive gives his place to it", function()
      nextDoor(); short(FE); form()
      expect(S._hitRun.count).toBe(1); expect(S._hitRun.kinds[1]).toBe("manifested nightmare"); expect(S._hitRunEmptied()).toBe(false)
      nextDoor({ n = 2 }); local was = S.entrySnap[200] and S.entrySnap[200].n
      short(FE); form()
      expect(S._hitRun.count).toBe(2); expect(table.concat(S._hitRun.kinds, ",")).toBe(FIRE .. ",manifested nightmare")
      expect(S.entrySnap[200] and S.entrySnap[200].n).toBe(was)
    end)
    it("nobody else: another kind, one we did not see in there, one who stands here, one below us, the room itself", function()
      local function none(why, f, name)
        nextDoor({ n = 2 }); f(); short(name or FE)
        local hr = S._hitRun
        if hr.count ~= 2 or #hr.kinds ~= 2 or (hr.gone and next(hr.gone)) then error(why .. ": count " .. tostring(hr.count), 0) end
      end
      none("another kind", function() end, "a disfigured ghost")
      none("not seen in there", function() target = 7777 end)
      none("stands here", function() ataxiaTemp.denizensRoom = 100; ataxia.denizensHere = { [9001] = FE } end)
      none("we fly", function() S.flying = true end); S.flying = nil
      none("in the room itself", function() at(200); ataxiaTemp.mnemRoomIds = nil end); at(100)
      nextDoor(); S._hitRun = nil; short(FE); expect(S._hitRun).toBeNil()
    end)
    it("the wrong one of his kind: the next list of the room makes him an aim again", function()
      nextDoor({ n = 2 }); short(FE); expect((S._hitRunAim())).toBe(9002)
      at(200); ataxia.denizensHere = { [9001] = FE }
      clock = clock + 2; ataxiaTemp.denizensRoomAt = clock; S._hitRunNoteRoom()
      expect(S._hitRun.count).toBe(1); expect((S._hitRunAim())).toBe(9001)
      ataxiaTemp.denizensRoomAt = nil
      at(100); ataxia.denizensHere = {}; ataxiaTemp.mnemRoomIds = nil
      short(FE)                                           -- now it is he
      expect(S._hitRun.count).toBe(0); expect(S._hitRunAim()).toBeNil()
    end)
    -- 2026-12-22 16:22:59.857 (OURS): "You have slain a cowled researcher." next door, and 2 ms later the priest's line; the next list of that room had one more.
    it("an affix whose kill calls a priest: he is no aim, but the room counts as before and is not called empty", function()
      local was = M.killCallsUncounted
      M.killCallsUncounted = function(name) expect(name).toBe(FE) return "Heretical" end
      nextDoor(); short(FE)
      expect(S._hitRun.count).toBe(1); expect(#S._hitRun.kinds).toBe(1); expect(S._hitRunEmptied()).toBe(false); expect(S._hitRunAim()).toBeNil()
      expect(row("swarm", "note", "the count stays 1, for Heretical can have called another one") ~= nil).toBe(true)
      S.onTick(); expect(has(entry(), "9001")).toBe(false)
      nextDoor({ n = 2 }); short(FE); expect(S._hitRun.count).toBe(2); expect((S._hitRunAim())).toBe(9002)
      form(); expect(S._hitRun.count).toBe(2); expect(table.concat(S._hitRun.kinds, ",")).toBe(FIRE .. ",manifested nightmare") -- in the victim's place, as before
      M.killCallsUncounted = was
    end)
    -- 2026-12-23 16:32:14.200 (OURS): the kill came 0.15 s before the queued entry ran.
    it("the entry is under way: nothing is sent, and back next door the cycle ends", function()
      nextDoor(); S.onTick()
      expect(S.state).toBe("pulling"); expect(entry()).toBe("stand/n/kill 9001/stand/s")
      local arm, wait = S._armFunnelTimer, nil
      S._armFunnelTimer = function(sec) wait = sec end
      sent = {}; short(FE)
      S._armFunnelTimer = arm
      expect(S.state).toBe("pulling"); expect(S._hitRun.count).toBe(0); expect(#sent).toBe(0); expect(wait).toBeNil()
      S._hitRunInLost("in and out", true); S.onTick()
      expect(S.state).toBe("idle"); expect(entry()).toBe("nothing")
    end)
    it("the others followed us and died here: his death ends the wait too", function()
      nextDoor({ n = 2 })
      S._hitRun.kinds, S._hitRun.names[9002], ataxiaTemp.mnemFunnelDead = { "barrow bat", FIRE }, "a barrow bat", { ["barrow bat"] = 1 }
      local arm, wait = S._armFunnelTimer, nil
      S._armFunnelTimer = function(sec) wait = sec end
      short(FE)
      S._armFunnelTimer = arm
      expect(S._hitRun.count).toBe(1); expect(wait).toBe(0.15)
    end)
    it("the health that a pair asked for goes with one of them; three that become two keep it until the new one is noted", function()
      nextDoor({ n = 2 }); ataxiaTemp.mnemRoundNeed = { room = 200, pct = 100, ripple = M.run.ripple }
      short("a disfigured ghost"); expect(ataxiaTemp.mnemRoundNeed ~= nil).toBe(true)
      short(FE); expect(ataxiaTemp.mnemRoundNeed).toBeNil()
      nextDoor({ n = 3 }); ataxiaTemp.mnemRoundNeed = { room = 200, pct = 100, ripple = M.run.ripple }
      short(FE); expect(S._hitRun.count).toBe(2); expect(ataxiaTemp.mnemRoundNeed.pct).toBe(100)
      nextDoor({ n = 2 }); ataxiaTemp.mnemRoundNeed = { room = 300, pct = 100, ripple = M.run.ripple }   -- another room's
      short(FE); expect(ataxiaTemp.mnemRoundNeed ~= nil).toBe(true); ataxiaTemp.mnemRoundNeed = nil
    end)
    -- The review of 4.7.858: he followed us and died beside us, and `target` still names him.
    it("our target followed us and died here: the way in goes to another one, and the count stays for S._funnelAllDead", function()
      nextDoor({ n = 2 }); expect(target).toBe(9001)
      S.onSlain(9001, FE, nil, true)
      expect((S._hitRunAim())).toBe(9002); expect(S._hitRun.count).toBe(2)
      S.onTick(); expect(entry()).toBe("stand/n/kill 9002/stand/s")
      -- not he: another kind (the id is only the basher's target), one we did not see in there, a kill in the room itself
      nextDoor({ n = 2 }); S.onSlain(9001, "a disfigured ghost"); expect((S._hitRunAim())).toBe(9001)
      nextDoor({ n = 2 }); S.onSlain(7777, FE); expect((S._hitRunAim())).toBe(9001)
      nextDoor({ n = 2 }); at(200); S.onSlain(9001, FE); expect((S._hitRunAim())).toBe(9001); at(100)
      nextDoor({ n = 2 }); S._hitRun = nil; S.onSlain(9001, FE); expect(S._hitRun).toBeNil()
    end)
  end)

  it("a trip that left with no hit is over with the way in that carries one", function()
    nextDoor(); S._hitRun.outFirst = "DYING FAST"
    S.onTick()
    expect(entry()).toBe("stand/n/kill 9001/stand/s"); expect(S._hitRun.outFirst).toBeNil()
    nextDoor(); S._hitRun.outFirst = "DYING FAST"
    local send_ = S._hitRunSendInHit
    S._hitRunSendInHit = function() return false, "a fault" end
    S.onTick(); S._hitRunSendInHit = send_
    if S._hitRun then expect(S._hitRun.outFirst).toBe("DYING FAST") end -- not sent: as it was
  end)

  it("progress is read on the one that was hit, also when the basher has another target", function()
    hardRoom()
    S.entrySnap[200], S.pulls[200] = { n = 2, id = 9002, hp = 100 }, 2
    ataxia.denizensHere = { [9001] = "an assassin", [9002] = "an assassin" }; target = 9001
    local prio, left = ataxiaTargetPrio, 1
    ataxiaTargetPrio = { left = function(id) return id == 9002 and left or 1 end }
    local before_ = S._pullProgress(200, 2, 0); left = 0.93
    local after = S._pullProgress(200, 2, 0)
    ataxiaTargetPrio = prio
    expect(before_).toBe(false); expect(after).toBe(true)
  end)

  it("another denizen is hit only when the basher would attack him: the area's list, a spawn, not the ignored", function()
    local list, ignore, key = ataxiaBasher.targetList, ataxiaBasher.mobIgnore, ataxiaBasher_areaKey
    local function pick(targets, no)
      hardRoom(); target = 4711
      ataxiaBasher_areaKey = function() return "" end
      ataxiaBasher.targetList, ataxiaBasher.mobIgnore = targets and { [""] = targets }, no
      S._hitRun = { room = 200, hit = "kill 9001", hitTarget = 9001, hitAt = clock, seen = { [9007] = true, [9008] = true }, names = { [9007] = "a friendly old hermit", [9008] = "a barrow bat" } }
      ataxiaTemp.mnemLastHit = nil
      local id = S._hitRunAim()
      ataxiaBasher.targetList, ataxiaBasher.mobIgnore, ataxiaBasher_areaKey = list, ignore, key
      return tostring(id)
    end
    expect(pick({ "a barrow bat", keyword = "x" })).toBe("9008")
    expect(pick({ "a wyrm" })).toBe("nil")
    expect(pick(nil)).toBe("9007")
    expect(pick(nil, { "A friendly old hermit" })).toBe("9008")
  end)

  it("a cycle that left with no hit of its own: the last swing serves for 120 s, but no strip and no killing blow", function()
    local function go(last, age, class)
      nextDoor()
      S._hitRun.hit, S._hitRun.hitTarget = nil, nil
      ataxiaTemp.mnemLastHit = last and { hit = last, target = 9001, at = clock - (age or 20), class = class or gmcp.Char.Status.class } or nil
      S.onTick()
      return entry()
    end
    expect(go("kill 9001")).toBe("stand/n/kill 9001/stand/s")
    expect(S._hitRun.hit).toBe("kill 9001"); expect(S._hitRun.hitTarget).toBe(9001) -- it is this cycle's hit now
    expect(go("kill 9001", 121)).toBe("stand/n"); expect(row("swarm", "hold", "no hit was recorded") ~= nil).toBe(true)
    expect(go(nil)).toBe("stand/n")
    expect(go("kill 9001", 5, "Blue Dragon")).toBe("stand/n") -- a swing of the class that we were
    hardRoom(); S.decorate("attack", ";", "kill 9001")  -- a round of a plain fight is kept too
    expect(ataxiaTemp.mnemLastHit.hit).toBe("kill 9001"); expect(ataxiaTemp.mnemLastHit.target).toBe(9001)
  end)

  it("30 s without a hard hit, but one in there has hit us that hard this ripple: the room is still hard", function()
    nextDoor(); clock = clock + 30
    local still, why = S._hitRunStill(200)
    expect(still).toBe(true); expect(why).toBe("lesser fire elemental in there has hit us for 4995")
    expect((S._hitRunStill(100))).toBe(false)           -- another room's
    S._hitRun.kinds = { "barrow bat" }
    expect((S._hitRunStill(200))).toBe(false)
    S._hitRun.kinds = { FIRE }
    M.run.ripple = 31
    expect((S._hitRunStill(200))).toBe(false)           -- a blow of the last ripple
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- v4.7.550: ACTIVATE BLOODSHIELD COSTS EQUILIBRIUM. The maintainer's screen, 2026-12-01 (Leviticus,
-- Magi; filed by the parent session as kb/raw/live/bloodshield_eq_2026-12-01.txt):
--   A crimson shield springs into existence around you, encasing your entire body.
--   (LEVI): BLOODSHIELD up -- blocks the NEXT attack.
--   Equilibrium used: 0.78s.
-- A command behind it in the same send waits for that equilibrium (a balance attack too: our
-- `touch tentacle` -> "You must regain equilibrium first." for the combo behind it,
-- kb/raw/logs/ours/2026-11-03_081009_Froedine.log:406-411). So the shield goes ALONE, and the charge
-- is spent by the raise line through the REAL trigger highlighting/038.
-- ---------------------------------------------------------------------------------------------
local TL = dofile("src_new/tests/trigger_lib.lua")
local RAISED_FILE = TRIG .. "highlighting/038_Bloodshield_Raised.lua"
local RAISED_LINE = "A crimson shield springs into existence around you, encasing your entire body."
local REFLECT_FILE = TRIG .. "magi_offense_tracking/025_Reflection_Cast.lua"
local REFLECT_LINE = "You cast a spell of reflection over yourself."
local SHIELD_ROUND = "queue addclearfull freestand activate bloodshield"
fg = fg or function() end
bg = bg or function() end
deselect = deselect or function() end

local function body(file)
  local fh = assert(io.open(file, "r"))
  local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(assert(src:match("%]%]%-%-\r?\n(.*)$"), "no header: " .. file), file))
end
-- One game line through a REAL trigger's pattern (wrapped as the server does) and body.
local function deliver(file, text)
  local hit = false
  for _, r in ipairs(TL.wrap(text, 119)) do
    if TL.anyMatches(TL.patterns(file), r) then
      line, matches = r, { r }
      body(file)()
      hit = true
    end
  end
  return hit
end
local function charge()
  ataxiaBasher.bloodMaiden, ataxiaTemp.bloodshieldReady = true, true
  ataxiaBasher.targetList = ataxiaBasher.targetList or {} -- the live basher always has one
end
-- The round that went out: the last `queue addclearfull` line.
local function lastRound()
  for i = #sent, 1, -1 do
    if has(sent[i], "queue addclearfull") then return sent[i] end
  end
  return nil
end

describe("the bloodshield costs equilibrium: it goes alone (v4.7.550)", function()
  it("a hard-hit room: the round is the shield ALONE -- no attack behind it; the charge stays until the raise line", function()
    world({ class = "Magi", n = 2 })                 -- two: no reflection stand (bash reflect max 1)
    flare()
    clock = clock + 10
    setRaw(9000)
    charge()
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(lastRound()).toBe(SHIELD_ROUND)
    expect(sentHas("staff cast")).toBe(false)        -- the eq attack is not behind it
    for _, c in ipairs(sent) do                      -- in no chain at all
      if has(c, "bloodshield") then expect(c).toBe(SHIELD_ROUND) end
    end
    expect(ataxiaTemp.bloodshieldReady).toBe(true)
    expect(ataxiaTemp.bloodshieldSentAt ~= nil).toBe(true)
  end)

  it("REPLAY: the next rebuild before the raise line sends the same line again (the queue keeps it)", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    charge()
    ataxiaBasher_assembleAttack()
    local first = ataxiaTemp.bloodshieldSentAt
    clock = clock + 0.3
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(lastRound()).toBe(SHIELD_ROUND)
    expect(ataxiaTemp.bloodshieldSentAt).toBe(first) -- one clock for the run
  end)

  it("the real raise line: up, the cloak stays full (v4.7.815); the next round is the attack, with no shield", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    charge()
    ataxiaBasher_assembleAttack()
    expect(deliver(RAISED_FILE, RAISED_LINE)).toBe(true)
    expect(ataxiaTemp.bloodshieldUp).toBe(true)
    expect(ataxiaTemp.bloodshieldReady).toBe(true)
    expect(ataxiaTemp.bloodshieldSentAt).toBeNil()
    expect(echoed("BLOODSHIELD<reset> up")).toBe(true)
    sent = {}
    ataxiaBasher_assembleAttack()
    local r = lastRound() or ""
    expect(has(r, "staff cast")).toBe(true)
    expect(has(r, "bloodshield")).toBe(false)
  end)

  it("no raise line in 8 s of sends: said, a rest (v4.7.815), and the attack goes", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    charge()
    for _ = 1, 16 do                                 -- a rebuild every 0.5 s, the same line each time
      sent = {}
      ataxiaBasher_assembleAttack()
      expect(lastRound()).toBe(SHIELD_ROUND)
      clock = clock + 0.5
    end
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(ataxiaTemp.bloodshieldRestUntil).toBe(clock + 60)
    expect(echoed("never rose")).toBe(true)
    expect(has(lastRound() or "", "staff cast")).toBe(true)
  end)

  it("a round without the shield (the room calmed) restarts the clock: a queued one was wiped", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    charge()
    ataxiaBasher_assembleAttack()
    expect(ataxiaTemp.bloodshieldSentAt ~= nil).toBe(true)
    clock = clock + 31                               -- the hard hit leaves the 30 s window
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(has(lastRound() or "", "bloodshield")).toBe(false)
    expect(ataxiaTemp.bloodshieldSentAt).toBeNil()
    expect(ataxiaTemp.bloodshieldReady).toBe(true)   -- the charge is kept for the next big blow
  end)

  it("four target denizens (any class): the same -- the shield's own round, not a rider", function()
    world({ n = 4 })
    charge()
    ataxiaBasher.targetList = { [""] = { "a lesser fire elemental" } }
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(lastRound()).toBe(SHIELD_ROUND)
  end)

  it("hits that are not hard: the charge is kept", function()
    world({ class = "Magi", n = 2 })
    healthLost("Health lost: 2000 (fire).")
    clock = clock + 10
    setRaw(9000)
    charge()
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(sentHas("activate bloodshield")).toBe(false)
    expect(ataxiaTemp.bloodshieldReady).toBe(true)
  end)

  it("prone: the charge is kept (the cloak can eat it prone)", function()
    world({ class = "Magi", n = 2 })
    flare()
    clock = clock + 10
    setRaw(9000)
    ataxia.afflictions.prone = true
    charge()
    expect((ataxiaBasher_bloodshieldReady())).toBe(false)
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(sentHas("activate bloodshield")).toBe(false)
  end)

  it("a pull's hit waits (its step out rides it): no shield round in front of it (v4.7.543)", function()
    hardRoom({ class = "Magi", n = 2 })
    S.onVitals()                                     -- the hit and run's first cycle: a pull is pending
    expect(S.pullHitPending()).toBe(true)
    charge()
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(sentHas("activate bloodshield")).toBe(false)
    expect(sentHas("queue addclear free lvmove")).toBe(true) -- the pull went with its hit
    expect(ataxiaTemp.bloodshieldReady).toBe(true)
  end)

  it("the Magi stand outpaced: the reflection goes FIRST and alone; the shield follows in its hold", function()
    world({ class = "Magi" })
    setRaw(4000)                                     -- 42%: the stand starts
    charge()
    sent = {}
    ataxiaBasher_assembleAttack()
    expect(sentHas("cast reflection at me")).toBe(true)
    expect(sentHas("activate bloodshield")).toBe(false) -- nothing outpaced it yet
    clock = clock + 1
    healthLost("Health lost: 1500 (fire).")
    expect(ataxiaBasher_magiReflectOutpaced()).toBeNil() -- one blow in the gap is the design
    clock = clock + 1
    healthLost("Health lost: 1500 (fire).")
    expect(ataxiaBasher_magiReflectOutpaced() ~= nil).toBe(true)
    sent = {}
    ataxiaBasher_assembleAttack()                    -- still the cast phase: outpaced
    local r = lastRound() or ""
    expect(has(r, "cast reflection at me")).toBe(true)
    expect(has(r, "bloodshield")).toBe(false)        -- never in front of the cast
    expect(ataxiaTemp.bloodshieldReady).toBe(true)
    -- The reflection rises (the real trigger 025): the gap it closed was outpaced.
    clock = clock + 1
    expect(deliver(REFLECT_FILE, REFLECT_LINE)).toBe(true)
    expect(ataxiaBasher_magiReflectPhase()).toBe("up")
    expect(ataxiaBasher_magiReflectOutpaced()).toBeNil() -- counted afresh from this rise
    expect(ataxiaBasher_magiReflectLastGap() ~= nil).toBe(true)
    sent = {}
    ataxiaBasher_assembleAttack()                    -- the hold: our equilibrium idles
    expect(lastRound()).toBe(SHIELD_ROUND)
    expect(sentHas("staff cast")).toBe(false)        -- the hold sends no attack
    expect(deliver(RAISED_FILE, RAISED_LINE)).toBe(true)
    sent = {}
    ataxiaBasher_assembleAttack()                    -- shield up, reflection up: nothing goes out
    expect(sentHas("activate bloodshield")).toBe(false)
    expect(sentHas("staff cast")).toBe(false)
  end)

  it("a reflection standing over a gap that was NOT outpaced: no bloodshield", function()
    world({ class = "Magi" })
    flare()
    clock = clock + 10
    setRaw(9000)
    ataxiaTemp.magiReflect = { phase = "up", since = clock, phaseAt = clock, upAt = clock }
    expect(ataxiaBasher_bloodshieldWanted()).toBeNil()
    ataxiaTemp.magiReflect = nil
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- BRAVADO HAS NO HIT RECORD (the death of 2026-12-04, wade 45). "Perpetually reckless": the game
-- printed no `Health lost:` line and every prompt read 100%, so the bar of 4000 was never met. One
-- boss (Celepharn) was fought in place from 09:45:22.7 ("clearing this room (1 denizen(s))" at 23.2)
-- to the death at 09:45:43.4. Now 10 s of fighting in the room stand for the bar.
-- Review 2026-12-07: `S` is saved, and the saved file merges back on sysLoadEvent, after the clear at load. The cycle of the
-- last session then came back, and the side panel said "HIT AND RUN" for the rest of the session.
describe("hit and run: a load forgets the last session's cycle", function()
  it("sysLoadEvent clears _hitRun and _hitRunLeaving", function()
    S._hitRun, S._hitRunLeaving = { room = 1 }, { why = "x" }
    local wasW, wasSeen = S.wallRaised, S.wallSeenAt
    S.wallRaised, S.wallSeenAt, S.wallOrder = { [200] = "east", [300] = "north" }, {}, { room = 200, dir = "east", at = 50 }
    mock.named_handlers["sysLoadEvent"][SWARM_LOAD_H]("sysLoadEvent") -- the id lives on ataxiaTemp (escape bound)
    expect(S._hitRun).toBeNil()
    expect(S._hitRunLeaving).toBeNil()
    expect(S.wallOrder).toBeNil()                      -- an order of a wall goes with its note; a wall that the game showed stays
    expect(S.wallRaised[200]).toBeNil()
    expect(S.wallRaised[300]).toBe("north")
    S.wallRaised[200], S.wallSeenAt[200], S.wallOrder = "east", 51, { room = 200, dir = "east", at = 50 }
    mock.named_handlers["sysLoadEvent"][SWARM_LOAD_H]("sysLoadEvent")
    expect(S.wallRaised[200]).toBe("east")
    S.wallRaised, S.wallSeenAt = wasW, wasSeen
  end)
end)

describe("hit and run: Bravado, blind, a lone boss", function()
  local function bravadoRoom(stampRoom)
    world({ ripple = 45 })
    ataxia.denizensHere = { ["9001"] = "Celepharn, High Priest of Life" }
    mnemBravado = true
    M.explore.fightingRoom, M.explore.fightingAt = stampRoom or 200, clock
  end
  local function done()
    mnemBravado = false
    M.explore.fightingRoom, M.explore.fightingAt = nil, nil
  end

  it("no hit recorded, a false 100%: 9 s nothing, at 10 s the cycle starts and says why", function()
    bravadoRoom()
    clock = clock + 9
    S.onVitals()
    expect(S.state).toBe("idle")
    clock = clock + 1
    local applies, _, _, why = S._hitRunApplies()
    expect(applies).toBe(true)
    expect(has(why, "Bravado: health unknown, 10s in the room")).toBe(true)
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(ataxiaTemp.swarmPullDir).toBe("s")          -- the next round carries the hit, then the step out
    expect(row("swarm", "hit and run", "Bravado: health unknown") ~= nil).toBe(true)
    done()
  end)

  it("without Bravado the same 10 s change nothing (the bar still decides)", function()
    bravadoRoom()
    mnemBravado = false
    clock = clock + 10
    S.onVitals()
    expect(S.state).toBe("idle")
    expect((S._hitRunApplies())).toBe(false)
    done()
  end)

  it("the stamp is another room's: no clock here", function()
    bravadoRoom(100)
    clock = clock + 10
    expect((S._hitRunApplies())).toBe(false)
    done()
  end)

  -- Next door (S._hitRunGoIn asks S._hitRunStill): no hit is recorded under Bravado, so "the hits are no longer hard" cannot
  -- be read. The room that the explorer fought in stays a cycle (merged into v4.7.619 on top of the room-rate rule).
  it("next door, the fought room still calls for the cycle under Bravado, and not without it", function()
    bravadoRoom()
    local still, why = S._hitRunStill(200)
    expect(still).toBe(true)
    expect(why).toBe("Bravado: health unknown")
    expect((S._hitRunStill(100))).toBe(false)         -- another room
    mnemBravado = false
    expect((S._hitRunStill(200))).toBe(false)
    done()
  end)
end)

end)

if K and K.active and K.active() then pcall(K.stop, "test end") end
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
