-- test_sky_rest_2026_12_24.lua -- v4.7.854: a boss who comes along at every way out does not come along into the air. OURS, 2026-12-23, ripple 25, dead at
-- 14:12:02 and 14:14:28: Chief Inspector Wavel (raw record 2026-12-23_125429). The REAL map (005), explorer (008), swarm (009), sky rest (034), queue helper
-- (003) and the room list's claim run on a clock; each message goes through all the handlers of its event, the lines through the real trigger file.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local T114 = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/114_Escape_Move_Answer.lua"
local TQ = "src_new/triggers/levi_ataxia/for_levi/leviticus/general/003_Clear_Queue.lua"
-- The five rooms of both deaths, as the raw record names them.
local FIRST, SECOND, COURT, EAST, NORTH = 69971, 69791, 69496, 69918, 70046
local ROOMS = {
  [FIRST] = { n = NORTH, sw = SECOND }, [SECOND] = { e = EAST, ne = FIRST, nw = COURT }, [COURT] = { se = SECOND },
  [EAST] = { w = SECOND }, [NORTH] = { s = FIRST },
}
local WAVEL, BEAR, CONSTABLE, DETECTIVE, ASSASSIN = "Chief Inspector Wavel", "a phantom grizzly bear", "a constable", "a detective", "an elite Quisalis assassin"
local RAN = "[System]: Running queued free command: LVMOVE"

local clock, sent, rows, timers, timerId, handlers = 90000, {}, {}, {}, 0, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho = function() end
leviEcho = function() end
ataxia_boxEcho = nil
ataxia_isMaintainer = function() return true end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { act = tostring(act), why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end }, { __index = function() return function() end end })
raiseEvent = function() end
registerAnonymousEventHandler = function(name, fn)
  if type(fn) == "function" then handlers[#handlers + 1] = { name = name, fn = fn } end
  return #handlers
end
killAnonymousEventHandler = function() return true end
tempTimer = function(t, fn) timerId = timerId + 1; timers[timerId] = { at = clock + t, fn = fn }; return timerId end
killTimer = function(id) if id then timers[id] = nil end return true end
tempRegexTrigger = function() return 1 end
killTrigger = function() return true end
enableTrigger, disableTrigger = function() end, function() end
function get_Battlerage() end
mnemSingleMinded, mnemHaemophiliac, mnemConvocation, mnemDeathsDemise, mnemRollHide = false, false, false, false, false
mnemHomebound, mnemSeclusion, mnemDeluge, mnemTerrorSkies, mnemMaklaksPromise = false, false, nil, false, nil
gmcp = { Room = { Info = { num = EAST, details = { "indoors" } } }, Char = { Vitals = {}, Defences = {}, Status = { class = "Serpent" }, Items = {} } }
ataxia = { settings = { separator = "/", reporting = {} }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, denizenResist = {} }
ataxiaTemp = {}
ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
bashStats = {}
ataxia_paused = function() return false end
local flight = true
ataxia_artefact = function(what) return what == "flying" and flight end

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "misc_scripts/038_Own_Items.lua", "basher/001_Bashing_Functions.lua", "basher/003_Bash_Stats_Functions.lua",
    "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/034_Sky_Rest.lua",
    "update_stuff/003_ataxia_RoomContents_Update.lua" }) do
    dofile(SCR .. p)
  end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = {}
  M._cfg = function() return cfg end
  M.echo = function() end

  local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
  local function said(part) for _, r in ipairs(rows) do if has(r.why, part) then return true end end return false end
  local function count(part) local n = 0; for _, c in ipairs(sent) do if has(c, part) then n = n + 1 end end return n end
  local function at(part) for i, c in ipairs(sent) do if has(c, part) then return i end end end
  -- What our queue entry does, the last one sent since the list was emptied: "stand/nw".
  local function move() for i = #sent, 1, -1 do local m = sent[i]:match("^setalias lvmove (.+)$"); if m then return m end end end
  local backwards = false -- the other order of the handlers: Mudlet's own order is not ours to pick
  local function event(name)
    local from, to, by = 1, #handlers, 1
    if backwards then from, to, by = #handlers, 1, -1 end
    for i = from, to, by do if handlers[i].name == name then handlers[i].fn(name) end end
  end
  local function pass(s)
    local till = clock + s
    for _ = 1, 5000 do
      local best
      for i, x in pairs(timers) do
        if x.at <= till and (not best or x.at < timers[best].at or (x.at == timers[best].at and i < best)) then best = i end
      end
      if not best then clock = till; return end
      local x = timers[best]
      timers[best] = nil
      clock = math.max(clock, x.at)
      x.fn()
    end
    error("a loop with no time in it")
  end
  local function trigger(file, text, m)
    if not TL.anyMatches(TL.patterns(file), text) then return false end
    local l, mm = line, matches
    line, matches = text, m or { text }
    dofile(file)
    line, matches = l, mm
    return true
  end
  local function game(text) return trigger(T114, text) end
  local function list(mobs) -- the room's items: denizensHere, and the stamps of update_stuff/003
    ataxia.denizensHere = {}
    for id, name in pairs(mobs or {}) do ataxia.denizensHere[tonumber(id)] = name end
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = gmcp.Room.Info.num, clock
    ataxiaTemp.denizensListPending = { room = gmcp.Room.Info.num, at = clock }
    ataxiaTemp.denizensRoomClaimed = nil
  end
  local function info(num, up)
    local exits = {}
    for d, n in pairs(ROOMS[num]) do exits[d] = n end
    gmcp.Room.Info = { num = num, name = (up and "Flying above " or "") .. "room " .. num, exits = exits, environment = "Urban",
      details = num ~= COURT and { "indoors" } or {} }
    event("gmcp.Room")
    event("gmcp.Room.Info")
  end
  -- An arrival as the game sends it: the list first, the room 3 ms later. `late`: the list after the room (88 of 7,208, OURS).
  local function arrive(num, mobs, late)
    if late then info(num); clock = clock + 0.02; list(mobs) else list(mobs); clock = clock + 0.003; info(num) end
  end
  local function up(num) ataxia.denizensHere = {}; list({}); info(num, true) end
  local function vit(hp, bal, eq)
    gmcp.Char.Vitals = { hp = tostring(hp * 380), maxhp = "38000", bal = bal or "1", eq = eq or "1" }
    ataxia.vitals = { hpp = hp, hp = hp * 380, maxhp = 38000, mp = 20000, maxmp = 20000, bleed = 0, bal = bal ~= "0", eq = eq ~= "0" }
    event("gmcp.Char.Vitals")
  end
  local function quiet() timers, sent, rows = {}, {}, {} end

  -- Ripple 25. The sweep comes in from the east, sees the courtyard and goes to the room of the first death; he stands where `opts.room` says.
  local function wade(opts)
    opts = opts or {}
    backwards, flight = false, opts.flight ~= false
    clock = clock + 1000
    if M.explore.on then M._exploreStop("test") end
    S.reset("fixture")
    cfg.swarm = { enabled = true, threshold = 3, hitRunRate = 0 }
    for k, v in pairs(opts.swarm or {}) do cfg.swarm[k] = v end
    ataxiaTemp = { mnemVisitRipple = 25, denizenState = {} }
    ataxiaBasher.dragKinds, ataxiaBasher.chaseRecord = nil, nil
    ataxiaBasher.denizenResist = { [ataxiaBasher_mobKey(WAVEL)] = { tracks = opts.tracks ~= false or nil } }
    ataxia.afflictions, ataxia.defences = {}, {}
    ataxiaBasher_incSamples, ataxiaBasher_dmgSamples, bashStats = {}, {}, {}
    vit(100)
    S.onRipple(); MAP.reset(); MAP._ripple = nil
    M.run = { ripple = 25, active = true, boss = opts.boss or WAVEL }
    S.state, S.mode, S._lastEmergencyAt, S._lastDisengageAt, S._lastPanicAt, S._dyingFastAt = "idle", nil, nil, nil, nil, nil
    S._leftAt, S._retreat, S._fled, S.retreatSpentAt, S.pursuedAt, S._flyNotTook, S._graveGrabs = nil, nil, nil, nil, nil, nil, nil
    S.grounded, S.flying, S.flightConfirmed, S.wallRaised, S.icyRooms, S.flightDownAt = nil, nil, nil, {}, {}, nil
    M.explore.on, M.explore.moving, M.explore.settling = true, false, false
    M.explore.lavaRooms, M.explore.lavaEdges = {}, {}
    local function go(dir, num, mobs)
      MAP._lastMoveDir = MAP.normDir(dir)
      clock = clock + 3
      arrive(num, mobs)
    end
    arrive(EAST, {})
    go("w", SECOND, {})
    if not opts.noCourt then go("nw", COURT, {}); go("se", SECOND, {}) end
    if opts.room ~= SECOND then go("ne", FIRST, {}) end
    if opts.drag then opts.drag() end
    clock = clock + 20
    list(opts.mobs or { [490610] = WAVEL })
    event("gmcp.Char.Items.List")
    list(opts.mobs or { [490610] = WAVEL })
    M.explore.moving, M.explore.settling = false, false
    M.explore.fromRoom, M.explore.fromDir = opts.room == SECOND and EAST or SECOND, opts.room == SECOND and "w" or "ne" -- the ladder on foot has its door
    clock = clock + 5
    quiet()
  end
  -- The step that waits in the queue runs, and we stand in `num`.
  -- In the order of the game: the room's message stands in front of the run line of the step that brought us there.
  local function steps(num, mobs, late)
    quiet()
    arrive(num, mobs or {}, late)
    game(RAN)
  end
  local function healthy() vit(80); vit(56) end

  -- The drag of 14:10:34, in the courtyard, with a constable and a detective below; both slain 10 s later.
  local function dragged(kinds, slainToo)
    return function()
      MAP._lastMoveDir = "southwest"; clock = clock + 3; arrive(SECOND, {})
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, kinds)
      vit(24)
      expect(S.state).toBe("recovering")
      up(COURT)
      clock = clock + 1.2
      info(COURT)
      S.onDraggedDown()
      expect(S.grounded).toBeTrue()
      expect(S._dragClear()).toBeFalse()                   -- the list is not here yet
      clock = clock + 0.14
      list(kinds); info(COURT)
      S.reset("the fight went on")
      clock = clock + 10
      if slainToo then list({}) end
      S._lastEmergencyAt, S.retreatSpentAt, S._fled, S._retreat = nil, nil, nil, nil
      vit(100)
      MAP._lastMoveDir = "southeast"; clock = clock + 3; arrive(SECOND, {})
      MAP._lastMoveDir = "northeast"; clock = clock + 3; arrive(FIRST, {})
    end
  end

  describe("the two deaths of 2026-12-23, ripple 25, played again", function()
    it("14:14:11, the second: he and a bear beside us, one step from the courtyard: at 55% a WALK there, the fly on the same message, and up", function()
      wade({ room = SECOND, mobs = { [490610] = WAVEL, [490611] = BEAR } })
      healthy()
      expect(#sent).toBe(0)
      vit(55, "0")
      expect(move()).toBe("stand/nw")
      expect(S.state).toBe("pulling")
      expect(ataxiaTemp.swarmHold).toBeTrue()              -- no round of ours takes the balance in front of the FLY
      expect(said("to the open sky")).toBeTrue()
      clock = clock + 0.4
      steps(COURT, {})
      pass(0)
      expect(move()).toBe("stand/fly")
      expect(S.state).toBe("recovering")
      expect(S.retreatSpentAt).toBeNil()                   -- the one retreat of the room is not spent
      clock = clock + 0.4
      list({ [490610] = WAVEL }); vit(50)                  -- he is beside us before we are up: nothing changes
      expect(S.state).toBe("recovering")
      S.onFlightUp(); up(COURT)
      clock = clock + 2
      vit(60)
      expect(S.state).toBe("recovering")
      expect(S.hoverSeenUpAt ~= nil).toBeTrue()
    end)
    it("14:11:39, the first: two steps away, the drag of 14:10:34 behind us (constable and detective, both dead): walk, walk, fly", function()
      wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
      expect(S.grounded).toBeTrue()
      vit(54, "0")
      expect(move()).toBe("stand/sw")
      clock = clock + 0.4
      steps(SECOND, {})
      pass(0)
      expect(move()).toBe("stand/nw")                      -- he is a step behind us: it is still his fight
      expect(S.state).toBe("pulling")
      clock = clock + 0.3
      steps(COURT, {})
      pass(0)
      expect(move()).toBe("stand/fly")
      expect(S.state).toBe("recovering")
    end)
    it("...and he comes along to the room between: the second step goes all the same", function()
      wade()
      vit(54)
      steps(SECOND, {}); pass(0)
      expect(move()).toBe("stand/nw")
      list({ [490610] = WAVEL }); clock = clock + 0.4
      vit(50)
      expect(count("fly")).toBe(0)
      steps(COURT, {}); pass(0)
      expect(move()).toBe("stand/fly")
    end)
    it("the handlers of the room's message in the other order: the same two steps and the fly", function()
      wade()
      backwards = true
      vit(54)
      expect(move()).toBe("stand/sw")
      steps(SECOND, {}); pass(0)
      expect(move()).toBe("stand/nw")
      steps(COURT, {}); pass(0)
      expect(move()).toBe("stand/fly")
      expect(S.state).toBe("recovering")
      backwards = false
    end)
    it("the first death at 25% and at 10%: the same way, for the ladder's own alarms too", function()
      for _, hp in ipairs({ 25, 10 }) do
        wade()
        vit(hp)
        expect(move()).toBe("stand/sw")
      end
    end)
  end)

  describe("against whom, and from where", function()
    local function stays(opts, hp)
      wade(opts)
      vit(hp or 50)
      expect(count("lvmove")).toBe(0)
      expect(S.state).toBe("idle")
    end
    it("a boss with no CONSIDER line: nothing at 50%", function() stays({ tracks = false }) end)
    it("...but one who came along once this ripple, by his id: the rest starts", function()
      wade({ tracks = false })
      ataxiaTemp.mnemBossFollows = { ripple = 25, id = "490610" }
      vit(50)
      expect(move()).toBe("stand/sw")
    end)
    it("no boss of this ripple, no flight of ours, no open sky seen, `sky` off, `fly` off, `escape` off: nothing at 50%", function()
      stays({ boss = "somebody else" })
      stays({ flight = false })
      stays({ noCourt = true })
      stays({ swarm = { sky = false } })
      stays({ swarm = { fly = false } })
      stays({ swarm = { escape = false } })
    end)
    it("a flight of ours that the artefact list does not name: one take-off is enough", function()
      wade({ flight = false })
      S.flying = true; up(FIRST); S.flying = nil; info(FIRST)
      list({ [490610] = WAVEL }); clock = clock + 5; quiet()
      gmcp.Char.Status.class = "Magi"                      -- it was that class's flight
      vit(50)
      expect(count("lvmove")).toBe(0)
      gmcp.Char.Status.class = "Serpent"
      vit(49)
      expect(move()).toBe("stand/sw")
    end)
    it("under water is no open sky, whatever the room says of indoors", function()
      wade()
      gmcp.Room.Info = { num = 777, name = "a flooded square", exits = {}, environment = "Urban", details = { "underwater" } }
      expect(S._noteSky()).toBeFalse()
      expect(ataxiaTemp.mnemSky.rooms[777]).toBeNil()
      gmcp.Room.Info.details = {}
      expect(S._noteSky()).toBeTrue()
    end)
    it("asked for the time after the web: `fly` off is still a no", function()
      wade()
      ataxia.afflictions.webbed = true
      expect(S._skyDoor()).toBeNil()
      expect(S._skyDoor(true)).toBe("sw")
      cfg.swarm.fly = false
      expect(S._skyDoor(true)).toBeNil()
    end)
    it("each reason that closes the way there, one by one", function()
      local function no(change, why)
        wade()
        expect(S._skyDoor()).toBe("sw")
        change()
        local dir, said = S._skyDoor()
        expect(dir).toBeNil()
        expect(has(said, why)).toBeTrue()
      end
      local lava, dr, other = M.roomLava, MAP.drActive, S._otherWayOut
      no(function() MAP.drActive = function() return true end end, "the map does not know"); MAP.drActive = dr
      no(function() M.roomLava = function() return true end end, "lava"); M.roomLava = lava
      no(function() S._otherWayOut = function() return true end end, "another way out"); S._otherWayOut = other
      no(function() ataxiaTemp.tumbleDir = "south" end, "a tumble is in flight")
      no(function() ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = true, true end, "both legs")
      no(function() S.icyRooms[FIRST] = true end, "ice")
      no(function() S.wallRaised[SECOND] = "ne" end, "no open sky within") -- the wall on the other side of the door
    end)
    it("the hall of the tower and a room that dementia made up are no open sky", function()
      wade()
      local dr = MAP.drActive
      gmcp.Room.Info = { num = 778, name = "Wading the Mnemosyne", exits = {}, environment = "Nothing", details = {} }
      expect(S._noteSky()).toBeFalse()
      gmcp.Room.Info.environment = "Urban"
      MAP.drActive = function() return true end
      expect(S._noteSky()).toBeFalse()
      MAP.drActive = dr
      expect(ataxiaTemp.mnemSky.rooms[778]).toBeNil()
    end)
    it("he is a step behind us: his fight for 6 s, not longer", function()
      wade()
      ataxiaTemp.mnemSkyWay = { boss = WAVEL, at = clock, ripple = 25 }
      list({})
      expect(S._skyDoor()).toBe("sw")
      clock = clock + 6.5
      expect(S._skyDoor()).toBeNil()
    end)
    it("a retreat on foot by a door of ours is still judged by its own rules", function()
      wade()
      ataxiaTemp.mnemBossFollows = { ripple = 25, id = "490610" }
      expect(S._retreatBlock()).toBeNil()
      expect(has(S._retreatBlock("sw"), WAVEL)).toBeTrue()
    end)
    it("two open rooms: the nearer one", function()
      wade()
      expect(select(3, S._skyDoor())).toBe(2)
      ataxiaTemp.mnemSky.rooms[SECOND] = true
      expect(select(3, S._skyDoor())).toBe(1)
    end)
    it("a denizen here who can fly, or who drags (seeded, or learned): nothing", function()
      wade({ mobs = { [490610] = WAVEL, [490612] = ASSASSIN } }); vit(50)
      expect(count("lvmove")).toBe(0)
      wade()
      ataxiaBasher.dragKinds = { [ataxiaBasher_mobKey(WAVEL)] = true }
      vit(50)
      expect(count("lvmove")).toBe(0)
      wade()
      ataxiaBasher.denizenResist[ataxiaBasher_mobKey(WAVEL)].flyer = true
      vit(50)
      expect(count("lvmove")).toBe(0)
    end)
    it("56% is not yet the line", function() stays({}, 56) end)
    it("switched off (`mnem swarm sky off`), at 24%: the way out is on foot, and it is the jump", function()
      wade({ swarm = { sky = false } }); vit(24)
      expect(move()).toBe("stand/leap sw")
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
    end)
    it("somebody left alive on the way, an icewall of ours in the door, lava behind it: no way there", function()
      wade()
      ataxiaTemp.escapeBound = { ripple = 25, rooms = { [SECOND] = { armed = true, leftId = 5, leftLanded = true, room = SECOND } } }
      expect(S._leftAlive(SECOND)).toBeTrue()
      expect(S._skyDoor()).toBeNil()
      wade(); S.wallRaised[FIRST] = "sw"; vit(50)
      expect(count("lvmove")).toBe(0)
      wade(); local was = M.roomIsLava; M.roomIsLava = function(n) return n == COURT end; vit(50)
      M.roomIsLava = was
      expect(count("lvmove")).toBe(0)
    end)
    -- A wall pull of ours toward the courtyard. `rose`: the game's line of its wall came.
    local function wallPull(rose)
      wade({ room = SECOND, swarm = { bracersId = "77" }, mobs = { [490610] = WAVEL, [2] = BEAR, [3] = CONSTABLE, [4] = DETECTIVE } })
      M.explore.fromRoom, M.explore.fromDir = COURT, "se"
      S.onTick()
      expect(S.mode).toBe("wall")
      S.decorate("bite 490610", "/")
      expect(has(move(), "stand/point 77 northwest/leap nw")).toBeTrue()
      if rose then S.onIcewall("northwest") end
      quiet()
    end
    it("a wall that is only ordered shuts no door: at 50% the way to the sky goes, and the order with it; one that rose does", function()
      wallPull(); vit(50)
      expect(move()).toBe("stand/nw")
      expect(S.wallRaised[SECOND]).toBeNil()
      expect(S.wallOrder).toBeNil()
      wallPull(true)
      expect(S._skyDoor()).toBeNil()
    end)
    it("...it rose after all, in the packet of our order: the jump crosses it, and it is still the way to the sky", function()
      wallPull(); vit(33)
      expect(move()).toBe("stand/nw")
      quiet(); S.onIcewall("northwest")
      expect(move()).toBe("stand/leap nw")
      expect(S.wallRaised[SECOND]).toBe("northwest")
      expect(S.mode).toBe("escape")
    end)
    it("...with Roll Hide too: the jump, not its tumble of 4 s beside him; with a leg out or hamstrung the tumble, for the game refuses the jump", function()
      for _, hide in ipairs({ true, false }) do
        for _, hurt in ipairs({ "none", "brokenleftleg", "hamstrung" }) do
          wallPull()
          mnemRollHide = hide
          if hurt ~= "none" then ataxia.afflictions[hurt] = true end
          vit(33)
          expect(move()).toBe("stand/nw")
          quiet(); S.onIcewall("northwest")
          mnemRollHide = false
          expect(move()).toBe(hurt ~= "none" and "stand/tumble nw" or "stand/leap nw")
        end
      end
    end)
    it("a step that slips on ice goes again as the tumble: a walk slipped 129 of 176 times, a tumble never", function()
      wade({ room = SECOND }); vit(50)
      expect(move()).toBe("stand/nw")
      quiet(); M.onIceSlip()
      expect(S._icyHere(SECOND)).toBeTrue()
      expect(move()).toBe("stand/tumble nw")
    end)
    it("...nor does an order on the far side of the door; a wall that stands there does", function()
      wade()
      S.wallRaised[SECOND], S.wallOrder = "northeast", { room = SECOND, dir = "northeast", at = clock }
      expect((S._skyDoor())).toBe("sw")
      S.wallOrder = nil
      expect(S._skyDoor()).toBeNil()
    end)
    -- The seventh review: the ladder on foot. Four who do not follow, the cleared room is east, north-east and north-west nobody has seen.
    local function eastPull(rose)
      wade({ room = SECOND, noCourt = true, boss = "somebody else", swarm = { bracersId = "77" }, mobs = { [1] = BEAR, [2] = BEAR, [3] = CONSTABLE, [4] = DETECTIVE } })
      S.onTick()
      S.decorate("bite 1", "/")
      expect(has(move(), "stand/point 77 east/leap e")).toBeTrue()
      if rose then S.onIcewall("east") end
      quiet()
    end
    it("Roll Hide's panic takes the cleared door with a wall that was only ordered, not an unexplored one", function()
      eastPull()
      expect(S._panicDir(true)).toBe("e")
      mnemRollHide = true
      vit(15)
      expect(move()).toBe("stand/tumble e")
      quiet(); S.onIcewall("east")                         -- it rose after all: that tumble crosses it, nothing more is sent
      mnemRollHide = false
      expect(count("lvmove")).toBe(0)
      eastPull(true)
      expect(S._panicDir(true) ~= "e").toBeTrue()          -- one that rose: as before
      eastPull()
      M.explore.fromRoom, M.explore.fromDir = nil, nil     -- no checked way back: the scan of all doors
      expect(S._backDir()).toBeNil()
      expect(S._panicDir(true)).toBe("e")
      wallPull()                                           -- two cleared rooms: the way back goes before the first in the alphabet
      expect(S._panicDir(true)).toBe("nw")
      wallPull(true)
      expect(S._panicDir(true)).toBe("e")
    end)
    -- The eighth review.
    it("Roll Hide's step from a boss alone goes at that door: the wall rises after all, and it goes again as the tumble", function()
      for _, rose in ipairs({ false, true }) do
        eastPull()
        list({ [1] = BEAR }); M.run.boss = BEAR
        mnemRollHide = true
        vit(15)
        expect(S.state).toBe("recovering")
        expect(move()).toBe("stand/e")
        expect(ataxiaTemp.mnemPanicFrom.step).toBeTrue()
        quiet()
        S.onIcewall(rose and "east" or "northeast")        -- a wall on another door is no reason
        mnemRollHide = false
        expect(move()).toBe(rose and "stand/tumble e" or nil)
        expect(ataxiaTemp.mnemPanicFrom.step).toBe(not rose or nil)
        if rose then
          expect(S._moveWatch.verb).toBe("tumble")
          quiet(); S.onIcewall("east")                     -- once
          expect(count("lvmove")).toBe(0)
        end
      end
    end)
    it("the verb asks the same question as the door: on the ground with a broken leg it is the tumble, whatever was ordered", function()
      eastPull()
      ataxia.afflictions.brokenleftleg, ataxia.afflictions.prone = true, true
      expect(S.moveVerb("e")).toBe("tumble")
      expect((S._tumbleOut(70))).toBeTrue()                -- the transfix alarm counts its 4 s
      eastPull(true)
      expect(S.moveVerb("e")).toBe("leap")
    end)
    it("...and so does the disengage with a broken leg: a wall that stands shuts that door, an order does not", function()
      eastPull()
      ataxia.afflictions.brokenleftleg = true
      expect((S._backDir())).toBe("e")
      expect((S._clearedDoor())).toBe("e")
      expect(S.disengage("the test")).toBeTrue()
      expect(move()).toBe("stand/e")                       -- the walk on a hurt leg (S._hurtWalks): the order is no wall
      eastPull(true)
      ataxia.afflictions.brokenleftleg = true
      expect((S._backDir())).toBeNil()
      expect((S._clearedDoor())).toBeNil()
      expect(S.disengage("the test")).toBeFalse()
      expect(count("lvmove")).toBe(0)
    end)
    it("three steps are too many, two are not", function()
      wade()
      MAP._lastMoveDir = "north"; clock = clock + 3; arrive(NORTH, {})
      list({ [490610] = WAVEL }); clock = clock + 5; quiet()
      vit(50)
      expect(count("lvmove")).toBe(0)
    end)
    it("the open sky of the last ripple is not this one's", function()
      wade()
      M.run.ripple = 26
      vit(50)
      expect(count("lvmove")).toBe(0)
    end)
    it("outdoors with him: up at 55%, where we stand", function()
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [490610] = WAVEL })
      clock = clock + 5; quiet()
      vit(55)
      expect(move()).toBe("stand/fly")
    end)
    it("held in a web: nothing is sent, and the first free prompt goes", function()
      wade()
      ataxia.afflictions.webbed = true
      vit(50)
      expect(count("lvmove")).toBe(0)
      ataxia.afflictions.webbed = nil
      clock = clock + 0.3
      vit(48)
      expect(move()).toBe("stand/sw")
    end)
    it("this line starts no step on foot: when the sky does not answer at the last moment, we stay", function()
      wade()
      local was = S._beginSky
      S._beginSky = function() return false end
      vit(50)
      S._beginSky = was
      expect(count("lvmove")).toBe(0)
      expect(S.state).toBe("idle")
    end)
  end)

  describe("the other alarms leave him to the sky", function()
    it("Roll Hide at the panic floor: no tumble (he was beside us 0.06 s after one), the walk to the sky", function()
      wade()
      mnemRollHide = true
      vit(12)
      mnemRollHide = false
      expect(count("tumble")).toBe(0)
      expect(move()).toBe("stand/sw")
    end)
    it("...both clocks of the ladder run (an alarm 0.2 s ago, a disengage too): nobody could send that walk, so the tumble goes", function()
      wade()
      mnemRollHide = true
      S._lastEmergencyAt, S._lastDisengageAt = clock - 3, clock - 0.2
      expect(S.panicTumbleReady(12)).toBeNil()
      S._lastEmergencyAt, S._lastDisengageAt = clock - 0.2, clock - 11
      expect(S.panicTumbleReady(12)).toBeNil()
      S._lastEmergencyAt, S._lastDisengageAt = clock - 0.2, clock - 0.2
      vit(12)
      if not move() then S.panicFirst(12) end              -- the basher's danger level waits for no clock
      expect(move()).toBe("stand/tumble sw")
      wade()                                               -- our own walk is under way: it is not replaced
      vit(50)
      S._lastEmergencyAt, S._lastDisengageAt = clock - 0.2, clock - 0.2
      expect(S.panicTumbleReady(12)).toBeNil()
      mnemRollHide = false
    end)
    it("...above the basher's own line (25%) nobody asks the disengage: with the ladder's clock running the tumble goes", function()
      wade()
      mnemRollHide = true
      S._lastEmergencyAt, S._lastDisengageAt = clock - 0.2, nil
      expect(S.panicTumbleReady(30)).toBe("sw")
      expect(S.panicTumbleReady(26)).toBe("sw")
      expect(S.panicTumbleReady(25)).toBeNil()             -- here it does, and it is ready
      expect(S.panicTumbleReady(30, true)).toBeNil()       -- an alarm asks it at any health
      ataxiaBasher.fleeThresholdPct = 32
      expect(S.panicTumbleReady(30)).toBeNil()
      ataxiaBasher.fleeThresholdPct = nil
      S.panicFirst(30)
      expect(move()).toBe("stand/tumble sw")
      mnemRollHide = false
    end)
    it("...and with no open sky the tumble goes as before", function()
      wade({ noCourt = true })
      mnemRollHide = true
      vit(12)
      mnemRollHide = false
      expect(has(move(), "tumble")).toBeTrue()
    end)
    it("outdoors with him, and the hover cannot start (escapes off, bound by the last tactic, the explorer off): the tumble goes", function()
      local own, bound = S._standOwnsMove, S._escapeBoundWhy
      for _, case in ipairs({
        { "nothing bars it", function() end, "stand/fly" },
        { "escapes off", function() cfg.swarm.escape = false end, "stand/tumble se" },
        { "bound", function() S._escapeBoundWhy = function() return "bound" end end, "stand/tumble se" },
        { "explorer off", function() M.explore.on = false end, "stand/tumble se" },
        { "a last stand", function() S._standOwnsMove = function() return "the stand" end end }, -- its shield owns the moment: neither
      }) do
        wade({ room = SECOND })
        MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [490610] = WAVEL })
        M.explore.fromRoom, M.explore.fromDir = SECOND, "nw"
        clock = clock + 5; quiet()
        expect(S._skyLine(0)).toBe(WAVEL)
        case[2]()
        expect(S._skyLine(0)).toBe(case[3] == "stand/fly" and WAVEL or nil)
        mnemRollHide = true
        vit(12)
        if not M.explore.on then S._maybePanic(12) end     -- S.onVitals stands still then; the basher's own danger level asks (S.panicFirst)
        mnemRollHide = false
        S._standOwnsMove, S._escapeBoundWhy = own, bound
        local m = move()
        expect(case[1] .. ": " .. tostring(m)).toBe(case[1] .. ": " .. tostring(case[3]))
      end
    end)
    it("dying fast at 70% with a step of the hit and run in the queue: the sky takes over, for one heal next door is a heal beside him", function()
      local was = ataxiaBasher_isDamageRateExtreme
      for _, court in ipairs({ true, false }) do
        wade({ noCourt = not court, mobs = { [490610] = WAVEL, [490611] = BEAR } })
        S.state, S.mode, S.swarmRoom, S.funnelRoom, S.backShort = "pulling", "pull", FIRST, SECOND, "sw"
        S._hitRun = { room = FIRST, count = 2, kinds = S._kindsHere(), at = clock }
        M._tacticalArm("sw")
        S._watchMove("sw", function() return S._tacticalGo("sw") end, "walk")
        ataxiaBasher_isDamageRateExtreme = function() return true end
        vit(70, "0")
        ataxiaBasher_isDamageRateExtreme = was
        if court then
          expect(move()).toBe("stand/sw"); expect(S._hitRun).toBeNil(); expect(ataxiaTemp.mnemSkyStep ~= nil).toBeTrue()
        else
          expect(S._hitRun ~= nil).toBeTrue(); expect(ataxiaTemp.mnemSkyStep).toBeNil()
        end
      end
    end)
    it("the one retreat spent and no prompt in the lull: the explorer's tick takes the way to the sky too", function()
      for _, court in ipairs({ true, false }) do
        wade({ noCourt = not court })
        S.retreatSpentAt = clock
        ataxia.vitals.hpp, ataxia.vitals.hp = 20, 7600
        gmcp.Char.Vitals.hp = "7600"
        S.onTick()
        if court then expect(move()).toBe("stand/sw") else expect(count("lvmove")).toBe(0) end
      end
    end)
    it("who followed us before: the basher's alarm still has a way out, so no last stand", function()
      for _, court in ipairs({ true, false }) do
        wade({ noCourt = not court })
        S.pursuedAt = clock
        ataxiaTemp.mnemBossFollows = { ripple = 25, id = "490610" }
        expect(S._escapeRouteReady()).toBe(court)
        expect(S._routeWhyNot() == nil).toBe(court)
        M.explore.fromRoom, M.explore.fromDir = nil, nil   -- no way back that we know of: the sky is still one
        expect(S._escapeRouteReady()).toBe(court)
        expect(S._routeWhyNot() == nil).toBe(court)
      end
    end)
  end)

  describe("the step", function()
    it("a broken leg does not make it a tumble: 1 s of hobble against 4 s in the room", function()
      wade()
      ataxia.afflictions.damagedleftleg = true
      ataxia.afflictions.brokenleftleg = true
      vit(50)
      expect(move()).toBe("stand/sw")
    end)
    it("blocked: it goes again as the jump, with the balance it needs", function()
      wade()
      vit(50)
      expect(move()).toBe("stand/sw")
      quiet()
      S._moveResendCarry = 1
      S._moveWatch.resend("lost")
      S._moveResendCarry = nil
      expect(move()).toBe("stand/leap sw")
    end)
    it("...and never as the tumble of Roll Hide, 4 s in the room, unless a leg is out", function()
      wade()
      vit(50)
      mnemRollHide = true
      S._moveResendCarry = 1
      expect(S._skyVerb("sw", "tumble")).toBe("leap")
      ataxia.afflictions.brokenleftleg = true
      expect(S._skyVerb("sw", "tumble")).toBe("tumble")
      S._moveResendCarry, mnemRollHide = nil, false
    end)
    it("three times lost: the ladder on foot has it back, and the sky is not tried from here for 10 s", function()
      wade()
      vit(50)
      expect(S._skyDoor()).toBe("sw")
      S._moveWatch.lost = "not started"
      expect(S._skyDoor()).toBeNil()
      expect(select(2, S._skyDoor())).toBe("the way to the sky did not go a moment ago")
      clock = clock + 11
      expect(S._skyDoor()).toBe("sw")
    end)
    it("given up at 50%, where nobody else wants to leave: we fight on at the next prompt", function()
      wade()
      vit(50)
      S._moveWatch.lost = "not started"
      quiet()
      vit(49)
      expect(S.state).toBe("idle")
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(count("lvmove")).toBe(0)
    end)
    it("...also when somebody asked for the way first (the basher's alarm does), and the step had already become a failure", function()
      wade()
      vit(50)
      clock = clock + 5
      S._moveWatch.lost = "not started"
      expect(S._skyDoor()).toBeNil()
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
      quiet()
      vit(49)
      expect(S.state).toBe("idle")
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(count("lvmove")).toBe(0)
    end)
    it("...a climb over rubble that never gets through: given up by the watch, and the fight goes on with the next prompt", function()
      wade()
      vit(50)
      local n = 0
      for _ = 1, 120 do
        if S._moveWatch.lost then break end
        if count("setalias lvmove") > n then n = count("setalias lvmove"); game(RAN); M.onClamber() end
        pass(0.25); S._checkMoveWatch()
      end
      expect(S._moveWatch.lost ~= nil).toBeTrue()
      expect(S.state).toBe("pulling")
      clock = clock + 0.1
      vit(50)
      expect(S.state).toBe("idle")
      expect(ataxiaTemp.swarmHold).toBeNil()
    end)
    it("...but not for a failure from before this escape, and not in a tactic", function()
      wade()
      vit(50)
      S._moveWatch.lost = "not started"
      ataxiaTemp.mnemSkyStep = nil
      ataxiaTemp.mnemSkyFailed = { room = FIRST, at = S._escapeStartedAt - 1 }
      expect(S._skyLost()).toBeFalse()
      ataxiaTemp.mnemSkyFailed.at = S._escapeStartedAt + 1
      local at = S._escapeStartedAt
      S._escapeStartedAt = nil                             -- a pull
      expect(S._skyLost()).toBeFalse()
      S._escapeStartedAt = at
      ataxiaTemp.mnemSkyFailed.room = SECOND               -- another room's
      expect(S._skyLost()).toBeFalse()
      ataxiaTemp.mnemSkyFailed.room = FIRST
      expect(S._skyLost()).toBeTrue()
    end)
    it("...and a tumble that begins after all runs on: no prompt cancels it", function()
      wade()
      ataxia.afflictions.brokenleftleg = true
      vit(50)
      S._moveWatch.lost = "not started"
      S.onTumbleStart("southwest")
      quiet()
      vit(49)
      expect(S.moveLocked()).toBeTrue()
      expect(count("lvmove")).toBe(0)
      expect(S.state).toBe("pulling")
      ataxia.afflictions.brokenleftleg = nil
    end)
    it("...at 24%: the ladder on foot, on that same prompt", function()
      wade()
      vit(24)
      expect(move()).toBe("stand/sw")
      S._moveWatch.lost = "not started"
      quiet()
      clock = clock + 3
      vit(23)
      expect(move()).toBe("stand/leap sw")
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
    end)
    it("no word of it for 8 s: it has failed", function()
      wade()
      vit(50)
      S._moveWatch = nil
      clock = clock + 7
      expect(S._skyDoor()).toBe("sw")
      clock = clock + 1.5
      expect(S._skyDoor()).toBeNil()
    end)
    it("refused at the last moment: no step, and a pause", function()
      wade()
      local go = S._tacticalGo
      S._tacticalGo = function() S.state = "idle" end
      expect(S._beginSky("test")).toBeFalse()
      S._tacticalGo = go
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
      expect(select(2, S._skyDoor())).toBe("the way to the sky did not go a moment ago")
    end)
    it("a step of the last ripple does nothing in this one", function()
      wade({ room = SECOND })
      vit(50)
      M.run.ripple = 26
      steps(COURT, {}); pass(0)
      expect(count("fly")).toBe(0)
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
    end)
    it("the tactic is reset: the step is nobody's any more, and one that had failed keeps its pause", function()
      wade()
      vit(50)
      S.reset("test")
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
      expect(S._skyDoor()).toBe("sw")
      wade()
      vit(50)
      S._moveWatch.lost = "not started"
      S.reset("test")
      expect(S._skyDoor()).toBeNil()
    end)
    it("the run line of the first step comes behind our second: it is not the second's, which goes once", function()
      wade()
      vit(50)
      steps(SECOND, {})
      pass(0)
      expect(move()).toBe("stand/nw")
      game(RAN)
      expect(S._moveWatch.stepAt).toBeNil()
      pass(0.42)
      expect(count("setalias lvmove")).toBe(1)
      expect(trigger(TQ, "[System]: Your queue is full.")).toBeTrue() -- it was not this step that ran, so it goes again
      expect(count("setalias lvmove")).toBe(2)
      clock = clock + 0.15
      game(RAN)                                            -- this one is its own
      expect(S._moveWatch.stepAt).toBe(clock)
      expect(S._moveWatch.ranAt).toBe(clock)
    end)
    it("thrown into another room: no second step from there on this order", function()
      wade()
      vit(50)
      steps(EAST, {}); pass(0)                             -- two steps from the courtyard, and not where we went
      expect(count("lvmove")).toBe(0)
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
    end)
    it("he stays behind: under the open sky we rest in the air all the same", function()
      wade({ room = SECOND })
      vit(50)
      steps(COURT, {}); pass(0)
      vit(52)
      expect(S.state).toBe("recovering")
      expect(move()).toBe("stand/fly")
    end)
  end)

  describe("who drags", function()
    it("a drag with the constable alive under the courtyard: no fly there, with the list first or behind the room", function()
      for _, late in ipairs({ false, true }) do
        wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true), room = nil })
        vit(54)
        expect(move()).toBe("stand/sw")
        steps(SECOND, {}); pass(0)
        expect(move()).toBe("stand/nw")
        steps(COURT, { [490700] = CONSTABLE }, late); pass(0.3)
        expect(count("fly")).toBe(0)
        expect(said("no rest in the air from here: flight is unsafe on this ripple")).toBeTrue()
      end
    end)
    it("the list that comes behind the room is waited for, and then the fly goes", function()
      wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
      vit(54)
      steps(SECOND, {}); pass(0)
      quiet()
      info(COURT); pass(0)
      expect(count("fly")).toBe(0)
      clock = clock + 0.02
      list({})
      pass(0.2)
      expect(move()).toBe("stand/fly")
    end)
    it("...for 1.5 s: no list at all, and it is over", function()
      wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
      vit(54)
      steps(SECOND, {}); pass(0)
      quiet()
      info(COURT); pass(0)
      expect(ataxiaTemp.mnemSkyStep ~= nil).toBeTrue()
      clock = clock + 1.6
      S._skyArrived(true)
      expect(ataxiaTemp.mnemSkyStep).toBeNil()
      expect(count("fly")).toBe(0)
    end)
    it("away before our `ql` was answered: the next room's list blames nobody and teaches nothing", function()
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [490598] = CONSTABLE })
      vit(24); up(COURT); clock = clock + 1; info(COURT); S.onDraggedDown()
      MAP._lastMoveDir = "southeast"; clock = clock + 1; arrive(SECOND, { [490611] = BEAR })
      expect(ataxiaBasher.dragKinds).toBeNil()
      expect(ataxiaTemp.mnemDragBlame.kinds[ataxiaBasher_mobKey(CONSTABLE)]).toBeTrue()
      expect(ataxiaTemp.mnemDragBlame.kinds[ataxiaBasher_mobKey(BEAR)]).toBeNil()
    end)
    it("a fly that never took: perhaps we have no flight any more", function()
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [490611] = BEAR })
      clock = clock + 5
      ataxiaTemp.mnemFlew = "Serpent"
      vit(24)
      expect(S.state).toBe("recovering")
      clock = clock + 11
      S.onTick()
      expect(ataxiaTemp.mnemFlew).toBeNil()
    end)
    it("one kind alone below: learned for good", function()
      wade({ drag = dragged({ [490598] = CONSTABLE }, true) })
      expect(ataxiaBasher.dragKinds[ataxiaBasher_mobKey(CONSTABLE)]).toBeTrue()
    end)
    it("two kinds below: blamed for this ripple, neither learned", function()
      wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
      expect(ataxiaBasher.dragKinds).toBeNil()
      expect(ataxiaTemp.mnemDragBlame ~= nil).toBeTrue()
    end)
    it("a second drag, a flyer who came up, a hover knocked down: no more flying this ripple", function()
      for _, bad in ipairs({
        function() S.onDraggedDown() end,
        function() S.onFlightTruth("A dream horror flies up to your level from below.") end,
        function() S._skyUnsafe() end,
      }) do
        wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
        expect(S._dragClear()).toBeTrue()
        bad()
        expect(S._dragClear()).toBeFalse()
        quiet()
        vit(54)
        expect(count("lvmove")).toBe(0)
      end
    end)
    it("one of the two was slain after the last prompt: only the other is blamed", function()
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3
      arrive(COURT, { [490598] = CONSTABLE, [490583] = DETECTIVE })
      vit(24)
      S._noteSlain(490583, DETECTIVE)
      up(COURT); clock = clock + 1; info(COURT); S.onDraggedDown()
      clock = clock + 0.14; list({ [490598] = CONSTABLE }); info(COURT)
      expect(ataxiaBasher.dragKinds[ataxiaBasher_mobKey(CONSTABLE)]).toBeTrue()
    end)
    it("nobody known below: grounded as before", function()
      wade({ drag = dragged({}, true) })
      expect(S._dragClear()).toBeFalse()
      expect(S._canFly(true)).toBeFalse()
    end)
    it("dragged out of a kite: the empty list of the sky says nothing of who stands below, so we ask", function()
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [490598] = CONSTABLE })
      vit(90)
      up(COURT); clock = clock + 1                         -- no hover: the state is idle
      quiet()
      S.onDraggedDown()
      gmcp.Room.Info.name = "room"
      expect(count("ql")).toBe(1)
      expect(S._dragClear()).toBeFalse()
      expect(S._canFly(true)).toBeFalse()
      clock = clock + 0.14
      list({ [490598] = CONSTABLE }); info(COURT)
      expect(S._dragClear()).toBeFalse()
      clock = clock + 5
      list({}); info(COURT)
      expect(S._dragClear()).toBeTrue()
    end)
    it("a learned kind is in `mnem swarm chases`, and its reset takes it back", function()
      wade()
      ataxiaBasher.dragKinds = { [ataxiaBasher_mobKey(WAVEL)] = true }
      expect(has(table.concat(S.chaseLines(), "\n"), "drags us out of the air  " .. ataxiaBasher_mobKey(WAVEL))).toBeTrue()
      S.chaseReset()
      expect(ataxiaBasher.dragKinds).toBeNil()
    end)
    it("`mnem swarm sky off`: one drag grounds the ripple, as before, and the status says it", function()
      wade({ drag = dragged({ [490598] = CONSTABLE, [490583] = DETECTIVE }, true) })
      expect(S._dragClear()).toBeTrue()
      local out, echo = "", M.echo
      M.echo = function(text) out = out .. tostring(text) end
      S.status()
      expect(has(out, "state=")).toBeTrue()
      expect(has(out, "sky=off")).toBeFalse()
      cfg.swarm.sky = false
      S.status()
      M.echo = echo
      expect(has(out, "sky=off")).toBeTrue()
      expect(S._dragClear()).toBeFalse()
    end)
    it("he drags us: learned, and from then on the ladder on foot decides", function()
      wade({ room = SECOND })
      vit(55)
      steps(COURT, {}); pass(0)
      list({ [490610] = WAVEL }); vit(52)
      S.onFlightUp(); up(COURT); clock = clock + 1
      info(COURT)                                          -- the ground's room, then the line; no list
      S.onDraggedDown()
      expect(count("ql")).toBe(1)
      expect(S.state == "recovering").toBeFalse()
      expect(ataxiaBasher.dragKinds).toBeNil()
      clock = clock + 0.14
      list({ [490610] = WAVEL }); info(COURT)              -- its answer
      expect(ataxiaBasher.dragKinds[ataxiaBasher_mobKey(WAVEL)]).toBeTrue()
      expect(S._dragClear()).toBeFalse()
      expect(S._skyBoss()).toBeNil()
    end)
  end)

  describe("the landing that our own escape deleted (T118, 2026-12-23 12:40:21: 20 leaps refused in the air, 58,695 health)", function()
    local LAST = "You find no firm ground from which to launch."
    local function hover(bal)
      wade({ room = SECOND })
      MAP._lastMoveDir = "northwest"; clock = clock + 3; arrive(COURT, { [9] = BEAR })
      M.explore.fromRoom, M.explore.fromDir = SECOND, "nw"
      clock = clock + 5; quiet()
      vit(24)
      expect(S.state).toBe("recovering")
      S.onFlightUp(); up(COURT); clock = clock + 2
      vit(bal == "low" and 24 or 60, "0")
      S.onTick()
      quiet()
    end
    it("a flyer comes up, health low, no balance: the way out has the landing in front, in ONE entry", function()
      hover("low")
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(S.state).toBe("pulling")
      expect(has(move(), "stand/land/")).toBeTrue()
    end)
    it("...health good, no balance: the landing waits in the free queue, no round of ours in front of it, until we are down", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(S.state).toBe("idle")
      expect(move()).toBe("stand/land")
      expect(ataxiaTemp.swarmHold).toBeTrue()
      info(COURT)
      expect(ataxiaTemp.swarmHold).toBeNil()
    end)
    it("...with the balance back and no landing: 3 s, and we fight on", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      gmcp.Char.Vitals.bal = "1"
      pass(2.9)
      expect(ataxiaTemp.swarmHold).toBeTrue()
      pass(0.2)
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(said("still in the air")).toBeTrue()
    end)
    it("...a FLY of 4 s: the landing is held until it can go, and no step of the sweep in front of it; 8 s at the most", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      for _ = 1, 7 do
        pass(1)
        expect(ataxiaTemp.swarmHold).toBeTrue()
        expect(S.onTick()).toBeTrue()
      end
      pass(1.1)
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(S._landHolds()).toBeFalse()
    end)
    it("...an escape that begins in that time keeps its own hold", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(S._landHolds()).toBeTrue()
      S.state = "recovering"; S._armRecoverHold()
      expect(S._landHolds()).toBeFalse()
      S._landHeldLook()
      expect(ataxiaTemp.swarmHold).toBeTrue()
      info(COURT)
      expect(ataxiaTemp.swarmHold).toBeTrue()
    end)
    it("...no hit and run starts up there: its hit would wait on this hold", function()
      hover()
      expect(has(S._hitRunRefusal(70), "the landing waits")).toBeFalse()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(has(S._hitRunRefusal(70), "the landing waits")).toBeTrue()
      info(COURT)
      expect(has(S._hitRunRefusal(70), "the landing waits")).toBeFalse()
    end)
    it("...a reset ends the wait too, and the sweep is held no longer than 4 s by a sky that stays", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      S.reset("test")
      expect(S._landHolds()).toBeFalse()
      S.onTick()
      clock = clock + 2
      expect(S.onTick()).toBeTrue()
      clock = clock + 3
      expect(S.onTick() == true).toBeFalse()
    end)
    it("...another room message from the sky does not end it", function()
      hover()
      S.onFlightTruth("A dream horror flies up to your level from below.")
      up(COURT)
      expect(ataxiaTemp.swarmHold).toBeTrue()
    end)
    it("...no reading of our balance at all: a bare landing and no hold", function()
      hover()
      gmcp.Char.Vitals = {}
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(count("land")).toBe(1)
      expect(ataxiaTemp.swarmHold).toBeNil()
    end)
    it("...with balance: a bare landing and no hold", function()
      hover()
      gmcp.Char.Vitals.bal = "1"
      S.onFlightTruth("A dream horror flies up to your level from below.")
      expect(count("land")).toBe(1)
      expect(ataxiaTemp.swarmHold).toBeNil()
    end)
    it("a reset clears the queue first and lands after it", function()
      hover()
      S.reset("test")
      expect(at("cq all") ~= nil and at("land") ~= nil and at("cq all") < at("land")).toBeTrue()
    end)
    it("the game's own line: the next step has the landing in front, whatever gmcp says", function()
      wade()
      vit(24)
      local first = move()
      expect(has(first, "land")).toBeFalse()
      quiet()
      expect(game(LAST)).toBeTrue()
      expect(has(move(), "stand/land/")).toBeTrue()
      expect(S._stillUp()).toBeTrue()
      clock = clock + 5.5                                  -- the line is a proof for 5 s
      expect(S._stillUp()).toBeFalse()
      game(LAST)
      clock = clock + 0.5
      expect(S._stillUp()).toBeTrue()
      S.onFlightDown()                                     -- and until the landing line
      expect(S._stillUp()).toBeFalse()
    end)
  end)

  describe("a step that ran and left us standing (T114, T116)", function()
    local function step()
      wade()
      vit(50)
      quiet()
      clock = clock + 0.15                                 -- the game's answer
    end
    it("0.35 s after its run it goes again, at once and by our own timer", function()
      step()
      expect(game(RAN)).toBeTrue()
      pass(0.3)
      expect(count("lvmove")).toBe(0)
      pass(0.1)
      expect(move()).toBe("stand/sw")
      expect(S._moveWatch.resends).toBe(0)                 -- it cost only its turn: none of the two re-sends of a lost move
    end)
    it("so three times at once; the fourth waits 1 s for its first re-send of two", function()
      step()
      for _ = 1, 3 do
        game(RAN); pass(0.36)
        expect(count("setalias lvmove")).toBe(1)
        quiet(); clock = clock + 0.15
      end
      game(RAN); pass(0.4)
      expect(count("lvmove")).toBe(0)
      pass(1.1); S._checkMoveWatch()
      expect(count("setalias lvmove")).toBe(1)
      expect(S._moveWatch.resends).toBe(1)
      quiet(); clock = clock + 0.15                        -- nor does that one start three more
      game(RAN); pass(0.4)
      expect(count("lvmove")).toBe(0)
    end)
    it("...and the hands of the grave keep their six", function()
      step()
      for _ = 1, 3 do game(RAN); pass(0.36); clock = clock + 0.15 end
      expect(S._moveWatch.deadTries).toBe(3)
      for _ = 1, 6 do expect(S.onGraveGrab()).toBeTrue() end
      expect(S.onGraveGrab()).toBeFalse()
    end)
    it("aeon: each command takes a second and the next one replaces it, so it is not sent again at 0.35 s", function()
      step()
      game(RAN)
      expect(game("You move sluggishly into action.")).toBeTrue()
      game("You move sluggishly into action.")
      pass(0.95); S._checkMoveWatch()
      expect(count("lvmove")).toBe(0)
    end)
    it("rubble in the door: the climb takes 2.1 s, and a second step would start it again", function()
      step()
      game(RAN)
      M.onClamber()
      for _ = 1, 15 do pass(0.25); S._checkMoveWatch() end -- the watch looks four times a second
      expect(count("lvmove")).toBe(0)
      pass(0.5); S._checkMoveWatch()
      expect(count("lvmove") > 0).toBeTrue()
    end)
    it("the queue ran the direction itself: the same 0.35 s; a stun that ate it and a held piece have their own rules", function()
      step()
      game("[System]: Running queued free command: SW")
      expect(S._moveWatch.stepAt).toBe(clock)
      game("You are too stunned to be able to do anything.")
      expect(S._moveWatch.stepAt).toBeNil()
      step()
      game("[System]: Running queued free command: SW")
      pass(0.36)
      expect(count("setalias lvmove")).toBe(1)
      step()
      game(RAN)
      game("sw was added to your balance queue.")
      expect(S._moveWatch.stepAt).toBeNil()
    end)
    it("a slow walk that the game then refuses is no longer under way", function()
      step()
      game(RAN); game("You limp slowly southwest, your blistered skin weeping fluid.")
      pass(1.48)
      game("You must regain balance first.")
      vit(50); S._checkMoveWatch()
      pass(0.31); S._checkMoveWatch()
      expect(count("lvmove") > 0).toBeTrue()
    end)
    it("a sender with no watch of its own (the panic, the Magi kite): the marks of the step before are gone", function()
      step()
      local n = 0
      S._watchMove("sw", function() n = n + 1 return true end, "walk")
      clock = clock + 0.15
      game(RAN); game("You slowly hobble southwest.")
      S.onMoveTripped("the hands of the grave held us")
      expect(n).toBe(1)
      expect(S._moveWatch.stepAt).toBeNil(); expect(S._moveWatch.slowAt).toBeNil()
      clock = clock + 0.15
      game(RAN); game("You slowly hobble southwest.")
      S._moveWatch.slowAt = clock - 3
      S._moveWatch.ableAt = clock - 3
      S._checkMoveWatch()
      expect(n).toBe(2)
      expect(S._moveWatch.slowAt).toBeNil()
    end)
    it("a wall answers the step: the leap over it is the answer, not the same step again", function()
      step()
      game(RAN)
      expect(S._moveWatch.stepAt ~= nil).toBeTrue()
      M.onWallBlocked()
      expect(S._moveWatch == nil or S._moveWatch.stepAt == nil).toBeTrue()
    end)
    it("a slow walk is left alone, for each of the game's four wordings", function()
      for _, text in ipairs({ "You slowly hobble southwest.", "You limp slowly southwest, your blistered skin weeping fluid.", "You begin moving your frozen body slowly southwest.",
        "You struggle to move, the very air rebelling against your passage." }) do
        step()
        game(RAN)
        expect(game(text)).toBeTrue()
        pass(1); S._checkMoveWatch()
        expect(count("lvmove")).toBe(0)
        pass(1.6); S._checkMoveWatch()
        expect(move()).toBe("stand/leap sw")               -- 2.5 s: it did not arrive, and now it jumps
      end
    end)
    it("a refusal keeps its own rule", function()
      step()
      game(RAN); game("You must regain balance first.")
      vit(50, "0")
      pass(0.5)
      expect(count("lvmove")).toBe(0)
      vit(50); S._checkMoveWatch()                         -- the balance is back: its own 0.3 s, not at once
      expect(count("lvmove")).toBe(0)
      pass(0.31); S._checkMoveWatch()
      expect(count("lvmove") > 0).toBeTrue()
      expect(S._moveWatch.resends).toBe(1)
    end)
    it("the full queue: cleared, and the step goes again behind the clear", function()
      step()
      expect(trigger(TQ, "[System]: Your queue is full.")).toBeTrue()
      expect(at("queue clear free") < at("setalias lvmove stand/sw")).toBeTrue()
      step()
      game(RAN)                                            -- the queue has run it: another entry was refused
      quiet()
      trigger(TQ, "[System]: Your queue is full.")
      expect(count("lvmove")).toBe(0)
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
