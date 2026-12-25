-- test_low_and_crowded_2026_12_24.lua -- low, with two or more denizens here: neither "we already left one room" nor "the swarm follows every
-- retreat" keeps us in a room below ripple 50 (mnemosyne/009 S._lowCrowd, board q45, ledger T83).
--
-- Every retreat here goes in through the real entry points (S.onVitals, the arrival handler on gmcp.Room, S.onTick), never by a latch set by hand:
-- three earlier versions of these rules worked only in tests that set the state themselves (docs/reviews/rca-deaths-below-50-2026-12-23.md).
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/009, 018 (the harness of test_unguarded_rules_2026_12_24.lua).

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 70000
getEpoch = function() return clock end

local echoes, sent, rows = {}, {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
-- No shield can protect us in these cases (standOn() asks for one). Without this the function that another test file left behind answered.
function ataxiaBasher_canShield() return false end
local realContains = table.contains
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
send = function(c) sent[#sent + 1] = tostring(c) end
local timers = {}
tempTimer = function(sec, fn) timers[#timers + 1] = { sec = sec, fn = fn }; return #timers end
killTimer = function() end
local handlers = {}
registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn; return ev end
killAnonymousEventHandler = function() return true end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })

gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = { hp = 9400, maxhp = 9400, bal = "1", eq = "1" }, Defences = {} } }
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
local lava, lavaEdge, ticks = {}, {}, {}
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 30 },
  explore = { on = true, fromRoom = 100, fromDir = "n", lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() return nil end,
  _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end,
  _denizenCount = count,
  _scheduleTick = function(d) ticks[#ticks + 1] = d or 0 end,
  _tacticalArm = function() end,
  _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end,
  roomIsLava = function(k) return lava[k] == true end,
  roomLava = function() return lava[MAP.current] == true end,
  edgeIsLava = function(_, dir) return lavaEdge[MAP.normDir(dir)] == true end,
}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, p in ipairs({ "ataxia/003_Queueing_Related", "basher/001_Bashing_Functions", "basher/002_Class_Bashing", "basher/003_Bash_Stats_Functions",
                     "basher/005_Falcon_Cooldowns", "basher/011_Battlerage_Ready_Lines", "basher/017_Magi_Reflection", "mnemosyne/009_Swarm_Tactics",
                     "mnemosyne/018_Magi_Kite" }) do
  local okL, errL = pcall(dofile, SCR .. p .. ".lua")
  if not okL then error("failed to load " .. p .. ": " .. tostring(errL), 0) end
end
local M = ataxia.mnemosyne
local S, K = M.swarm, M.magiKite
function ataxiaBasher_assembleBattlerage() return "" end
ataxiaBasher_magiStormPrep = function() end
ataxiaBasher_magiShouldBloodboil = function() return false end
ataxiaBasher_validTargets = function() return 0 end

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function sentHas(part)
  for _, c in ipairs(sent) do if has(c, part) then return true end end
  return false
end
local function row(act, part)
  for _, r in ipairs(rows) do
    if r.sys == "swarm" and (act == nil or r.act == act) and (part == nil or has(r.why, part)) then return r end
  end
  return nil
end
local function setHp(pct)
  local hp = math.floor(9400 * pct / 100)
  ataxia.vitals.hp, ataxia.vitals.maxhp, ataxia.vitals.hpp = hp, 9400, pct
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = hp, 9400
end
local function at(room) MAP.current, gmcp.Room.Info.num = room, room end
-- Replace fields of a table for one call, and put them back whatever happens.
local function with(t, fields, fn)
  local old = {}
  for k in pairs(fields) do old[k] = t[k] end
  for k, v in pairs(fields) do t[k] = v end
  local r = { pcall(fn) }
  for k in pairs(fields) do t[k] = old[k] end
  if not r[1] then error(r[2], 0) end
  return r[2], r[3], r[4]
end
local YES, NO = function() return true end, function() return false end
local function standOn() ataxiaBasher.lastStand = nil end

-- The fight room 200; the cleared room 100 south of it, where we came from; `side`: one more cleared room, 300, to the east.
local function world(opts)
  opts = opts or {}
  clock = clock + 1000
  if K.active() then K.stop("fixture") end
  ataxiaTemp = { denizenState = {} }
  S.onRipple()
  ataxiaTemp = { denizenState = {} }
  bashStats = {}
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  S._lastEmergencyAt, S._lastDisengageAt, S._lastPanicAt, S._dyingFastAt, S._leftAt = nil, nil, nil, nil, nil
  S.state, S.mode, S._hitRun, S._lockReturn, S._retreat, S.retreatSpentAt, S._fled = "idle", nil, nil, nil, nil, nil, nil
  S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort, S.backLong, S._escaping, S._escapeStartedAt = nil, nil, nil, nil, nil, nil, nil
  S.recoverGround, S.recoverStarted, S.recoverTarget, S._pendingFree, S._tumbleLeft = nil, nil, nil, nil, nil
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  cfg.swarm = { enabled = true, threshold = 3, hitRunRate = 0 }
  MAP.rooms = {
    [100] = { visited = true, exits = { north = 200 } },
    [200] = { visited = true, exits = { south = 100 } },
  }
  if opts.side then
    MAP.rooms[200].exits.east = 300
    MAP.rooms[300] = { visited = true, exits = { west = 200 } }
  end
  at(200)
  for k in pairs(lava) do lava[k] = nil end
  for k in pairs(lavaEdge) do lavaEdge[k] = nil end
  M.run.ripple, M.run.lives, M._heldBoons, M._inbound, M.run.boss = opts.ripple or 30, nil, nil, nil, nil
  M.runHasAffix = NO
  M.explore.on, M.explore.moving, M.explore.settling = true, nil, nil
  M.explore.fromRoom, M.explore.fromDir = 100, "n"
  gmcp.Room.Info.details = opts.outdoors and {} or { "indoors" }
  gmcp.Room.Info.name = nil
  gmcp.Char.Status.class = "Runewarden"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  -- No last stand (`bash laststand off`): what these cases ask is the way out where no shield can protect us. standOn() turns it on, as in the client.
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40, lastStand = false }
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxia.vitals.bal, ataxia.vitals.eq = true, true
  mnemRollHide, mnemTerrorSkies, mnemDeluge, magiHotSprings, mnemMaklaksPromise, mnemHaemophiliac = false, false, nil, nil, nil, nil
  S.pursuedAt, S.wallRaised, S.icyRooms = nil, {}, {}
  S.grounded, S.flying, S.flightConfirmed = nil, nil, nil
  ataxia.denizensHere = {}
  for i = 1, (opts.n or 1) do ataxia.denizensHere[9000 + i] = "a lesser fire elemental" end
  target = 9001
  setHp(opts.hp or 100)
  timers, ticks, sent, echoes, rows = {}, {}, {}, {}, {}
end

-- Four rooms in a row: 100 - 200 - 300 - 400 (100 south of 200; 300 east of it; 400 east of 300), all walked before. The fight starts in 200, we came from 100.
local function tower(opts)
  world(opts)
  MAP.rooms = {
    [100] = { visited = true, exits = { north = 200, east = 300 } },
    [200] = { visited = true, exits = { south = 100 } },
    [300] = { visited = true, exits = { west = 100, east = 400 } },
    [400] = { visited = true, exits = { west = 300, east = 500 } },
    [500] = { visited = true, exits = { west = 400 } },
  }
end
local function mobs(...)
  ataxia.denizensHere = {}
  for _, id in ipairs({ ... }) do ataxia.denizensHere[id] = "a lesser fire elemental" end
end
-- We land in `room` with the door `dir` behind us; who stands there now is `...`. The arrival handler and the tick run, as in the client: Mudlet raises
-- gmcp.Room before gmcp.Room.Info of the same message, so the map still names the old room there. `roomAgain`: a later gmcp.Room message comes too.
local roomAgain = true
local function arrive(room, dir, ...)
  handlers["gmcp.Room"]()
  M.explore.fromRoom, M.explore.fromDir = MAP.current, dir
  at(room)
  mobs(...)
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomClaimed, ataxiaTemp.denizensRoomAt = room, room, clock -- the room's own list (update_stuff/003)
  S.onRoomInfo()
  if roomAgain then handlers["gmcp.Room"]() end
end
local function land(room, dir, ...)
  arrive(room, dir, ...)
  S.onVitals(); S.onTick()
  clock = clock + 2                                        -- S.PURSUIT_SETTLE is 1.5 s
  S.onTick(); S.onVitals()
end
-- The health falls: the prompt of it, with nothing that we sent before in the way.
local function hurt(pct)
  clock = clock + 3                                        -- the ladder's own pause between two alarms is 2 s
  setHp(pct); sent, rows = {}, {}
  S.onVitals()
end
local function went(dir)
  for _, c in ipairs(sent) do
    local v = c:match("^setalias lvmove stand/(%a+) " .. dir .. "$")
    if v then return v end
  end
end
local function moved() return sentHas("lvmove") or sentHas("tumble") or sentHas("leap") or sentHas("cq all") end
local ONE, FOLLOWS = "we already left one room", "the swarm follows every retreat"

local ok, err = pcall(function()

describe("low, with two or more here: a way out goes although one is spent", function()
  -- Out of 200 at 30%, and three come along to 100: judged as followers, the one retreat spent.
  local function followed(opts)
    opts = opts or {}
    opts.hp, opts.n = 30, opts.n or 3
    tower(opts)
    S.onVitals()
    expect(went("s")).toBe("leap")
    setHp(100)
    land(100, "s", 9001, opts.n > 1 and 9002 or nil, opts.n > 2 and 9003 or nil)
    expect(S._retreatSpent()).toBe(true)
  end

  it("at 45% and dying fast it leaves again, and says why; at 46% it stays", function()
    with(_G, { ataxiaBasher_isDamageRateExtreme = YES }, function()
      followed(); expect((S._pursued())).toBe(true)
      hurt(46)
      expect(went("e")).toBeNil()
      expect(row("hold", FOLLOWS) ~= nil).toBe(true)
      followed()
      hurt(45)
      expect(went("e")).toBe("leap")
      expect(row("retreat anyway", "LOW") ~= nil).toBe(true)
    end)
  end)
  it("at 33% with no alarm of the rate it leaves again too", function()
    followed(); hurt(33)
    expect(went("e")).toBe("leap")
    expect(row("retreat anyway", "33% of our health and 3 of them here") ~= nil).toBe(true)
  end)
  it("two that came along lift \"we already left one room\" alone", function()
    followed({ n = 2 })
    expect((S._pursued())).toBe(false)                     -- two are no swarm
    hurt(33)
    expect(went("e")).toBe("leap")
    followed({ n = 2 }); cfg.swarm.leaveLow = 0
    hurt(33)
    expect(went("e")).toBeNil()
    expect(row("hold", ONE) ~= nil).toBe(true)
  end)
  it("one denizen is fought", function()
    followed({ n = 1 }); hurt(33)
    expect(went("e")).toBeNil()
    expect(row("hold", ONE) ~= nil).toBe(true)
  end)
  it("our own creature is no second denizen", function()
    local own = ataxiaBasher_isOwnDenizen
    with(_G, { ataxiaBasher_isOwnDenizen = function(n) return n == "a falcon" or (own and own(n)) end }, function()
      followed({ n = 1 }); ataxia.denizensHere[77] = "a falcon"; hurt(33)
      expect(went("e")).toBeNil()
    end)
  end)
  it("below ripple 50 only, and not where the ripple is not known", function()
    followed({ ripple = 49 }); hurt(33); expect(went("e")).toBe("leap")
    followed({ ripple = 50 }); hurt(33); expect(went("e")).toBeNil()
    followed(); setHp(33); expect((S._lowCrowd())).toBe(true); M.run.ripple = nil; expect(S._lowCrowd()).toBe(false)
  end)
  it("outside the tower, with the setting at 0 and with health not known (0) it says no", function()
    followed(); setHp(33); expect((S._lowCrowd())).toBe(true)
    ataxiaBasher.inMnemosyne = false; expect(S._lowCrowd()).toBe(false); ataxiaBasher.inMnemosyne = true
    cfg.swarm.leaveLow = 0; expect(S._lowCrowd()).toBe(false); cfg.swarm.leaveLow = 33; expect((S._lowCrowd())).toBe(true)
    setHp(34); expect(S._lowCrowd()).toBe(false); cfg.swarm.leaveLow = nil
    setHp(0); expect(S._lowCrowd()).toBe(false)
  end)
  it("the health is the one that the ladder reads: hidden behind a full prompt, the estimate counts", function()
    followed(); setHp(100)
    with(_G, { ataxia_healthHidden = function() return "recklessness" end, ataxia_effHpp = function() return 40 end }, function()
      expect((S._lowCrowd())).toBe(true)
    end)
    expect(S._lowCrowd()).toBe(false)
  end)

  it("Prey and a summoner refuse as before", function()
    followed(); M.runHasAffix = function(n) return n == "Prey" end
    hurt(33); expect(went("e")).toBeNil(); expect(row("hold", "Prey") ~= nil).toBe(true)
    M.runHasAffix = function() return false end
    followed(); S.onSummoned("a lesser fire elemental")
    hurt(33); expect(went("e")).toBeNil(); expect(row("hold", "fighting here") ~= nil).toBe(true)
  end)
  it("the way back into the room that we fled refuses as before", function()
    followed(); MAP.rooms[100].exits.east = nil            -- the only door is the one we came through
    hurt(33)
    expect(went("n")).toBeNil()
    expect(row("hold", "NOT leaving") ~= nil).toBe(true)
    expect(has(S._retreatBlock("n"), "the only way out is back into the room we just fled")).toBe(true)
  end)
  it("the door to those that did not come along refuses as before", function()
    tower({ hp = 30, n = 4 }); S.onVitals(); setHp(100)
    land(100, "s", 9001, 9002)                             -- 9003 and 9004 stayed in 200
    MAP.rooms[100].exits.east = nil; S._fled = nil
    hurt(33)
    expect(went("n")).toBeNil()
    expect(S._spentExemption()).toBe("low")
    expect(has(S._retreatBlock("n"), "back to 2 that did not follow")).toBe(true)
  end)
  it("the panic tumble goes by it, and not back into the room of the last panic", function()
    followed(); mnemRollHide = true
    setHp(33); clock = clock + 11
    expect(S.panicTumbleReady(33)).toBe("e")
    MAP.rooms[100].exits.east = nil
    ataxiaTemp.mnemPanicFrom = { room = 200, away = true, at = clock }
    local door = S._doorToTheRest
    with(S, { _doorToTheRest = function() return nil end, _fled = false }, function()
      local dir, why = S.panicTumbleReady(33)
      expect(dir).toBeNil(); expect(has(why, "back into the room we just fled")).toBe(true)
    end)
  end)
end)

describe("the limit: once in 15 s, from the arrival", function()
  local function twice()                                   -- 200 to 100, followed; at 33% on to 300, and the three come along again
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100)
    land(100, "s", 9001, 9002, 9003); hurt(33)
    expect(went("e")).toBe("leap")
    setHp(100); land(300, "e", 9001, 9002, 9003)
  end
  it("the same three do not walk us on: for 15 s we fight where we are, and after them it goes again", function()
    twice()                                                -- 2 s after the arrival
    hurt(33)                                               -- 5 s
    expect(went("e")).toBeNil()
    expect(row("hold", FOLLOWS) ~= nil).toBe(true)
    clock = clock + 6; hurt(33)                            -- 14 s
    expect(went("e")).toBeNil()
    hurt(33)                                               -- 17 s
    expect(went("e")).toBe("leap")
  end)
  it("counted from the arrival, not from the order; and the room that we left is no way round it", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100)
    land(100, "s", 9001, 9002, 9003); hurt(33); expect(went("e")).toBe("leap")
    clock = clock + 8; setHp(100)                          -- a slow way out: it lands 8 s after the order
    land(300, "e", 9001, 9002, 9003)
    clock = clock + 6; setHp(33)                           -- 16 s after the order, 8 s after the arrival
    expect(S._lowCrowd()).toBe(false)
    arrive(100, "w", 9001, 9002, 9003)                     -- and back where it began
    expect(S._lowCrowd()).toBe(false)
    clock = clock + 8
    expect((S._lowCrowd())).toBe(true)
  end)
  it("two that are no swarm: that retreat counts too", function()
    tower({ hp = 30, n = 2 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002); hurt(33)
    expect((S._pursued())).toBe(false); expect(went("e")).toBe("leap")
    setHp(100); land(300, "e", 9001, 9002); hurt(33)
    expect(went("e")).toBeNil(); expect(row("hold", ONE) ~= nil).toBe(true)
  end)
  it("a Roll Hide tumble that is still ours goes first, and spends nothing of it", function()
    tower({ hp = 30, n = 3 }); mnemRollHide = true
    S.onVitals(); setHp(100)
    with(S, { _tumbleUnused = YES }, function()
      land(100, "s", 9001, 9002, 9003); setHp(33); sent, rows = {}, {}
      expect((S._lowCrowd())).toBe(true)
      expect(S._spentExemption()).toBe("shed")
      S._spendExemption("e")
    end)
    expect(row("retreat anyway", "ROLL HIDE") ~= nil).toBe(true)
    expect(ataxiaTemp.mnemLow).toBeNil()
  end)
  it("in the pause the basher has the round: no escape mode, no hold of the swarm", function()
    twice(); hurt(33)
    expect(ataxiaTemp.escapeMode).toBeNil(); expect(ataxiaTemp.swarmHold).toBeNil(); expect(moved()).toBe(false)
  end)
  it("a leap that never ran spends nothing", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100)
    land(100, "s", 9001, 9002, 9003); hurt(33)
    expect(went("e")).toBe("leap")
    S.reset("test"); hurt(33)
    expect(went("e")).toBe("leap")
  end)
  it("the pause does not need the retreat's own record: an escape right after a landing keeps none", function()
    -- 2026-12-19 17:36:47: the last landing was not judged yet, so S._noteRetreat wrote no record for this escape, and none landed.
    tower({ hp = 30, n = 3 }); S.onVitals()
    arrive(100, "s", 9001, 9002, 9003); S.onVitals()
    clock = clock + 1; S.reset("test"); S._lastEmergencyAt = nil; sent = {}
    S.onVitals()                                           -- 1 s after the landing: S._retreat is still the first one
    expect(went("e")).toBe("leap")
    expect(S._retreat.from).toBe(200)
    land(300, "e", 9001, 9002, 9003); hurt(33)
    expect(went("e")).toBeNil()
  end)
  it("a step made long after the order starts no pause", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100)
    land(100, "s", 9001, 9002, 9003); hurt(33); expect(went("e")).toBe("leap")
    S.reset("test"); clock = clock + 16
    at(300); handlers["gmcp.Room"]()
    expect((S._lowCrowd())).toBe(true)
  end)
  it("a deadly room has no pause, and after a way out by low health one lethal hit still takes us on", function()
    twice(); ataxiaTemp.mnemRoomHits = { { t = clock + 2, amount = 6000, room = 300, who = "x" } }
    hurt(33); expect(went("e")).toBe("leap"); expect(row("retreat anyway", "DEADLY ROOM") ~= nil).toBe(true)
    twice()
    with(_G, { ataxiaBasher_biggestHitHere = function() return 5000, 1 end }, function() hurt(33) end)
    expect(went("e")).toBe("leap"); expect(row("retreat anyway", "LETHAL HIT") ~= nil).toBe(true)
    setHp(100); land(400, "e", 9001, 9002, 9003)
    with(_G, { ataxiaBasher_biggestHitHere = function() return 5000, 1 end }, function() hurt(33) end)
    expect(moved()).toBe(false)                            -- and after that one neither
  end)
  it("a retreat that a deadly room carries spends nothing of it", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002, 9003)
    ataxiaTemp.mnemRoomHits = { { t = clock + 2, amount = 6000, room = 100, who = "x" } }
    hurt(33)
    expect(went("e")).toBe("leap"); expect(row("retreat anyway", "DEADLY ROOM") ~= nil).toBe(true)
    expect(ataxiaTemp.mnemLow).toBeNil()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002, 9003) -- and with a lethal hit beside it
    ataxiaTemp.mnemRoomHits = { { t = clock + 2, amount = 6000, room = 100, who = "x" } }
    with(_G, { ataxiaBasher_biggestHitHere = function() return 5000, 1 end }, function() hurt(33) end)
    expect(went("e")).toBe("leap"); expect(ataxiaTemp.mnemLow).toBeNil()
  end)
  it("followed before, and the one retreat ours again: it leaves by the same rule, and that counts too", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002, 9003)
    expect((S._pursued())).toBe(true); S._restoreRetreat()
    hurt(33)
    expect(went("e")).toBe("leap")
    expect(row("retreat anyway", "leaving although they followed us before") ~= nil).toBe(true)
    setHp(100); land(300, "e", 9001, 9002, 9003); hurt(33)
    expect(went("e")).toBeNil()
  end)
end)

describe("the lethal hit lifts \"the swarm follows every retreat\" too (2026-12-11 09:51:16)", function()
  local function at60(biggest)                             -- at 60%, over the line of the rule above
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002, 9003)
    expect((S._pursued())).toBe(true)
    with(_G, { ataxiaBasher_biggestHitHere = function() return biggest, 1 end, ataxiaBasher_isDamageRateExtreme = YES }, function() hurt(60) end)
  end
  it("one attack here as big as our health: out; one point smaller: not", function()
    at60(5640); expect(went("e")).toBe("leap"); expect(row("retreat anyway", "LETHAL HIT") ~= nil).toBe(true)
    at60(5639); expect(went("e")).toBeNil(); expect(row("hold", FOLLOWS) ~= nil).toBe(true)
  end)
  it("a summoner still refuses", function()
    tower({ hp = 30, n = 3 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002, 9003)
    S.onSummoned("a lesser fire elemental")
    with(_G, { ataxiaBasher_biggestHitHere = function() return 9000, 1 end }, function() hurt(33) end)
    expect(went("e")).toBeNil()
  end)
end)

describe("after a tumble that shed them, who lives there is no follower (2026-12-11 14:35:19)", function()
  local function tumbled(opts)
    tower({ hp = 30, n = opts.left or 2 }); mnemRollHide = opts.roll ~= false
    S.onVitals()
    expect(went("s")).toBe(opts.roll ~= false and "tumble" or "leap")
    if opts.roll ~= false then S.onTumbleStart("s") end
    setHp(100); clock = clock + 4
    if opts.late then ataxiaTemp.swarmTumbleSentAt = nil end -- a tumble by hand: only the game's line says it
    arrive(100, "s", unpack(opts.there))
    S.onVitals()
    if opts.late then S.onShed() end
    clock = clock + 2; rows = {}
    S.onVitals(); S.onTick()
  end
  it("three that we never met are not \"the swarm followed\"", function()
    tumbled({ there = { 9101, 9102, 9103 } })
    expect((S._pursued())).toBe(false)
    expect(row("fight here", "the swarm followed the retreat")).toBeNil()
  end)
  it("the shed line alone is enough", function()
    tumbled({ there = { 9101, 9102, 9103 }, late = true })
    expect((S._pursued())).toBe(false)
  end)
  it("three that stood beside us are, also among others; two of them are no swarm", function()
    tumbled({ left = 3, there = { 9001, 9002, 9003, 9101 } })
    expect((S._pursued())).toBe(true)
    expect(row("fight here", "(3 denizens here)") ~= nil).toBe(true)
    tumbled({ left = 3, there = { 9001, 9002, 9101, 9102 } })
    expect((S._pursued())).toBe(false)
  end)
  it("two greater elementals that came along are a swarm, two that live there are not", function()
    local function greater(ids)
      tower({ hp = 30, n = 0 }); mnemRollHide = true
      ataxia.denizensHere = { [9001] = "a greater fire elemental", [9002] = "a greater fire elemental" }
      S.onVitals(); S.onTumbleStart("s"); setHp(100); clock = clock + 4
      M.explore.fromRoom, M.explore.fromDir = 200, "s"; at(100); ataxia.denizensHere = {}
      for _, id in ipairs(ids) do ataxia.denizensHere[id] = "a greater fire elemental" end
      handlers["gmcp.Room"](); S.onVitals(); clock = clock + 2; S.onVitals()
      return (S._pursued())
    end
    expect(greater({ 9001, 9002 })).toBe(true)
    expect(greater({ 9101, 9102 })).toBe(false)
  end)
  it("a leap sheds nobody: everybody there counts, as before", function()
    tumbled({ roll = false, there = { 9101, 9102, 9103 } })
    expect((S._pursued())).toBe(true)
  end)
end)

-- What the two reviews of the first version found: each case here was wrong in it.
describe("the limit and the last stand", function()
  local LETHAL = { ataxiaBasher_biggestHitHere = function() return 5000, 1 end }
  local function pursued(n, ...)                           -- 200 to 100, and `...` came along
    tower({ hp = 30, n = n or 3 }); S.onVitals(); setHp(100)
    if select("#", ...) > 0 then land(100, "s", ...) else land(100, "s", 9001, 9002, 9003) end
    expect((S._pursued())).toBe(true)
  end
  local function round()                                   -- the basher's own round, then the ladder on the same prompt
    sent, rows = {}, {}
    ataxiaBasher.battlerage = setmetatable({}, { __index = function() return {} end })
    ataxiaBasher_attack(); S.onVitals(); S.onTick()
  end
  it("two rooms, a blow as big as our health in each: they do not walk us to and fro", function()
    tower({ hp = 30, n = 3 })
    MAP.rooms[100].exits.east = nil
    S.onVitals()
    local moves, due, come, t0, since = 0, nil, nil, clock, clock
    local function blow()
      if count() > 0 and clock - since >= 1 then return 5000, 0 end
      return false, "no hit"
    end
    with(_G, { ataxiaBasher_isDamageRateExtreme = YES, ataxiaBasher_biggestHitHere = blow }, function()
      while clock < t0 + 60 do
        clock = clock + 0.5
        for _, c in ipairs(sent) do
          local d = c:match("^setalias lvmove stand/%a+ (%a+)$")
          if d then due = { dir = d, at = clock + 0.5 } end
          if c:find("cq all", 1, true) then due = nil end
        end
        sent = {}
        if come and clock >= come then come = nil; mobs(9001, 9002, 9003); since = clock end
        if due and clock >= due.at then
          local dir = due.dir
          local to = MAP.rooms[MAP.current].exits[LONG[dir]]
          due = nil
          if to then moves = moves + 1; arrive(to, dir); come = clock + 0.5 end
        end
        setHp(33); S.onVitals()
        if clock % 1 == 0 then S.onTick() end
      end
    end)
    expect(moves >= 2).toBe(true)                          -- the first way out, and one by the lethal hit
    expect(moves <= 5).toBe(true)                          -- one in 15 s after that
  end)
  it("the door to two that stayed refuses, whatever names the way out: the low health, a lethal hit, arms, recklessness", function()
    local function door(fields, set)
      pursued(5, 9001, 9002, 9003); MAP.rooms[100].exits.east = nil
      clock = clock + S.FLED_MEMORY + 1                    -- "the room we just fled" is over
      with(_G, { ataxiaBasher_isDamageRateExtreme = YES }, function()
        with(_G, fields or {}, function()
          if set then set() end
          hurt(33)
        end)
      end)
      expect(went("n")).toBeNil()
      expect(row("hold", "did not follow") ~= nil).toBe(true)
    end
    door()
    door(LETHAL)
    door({ ataxia_selfArmsOut = YES }, function()
      ataxia.afflictions.brokenleftarm, ataxia.afflictions.brokenrightarm = 1, 1
      ataxiaTemp.armsRefusedAt = clock + 2
    end)
    door(nil, function() ataxiaTemp.recklessCuredAt = clock + 2 end)
  end)
  it("that door stays open where it was: both arms out with nobody on our heels, and the player's own press", function()
    tower({ hp = 30, n = 4 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002)
    expect((S._pursued())).toBe(false); MAP.rooms[100].exits.east = nil
    clock = clock + S.FLED_MEMORY + 1
    with(_G, { ataxiaBasher_isDamageRateExtreme = YES, ataxia_selfArmsOut = YES }, function()
      ataxia.afflictions.brokenleftarm, ataxia.afflictions.brokenrightarm = 1, 1
      ataxiaTemp.armsRefusedAt = clock + 2
      hurt(60)
    end)
    expect(went("n")).toBe("leap")
    pursued(5, 9001, 9002, 9003); MAP.rooms[100].exits.east = nil
    clock = clock + S.FLED_MEMORY + 1; setHp(33); sent, rows = {}, {}
    expect(S._newlyOut()).toBe(true)
    expect(S._deadlyRest("n") ~= nil).toBe(true)
    with(S, { _spentExemption = function() return "player", "the player pressed ESCAPE" end }, function()
      expect(S._deadlyRest("n")).toBeNil()
    end)
  end)
  local function swung() return sentHas("addclearfull") end
  it("with the balance up the way out goes before our swing, in the same round", function()
    pursued(); clock = clock + 3; setHp(100); round(); expect(swung()).toBe(true) -- the round of this fixture does swing
    pursued(); clock = clock + 3; setHp(33); round()
    expect(went("e")).toBe("leap"); expect(swung()).toBe(false)
    pursued(); clock = clock + 3; setHp(33)
    local level, why = ataxiaBasher_dangerLevel()
    expect(level).toBe("wait"); expect(has(why, "escape ladder goes first")).toBe(true)
    tower({ hp = 30, n = 2 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002)      -- two are no swarm: only the retreat is spent
    clock = clock + 3; setHp(33); round()
    expect(went("e")).toBe("leap"); expect(swung()).toBe(false)
    pursued(); standOn(); clock = clock + 3; setHp(30)     -- on, and a stand of ours fell 4 s ago: it cannot protect us now
    ataxiaTemp.lastStandCoolUntil = clock + 6; round()
    expect(went("e")).toBe("leap"); expect(swung()).toBe(false); expect(sentHas("touch shield")).toBe(false)
  end)
  it("nothing else of the ladder comes before the round: no alarm, no way out, not one of the new ones", function()
    local calls = 0
    local vitals = S.onVitals
    local function asked(fields)
      calls = 0
      with(S, { onVitals = function() calls = calls + 1; return vitals() end }, function() with(S, fields or {}, S.ladderFirst) end)
      return calls
    end
    pursued(); clock = clock + 3; setHp(33); expect(asked()).toBe(1)
    pursued(); clock = clock + 3; setHp(42); expect(asked()).toBe(0)                       -- over the ladder's line, no alarm of the rate
    with(_G, { ataxiaBasher_isDamageRateExtreme = YES }, function() expect(asked()).toBe(1) end)
    pursued(); clock = clock + 3; setHp(33); expect(asked({ _newlyOut = NO })).toBe(0)
    pursued(); clock = clock + 3; setHp(33); MAP.rooms[100].exits = {}; expect(asked()).toBe(0)
    pursued(); clock = clock + 3; setHp(33); ataxia.afflictions.webbed = true; expect(asked()).toBe(0)
    pursued(); clock = clock + 3; setHp(33); cfg.swarm.escape = false; expect(asked()).toBe(0)
    pursued(); clock = clock + 3; setHp(33); cfg.swarm.enabled = false; expect(asked()).toBe(0)
    pursued(); hurt(33); expect(went("e")).toBe("leap"); expect(asked()).toBe(0)           -- the way out is under way
  end)
  it("our first way out has just landed and they come in behind us: the shield at once, not after the ladder's 2 s", function()
    tower({ hp = 30, n = 3 }); standOn(); S.onVitals(); expect(went("s")).toBe("leap") -- the first way out waits for no shield, as ever
    clock = clock + 0.5; arrive(100, "s"); S.onVitals(); S.onTick()
    clock = clock + 0.3; mobs(9001, 9002, 9003); setHp(30)
    round()
    expect(sentHas("touch shield")).toBe(true); expect(swung()).toBe(false); expect(went("e")).toBeNil()
  end)
  it("a way out that the game never takes: lost after the watch's re-sends, then our attack, and 15 s later it asks again", function()
    pursued(); clock = clock + 3
    local t0, first, swing, again = clock, nil, nil, nil
    while clock < t0 + 40 do
      setHp(20); round()
      if went("e") then
        first = first or clock
        if swing and clock > swing + 5 then again = again or clock end
      elseif swung() then swing = swing or clock end
      clock = clock + 0.5
    end
    expect(first).toBe(t0)
    expect(swing ~= nil and swing - first <= 5).toBe(true)
    expect(again ~= nil and again - first >= 15).toBe(true)
  end)
  it("where a fly can go, the panic tumble leaves it the turn; indoors it goes", function()
    local function look(outdoors)
      world({ outdoors = outdoors, n = 2, side = true }); mnemRollHide = true
      S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock, 30; setHp(20)
      return with(S, { _canFly = YES, _overFire = NO, _shieldFirst = NO }, function()
        expect((S._spentExemption())).toBe("low")
        local d, why = S.panicTumbleReady(20, false); return { d, why }
      end)
    end
    local out = look(true); expect(out[1]).toBeNil(); expect(has(out[2], "the rest in the air goes first")).toBe(true)
    expect(look(false)[1] ~= nil).toBe(true)
  end)
  it("a move that the game refuses for good is lost at once: the pause starts there", function()
    pursued(); hurt(33); expect(went("e")).toBe("leap")
    S._moveCannotGo(S._moveWatch, "the way is barred")
    expect(S._lowCrowd()).toBe(false)
    clock = clock + 14; expect(S._lowCrowd()).toBe(false)
    clock = clock + 2; expect((S._lowCrowd())).toBe(true)
    pursued(); hurt(33); setHp(100); land(300, "e", 9001, 9002, 9003)                      -- we got out: a move lost in the new room is another matter
    clock = clock + 10; S._moveCannotGo(nil, "a pull of the new room"); setHp(33)
    expect(S._lowCrowd()).toBe(false)
    clock = clock + 4; expect((S._lowCrowd())).toBe(true)
  end)
  it("the player's ESCAPE never waits for a shield", function()
    local function press() standOn(); expect(S._newlyOut()).toBe(true); sent, rows = {}, {}; S.playerOut() end
    pursued(); clock = clock + 3; setHp(30); S.icyRooms[100] = true; press()
    expect(went("e")).toBe("tumble")
    pursued(); clock = clock + 3
    ataxia.vitals.hp, ataxia.vitals.maxhp, ataxia.vitals.hpp = 2880, 8000, 36
    gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = 2880, 8000; press()
    expect(went("e")).toBe("leap")
  end)
  it("the pause starts at the landing also where no second room event comes", function()
    roomAgain = false
    local okR, errR = pcall(function()
      pursued(); hurt(33); expect(went("e")).toBe("leap")
      setHp(100); land(300, "e", 9001, 9002, 9003)
      expect(ataxiaTemp.mnemLow ~= nil and ataxiaTemp.mnemLow.out).toBe(true)
      hurt(33); expect(went("e")).toBeNil(); expect(row("hold", FOLLOWS) ~= nil).toBe(true)
    end)
    roomAgain = true
    if not okR then error(errR, 0) end
  end)
  it("where a last stand can protect us its shield goes first, whatever the way out is; when it is down we leave", function()
    local function low(hp) pursued(); standOn(); clock = clock + 3; setHp(hp or 33) end
    low(); round()
    expect(sentHas("touch shield")).toBe(true); expect(went("e")).toBeNil(); expect(swung()).toBe(false)
    ataxia.defences.shield = true; clock = clock + 0.5; setHp(34); round()                 -- up: we stay behind it
    expect(ataxiaBasher_lastStandLive()).toBe(true); expect(moved()).toBe(false); expect(swung()).toBe(false)
    ataxia.defences.shield = nil; clock = clock + 1.1; round()                             -- broken: out, before the next swing
    expect(went("e")).toBe("leap"); expect(swung()).toBe(false)
    low(); S.icyRooms[100] = true; round()                 -- on ice the way out is a tumble of 4 s
    expect(sentHas("touch shield")).toBe(true); expect(went("e")).toBeNil()
    low(); with(_G, { ataxiaBasher_lastStandCannot = function() return "a shieldbreaker here" end, ataxiaBasher_lastStandWanted = NO }, round)
    expect(went("e")).toBe("leap"); expect(sentHas("touch shield")).toBe(false)
    low(42); with(_G, { ataxiaBasher_isDamageRateExtreme = YES }, S.onVitals)              -- over the line where a stand starts: nothing to wait for
    expect(went("e")).toBe("leap")
    tower({ hp = 30, n = 2 }); S.onVitals(); setHp(100); land(100, "s", 9001, 9002)        -- the one retreat spent, and nobody follows as a swarm
    standOn(); clock = clock + 3; setHp(33); round()
    expect(sentHas("touch shield")).toBe(true); expect(went("e")).toBeNil()
  end)
  it("a stand whose shield fell ends before our swing on every line of the panic and of the ladder", function()
    local function fell(hp, set)
      pursued(); standOn(); if set then set() end
      clock = clock + 3; setHp(hp); round()
      expect(sentHas("touch shield")).toBe(true)
      ataxia.defences.shield = true; clock = clock + 0.5; round(); expect(moved()).toBe(false)
      ataxia.defences.shield = nil; clock = clock + 1.1; round()
      expect(went("e")).toBe("leap"); expect(swung()).toBe(false)
    end
    fell(33)
    fell(33, function() cfg.swarm.panicAt = 25 end)        -- else the panic ends it on its own way through
    with(S, { escapeLine = function() return 55 end }, function() fell(42) end) -- Echo of Nemuritoaure raises the line of the ladder and of the stand
  end)
  it("the panic tumble goes where it went before: a lethal hit opens the door to those that stayed, the low health alone does not", function()
    local function panic(fields)
      pursued(5, 9001, 9002, 9003); mnemRollHide = true; MAP.rooms[100].exits.east = nil
      clock = clock + S.FLED_MEMORY + 1; sent, rows = {}, {}
      with(_G, fields or {}, function() hurt(18) end)
      return went("n")
    end
    expect(panic(LETHAL)).toBe("tumble"); expect(row("retreat anyway", "LETHAL HIT") ~= nil).toBe(true)
    expect(panic()).toBeNil(); expect(row("hold", "did not follow") ~= nil).toBe(true)
  end)
  it("with the explorer off the pause of a panic starts at the landing too", function()
    roomAgain = false
    local okR, errR = pcall(function()
      pursued(); mnemRollHide = true; M.explore.on = false; clock = clock + 12; setHp(20); sent, rows = {}, {}
      expect(S.panicFirst(20)).toBe(true)                     -- the basher's round asks it, with the explorer off too
      expect(went("e")).toBe("tumble"); expect(ataxiaTemp.mnemLow.by).toBe("low")
      S.onTumbleStart("e"); S._stopMoveWatch("tumbling"); clock = clock + 4; arrive(300, "e", 9001, 9002, 9003); S.onVitals()
      expect(ataxiaTemp.mnemLow ~= nil and ataxiaTemp.mnemLow.out).toBe(true)
      clock = clock + 12; setHp(20); expect(S._lowCrowd()).toBe(false); expect(S.panicTumbleReady(20)).toBeNil()
    end)
    roomAgain = true
    if not okR then error(errR, 0) end
  end)
  it("the prompt that ordered the way out has no second row for it", function()
    pursued(); clock = clock + 3; setHp(33); round()
    expect(went("e")).toBe("leap"); expect(row("hold", "an emergency started")).toBeNil()
    clock = clock + 0.5; setHp(33); S.reset("test"); rows = {}; S.onVitals()
    expect(row("hold", "an emergency started") ~= nil).toBe(true)
  end)
  it("the panic tumble that only this rule allows waits for that shield too; the first one does not", function()
    pursued(); standOn(); mnemRollHide = true; clock = clock + 12; setHp(20)
    expect(S._spentExemption()).toBe("low")
    local dir, why = S.panicTumbleReady(20)
    expect(dir).toBeNil(); expect(has(why, "shield goes first")).toBe(true)
    ataxiaBasher.lastStand = false; expect(S.panicTumbleReady(20)).toBe("e")
    standOn(); S._restoreRetreat(); expect(S.panicTumbleReady(20)).toBe("e")
  end)
  it("behind the raised shield of a last stand we stay; when the stand is over we go", function()
    pursued(); standOn(); clock = clock + 5; setHp(30); round()
    expect(sentHas("touch shield")).toBe(true)
    ataxia.defences.shield = true
    clock = clock + 11; setHp(33); ataxiaTemp.lastStandAt = clock - 5
    expect(ataxiaBasher_lastStandLive()).toBe(true)
    expect(S._lowCrowd()).toBe(false)
    with(_G, LETHAL, function() expect((S._pursuedLift())).toBeNil() end)
    ataxia.defences.shield = nil
    expect((S._lowCrowd())).toBe(true)
    ataxia.defences.shield = true; ataxiaTemp.lastStandAt = nil -- a shield with no stand behind it is the basher's own
    expect(ataxiaBasher_lastStandLive()).toBe(false)
    expect((S._lowCrowd())).toBe(true)
  end)
  it("health low in points and not in percent (2,960 of 8,000): the shield goes, for no ladder leaves here", function()
    pursued(); standOn(); clock = clock + 3
    ataxia.vitals.hp, ataxia.vitals.maxhp, ataxia.vitals.hpp = 2960, 8000, 37
    gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = 2960, 8000
    round()
    expect(sentHas("touch shield")).toBe(true)
    expect(went("e")).toBeNil()
  end)
  it("with the ladder off (`mnem swarm escape off`) the last stand does not wait for a way out", function()
    pursued(); standOn(); cfg.swarm.escape = false; clock = clock + 3; setHp(30)
    round()
    expect(sentHas("touch shield")).toBe(true)
    pursued(); cfg.swarm.escape = false; setHp(30)         -- and no other way out goes by this rule either
    expect(S._lowCrowd()).toBe(false); expect(S._newlyOut()).toBe(false)
    with(_G, LETHAL, function() expect((S._pursuedLift())).toBeNil() end)
  end)
  it("a dead end: the ladder sends no `cq all` and the tactic keeps its state; the shield goes where it can hold", function()
    local function dead() pursued(5, 9001, 9002, 9003); MAP.rooms[100].exits = {}; clock = clock + 3; setHp(33); sent, rows = {}, {} end
    dead()
    expect(S.state).toBe("funnel")
    for _ = 1, 4 do S.onVitals(); S.onTick(); clock = clock + 2 end
    expect(sentHas("cq all")).toBe(false)
    expect(S.state).toBe("funnel")
    expect(S._retreatBlock(nil)).toBe("no route out")
    dead(); standOn(); setHp(30); round()
    expect(sentHas("touch shield")).toBe(true)
  end)
  it("the panic tumble and the hit and run never ask that rule, so with the one retreat ours they spend nothing of it", function()
    local function ours() pursued(); S._restoreRetreat(); setHp(33); expect(S._retreatSpent()).toBe(false) end
    ours(); S._spendExemption("e", true); expect(ataxiaTemp.mnemLow).toBeNil()
    ours(); S._hitRunLeaving = { why = "test" }; S._spendExemption("e"); S._hitRunLeaving = nil
    expect(ataxiaTemp.mnemLow).toBeNil()
    ours(); S._spendExemption("e"); expect(ataxiaTemp.mnemLow.by).toBe("low")
    pursued(); setHp(33); S._spendExemption("e", true)     -- the one retreat spent: the panic goes by that rule, and uses it
    expect(ataxiaTemp.mnemLow.by).toBe("low")
    ours(); mnemRollHide = true; clock = clock + 12; hurt(20) -- the real panic, not the call alone
    expect(went("e")).toBe("tumble"); expect(row("panic") ~= nil).toBe(true); expect(ataxiaTemp.mnemLow).toBeNil()
    ours(); ataxiaTemp.mnemRoomHits = { { t = clock, amount = 6000, room = 100, who = "x" } }; rows = {}
    S._spendExemption("e", true)                           -- and a deadly room is still named in its row
    expect(row("retreat anyway", "DEADLY ROOM") ~= nil).toBe(true)
  end)
  it("the panic tumble that went by it starts the pause where it lands, and one that never went starts none", function()
    local function panic()
      pursued(); mnemRollHide = true; clock = clock + 12; hurt(20)
      expect(went("e")).toBe("tumble"); expect(ataxiaTemp.mnemLow.by).toBe("low")
    end
    local function begun() S.onTumbleStart("e"); S._stopMoveWatch("tumbling"); clock = clock + 4; arrive(300, "e", 9001, 9002, 9003) end
    panic(); begun()                                       -- the watch ends when the tumble begins (its timer)
    expect(ataxiaTemp.mnemLow.out).toBe(true)
    pursued(); S.icyRooms[100] = true                      -- the same of the ladder's tumble on ice, where no shield can hold
    with(_G, { ataxiaBasher_lastStandCannot = function() return "a shieldbreaker here" end }, function() hurt(33) end)
    expect(went("e")).toBe("tumble"); begun()
    expect(ataxiaTemp.mnemLow.out).toBe(true)
    panic(); S.reset("test"); clock = clock + 20
    arrive(300, "e", 9101, 9102, 9103); setHp(33)
    expect(ataxiaTemp.mnemLow).toBeNil(); expect((S._lowCrowd())).toBe(true)
  end)
  it("a Roll Hide tumble that is still ours is none of the new ways out", function()
    pursued(); setHp(33)
    expect(S._newlyOut()).toBe(true)
    with(S, { _tumbleUnused = YES }, function() expect(S._newlyOut()).toBe(false) end)
  end)
  it("a step of the sweep is no way out, and a new ripple starts clean", function()
    pursued(); hurt(33); expect(went("e")).toBe("leap")
    S.reset("test"); S._stopMoveWatch("test"); S._escaping = nil
    clock = clock + 6; arrive(300, "e", 9101, 9102, 9103); setHp(33)
    expect((S._lowCrowd())).toBe(true)
    pursued(); hurt(33); expect(went("e")).toBe("leap"); expect(ataxiaTemp.mnemLow ~= nil).toBe(true)
    S.onRipple()
    expect(ataxiaTemp.mnemLow).toBeNil()
  end)
end)

end)

if K and K.active and K.active() then pcall(K.stop, "test end") end
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.contains = realContains
if not ok then error(err) end
