-- test_escape_answers_2026_12_24.lua -- v4.7.846: what the Serpent wade of 2026-12-23 (OURS, raw record 2026-12-23_142055) showed about our own
-- way out. REAL code: basher/001, mnemosyne/009 and the trigger mnemosyne/114. One shared Lua state: every global is put back at the end.
ataxia_isMaintainer = function() return true end
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 900000
getEpoch = function() return clock end
local echoes, sent, rows, timers, disarmed = {}, {}, {}, {}, 0
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
send = function(c) sent[#sent + 1] = tostring(c) end
tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f, s = s }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
gmcp = { Room = { Info = { area = "", num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Serpent" }, Vitals = { hp = 30000, maxhp = 30000, bal = "0", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 100, hp = 30000, maxhp = 30000, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp, bashStats, target = {}, {}, nil

local cfg, boons = { swarm = {} }, {}
local LONG = { n = "north", s = "south", e = "east", w = "west", u = "up", d = "down" }
local SHORT = {}
for s, l in pairs(LONG) do SHORT[l] = s end
local MAP = {
  current = 200, rooms = {},
  OFFSETS = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 } },
  OPPOSITE = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up" },
  normDir = function(d) return LONG[d] or (SHORT[d] and d) or nil end,
  shortDir = function(d) return SHORT[d] or d end,
}
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 45 },
  explore = { on = true, fromRoom = 100, fromDir = "n", lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() return nil end, _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end, _denizenCount = count,
  _scheduleTick = function() end, _tacticalArm = function() ataxia.mnemosyne.explore.moving, ataxia.mnemosyne.explore.tacticalMove = true, true end,
  _disarmMove = function() disarmed = disarmed + 1; ataxia.mnemosyne.explore.moving = nil end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end, echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end, roomIsLava = function() return false end, edgeIsLava = function() return false end,
  _heldBoons = function() return boons end,
}
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, f in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/001_Bashing_Functions.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do
  local okL, e = pcall(dofile, SCR .. f)
  if not okL then error("failed to load " .. f .. ": " .. tostring(e), 0) end
end
local M = ataxia.mnemosyne
local S = M.swarm

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function sentN(part) local n = 0 for _, c in ipairs(sent) do if has(c, part) then n = n + 1 end end return n end
local function row(act, part) for _, r in ipairs(rows) do if r.act == act and (not part or has(r.why, part)) then return r end end end
-- One line of the game through the real trigger 114: its own patterns decide.
local TL = dofile("src_new/tests/trigger_lib.lua")
local T114 = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/114_Escape_Move_Answer.lua"
local PATS = TL.patterns(T114)
local function game(text)
  if not TL.anyMatches(PATS, text) then return false end
  local l, m = line, matches
  line, matches = text, { text }
  dofile(T114)
  line, matches = l, m
  return true
end
local function run(max) -- the timers that are due within `max` s
  clock = clock + (max or 0)
  for _, t in ipairs(timers) do if t.f and t.at <= clock then local f = t.f; t.f = nil; f() end end
end
local function health(hp)
  ataxia.vitals.hp, ataxia.vitals.hpp = hp, math.floor(hp * 100 / 30000)
  gmcp.Char.Vitals.hp = hp
end
local function at(room) MAP.current = room; gmcp.Room.Info.num = room
  ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = clock, room, clock end

-- The fight room 200; the room we came from (100, south); a second door west to 150 with `west`.
local function world(opts)
  opts = opts or {}
  clock = clock + 1000
  S.reset("fixture")
  S.onRipple()
  sent, echoes, rows, timers, disarmed = {}, {}, {}, {}, 0
  ataxiaTemp = { denizenState = {} }
  bashStats, ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}, {}
  S._lastEmergencyAt, S._lastDisengageAt, S._lastPanicAt, S._dyingFastAt, S._leftAt, S._retreat = nil, nil, nil, nil, nil, nil
  S.state, S.mode, S.pursuedAt, S.wallRaised, S.icyRooms = "idle", nil, nil, {}, {}
  S.grounded, S.flying, S.flightConfirmed = nil, nil, nil
  cfg.swarm, boons = { enabled = true, threshold = 3, hitRunRate = 0 }, {}
  MAP.rooms = { [100] = { visited = true, exits = { north = 200 } }, [200] = { visited = true, exits = { south = 100 } } }
  if opts.west then MAP.rooms[200].exits.west = 150; MAP.rooms[150] = { visited = true, exits = { east = 200 } } end
  M.run.ripple, M.run.boss = 45, nil
  M.explore.on, M.explore.moving, M.explore.settling, M.explore.fromRoom, M.explore.fromDir = true, nil, nil, 100, "n"
  M.explore.tacticalMove, S.retreatSpentAt, S._graveGrabs = nil, nil, nil
  gmcp.Room.Info.details = opts.out and {} or { "indoors" }
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "0", "1"
  ataxia.afflictions, ataxia.defences = {}, {}
  mnemRollHide, mnemTerrorSkies, mnemDeluge, mnemMaklaksPromise, mnemHomebound, mnemSeclusion = opts.roll == true, false, nil, nil, nil, nil
  if opts.acrobat then boons["Acrobat"] = true end
  ataxia.denizensHere = { ["9001"] = "a wizened imp mage", ["9002"] = "a savage hellcat" }
  target = 9001
  at(200)
  clock = clock + 5
  health(30000)
end
-- A hit and run whose hit has gone: the step out `verb` waits for the hit's balance.
local function stepping(verb)
  S.state, S.mode = "pulling", "pull"
  S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort = 200, 100, "s", "south", "n"
  S._hitRun = { room = 200, count = count(), kinds = S._kindsHere(), at = clock }
  S._noteRetreat(200)
  M._tacticalArm("s")
  S._watchMove("s", function() return S._tacticalGo("s") end, verb)
end
local function held() -- what the game answers when the entry runs behind the hit (OURS, 17:11:51.200)
  clock = clock + 0.1 -- never in the instant of our send (009 RUN_STALE)
  game("[System]: Running queued free command: LVMOVE")
  game("You must regain balance first.")
  game("stand was added to your balance queue.")
  game("s was added to your balance queue.")
end

local ok, err = pcall(function()

describe("our hit killed the last one: the step out is taken back", function()
  local function emptied()
    world({ roll = true, acrobat = true })
    stepping("tumble")
    held()
    sent = {}
    ataxia.denizensHere = {}
    S.onVitals()
  end
  it("0.15 s after the prompt that shows nobody: cq all, idle, the one retreat still ours", function()
    emptied()
    expect(sentN("cq all")).toBe(0)
    run(0.1)
    expect(S.state).toBe("pulling")
    run(0.1)
    expect(sentN("cq all")).toBe(1)
    expect(S.state).toBe("idle")
    expect(S._moveWatch).toBeNil()
    expect(S._retreat).toBeNil()
    expect(S._hitRun).toBeNil()
    expect(disarmed > 0).toBeTrue() -- else explore.moving holds the ticks
    expect(M.explore.moving).toBeNil()
    expect(ataxiaTemp.swarmHold).toBeNil()
    expect(row("stay", "the room is empty") ~= nil).toBeTrue()
  end)
  it("a nightmare that forms in the 0.15 s keeps the step out", function()
    emptied()
    ataxia.denizensHere = { ["9100"] = "a manifested nightmare" }
    run(0.2)
    expect(S.state).toBe("pulling")
    expect(sentN("cq all")).toBe(0)
  end)
  it("not when the tumble began, the queue ran the step, the list is not this room's, over a wall, or in lava", function()
    for _, change in ipairs({
      function() ataxiaTemp.tumbleDir = "south" end,
      function() S._moveWatch.held = nil end,
      function() ataxiaTemp.denizensRoomAt = ataxiaTemp.mnemRoomEnteredAt - 1 end,
      function() S.mode = "wall" end,
      function() M.roomLava = function() return true end end,
    }) do
      emptied()
      change()
      run(0.2)
      M.roomLava = nil
      expect(S.state).toBe("pulling")
      expect(sentN("cq all")).toBe(0)
      ataxiaTemp.tumbleDir = nil
    end
  end)
  it("the clear came too late: what we queued since does not run where the tumble lands", function()
    emptied()
    run(0.2)
    sent = {}
    clock = clock + 0.3
    S.onTumbleStart("south")
    expect(sentN("cq all")).toBe(1)
    expect(S.state).toBe("idle")
    expect(S._retreat).toBeNil()
    S.onTumbleDone()
  end)
end)

describe("dying fast while a walk out waits", function()
  local extreme
  local function alarm(opts)
    world(opts)
    stepping("walk")
    health(25500) -- 85%, as at 17:11:49
    gmcp.Char.Vitals.eq = "0"
    sent = {}
    extreme = ataxiaBasher_isDamageRateExtreme
    ataxiaBasher_isDamageRateExtreme = function() return true end
    clock = clock + 1
    S.onVitals()
    ataxiaBasher_isDamageRateExtreme = extreme
  end
  it("Roll Hide with Acrobat: the walk becomes the tumble, with no hit in front, once", function()
    alarm({ roll = true, acrobat = true })
    expect(has(tostring(ataxiaTemp.chainAlias and ataxiaTemp.chainAlias.lvmove and ataxiaTemp.chainAlias.lvmove.text), "tumble s")).toBeTrue()
    expect(sentN("cq all")).toBe(1)
    expect(S._moveWatch.verb).toBe("tumble")
    expect(S.state).toBe("pulling")
    local n = #sent
    S._moveWatch.verb = "walk" -- asked again in the same cycle: nothing
    local again, why = S._walkToTumble()
    expect(again).toBeFalse()
    expect(why).toBe("asked before")
    expect(#sent).toBe(n)
  end)
  it("without Acrobat (4 s in the room) or without Roll Hide the walk stays, and the alarm starts no cooldown", function()
    for _, o in ipairs({ { roll = true }, {} }) do
      alarm(o)
      expect(S._moveWatch.verb).toBe("walk")
      expect(sentN("cq all")).toBe(0)
      expect(S._lastEmergencyAt).toBeNil()
      expect(row("hold", "the hit and run is already stepping out") ~= nil).toBeTrue()
    end
  end)
  it("not when the queue ran it, nor through a door behind which we left some alive", function()
    world({ roll = true, acrobat = true })
    stepping("walk")
    S._dyingFastAt = clock
    S._moveWatch.ranAt = clock
    expect(select(2, S._walkToTumble())).toBe("the queue ran the step")
    S._moveWatch.held = "balance"
    ataxiaTemp.mnemLeftRooms.rooms[100] = { ids = { ["77"] = "an agitated jaguar" }, at = clock }
    expect(select(2, S._walkToTumble())).toBe("some were left alive behind that door")
    ataxiaTemp.mnemLeftRooms.rooms[100] = nil
    S._leftAt = nil
    expect((S._walkToTumble())).toBeTrue()
  end)
end)

describe("dragged down by a tentacle", function()
  local function drag(hp, change)
    world({ out = true, west = true })
    ataxia.denizensHere = {} -- the sky's list
    S.state, S.flying, S.flightConfirmed = "recovering", true, true
    S.retreatSpentAt = clock - 18 -- the one retreat is spent
    ataxiaTemp.mnemSpentRipple = 45
    health(hp)
    ataxia.afflictions = hp < 29000 and { sensitivity = true } or {}
    if change then change() end
    sent = {}
    S.onDraggedDown()
  end
  it("the queue goes, the room's list is asked for, and the drag opens the one retreat once", function()
    drag(14000)
    expect(sent[1]).toBe("cq all")
    expect(sentN("ql")).toBe(1)
    expect(S.state).toBe("pulling")
    expect(row("retreat anyway", "DRAGGED DOWN") ~= nil).toBeTrue()
    expect(ataxiaTemp.mnemDragged.used).toBeTrue()
    expect(S._lastEmergencyAt).toBe(clock)
  end)
  it("not back to one that we left alive: the other cleared door", function()
    drag(14000, function() ataxiaTemp.mnemLeftRooms = { ripple = 45, rooms = { [100] = { ids = { ["77"] = "an agitated jaguar" }, at = clock } } } end)
    expect(S.state).toBe("pulling")
    expect(S.backShort).toBe("w")
  end)
  it("a second drag in the ripple does not open it again, says why, and stamps no emergency", function()
    drag(14000, function() ataxiaTemp.mnemDragged = { room = 200, ripple = 45, at = clock, used = true } end)
    expect(S.state).toBe("idle")
    expect(S._lastEmergencyAt).toBeNil()
    expect(row("hold", "no way out now: ") ~= nil).toBeTrue()
  end)
  it("the empty list of the sky is no empty room: no healing here until the room's own list is in", function()
    drag(14000, function() ataxiaTemp.mnemDragged = { room = 200, ripple = 45, at = clock, used = true } end)
    expect(S.onTick()).toBeTrue()
    expect(S.state).toBe("idle")
    expect(S._roomListProven()).toBeFalse()
    expect(S._roomListFresh()).toBeFalse()
    expect(S._rateAlarmHere()).toBeTrue()
    clock = clock + 0.1
    ataxia.denizensHere = { ["420103"] = "an elite quisalis assassin" }
    ataxiaTemp.denizensRoomAt = clock
    expect(S._roomListProven()).toBeTrue()
    drag(14000, function() ataxiaTemp.mnemDragged = { room = 200, ripple = 45, at = clock, used = true } end)
    clock = clock + 2 -- no list came: not for ever
    expect(S._skyList()).toBeFalse()
  end)
end)

describe("the hit and run's way out", function()
  local function big() -- one attack over the bar in this room
    M.run.ripple = 45
    ataxiaTemp.mnemHitRunForce = { room = 200, ripple = 45, at = clock }
  end
  local function start(opts, hp)
    world(opts)
    gmcp.Char.Vitals.bal = "1"
    ataxiaTemp.mnemLeftRooms = { ripple = 45, rooms = { [100] = { ids = { ["383552"] = "an agitated jaguar" }, at = clock } } }
    local w = S._hitRunWhy
    S._hitRunWhy = function() return true, "one attack here took 6300", 6300, 4000 end
    health(hp or 30000)
    local r = S._maybeHitRun(ataxia.vitals.hpp, { alarm = hp ~= nil })
    S._hitRunWhy = w
    return r
  end
  it("another cleared room before the one where we left a denizen alive (17:35:30)", function()
    expect(start({ west = true })).toBeTrue()
    expect(S.backShort).toBe("w")
    expect(S.fwdShort).toBe("e")
    expect(S.funnelRoom).toBe(150)
  end)
  it("no other door: in health we fight here, dying fast we go", function()
    expect(start({})).toBeFalse()
    expect(row("hold", "where we left 1 alive") ~= nil).toBeTrue()
    expect(start({}, 13500)).toBeTrue()
    expect(S.backShort).toBe("s")
  end)
  it("the line that names the other door comes once, with the step, and not at a refusal", function()
    expect(start({ west = true })).toBeTrue()
    expect(S.state).toBe("pulling")
    local n = 0
    for _, r in ipairs(rows) do if has(r.why, "stepping out w, not s") then n = n + 1 end end
    expect(n).toBe(1)
    -- Three of them, the count rule, and the one retreat is spent: we stay, on every prompt.
    world({ west = true })
    gmcp.Char.Vitals.bal = "1"
    ataxia.denizensHere["9003"] = "a robed dwarf"
    ataxiaTemp.mnemLeftRooms = { ripple = 45, rooms = { [100] = { ids = { ["1"] = "an agitated jaguar" }, at = clock } } }
    S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock, 45
    health(28000)
    for _ = 1, 6 do clock = clock + 0.4; at(200); S.onVitals() end
    expect(S.state).toBe("idle")
    expect(row("hold", "we already left one room") ~= nil).toBeTrue()
    expect(row("hold", "stepping out w")).toBeNil()
  end)
  it("a denizen that walked away does not close its room for the ripple", function()
    world({})
    ataxiaTemp.mnemLeftRooms = { ripple = 45, rooms = { [100] = { ids = { ["1"] = "an elephant" }, at = clock } } }
    expect(S._stayedLately(100)).toBe("1")
    ataxia.denizensHere = {}
    at(100)
    ataxiaTemp.denizensRoomAt = clock - 1 -- the list in hand is still the last room's
    S.onVitals()
    expect(S._stayedLately(100)).toBe("1")
    ataxiaTemp.denizensRoomAt = clock
    S.onVitals()
    at(200)
    expect(S._stayedLately(100)).toBeNil()
  end)
  it("the record is who stood there when we left, and it ends after two minutes", function()
    world({})
    stepping("walk")
    ataxia.denizensHere["9003"] = "a robed dwarf"
    S.onVitals()
    at(100)
    ataxia.denizensHere = {}
    expect(S._stayedLately(200)).toBe("3")
    clock = clock + 121
    expect(S._stayedLately(200)).toBeNil()
  end)
end)

describe("a step that a stun or a web ate", function()
  local again
  local function eaten(ate, free, other)
    world({})
    stepping("walk")
    again = 0
    S._moveWatch.resend = function() again = again + 1 end
    held()
    expect(game("[System]: Running queued balance command: " .. (other or "S"))).toBe(other ~= "TOUCH TREE")
    expect(game(ate)).toBeTrue()
    expect(again).toBe(0)
    expect(game(free)).toBeTrue()
    return again
  end
  it("goes again on the line that frees us", function()
    expect(eaten("You are too stunned to be able to do anything.", "You are no longer stunned.")).toBe(1)
    expect(S._moveWatch.held).toBeNil()
    expect(eaten("Your legs are tangled in a mass of rope and you cannot move.", "You have writhed free of your entanglement by ropes.")).toBe(1)
  end)
  it("not when the stun ate another command of ours, and at most 6 times", function()
    expect(eaten("You are too stunned to be able to do anything.", "You are no longer stunned.", "TOUCH TREE")).toBe(0)
    expect(eaten("You are too stunned to be able to do anything.", "You are no longer stunned.", "N")).toBe(0) -- an older step's
    world({})
    stepping("walk")
    local n = 0
    S._moveWatch.resend = function() n = n + 1 end
    for _ = 1, 10 do
      game("[System]: Running queued free command: S")
      game("You are too stunned to be able to do anything.")
      game("You are no longer stunned.")
    end
    expect(n).toBe(6)
    expect(S._moveWatch.resends).toBe(0) -- the two re-sends of a lost move are untouched
  end)
end)

describe("the ride home does not wait behind another escape's clock (wade 213, ripple 47)", function()
  it("at 6% health, 0.5 s after an emergency", function()
    world({})
    mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom = true, 45, 1
    health(1800)
    S._lastEmergencyAt = clock - 0.5
    S.onVitals()
    expect(ataxiaTemp.seclusionSentAt).toBe(clock)
    ataxiaTemp.seclusionSentAt = nil
    S.reset("test")
  end)
end)

-- The basher asks its danger level before S.onVitals has its turn, and the tick has its own panic (review of v4.7.846).
describe("the ride home goes before the tumble and the hover, whoever asks first", function()
  local function low(opts, hp)
    world(opts)
    gmcp.Char.Vitals.bal = "1"
    mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom = true, 45, 1
    health(hp or 6000)
    sent = {}
  end
  local function over() ataxiaTemp.seclusionSentAt = nil; ataxiaTemp.rideTry = nil; S.reset("test") end
  local function ride() return sentN("say ride home") end
  it("the basher first: with Roll Hide, and outdoors with a hover possible: the ride, and nothing deletes it", function()
    for _, o in ipairs({ { roll = true, acrobat = true }, { out = true }, {} }) do
      low(o)
      ataxia.settings.flyItem = o.out and "levitate" or nil
      local danger = ataxiaBasher_dangerLevel()
      S.onVitals()
      expect(danger).toBe("wait")
      expect(ride()).toBe(1)
      expect(sentN("tumble")).toBe(0); expect(sentN("fly")).toBe(0)
      expect(sentN("cq all")).toBe(1) -- its own
      expect(row("panic first", "the ride home goes first") ~= nil).toBeTrue()
      ataxiaBasher.fleeThresholdPct = 60
      for i = 1, 4 do -- the next prompts, before the game answers; a sip lifts us over the panic floor, not over the flee line
        clock = clock + 0.2
        health(i < 3 and 6900 or 15000)
        expect(S._panicHpHit(ataxia.vitals.hpp)).toBe(i < 3)
        expect((ataxiaBasher_dangerLevel())).toBe("wait")
        S.onVitals()
      end
      ataxiaBasher.fleeThresholdPct = 25
      expect(ride()).toBe(1); expect(sentN("cq all")).toBe(1); expect(sentN("tumble")).toBe(0); expect(sentN("fly")).toBe(0)
      over()
    end
  end)
  it("the tick first, in the funnel; not with the explorer off, nor over a tumble that is under way", function()
    low({ roll = true, acrobat = true })
    S.state, S.funnelRoom, S.swarmRoom = "funnel", 200, 100
    S.onTick()
    expect(ride()).toBe(1); expect(sentN("tumble")).toBe(0)
    over()
    low({ roll = true, acrobat = true })
    M.explore.on = false
    expect(S._maybePanic()).toBeTrue()
    expect(ride()).toBe(0); expect(sentN("tumble")).toBe(1)
    S.reset("test")
    low({ roll = true, acrobat = true })
    S.onTumbleStart("south")
    S._maybePanic()
    expect(ride()).toBe(0)
    S.onTumbleDone(); S.reset("test")
  end)
  it("a ride that ran with no answer, or that is 3 s old, holds the basher's tumble back no longer", function()
    low({ roll = true, acrobat = true })
    ataxiaBasher_dangerLevel()
    expect(ride()).toBe(1)
    clock = clock + 3.1
    ataxiaBasher_dangerLevel()
    expect(sentN("tumble")).toBe(1)
    over()
  end)
  -- The re-check: the tumble of a rate alarm waits for the balance, "recovering", and health falls through the panic floor meanwhile.
  local function waiting(opts)
    low(opts or { roll = true, acrobat = true }, 19500)
    gmcp.Char.Vitals.bal = "0"
    local extreme = ataxiaBasher_isDamageRateExtreme
    ataxiaBasher_isDamageRateExtreme = function() return true end
    S.onVitals()
    ataxiaBasher_isDamageRateExtreme = extreme
    expect(S.state).toBe("recovering"); expect(S._retreatInFlight()).toBeTrue()
    expect(sentN("tumble")).toBe(1); expect(ride()).toBe(0)
    sent = {}
    clock = clock + 1
  end
  it("a tumble that only waits for the balance gives way to the ride at the panic floor", function()
    waiting()
    health(12000); S.onVitals()
    expect(ride()).toBe(0) -- over the floor: the tumble stays, and its recovery
    expect(S.state).toBe("recovering"); expect(S._retreatInFlight()).toBeTrue()
    health(5400); S.onVitals()
    expect(ride()).toBe(1); expect(sentN("cq all")).toBe(1); expect(sentN("tumble")).toBe(0)
    expect(S._retreat).toBeNil() -- the landing at home is not the tumble's
    clock = clock + 0.2; S.onVitals()
    expect(ride()).toBe(1); expect(sentN("cq all")).toBe(1)
    over()
    waiting() -- the basher's danger level asks first
    health(5400)
    expect((ataxiaBasher_dangerLevel())).toBe("wait")
    expect(ride()).toBe(1); expect(sentN("tumble")).toBe(0)
    over()
  end)
  it("a tumble that the game ran and held for a recovery, or that went again after a stun, gives way too", function()
    waiting()
    game("[System]: Running queued free command: LVMOVE")
    health(5400); S.onVitals()
    expect(ride()).toBe(0) -- "You begin to tumble" can still come
    game("You must regain equilibrium first.")
    game("stand was added to your equilibrium queue.")
    game("tumble s was added to your equilibrium queue.")
    expect(S._moveWatch.held ~= nil).toBeTrue()
    S.onVitals()
    expect(ride()).toBe(1)
    over()
    waiting()
    S._moveWatch.ranAt = clock - 0.6 -- it ran, nothing came of it, and the watch sent it again
    health(5400); S.onVitals()
    expect(ride()).toBe(1)
    over()
  end)
  it("the way out that outran our clear is a retreat: when the ride fails we do not go back in, and at home it is ours again", function()
    for _, how in ipairs({ "fails", "lands" }) do
      waiting()
      health(5400); S.onVitals()
      expect(ride()).toBe(1)
      clock = clock + 0.02
      S.onTumbleStart("south")
      clock = clock + 4
      ataxia.denizensHere = {}
      at(100); S.onTumbleDone()
      expect(S.onSeclusionRoom()).toBe(false)
      expect(S._retreatSpent() and true).toBeTrue()
      if how == "fails" then
        S._rideOver(true)
        gmcp.Char.Vitals.bal, sent = "1", {}
        for _ = 1, 4 do clock = clock + 0.5; S.onVitals() end
        expect(sentN("tumble")).toBe(0)
      else
        at(1)
        S.onSeclusionRoom()
        expect(S._retreatSpent() and true or false).toBe(false)
      end
      over()
    end
  end)
  it("an exemption that the replaced tumble went on is given back", function()
    waiting()
    S._moveWatch.before.reckless = clock - 1 -- S._spendExemption cleared it when the tumble was queued
    ataxiaTemp.mnemDragged = { room = 200, ripple = 45, at = clock, used = true }
    health(5400); S.onVitals()
    expect(ride()).toBe(1)
    expect(ataxiaTemp.recklessCuredAt).toBe(clock - 1)
    expect(ataxiaTemp.mnemDragged.used).toBeNil()
    over()
    low({ roll = true, acrobat = true }, 9000) -- and the tumble keeps what was there before it
    ataxiaTemp.recklessCuredAt, S.retreatSpentAt, ataxiaTemp.mnemSpentRipple = clock - 1, clock - 3, 45
    gmcp.Char.Vitals.bal, ataxia.afflictions.webbed = "0", true
    S._maybePanic(30)
    if S._moveWatch and S._moveWatch.before then expect(S._moveWatch.before.reckless).toBe(clock - 1) end
    expect(sentN("tumble")).toBe(1)
    over()
  end)
  it("a pull's step out that the ride replaces is no landed retreat", function()
    low({ roll = true, acrobat = true }, 20000)
    stepping("tumble")
    held()
    health(5400); S.onVitals()
    expect(ride()).toBe(1); expect(S._retreat).toBeNil()
    over()
  end)
  it("not once the queue ran the tumble or it began; and a ride that fails leaves the tumble to the next prompt", function()
    waiting()
    S._moveWatch.ranAt = clock
    health(5400); S.onVitals()
    expect(ride()).toBe(0)
    S._moveWatch.ranAt = nil
    S.onTumbleStart("south"); S.onVitals()
    expect(ride()).toBe(0)
    S.onTumbleDone(); S.reset("test")
    waiting()
    health(5400); S.onVitals()
    expect(ride()).toBe(1)
    gmcp.Char.Vitals.bal = "1"
    clock = clock + 3.1
    S._rideOver() -- its timer: no landing
    clock = clock + 2; S.onVitals()
    expect(sentN("tumble") + ride()).toBe(2) -- the panic's own 10 s do not count for a tumble that never went
    over()
  end)
  it("a clear that comes late (the emptied room, a panic taken back) does not delete the ride", function()
    for _, mark in ipairs({ "mnemEmptyBack", "mnemTakenBack" }) do
      low({ roll = true, acrobat = true })
      S.onVitals()
      expect(ride()).toBe(1)
      ataxiaTemp[mark] = { at = clock, room = 200 }
      local n = sentN("cq all")
      clock = clock + 0.05
      S.onTumbleStart("south")
      expect(sentN("cq all")).toBe(n)
      S.onTumbleDone()
      over()
    end
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
