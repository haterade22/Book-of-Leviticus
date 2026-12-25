-- test_way_back_in_a_pull.lua -- an emergency while our own move waits (v4.7.594).
-- Live, 2026-12-03 10:24:12.578 (ripple 41, two nascent vampires): a pull was queued, the emergency said "NO VALIDATED
-- ROUTE -- dying fast, taking the best exit: unexplored", and we tumbled west. The room we came from was south. The pull's
-- own arm had written "we came from here" over it. In the decision logs of seven sessions: 21 of 24 such emergencies.
--
-- The REAL code runs: the map (005), the explorer's arm and its reader of arrivals (008), the swarm (009), the queue alias
-- (ataxia/003). The fixture of test_swarm_tactics.lua has a `_tacticalArm` that writes nothing, so it could not see this.
local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said = 50000, {}, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
tempTimer = function() return 1 end
killTimer = function() return true end
gmcp = { Room = { Info = { num = 200, details = { "indoors" } } }, Char = {} }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
mnemMaklaksPromise, mnemRollHide, mnemTerrorSkies = nil, false, false

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local function load(path)
  local okL, errL = pcall(dofile, SCR .. path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end

local ok, err = pcall(function()
  load("ataxia/003_Queueing_Related.lua")
  load("mnemosyne/005_Ripple_Map.lua")
  load("mnemosyne/008_Explorer.lua")
  load("mnemosyne/009_Swarm_Tactics.lua")
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._denizenCount = function() return 3 end
  M._roomHasDenizens = function() return true end
  M._scheduleTick = function() end
  local extreme = false
  ataxiaBasher_isDamageRateExtreme = function() return extreme end

  local function health(pct) ataxia.vitals.hpp = pct; gmcp.Char = { Vitals = { hp = tostring(pct * 100), maxhp = "10000", bal = "1", eq = "1" } } end
  local function all() return (table.concat(sent, "\n"):gsub(";", "/")) end
  local function has(t) return all():find(t, 1, true) ~= nil end

  -- We cleared 100, walked north into 200 (the swarm), and nobody has been in 300 to the west.
  local function swarmRoom()
    S.onRipple()
    MAP.reset()
    M.run = { ripple = 41 }
    ataxiaTemp, ataxia.afflictions, extreme, mnemMaklaksPromise = {}, {}, false, nil
    S._fled, S._lastEmergencyAt, S._dyingFastAt, S.wallRaised, S.pursuedAt, S.retreatSpentAt, S._retreat = nil, nil, nil, {}, nil, nil, nil
    S.pulls, S.noTactics = {}, {}
    MAP.onRoom(100, "cleared", { north = 200 }, nil)
    M.explore.on, M.explore.moving = true, false
    M.explore.fromRoom, M.explore.fromDir = 100, "north"       -- the sweep's step in (M._exploreMove)
    MAP.onRoom(200, "swarm", { south = 100, west = 300 }, "north")
    health(90)
    sent, said = {}, {}
  end
  -- The pull, sent: the attack carries it, and the arm writes where we stand.
  local function pullWaits(mode)
    local b, l, f = S._backDir()
    expect(S._beginPull(b, l, f, 3, mode or "pull")).toBeTrue()
    S.decorate("queue addclearfull freestand cast something", ";")
    expect(M.explore.fromRoom).toBe(200)                        -- the fault needs this
    sent, said = {}, {}
  end

  describe("the way back while our own move waits", function()
    it("is the room that we came from, not the room we stand in", function()
      swarmRoom()
      local b, l, f, from = S._backDir()
      expect(table.concat({ b, l, f, from }, " ")).toBe("s south n 100")
      pullWaits()
      b, l, f, from = S._backDir()
      expect(table.concat({ tostring(b), tostring(l), tostring(f), tostring(from) }, " ")).toBe("s south n 100")
    end)

    it("low health in a pull, not dying fast: we leave by the checked door (it was 'no route out')", function()
      swarmRoom(); pullWaits()
      health(20)
      S.onVitals()
      expect(has("leap s")).toBeTrue()
      expect(S.funnelRoom).toBe(100)
      expect(S.mode).toBe("pull")
    end)

    it("dying fast in a pull with our wall on that door: over the wall, not into an unexplored room", function()
      swarmRoom()
      mnemMaklaksPromise = true
      pullWaits("wall")
      expect(S.wallRaised[200]).toBe("south")
      health(68); extreme = true
      S.onVitals()
      expect(has("leap s")).toBeTrue()
      expect(has(" w")).toBeFalse()
      expect(table.concat(said):find("NO VALIDATED ROUTE", 1, true)).toBeNil()
    end)

    it("the same with a broken leg: no leap, and a walk does not cross the wall, so the other door (as before)", function()
      swarmRoom(); pullWaits("wall")
      S.onIcewall("south") -- "... and summon an icewall to the south.": the wall is up
      ataxia.afflictions.brokenleftleg = true
      expect(S._backDir()).toBeNil()
      health(68); extreme = true
      S.onVitals()
      expect(has("stand/w")).toBeTrue()                        -- v4.7.860: the hurt leg walks (S._hurtWalks)
    end)

    it("a broken leg while the wall's order still waits: our cq all deletes it, so the checked door is open to a walk", function()
      swarmRoom(); pullWaits("wall")
      ataxia.afflictions.brokenleftleg = true
      health(68); extreme = true
      S.onVitals()
      expect(has("cq all")).toBeTrue()
      expect(has("stand/s")).toBeTrue()
      expect(has("stand/w")).toBeFalse()
      expect(has("tumble")).toBeFalse()
      expect(S.wallRaised[200]).toBeNil()
    end)

    it("a broken leg and no wall: the checked door, on foot; by a tumble when we are on the ground", function()
      for _, prone in ipairs({ false, true }) do
        swarmRoom(); pullWaits()
        ataxia.afflictions.brokenleftleg, ataxia.afflictions.prone = true, prone or nil
        health(68); extreme = true
        S.onVitals()
        expect(has(prone and "stand/tumble s" or "stand/s")).toBeTrue()
        expect(has("tumble")).toBe(prone)
      end
    end)

    it("not back into the room that we just fled: the U-turn rule refuses it, with its reason (as before)", function()
      swarmRoom(); pullWaits()
      S._fled = { room = 100, at = clock }
      health(68); extreme = true
      S.onVitals()
      expect(has("leap")).toBeFalse()
      expect(table.concat(said):find("back into the room we just fled", 1, true) ~= nil).toBeTrue()
    end)

    it("says nothing when the map did not see us arrive, or when nothing was armed", function()
      swarmRoom(); pullWaits()
      local seen = MAP._lastArrival
      MAP._lastArrival = nil
      expect(S._backDir()).toBeNil()
      MAP._lastArrival = { from = 100, dir = "north", to = 999 }  -- an arrival in another room
      expect(S._backDir()).toBeNil()
      MAP._lastArrival = seen
      M.explore.fromRoom, M.explore.fromDir = nil, nil            -- a new sweep claims no way back
      expect(S._backDir()).toBeNil()
    end)

    it("a pull that chose the wall, with a leg out when it goes: no wall, the plain step", function()
      swarmRoom()
      mnemMaklaksPromise = true
      local b, l, f = S._backDir()
      S._beginPull(b, l, f, 3, "wall")
      ataxia.afflictions.brokenleftleg = true
      local out = S.decorate("ATTACK", ";")
      expect(has("setalias lvmove stand/s")).toBeTrue()
      expect(has("point")).toBeFalse()
      expect(out:find("ATTACK", 1, true) ~= nil).toBeTrue()
      expect(S.mode).toBe("pull")
      expect(S.wallRaised[200]).toBeNil()
    end)

    it("the control: with both legs the same pull walls the door and leaps it", function()
      swarmRoom()
      local b, l, f = S._backDir()
      S._beginPull(b, l, f, 3, "wall")
      S.decorate("ATTACK", ";")
      expect(has("setalias lvmove stand/point " .. tostring(S._bracers("frost")) .. " south/leap s")).toBeTrue()
      expect(S.wallRaised[200]).toBe("south")
    end)

    it("an escape that chose the wall, with a leg out when it is sent again: a walk, no wall", function()
      swarmRoom()
      S.state, S.mode, S._escaping, S.swarmRoom, S.backShort, S.backLong = "pulling", "wall", true, 200, "s", "south"
      ataxia.afflictions.brokenrightleg = true
      S._tacticalGo("s")
      expect(has("stand/s")).toBeTrue()
      expect(has("point")).toBeFalse()
    end)

    it("a second pull after a lost one knows its funnel room", function()
      swarmRoom(); pullWaits()
      S.reset("test")
      local b, l, f = S._backDir()
      expect(S._beginPull(b, l, f, 3, "pull")).toBeTrue()
      expect(S.funnelRoom).toBe(100)
    end)
  end)

  -- 2026-12-21, Runewarden, wade record part 2 (OURS): the sweep walked 65367 -> east -> 65961 and fought accursed skeleton 367460
  -- there. Fear ran us north into 69193 (exits south and west), and the anchor still said "65367, east".
  local function feared(kill)
    S.onRipple()
    MAP.reset()
    M.run = { ripple = 41 }
    ataxiaTemp, ataxia.afflictions, extreme, mnemMaklaksPromise = {}, {}, false, nil
    S._fled, S._lastEmergencyAt, S._dyingFastAt, S.wallRaised, S.pursuedAt, S.retreatSpentAt, S._retreat = nil, nil, nil, {}, nil, nil, nil
    S.pulls, S.noTactics = {}, {}
    health(90)
    local function enter(num, exits, dir, ids)
      gmcp.Room.Info.num = num
      MAP.onRoom(num, "r" .. num, exits, dir)
      ataxia.denizensHere = ids
      S._noteRoomIds()
    end
    enter(65367, { east = 65961 }, nil, {})
    M.explore.on, M.explore.moving = true, false
    M.explore.fromRoom, M.explore.fromDir = 65367, "east"
    enter(65961, { west = 65367, north = 69193, east = 70001 }, "east", { [367460] = "an accursed skeleton" })
    if kill == "here" then ataxia.denizensHere = {}; S._noteRoomIds() end
    local follow = kill == "follows" and { [367460] = "an accursed skeleton", [2] = "b", [3] = "c" } or { [1] = "a", [2] = "b", [3] = "c" }
    enter(69193, { south = 65961, west = 65912 }, "north", follow)
    if kill == "later" then S._noteSlain(367460, "an accursed skeleton", true) end
    M._denizenCount = function() return 3 end
    sent, said = {}, {}
  end
  local function way() local b, l, f, from = S._backDir(); return table.concat({ tostring(b), tostring(l), tostring(f), tostring(from) }, " ") end

  describe("the way back after a forced move (the anchor is not next door)", function()
    it("is the room the map saw us come from, when that room is known empty", function()
      feared("here")
      expect(M.explore.fromRoom).toBe(65367)                     -- the fault needs this
      expect(way()).toBe("s south n 65961")
      expect(S.onTick()).toBeTrue()
      expect(S.noTactics[69193]).toBeNil()
      expect(S.funnelRoom).toBe(65961)
    end)

    it("also when its denizen died after we left, or followed us, or was never seen", function()
      feared("later"); expect(way()).toBe("s south n 65961")
      feared("follows"); expect(way()).toBe("s south n 65961")
      feared("here"); ataxiaTemp.mnemPrevRoomIds = nil; expect(way()).toBe("s south n 65961")
    end)

    it("not while the denizen we fought is still in it: no pull now, and nothing is latched", function()
      feared()
      expect(S._backDir()).toBeNil()
      expect(S._backWhyNot():find("denizen 367460 was still in it", 1, true) ~= nil).toBeTrue()
      expect(S._leftAliveSwapDoor()).toBeNil()                   -- nor as a "cleared" room
      expect(S.onTick()).toBeFalse()
      expect(S.noTactics[69193]).toBeNil()
      S._noteSlain(367460, "an accursed skeleton", true)         -- our damage over time kills it
      expect(way()).toBe("s south n 65961")
      expect(S._leftAliveSwapDoor()).toBeNil()                   -- the way back itself is open now
      expect((S._clearedDoor("s"))).toBe("s")
    end)

    it("the checks of a normal way back run on it: lava, a wall with a leg out, a room we left alive", function()
      feared("here")
      local lava = M.roomIsLava
      M.roomIsLava = function(r) return r == 65961 end
      expect(S._backDir()).toBeNil()
      M.roomIsLava = lava
      S.wallRaised[69193] = "south"
      expect(way()).toBe("s south n 65961")
      ataxia.afflictions.brokenleftleg = true
      expect(S._backDir()).toBeNil()
      S.wallRaised, ataxia.afflictions = {}, {}
      local real = S._leftAlive
      S._leftAlive = function(r) return r == 65961 end
      local got = S._backDir()
      S._leftAlive = real
      expect(got).toBeNil()
      expect(ataxiaTemp.backLeftAliveRoom).toBe(65961)
      expect(ataxiaTemp.backHeld).toBeNil()
    end)

    it("the first room of a ripple has no way back: refused, and latched as before", function()
      feared("here")
      MAP.reset()
      MAP.onRoom(69193, "first", { south = 65961 }, nil)
      expect(S._backDir()).toBeNil()
      expect(S.onTick()).toBeFalse()
      expect(S.noTactics[69193]).toBeTrue()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
