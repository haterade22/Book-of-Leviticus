-- test_unguarded_rules_2026_12_24.lua -- one test for each rule of mnemosyne/009 that no test guarded (board q24, ledger T133).
--
-- 2026-12-24: every `if` of 009, 033 and basher/018 was taken out, one at a time, and the 68 test files that load them ran. The rules here are the ones
-- that decide a move, an attack or a record in a wade and that nobody missed. The rest of that list (no data, a timer stopped, an echo) and the method:
-- docs/reference/development-notes.md, "Which rules no test guards". The rules of basher/018 are in test_unguarded_clot_2026_12_24.lua.
-- REAL code: ataxia/003, basher/001, 002, 003, 017, mnemosyne/009, 018 (the harness of test_hit_and_run_2026_12_01.lua).
ataxia_isMaintainer = function() return true end -- the maintainer's items (misc_scripts/038); the runner puts it back

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 70000
getEpoch = function() return clock end

local echoes, sent, rows = {}, {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
function get_Battlerage() end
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
  M.explore.on, M.explore.moving, M.explore.settling = true, nil, nil
  M.explore.fromRoom, M.explore.fromDir = 100, "n"
  gmcp.Room.Info.details = opts.outdoors and {} or { "indoors" }
  gmcp.Room.Info.name = nil
  gmcp.Char.Status.class = "Runewarden"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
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
-- We stand next door (100), healed; the fight room is 200, north of us.
local function nextDoor(opts)
  world(opts)
  at(100)
  ataxia.denizensHere = {}
end
-- Any order that moves us.
local function moved()
  return sentHas("lvmove") or sentHas("tumble") or sentHas("leap") or sentHas("queue addclear")
end

local ok, err = pcall(function()

describe("the way back in after a lock retreat", function()
  local function back(tries)
    nextDoor()
    S._lockReturn = { from = 200, at = clock, label = "LOCK", tries = tries }
  end
  it("goes in through the known door (the control of the tests below)", function()
    back()
    expect(S._lockGoBack()).toBe(true)
    expect(S.state).toBe("reenter")
    expect(sentHas("setalias lvmove")).toBe(true)
  end)
  it("is forgotten after 120 s", function()
    back()
    S._lockReturn.at = clock - 121
    S._noteLockTrip()
    expect(S._lockReturn).toBeNil()
    expect(row("hold", "120 s old") ~= nil).toBe(true)
  end)
  it("is dropped when the door back is lava", function()
    back()
    lavaEdge.north = true
    expect(S._lockGoBack()).toBe(false)
    expect(S._lockReturn).toBeNil()
    expect(moved()).toBe(false)
  end)
  it("is dropped when the room itself is lava", function()
    back()
    lava[200] = true
    expect(S._lockGoBack()).toBe(false)
    expect(S._lockReturn).toBeNil()
    expect(moved()).toBe(false)
  end)
  it("waits, and is kept, while a tumble is in the air", function()
    back()
    ataxiaTemp.tumbleDir = "n"
    expect(S._lockGoBack()).toBe(false)
    expect(S._lockReturn ~= nil).toBe(true)
    expect(moved()).toBe(false)
  end)
  it("is dropped after the move was lost twice", function()
    back(2)
    expect(S._lockGoBack()).toBe(false)
    expect(S._lockReturn).toBeNil()
    expect(row(nil, "lost twice") ~= nil).toBe(true)
    expect(moved()).toBe(false)
  end)
  it("starts from the tick after the recovery, and after the room next door is clear", function()
    back()
    S.state, S.recoverGround, S.recoverStarted, S.recoverTarget, S.recoverDiagnosed = "recovering", true, clock - 5, 85, true
    S.onTick()
    expect(S.state).toBe("reenter")
    back()
    S.onTick()
    expect(S.state).toBe("reenter")
  end)
  it("heals first when we are not fit, and the sweep does not go on", function()
    back()
    setHp(60)
    expect(S.onTick()).toBe(true)
    expect(S.state).toBe("recovering")
    expect(S._lockReturn ~= nil).toBe(true)
  end)
end)

describe("the way back in after the player's ESCAPE", function()
  local function back(over)
    nextDoor()
    ataxiaTemp.mnemOut = { from = 200, at = clock, ripple = 30, stage = "out" }
    for k, v in pairs(over or {}) do ataxiaTemp.mnemOut[k] = v end
  end
  it("goes in through the known door (the control)", function()
    back()
    expect(S._outGoBack()).toBe(true)
    expect(S.state).toBe("reenter")
    expect(ataxiaTemp.mnemOut.stage).toBe("back")
  end)
  it("ends when we stand in that room already", function()
    back()
    at(200)
    S._outGoBack()
    expect(ataxiaTemp.mnemOut).toBeNil()
    expect(moved()).toBe(false)
    expect(row(nil, "back in the room we left") ~= nil).toBe(true)
  end)
  it("ends when no door from here leads there", function()
    back()
    MAP.rooms[100].exits = { east = 300 }
    S._outGoBack()
    expect(ataxiaTemp.mnemOut).toBeNil()
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
    expect(row(nil, "no known door") ~= nil).toBe(true)
  end)
  it("ends when the way back is lava, the door or the room", function()
    back()
    lavaEdge.north = true
    S._outGoBack()
    expect(ataxiaTemp.mnemOut).toBeNil()
    expect(moved()).toBe(false)
    back()
    lava[200] = true
    S._outGoBack()
    expect(ataxiaTemp.mnemOut).toBeNil()
    expect(moved()).toBe(false)
  end)
  it("waits, and is kept, while a tumble is in the air", function()
    back()
    ataxiaTemp.tumbleDir = "n"
    expect(S._outGoBack()).toBe(false)
    expect(ataxiaTemp.mnemOut.stage).toBe("out")
    expect(moved()).toBe(false)
  end)
  it("ends after the move was lost twice", function()
    back({ tries = 2 })
    S._outGoBack()
    expect(ataxiaTemp.mnemOut).toBeNil()
    expect(moved()).toBe(false)
  end)
  it("stays when the way in heals first (the tumble costs more than our health now)", function()
    back()
    with(S, { _tacticalGo = function() S.state = "recovering"; return false end }, function()
      expect(S._outGoBack()).toBe(true)
    end)
    expect(ataxiaTemp.mnemOut ~= nil).toBe(true)
  end)
  it("the tick heals here first, and then goes in", function()
    back()
    setHp(60)
    expect(S.onTick()).toBe(true)
    expect(S.state).toBe("recovering")
    expect(ataxiaTemp.mnemOut.stage).toBe("out")
    setHp(100)
    clock, S.recoverDiagnosed = clock + 5, true
    S.onTick()
    expect(S.state).toBe("reenter")
    back() -- fit at once: the tick of the clear room goes in
    S.onTick()
    expect(S.state).toBe("reenter")
  end)
  it("holds nothing in the room that we left", function()
    back()
    at(200)
    setHp(60)
    expect(S._outHold()).toBe(false)
    expect(S.state).toBe("idle")
  end)
end)

describe("the player's ESCAPE while it still wants to leave", function()
  local function press(over)
    world({ hp = 60 })
    ataxiaTemp.mnemOut = { from = 200, at = clock, ripple = 30, stage = "leaving", waitWhy = "bound" }
    for k, v in pairs(over or {}) do ataxiaTemp.mnemOut[k] = v end
    ataxiaTemp.mnemOut.at = clock - (over and over.age or 0)
  end
  it("sends nothing more once we are out, or once something takes us out already", function()
    press()
    at(100)
    local okO, why = S._outLeave()
    expect(okO).toBe(true)
    expect(why).toBe("out")
    press()
    ataxiaTemp.tumbleDir = "s"
    okO, why = S._outLeave()
    expect(okO).toBe(true)
    expect(has(why, "tumble")).toBe(true)
    press()
    S._retreat = { from = 200, at = clock }
    okO, why = S._outLeave()
    expect(okO).toBe(true)
    expect(has(why, "retreat")).toBe(true)
    press()
    S.state, S._escapeStartedAt = "pulling", clock
    S._moveWatch = { room = 200, dir = "s", verb = "s", sentAt = clock, resends = 0 }
    okO, why = S._outLeave()
    expect(okO).toBe(true)
    expect(has(why, "escape")).toBe(true)
    expect(moved()).toBe(false)
  end)
  it("does not start when no order stands", function()
    world({ hp = 60 })
    expect((S._outLeave())).toBe(false)
    expect(moved()).toBe(false)
  end)
  it("an order of the ripple before, or older than its life, ends", function()
    press({ ripple = 29 })
    expect(S.outActive()).toBeNil()
    expect(ataxiaTemp.mnemOut).toBeNil()
    press({ age = 100000 })
    expect(S.outActive()).toBeNil()
  end)
  it("holds the attacks only in its room, its ripple and its time", function()
    press()
    expect(has(ataxia_playerOutWaits(), "bound")).toBe(true)
    press({ ripple = 29 })
    expect(ataxia_playerOutWaits()).toBeNil()
    press({ age = 1000 })
    expect(ataxia_playerOutWaits()).toBeNil()
    press()
    at(100)
    expect(ataxia_playerOutWaits()).toBeNil()
  end)
  it("the watch of the order: a hover stays an order until it lands; an escape under way is not judged", function()
    press({ hover = true, age = 60 })
    S.state = "recovering"
    S._outTick()
    expect(ataxiaTemp.mnemOut ~= nil).toBe(true)
    S.state = "idle"
    S._outTick()
    expect(ataxiaTemp.mnemOut).toBeNil()
    press({ age = 60 })
    ataxiaTemp.tumbleDir = "s"
    S._outTick()
    expect(ataxiaTemp.mnemOut ~= nil).toBe(true)
  end)
  it("starts from lava never: the lava escape owns the move", function()
    world({ hp = 60 })
    lava[200] = true
    expect(S.playerOut and S.playerOut() or false).toBe(false)
    expect(moved()).toBe(false)
  end)
end)

describe("the HP ladder: who owns the prompt", function()
  local function low(opts)
    opts = opts or {}
    opts.hp = opts.hp or 30
    world(opts)
  end
  it("low health in a room with a cleared door leaves it (the control)", function()
    low()
    S.onVitals()
    expect(S.state).toBe("pulling")
    expect(S._escaping).toBe(true)
  end)
  it("the ride home waits for our balance: no other escape deletes it from the queue", function()
    low()
    ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionKind, ataxiaTemp.seclusionFrom = clock, "hermit", 200
    gmcp.Char.Vitals.bal = "0"
    S.onVitals()
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
    expect(row("hold", "no other escape") ~= nil).toBe(true)
  end)
  it("the tick starts nothing either while the ride home is on its way, and comes again", function()
    low({ hp = 100, n = 4 })
    ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionKind, ataxiaTemp.seclusionFrom = clock, "hermit", 200
    expect(S.onTick()).toBe(true)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
    expect(#ticks > 0).toBe(true)
  end)
  it("the Magi kite owns the room, on the prompt and on the tick", function()
    low()
    with(K, { active = YES, step = YES }, function() S.onVitals() end)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
    local r = with(K, { active = YES, step = YES }, function() return S.onTick() end)
    expect(r).toBe(true)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
  end)
  it("on the tick the reflection stand holds, and the kite starts, before a retreat", function()
    low()
    with(_G, { ataxiaBasher_magiReflectHolds = YES }, function() expect(S.onTick()).toBe(true) end)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
    low()
    with(K, { tryStart = YES }, function() expect(S.onTick()).toBe(true) end)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
  end)
  it("above the escape line neither the stand nor the kite is asked", function()
    low({ hp = 100 })
    local asked = 0
    local ask = function() asked = asked + 1; return true end
    with(_G, { ataxiaBasher_magiReflectHolds = ask }, function()
      with(K, { tryStart = ask }, function() S.onTick() end)
    end)
    expect(asked).toBe(0)
  end)
  it("a save by Righteous Fire ends the prompt: no retreat from the room", function()
    low()
    with(S, { _checkRighteousFire = YES }, function() S.onVitals() end)
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
  end)
  it("bound with the pull's wall still in the queue: the leave replaces it", function()
    low()
    S.state, S.mode, S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort = "pulling", "wall", 200, 100, "s", "south", "n"
    S._moveWatch = { room = 200, dir = "s", verb = "leap", sentAt = clock, resends = 0 }
    ataxiaTemp.chainAlias = { lvmove = { text = "point 1 south/leap s" } }
    ataxia.afflictions = { webbed = true }
    S.onVitals()
    expect(S.mode).toBe("pull")
    expect(S._escaping).toBe(true)
    expect(ataxiaTemp.mnemWallDropped ~= nil).toBe(true)
  end)
  it("up in the air already: hover on, no walk", function()
    low({ outdoors = true })
    S.flying, S.flightConfirmed = true, true
    S.onVitals()
    expect(S.state).toBe("recovering")
    expect(sentHas("leap")).toBe(false)
    expect(sentHas("lvmove")).toBe(false)
  end)
  it("a lock that forms is left at full health, before a hit and run or a pull", function()
    world({ n = 4 })
    with(_G, { ataxia_lockStage = function() return 1 end, ataxia_lockComponents = function() return { "anorexia" } end }, function() S.onVitals() end)
    expect(S._lockReturn ~= nil).toBe(true)
    expect(S._lockReturn.from).toBe(200)
  end)
  it("a lock that forms is left on a rate alarm above the escape line, when the hit and run does not take it", function()
    world({ hp = 80 })
    S._dyingFastAt = clock
    with(_G, { ataxia_lockStage = function() return 1 end, ataxia_lockComponents = function() return { "anorexia" } end }, function() S.onVitals() end)
    expect(S._lockReturn ~= nil).toBe(true)
  end)
end)

describe("what the tick waits for", function()
  local function goingIn()
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "pulling", 200, 100, "n", "s"
    S._hitRun = { room = 200, inHit = true, inHitAt = clock, hit = "x", kinds = {} }
  end
  it("the queued step in and hit waits next door: not a lost pull", function()
    goingIn()
    expect(S.onTick()).toBe(true)
    expect(S.state).toBe("pulling")
    expect(S._hitRun.inHit).toBe(true)
  end)
  it("the way back in ends when we stand in a third room", function()
    nextDoor({ side = true })
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "reenter", 200, 100, "n", "s"
    at(300)
    S.onTick()
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
  end)
  it("the way back in goes on while we still stand next door", function()
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "reenter", 200, 100, "n", "s"
    S._moveWatch = { room = 100, dir = "n", verb = "n", sentAt = clock, resends = 0 }
    expect(S.onTick()).toBe(true)
    expect(S.state).toBe("reenter")
  end)
  it("a room where the tactic gave up is not pulled again", function()
    world({ n = 4 })
    S._maybePull()
    expect(S.state).toBe("pulling")
    world({ n = 4 })
    S.noTactics[200] = "it did not work"
    S._maybePull()
    S.noTactics[200] = nil
    expect(S.state).toBe("idle")
    expect(moved()).toBe(false)
  end)
  it("switched off in the middle of a tactic: everything of it goes", function()
    world({ n = 4 })
    S._maybePull()
    M.explore.on = false
    expect(S.onTick()).toBe(false)
    expect(S.state).toBe("idle")
    expect(ataxiaTemp.swarmPullDir).toBeNil()
  end)
end)

describe("DIAGNOSE for hidden afflictions", function()
  local function ask(set)
    world()
    if set then set() end
    return with(S, { _blockingAffs = function() return { "unknown(1)" } end }, function() return S._askHidden("a test", 85) end)
  end
  it("goes out when nothing speaks against it (the control)", function()
    expect((ask())).toBe(true)
    expect(sentHas("diagnose")).toBe(true)
  end)
  it("does not go into a tumble, into lava, nor when paralysis refuses it", function()
    local r, why = ask(function() ataxiaTemp.tumbleDir = "s" end)
    expect(r).toBe(false)
    expect(has(why, "tumble")).toBe(true)
    r, why = ask(function() lava[200] = true end)
    expect(r).toBe(false)
    expect(has(why, "lava")).toBe(true)
    r, why = ask(function() ataxia.afflictions = { paralysis = true } end)
    expect(r).toBe(false)
    expect(has(why, "paralysed")).toBe(true)
    expect(sentHas("diagnose")).toBe(false)
  end)
end)

-- A step of ours that waits in the queue of the room we stand in.
local function watched(verb, over)
  S._moveWatch = { room = 200, dir = "s", verb = verb, sentAt = clock, resends = 0, again = 0 }
  S._moveWatch.resend = function() S._moveWatch.again = S._moveWatch.again + 1 end
  for k, v in pairs(over or {}) do S._moveWatch[k] = v end
  return S._moveWatch
end
local function pulling(mode)
  S.state, S.mode, S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort = "pulling", mode or "pull", 200, 100, "s", "south", "n"
end

describe("the watch of a move", function()
  it("asleep we cannot move", function()
    world()
    expect((S._moveAble())).toBe(true)
    for _, a in ipairs({ "unconsciousness", "sleeping", "asleep" }) do
      ataxia.afflictions = { [a] = true }
      expect((S._moveAble())).toBe(false)
    end
  end)
  it("a move that waits for our freedom is dropped once we stand elsewhere, or once the tactic is over", function()
    local function free(room, state)
      world()
      pulling()
      S.state = state
      S._pendingFree = { room = 200, dir = "s", at = clock }
      MAP.rooms[100].exits.south = 400 -- a door of the same name there
      at(room)
      S._resendWhenFree()
      return moved()
    end
    expect(free(200, "pulling")).toBe(true)
    expect(free(100, "pulling")).toBe(false)
    expect(free(200, "idle")).toBe(false)
  end)
  it("a tumble that never began is no wait of another room", function()
    world()
    S._tumbleLeft = { room = 100, at = clock, since = clock }
    expect(S._tumbleWaits(200)).toBe(false)
    expect(S._tumbleLeft).toBeNil()
  end)
  it("a leg that mends changes nothing while we are in another room or in the air, nor while the other leg is out", function()
    local function mend(set)
      world()
      pulling()
      local w = watched("tumble", { legTumble = true })
      gmcp.Char.Vitals.bal = "0"
      if set then set() end
      local r, why = S._legMendCheck()
      return w.legTumble, why
    end
    expect((mend())).toBeNil()
    expect((mend(function() at(100) end))).toBe(true)
    expect((mend(function() ataxiaTemp.tumbleDir = "s" end))).toBe(true)
    local kept, why = mend(function() ataxia.afflictions = { brokenleftleg = true } end)
    expect(kept).toBe(true)
    expect(why).toBe("a leg is out")
  end)
  it("the leap of a mended leg is not taken out of the queue in lava", function()
    world()
    ataxiaTemp.mnemMendSentAt = clock
    lava[200] = true
    expect((S._unqueueMend("a leg broke"))).toBe(false)
    expect(sentHas("clearqueue")).toBe(false)
    lava[200] = nil
    expect((S._unqueueMend("a leg broke"))).toBe(true)
    expect(sentHas("clearqueue free")).toBe(true)
  end)
  it("a tumble in the air is an escape under way, whatever the watch says", function()
    world()
    ataxiaTemp.tumbleDir = "s"
    S._moveWatch = nil
    expect((S._escapeMoveState())).toBe("moving")
  end)
  it("the game's refusal of a leap: an old one, one already handled and a lost one send nothing", function()
    local function refuse(over)
      world()
      pulling()
      watched("leap", over)
      local r = S.onHamstrungRefusal()
      return r, moved()
    end
    local r, went = refuse({ verb = "leap" })
    expect(r).toBe(true)
    expect(went).toBe(true)
    expect(ataxiaTemp.escapeMode).toBe(true) -- the attacks are held for it
    r, went = refuse({ sentAt = clock - 5000 })
    expect(r).toBe(false)
    expect(went).toBe(false)
    r, went = refuse({ lost = "gone" })
    expect(r).toBe(true)
    expect(went).toBe(false)
  end)
  it("blocked at the door while the tumble is in the air: no re-send", function()
    world()
    pulling()
    local w = watched("s")
    ataxiaTemp.tumbleDir = "s"
    expect((S.onStepBlocked("a denizen"))).toBe(false)
    expect(w.again).toBe(0)
  end)
end)

describe("the step out of a pull", function()
  it("with no hit: only for a pull whose hit still waits, and never over a tumble", function()
    world()
    pulling()
    ataxiaTemp.swarmPullDir = nil
    expect((S._pullNoSwing("dying fast", true))).toBe(false)
    expect(moved()).toBe(false)
    ataxiaTemp.swarmPullDir, ataxiaTemp.tumbleDir = "s", "s"
    S._pullNoSwing("dying fast", true)
    expect(sentHas("cq all")).toBe(false)
    expect(moved()).toBe(false)
  end)
  it("both legs out: a tumble, not a walk", function()
    world()
    pulling()
    expect(table.concat(S._escapeCmds(), "/")).toBe("s")
    ataxia.afflictions = { brokenleftleg = true, brokenrightleg = true }
    expect(table.concat(S._escapeCmds(), "/")).toBe("tumble s")
  end)
  it("a refused move of a pull forgets the retreat that never landed", function()
    world()
    pulling()
    S._retreat = { from = 200, at = clock }
    MAP.rooms[200].exits = { east = 300 }
    S._tacticalGo("s")
    expect(S.state).toBe("idle")
    expect(S._retreat).toBeNil()
  end)
  it("Maklak's wall on that door: the escape leaps it, also with Roll Hide", function()
    world()
    pulling("wall")
    mnemMaklaksPromise, mnemRollHide = true, true
    S._escaping = true
    S.wallRaised[200] = "south"
    expect(S.moveVerb("s")).toBe("leap")
    mnemMaklaksPromise = nil
    expect(S.moveVerb("s")).toBe("tumble")
  end)
  it("the way in is a walk only through the door that leads back in", function()
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "reenter", 200, 100, "n", "s"
    local r, why = S._reentryWalks("s", "leap")
    expect(r).toBe(false)
    expect(why).toBe("not the door back in")
  end)
end)

describe("Maklak's Promise: is our wall on the way out?", function()
  local function wall(set, dir)
    world()
    mnemMaklaksPromise = true
    if set then set() end
    return S._escapeWall(dir)
  end
  it("yes on the way back; no on another door, over ice, or when the wall stands elsewhere", function()
    expect((wall())).toBe(true)
    local r, why = wall(nil, "e")
    expect(r).toBe(false)
    expect(has(why, "no checked way back")).toBe(true)
    expect((wall(function() S.wallRaised[200] = "south" end))).toBe(true)
    r, why = wall(function() S.wallRaised[200] = "east" end)
    expect(r).toBe(false)
    expect(has(why, "another door")).toBe(true)
    r, why = wall(function() cfg.swarm.icewall = false end)
    expect(r).toBe(false)
    expect(has(why, "no wall here")).toBe(true)
  end)
  it("a wall that stands counts, also with no new icewall possible", function()
    expect((wall(function() S.wallRaised[200] = "south"; cfg.swarm.icewall = false end))).toBe(true)
  end)
  it("sheds the followers with the wall that stands, or with a new one, and with neither not", function()
    world()
    mnemMaklaksPromise = true
    expect(S._hitRunShedBy(true)).toBeNil()
    expect(S._hitRunShedBy(false)).toBe("Maklak's Promise")
    S.wallRaised[200] = "south"
    expect(S._hitRunShedBy(true)).toBe("Maklak's Promise")
  end)
  it("Terror of the Skies sheds them first", function()
    world()
    mnemTerrorSkies = true
    expect(S._hitRunShedBy(true)).toBe("Terror of the Skies")
  end)
end)

describe("an icewall of ours rises", function()
  it("after we dropped the pull's wall: the walk that waits becomes a leap, within 3 s and only in the pull's room", function()
    local function rise(over)
      world()
      pulling()
      watched("s")
      ataxiaTemp.mnemWallDropped = { room = over.dropped or 200, at = clock - (over.age or 0) }
      if over.state then S.state = over.state end
      if over.swarm then S.swarmRoom = over.swarm end
      S.onIcewall("south")
      return S.mode, moved()
    end
    local mode, went = rise({})
    expect(mode).toBe("wall")
    expect(went).toBe(true)
    expect(sentHas("leap s")).toBe(true)
    for _, over in ipairs({ { dropped = 300 }, { swarm = 300 } }) do -- the wall that we dropped, or the pull, belongs to another room
      mode, went = rise(over)
      expect(mode).toBe("pull")
      expect(went).toBe(false)
    end
    mode, went = rise({ age = 5 })
    expect(mode).toBe("pull")
    expect(went).toBe(false)
    mode, went = rise({ state = "idle" })
    expect(mode).toBe("pull")
    expect(went).toBe(false)
  end)
  it("the pull's wall is dropped only while a pull waits in the queue, and not over a tumble", function()
    local function drop(set)
      world()
      pulling("wall")
      watched("leap")
      ataxiaTemp.chainAlias = { lvmove = { text = "point 1 south/leap s" } }
      if set then set() end
      return (S._dropPullWall("LOW HP"))
    end
    expect(drop()).toBe(true)
    expect(drop(function() S._moveWatch = nil end)).toBe(false)
    expect(drop(function() S._moveWatch.lost = "gone" end)).toBe(false)
    expect(drop(function() ataxiaTemp.tumbleDir = "s" end)).toBe(false)
  end)
end)

describe("the panic tumble", function()
  local function panic(opts)
    world(opts or { hp = 20 })
    mnemRollHide = true
  end
  it("goes at the panic line (the control); not when it is switched off, nor with no exit", function()
    panic()
    expect(S.panicTumbleReady(20)).toBe("s")
    cfg.swarm.panic = false
    local dir, why = S.panicTumbleReady(20)
    expect(dir).toBeNil()
    expect(has(why, "the panic is off")).toBe(true)
    panic()
    MAP.rooms[200].exits = {}
    M.explore.fromRoom = nil
    dir, why = S.panicTumbleReady(20)
    expect(dir).toBeNil()
    expect(has(why, "no exit")).toBe(true)
  end)
  it("the health floor: off means off, also at 1 health", function()
    world()
    cfg.swarm.panicHp = 0
    ataxia.vitals.hp = 1
    expect(S._panicHpHit(100)).toBe(false)
    expect(S._dyingFastHpFloor()).toBe(false)
    cfg.swarm.panicHp = 2000
    expect(S._panicHpHit(100)).toBe(true)
    expect(S._dyingFastHpFloor()).toBe(true)
  end)
  it("from the air it lands first", function()
    panic()
    S.flying = true
    expect((S._maybePanic(20, false))).toBe(true)
    local land, tumble
    for i, c in ipairs(sent) do
      if c == "land" then land = i end
      if has(c, "tumble s") then tumble = tumble or i end
    end
    expect(land ~= nil and tumble ~= nil and land < tumble).toBe(true)
    expect(S.flying).toBeNil()
  end)
  it("releases the hold of a last stand", function()
    panic()
    local asked = 0
    ataxiaTemp.lastStandAt = clock
    with(_G, { ataxiaBasher_lastStandHolding = function() asked = asked + 1 end, ataxiaBasher_lastStandLive = NO }, function() S._maybePanic(20, false) end)
    expect(asked).toBe(1)
  end)
  it("a queued panic tumble is taken back only while its recovery runs", function()
    panic({ hp = 95 })
    watched("tumble", { takeBack = {} })
    gmcp.Char.Vitals.bal = "0"
    S.state, S.recoverGround = "idle", nil
    with(_G, { ataxiaBasher_biggestHitHere = function() return 500 end }, function()
      local r, why = S._panicTakeBack()
      expect(r).toBe(false)
      expect(has(why, "recovery is over")).toBe(true)
      expect(sentHas("clearqueue free")).toBe(false)
      S.state, S.recoverGround = "recovering", true
      expect((S._panicTakeBack())).toBe(true)
      expect(sentHas("clearqueue free")).toBe(true)
    end)
  end)
  it("the first asks of the panic: not while an escape is on its way, nor in the lava room that we only cross", function()
    local function first(set)
      panic({ hp = 80 })
      S._dyingFastAt = clock
      return with(S, set or {}, function() return S.panicFirst(80) end)
    end
    expect((first())).toBe(true)
    local r, why = first({ _escapeOwns = YES })
    expect(r).toBe(false)
    expect(has(why, "already under way")).toBe(true)
    r, why = first({ lavaStepOwns = YES })
    expect(r).toBe(false)
    expect(has(why, "lava")).toBe(true)
  end)
end)

describe("the attacks are held for an escape (ataxia_escapeOwnsEq)", function()
  it("dying fast: held; not with the basher off, not while the kite runs", function()
    world()
    S._dyingFastAt = clock
    expect((ataxia_escapeOwnsEq())).toBe(true)
    with(K, { active = YES }, function() expect((ataxia_escapeOwnsEq())).toBe(false) end)
    ataxiaBasher.enabled = false
    expect((ataxia_escapeOwnsEq())).toBe(false)
  end)
end)

describe("the one retreat when the explorer is off", function()
  local function hand(set)
    nextDoor()
    M.explore.on = false
    S.retreatSpentAt = clock
    if set then set() end
    return S._handLatchCheck()
  end
  it("comes back in a clear room when we are fit; not under 85%", function()
    expect((hand())).toBe(true)
    expect(S.retreatSpentAt).toBeNil()
    expect((hand(function() setHp(60) end))).toBeNil()
    expect(S.retreatSpentAt ~= nil).toBe(true)
  end)
  it("a retreat that never left the room is forgotten after 15 s", function()
    hand(function() S.retreatSpentAt = nil; S._retreat = { from = 100, at = clock - 16 } end)
    expect(S._retreat).toBeNil()
    hand(function() S.retreatSpentAt = nil; setHp(60); S._retreat = { from = 100, at = clock - 5 } end)
    expect(S._retreat ~= nil).toBe(true)
  end)
  it("its recovery: ends with the basher off, and the explorer takes it over when it is on again", function()
    local function tick(set)
      nextDoor()
      setHp(60)
      M.explore.on = false
      S.state, S.recoverGround, S.recoverStarted, S.recoverTarget = "recovering", true, clock, 85
      if set then set() end
      return S._handRecoverTick()
    end
    local r, why = tick(function() S.state = "idle" end)
    expect(r).toBe(false)
    expect(has(why, "no recovery")).toBe(true)
    expect(S.state).toBe("idle")
    r, why = tick(function() M.explore.on = true end)
    expect(r).toBe(false)
    expect(has(why, "explorer")).toBe(true)
    expect(#ticks).toBe(1)
    tick(function() ataxiaBasher.enabled = false end)
    expect(S.state).toBe("idle")
  end)
end)

describe("the ride home (Hermit's Seclusion, Homebound)", function()
  local function ride(set)
    world({ hp = 20 })
    mnemSeclusion, ataxiaTemp.hermitRipple = true, 30
    if set then set() end
    return S._seclusionReady()
  end
  it("is ready once; not while it runs, not a second time", function()
    expect((ride())).toBe(true)
    expect((ride(function() ataxiaTemp.seclusionSentAt = clock end))).toBe(false)
    expect((ride(function() ataxiaTemp.seclusionUsed = true end))).toBe(false)
    expect((ride(function() mnemSeclusion = nil; mnemHomebound = true; ataxiaTemp.raidoRipple = 30 end))).toBe(true)
    expect((ride(function() mnemSeclusion = nil; mnemHomebound = true; ataxiaTemp.raidoRipple = 30; ataxiaTemp.raidoUsed = true end))).toBe(false)
    mnemSeclusion, mnemHomebound = nil, nil
  end)
  it("is in flight while it waits for our balance, also after its 3 s", function()
    world({ hp = 20 })
    ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionKind = clock - (S.SECLUSION_WAIT + 2), "hermit"
    expect((S.rideInFlight())).toBe(false)
    gmcp.Char.Vitals.bal = "0"
    expect((S.rideInFlight())).toBe(true)
  end)
  it("its end waits while the return still waits for the balance", function()
    world({ hp = 20 })
    ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionKind = clock, "hermit"
    gmcp.Char.Vitals.bal = "0"
    S._rideOver()
    expect(ataxiaTemp.seclusionSentAt).toBe(clock)
    S._rideOver(true) -- the game refused it: over at once
    expect(ataxiaTemp.seclusionSentAt).toBeNil()
  end)
  it("home is told by the room's name, or by its number, never by a number of dementia", function()
    world()
    ataxiaTemp.seclusionKind, ataxiaTemp.seclusionRoom = "hermit", 200
    expect((S._homeHere())).toBe(true)
    ataxiaTemp.seclusionRoom = 777
    expect((S._homeHere())).toBe(false)
    gmcp.Room.Info.name = S.RIDE_HOME_ROOM
    expect((S._homeHere())).toBe(true)
    gmcp.Room.Info.name = nil
    ataxiaTemp.seclusionRoom = 200
    local r = with(MAP, { drActive = YES }, function() return S._homeHere() end)
    expect(r).toBe(false)
  end)
  it("the arrival: not the room we left, and not a ride that is long over", function()
    local function arrive(over)
      world({ hp = 20 })
      ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionKind, ataxiaTemp.seclusionFrom, ataxiaTemp.seclusionRoom = clock - (over.age or 1), "hermit", over.from or 100, 200
      return S.onSeclusionRoom()
    end
    expect(arrive({ from = 200 })).toBe(false)
    expect(ataxiaTemp.seclusionSentAt ~= nil).toBe(true)
    expect(arrive({ age = 5000 })).toBe(false)
    expect(ataxiaTemp.seclusionSentAt).toBeNil()
  end)
end)

describe("is there a way out?", function()
  it("bound: none; a last stand's shield: none; outdoors: the air, but not over a tumble", function()
    world()
    expect(S._routeWhyNot()).toBeNil()
    ataxia.afflictions = { webbed = true }
    expect(S._routeWhyNot()).toBe("bound")
    ataxia.afflictions = {}
    ataxiaTemp.lastStandAt = clock
    with(_G, { ataxiaBasher_lastStandLive = function() return clock end }, function()
      expect(has(S._routeWhyNot(), "shield")).toBe(true)
      expect(S._escapeRouteReady()).toBe(false)
      gmcp.Room.Info.details = {} -- outdoors the hover is a way out, but not for a stand
      expect(has(S._routeWhyNot(), "shield")).toBe(true)
      expect(S._escapeRouteReady()).toBe(false)
    end)
    world({ outdoors = true })
    MAP.rooms[200].exits, M.explore.fromRoom = {}, nil
    expect(S._routeWhyNot()).toBeNil()
    ataxiaTemp.tumbleDir = "s"
    expect(has(S._routeWhyNot(), "tumble")).toBe(true)
  end)
  it("a lock retreat with no recorded way back takes a cleared door, and only a cleared one", function()
    world({ side = true })
    M.explore.fromRoom = nil
    MAP.rooms[200].exits = { east = 300 }
    expect(S._escapeLastResort()).toBeNil()
    S._lockLeaving = { why = "a lock" }
    expect(S._escapeLastResort()).toBe("e")
    MAP.rooms[300].visited = nil
    expect(S._escapeLastResort()).toBeNil()
    S._lockLeaving = nil
  end)
  it("the other cleared door: not through lava", function()
    world({ side = true })
    MAP.rooms[200].exits = { east = 300 }
    expect((S._clearedDoor())).toBe("e")
    lavaEdge.east = true
    expect((S._clearedDoor())).toBeNil()
  end)
  it("a disengage: not while bound; and one that finds no door says so", function()
    world()
    ataxia.afflictions = { webbed = true }
    local r, why = S.disengage("a test")
    expect(r).toBe(false)
    expect(why).toBe("bound")
    S.flying, S.flightConfirmed = true, true -- up in the air too
    expect((S.disengage("a test"))).toBe(false)
    expect(S.state).toBe("idle")
    world()
    r, why = with(S, { _beginEscape = function() S._escapeNo = "no door"; return false end }, function() return S.disengage("a test") end)
    expect(r).toBe(false)
    expect(why).toBe("no door")
    expect(S._lastDisengageAt).toBeNil()
  end)
  it("a disengage in the middle of a pull ends the pull first", function()
    world({ n = 4 })
    S._maybePull()
    local ended
    local reset = S.reset
    with(S, { reset = function(w) ended = w; return reset(w) end }, function() S.disengage("a test") end)
    expect(ended).toBe("a test")
  end)
  it("names what is switched off", function()
    world()
    expect(S._enabledWhyNot()).toBeNil()
    ataxiaBasher.enabled = false
    expect(S._enabledWhyNot()).toBe("the basher is off")
    ataxiaBasher.enabled, ataxiaBasher.manual = true, false
    expect(has(S._enabledWhyNot(), "manual")).toBe(true)
  end)
end)

describe("the Hot Springs heal while we wait", function()
  it("is not cast over a tumble, in lava, or over a queued retreat; and is cast in a quiet room", function()
    local casts = 0
    local function wait(set)
      world({ hp = 50 })
      magiHotSprings, casts = true, 0
      if set then set() end
      with(_G, { ataxiaBasher_magiHotSpringsCast = function() casts = casts + 1; return true end }, function()
        local said = S._hotSpringsWait("next door")
        if said then casts = casts + 10 end
      end)
      return casts
    end
    expect(wait()).toBe(11) -- cast, and said to the caller
    expect(wait(function() ataxiaTemp.tumbleDir = "s" end)).toBe(0)
    expect(wait(function() lava[200] = true end)).toBe(0)
    expect(wait(function() S._retreat = { from = 200, at = clock } end)).toBe(0)
  end)
end)

describe("why no hit and run starts now", function()
  local function refusal(set)
    world({ n = 4 })
    if set then set() end
    return S._hitRunRefusal(100, false)
  end
  it("lava, the reflection stand, a last stand's shield: they own the room", function()
    expect(refusal()).toBeNil()
    expect(has(refusal(function() lava[200] = true end), "lava")).toBe(true)
    with(_G, { ataxiaBasher_magiReflectActive = YES }, function() expect(has(refusal(), "reflection stand")).toBe(true) end)
    with(_G, { ataxiaBasher_lastStandLive = function() return clock end }, function()
      expect(has(refusal(function() ataxiaTemp.lastStandAt = clock end), "shield")).toBe(true)
    end)
  end)
  it("one that follows us alone is fought here", function()
    local why = refusal(function()
      ataxia.denizensHere = { [9001] = "the great boss" }
      M.run.boss = "the great boss"
      ataxiaTemp.mnemBossFollows = { ripple = 30, id = "9001" }
    end)
    expect(has(why, "follows us")).toBe(true)
  end)
  it("not back into the room that we just fled, unless we are fit", function()
    local function start(pct)
      world({ hp = pct })
      ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 30, at = clock }
      S._fled = { room = 100, at = clock }
      MAP.rooms[100].visited = true
      return with(S, { _exitRank = function() return 1 end }, function() return S._maybeHitRun(pct) end), row("hold", "the room we just fled")
    end
    local went, why = start(60)
    expect(went).toBe(false)
    expect(why ~= nil).toBe(true)
    went, why = start(100)
    expect(went).toBe(true)
    expect(why).toBeNil()
  end)
  it("the second retreat needs an exemption that carries it; a pull that does not start leaves no cycle behind", function()
    local function start(set)
      world()
      ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 30, at = clock }
      return with(S, set, function() return S._maybeHitRun(100) end), S._hitRun
    end
    expect((start({}))).toBe(true)
    local went, cycle = start({ _retreatSpent = YES, _spendExemption = NO })
    expect(went).toBe(false)
    expect(cycle).toBeNil()
    went, cycle = start({ _beginPull = NO })
    expect(went).toBe(false)
    expect(cycle).toBeNil()
  end)
  it("the player's press: with the swarm off, with nobody here, and in the middle of a tactic", function()
    local function press(set)
      world()
      if set then set() end
      local r = S.hitRunToggle()
      return r, ataxiaTemp.mnemHitRunForce ~= nil, S._hitRun
    end
    local r, on = press(function() cfg.swarm.enabled = false end)
    expect(r).toBe(false)
    expect(on).toBe(false)
    r, on = press(function() ataxia.denizensHere = {} end)
    expect(on).toBe(false)
    local cycle
    r, on, cycle = press(function() S.state = "recovering" end)
    expect(on).toBe(true)
    expect(cycle).toBeNil()
    expect(S.state).toBe("recovering")
    press(function() M.explore.moving = true end)
    local said = false
    for _, e in ipairs(echoes) do said = said or has(e, "a move is landing") end
    expect(said).toBe(true)
    press(function() lava[200] = true end)
    said = false
    for _, e in ipairs(echoes) do said = said or has(e, "standing in lava") end
    expect(said).toBe(true)
  end)
end)

describe("the walk out becomes a tumble that sheds them", function()
  local function swap(set)
    world({ hp = 60 })
    pulling()
    mnemRollHide = true
    M._heldBoons = function() return { Acrobat = true } end
    S._hitRun = { room = 200, kinds = {}, outFirst = "DYING FAST" }
    watched("s")
    gmcp.Char.Vitals.bal = "0"
    if set then set() end
    return S._walkToTumble()
  end
  it("while the walk waits for our balance (the control)", function()
    expect((swap())).toBe(true)
    expect(sentHas("tumble s")).toBe(true)
  end)
  it("not for a step that is gone, that is no walk, that the queue runs now, nor in lava", function()
    local function no(part, set)
      local r, why = swap(set)
      expect(r).toBe(false)
      expect(has(why, part)).toBe(true)
      expect(moved()).toBe(false)
    end
    no("no step of ours", function() S._moveWatch = nil end)
    no("no step of ours", function() S._moveWatch.lost = "gone" end)
    no("is no walk", function() S._moveWatch.verb = "leap" end)
    no("is no walk", function() S.mode = "wall" end)
    no("the queue runs it now", function() gmcp.Char.Vitals.bal = "1" end)
    no("lava", function() lava[200] = true end)
    no("a walk", function() S._hitRun.outFirst = nil; S._hitRun.countOnly = true; setHp(100) end)
  end)
  it("the alarm of a cycle that steps out: the tumble is the answer; at the escape line the ladder has it", function()
    swap()
    S._hitRun.swapped = nil
    sent = {}
    watched("s")
    ataxiaTemp.swarmPullDir = nil
    local owns, why, held = S.hitRunOwnsAlarm(60)
    expect(owns).toBe(true)
    expect(has(why, "tumble now")).toBe(true)
    expect(held).toBeNil()
    expect(S.hitRunOwnsAlarm(5)).toBe(false)
  end)
end)

describe("in, hit, out: the way in", function()
  local function goIn(set)
    nextDoor()
    S.state, S.mode, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort, S.backLong = "funnel", "pull", 200, 100, "n", "s", "south"
    S._hitRun = { room = 200, hit = "slaughter 9001", hitTarget = 9001, hitAt = clock, kinds = {}, seen = { [9001] = true }, names = { [9001] = "a lesser fire elemental" }, count = 1 }
    ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 30, at = clock }
    if set then set() end
    return S._hitRunGoIn()
  end
  it("goes with the hit queued (the control)", function()
    expect((goIn())).toBe(true)
    expect(sentHas("slaughter 9001")).toBe(true)
  end)
  it("the old way in: after two lost entries, with no route, with no hit, with a swarm that follows", function()
    local function old(part, set)
      expect((goIn(set))).toBe(false)
      expect(row("hold", part) ~= nil).toBe(true)
      expect(sentHas("slaughter")).toBe(false)
    end
    old("lost twice", function() S._hitRun.inHitLost = 2 end)
    old("no route recorded", function() at(200) end)
    old("no hit was recorded", function() S._hitRun.hit = nil end)
    old("follows every retreat", function() S.pursuedAt = clock end)
  end)
  it("no cycle: nothing", function()
    nextDoor()
    expect((S._hitRunGoIn())).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("the step out behind it runs from here when the step in fails: never into lava", function()
    MAP.rooms[100] = nil
    nextDoor()
    goIn(function()
      MAP.rooms[100].exits.south = 400
      MAP.rooms[400] = { visited = true, exits = {} }
      lava[400] = true
    end)
    expect(sentHas("slaughter")).toBe(false)
    expect(row("hold", "would go into lava") ~= nil).toBe(true)
  end)
  it("over our wall in there it leaps, and says so to the price of the way in", function()
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "funnel", 200, 100, "n", "s"
    S._hitRun = { room = 200, hit = "slaughter 9001", hitTarget = 9001, hitAt = clock, kinds = {}, seen = { [9001] = true }, names = {} }
    expect(S._hitRunInVerb()).toBe("walk")
    S.wallRaised[200] = "south"
    expect(S._hitRunInVerb()).toBe("leap")
    expect(has((S._hitRunEntry()), "leap n")).toBe(true)
  end)
  it("a lost entry is not sent again when we are in already, or when the pull is over", function()
    for _, set in ipairs({ function() S._hitRun.arrivedIn = clock end, function() S._hitRun.inHit = nil end, function() S.state = "idle" end }) do
      goIn()
      set()
      sent = {}
      S._hitRunResend()
      expect(#sent).toBe(0)
    end
  end)
  it("a second hit only in the room of the cycle", function()
    world()
    pulling()
    S._hitRun = { room = 200, hit = "slaughter 9001", hitTarget = 9001, hitAt = clock, kinds = {}, seen = { [9001] = true }, names = {} }
    at(100)
    local r, why = S._againWhy(3)
    expect(r).toBe(false)
    expect(why).toBe("no hit and run in this room")
  end)
end)

describe("what we record of the denizens", function()
  it("a wall of ours stopped them: the landing judges no kind", function()
    world()
    at(100)
    S._chaseArm({ from = 200, chaseIds = { ["9001"] = "x" } })
    expect(S._chasePend ~= nil).toBe(true)
    S._chasePend = nil
    S.wallRaised[200] = "south"
    S._chaseArm({ from = 200, chaseIds = { ["9001"] = "x" } })
    expect(S._chasePend).toBeNil()
    S.wallRaised = { [100] = "north" }
    S._chaseArm({ from = 200, chaseIds = { ["9001"] = "x" } })
    expect(S._chasePend).toBeNil()
  end)
  it("one that we killed next door did not stay behind", function()
    world()
    S._chasePend = { ids = { ["9001"] = "x", ["9002"] = "x" }, seen = {}, landedAt = clock, room = 100, from = 200 }
    S._chaseSlain(9001)
    expect(S._chasePend.ids["9001"]).toBeNil()
    expect(S._chasePend.ids["9002"]).toBe("x")
    S._chasePend = nil
  end)
  it("more than two thirds followed: that kind chases", function()
    world()
    ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = { ["test beast"] = { left = 10, followed = 8 } }, 1000
    expect((S.chases("a test beast"))).toBe(true)
    ataxiaBasher.chaseRecord["test beast"].followed = 5
    expect((S.chases("a test beast"))).toBeNil()
  end)
  it("damage counts for the room rate only in the tower and only above 0", function()
    world()
    local _, why = S.noteRoomHit(0, "cutting", "x")
    expect(why).toBe("no damage")
    ataxiaBasher.inMnemosyne = false
    _, why = S.noteRoomHit(500, "cutting", "a lesser fire elemental hits you.")
    expect(why).toBe("not in the tower")
    expect(ataxiaTemp.mnemRoomHits).toBeNil()
  end)
  it("two or more here: the blow belongs to the kind that its line names, whole or by its last word", function()
    world()
    ataxia.denizensHere = { [1] = "a lava wyrm", [2] = "a massive centipede" }
    local src, who = S._roomHitSource("A lava wyrm bites you.", clock)
    expect(src).toBe("denizen")
    expect(has(who, "wyrm")).toBe(true)
    src, who = S._roomHitSource("The centipede bites you.", clock)
    expect(src).toBe("denizen")
    expect(has(who, "centipede")).toBe(true)
    expect((S._roomHitSource("Something bites you.", clock))).toBeNil()
    ataxia.denizensHere = { [1] = "a wild cat", [2] = "a massive centipede" } -- a last word of three letters needs the whole name
    src, who = S._roomHitSource("A wild cat claws you.", clock)
    expect(src).toBe("denizen")
    expect(has(who, "cat")).toBe(true)
    expect((S._roomHitSource("A catapult hits you.", clock))).toBeNil()
  end)
  it("hit and run switched off has no room-rate bar", function()
    world()
    cfg.swarm.hitRunRate = 30
    expect(S._hitRunRateBar()).toBe(30)
    cfg.swarm.hitRun = false
    expect(S._hitRunRateBar()).toBe(0)
  end)
  it("a kill counts one off the room that an escape left, only of this ripple", function()
    local function kill(ripple)
      world()
      ataxiaTemp.escapeBound = { ripple = ripple, rooms = { [100] = { armed = true, leftId = 9001, leftHp = 50, leftCount = 3 } } }
      ataxia.denizensHere = {}
      S.onSlain(9001, "a lesser fire elemental")
      return ataxiaTemp.escapeBound.rooms[100].leftCount
    end
    expect(kill(30)).toBe(2)
    expect(kill(29)).toBe(3)
  end)
  it("a kill in another room with the id of one that stands here: the victim is not known", function()
    world()
    ataxiaTemp.mnemLastSlain = { id = 1 }
    S.onSlain(9001, "a lesser fire elemental", true)
    expect(ataxiaTemp.mnemLastSlain).toBeNil()
  end)
  it("the boss alone with us is noted, for the pause after a death", function()
    world()
    M.run.boss = "a lesser fire elemental"
    S._noteBoss(nil)
    expect(ataxiaTemp.mnemBossAloneAt).toBe(clock)
    ataxia.denizensHere[9002] = "a rat"
    ataxiaTemp.mnemBossAloneAt = nil
    S._noteBoss(nil)
    expect(ataxiaTemp.mnemBossAloneAt).toBeNil()
  end)
  it("SENSE: the count of each room, and two greaters make it hot", function()
    world()
    S._senseRows = { { room = "R1", name = "a greater fire elemental" }, { room = "R1", name = "a greater earth elemental" },
                     { room = "R2", name = "a rat" }, { room = "R2", name = "a rat" }, { room = "R2", name = "a rat" }, { room = "R3", name = "a rat" } }
    S._senseCommit()
    expect(S.recon.greaters.R1).toBe(2)
    local text = table.concat(echoes, " ")
    expect(has(text, "R1 (2 greaters)")).toBe(true)
    expect(has(text, "R2 (3)")).toBe(true)
    expect(has(text, "R3 (")).toBe(false)
  end)
  it("he came along: only when the boss of that room is among those here, and in the room where we landed", function()
    local function came(set)
      world()
      M.run.boss = "a lesser fire elemental"
      ataxiaTemp.mnemWalkedOut = { room = 200, from = 100, ripple = 30, boss = true, left = { ["9001"] = true } }
      if set then set() end
      return S._cameAlong(100)
    end
    expect(came()).toBe(true)
    expect(came(function() ataxiaTemp.mnemWalkedOut.room = 300 end)).toBe(false)
    expect(came(function() ataxiaTemp.mnemWalkedOut.left["9002"] = true end)).toBe(false)
    expect(came(function() M.run.boss = "a hungry wraith" end)).toBe(false) -- who stands here is not the boss
    for field, other in pairs({ from = 300, ripple = 29, boss = false }) do
      expect(came(function() ataxiaTemp.mnemWalkedOut[field] = other end)).toBe(false)
    end
  end)
end)

describe("the wait next door", function()
  local function short(set)
    nextDoor()
    S.state, S.mode, S.swarmRoom, S.funnelRoom, S.funnelAt = "funnel", "pull", 200, 100, clock
    S._hitRun = { room = 200, kinds = { "a test beast" }, count = 1 }
    M.run.lives = 3
    if set then set() end
    return S._followShortWhyNot()
  end
  it("is short for a healthy cycle; long when a nightmare can form, when our health is hidden, for a kind that chases", function()
    expect(short()).toBeNil()
    local r = with(M, { runHasAffix = function(a) return a == "Dreambound" end }, function() return short() end)
    expect(has(r, "nightmare")).toBe(true)
    r = with(_G, { ataxia_healthHidden = function() return "Bravado" end }, function() return short() end)
    expect(has(r, "hidden")).toBe(true)
    r = short(function() ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = { ["test beast"] = { left = 10, followed = 10 } }, 1000 end)
    expect(has(r, "followed")).toBe(true)
  end)
  it("does not end early while one of them stands here", function()
    nextDoor()
    ataxia.denizensHere = { [9001] = "a test beast" }
    S.funnelAt = clock - 20
    local r, why = with(S, { _funnelWholeWhy = function() return nil, 100 end }, function() return S._funnelEarly() end)
    expect(r).toBeNil()
    expect(why).toBe("a denizen is here")
  end)
  it("the heal that one round in there needs is over once we have it", function()
    nextDoor()
    S.swarmRoom, S.funnelRoom, S.fwdShort = 200, 100, "n"
    ataxiaTemp.mnemRoundNeed = { room = 200, ripple = 30, pct = 95 }
    setHp(90)
    expect(S._reenterPct(false, true)).toBe(95)
    setHp(100)
    expect(S._reenterPct(false, true)).toBeNil()
  end)
  it("the way back in: lands first, waits for a tumble in the air, and leaps our wall", function()
    local function goBack(set)
      nextDoor()
      S.state, S.mode, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort, S.backLong = "funnel", "pull", 200, 100, "n", "s", "south"
      if set then set() end
      return S._beginReenter()
    end
    expect(goBack()).toBe(true)
    expect(S.state).toBe("reenter")
    expect(sentHas("land")).toBe(false)
    goBack(function() S.flying = true end)
    expect(sent[1]).toBe("land")
    goBack(function() S.mode, S.wallRaised = "wall", { [200] = "south" } end)
    expect(sentHas("leap n")).toBe(true)
    goBack(function() S.mode, S.wallRaised = "wall", {} end)                  -- 4.7.856: a wall that does not stand is no wall to leap over
    expect(sentHas("leap n")).toBe(false)
    expect(sentHas("setalias lvmove stand/n")).toBe(true)
    goBack(function() S.mode, S.wallRaised, ataxiaTemp.tumbleDir = "wall", { [200] = "south" }, "n" end)
    expect(sentHas("leap n")).toBe(false)
  end)
  it("a room given up after its cycles is left to the sweep, not entered again", function()
    nextDoor()
    S.state, S.mode, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "funnel", "pull", 200, 100, "n", "s"
    S._spentAgain[200] = 1000
    expect(S._beginReenter()).toBe(true)
    expect(S.state ~= "reenter").toBe(true)
    expect(moved()).toBe(false)
  end)
end)

describe("the air", function()
  it("a flyer comes up while we hover: down at once; a ground recovery goes on", function()
    world({ outdoors = true, hp = 40 })
    S.state, S.recoverStarted, S.flying = "recovering", clock, true
    S.onFlightTruth("A harpy flies up to your level from below.")
    expect(S.grounded).toBe(true)
    expect(sentHas("stand/fly")).toBe(false)
    expect(row(nil, "hover compromised") ~= nil).toBe(true)
    world({ hp = 40 })
    S.state, S.recoverStarted, S.recoverGround = "recovering", clock, true
    expect(S._hoverCompromised("a test", false)).toBe(false)
    expect(S.state).toBe("recovering")
  end)
  it("dragged down: one more retreat, only from that room, soon, and while we are unfit", function()
    local function dragged(set)
      world({ hp = 40 })
      ataxiaTemp.mnemDragged = { room = 200, ripple = 30, at = clock }
      if set then set() end
      return (S._draggedBack())
    end
    expect(dragged()).toBe(true)
    expect(dragged(function() at(100) end)).toBe(false)
    expect(dragged(function() ataxiaTemp.mnemDragged.at = clock - 5000 end)).toBe(false)
    expect(dragged(function() setHp(100) end)).toBe(false)
  end)
end)

describe("the alarms of the damage rate", function()
  it("Echo of Nemuritoaure: a burst is no rate, and under 35% it is too late for it", function()
    world()
    mnemNemuritoaure = true
    local _, why = S.transfixAlarm(9000, 3000, 1)
    expect(why).toBe("a burst, not a rate yet")
    _, why = S.transfixAlarm(3000, 3000, 5)
    expect(why).toBe("already under 35%")
    mnemNemuritoaure = nil
  end)
  it("an alarm that was real is not forgotten because a lava tick came after it", function()
    world()
    local function note(real)
      S._dyingFastAt, ataxiaTemp.dyingFastReal = clock, real
      with(_G, { ataxiaBasher_isDamageRateExtreme = NO, ataxiaBasher_lavaOnlyRate = function() return true, 4000, clock end }, function() S._noteRate() end)
      return S._dyingFastAt
    end
    expect(note(clock)).toBe(clock)
    expect(note(nil)).toBeNil()
  end)
  it("Haemophiliac: the shield while we bleed and stay is asked for nobody else", function()
    world()
    local asked = 0
    with(_G, { ataxiaBasher_queueShield = function() asked = asked + 1; return true end }, function()
      S._bleedStand(900, "bound")
      expect(asked).toBe(0)
      mnemHaemophiliac = true
      S._bleedStand(900, "bound")
    end)
    expect(asked).toBe(1)
  end)
  it("Righteous Fire gives our escape back, but not from a lock that forms, nor when no escape runs", function()
    world()
    expect(S._rfKeeps()).toBeNil()
    with(_G, { ataxia_lockStage = function() return 1 end }, function() expect(has(S._rfKeeps(), "lock")).toBe(true) end)
    with(_G, { ataxiaBasher_isDamageRateExtreme = YES }, function()
      expect(S._rfRateEscape()).toBe(false)
      ataxiaTemp.escapeMode = true
      expect(S._rfRateEscape()).toBe(true)
    end)
  end)
end)

describe("the settings and the health that every rule reads", function()
  it("the old recovery bar of 75% moves to 95% once", function()
    world()
    cfg.swarm.recoverAt, cfg.swarm.recoverAt95 = 75, nil
    expect(S._cfg().recoverAt).toBe(95)
    cfg.swarm.recoverAt = 75 -- the player's own, after it
    expect(S._cfg().recoverAt).toBe(75)
  end)
  it("numbness that hides more than our health reads 1%, not the 0% of a blackout", function()
    world({ hp = 30 })
    with(_G, { ataxia_numbDebt = function() return 9000 end }, function() S.onVitals() end)
    expect(S._escaping).toBe(true)
  end)
end)

describe("the refusal of a stand and leap on a hurt leg", function()
  local LINE = "Both of your legs must be free and unhindered to do that."
  local function refuse(over, set)
    world()
    pulling()
    watched("leap", over)
    if set then set() end
    local r, why = S.onMoveLine(LINE)
    return r, why, moved()
  end
  it("the leap becomes a tumble, once", function()
    local r, _, went = refuse()
    expect(r).toBe(true)
    expect(went).toBe(true)
    expect(S._moveWatch.verb).toBe("tumble")
  end)
  it("an old one, one that was handled, and one that is lost send nothing", function()
    local r, _, went = refuse({ sentAt = clock - 5000 })
    expect(r).toBe(false)
    expect(went).toBe(false)
    r, _, went = refuse({ legHandled = true })
    expect(r).toBe(true)
    expect(went).toBe(false)
    r, _, went = refuse({ lost = "gone" })
    expect(r).toBe(true)
    expect(went).toBe(false)
  end)
end)

describe("the way back in that must heal first", function()
  it("a lock retreat whose tumble in costs more than our health now stays, and the recovery has the tick", function()
    nextDoor()
    S._lockReturn = { from = 200, at = clock, label = "LOCK" }
    local r = with(S, { _tacticalGo = function() S.state = "recovering"; return false end }, function() return S._lockGoBack() end)
    expect(r).toBe(true)
    expect(S._lockReturn ~= nil).toBe(true)
  end)
  it("a lock while a tumble is in the air: that tumble is no lock retreat with a way back", function()
    world()
    ataxiaTemp.tumbleDir = "s"
    local r = with(_G, { ataxia_lockStage = function() return 1 end }, function() return S._maybeLockRetreat(100) end)
    expect(r).toBe(true)
    expect(S._lockReturn).toBeNil()
  end)
end)

describe("a room that our hit emptied", function()
  it("a queued tumble that outran our clear: the rest of the queue goes, for 1.5 s, and only then", function()
    local function late(age, state)
      world()
      ataxiaTemp.mnemEmptyBack = { at = clock - age, room = 200 }
      S.state = state or "idle"
      local r = S._emptyBackLate()
      return r, sentHas("cq all")
    end
    local r, cleared = late(0.5)
    expect(r).toBe(true)
    expect(cleared).toBe(true)
    r, cleared = late(5)
    expect(r).toBe(false)
    expect(cleared).toBe(false)
    r, cleared = late(0.5, "pulling")
    expect(r).toBe(false)
    expect(cleared).toBe(false)
  end)
  it("the step out is not taken back before the hit has gone", function()
    world()
    pulling()
    ataxia.denizensHere = {}
    S._hitRun = { room = 200, kinds = {}, count = 0 }
    watched("s")
    ataxiaTemp.swarmPullDir = "s"
    expect(S._emptyStayWhyNot()).toBe("the hit has not gone")
    ataxiaTemp.swarmPullDir = nil
    expect(S._emptyStayWhyNot() ~= "the hit has not gone").toBe(true)
  end)
end)

describe("a nightmare forms: in which room?", function()
  local function place(set)
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom = "funnel", 200, 100
    if set then set() end
    local room, why = S._spawnPlace("formed")
    return room, why
  end
  it("where the denizen died: the target of the room that we left; else that room when nobody is here; else here", function()
    local room, why = place(function()
      S.entrySnap = { [200] = { id = 77 } }
      ataxiaTemp.mnemLastSlain = { id = 77, at = clock }
    end)
    expect(room).toBe(200)
    expect(has(why, "the target in the swarm room")).toBe(true)
    room, why = place()
    expect(room).toBe(200)
    expect(has(why, "no denizen here")).toBe(true)
    room, why = place(function() ataxia.denizensHere = { [1] = "a rat" } end)
    expect(room).toBe(100)
    expect(has(why, "we fight here")).toBe(true)
  end)
  it("up in the air, a kill in no room that we left: below us; but not one that the game says was elsewhere", function()
    local function up(away)
      local room = place(function()
        S.state, S.swarmRoom = "recovering", nil
        S.flying, S.flightConfirmed, gmcp.Room.Info.name = true, true, "Flying above a road"
        ataxiaTemp.mnemLastSlain = { id = 77, at = clock, away = away }
      end)
      gmcp.Room.Info.name = nil
      return room
    end
    expect(up(nil)).toBe(100)
    expect(up(true)).toBeNil()
  end)
  it("it counts to those that an escape left in there", function()
    nextDoor()
    S.swarmRoom = 200
    S.entrySnap = { [200] = { id = 77 } }
    ataxiaTemp.mnemLastSlain = { id = 77, at = clock }
    ataxiaTemp.escapeBound = { ripple = 30, rooms = { [200] = { armed = true, leftLanded = true, leftId = 5, leftCount = 2 } } }
    S.onSpawnFormed("formed")
    expect(ataxiaTemp.escapeBound.rooms[200].leftCount).toBe(3)
  end)
end)

describe("which hit goes back in with us", function()
  local function aim(set)
    nextDoor()
    S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = 200, 100, "n", "s"
    S._hitRun = { room = 200, hit = "slaughter 9001", hitTarget = 9001, hitAt = clock, kinds = {}, seen = { [9001] = true, [9002] = true },
                  names = { [9001] = "a lesser fire elemental", [9002] = "a hungry wraith" } }
    target = nil
    if set then set() end
    return S._hitRunAim()
  end
  it("a spawn of an affix is on the list, whatever the area's list says", function()
    local spawn = function(name) return name == "a hungry wraith" and "Dreambound" or nil end
    local id = with(M, { spawnAffixOf = spawn }, function()
      return (aim(function()
        S._hitRun.gone = { [9001] = true }
        ataxiaBasher.mobIgnore = { "a hungry wraith" }
      end))
    end)
    expect(id).toBe(9002)
    expect((aim(function() S._hitRun.gone = { [9001] = true }; ataxiaBasher.mobIgnore = { "a hungry wraith" } end))).toBeNil()
  end)
  it("a hit for the shield goes at the same one again when nothing else is known", function()
    local id, text = aim(function() S._hitRun.hitStrip = true end)
    expect(id).toBe(9001)
    expect(text).toBe("slaughter 9001")
  end)
  it("no entry through a door that this room does not have, nor a leap that would be a tumble", function()
    aim()
    MAP.rooms[100].exits = { east = 300 }
    local text, why = S._hitRunEntry()
    expect(text).toBeNil()
    expect(has(why, "no exit north")).toBe(true)
    aim()
    text, why = with(S, { moveVerb = function() return "tumble" end }, function() return S._hitRunEntry(true) end)
    expect(text).toBeNil()
    expect(has(why, "tumble")).toBe(true)
  end)
  it("a second swing that is due in no time is not armed", function()
    world()
    pulling()
    S._hitRun = { room = 200 }
    expect((S._againArm(3, 0))).toBe(true)
    expect((S._againArm(3, 2.95))).toBe(false)
  end)
  it("the room rate of the ripple before does not make this room hard", function()
    world()
    cfg.swarm.hitRunRate = 30
    ataxiaTemp.mnemRateRooms = { [200] = { at = clock, pct = 60, ripple = 30 } }
    expect((S._roomRateHard())).toBe(true)
    ataxiaTemp.mnemRateRooms[200].ripple = 29
    expect((S._roomRateHard())).toBe(false)
  end)
end)

describe("a tumble that nobody confirmed", function()
  it("outside the tower it is over; in the tower, in the same room, it is sent again", function()
    local function check(inside)
      world()
      ataxiaBasher.inMnemosyne = inside
      ataxiaTemp.tumbleDir, ataxiaTemp.tumbleFrom = "s", 200
      S._tumbleCheck()
      return sentHas("tumble s")
    end
    expect(check(true)).toBe(true)
    expect(check(false)).toBe(false)
    expect(ataxiaTemp.tumbleDir).toBeNil()
  end)
  it("the way out of a crowd whose blows we do not know: a tumble when we are hurt", function()
    world({ hp = 60 })
    pulling()
    mnemRollHide = true
    S._hitRun = { room = 200, countOnly = true, kinds = {}, count = 1 }
    local tumbles = S._outTumbles()
    expect(tumbles).toBe(true)
    setHp(100)
    expect((S._outTumbles())).toBe(false)
  end)
end)

describe("ESCAPE in the air, and with no door", function()
  local function press(set, opts)
    world(opts or { hp = 60 })
    ataxiaTemp.mnemOut = { from = 200, at = clock, ripple = 30, stage = "leaving" }
    if set then set() end
    return S._outLeave()
  end
  it("up already: hold the height and heal there; the order knows that it hovers", function()
    expect((press(function() S.flying, S.flightConfirmed = true, true end))).toBe(true)
    expect(S.state).toBe("recovering")
    expect(ataxiaTemp.mnemOut.hover).toBe(true)
    expect(sentHas("fly")).toBe(false)
  end)
  it("outdoors it flies up, and heals to the bar of the way back in", function()
    expect((press(nil, { hp = 60, outdoors = true }))).toBe(true)
    expect(ataxiaTemp.mnemOut.hover).toBe(true)
    expect(S.recoverTarget).toBe(85)
  end)
  it("a block, or an escape that does not start, is the answer: the order does not say that we left", function()
    local r, why = with(S, { _retreatBlock = function() return "Prey" end }, function() return press() end)
    expect(r).toBeNil()
    expect(why).toBe("Prey")
    r, why = with(S, { _beginEscape = function() S._escapeNo = "no door"; return false end }, function() return press() end)
    expect(r).toBeNil()
    expect(why).toBe("no door")
  end)
end)

describe("the last rules", function()
  it("a DIAGNOSE stamp from the future is no fresh answer: the recovery asks", function()
    world({ hp = 60 })
    S.state, S.recoverGround, S.recoverStarted, S.recoverTarget = "recovering", true, clock, 85
    ataxia.afflictions = { nausea = true }
    S._rp, S._diagAt = nil, clock + 100
    S._recoverWatch(S._cfg())
    expect(sentHas("diagnose")).toBe(true)
  end)
  it("the player's ESCAPE and the kite keep their escape when Righteous Fire heals us", function()
    world()
    ataxiaTemp.mnemOut = { from = 200, at = clock, ripple = 30, stage = "leaving" }
    expect(has(S._rfKeeps(), "ESCAPE")).toBe(true)
    ataxiaTemp.mnemOut = nil
    with(K, { active = YES }, function() expect(has(S._rfKeeps(), "kite")).toBe(true) end)
  end)
  it("Righteous Fire is ready only when we hold the boon", function()
    world()
    mnemWrathRighteousness = nil
    expect(S._rfReady()).toBe(false)
    mnemWrathRighteousness = true
    expect(S._rfReady()).toBe(true)
    mnemWrathRighteousness = nil
  end)
  it("Reckless Rage: no shield will help at critical health", function()
    world()
    with(_G, { ataxiaBasher_recklessRage = YES }, function() expect(has(S._escapeFloorWhyNot(), "Reckless Rage")).toBe(true) end)
  end)
  it("bound and bleeding out under Haemophiliac: the shield is asked for", function()
    world({ hp = 80 })
    mnemHaemophiliac = true
    ataxia.vitals.bleed = 5000
    ataxia.afflictions = { webbed = true }
    local asked = 0
    with(_G, { ataxiaBasher_queueShield = function() asked = asked + 1; return true end }, function() S.onVitals() end)
    ataxia.vitals.bleed = nil
    expect(asked).toBe(1)
  end)
  it("a spent retreat back into the room we fled goes only before a blow that kills", function()
    world({ hp = 60 })
    S._fled = { room = 100, at = clock }
    expect((S._spendExemption("s"))).toBe(false)
    expect(row("retreat anyway")).toBeNil()
    with(S, { _lethalHit = function() return true, "a test" end }, function() expect((S._spendExemption("s"))).toBe(true) end)
  end)
  it("`bash` off in the middle of a tactic ends it", function()
    world({ n = 4 })
    S._maybePull()
    expect(S.state).toBe("pulling")
    handlers["basher disabled"]()
    expect(S.state).toBe("idle")
  end)
  it("a leg affliction that the game takes away is heard", function()
    world()
    local got
    gmcp.Char.Afflictions = { Remove = { "brokenleftleg" } }
    with(S, { onLegAffRemoved = function(a) got = a end }, function() handlers["gmcp.Char.Afflictions.Remove"]() end)
    gmcp.Char.Afflictions = nil
    expect(got).toBe("brokenleftleg")
  end)
end)

describe("which way out counts for the alarm of an Echo of Nemuritoaure", function()
  it("no tumble when the way out is the hover", function()
    world()
    ataxia.afflictions = { brokenleftleg = 1, prone = 1 } -- standing it is a walk (S._hurtWalks)
    local fly = { _canHover = YES, _indoors = NO, _backDir = function() return "s" end, moveVerb = function() return "tumble" end, _retreatBlock = NO }
    with(S, fly, function()
      local can, why = S._tumbleOut(50)
      expect(can).toBe(false)
      expect(has(why, "hover")).toBe(true)
    end)
    fly._indoors = YES -- in a building nothing flies: the same leg leaves by the tumble
    expect((with(S, fly, function() return S._tumbleOut(50) end))).toBe(true)
  end)
  it("and the way out on foot: a question that its own answer asks does not go round", function()
    world()
    local depth, inner = 0, nil
    with(S, { _backDir = function()
      depth = depth + 1
      if depth < 4 then inner = select(2, S._tumbleOut(50)) end
      return "s"
    end, _retreatBlock = NO }, function() S._tumbleOut(50) end)
    expect(depth).toBe(1)
    expect(has(inner, "inside its own answer")).toBe(true)
    depth = 0
    with(S, { _backDir = function()
      depth = depth + 1
      if depth < 4 then S._footGoes() end
      return "s"
    end, _retreatBlock = NO }, function() S._footGoes() end)
    expect(depth).toBe(1)
  end)
end)

describe("the record of who follows us", function()
  it("one of an older version is not read, and it is not deleted by the reading", function()
    world()
    local old = { ["a lesser fire elemental"] = { left = 5, followed = 5 } }
    ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = old, 0
    expect(S._chaseTable(false)).toBeNil()
    expect(ataxiaBasher.chaseRecord).toBe(old)
    expect(next(S._chaseTable(true))).toBeNil() -- the next write starts a new one
  end)
  it("one that died after the judging is no late follower", function()
    world()
    S._chasePend = { ids = { ["9001"] = "x" }, seen = {}, landedAt = clock, room = 200, from = 100, verdict = { x = false }, slain = {} }
    S._chaseSlain(9001)
    expect(S._chasePend.slain["9001"]).toBe(true)
    S._chasePend = nil
  end)
end)

describe("a slain denizen leaves every list of those that we left", function()
  it("the pull's two lists", function()
    world()
    ataxiaTemp.mnemPullIds = { ids = { ["9001"] = true, ["9002"] = true }, prev = { ["9001"] = true } }
    S._leftSlain(9001)
    expect(ataxiaTemp.mnemPullIds.ids["9001"]).toBeNil()
    expect(ataxiaTemp.mnemPullIds.prev["9001"]).toBeNil()
    expect(ataxiaTemp.mnemPullIds.ids["9002"]).toBe(true)
  end)
end)

describe("a deadly room when the first retreat is still ours", function()
  local function leave(deadly, chased)
    world({ hp = 60 })
    with(S, { _roomDeadly = function() return deadly, "a test" end, _pursued = function() return chased end }, function() S._spendExemption("s") end)
    return row("retreat anyway", "DEADLY ROOM") ~= nil
  end
  it("says that we leave although they follow, and only then", function()
    expect(leave(true, true)).toBe(true)
    expect(leave(true, false)).toBe(false)
    expect(leave(false, true)).toBe(false)
  end)
end)

describe("hit and run: when it may not start, and what it counts", function()
  it("switched off, the count rule has no bar", function()
    world()
    expect(S._hitRunCountBar() > 0).toBe(true)
    cfg.swarm.hitRun = false
    expect(S._hitRunCountBar()).toBe(0)
  end)
  it("pressed in a room with no denizen it does not run", function()
    world()
    ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 30, at = clock }
    expect((S._hitRunWhy())).toBe(true)
    ataxia.denizensHere = {}
    local go, why = S._hitRunWhy()
    expect(go).toBe(false)
    expect(has(why, "no denizen here")).toBe(true)
  end)
  it("the record of a stand in a small crowd is for 1 or 2, and that of the count rule for 3 or 4", function()
    local function noted(n, small)
      world()
      S._standShadow(n, "a test", small)
      return (ataxiaTemp.mnemStandShadowSmall and "small " or "") .. (ataxiaTemp.mnemStandShadow and "count" or "")
    end
    expect(noted(2, true)).toBe("small ")
    expect(noted(3, true)).toBe("")
    expect(noted(0, true)).toBe("")
    expect(noted(3)).toBe("count")
    expect(noted(2)).toBe("")
  end)
  it("a second hit needs a hit that can go", function()
    world()
    pulling()
    S._hitRun = { room = 200, kinds = {} }
    with(S, { _againWhy = function() return true, "a test" end, _hitRunHit = function() return nil, "the target is gone" end }, function()
      expect(S._againNow(1)).toBe(false)
    end)
    expect(#sent).toBe(0)
  end)
  it("no way in with a hit that is unknown, or that is no single alias", function()
    local function goIn(fields)
      nextDoor()
      S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort, S.state = 200, 100, "n", "s", "funnel"
      S._hitRun = { room = 200, kinds = {}, count = 1 }
      ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 30, at = clock }
      local r = with(S, fields, function() return S._hitRunGoIn() end)
      return r, sentHas("lvmove")
    end
    local hit = function() return "slaughter 9001", nil, {}, 9001 end
    local r, out = goIn({ _hitRunHit = hit })
    expect(r).toBe(true)
    expect(out).toBe(true)
    r, out = goIn({ _hitRunHit = function() return nil, "the target is gone" end })
    expect(r).toBe(false)
    expect(out).toBe(false)
    expect(row("hold", "the target is gone") ~= nil).toBe(true)
    r = with(_G, { ataxia_setChainAlias = function() return false, "too long" end }, function() return (goIn({ _hitRunHit = hit })) end)
    expect(r).toBe(false)
    expect(sentHas("bloodshield")).toBe(false)
    expect(row("hold", "too long") ~= nil).toBe(true)
  end)
  it("the reading of the target counts only after an arrival that we noted", function()
    world()
    ataxiaTemp.targetInfoAt, ataxiaTemp.targetInfoId = clock, 9001
    ataxiaTemp.roomArrival = nil
    local fresh, why = S._readingFresh(9001)
    expect(fresh).toBe(false)
    expect(has(why, "no arrival noted")).toBe(true)
  end)
end)

describe("a room that our hit emptied is not one that we left", function()
  it("its list of those left alive goes", function()
    world()
    pulling()
    ataxiaTemp.mnemLeftRooms = { rooms = { [200] = { ids = { ["9001"] = true } }, [300] = { ids = {} } } }
    with(S, { _emptyStayWhyNot = function() return nil end }, function() expect(S._emptyStay()).toBe(true) end)
    expect(ataxiaTemp.mnemLeftRooms.rooms[200]).toBeNil()
    expect(ataxiaTemp.mnemLeftRooms.rooms[300] ~= nil).toBe(true)
  end)
end)

describe("a move that cannot go", function()
  it("ends the pull that waited for it; a state that waits for no move stays", function()
    world()
    pulling()
    S._moveCannotGo(nil, "a test")
    expect(S.state).toBe("idle")
    world({ hp = 60 })
    S.state, S.swarmRoom = "recovering", 200
    S._moveCannotGo(nil, "a test")
    expect(S.state).toBe("recovering")
    expect(#ticks).toBe(0)
  end)
  it("the queued way in of the hit and run answers for itself", function()
    world()
    pulling()
    with(S, { _hitRunInLost = YES }, function() S._moveCannotGo(nil, "a test") end)
    expect(S.state).toBe("pulling")
  end)
end)

describe("the swarm with no gate open", function()
  it("names the first thing that is off", function()
    world()
    expect(S._panicGateWhyNot()).toBeNil()
    cfg.swarm.enabled = false
    expect(has(S._panicGateWhyNot(), "swarm tactics are off")).toBe(true)
    cfg.swarm.enabled = true
    M.explore.on = false
    ataxiaBasher.manual = false
    expect(has(S._panicGateWhyNot(), "manual")).toBe(true)
  end)
  it("with the explorer on, its tick alone gives the one retreat back", function()
    world()
    ataxia.denizensHere = {}
    S.retreatSpentAt = clock
    local back = S._handLatchCheck()
    expect(back).toBeNil()
    expect(S.retreatSpentAt).toBe(clock)
    M.explore.on = false
    expect((S._handLatchCheck())).toBe(true)
    expect(S.retreatSpentAt).toBeNil()
  end)
end)

describe("rooms that an escape left alive", function()
  it("the marks of the ripple before are not judged in this one", function()
    local function landed(ripple)
      world()
      at(100)
      ataxiaTemp.escapeBound = { ripple = ripple, rooms = { [200] = { leftId = 9001, leftAt = clock - 1 } } }
      S._leftAliveWatch()
      return ataxiaTemp.escapeBound.rooms[200].leftLanded
    end
    expect(landed(30)).toBe(true)
    expect(landed(29)).toBeNil()
  end)
end)

describe("the ride home", function()
  local function home(esc)
    world()
    at(1)
    ataxiaTemp.seclusionSentAt, ataxiaTemp.seclusionFrom = clock, 200
    ataxiaTemp.rfDeathHold = { at = clock }
    ataxiaTemp.seclusionOwn = { esc = 5 }
    ataxiaTemp.escapeMode = true
    S._escapeT, S._holdT = esc, nil
    S.onSeclusionRoom(true)
    S._escapeT = nil
    return ataxiaTemp.escapeMode
  end
  it("after a death that is being judged it ends its own escape, and not one that was armed since", function()
    expect(home(5)).toBeNil()
    expect(home(6)).toBe(true)
  end)
end)

describe("small things of the tick", function()
  it("the landing next door ends the wait for the hit and run's way in", function()
    nextDoor()
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "pulling", 200, 100, "n", "s"
    S._hitRun = { room = 200, inHit = true, inHitAt = clock - 60, kinds = {} }
    with(S, { _hitRunArrived = YES }, function() expect(S.onTick()).toBe(true) end)
    expect(row(nil, "no arrival in")).toBeNil()
  end)
  it("a pull that lands in another room beside a denizen keeps the way back of the lock retreat", function()
    world({ side = true, hp = 60 })
    pulling()
    at(300)
    ataxia.denizensHere = { [9100] = "a hungry wraith" }
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt, ataxiaTemp.mnemRoomEnteredAt = 300, clock, clock - 1
    S._lockReturn = { from = 200, at = clock, label = "LOCK" }
    S.onTick()
    expect(S.state).toBe("idle")
    expect(S._lockReturn ~= nil).toBe(true)
  end)
  it("the melt of our wall is told once, and sent each time", function()
    world()
    ataxia.denizensHere = {}
    S.wallRaised = { [200] = "south" }
    local told = 0
    with(S, { _bracers = function() return 77 end }, function()
      for _ = 1, 3 do
        rows = {}
        S.onTick()
        clock = clock + 2
        if row("melt the wall") then told = told + 1 end
      end
    end)
    expect(told).toBe(1)
    local n = 0
    for _, c in ipairs(sent) do if has(c, "point 77 at icewall") then n = n + 1 end end
    expect(n).toBe(3)
  end)
  it("a ride home that went is the whole answer of the prompt", function()
    world({ hp = 20 })
    local kite = 0
    with(S, { _maybeSeclusion = YES }, function()
      with(K, { active = function() kite = kite + 1; return false end }, function() S.onVitals() end)
    end)
    expect(kite).toBe(0)
  end)
  it("under water is said once in a ripple", function()
    world()
    S.onUnderwaterRefused()
    S.onUnderwaterRefused()
    local n = 0
    for _, r in ipairs(rows) do if r.act == "no flying this ripple" then n = n + 1 end end
    expect(n).toBe(1)
    mnemDeluge = nil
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
