-- test_faster_sweep_2026_12_21.lua -- a faster sweep in the tower, the maintainer's doctrine unchanged (2026-12-21).
-- OURS, the raw wade record 2026-12-21_094634 (part 1): on a move the game sends the new room's Char.Items.List FIRST
-- and its Room.Info 2 to 3 ms later, in 822 of 823 room changes:
--   09:48:29.035 I list [{"attrib":"m","icon":"humanoid","id":"383256","name":"a royal guard of Zanzibaar"}]
--   09:48:29.037 R {"area":"","exits":{"s":71302},"name":"Overlooking the harbour","num":71303}
--   1. the Room.Info claims that List for the new room (update_stuff/003 ataxia_roomListClaim; 009 readers), and the hit
--      and run next door counts "the need is already met" as its heal (009 S._hitRunNeedMet);
--   2. the explorer's first look after an ordinary step is FAST_TICK when that List is here (008 M._arrivalSettle), and
--      the glance that waits for balance goes on the vitals that bring it back (008 M._glanceDeferOnVitals);
--   3. the plain funnel window is 1.5 s (max of 1.2 and the chase judging) at or over the return bar (009 S._followShortWhyNot);
--   4. the stand rule in shadow: one decision-log row per visit, nothing done (009 S._standShadow).
-- The REAL scripts run: ataxia/003, mnemosyne/005, 008, 009 and update_stuff/003, in the game's order of events. Only the
-- world (vitals, sends, timers, handlers) is stubbed, and every global is restored at the end.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local clock, sent, said, timers, handlers, rows = 90000, {}, {}, {}, {}, {}
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
registerAnonymousEventHandler = function(ev, fn) handlers[#handlers + 1] = { ev = ev, fn = fn }; return #handlers end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].dead = true end return true end
raiseEvent = function() end
ataxiaBasher_invalidateStormhammer = function() end
ataxiaBasher_isMount, ataxiaBasher_profanedForget, ataxiaBasher_areaKey = nil, nil, function() return "" end
ataxiaBasher_isOwnDenizen = function() return false end
ataxiaBasher_biggestHitHere = function() return 1000 end
item_Pickup, waterGuards, atempDenizens = {}, {}, {}
gmcp = { Room = { Info = { num = 100, area = "", exits = {}, details = {} } },
         Char = { Vitals = { hp = "9500", maxhp = "10000", bal = "1", eq = "1" }, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", reporting = {} }, vitals = { hpp = 95, hp = 9500, maxhp = 10000, mp = 90, maxmp = 100, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, autoLearn = false, targetList = {} }
ataxiaTemp = {}
mnemHaemophiliac, mnemBravado = false, nil

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"

local ok, err = pcall(function()
  for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                       "mnemosyne/009_Swarm_Tactics.lua", "update_stuff/003_ataxia_RoomContents_Update.lua" }) do
    dofile(SCR .. p)
  end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end

  -- Every live handler of `ev`, in the order they were registered (or the reverse: Mudlet's order is not ours).
  local function dispatch(ev, reverse)
    local list = {}
    for _, h in ipairs(handlers) do if h.ev == ev and not h.dead then list[#list + 1] = h.fn end end
    if reverse then
      for i = #list, 1, -1 do list[i]() end
    else
      for _, fn in ipairs(list) do fn() end
    end
  end
  local function items(n, first)
    local t = {}
    for i = 1, n do t[i] = { id = tostring((first or 500) + i), name = "a pit demon", attrib = "m", icon = "humanoid" } end
    return t
  end
  local function list(n, first)
    gmcp.Char.Items.List = { location = "room", items = items(n, first) }
    ataxia_RoomContents_Update("gmcp.Char.Items.List")
  end
  local function roomInfo(to, reverse)
    gmcp.Room.Info = { num = to, name = "room " .. to, area = "", exits = { south = 100 }, details = {} }
    dispatch("gmcp.Room.Info", reverse)
  end
  -- The game's order on a move: the new room's List, `gap` s later its Room.Info.
  local function move(to, n, gap, reverse)
    list(n, to * 10)
    clock = clock + (gap or 0.002)
    roomInfo(to, reverse)
  end
  local function fresh()
    ataxiaTemp, rows, said, sent = {}, {}, {}, {}
    gmcp.Room.Info = { num = 100, area = "", exits = {}, details = {} }
    ataxia.denizensHere = {}
    MAP.reset()
    M.run = { ripple = 25, lives = 3 }
    S.onRipple()
    S.state, S.mode = "idle", nil
    M.explore.on, M.explore.moving, M.explore.tacticalMove = false, false, false
    roomInfo(100)
  end
  local function tickDelay() return M._explTickT and timers[M._explTickT] and timers[M._explTickT].t end
  local function hasRow(act, part)
    for _, r in ipairs(rows) do
      if r.sys == "swarm" and r.act == act and (part == nil or r.why:find(part, 1, true)) then return r end
    end
    return nil
  end

  describe("1. the Room.Info claims the List that came before it", function()
    it("the List 2 ms before the Room.Info is the new room's: fresh and proven at once, no 2 s wait", function()
      fresh()
      move(200, 3)
      expect(ataxiaTemp.denizensRoom).toBe(200)
      expect(ataxiaTemp.denizensRoomClaimed).toBe(200)
      expect(S._roomListFresh()).toBeTrue()
      expect(S._roomListProven()).toBeTrue()
      clock = clock + 2.5
      expect(S._roomListFresh()).toBeTrue()
      expect(hasRow("hold", "no denizen list")).toBeNil()
    end)
    it("the same in the other order of the Room.Info handlers", function()
      fresh()
      move(200, 3, 0.002, true)
      expect(S._roomListFresh()).toBeTrue()
      expect(S._roomListProven()).toBeTrue()
    end)
    it("a reader that runs before any Room.Info handler claims it itself", function()
      fresh()
      list(3, 2000)
      clock = clock + 0.003
      gmcp.Room.Info = { num = 200, area = "", exits = {}, details = {} } -- no handler has run yet
      expect(S._roomListFresh()).toBeTrue()
      expect(ataxiaTemp.denizensRoom).toBe(200)
    end)
    it("claimed 10 ms before the arrival is stamped: still proven, and as new as the arrival", function()
      fresh()
      list(3, 2000)
      clock = clock + 0.002
      gmcp.Room.Info = { num = 200, area = "", exits = { south = 100 }, details = {} }
      expect(S._roomListFresh()).toBeTrue() -- the claim, at this clock
      clock = clock + 0.01
      dispatch("gmcp.Room.Info") -- S.onRoomInfo and S._noteRoomArrival stamp the arrival 10 ms later
      expect(S._roomListProven()).toBeTrue()
      ataxiaTemp.denizensRoomAt = clock - 0.01
      S._noteRoomArrival() -- the same arrival: nothing changes
      ataxiaTemp.roomArrival = nil
      S._noteRoomArrival()
      expect(ataxiaTemp.denizensRoomAt >= ataxiaTemp.roomArrival.at).toBeTrue()
    end)
    it("a List 0.3 s before the Room.Info is not claimed: the 2 s wait stands, and it says so once", function()
      fresh()
      move(200, 3, 0.3)
      expect(ataxiaTemp.denizensRoom).toBe(100)
      expect(S._roomListFresh()).toBeFalse()
      expect(S._roomListProven()).toBeFalse()
      clock = clock + 2.1
      expect(S._roomListFresh()).toBeTrue()
      expect(hasRow("hold", "no denizen list for this room in 2 s") ~= nil).toBeTrue()
    end)
    it("a List after the Room.Info (a look) stamps its own room, as before", function()
      fresh()
      roomInfo(200)
      clock = clock + 0.5
      list(2)
      expect(ataxiaTemp.denizensRoom).toBe(200)
      expect(ataxiaTemp.denizensRoomClaimed).toBeNil()
      expect(S._roomListProven()).toBeTrue()
    end)
    it("a QL of the same room keeps the claim; a room with no List is not this List's; back with no List: not proven", function()
      fresh()
      move(200, 3)
      clock = clock + 0.1
      roomInfo(200) -- the QL's re-push
      expect(ataxiaTemp.denizensRoom).toBe(200)
      expect(S._roomListProven()).toBeTrue()
      clock = clock + 3
      roomInfo(300) -- a room whose List never came
      expect(ataxiaTemp.denizensRoom).toBe(200)
      expect(ataxiaTemp.denizensRoomClaimed).toBeNil()
      expect(S._roomListProven()).toBeFalse()
      clock = clock + 3
      roomInfo(200) -- back, still no List
      expect(S._roomListProven()).toBeFalse()
    end)
    it("under dementia nothing is proven, as before", function()
      fresh()
      local dr = MAP.drActive
      MAP.drActive = function() return true end
      local okD, eD = pcall(function()
        move(200, 3)
        expect(S._roomListProven()).toBeFalse()
      end)
      MAP.drActive = dr
      if not okD then error(eD, 0) end
    end)
  end)

  describe("1b. next door the heal is not waited for when the need is already met", function()
    local function nextDoor(hp, count)
      fresh()
      ataxia.vitals.hp, ataxia.vitals.hpp = hp, math.floor(hp / 100)
      gmcp.Char.Vitals.hp = tostring(hp)
      local kinds = {}
      for i = 1, count do kinds[i] = "pit demon" end
      S._hitRun = { room = 200, kinds = kinds, count = count, landedAt = clock, why = "3 denizens here" }
    end
    it("3 in there, ~3000 a round, 9500 health: back in at once, and it says why", function()
      nextDoor(9500, 3)
      local okR, why = S._hitRunReady()
      expect(okR).toBeTrue()
      expect(tostring(why):find("no heal needed", 1, true) ~= nil).toBeTrue()
    end)
    it("under the need: the heal is waited for, as before", function()
      nextDoor(5000, 3)
      local need = 3000 + math.ceil(S.escapeLine() * 10000 / 100)
      expect(need > 5000).toBeTrue()
      local okR, why = S._hitRunReady()
      expect(okR).toBeFalse()
      expect(why).toBe("waiting for one heal")
    end)
    it("review M2: afflicted, the need is not met (the heal's other half is the cure): waiting for one heal", function()
      nextDoor(9500, 3)
      local real = S._blockingAffs
      S._blockingAffs = function() return { "paralysis" } end
      local okT, eT = pcall(function()
        expect(S._afflicted()).toBeTrue()
        expect(S._hitRunNeedMet(S._hitRun)).toBeNil()
        local okR, why = S._hitRunReady()
        expect(okR).toBeFalse()
        expect(why).toBe("waiting for one heal")
      end)
      S._blockingAffs = real
      if not okT then error(eT, 0) end
      expect(S._hitRunNeedMet(S._hitRun) ~= nil).toBeTrue() -- cured again: met
    end)
    it("one in there keeps the user's rule of 2026-12-01 (time for one sip) under 95% health", function()
      nextDoor(9499, 1)
      local okR, why = S._hitRunReady()
      expect(okR).toBeFalse()
      expect(why).toBe("waiting for one heal")
    end)
    it("one in there and 95% health or more: no sip to wait for (v4.7.814)", function()
      nextDoor(9500, 1)
      local okR, why = S._hitRunReady()
      expect(okR).toBeTrue()
      expect(tostring(why):find("no heal needed", 1, true) ~= nil).toBeTrue()
    end)
  end)

  describe("2. the explorer settles for FAST_TICK when the List came with the Room.Info", function()
    local function stepping(tactical)
      fresh()
      M.explore.on = true
      M.explore.moving, M.explore.tacticalMove, M.explore.fromRoom = true, tactical or false, 100
    end
    it("an ordinary step into an empty room: the first look in 0.15 s, not 0.5", function()
      stepping()
      move(200, 0)
      expect(M.explore.settling).toBeTrue()
      expect(tickDelay()).toBe(0.15)
    end)
    it("a List that came after the Room.Info: the full 0.5 s, as before", function()
      stepping()
      roomInfo(200)
      clock = clock + 0.05
      list(3, 2000) -- the look's List, after the arrival: it stamps its own room, no claim
      expect(ataxiaTemp.denizensRoom).toBe(200)
      expect(ataxiaTemp.denizensRoomClaimed).toBeNil()
      expect(tickDelay()).toBe(0.5)
      expect(M._arrivalSettle()).toBe(0.5) -- stamped with this room, but never claimed: not "the List came with the Room.Info"
    end)
    it("a step of the swarm keeps the full 0.5 s (its windows count from this tick)", function()
      stepping(true)
      move(200, 0)
      expect(tickDelay()).toBe(0.5)
    end)
    it("under dementia the full 0.5 s", function()
      stepping()
      local dr = MAP.drActive
      MAP.drActive = function() return true end
      local okD, eD = pcall(function() expect(M._arrivalSettle()).toBe(0.5) end)
      MAP.drActive = dr
      if not okD then error(eD, 0) end
    end)
    it("a denizen that comes while we settle re-arms the look, and is fought", function()
      stepping()
      move(200, 0)
      for _, h in ipairs(handlers) do if h.ev == "targets updated" and not h.dead then h.fn() end end
      expect(tickDelay()).toBe(0.15)
    end)
    it("a look (the basher's QL after a kill) is not an arrival: the next decision in 0.15 s, no new settle (v4.7.831)", function()
      stepping()
      move(200, 0)
      M._exploreTick()                          -- the settle is over
      M.explore.on, M.explore.moving = true, false
      expect(M.explore.settling).toBeFalse()
      clock = clock + 5
      move(200, 0)                              -- the QL's List and Room.Info of the same room
      expect(M.explore.settling).toBeFalse()
      expect(tickDelay()).toBe(0.15)
      M._scheduleTick(0.05)                     -- a nearer tick (balance is back) keeps its time
      move(200, 0)
      expect(tickDelay()).toBe(0.05)
      M.explore.settling = true                 -- a look inside the settle of an arrival: as before
      move(200, 0)
      expect(tickDelay()).toBe(0.5)
    end)
    it("the arrival handler of an old version that still runs is no arrival either: 0.15 s stays (live 2026-12-23)", function()
      stepping()
      move(200, 0)
      expect(tickDelay()).toBe(0.15)
      M._onExploreRoom()                        -- the second copy of the handler, for the same Room.Info
      expect(tickDelay()).toBe(0.15)
    end)
    it("the tick asks for the bloodshield's wait before its step, and then steps (v4.7.831)", function()
      fresh()
      M.explore.on, M.explore.moving, M.explore.settling = true, false, false
      MAP.current, MAP.rooms = 100, { [100] = { visited = true, exits = { north = 101 }, edges = {} } }
      gmcp.Room.Info = { num = 100, exits = { n = 101 }, details = {} }
      local keep, moved, waits = { M._glanceWanted, M._exploreMove, M._shieldDefers }, nil, true
      M._glanceWanted = function() return false end
      M._exploreMove = function(d) moved = d end
      M._shieldDefers = function() return waits end
      local okT, eT = pcall(function()
        M._exploreTick(); expect(moved).toBeNil()
        waits = false; M._exploreTick(); expect(moved).toBe("n")
      end)
      M._glanceWanted, M._exploreMove, M._shieldDefers = keep[1], keep[2], keep[3]
      if not okT then error(eT, 0) end
    end)
    it("the glance that waits for balance goes on the vitals that bring it back, once", function()
      fresh()
      M.explore.on = true
      MAP.current = 100
      gmcp.Char.Vitals.bal = "0"
      ataxiaTemp.mnemGlanceDefer = { room = MAP.current, dir = "north", at = clock, last = clock }
      M._glanceDeferOnVitals()
      expect(ataxiaTemp.mnemGlanceDefer.kicked).toBeNil()
      gmcp.Char.Vitals.bal = "1"
      M._glanceDeferOnVitals()
      expect(tickDelay()).toBe(0.05)
      local n = #timers
      M._glanceDeferOnVitals()
      expect(#timers).toBe(n)
    end)
  end)

  describe("3. the plain funnel window is 1.5 s at the return bar", function()
    local function funnel(hp)
      fresh()
      ataxia.vitals.hpp, mnemHaemophiliac = hp, false
      S.state, S.mode, S.swarmRoom = "funnel", "pull", 200
      S.entrySnap[200] = { n = 3, kinds = { "pit demon", "pit demon", "pit demon" } }
    end
    it("95%: 1.5 s, and it says why", function()
      funnel(95)
      local w, why = S._funnelWindow()
      expect(w).toBe(1.5)
      expect(why).toBe("healthy, and nobody here is waited for longer")
    end)
    local function stays(name, setup, want)
      it(name .. ": 2 s", function()
        funnel(95)
        setup()
        expect((S._funnelWindow())).toBe(2)
        expect(tostring(S._followShortWhyNot()):find(want, 1, true) ~= nil).toBeTrue()
      end)
    end
    stays("under the return bar", function() ataxia.vitals.hpp = 84 end, "under the return bar")
    stays("Haemophiliac", function() mnemHaemophiliac = true end, "Haemophiliac")
    stays("our last life", function() M.run.lives = 1 end, "last life")
    stays("lives not known", function() M.run.lives = nil end, "lives are not known")
    stays("the kinds not known", function() S.entrySnap[200].kinds = nil end, "not known")
    stays("the swarm follows", function() S.pursuedAt = clock end, "follows")
    it("behind our wall it is no plain window", function()
      funnel(95)
      S.mode = "wall"
      S._hitRun = { room = 200, kinds = { "pit demon" }, count = 3 }
      expect((S._funnelWindow())).toBe(2)
      S._hitRun = nil
      expect((S._funnelWindow())).toBe(8)
    end)
    it("review M1: the window ends no sooner than the chase record judges: nobody follows, 'stayed' is written", function()
      funnel(95)
      move(200, 3) -- the List, then the Room.Info: this room's list at once
      S.state, S.mode, S.swarmRoom, S.funnelAt = "funnel", "pull", 200, clock
      ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = nil, nil
      S._chasePend = { ids = { ["9001"] = "pit demon" }, seen = {}, landedAt = clock, room = 200, from = 100 }
      local w = S._funnelWindow()
      clock = clock + w -- the window's end: the tick that would take the way back in
      S._checkPursuit()
      local p = S._chasePend
      local okV = p ~= nil and p.verdict ~= nil and p.verdict["pit demon"] == false
      local rec = ataxiaBasher.chaseRecord and ataxiaBasher.chaseRecord["pit demon"]
      S._chasePend, ataxiaBasher.chaseRecord, ataxiaBasher.chaseRecordV = nil, nil, nil
      expect(okV).toBeTrue()
      expect(rec ~= nil and rec.left == 1 and (rec.followed or 0) == 0).toBeTrue()
    end)
    mnemHaemophiliac = false
  end)

  describe("4.the stand rule in shadow: one row per visit, nothing done", function()
    local function crowd(ripple, n)
      fresh()
      M.run.ripple = ripple
      for i = 1, 5 do roomInfo(100 + i) end -- five rooms seen in this ripple
      M.magiKite = { knownBlow = function() return 500, ripple end }
      move(200, n)
    end
    it("3 here at wade 25, each blow known: 'would stand' with its margin", function()
      crowd(25, 3)
      local sends = #sent
      S._standShadow(3, "the count rule")
      local r = hasRow("would stand")
      expect(r ~= nil).toBeTrue()
      local lineHp = math.ceil(S.escapeLine() * 100)
      expect(r.why:find("margin " .. math.floor(9500 - 2.5 * 1500 - lineHp), 1, true) ~= nil).toBeTrue()
      expect(#sent).toBe(sends)
    end)
    it("the count rule writes it on the arrival's first look: the List is this room's at once (fix 1)", function()
      crowd(25, 3)
      pcall(S._maybeHitRun, 95)
      expect(hasRow("would stand", "(the count rule)") ~= nil).toBeTrue()
    end)
    it("once per visit; a new visit writes again", function()
      crowd(25, 3)
      S._standShadow(3, "the count rule")
      S._standShadow(3, "the pull")
      local n = 0
      for _, r in ipairs(rows) do if r.act == "would stand" then n = n + 1 end end
      expect(n).toBe(1)
      clock = clock + 1
      move(300, 3)
      S._standShadow(3, "the pull")
      n = 0
      for _, r in ipairs(rows) do if r.act == "would stand" then n = n + 1 end end
      expect(n).toBe(2)
    end)
    it("low health: 'would not stand'", function()
      crowd(25, 4)
      ataxia.vitals.hp = 5000
      S._standShadow(4, "the pull")
      expect(hasRow("would not stand") ~= nil).toBeTrue()
    end)
    it("unknown: wade 40 or more, an unknown blow, Bravado, the last life", function()
      crowd(45, 3)
      S._standShadow(3, "the pull")
      expect(hasRow("stand unknown", "wade 45 is 40 or more") ~= nil).toBeTrue()
      expect(hasRow("stand unknown", "the sum alone: margin ") ~= nil).toBeTrue()  -- v4.7.818
      crowd(25, 3)
      M.magiKite = nil
      S._standShadow(3, "the pull")
      expect(hasRow("stand unknown", "not known by their own") ~= nil).toBeTrue()
      crowd(25, 3)
      mnemBravado, M.run.lives = true, 1
      S._standShadow(3, "the pull")
      mnemBravado = nil
      expect(hasRow("stand unknown", "Bravado") ~= nil).toBeTrue()
      expect(hasRow("stand unknown", "our last life") ~= nil).toBeTrue()
    end)
    it("no row for 5 here, nor under wade 20, nor with the log off", function()
      crowd(25, 5)
      S._standShadow(5, "the pull")
      crowd(15, 3)
      S._standShadow(3, "the pull")
      local W = ataxiaWhy
      ataxiaWhy = { on = function() return false end }
      crowd(25, 3)
      S._standShadow(3, "the pull")
      ataxiaWhy = W
      expect(#rows).toBe(0)
    end)
  end)
end)

table.contains = savedContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
