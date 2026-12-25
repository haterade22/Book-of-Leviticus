-- test_walked_door_2026_12_24.lua -- after a death of ours in this ripple the sweep looks through the doors that it walked before (mnemosyne/008 M._walkedLook),
-- and it goes round a room that waits (routeTo). OURS, 2026-12-23 12:37:52 (ripple 29, our raw record 2026-12-23_114415_Runewarden.log in
-- %LOCALAPPDATA%/LEVI/wades-raw, outside git): 25 s after a death the sweep went down, and west through the landing's only door, which it had walked before,
-- with no look. Three giant honey bees stood there, and 18 s later we were dead again. The rooms, the prose and the maximum health are that record's.
-- REAL code: the map, the look, the blows of our record (020, 021), the sweep, the swarm's line and the record of a death (023).
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local clock, said, timers, rows, sent, moves, shield, cards = 90000, {}, {}, {}, {}, {}, {}, {}
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = c end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
leviEcho = function(_, t) said[#said + 1] = tostring(t) end
ataxia_saveSettings = function() end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
local handlers = {}
registerAnonymousEventHandler = function(e, fn) handlers[e] = handlers[e] or {} table.insert(handlers[e], fn) return 1 end
killAnonymousEventHandler = function() return true end
ataxiaBasher_isOwnDenizen = function() return false end
ataxiaBasher_isMount, ataxiaBasher_safeHpp, ataxiaBasher_isGiftGiver, ataxiaBasher_bloodshieldQuiet, ataxiaBasher_ldeckBeforeDoor = nil, nil, nil, nil, nil
ataxiaBasher_senselessFlurryNumb, mnemWrathRighteousness = nil, nil
gmcp = { Room = { Info = { num = 70443, details = {} } }, Char = { Status = { class = "Runewarden" }, Vitals = { hp = 13803, maxhp = 13803, bal = "1", eq = "1" }, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = { hpp = 100, hp = 13803, maxhp = 13803, mp = 90, maxmp = 100, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, autoLearn = true, targetList = {} }
ataxiaTemp = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local BEES, NOBODY = "The sun shines brightly overhead. There are 3 giant honey bee here.", "The sun shines brightly overhead."

-- The rooms of 2026-12-23 12:34 to 12:38: the holding room, the landing with its one door, and what we had walked behind it. 1, 2, 3: never walked.
local GRID = {
  [70443] = { down = 68846 },
  [68846] = { west = 68760 },
  [68760] = { east = 68846, west = 64786 },
  [64786] = { east = 68760, north = 1, northwest = 56565 },
  [56565] = { northeast = 2, south = 3, southeast = 64786 },
}
-- A ring, walked all round; the one new door is the north of 13.
--   11 - 12 - 13 - (14)
--   |          |
--   21 - 22 - 23
local RING = {
  [10] = { down = 11 },
  [11] = { east = 12, south = 21 }, [12] = { west = 11, east = 13 }, [13] = { west = 12, south = 23, north = 14 },
  [21] = { north = 11, east = 22 }, [22] = { west = 21, east = 23 }, [23] = { west = 22, north = 13 },
  [14] = { south = 13 },
}

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/020_Denizen_Blows_Data.lua", "basher/021_Denizen_Blows.lua", "mnemosyne/005_Ripple_Map.lua",
                       "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/023_After_Death.lua", "mnemosyne/003_Commands.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local MAP, S = M.map, M.swarm
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M.run = M.run or {}
  local cfg = { swarm = { enabled = true } }
  M._cfg = function() return cfg end
  M._queueMove = function(c) moves[#moves + 1] = table.concat(c, ";") return true end
  M._engageHold, M._navRefusal, M._roomHasDenizens = function() end, function() end, function() return false end

  local world
  local function times(part) local n = 0 for _, l in ipairs(said) do if l:find(part, 1, true) then n = n + 1 end end return n end
  local function heard(part) return times(part) > 0 end
  local function row(act) for _, r in ipairs(rows) do if r.act == act then return r.why end end return nil end
  local function room(num, dir)
    gmcp.Room.Info = { num = num, details = {} }
    MAP.onRoom(num, "Room " .. num, world[num] or {}, dir)
  end
  local function walk(...) for _, d in ipairs({ ... }) do room(world[MAP.current][MAP.normDir(d)], d) end end
  local function forget() said, rows, sent, moves, shield, cards, timers = {}, {}, {}, {}, {}, {}, {} end
  -- A climb: `rooms`, the holding room and what we walk before the death.
  local function climb(rooms, ripple, first, ...)
    world, ataxiaTemp = rooms, {}
    ataxia.denizensHere, ataxia.settings.mnemDeadlyDoor, ataxia.settings.reporting.glance = {}, nil, nil
    M.run.ripple = ripple
    MAP.reset()
    M.explore.on, M.explore.moving, M.explore.tacticalMove, M.explore.glance = true, false, false, nil
    S.state, S._rfAt = "idle", nil
    room(first)
    walk(...)
    forget()
  end
  local function die(boon) -- the slain line, as genrunning/001 ataxiaBasher_onDeath handles it
    mnemWrathRighteousness = boon
    ataxia_deathSignal()
    if not S.deathHold("basher", function() ataxia_deathWasHeld() ataxia_deathConfirmed() end) then ataxia_deathConfirmed() end
    mnemWrathRighteousness = nil
  end
  local function reborn(num) clock = clock + 25 room(num) M.explore.moving = false forget() end
  -- The game's answer to the look that is out.
  local function answer(prose)
    local g = M.explore.glance
    sent = {}
    MAP.onGlance(g.dir)
    for _, r in ipairs({ "Glancing to the " .. g.dir .. ", you see:", "Amber-coated Yggdrasil.", prose }) do M.onGlanceLine(r) end
    M._onGlanceExits(g.dir, { [MAP.OPPOSITE[g.dir]] = true })
  end
  local function tick() M._exploreTick() return moves[#moves] end
  -- The step that we sent has run: we arrive, and the settle is over.
  local function arrive(names)
    local dir = M.explore.fromDir
    ataxia.denizensHere = names or {}
    walk(dir)
    M._onExploreRoom()
    moves, sent = {}, {}
  end
  -- Down from the holding room after the death; nobody at the landing.
  local function landed(rooms, ripple, first, ...)
    climb(rooms, ripple, first, ...)
    die()
    reborn(first)
    tick() answer(NOBODY) tick() arrive()
  end
  local function look(prose) tick() answer(prose) end

  describe("2026-12-23 12:37:52, ripple 29: three bees behind the only door, which we had walked", function()
    it("the sweep looks down, then through the landing's door, and says once why", function()
      climb(GRID, 29, 70443, "d", "w", "w", "nw")
      die()
      reborn(70443)
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance down")
      expect(heard("you died in this ripple<reset>: the sweep now looks through the doors that it walked before, too.")).toBeTrue()
      expect(row("look")).toBe("we died in this ripple: from now on also through the doors that we walked before")
      answer(NOBODY)
      expect(heard(" below")).toBeFalse()
      expect(tick()).toBe("stand;d")
      arrive()
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance west")
      expect(times("you died in this ripple")).toBe(1)
    end)
    it("the only door: it goes at once, and the line and the log say what it is", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      forget()
      look(BEES)
      expect(heard("glance w: a deadly room<reset> -- 244% of your health in 10 s (3 denizens)")).toBeTrue()
      expect(M._doorHeld(68846, "west")).toBeTrue()
      expect(tick()).toBe("stand;w")
      expect(times("a deadly room<reset> (244% of your health in 10 s), and no other room is free -- going w")).toBe(1)
      expect(row("step w")).toBe("a deadly room behind a door that we had walked, 244% of our health in 10 s by the glance 0 s ago (first look: 244%, 0 s ago): no other room is free")
      -- The row of what the room did comes as after a new door.
      arrive({ [1] = "a giant honey bee" })
      local ten
      for _, t in ipairs(timers) do if t.t == 10 and not t.dead then ten = t end end
      ten.fn()
      expect(row("deadly room"):find("room 68760: the glance said 244% of our health in 10 s (3 there, 0 without a name)", 1, true)).toBe(1)
    end)
    it("the bloodshield and the card go before that step, and the line waits for them", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      forget()
      look(BEES)
      ataxiaBasher_bloodshieldQuiet = function(why, _, ask) if not ask then shield[#shield + 1] = why end return true end
      local wait = true
      ataxiaBasher_ldeckBeforeDoor = function(n) cards[#cards + 1] = n return wait end
      gmcp.Char.Vitals.eq = "0" -- the glance took the equilibrium: the shield needs it back
      expect(tick()).toBeNil()
      expect(heard("bloodshield w waits for our equilibrium")).toBeTrue()
      gmcp.Char.Vitals.eq = "1"
      expect(tick()).toBeNil()
      expect(tick()).toBeNil()
      expect(cards[1]).toBe(3)
      expect(heard("no other room is free")).toBeFalse()
      wait = false
      expect(tick()).toBe("stand;w")
      expect(times("no other room is free")).toBe(1)
      expect(shield[1]).toBe("before the step w")
      ataxiaBasher_bloodshieldQuiet, ataxiaBasher_ldeckBeforeDoor = nil, nil
    end)
    it("nobody there: the step goes with no shield and no card", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      ataxiaBasher_bloodshieldQuiet = function(why, _, ask) if not ask then shield[#shield + 1] = why end return true end
      look(NOBODY)
      gmcp.Char.Vitals.eq = "0"
      expect(tick()).toBe("stand;w")
      expect(#shield).toBe(0)
      expect(heard("no other room is free")).toBeFalse()
      gmcp.Char.Vitals.eq, ataxiaBasher_bloodshieldQuiet = "1", nil
    end)
    it("the way down shows them: it is the only way, so it says so and goes", function()
      climb(GRID, 29, 70443, "d", "w")
      die()
      reborn(70443)
      look(BEES)
      expect(heard("glance d<reset>: <white>3<reset> denizens below, <indian_red>a deadly room<reset> (244% of your health in 10 s); there is no other way.")).toBeTrue()
      expect(tick()).toBe("stand;d")
      expect(row("step d"):find("(first look: 244%, 0 s ago): there is no other way", 1, true) ~= nil).toBeTrue()
      expect(next(M.explore.greaterEdges)).toBeNil() -- no hold on it
    end)
    it("one denizen below that is not deadly: the count, and no more", function()
      climb(GRID, 29, 70443, "d", "w")
      die()
      reborn(70443)
      look("A mysterious entity abides.")
      expect(heard("glance d<reset>: <white>1<reset> denizen below; there is no other way.")).toBeTrue()
    end)
    -- The restart's own checks (023 part 4) up to the answer of its look down; `more`: the looks that it may still take after this one.
    local function restartLooks(prose, more)
      climb(GRID, 29, 70443, "d", "w")
      die()
      reborn(70443)
      ataxia_afterDeathWatch("a giant honey bee")
      M.explore.on = false
      ataxiaTemp.afterDeathSweep.more = more
      local function check() timers[ataxiaTemp.afterDeathSweepT].fn() end
      check() -- it sees the rebirth
      clock = clock + 121
      check()
      expect(sent[#sent]).toBe("glance down")
      answer(prose)
      check()
    end
    local function glances() local n = 0 for _, c in ipairs(sent) do if c:find("^glance") then n = n + 1 end end return n end
    it("the look down of the restart (023) counts: no second one", function()
      restartLooks(NOBODY, 3)
      expect(M.explore.on).toBeTrue()
      expect(tick()).toBe("stand;d")
      expect(glances()).toBe(0)
    end)
    it("the restart's look shows a deadly room: its lines say so, and the step down has the shield, the card and the row", function()
      restartLooks(BEES, 3)
      expect(heard("3 denizens (244% of your health in 10 s) in the room below; waiting 30 s more (1 of 3 at most)")).toBeTrue()
      expect(M.explore.on).toBeFalse()
      restartLooks(BEES, 0) -- the last look: we go
      expect(heard("3 denizens (244% of your health in 10 s) still in the room below")).toBeTrue()
      expect(M.explore.on).toBeTrue()
      ataxiaBasher_bloodshieldQuiet = function(why, _, ask) if not ask then shield[#shield + 1] = why end return true end
      local wait = true
      ataxiaBasher_ldeckBeforeDoor = function(n) cards[#cards + 1] = n return wait end
      expect(tick()).toBeNil()
      expect(cards[1]).toBe(3)
      wait = false
      expect(tick()).toBe("stand;d")
      expect(glances()).toBe(0) -- no second look
      expect(shield[1]).toBe("before the step d")
      expect(row("step d")).toBe("a deadly room behind a door that we had walked, 244% of our health in 10 s by the glance 0 s ago (first look: 244%, 0 s ago): there is no other way")
      ataxiaBasher_bloodshieldQuiet, ataxiaBasher_ldeckBeforeDoor = nil, nil
    end)
    it("a second death in this ripple: it says so once more", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      expect(times("you died in this ripple")).toBe(1)
      die()
      reborn(70443)
      tick()
      expect(times("you died in this ripple")).toBe(1)
      answer(NOBODY) tick() arrive() tick()
      expect(times("you died in this ripple")).toBe(1)
    end)
    it("no numb at a walked door: it stays with the doors that we never walked", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      local asked = 0
      ataxiaBasher_senselessFlurryNumb = function() asked = asked + 1 return "numb; " end
      look(BEES)
      expect(tick()).toBe("stand;w")
      expect(asked).toBe(0)
      room(64786) -- its north was never walked
      M.explore.moving = false
      M._exploreMove("n")
      expect(asked).toBe(1)
      expect(moves[#moves]).toBe("stand;numb")
      ataxiaBasher_senselessFlurryNumb = nil
    end)
  end)

  describe("a way round the room that waits", function()
    it("the deadly room lies on the short way to the last new door: the long way is taken", function()
      landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      look(BEES) -- east, room 12: the way 11-12-13 to the new door has two steps
      expect(sent[1]).toBeNil()
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance south")
      answer(NOBODY)
      expect(tick()).toBe("stand;s")
      expect(heard("no other room is free")).toBeFalse()
      -- All the way: 21, 22, 23, 13, and there the new door before the room that waits.
      for _, step in ipairs({ "stand;e", "stand;e", "stand;n", "stand;n" }) do
        arrive()
        look(NOBODY)
        expect(tick()).toBe(step)
      end
    end)
    it("a room that panicked us twice is walked round too, with no death at all", function()
      climb(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      ataxiaTemp.mnemPanicRooms = { [12] = 2 }
      expect((M._nextExploreStep())).toBe("s")
      expect((M._backtrackStep(11, false))).toBe("s") -- the last pass takes the way round too, while there is one
      M.explore.patrolQueue = { 13 } -- the patrol's own route
      expect(M._nextPatrolStep()).toBe("s")
      expect(M.explore.patrolQueue.headHeld).toBeFalse()
      MAP.rooms[11].exits.east = 0 -- an exit without a number: the walked door names the room
      expect(M._panicHeld(11, "east")).toBeTrue()
      M._wallState().noExit[11] = { south = true } -- the server said that there is no such exit: no way round
      local step, why = M._nextExploreStep()
      expect(step).toBe("e")
      expect(why).toBe("panic")
      ataxiaTemp.mnemDiedRipple = 29
      M._glanceStart("e") answer(NOBODY) -- nobody there now, and it is a room of our death all the same: the line says why we go last
      expect(tick()).toBe("stand;e")
      expect(times("only rooms that panicked us twice, or rooms of our death, are left<reset> -- going e.")).toBe(1)
    end)
    -- The ring with the door between 22 and 23 never walked. Each case stands in 22; the held room 12 is on the walked way to 13.
    local function openRing(failed)
      climb(RING, 29, 10, "d", "e", "e", "s", "n", "w", "w", "s", "e")
      expect(MAP.current).toBe(22)
      ataxiaTemp.mnemPanicRooms = { [12] = 2 }
      M.explore.failed = failed and { [22] = { east = true } } or {}
    end
    it("a door that the sweep gave up on is no way round: it is not tried again without end", function()
      openRing(false)
      expect((M._backtrackStep(22, true))).toBe("e") -- the way round, over a door that we never walked
      openRing(true)
      local step, why = M._nextExploreStep()
      expect(step).toBe("w") -- as before v4.7.860: back over the walked way, through the room that waits
      expect(why).toBeNil()
      M.explore.patrolQueue = { 13 }
      expect(M._nextPatrolStep()).toBe("w")
      expect(M.explore.patrolQueue.headHeld).toBeTrue()
    end)
    it("no walked way at all, and the only link is such a door: no step, so the second chance of the sweep comes", function()
      climb(RING, 29, 10, "d", "e", "e", "s", "n", "w", "w", "s", "e")
      for _, r in ipairs({ 11, 12, 21 }) do MAP.rooms[r].edges, MAP.rooms[r].exits = {}, {} end -- a gap in the map
      MAP.rooms[22].edges = {}
      expect((M._backtrackStep(22, false))).toBe("e")
      M.explore.failed = { [22] = { east = true } }
      expect((M._backtrackStep(22, false))).toBeNil()
      MAP.rooms[22].edges = { east = 23 } -- a walked door with that mark: a timeout can stand on a real exit
      expect((M._backtrackStep(22, false))).toBe("e")
    end)
    it("the last new door waits, and so does a room on the short way to it: the long way, with no wrong word", function()
      landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      M.explore.greaterEdges = { [13] = { north = { n = 5, crowd = true, at = clock, wait = 180 } } }
      look(BEES) -- east, room 12
      expect(M._lookHeldRoom(12)).toBeTrue()
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance south")
      answer(NOBODY)
      expect(tick()).toBe("stand;s")
      expect(heard("no other room is free")).toBeFalse()
      expect(heard("are left")).toBeFalse()
    end)
    it("nothing free is left: a door that waits, before the new ground that lies only behind a room that waits", function()
      --  13 - 12 - 11        the new doors: the north of 13, two steps away, and the south of 23, three steps away
      --            |
      --  23 - 22 - 21
      climb({ [10] = { down = 11 }, [11] = { west = 12, south = 21 }, [12] = { east = 11, west = 13 }, [13] = { east = 12, north = 14 },
              [21] = { north = 11, west = 22 }, [22] = { east = 21, west = 23 }, [23] = { east = 22, south = 24 }, [14] = { south = 13 }, [24] = { north = 23 } },
        29, 10, "d", "w", "w", "e", "e", "s", "w", "w", "e", "e", "n")
      expect(MAP.current).toBe(11)
      ataxiaTemp.mnemPanicRooms = { [12] = 2 }
      M.explore.greaterEdges = { [23] = { south = { n = 5, crowd = true, at = clock } } }
      expect((M._backtrackStep(11, true))).toBeNil()
      expect((M._backtrackStep(11, false))).toBe("s")
      M.explore.greaterEdges = {} -- free again: it comes first of all
      expect((M._backtrackStep(11, true))).toBe("s")
    end)
    it("the patrol to a room of the death goes round another room that waits; the last target is the one behind it", function()
      climb(RING, 29, 10, "d", "e", "e", "n", "s", "s", "w", "w", "n")
      ataxiaTemp.mnemPanicRooms = { [13] = 2, [12] = 2 }
      M.explore.patrolQueue = { 13 }
      expect(M._nextPatrolStep()).toBe("s")
      expect(M.explore.patrolQueue.headHeld).toBeTrue()
      M.explore.patrolQueue = { 14, 13 } -- 14 lies only behind 13
      expect(M._nextPatrolStep()).toBe("s")
      expect(M.explore.patrolQueue.head).toBe(13)
    end)
    it("a new door into the room that waits is the last one too, with the right reason", function()
      climb({ [10] = { down = 11 }, [11] = { east = 12, southeast = 22 }, [12] = { west = 11, south = 22 }, [22] = { north = 12, northwest = 11 } }, 29, 10, "d", "e", "s", "n")
      die()
      reborn(10)
      room(12)
      M._glanceStart("s")
      answer(BEES)
      room(11)
      local step, why = M._nextExploreStep()
      expect(step).toBe("se")
      expect(why).toBe("greater")
      M.explore.greaterEdges, ataxiaTemp.mnemPanicRooms = {}, { [22] = 2 } -- the same room after two panics
      expect(M._doorHeld(11, "southeast")).toBeTrue()
      step, why = M._nextExploreStep()
      expect(step).toBe("se")
      expect(why).toBe("panic")
    end)
    it("no way round: the room that waits is the last target of the patrol, and it still goes", function()
      climb({ [10] = { down = 11 }, [11] = { east = 12, south = 21 }, [12] = { west = 11 }, [21] = { north = 11 } }, 29, 10, "d", "e", "w", "s", "n")
      ataxiaTemp.mnemPanicRooms = { [12] = 2 }
      expect(M._nextPatrolStep()).toBe("s")
      M.explore.patrolQueue = { 12 }
      expect(M._nextPatrolStep()).toBe("e")
      expect(M.explore.patrolQueue.headHeld).toBeTrue()
    end)
    it("a crowd and two greater elementals behind a walked door hold the room as well, and the last step says which", function()
      local CROWD = "There are 5 meek field mice here."
      for _, prose in ipairs({ CROWD, "There are 2 greater fire elementals here." }) do
        landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
        ataxia.settings.mnemDeadlyDoor = nil
        M._cfg().swarm.leaveRate = 1000 -- nothing is deadly here: the count and the greaters alone
        look(prose)
        expect(M._lookHeldRoom(12)).toBeTrue()
        expect(M._doorHeld(13, "west")).toBeTrue()
        expect((M._nextExploreStep())).toBe("s")
        M._wallState().noExit[11] = { south = true }
        expect(tick()).toBe("stand;e")
        expect(times("only doors with greater elementals or a crowd behind them are left<reset> -- going e.")).toBe(1)
        M._cfg().swarm.leaveRate = nil
      end
    end)
    it("held through its other door, and this door's look gives nothing: the line still says that it is deadly", function()
      landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      look(BEES)
      room(13)
      M._wallState().noExit[13] = { south = true, north = true }
      M.explore.glance = nil
      MAP.rooms[13].exits.north = nil
      M.explore.patrolQueue = { 11 }
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance west")
      M._glanceResolve("no exits line within 1s")
      expect(tick()).toBe("stand;w")
      expect(times("a deadly room<reset> (244% of your health in 10 s), and no other room is free -- going w.")).toBe(1)
    end)
    it("the hold is on the room: the door on its other side waits too, and so does the patrol", function()
      landed(RING, 29, 10, "d", "e", "e", "n", "s", "s", "w", "w", "n") -- 14 is walked: no new door is left
      look(BEES)
      expect(M._lookHeldRoom(12)).toBeTrue()
      expect(M._doorHeld(13, "west")).toBeTrue()
      expect(M._doorHeld(13, "south")).toBeFalse()
      expect(tick()).toBeNil() -- the patrol looks through its door too: 12 is as near as 21, and has the lower number
      expect(sent[1]).toBe("glance south")
      answer(NOBODY)
      expect(tick()).toBe("stand;s")
    end)
    it("the patrol goes into it when it is the last room, with the shield and the card, and says so", function()
      landed({ [10] = { down = 11 }, [11] = { east = 12 }, [12] = { west = 11 } }, 29, 10, "d", "e")
      look(BEES)
      ataxiaBasher_bloodshieldQuiet = function() return true end
      local wait = true
      ataxiaBasher_ldeckBeforeDoor = function(n) cards[#cards + 1] = n return wait end
      gmcp.Char.Vitals.eq = "0"
      expect(tick()).toBeNil()
      expect(#cards).toBe(0) -- the shield first
      gmcp.Char.Vitals.eq = "1"
      expect(tick()).toBeNil()
      expect(cards[1]).toBe(3)
      wait = false
      expect(tick()).toBe("stand;e")
      expect(times("no other room is free -- going e")).toBe(1)
      expect(M.explore.hunting).toBeTrue()
      ataxiaBasher_bloodshieldQuiet, ataxiaBasher_ldeckBeforeDoor = nil, nil
    end)
    it("the patrol's door shows nobody: no such line", function()
      landed({ [10] = { down = 11 }, [11] = { east = 12 }, [12] = { west = 11 } }, 29, 10, "d", "e")
      look(NOBODY)
      expect(tick()).toBe("stand;e")
      expect(heard("are left")).toBeFalse()
    end)
  end)

  describe("the walks to a lava door, after a death", function()
    -- The ring is swept; the north of 13 leads into lava, so the walk to look into it goes to 13 first.
    local function lavaRing()
      landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      M.explore.lavaRooms = { [14] = true }
      M.explore.hunting = true
      M._lavaLookRound()
      forget()
    end
    it("they look first, and go round the room that waits", function()
      lavaRing()
      expect(tick()).toBeNil()
      expect(heard("the grid is swept; going to 13 to look into")).toBeTrue()
      expect(sent[1]).toBe("glance east")
      answer(BEES)
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance south")
      answer(NOBODY)
      expect(tick()).toBe("stand;s")
      expect(M.explore.patrolQueue).toBeNil() -- that was the walk to the lava door, not the patrol
      expect(heard("no other room is free")).toBeFalse()
    end)
    it("the way to a crossing: round the room that waits, never through lava for that, and through the room when nothing else is left", function()
      climb(RING, 29, 10, "d", "e", "e", "n", "s", "s", "w", "w", "n")
      MAP.rooms[14].exits = { south = 13, north = 15 } -- behind the lava: a room that we never entered
      M.explore.lavaRooms = { [14] = true }
      local function way() local c = M._lavaCrossFind(11, false) return c and table.concat(c.steps, " ") end
      expect(way()).toBe("e e")
      ataxiaTemp.mnemPanicRooms = { [12] = 2 }
      expect(way()).toBe("s e e n")
      M.explore.lavaRooms[22] = true
      expect(way()).toBe("e e")
    end)
    it("no way round: the other rooms first, not that room for a look into the lava", function()
      lavaRing()
      M._wallState().noExit[21] = { east = true }
      tick() answer(BEES)
      expect(tick()).toBeNil()
      expect(sent[1]).toBe("glance south") -- the patrol's nearest free room, 21
      answer(NOBODY)
      expect(tick()).toBe("stand;s")
    end)
    it("a walk to a crossing looks first, too, and has the shield and the card", function()
      lavaRing()
      local real = M._lavaCrossFind
      M._lavaCrossFind = function() return { key = "13:north", via = 13, dir = "north", steps = { "e" }, lava = 14, kind = "unswept" }, {} end
      expect(M._lavaCrossTick(false)).toBe("wait")
      expect(sent[1]).toBe("glance east")
      answer(BEES)
      local wait = true
      ataxiaBasher_ldeckBeforeDoor = function(n) cards[#cards + 1] = n return wait end
      expect(M._lavaCrossTick(false)).toBe("wait")
      expect(cards[1]).toBe(3)
      wait = false
      M._lavaCrossTick(false)
      expect(moves[#moves]).toBe("stand;e")
      expect(times("no other room is free -- going e")).toBe(1)
      ataxiaBasher_ldeckBeforeDoor, M._lavaCrossFind = nil, real
    end)
    it("no death: the walk goes as before", function()
      climb(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n")
      M.explore.lavaRooms, M.explore.hunting = { [14] = true }, true
      M._lavaLookRound()
      expect(tick()).toBe("stand;e")
      expect(sent[1]).toBeNil()
    end)
  end)

  describe("how long the hold lasts", function()
    local function heldRing() landed(RING, 29, 10, "d", "e", "e", "s", "w", "w", "n") look(BEES) end
    it("45 s; the next look at the same door holds it for twice as long", function()
      heldRing()
      clock = clock + 44
      expect(M._doorHeld(11, "east")).toBeTrue()
      clock = clock + 2
      expect(M._doorHeld(11, "east")).toBeFalse()
      look(BEES)
      clock = clock + 89
      expect(M._doorHeld(11, "east")).toBeTrue()
      clock = clock + 2
      expect(M._doorHeld(11, "east")).toBeFalse()
    end)
    it("a look through its other door that finds nobody ends it", function()
      heldRing()
      room(13)
      M._glanceStart("w")
      answer(NOBODY)
      expect(M._doorHeld(11, "east")).toBeFalse()
      expect(M._lookHeldRoom(12)).toBeFalse()
    end)
    it("a look there that gives nothing does not", function()
      heldRing()
      room(13)
      M._glanceStart("w")
      M._glanceResolve("no exits line within 1s")
      expect(M._doorHeld(11, "east")).toBeTrue()
    end)
    it("our arrival there ends it, by whichever door, with the note for the log", function()
      heldRing()
      expect(ataxiaTemp.mnemDeadlyAhead["11 east"] ~= nil).toBeTrue()
      room(13)
      M._exploreMove("w")
      arrive()
      expect(MAP.current).toBe(12)
      expect(M._lookHeldRoom(12)).toBeFalse()
      expect(M._doorHeld(11, "east")).toBeFalse()
      expect(ataxiaTemp.mnemDeadlyAhead["11 east"]).toBeNil()
    end)
    it("any arrival ends it: a tumble, a drag, a walk by hand; but the room behind us was not seen clear then", function()
      heldRing()
      ataxiaTemp.mnemSweptFrom = nil
      room(12) -- not by a step of the sweep
      M._onExploreRoom()
      expect(M._lookHeldRoom(12)).toBeFalse()
      expect(ataxiaTemp.mnemDeadlyAhead["11 east"]).toBeNil()
      expect(ataxiaTemp.mnemSweptFrom).toBeNil()
      climb(RING, 29, 10, "d", "e", "e")
      M._glanceStart("n")
      answer(BEES)
      room(11)
      room(14) -- dragged into the room behind a door that we never walked
      M._onExploreRoom()
      expect(M._doorHeld(13, "north")).toBeFalse()
      expect(ataxiaTemp.mnemDeadlyAhead["13 north"]).toBeNil()
    end)
    it("a new door that waited, then walked: the way back over it is no door that waits", function()
      climb(RING, 29, 10, "d", "e", "e")
      M._glanceStart("n")
      answer(BEES)
      expect(M._doorHeld(13, "north")).toBeTrue()
      M._exploreMove("n")
      arrive()
      expect(M._doorHeld(13, "north")).toBeFalse()
      expect(ataxiaTemp.mnemDeadlyAhead["13 north"]).toBeNil()
    end)
    it("a new ripple forgets the room that the sweep left last", function()
      heldRing()
      expect(ataxiaTemp.mnemSweptFrom ~= nil).toBeTrue()
      M.onRippleReset("test")
      expect(ataxiaTemp.mnemSweptFrom).toBeNil()
      expect(M._lookHeldRoom(12)).toBeFalse()
    end)
  end)

  describe("when it does not look", function()
    -- In room 13 of the ring with everything behind us walked; the step in question is back to the west.
    local function at13(ripple, dead) climb(RING, ripple, 10, "d", "e", "e") if dead then die() reborn(10) room(13) end end
    it("no death in this ripple: a walked door is walked as before", function()
      at13(29)
      expect(M._glanceWanted("w")).toBeFalse()
      expect(M._glanceWanted("n")).toBeTrue() -- a new door
      at13(29, true)
      expect(M._glanceWanted("w")).toBeTrue()
    end)
    it("a slain line that was the boon's save is no death", function()
      at13(29)
      die(true) -- Wrath and Righteousness: judged for 1.5 s
      expect(M._glanceWanted("w")).toBeFalse()
      S._resolveDeathHold() -- no rebirth came: the boon saved us
      expect(M._glanceWanted("w")).toBeFalse()
      at13(29)
      die(true)
      S.deathIsReal("the starburst")
      expect(M._glanceWanted("w")).toBeTrue()
    end)
    it("the next ripple, and a ripple from 50 on", function()
      at13(29, true)
      M.run.ripple = 30
      expect(M._glanceWanted("w")).toBeFalse()
      at13(49, true)
      expect(M._glanceWanted("w")).toBeTrue()
      at13(50, true)
      expect(M._glanceWanted("w")).toBeFalse()
    end)
    it("we left the tower: the next climb has the same ripple numbers", function()
      at13(29, true)
      for _, fn in ipairs(handlers["mnemosyne left"]) do pcall(fn) end
      expect(M._glanceWanted("w")).toBeFalse()
    end)
    it("`mnem explore deadlydoor off` and `mnem explore glance off`", function()
      at13(29, true)
      M.command("explore deadlydoor off")
      expect(M._glanceWanted("w")).toBeFalse()
      M.command("explore deadlydoor on")
      expect(heard("after a death of yours the sweep looks through the doors that it walked before, too")).toBeTrue()
      expect(M._glanceWanted("w")).toBeTrue()
      M._cfg().swarm.leaveRate = 0 -- the answer then says OFF, and so it is
      M.command("explore deadlydoor")
      expect(heard("your setting `swarm.leaveRate` is 0.")).toBeTrue()
      expect(M._glanceWanted("w")).toBeFalse()
      M._cfg().swarm.leaveRate = nil
      ataxia.settings.reporting.glance = false
      expect(M._glanceWanted("w")).toBeFalse()
    end)
    it("the room that the sweep left less than 10 s ago", function()
      at13(29, true)
      M._exploreMove("w")
      arrive()
      expect(M._glanceWanted("e")).toBeFalse() -- back to 13
      expect(M._glanceWanted("w")).toBeTrue() -- on to 11
      clock = clock + 10
      expect(M._glanceWanted("e")).toBeTrue()
    end)
    it("a look that gave nothing: we go, and a new look comes after 10 s", function()
      landed(GRID, 29, 70443, "d", "w", "w", "nw")
      tick()
      M._glanceResolve("no exits line within 1s")
      expect(M._glanceWanted("w")).toBeFalse()
      expect(tick()).toBe("stand;w")
      M.explore.moving = false
      clock = clock + 10
      expect(M._glanceWanted("w")).toBeTrue()
    end)
    it("never up or down but the walked way down", function()
      at13(29, true)
      room(10)
      expect(M._glanceWanted("d")).toBeTrue()
      room(11)
      MAP.rooms[11].edges.up = 10
      expect(M._glanceWanted("u")).toBeFalse()
      climb(GRID, 30, 70443) -- a new ripple: its way down is new ground
      ataxiaTemp.mnemDiedRipple = 30
      expect(M._glanceWanted("d")).toBeFalse()
    end)
    it("the patrol without a death asks for no look, no shield and no card", function()
      climb({ [10] = { down = 11 }, [11] = { east = 12 }, [12] = { west = 11 } }, 29, 10, "d", "e")
      ataxiaBasher_ldeckBeforeDoor = function(n) cards[#cards + 1] = n return true end
      expect(tick()).toBe("stand;w")
      expect(sent[1]).toBeNil()
      expect(#cards).toBe(0)
      ataxiaBasher_ldeckBeforeDoor = nil
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
