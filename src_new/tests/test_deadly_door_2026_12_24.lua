-- test_deadly_door_2026_12_24.lua -- a door whose glance shows a deadly room waits for the other rooms (mnemosyne/008 M._deadlyAhead).
-- OURS, the wades of 2026-12-21 to 24: below ripple 50 eight entered doors showed 145% of our health in 10 s or more, and three killed us within 17 s. The prose
-- and the maximum health are from our raw records of those doors (2026-12-23_114415_Runewarden.log at 12:37 and 12:45, 2026-12-23_125429_Serpent.log at 13:43, in
-- %LOCALAPPDATA%/LEVI/wades-raw, outside git). REAL code: the glance, the record of the blows (020, 021), the sweep and the swarm's own line.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local clock, said, timers, rows = 90000, {}, {}, {}
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return clock end
send = function() end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_saveSettings = function() end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
local handlers = {}
registerAnonymousEventHandler = function(e, fn) handlers[e] = handlers[e] or {} table.insert(handlers[e], fn) return 1 end
killAnonymousEventHandler = function() return true end
ataxiaBasher_isOwnDenizen = function() return false end
ataxiaBasher_isMount, ataxiaBasher_safeHpp, ataxiaBasher_isGiftGiver, ataxiaBasher_bloodshieldQuiet, ataxiaBasher_ldeckBeforeDoor = nil, nil, nil, nil, nil
gmcp = { Room = { Info = { num = 100, details = {} } }, Char = { Status = { class = "Serpent" }, Vitals = { hp = 13803, maxhp = 13803, bal = "1", eq = "1" }, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = { hpp = 100, hp = 13803, maxhp = 13803, mp = 90, maxmp = 100, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, autoLearn = true, targetList = {} }
ataxiaTemp = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local BEES = "The sun shines brightly overhead. There are 2 giant honey bee here."
local MAGES = "There are 2 wizened imp mages here. There are 2 savage hellcats here."
local PYTHONS = "There are 2 massive swamp pythons here. Fungal spores permeate the air surrounding a large toad settled in the muck."

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/020_Denizen_Blows_Data.lua", "basher/021_Denizen_Blows.lua", "mnemosyne/005_Ripple_Map.lua",
                       "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/023_After_Death.lua", "mnemosyne/003_Commands.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local MAP, S = M.map, M.swarm
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M.run = M.run or {}
  local cfg = { swarm = { enabled = true } }
  M._cfg = function() return cfg end
  local function heard(part) return table.concat(said, "\n"):find(part, 1, true) ~= nil end
  local function note(num, dir) local t = ataxiaTemp.mnemDeadlyAhead return t and t[num .. " " .. dir] end
  local function row(act) for _, r in ipairs(rows) do if r.act == act then return r.why end end return nil end

  -- Room 100 with a door north (the prose behind it) and, with `other`, one east.
  local function look(prose, ripple, max, other)
    ataxiaTemp, said, rows, timers = {}, {}, {}, {}
    ataxia.denizensHere = {}
    M.run.ripple = ripple
    gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = max, max
    gmcp.Room.Info.num = 100
    MAP.reset()
    MAP.onRoom(100, "A quiet hall.", other and { north = 101, east = 102 } or { north = 101 }, nil)
    M.explore.on, M.explore.moving, M.explore.tacticalMove, M.explore.glance, M.explore.greaterEdges, M.explore.failed = true, false, false, nil, {}, {}
    M._glanceStart("n")
    MAP.onGlance("north")
    for _, r in ipairs({ "Glancing to the north, you see:", "Amber-coated Yggdrasil.", prose }) do M.onGlanceLine(r) end
    M._onGlanceExits("north", { south = true })
  end

  describe("the names in a glance", function()
    local function kinds(...) local k, un = M._kindsInGlance({ ... }) return table.concat(k, "|"), un end
    it("a group in every plural that our records hold, and in the game's own singular", function()
      expect((kinds("There are 2 giant honey bee here."))).toBe("giant honey bee|giant honey bee")
      expect((kinds("There are 2 savage hellcats here."))).toBe("savage hellcat|savage hellcat")
      expect((kinds("There are 2 Arcadian sentries here."))).toBe("arcadian sentry|arcadian sentry")
      expect((kinds("There are 2 Buckawn swordsmen here."))).toBe("buckawn swordsman|buckawn swordsman")
      expect((kinds("There are 2 robed dwarves here."))).toBe("robed dwarf|robed dwarf")
      expect((kinds("There are 2 aristocratic vampiresses here."))).toBe("aristocratic vampiress|aristocratic vampiress")
      expect((kinds("There are 2 royal guards of Zanzibaar here."))).toBe("royal guard of zanzibaar|royal guard of zanzibaar")
      expect((kinds("There are 2 tumbaga malagmae here."))).toBe("tumbaga malagma|tumbaga malagma")
    end)
    it("a single one by its name inside the sentence, whole words only", function()
      expect((kinds("The metallic form of a leukaurum malagma looms in the tunnel."))).toBe("leukaurum malagma")
      local k, un = kinds("Clad in shadows, a mutated horkval drones with anxious, feral energy.")
      expect(k).toBe("")
      expect(un).toBe(1)
    end)
    it("the longest name wins, a new record is read anew, and what has no name is counted", function()
      local data = ataxiaMobs.data
      kinds("A savage hellcat is here.") -- the list of the old record is made
      ataxiaMobs.data = { ["blue gnu"] = data["giant honey bee"], ["zealous blue gnu"] = data["giant honey bee"], ["ant"] = data["giant honey bee"] }
      expect((kinds("A zealous blue gnu grazes here."))).toBe("zealous blue gnu")
      expect(select(2, kinds("A merchant waits here."))).toBe(1) -- "ant" ends a word
      expect(select(2, kinds("An antler hangs here."))).toBe(1) -- "ant" begins one
      expect((kinds("A merchant feeds an ant here."))).toBe("ant") -- the second place in the sentence
      ataxiaMobs.data = data
      local _, un = kinds("A mysterious entity abides.", "There are 4 cats wearing a hat here.")
      expect(un).toBe(5)
    end)
    it("no record loaded: nothing is said", function()
      local data = ataxiaMobs.data
      ataxiaMobs.data = nil
      expect((kinds("There are 2 savage hellcats here."))).toBe("")
      ataxiaMobs.data = data
    end)
  end)

  describe("the sum of a room", function()
    it("is the swarm's own for known denizens, and the line is the swarm's own line", function()
      look(BEES, 29, 13803)
      local bees = { "giant honey bee", "giant honey bee" }
      expect(math.abs(M._roomSum(bees, 0) - S._knownRate(bees) * 10) < 0.001).toBeTrue()
      -- The two rules answer the same on both sides of the line, at the default and at a player's own leaveRate.
      for _, rate in ipairs({ false, 5, 20 }) do
        S._cfg().leaveRate = rate or nil
        local at = M._roomSum(bees, 0) * 13803 / M._deadlyLine() -- the maximum health at which the bees deal exactly the line
        gmcp.Char.Vitals.maxhp = math.floor(at) - 5
        expect(M._roomSum(bees, 0) >= M._deadlyLine()).toBeTrue()
        expect((S._knownDeadly(bees))).toBeTrue()
        gmcp.Char.Vitals.maxhp = math.ceil(at) + 5
        expect(M._roomSum(bees, 0) >= M._deadlyLine()).toBeFalse()
        expect((S._knownDeadly(bees))).toBeFalse()
        gmcp.Char.Vitals.maxhp = 13803
      end
      S._cfg().leaveRate = nil
    end)
    it("one without a name, or with no row, counts as the usual denizen of this ripple", function()
      look(BEES, 19, 11390)
      local one = M._roomSum({}, 1)
      expect(one > 30 and one < 45).toBeTrue()
      expect(math.abs(M._roomSum({ "a thing nobody measured" }, 0) - one) < 0.001).toBeTrue()
      M.run.ripple = 1
      expect(M._roomSum({}, 1) < one).toBeTrue() -- weaker at ripple 1: the usual blow is measured at levels +200
    end)
    it("what this player's armour and resistances let through counts for one without a name too", function()
      look(BEES, 29, 13803)
      local one, bees = M._roomSum({}, 1), M._roomSum({ "giant honey bee" }, 0)
      local real = ataxiaMobs.factor
      ataxiaMobs.factor = function(g) if not g then return 1, 12 end return g == "physical" and 0.4 or 0.6, 12 end
      expect(math.abs(M._roomSum({}, 1) - one * 0.5) < 0.001).toBeTrue()
      expect(M._roomSum({ "giant honey bee" }, 0) < bees).toBeTrue()
      ataxiaMobs.factor = real
    end)
    it("no maximum health: no answer", function()
      look(BEES, 29, 13803)
      gmcp.Char.Vitals.maxhp, ataxia.vitals.maxhp = 0, 0
      expect(M._roomSum({ "giant honey bee" }, 0)).toBeNil()
      ataxia.vitals.maxhp = 13803
    end)
  end)

  describe("the three deadly doors of 2026-12-23 wait for the other rooms", function()
    for _, d in ipairs({ { "12:37", BEES, 29, 13803, 163 }, { "12:45", MAGES, 30, 13803, 227 }, { "13:43", PYTHONS, 19, 11390, 160 } }) do
      it(d[1] .. ", ripple " .. d[3] .. ": " .. d[5] .. "%", function()
        look(d[2], d[3], d[4], true)
        expect(M._doorHeld(100, "north")).toBeTrue()
        expect((M._nextExploreStep())).toBe("e")
        expect(heard("a deadly room<reset> -- " .. d[5] .. "% of your health in 10 s")).toBeTrue()
        expect(row("hold"):find("the door n of room 100 shows " .. d[5] .. "%", 1, true) ~= nil).toBeTrue()
        -- 45 s later the door is free for a new look
        clock = clock + 46
        expect(M._doorHeld(100, "north")).toBeFalse()
        expect(M._glanceWanted("n")).toBeTrue()
      end)
    end
    it("a room under the line does not wait, and a mild look takes the old hold away", function()
      look(BEES, 29, 13803, true)
      expect(M._doorHeld(100, "north")).toBeTrue()
      expect(note(100, "north") ~= nil).toBeTrue()
      clock = clock + 50
      M.explore.glance = nil
      M._glanceStart("n"); MAP.onGlance("north")
      for _, r in ipairs({ "Glancing to the north, you see:", "Amber-coated Yggdrasil.", "There are 2 savage hellcats here." }) do M.onGlanceLine(r) end
      gmcp.Char.Vitals.maxhp = 40000
      M._onGlanceExits("north", { south = true })
      expect(M._doorHeld(100, "north")).toBeFalse()
      expect(note(100, "north")).toBeNil()
      expect(M._greaterRec(100, "north")).toBeNil()
      -- The log keeps what waiting did.
      expect(row("deadly door"):find("the door n of room 100 showed 163%% of our health in 10 s, and %d+%% now, 50 s after the first look: under the line of 145%%") ~= nil).toBeTrue()
    end)
    it("a look that gives nothing frees the door and keeps the note; the log counts from the first look", function()
      look(BEES, 29, 13803, true)
      local function again(prose)
        M.explore.glance = nil
        M._glanceStart("n")
        if not prose then return M._glanceResolve("no answer in 1 s") end
        MAP.onGlance("north")
        for _, r in ipairs({ "Glancing to the north, you see:", "Amber-coated Yggdrasil.", prose }) do M.onGlanceLine(r) end
        M._onGlanceExits("north", { south = true })
      end
      clock = clock + 50; again(nil)
      expect(M._doorHeld(100, "north")).toBeFalse()
      expect(note(100, "north").sum).toBe(163)
      clock = clock + 10; again(BEES)
      expect(M._doorHeld(100, "north")).toBeTrue()
      clock = clock + 100; again("The sun shines brightly overhead.")
      expect(row("deadly door"):find("163% of our health in 10 s, and 0% now, 160 s after the first look", 1, true) ~= nil).toBeTrue()
    end)
    it("from ripple 50 on it goes in as before; 49 waits", function()
      look(MAGES, 49, 13803, true); expect(M._doorHeld(100, "north")).toBeTrue()
      look(MAGES, 50, 13803, true); expect(M._doorHeld(100, "north")).toBeFalse()
      expect(heard("a deadly room")).toBeFalse()
      expect(note(100, "north") ~= nil).toBeTrue() -- the row of the log is written there too
    end)
    it("lava behind the door keeps its own rule", function()
      look("There is nothing here.", 30, 13803, true)
      M.explore.glance, M.explore.greaterEdges = nil, {}
      M._glanceStart("n"); MAP.onGlance("north")
      for _, r in ipairs({ "Glancing to the north, you see:", "Belching lake of fire.", MAGES }) do M.onGlanceLine(r) end
      M.onLavaSeen()
      M._onGlanceExits("north", { south = true })
      expect(M._greaterRec(100, "north")).toBeNil()
    end)
    it("a crowd that is deadly too says the deadly room", function()
      look("There are 5 savage hellcats here.", 30, 13803, true)
      expect(M._greaterRec(100, "north").deadly ~= nil).toBeTrue()
      expect(heard("a crowd of")).toBeFalse()
      look("There are 5 savage hellcats here.", 30, 200000, true) -- not deadly for that much health: the count holds it
      expect(M._greaterRec(100, "north").crowd).toBeTrue()
    end)
  end)

  describe("the switch", function()
    it("mnem explore deadlydoor off: the door does not wait; on: it does; a save without the setting is on", function()
      ataxia.settings.mnemDeadlyDoor = nil
      expect(M._deadlyDoorOn()).toBeTrue()
      M.command("explore deadlydoor off")
      expect(ataxia.settings.mnemDeadlyDoor).toBe(false)
      expect(heard("OFF")).toBeTrue()
      look(MAGES, 30, 13803, true)
      expect(M._doorHeld(100, "north")).toBeFalse()
      expect(note(100, "north") ~= nil).toBeTrue()
      said = {}
      M.command("explore deadlydoor") -- a bare word only asks
      expect(ataxia.settings.mnemDeadlyDoor).toBe(false)
      expect(heard("the sweep takes it like any other room")).toBeTrue()
      M.command("explore deadlydoor ON")
      expect(ataxia.settings.mnemDeadlyDoor).toBe(true)
      expect(heard("deal 145% of your health in 10 s")).toBeTrue()
      M.command("explore deadlydoor maybe")
      expect(ataxia.settings.mnemDeadlyDoor).toBe(true)
      expect(heard("Usage: mnem explore deadlydoor [on|off]")).toBeTrue()
      look(MAGES, 30, 13803, true)
      expect(M._doorHeld(100, "north")).toBeTrue()
    end)
    it("the swarm's leaveRate 0 switches it off too", function()
      S._cfg().leaveRate = 0
      look(MAGES, 30, 13803, true)
      expect(M._doorHeld(100, "north")).toBeFalse()
      expect(note(100, "north")).toBeNil()
      M.command("explore deadlydoor")
      expect(heard("your setting `swarm.leaveRate` is 0")).toBeTrue()
      S._cfg().leaveRate = nil
    end)
    it("switched off while a door waits: the door is free at once; a crowd's door still waits", function()
      look(MAGES, 30, 13803, true)
      M.explore.greaterEdges[100].east = { n = 6, crowd = true, at = clock }
      M.command("explore deadlydoor off")
      expect(M._doorHeld(100, "north")).toBeFalse()
      expect(M._doorHeld(100, "east")).toBeTrue()
      ataxia.settings.mnemDeadlyDoor = nil
    end)
    it("it says so when there is no look through the door", function()
      look(MAGES, 30, 13803, true)
      ataxia.settings.reporting.glance = false
      M.command("explore deadlydoor")
      expect(heard("ON, but not now<reset> -- it needs the look through the door, and the glance is switched off")).toBeTrue()
      ataxia.settings.reporting.glance = nil
    end)
  end)

  describe("the last door, and what the room did", function()
    local moves, realQueue, realHold, realRef, realDen, realFresh
    local function enter(dir) -- `dir`: a step of our own choice; without it the sweep chooses
      moves = {}
      realQueue, realHold, realRef, realDen, realFresh = M._queueMove, M._engageHold, M._navRefusal, M._roomHasDenizens, M._listFreshHere
      M._queueMove = function(c) moves[#moves + 1] = table.concat(c, ";") return true end
      M._engageHold, M._navRefusal, M._roomHasDenizens = function() end, function() end, function() return false end
      if dir then M._exploreMove(dir) else M._exploreTick() end
    end
    local function restore() M._queueMove, M._engageHold, M._navRefusal, M._roomHasDenizens, M._listFreshHere = realQueue, realHold, realRef, realDen, realFresh end
    local function arrive(names)
      ataxia.denizensHere = names
      gmcp.Room.Info = { num = 101, details = {} }
      MAP.onRoom(101, "Amber-coated Yggdrasil.", { south = 100 }, nil)
      M._listFreshHere = function() return true end
      M._onExploreRoom()
    end
    local function logTimer() for _, t in ipairs(timers) do if t.t == 10 and not t.dead then return t end end end

    it("nothing else left: we go in at once, and it says so", function()
      look(BEES, 29, 13803)
      enter()
      expect(moves[1]).toBe("stand;n")
      expect(heard("no other room is free -- going n")).toBeTrue()
      expect(row("step n"):find("163% of our health in 10 s by the glance 0 s ago (first look: 163%, 0 s ago): no other room is free", 1, true) ~= nil).toBeTrue()
      restore()
    end)
    it("a look that gave nothing after the wait: the log says that the wait is over", function()
      look(BEES, 29, 13803)
      clock = clock + 46
      enter("n")
      expect(row("step n"):find("by the glance 46 s ago (first look: 163%, 46 s ago): its wait is over", 1, true) ~= nil).toBeTrue()
      restore()
    end)
    it("a step that was lost and sent again is the same entry: both looks and the row of the room stay", function()
      look(BEES, 29, 13803)
      enter()
      M.explore.moving = false -- the queue lost it, and the tick decides again (M._stepPoll)
      clock, rows = clock + 3, {}
      M._exploreTick()
      expect(moves[2]).toBe("stand;n")
      expect(row("step n"):find("first look: 163%, 3 s ago", 1, true) ~= nil).toBeTrue()
      arrive({ [1] = "a giant honey bee" })
      expect(logTimer() ~= nil).toBeTrue()
      restore()
    end)
    it("a look at another door and a second look at this one keep the first look for the log", function()
      look(BEES, 29, 13803, true)
      local function again(dir, prose)
        M.explore.glance = nil
        M._glanceStart(dir == "north" and "n" or "e"); MAP.onGlance(dir)
        for _, r in ipairs({ "Glancing to the " .. dir .. ", you see:", "Amber-coated Yggdrasil.", prose }) do M.onGlanceLine(r) end
        M._onGlanceExits(dir, { west = true })
      end
      clock = clock + 5
      again("east", "The sun shines brightly overhead.")
      expect(note(100, "north").sum).toBe(163)
      clock = clock + 45
      again("north", MAGES)
      clock = clock + 7
      M._deadlyStep("n")
      expect(row("step n"):find("a deadly room, %d+%% of our health in 10 s by the glance 7 s ago %(first look: 163%%, 57 s ago%)") ~= nil).toBeTrue()
    end)
    it("ten seconds after the arrival one row holds the glance, the room and the loss", function()
      look(BEES, 29, 13803)
      enter()
      arrive({ [1] = "a giant honey bee", [2] = "a giant honey bee", [3] = "a savage hellcat" })
      local at = clock
      ataxiaTemp.mnemRoomHits = { { t = at - 3, amount = 9000, room = 100 }, { t = at + 1, amount = 6000, room = 101 }, { t = at + 9, amount = 903, room = 100 }, { t = at + 11, amount = 5000, room = 101 } }
      expect(row("deadly room")).toBeNil()
      local t = logTimer()
      expect(t ~= nil).toBeTrue()
      clock = at + 10
      t.fn()
      local why = row("deadly room")
      expect(why:find("the glance said 163%", 1, true) ~= nil).toBeTrue()
      expect(why:find("(2 there, 0 without a name)", 1, true) ~= nil).toBeTrue()
      expect(why:find("% (3 there)", 1, true) ~= nil).toBeTrue()
      expect(why:find("room 101: ", 1, true)).toBe(1)
      expect(why:find("we lost 50% in the first 10 s (2 hits), and we still stand in it", 1, true) ~= nil).toBeTrue()
      restore()
    end)
    -- The real record of a death (023) and the real hold of Wrath and Righteousness (009).
    local function slain(boon) -- the slain line, as genrunning/001 ataxiaBasher_onDeath handles it
      mnemWrathRighteousness = boon
      ataxia_deathSignal()
      if not S.deathHold("basher", function() ataxia_deathWasHeld() ataxia_deathConfirmed() end) then ataxia_deathConfirmed() end
    end
    local function afterDeath(before, after)
      look(BEES, 29, 13803)
      S._rfAt = nil
      if before then before() end
      enter()
      arrive({ [1] = "a giant honey bee" })
      local t = logTimer()
      clock = clock + 3
      if after then after() end
      clock = clock + 7
      t.fn()
      mnemWrathRighteousness = nil
      restore()
      return row("deadly room"):match("and ([^,]+)$")
    end
    it("it killed us: the row says so, wherever the rebirth is, also when that death ended the wade", function()
      expect(afterDeath(nil, function() slain() MAP.current = 7 end)).toBe("it killed us")
      expect(afterDeath(nil, function()
        slain()
        for _, fn in ipairs(handlers["mnemosyne left"]) do pcall(fn) end
        expect(ataxiaTemp.deathSignal).toBeNil() -- 023 forgets the signal there
      end)).toBe("it killed us")
    end)
    it("an older death does not count, and neither does a slain line that was the boon's save", function()
      expect(afterDeath(function() clock = clock - 30 slain() clock = clock + 30 end)).toBe("we still stand in it")
      expect(afterDeath(nil, function() slain(true) S._resolveDeathHold() end)).toBe("we still stand in it")
      expect(ataxiaTemp.deathSignal ~= nil).toBeTrue() -- the signal alone says nothing
      expect(afterDeath(nil, function() slain(true) S.deathIsReal("the starburst") end)).toBe("it killed us")
      expect(afterDeath(nil, function() slain(true) end)).toBe("a slain line is not judged yet")
      ataxiaTemp.rfDeathHold = nil
    end)
    -- As the client does it: the captured step goes to MAP.onRoom, and both rooms name each other by number (7,048 of 7,048 moves of our raw records).
    it("dragged through the other door before the step ran: that room gets no row, and the note waits for the real entry", function()
      look(BEES, 29, 13803, true)
      enter("n")
      MAP._captureSend("setalias lvmove stand/n")
      expect(MAP.normDir(MAP._lastMoveDir)).toBe("north")
      gmcp.Room.Info = { num = 102, details = {} }
      MAP.onRoom(102, "A far hall.", { west = 100 }, MAP._lastMoveDir)
      M._listFreshHere = function() return true end
      M._onExploreRoom()
      expect(MAP.rooms[100].edges.east).toBe(102)
      expect(logTimer()).toBeNil()
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil()
      expect(note(100, "north") ~= nil).toBeTrue()
      restore()
    end)
    it("we left it before the ten seconds: the row says so", function()
      look(BEES, 29, 13803)
      enter()
      arrive({ [1] = "a giant honey bee" })
      MAP.current = 100
      logTimer().fn()
      expect(row("deadly room"):find("we left it", 1, true) ~= nil).toBeTrue()
      restore()
    end)
    it("the room's list came late: the row says so, and guesses nothing", function()
      look(BEES, 29, 13803)
      enter()
      ataxia.denizensHere = { [1] = "a giant honey bee" } -- the list of the room we left
      gmcp.Room.Info = { num = 101, details = {} }
      MAP.onRoom(101, "Amber-coated Yggdrasil.", { south = 100 }, nil)
      M._listFreshHere = function() return false end
      M._onExploreRoom()
      logTimer().fn()
      expect(row("deadly room"):find("the room's list came late", 1, true) ~= nil).toBeTrue()
      restore()
    end)
    it("only the step through that door counts, once", function()
      look(BEES, 29, 13803, true)
      M._deadlyStep("e")
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil() -- another door
      MAP.current = 102
      M._deadlyStep("n")
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil() -- the same direction out of another room
      MAP.current = 100
      M._deadlyStep("n")
      expect(ataxiaTemp.mnemDeadlyIn ~= nil).toBeTrue()
      MAP.onRoom(101, "Amber-coated Yggdrasil.", { south = 100 }, "north")
      MAP.onRoom(100, "A quiet hall.", { north = 101, east = 102 }, "south")
      M._deadlyStep("n")
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil() -- the second time that room is no unknown one
    end)
    it("a step that failed and a look afterwards are no arrival", function()
      look(BEES, 29, 13803)
      enter()
      M.explore.moving = false -- the server refused it
      M._listFreshHere = function() return true end
      gmcp.Room.Info = { num = 100, details = {} }
      M._onExploreRoom()
      expect(logTimer()).toBeNil()
      restore()
    end)
    it("a mild room writes nothing, and neither does an arrival after another step", function()
      look("There are 2 savage hellcats here.", 5, 60000)
      enter()
      arrive({ [1] = "a savage hellcat" })
      expect(logTimer()).toBeNil()
      restore()
      look(BEES, 29, 13803, true) -- the door north is deadly, the step goes east
      enter()
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil()
      restore()
    end)
    it("from ripple 50 on, and with the switch off, the row gives that reason", function()
      look(MAGES, 60, 13803)
      enter()
      expect(row("step n"):find("no wait from ripple 50 on", 1, true) ~= nil).toBeTrue()
      restore()
      ataxia.settings.mnemDeadlyDoor = false
      look(MAGES, 30, 13803)
      enter()
      expect(row("step n"):find("the wait is switched off", 1, true) ~= nil).toBeTrue()
      restore()
      ataxia.settings.mnemDeadlyDoor = nil
    end)
    it("a new ripple forgets the look, for a room number comes back", function()
      look(BEES, 29, 13803)
      expect(note(100, "north") ~= nil).toBeTrue()
      ataxiaTemp.mnemDeadlyIn = note(100, "north")
      M.onRippleReset("a new ripple")
      expect(ataxiaTemp.mnemDeadlyAhead).toBeNil()
      expect(ataxiaTemp.mnemDeadlyIn).toBeNil()
    end)
    it("mnem explore status names the door and its sum", function()
      look(BEES, 29, 13803, true)
      expect(M._greaterLine():find("100 n (2, deadly 163%, 45s)", 1, true) ~= nil).toBeTrue()
      clock = clock + 50
      M.explore.glance = nil
      M._glanceStart("n"); MAP.onGlance("north")
      for _, r in ipairs({ "Glancing to the north, you see:", "Amber-coated Yggdrasil.", BEES }) do M.onGlanceLine(r) end
      M._onGlanceExits("north", { south = true })
      clock = clock + 50
      expect(M._greaterLine():find("100 n (2, deadly 163%, 40s)", 1, true) ~= nil).toBeTrue() -- the second hold is 90 s
    end)
    it("a second hold lasts 90 s, and its look is old after 45: a new look before we go in, and a refused exit may use the door", function()
      look("There are 2 greater fire elementals here.", 60, 200000)
      M.explore.greaterEdges[100].north.wait = 90
      clock = clock + 40
      expect(M._glanceWanted("n")).toBeFalse()
      expect(select(2, M._realExitOut(100, "south"))).toBe("held")
      clock = clock + 10
      expect(M._doorHeld(100, "north")).toBeTrue()
      expect(M._glanceWanted("n")).toBeTrue()
      expect((M._realExitOut(100, "south"))).toBe("n")
    end)
  end)

  -- The review of 2026-12-24: two held doors, and more than 45 s to walk from the one to the other. The first hold had then always run out.
  describe("the sweep does not go to and fro between held doors", function()
    -- A corridor of rooms 1 to `len`, each `secs` long to walk, with a full room (900, 901) at each end. The grid of a ripple is four rooms wide.
    local function sweep(len, secs, prose, steps, max)
      look("The sun shines brightly overhead.", 30, max)
      MAP.reset()
      M.explore.glance, M.explore.greaterEdges = nil, {}
      local exits, into = {}, { [900] = { east = 1 }, [901] = { west = len } }
      for i = 1, len do exits[i] = { west = i > 1 and i - 1 or 900, east = i < len and i + 1 or 901 } end
      local function go(num) MAP.onRoom(num, "Hall " .. num, exits[num] or into[num], nil) end
      local at, looks, entered, kinds = 1, 0, {}, {}
      go(1)
      for i = 1, steps do
        local d = M._nextExploreStep()
        if not d then break end
        local long = d == "e" and "east" or "west"
        local to = (exits[at] or into[at])[long]
        if M._glanceWanted(d) then
          M._glanceStart(d); MAP.onGlance(long)
          for _, r in ipairs({ "Glancing to the " .. long .. ", you see:", "Hall.", to >= 900 and prose or "The sun shines brightly overhead." }) do M.onGlanceLine(r) end
          M._onGlanceExits(long, { west = true })
          looks, clock = looks + 1, clock + 1
          local rec = M._greaterRec(at, long)
          if rec then kinds[rec.deadly and "deadly" or rec.crowd and "crowd" or "greater"] = true end
        else
          at, clock = to, clock + secs
          go(to)
          if to >= 900 then entered[#entered + 1] = to end
        end
      end
      return #entered, looks, kinds
    end
    for _, w in ipairs({ { "deadly rooms", MAGES, 13803, "deadly" }, { "crowds", "There are 6 tiny gnats here.", 200000, "crowd" },
                         { "greater elementals", "There are 2 greater fire elementals here.", 200000, "greater" } }) do
      it(w[1] .. ": both rooms are entered, with a slow walk too", function()
        for _, secs in ipairs({ 1, 25, 50, 100 }) do
          local n, looks, kinds = sweep(2, secs, w[2], 200, w[3])
          expect(kinds[w[4]] == true and next(kinds, next(kinds)) == nil).toBeTrue() -- held by this rule and by no other
          expect(n).toBe(2)
          expect(looks < 25).toBeTrue()
        end
      end)
    end
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
