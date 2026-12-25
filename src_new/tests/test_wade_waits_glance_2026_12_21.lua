-- test_wade_waits_glance_2026_12_21.lua -- v4.7.785, three asks of the maintainer (2026-12-21):
--   "Do not target Ironbeard in the wades. He is only there to give us gifts" (update_stuff/003);
--   "the system waits for X but doesnt check for X that often" (008 M._holdWait, M._holdOnVitals);
--   "we need to glance so we understand what we are walking into" (008 M._denizensInGlance, M.denizensAhead).
-- The REAL scripts run; only the world (vitals, sends, timers) is stubbed. The prose is from our raw wade log of that day.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local clock, sent, said, timers, handlers = 90000, {}, {}, {}, {}
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function() end
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
registerAnonymousEventHandler = function(ev, fn) handlers[#handlers + 1] = { ev = ev, fn = fn }; return #handlers end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].dead = true end return true end
ataxiaBasher_invalidateStormhammer = function() end
ataxiaBasher_isMount, ataxiaBasher_profanedForget, ataxiaBasher_areaKey, ataxiaBasher_safeHpp = nil, nil, function() return "" end, nil
ataxiaBasher_isOwnDenizen = function() return false end
item_Pickup, waterGuards, atempDenizens = {}, {}, {}
gmcp = { Room = { Info = { num = 100, details = {} } }, Char = { Vitals = { hp = 1, maxhp = 1, bal = "1", eq = "1" }, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = { hpp = 80, hp = 80, maxhp = 100, mp = 90, maxmp = 100, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, autoLearn = true, targetList = {} }
ataxiaTemp = {}
mnemHaemophiliac = false

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local IRON = "Ironbeard, the Magnanimous"

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                       "update_stuff/003_ataxia_RoomContents_Update.lua" }) do dofile(SCR .. p) end
  local M = ataxia.mnemosyne
  local MAP = M.map
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M.run = M.run or {}

  local function roomList(...)
    local items = {}
    for i, name in ipairs({ ... }) do items[i] = { id = tostring(200 + i), name = name, attrib = "m", icon = "humanoid" } end
    gmcp.Char.Items.List = { location = "room", items = items }
    ataxia_RoomContents_Update("gmcp.Char.Items.List")
  end
  local function add(name)
    gmcp.Char.Items.Add = { location = "room", item = { id = "900", name = name, attrib = "m", icon = "humanoid" } }
    ataxia_RoomContents_Update("gmcp.Char.Items.Add")
  end
  local function names()
    local t = {}
    for _, n in pairs(ataxia.denizensHere) do t[#t + 1] = n end
    table.sort(t)
    return table.concat(t, "|")
  end

  describe("Ironbeard gives gifts in a wade", function()
    local function start(boss)
      ataxiaBasher.inMnemosyne, ataxiaBasher.targetList, M.run.boss = true, {}, boss
      ataxiaTemp.mnemWavesRipple = boss == nil or nil -- the objective "defeat N waves" was read
      ataxia.denizensHere = {}
    end
    it("he is no denizen when he stands in the room, and is not learned", function()
      start(nil)
      roomList(IRON, "a rat")
      expect(names()).toBe("a rat")
      expect(table.contains(ataxiaBasher.targetList[""], IRON)).toBeFalse()
      expect(table.contains(ataxiaBasher.targetList[""], "a rat")).toBeTrue()
    end)
    it("nor when he walks in", function()
      start(nil)
      roomList("a rat")
      add(IRON)
      expect(names()).toBe("a rat")
    end)
    it("no objective read yet (a restart in his own ripple): he may be the boss, so he is a target", function()
      start(nil); ataxiaTemp.mnemWavesRipple = nil
      roomList(IRON)
      expect(names()).toBe(IRON)
    end)
    it("another boss in the ripple changes nothing", function()
      start("Seasone the Industrious")
      roomList(IRON)
      expect(names()).toBe("")
    end)
    it("the ripple whose objective is to defeat him: he is the target", function()
      start(IRON)
      roomList(IRON)
      expect(names()).toBe(IRON)
      ataxia.denizensHere = {}
      add(IRON)
      expect(names()).toBe(IRON)
    end)
    it("outside the wades nothing changes", function()
      start(nil)
      ataxiaBasher.inMnemosyne = false
      roomList(IRON)
      expect(names()).toBe(IRON)
      ataxiaBasher.inMnemosyne = true
    end)
    -- OURS, 2026-12-23 16:13:44: 0.5 s after his gift our lightwall burned him too, and he struck us for 18 s (basher/001 ataxiaBasher_areaHeld).
    it("his id is noted while he stands here as a guest, and not in the ripple where he is the boss", function()
      local function remove(id)
        gmcp.Char.Items.Remove = { location = "room", item = { id = id, name = IRON, attrib = "m", icon = "humanoid" } }
        ataxia_RoomContents_Update("gmcp.Char.Items.Remove")
      end
      start(nil); ataxiaTemp.giftGiver = nil
      roomList("a rat"); expect(ataxiaTemp.giftGiver).toBeNil()
      add(IRON); expect(ataxiaTemp.giftGiver).toBe(900)
      remove("201"); expect(ataxiaTemp.giftGiver).toBe(900) -- somebody else goes
      remove("900"); expect(ataxiaTemp.giftGiver).toBeNil() -- "fades to nothingness", 20 s after he came
      roomList(IRON, "a rat"); expect(ataxiaTemp.giftGiver).toBe(201)
      roomList("a rat"); expect(ataxiaTemp.giftGiver).toBeNil() -- the next room
      start(IRON)
      roomList(IRON); expect(ataxiaTemp.giftGiver).toBeNil()
      add(IRON); expect(ataxiaTemp.giftGiver).toBeNil()
    end)
  end)

  -- OURS, 2026-12-21: a round was queued at 10:07:23.397, he came at .496, our next round went out at 10:07:24.359, and the game ran the OLD one at .365.
  describe("Ironbeard walks in while a round waits in the queue", function()
    local was, calls, gave, gaveWas
    local function visit(boss)
      ataxiaBasher.inMnemosyne, ataxiaBasher.targetList, M.run.boss = true, {}, boss
      ataxiaTemp.mnemWavesRipple = boss == nil or nil
      ataxia.denizensHere, ataxiaTemp.giftGiver = {}, nil
      roomList("a rat")
      was, calls, gave, gaveWas = ataxiaBasher_requeueNow, {}, nil, ataxiaBasher_guestCame
      ataxiaBasher_guestCame = function() gave = tostring(ataxiaTemp.giftGiver) .. ", " .. #calls .. " rounds" end
      ataxiaBasher_requeueNow = function(why) calls[#calls + 1] = tostring(ataxiaTemp.giftGiver) .. ": " .. tostring(why) end
    end
    local function over() ataxiaBasher_requeueNow, ataxiaBasher_guestCame, ataxiaTemp.giftGiver, M.run.boss = was, gaveWas, nil, nil end
    it("the round is built again at once, with him known already; a second Add of him is no new visit", function()
      visit(nil)
      add("a rat"); local before = #calls
      add(IRON); add(IRON)
      local n, first = #calls, calls[1]
      over()
      expect(before).toBe(0)
      expect(n).toBe(1)
      expect(first).toBe("900: Ironbeard came as a guest")
      expect(gave).toBe("900, 0 rounds") -- what the queued round stamped is given back first, with him in the room
    end)
    it("not in the ripple where he is the boss", function()
      visit(IRON)
      add(IRON)
      local n = #calls
      over()
      expect(n).toBe(0)
    end)
    it("an item of his name is not he, nor is what we carry; he counts beside it; his body is no guest", function()
      visit(nil)
      gmcp.Char.Items.Add = { location = "room", item = { id = "512785", name = "Ironbeard's armband", attrib = "Wt", icon = "clothing" } }
      ataxia_RoomContents_Update("gmcp.Char.Items.Add")
      local armband = ataxiaTemp.giftGiver
      gmcp.Char.Items.Add = { location = "inv", item = { id = "700001", name = IRON, attrib = "m", icon = "humanoid" } }
      ataxia_RoomContents_Update("gmcp.Char.Items.Add")
      local carried = ataxiaTemp.giftGiver
      gmcp.Char.Items.List = { location = "room", items = { { id = "315982", name = IRON, attrib = "m", icon = "humanoid" },
        { id = "512785", name = "Ironbeard's armband", attrib = "Wt", icon = "clothing" } } }
      ataxia_RoomContents_Update("gmcp.Char.Items.List")
      local both = ataxiaTemp.giftGiver
      gmcp.Char.Items.List = { location = "room", items = { { id = "315982", name = IRON, attrib = "md", icon = "humanoid" } } }
      ataxia_RoomContents_Update("gmcp.Char.Items.List")
      local dead, n = ataxiaTemp.giftGiver, #calls
      over()
      expect(armband).toBeNil()
      expect(carried).toBeNil()
      expect(both).toBe(315982)
      expect(dead).toBeNil()
      expect(n).toBe(0)
    end)
  end)

  describe("a hold looks at each vitals event", function()
    local function vit(hp, mp, bleed)
      ataxia.vitals = { hpp = hp, hp = hp, maxhp = 100, mp = mp, maxmp = 100, bleed = bleed or 0 }
      for _, h in ipairs(handlers) do if h.ev == "gmcp.Char.Vitals" and not h.dead then h.fn() end end
    end
    local function due() -- the delay of the tick that is due
      local t = M._explTickT and timers[M._explTickT]
      return t and not t.dead and t.t or nil
    end
    local function wait(hold)
      timers, ataxiaTemp.mnemBleedWait, M._explTickT = {}, nil, nil
      M.explore.on = true
      M._holdWait(hold)
    end
    it("health: 1.5 s while under the bar, at once when it is met", function()
      wait("lastword")
      vit(89, 100)
      expect(due()).toBe(1.5)
      vit(90, 100)
      expect(due()).toBe(0.05)
    end)
    it("Haemophiliac needs mana, health and no bleeding together", function()
      wait("haemo")
      vit(95, 94); expect(due()).toBe(1.5)
      vit(89, 96); expect(due()).toBe(1.5)
      vit(95, 96, 5000); expect(due()).toBe(1.5)
      vit(95, 95, 0); expect(due()).toBe(0.05)
    end)
    it("the bleed hold needs only the bleed", function()
      wait("bleed")
      vit(50, 50, 5000); expect(due()).toBe(1.5)
      vit(50, 50, 0); expect(due()).toBe(0.05)
    end)
    it("brings the tick forward once for each wait", function()
      wait("spawn")
      vit(100, 100)
      local n = #timers
      vit(100, 100)
      expect(#timers).toBe(n)
    end)
    it("a tick that something else scheduled is not moved", function()
      wait("spawn")
      M._scheduleTick(0.5) -- an arrival: its settle time stands
      vit(100, 100)
      expect(due()).toBe(0.5)
    end)
    it("does nothing with the explorer off", function()
      wait("spawn")
      M.explore.on = false
      vit(100, 100)
      expect(due()).toBe(1.5)
      M.explore.on = true
    end)
    it("the tick itself waits this way for each of the four holds", function()
      local real, realRef, realDen = M._engageHold, M._navRefusal, M._roomHasDenizens
      M._navRefusal = function() return nil end
      M._roomHasDenizens = function() return false end
      M.explore.moving = false
      for _, h in ipairs({ "bleed", "haemo", "lastword", "spawn" }) do
        M._engageHold = function() return h, "why", "Deathmarked" end
        ataxiaTemp.mnemHoldOn = nil
        M._exploreTick()
        expect(ataxiaTemp.mnemHoldOn).toBe(h)
      end
      M._engageHold, M._navRefusal, M._roomHasDenizens = real, realRef, realDen
    end)
  end)

  describe("the glance says how many denizens are ahead", function()
    local function n(...) return (M._denizensInGlance({ "Glancing to the southwest, you see:", "Forked passageway. (indoors)", ... })) end
    it("counts one sentence for each denizen, and the game's own number for a group", function()
      expect(n()).toBe(0)
      expect(n("A sleek, muscular cat hides in the shadows nearby. Hard to detect amongst the shadows, a female dirangi stands guard here.")).toBe(2)
      expect(n("There are 2 Arcadian archers here. There are 3 Arcadian sentries here.")).toBe(5)
      expect(n("The stars twinkle in the clear night sky. There are 2 Fomori of Unsidhe here. Floating with eerie grace, an Unsidhe Banshee is here.")).toBe(3)
    end)
    it("weather, ground, pools and walls are not denizens", function()
      expect(n("The sky darkens with the onset of night. The ground is slick with ice.")).toBe(0)
      expect(n("The area is ablaze! A wizened imp mage stands here reciting spells from his tattered leather book.")).toBe(1)
      expect(n("An ichorous pool of blood sprawls across the ground. A large wall of thorns stands here, barring passage to the west.")).toBe(0)
      expect(n("The corpse of a goblin lies here.")).toBe(0)
      expect(n("A rune like a lightning bolt has been sketched into the ground here. There are 3 dryad handmaidens here.")).toBe(3)
    end)
    it("Ironbeard is a gift, not a denizen ahead; in the ripple where he is the boss he counts", function()
      local row = "Ironbeard, the Magnanimous stands here, his beard full of snow. A lava wyrm rests nearby."
      ataxiaBasher.inMnemosyne, M.run.boss, ataxiaTemp.mnemWavesRipple = true, nil, true
      expect(n(row)).toBe(1)
      M.run.boss = "Ironbeard, the Magnanimous"
      expect(n(row)).toBe(2)
      M.run.boss = nil
    end)
    it("a sentence it does not know counts as one", function()
      expect(n("A mysterious entity abides.")).toBe(1)
    end)
    it("denizensAhead: from a real glance, for that door and this room only, 10 s long", function()
      ataxiaTemp, said = {}, {}
      MAP.reset()
      MAP.onRoom(100, "A quiet hall.", { southwest = 101 }, nil)
      M.explore.glance = nil
      M._glanceStart("sw")
      MAP.onGlance("southwest")
      for _, r in ipairs({ "Glancing to the southwest, you see:", "Forked passageway. (indoors)", "There are 5 drunk bar patrons here." }) do M.onGlanceLine(r) end
      M._onGlanceExits("southwest", { north = true })
      expect(M.denizensAhead("sw")).toBe(5)
      expect(M.denizensAhead("n")).toBeNil()
      expect(table.concat(said, "\n"):find("<white>5<reset> denizens ahead", 1, true) ~= nil).toBeTrue()
      clock = clock + 11
      expect(M.denizensAhead("sw")).toBeNil()
      clock = clock - 11
      MAP.current = 999
      expect(M.denizensAhead("sw")).toBeNil()
    end)
    it("a door with five or more behind it waits, and four do not (death 2026-12-21, seven behind the door)", function()
      local function look(prose)
        ataxiaTemp = {}
        MAP.reset()
        MAP.onRoom(100, "A quiet hall.", { north = 101, east = 102 }, nil)
        M.explore.glance, M.explore.greaterEdges = nil, {}
        M._glanceStart("n")
        MAP.onGlance("north")
        for _, r in ipairs({ "Glancing to the north, you see:", "Belching lake of fire.", prose }) do M.onGlanceLine(r) end
        M._onGlanceExits("north", { south = true })
      end
      look("A lava wyrm rests nearby, its presence filling the room with intense heat. There are 2 giant centipedes here. "
        .. "There are 2 pit demons here. There are 2 hideous claw fiends here.")
      expect(M.denizensAhead("n")).toBe(7)
      expect(M._doorHeld(100, "north")).toBeTrue()
      expect((M._nextExploreStep())).toBe("e")
      clock = clock + 46
      expect(M._doorHeld(100, "north")).toBeFalse()
      look("There are 4 drunk bar patrons here.")
      expect(M._doorHeld(100, "north")).toBeFalse()
    end)
    it("a glance that gave nothing is not an empty room", function()
      ataxiaTemp = {}
      MAP.reset()
      MAP.onRoom(100, "A quiet hall.", { southwest = 101 }, nil)
      M.explore.glance = nil
      M._glanceStart("sw")
      M._glanceResolve("no exits line within 1s")
      expect(M.denizensAhead("sw")).toBeNil()
    end)
  end)

  -- v4.7.789, the maintainer: "I just used matic to clear a room faster with 4 denizens". The real tick, glance and card layer (basher/010).
  describe("the sweep draws Matic before a door with a crowd", function()
    dofile(SCR .. "basher/010_Mnemosyne_Legend_Deck.lua")
    local moved, realMove, realHold, realRef, realDen
    local function at(prose, charges)
      ataxiaTemp = { ldeckListed = { Matic = true }, ldeckListAt = clock }
      ataxia.defences, sent, moved = {}, {}, {}
      ldm = { deck = { Matic = { charges = charges, max_charges = 3 } }, getCharges = function(k) return ldm.deck[k] and ldm.deck[k].charges or 0 end }
      MAP.reset()
      MAP.onRoom(100, "A quiet hall.", { north = 101 }, nil)
      M.explore.on, M.explore.moving, M.explore.glance, M.explore.greaterEdges = true, false, nil, {}
      M._glanceStart("n")
      MAP.onGlance("north")
      for _, r in ipairs({ "Glancing to the north, you see:", "Belching lake of fire.", prose }) do M.onGlanceLine(r) end
      M._onGlanceExits("north", { south = true })
      sent = {}
    end
    local function draws() local n = 0 for _, c in ipairs(sent) do if c == "queue add freestand ldeck draw matic" then n = n + 1 end end return n end
    realMove, realHold, realRef, realDen = M._exploreMove, M._engageHold, M._navRefusal, M._roomHasDenizens
    M._exploreMove = function(d) moved[#moved + 1] = d end
    M._engageHold = function() return nil end
    M._navRefusal = function() return nil end
    M._roomHasDenizens = function() return false end

    it("four behind the door: the card first, the step when the defence is up", function()
      at("There are 4 drunk bar patrons here.", 2)
      M._exploreTick()
      expect(draws()).toBe(1)
      expect(#moved).toBe(0)
      ataxiaBasher_mnemLdeckConfirm("Matic")
      ataxia.defences.maticlegend = true
      M._exploreTick()
      expect(draws()).toBe(1)
      expect(moved[1]).toBe("n")
    end)
    it("no answer: the step goes after 3 s", function()
      at("There are 4 drunk bar patrons here.", 2)
      M._exploreTick()
      clock = clock + 2; M._exploreTick()
      expect(#moved).toBe(0)
      clock = clock + 1.1; M._exploreTick()
      expect(moved[1]).toBe("n")
      expect(draws()).toBe(1)
    end)
    it("two behind it, or no charge: the step goes at once", function()
      at("There are 2 drunk bar patrons here.", 2)
      M._exploreTick()
      expect(moved[1]).toBe("n")
      at("There are 4 drunk bar patrons here.", 0)
      M._exploreTick()
      expect(moved[1]).toBe("n")
      expect(draws()).toBe(0)
    end)
    M._exploreMove, M._engageHold, M._navRefusal, M._roomHasDenizens = realMove, realHold, realRef, realDen
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
