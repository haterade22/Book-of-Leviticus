--- test_recovery_end_2026_12_24.lua -- the end of a recovery does not wait for its clock (T113)
--
-- 12 raw records of 2026-12-21 to -24 (OURS): from the moment at which we were fit to the landing a recovery took a median 3.1 s,
-- 593 s in 141 recoveries. The tick looked every 2 s; it asked a second DIAGNOSE seconds after an answered one; it waited 2 s for an
-- answer that comes in 0.1 s; a DYING FAST alarm of the fight that we had left held the last DIAGNOSE; and an answer that finds
-- nothing ("You are in perfect health.", 280 of 1,307) had no trigger. REAL code: ataxia/004, 022, mnemosyne/009, the trigger
-- unknown_checks/008. The game's rows: kb/mechanics/balance-and-queueing.md, "What DIAGNOSE answers"; "suffering from voyria.",
-- kb/raw/live/vampire_death_2026-12-03.txt. One shared Lua state: every global is put back at the end.

local mock = require("mock_mudlet")

local G0 = {}
for k, v in pairs(_G) do G0[k] = v end
local savedContains = table.contains
local function restore()
  for k in pairs(_G) do if G0[k] == nil then _G[k] = nil end end
  for k, v in pairs(G0) do if rawget(_G, k) ~= v then _G[k] = v end end
  table.contains = savedContains
end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/unknown_checks/"

local ok, err = pcall(function()
  local clock, mobs = 90000, 0
  local sent, ticks, rows = {}, {}, {}
  getEpoch = function() return clock end
  send = function(c) sent[#sent + 1] = c end
  ataxiaEcho = function() end
  table.contains = function(t, v)
    for _, x in pairs(type(t) == "table" and t or {}) do if x == v then return true end end
    return false
  end
  Algedonic = { ApplySwaps = function() end, RestoreSwaps = function() end, Prioritize = function() end,
    Stack_My_Affs = function() end, Count_My_Affs = function() return 0 end, AffCount = 0 }
  ataxia_lockBreak, ataxia_boxEcho, zgui = function() end, function() end, nil
  ataxia_decision = function(sys, act, why) rows[#rows + 1] = sys .. " " .. act .. ": " .. tostring(why) end
  ataxiaWhy = { on = function() return true end } -- S._why writes its rows only with the log on
  gmcp = { Room = { Info = { details = {} } }, Char = { Afflictions = { Add = { name = "" }, Remove = { "" }, List = {} } } }
  local bleed, priest, look, lava, released, peeked = nil, nil, nil, false, false, nil
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
  ataxiaTemp = {}
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {}, vitals = { hpp = 100 } }
  ataxia.mnemosyne = {
    map = { current = 200, rooms = { [200] = { visited = true, exits = {} } }, OFFSETS = {}, OPPOSITE = {},
      normDir = function(d) return d end, shortDir = function(d) return d end },
    run = { ripple = 1 }, explore = { on = true, lavaRooms = {}, lavaEdges = {} },
    _cfg = function() return cfg end, _navRefusal = function() end,
    roomIsLava = function() return false end, edgeIsLava = function() return false end, roomLava = function() return lava end,
    _roomHasDenizens = function() return mobs > 0 end, _denizenCount = function() return mobs end,
    _scheduleTick = function(d) ticks[#ticks + 1] = d or 0.5 end,
    _lookOnItsWay = function() return look end,
    _bleeding = function() return bleed or 0, bleed ~= nil, released end,
    _bleedHold = function() return bleed ~= nil and not released end,
    priest = { waits = function(peek) peeked = peek; return priest == true, 40, 50 end },
    _tacticalArm = function() end, _disarmMove = function() end, _exploreEcho = function() end, echo = function() end,
    _captureLines = function() end,
  }
  tempLineTrigger = nil
  mock.reset()
  for _, f in ipairs({ "ataxia/008_Bash_Curing_Profile.lua", "ataxia/003_Queueing_Related.lua", "004_Aff_gains_losses.lua",
      "022_Hidden_Afflictions.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do
    local okF, errF = pcall(dofile, SCR .. f)
    if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
  end
  getEpoch = function() return clock end
  local M, S = ataxia.mnemosyne, ataxia.mnemosyne.swarm

  local function diags()
    local n = 0
    for _, c in ipairs(sent) do if c == "diagnose" then n = n + 1 end end
    return n
  end
  local function said(needle)
    for _, r in ipairs(rows) do if r:find(needle, 1, true) then return true end end
    return false
  end
  -- A ground recovery that began `ago` s ago; `asked` = its DIAGNOSE went out then (no second one is due from the watch).
  local function recovering(hp, affs, ago)
    clock = clock + 1000
    mobs, bleed, priest, look, lava, released, peeked = 0, nil, nil, nil, false, false, nil
    gmcp.Room.Info.name = "A rotting treetrunk"
    S.flightUpAt, S.hoverSeenUpAt, S.flightConfirmed, S.tumbleResolvedAt, S._strayLandAt = nil, nil, nil, nil, nil
    ataxia.vitals = { hpp = hp, bal = true, eq = true, bleed = 0 }
    ataxia.afflictions = affs or {}
    ataxiaTemp = {}
    S.state, S.recoverGround, S.recoverStarted = "recovering", true, clock - (ago or 5)
    S.recoverDiagnosed, S.recoverTarget, S.flying, S._moveWatch = nil, nil, nil, nil
    S._rp = { started = S.recoverStarted, at = clock, echoAt = clock, qlAt = clock }
    S._diagAt = S.recoverStarted
    S._dyingFastAt, S._leftAt = nil, nil
    sent, ticks, rows = {}, {}, {}
  end
  local function trigger(file, text) -- the REAL trigger: its exact pattern (type 3) and its body
    local f = assert(io.open(TRG .. file, "r")); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
    if not src:find("- pattern: '" .. text .. "'\n  type: 3\n", 1, true) then error(file .. " has no exact pattern: " .. text, 0) end
    line = text
    dofile(TRG .. file)
  end
  local function prompt() S.onVitals() end

  describe("T113 1. the first prompt that shows us fit wakes the tick", function()
    it("under the bar: no wake; at the bar and clean: one, in 0.05 s", function()
      recovering(94)
      prompt()
      expect(#ticks).toBe(0)
      ataxia.vitals.hpp = 95
      prompt()
      expect(#ticks).toBe(1)
      expect(ticks[1]).toBe(0.05)
    end)

    it("at most twice a second", function()
      recovering(100)
      prompt(); clock = clock + 0.3; prompt()
      expect(#ticks).toBe(1)
      clock = clock + 0.3; prompt()
      expect(#ticks).toBe(2)
    end)

    it("an affliction, a bleed over the bar, the mana for the priest, a look on its way: each holds the wake", function()
      recovering(100, { asthma = true }); prompt(); expect(#ticks).toBe(0)
      recovering(100, { unknown = 1 }); prompt(); expect(#ticks).toBe(0)
      recovering(100); bleed = 900; prompt(); expect(#ticks).toBe(0)
      recovering(100); priest = true; prompt(); expect(#ticks).toBe(0)
      recovering(100); look = true; prompt(); expect(#ticks).toBe(0)
      recovering(100); prompt(); expect(#ticks).toBe(1)
    end)

    it("the swarm off, or no recovery: nothing", function()
      recovering(100); cfg.swarm.enabled = false
      local off = S._recoverWake()
      cfg.swarm.enabled = true
      expect(off).toBeFalse()
      S.state = "idle"
      expect(S._recoverWake()).toBeFalse()
      expect(#ticks).toBe(0)
    end)
  end)

  describe("T113 1b. the bar is this recovery's own, and what waiting cannot help does not hold", function()
    it("target 85 at 90%: fit; target 99 at 96%: not", function()
      recovering(90); S.recoverTarget = 85; prompt()
      expect(#ticks).toBe(1)
      recovering(96); S.recoverTarget = 99; prompt()
      expect(#ticks).toBe(0)
    end)

    it("a bleed whose wait was released does not hold; the mana for the priest is only looked at (peek)", function()
      recovering(100); bleed, released = 900, true; prompt()
      expect(#ticks).toBe(1)
      expect(peeked).toBe(true)
    end)

    it("dehydrated does not hold a recovery; asthma beside it does (icefisted and indifference: test_walk_back_in_2026_12_21)", function()
      recovering(100, { dehydrated = true }); prompt()
      expect(#ticks).toBe(1)
      recovering(100, { dehydrated = true, asthma = true }); prompt()
      expect(#ticks).toBe(0)
      expect(table.concat(S._blockingAffs(), ",")).toBe("asthma")
    end)
  end)

  describe("T113 2. an answer of this recovery is the confirmation", function()
    it("answered 4 s ago in this recovery: the tick ends it with no DIAGNOSE", function()
      recovering(100, nil, 5)
      ataxiaTemp.diagAnswerAt = clock - 4
      S.onTick()
      expect(S.state).toBe("idle")
      expect(diags()).toBe(0)
      expect(said("the DIAGNOSE of 4.0 s ago confirms it: no second one")).toBeTrue()
    end)

    it("an answer from before this recovery, one older than 10 s, or none: one DIAGNOSE is asked", function()
      recovering(100, nil, 5); ataxiaTemp.diagAnswerAt = clock - 6
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1)
      recovering(100, nil, 15); ataxiaTemp.diagAnswerAt = clock - 11
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1)
      recovering(100)
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1)
    end)

    it("an answer from before we came into this room, or from before the tumble ended: one DIAGNOSE is asked", function()
      recovering(100, nil, 6); ataxiaTemp.diagAnswerAt = clock - 5.7; ataxiaTemp.mnemRoomEnteredAt = clock - 0.2
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1)
      recovering(100, nil, 6); ataxiaTemp.diagAnswerAt = clock - 3; S.tumbleResolvedAt = clock - 2
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1)
      recovering(100, nil, 6); ataxiaTemp.diagAnswerAt = clock - 1; S.tumbleResolvedAt = clock - 2; ataxiaTemp.mnemRoomEnteredAt = clock - 2
      S.onTick()
      expect(S.state).toBe("idle"); expect(diags()).toBe(0)
    end)

    it("fit at the first tick of a recovery: the DIAGNOSE of its start is the confirming one, not two", function()
      recovering(100, nil, 0); S._rp, S._diagAt = nil, nil
      S.onTick()
      expect(diags()).toBe(1)
      expect(S.state).toBe("recovering")
      trigger("008_Diagnose_Clean.lua", "You are in perfect health.")
      S.onTick()
      expect(S.state).toBe("idle"); expect(diags()).toBe(1)
    end)

    it("fit but off balance or off equilibrium at the first tick: one DIAGNOSE too, the game queues it", function()
      for _, how in ipairs({ "bal", "eq" }) do
        recovering(100, nil, 0); S._rp, S._diagAt = nil, nil
        ataxia.vitals[how] = false
        S.onTick()
        expect(diags()).toBe(1); expect(S.state).toBe("recovering")
      end
    end)

    it("under dementia the room's stamp says nothing: an answer from before the last look still confirms", function()
      recovering(100, nil, 6); ataxiaTemp.diagAnswerAt = clock - 3; ataxiaTemp.mnemRoomEnteredAt = clock - 1
      M.map.drActive = function() return true end
      S.onTick()
      M.map.drActive = nil
      expect(S.state).toBe("idle"); expect(diags()).toBe(0)
    end)

    it("an escape owns the equilibrium: a fresh answer does not end the recovery", function()
      recovering(100, nil, 5); ataxiaTemp.diagAnswerAt = clock - 1
      local real = ataxia_escapeOwnsEq
      ataxia_escapeOwnsEq = function() return true, "a tumble is on its way", "tumble" end
      S.onTick()
      ataxia_escapeOwnsEq = real
      expect(S.state).toBe("recovering"); expect(diags()).toBe(0)
    end)

    it("each recovery asks for itself: a new one starts with no DIAGNOSE behind it", function()
      recovering(60); S.recoverDiagnosed = true
      S._beginPanicRecovery()
      expect(S.recoverDiagnosed).toBe(nil)
    end)

    it("the answer came while a look was on its way: the next prompt after the look wakes the tick", function()
      recovering(100)
      S.onTick()
      local n = #ticks
      clock, look = clock + 0.1, true
      trigger("008_Diagnose_Clean.lua", "You are in perfect health.")
      expect(#ticks).toBe(n)
      clock, look = clock + 0.4, nil; prompt()
      expect(#ticks).toBe(n + 1)
    end)

    it("that DIAGNOSE is on its way: no prompt wakes the tick; its answer does, and the tick ends the recovery", function()
      recovering(100)
      S.onTick()
      expect(ticks[#ticks]).toBe(2) -- the backstop
      local n = #ticks
      clock = clock + 0.6; prompt()
      expect(#ticks).toBe(n)
      clock = clock + 0.1
      trigger("008_Diagnose_Clean.lua", "You are in perfect health.")
      expect(#ticks).toBe(n + 1)
      expect(ticks[#ticks]).toBe(0.05)
      S.onTick()
      expect(S.state).toBe("idle")
      expect(diags()).toBe(1)
    end)

    it("the answer names a hidden affliction: no wake, and the recovery goes on", function()
      recovering(100)
      S.onTick()
      local n = #ticks
      ataxia_diagnoseAnswer({ "suffering from voyria." })
      expect(ataxia.afflictions.unknown).toBe(1)
      expect(#ticks).toBe(n)
      S.onTick()
      expect(S.state).toBe("recovering")
    end)

    it("no answer after 2 s: a prompt wakes the tick again (the DIAGNOSE was lost)", function()
      recovering(100)
      S.onTick()
      local n = #ticks
      clock = clock + 2; prompt()
      expect(#ticks).toBe(n + 1)
    end)
  end)

  describe("T113 2b. the hover: the answer counts from the air on, and the sky is no cleared room", function()
    local function lands() local n = 0; for _, c in ipairs(sent) do if c == "land" then n = n + 1 end end return n end
    local function hovering(ago)
      recovering(100, nil, ago)
      S.recoverGround, S.flying, S.flightConfirmed = nil, true, true
      gmcp.Room.Info.name = "Flying above A rotting treetrunk"
      S.flightUpAt, S.hoverSeenUpAt = clock - ago + 2, clock - ago + 2
    end

    it("up and fit: a prompt wakes the tick", function()
      hovering(6); prompt()
      expect(#ticks).toBe(1)
    end)

    it("an answer from before the take-off: one DIAGNOSE; from after it: we land", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 5
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1); expect(lands()).toBe(0)
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 3
      S.onTick()
      expect(S.state).toBe("idle"); expect(diags()).toBe(0); expect(lands()).toBe(1)
    end)

    it("not up yet (no line, gmcp names the ground): an answer does not confirm", function()
      hovering(1); S.flightUpAt, S.hoverSeenUpAt, S.flightConfirmed = nil, nil, nil
      gmcp.Room.Info.name = "A rotting treetrunk"
      ataxiaTemp.diagAnswerAt = clock - 0.5
      S.onTick()
      expect(S.state).toBe("recovering"); expect(diags()).toBe(1); expect(lands()).toBe(0)
    end)

    it("each start of a hover asks for itself: the escape's and the kite's", function()
      local indoors, can = S._indoors, S._canHover
      S._indoors, S._canHover = function() return false end, function() return true end
      recovering(60); S.state, S.recoverGround, S.recoverDiagnosed = "idle", nil, true
      local went = S._beginEscape("low HP")
      S._indoors, S._canHover = indoors, can
      expect(went).toBeTrue(); expect(S.state).toBe("recovering"); expect(S.recoverDiagnosed).toBe(nil)
      recovering(60); S.state, S.recoverGround, S.flying, S.recoverDiagnosed = "idle", nil, true, true
      expect(S._convertToHover(60)).toBeTrue()
      expect(S.state).toBe("recovering"); expect(S.recoverDiagnosed).toBe(nil)
    end)

    it("ready to land with the equilibrium or the balance out: the hover goes on, looks every 0.25 s, and lands once when it is back", function()
      for _, out in ipairs({ "eq", "bal" }) do
        hovering(6); ataxiaTemp.diagAnswerAt = clock - 0.1; ataxia.vitals[out] = false
        expect(S.onTick()).toBeTrue()
        expect(S.state).toBe("recovering"); expect(S.flying).toBe(true)
        expect(lands()).toBe(0); expect(ticks[#ticks]).toBe(0.25)
        expect(said(out == "eq" and "no equilibrium: the LAND waits" or "no balance: the LAND waits")).toBeTrue()
        clock = clock + 0.25; S.onTick()
        expect(lands()).toBe(0)
        clock = clock + 0.6; ataxia.vitals[out] = true; S.onTick()
        expect(S.state).toBe("idle"); expect(lands()).toBe(1); expect(diags()).toBe(0)
      end
    end)

    it("the way back in does not go from the air: no command before the LAND", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 0.1; ataxia.vitals.eq = false
      local real, back = S._lockGoBack, 0
      S._lockGoBack = function() back = back + 1; return true end
      S.onTick()
      local early, n = back, #sent
      ataxia.vitals.eq = true; S.onTick()
      S._lockGoBack = real
      expect(early).toBe(0); expect(n).toBe(0)
      expect(back).toBe(1); expect(sent[1]).toBe("land")
    end)

    it("an equilibrium that never comes back: the LAND goes after 4 s; a wait of an earlier hover does not count", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 0.1; ataxia.vitals.eq = false
      ataxiaTemp.landWait = { of = 1, at = clock - 50, last = clock - 0.1 }
      S.onTick()
      for _ = 1, 15 do clock = clock + 0.25; S.onTick() end -- to 3.75 s, as the tick comes
      expect(lands()).toBe(0)
      clock = clock + 0.25; S.onTick()
      expect(lands()).toBe(1); expect(S.state).toBe("idle")
    end)

    it("a second wait in the same hover waits too: an affliction ended the first one", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 0.1; ataxia.vitals.eq = false
      S.onTick()
      ataxia.afflictions = { asthma = true }
      clock = clock + 3; S.onTick(); clock = clock + 3; S.onTick()
      expect(S.state).toBe("recovering")
      ataxia.afflictions = {}; ataxiaTemp.diagAnswerAt = clock - 0.1
      S.onTick()
      expect(S.state).toBe("recovering"); expect(lands()).toBe(0)
      ataxia.vitals.eq = true; clock = clock + 0.25; S.onTick()
      expect(lands()).toBe(1)
    end)

    it("an import in the middle of a hover, and a restart with a saved flight: the next tick lands us and holds the sweep", function()
      hovering(6)
      local was = ataxia.mnemosyne.swarm
      dofile(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
      getEpoch = function() return clock end
      expect(ataxia.mnemosyne.swarm).toBe(was); expect(S.state).toBe("idle"); expect(S.flying).toBe(nil)
      sent = {}
      expect(S.onTick()).toBeTrue()
      expect(lands()).toBe(1); expect(ataxiaTemp.skySince).toBe(clock)
      S.flying, S.flightConfirmed = true, true
      raiseEvent("sysLoadEvent")
      expect(S.flying).toBe(nil); expect(S.flightConfirmed).toBe(nil)
    end)

    it("an import in a hover at low health: the hover goes on, no LAND into the fight; where we cannot hover it lands", function()
      local can = S._canHover
      hovering(6); ataxia.vitals.hpp = 30; S.state, S.flying, S.flightConfirmed = "idle", nil, nil
      S._canHover = function() return true end
      S.onTick()
      local state, flying, n = S.state, S.flying, lands()
      hovering(6); ataxia.vitals.hpp = 30; S.state, S.flying, S.flightConfirmed = "idle", nil, nil
      S._canHover = function() return false, "Airborne" end
      S.onTick()
      S._canHover = can
      expect(state).toBe("recovering"); expect(flying).toBe(true); expect(n).toBe(0)
      expect(S.state).toBe("idle"); expect(lands()).toBe(1)
      hovering(6); ataxia.vitals.hpp = 60; S.state, S.flying, S.flightConfirmed = "idle", nil, nil
      S.onTick()
      expect(lands()).toBe(1)
    end)

    it("ticks that come more than 1 s apart end the wait too, at the cap", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 0.1; ataxia.vitals.eq = false
      for _ = 1, 60 do if S.state == "recovering" then clock = clock + 1.1; ataxiaTemp.diagAnswerAt = clock; S.onTick() end end
      expect(S.state).toBe("idle"); expect(lands()).toBe(1)
    end)

    it("the stall release waits for them too", function()
      hovering(30); ataxia.afflictions = { asthma = true }; ataxia.vitals.eq = false
      S._rp = { started = S.recoverStarted, at = clock - 9, echoAt = clock, qlAt = clock, best = 1, n = 1 }
      S._diagAt = clock - 2
      S.onTick()
      expect(S.state).toBe("recovering"); expect(lands()).toBe(0)
      ataxia.vitals.eq = true; S.onTick()
      expect(S.state).toBe("idle"); expect(lands()).toBe(1)
    end)

    it("a landing that is still on its way: the ticks are held while gmcp says Flying above, and free on the ground", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 1
      S.onTick()
      expect(S.state).toBe("idle")
      clock = clock + 0.5
      expect(S.onTick()).toBeTrue()
      expect(ticks[#ticks]).toBe(0.3)
      clock = clock + 0.3
      expect(S.onTick()).toBeTrue()
      gmcp.Room.Info.name = "A rotting treetrunk"
      expect(S.onTick() and true or false).toBe(false)
      expect(ataxiaTemp.skySince).toBe(nil)
    end)

    it("no ground after 4 s: the hold ends", function()
      hovering(6); ataxiaTemp.diagAnswerAt = clock - 1
      S.onTick()
      clock = clock + 0.5; S.onTick()
      clock = clock + 3.9; expect(S.onTick()).toBeTrue()
      clock = clock + 0.2; expect(S.onTick() and true or false).toBe(false)
    end)
  end)

  describe("T113 3. the DYING FAST alarm of the fight that we left", function()
    local function owns(hp, set)
      recovering(hp)
      S._dyingFastAt = clock - 3
      if set then set() end
      local o, _, kind = ataxia_escapeOwnsEq()
      return o == true and kind or false
    end

    it("healed to the bar with nobody here: it does not hold the DIAGNOSE", function()
      expect(owns(95)).toBe(false)
      recovering(100); S._dyingFastAt = clock - 3
      S.onTick()
      expect(diags()).toBe(1)
    end)

    it("the bar is this recovery's own", function()
      expect(owns(90, function() S.recoverTarget = 85 end)).toBe(false)
      expect(owns(96, function() S.recoverTarget = 99 end)).toBe("dying")
    end)

    it("under the bar, a denizen here, lava, or no recovery: it still holds", function()
      expect(owns(94)).toBe("dying")
      expect(owns(100, function() mobs = 1 end)).toBe("dying")
      expect(owns(100, function() lava = true end)).toBe("dying")
      expect(owns(100, function() S.state = "idle" end)).toBe("dying")
    end)
  end)

  describe("T113 4. `You are in perfect health.` is an answer (unknown_checks/008)", function()
    it("it clears the hidden count and ends the round's wait", function()
      recovering(60, { unknown = 3 })
      local ended = 0
      ataxiaBasher_diagnoseAnswered = function() ended = ended + 1 end
      trigger("008_Diagnose_Clean.lua", "You are in perfect health.")
      ataxiaBasher_diagnoseAnswered = nil
      expect(ataxia.afflictions.unknown).toBe(nil)
      expect(ended).toBe(1)
      expect(ataxiaTemp.diagAnswerAt).toBe(clock)
      expect(said("the game named 0 afflictions")).toBeTrue()
    end)
  end)
end)

restore()
if not ok then error(err, 0) end
