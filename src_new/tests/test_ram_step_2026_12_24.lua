-- test_ram_step_2026_12_24.lua -- the sweep's step and a boss who rams us out of the room (v4.7.857).
-- OURS, the raw wade record of 2026-12-24 (Ironbeard, ripple 5): he rams us out, stuns us and stands beside us again within a second. The sweep
-- queued a step while we were stunned; the free queue ran it at the end of the stun, away from him: 4 times in 77 s.
--   19:39:13.41 thrown into 71250   .644 too stunned   .929 the step ne is sent   14.189 he comes   15.850 no longer stunned   15.934 the step ran
--   19:39:30.30 thrown into 71250   .466 the step w is sent   .490 too stunned    31.301 he comes   32.797 no longer stunned   32.880 the step ran
-- The REAL basher/001, 008, ataxia/003, mnemosyne/005, 008, 009, update_stuff/003 and the triggers 722, 723 and 114 run. The world is a small model
-- of the server's free queue: an entry waits for balance and the end of the stun, and the alias is read when it runs. Every global is restored.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local clock, sent, said, timers, rows = 50000, {}, {}, {}, {}
local world -- { alias = body, free = { entries }, stunned, ran = { commands } }
table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
getEpoch = function() return clock end
send = function(c)
  c = tostring(c)
  sent[#sent + 1] = c
  if not world then return end
  local body = c:match("^setalias lvmove (.+)$")
  if body then world.alias = body end
  local how, entry = c:match("^queue (add%a*) free (.+)$")
  if how == "addclear" then world.free = {} end
  if entry then world.free[#world.free + 1] = entry end
  if c:find("^clearqueue") or c:find("^cq ") or c:find("^queue addclearfull") then world.free = {} end
end
sendGMCP, echo, decho, hecho = function() end, function() end, function() end, function() end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho, leviEcho = cecho, cecho
ataxia_isMaintainer = function() return true end
tempTimer = function(t, fn) timers[#timers + 1] = { at = clock + (tonumber(t) or 0), fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
local handlers = {}
registerAnonymousEventHandler = function(ev, fn) handlers[#handlers + 1] = { ev = ev, fn = fn }; return #handlers end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].dead = true end return true end
local function dispatch(ev)
  local list = {}
  for _, h in ipairs(handlers) do if h.ev == ev and not h.dead and type(h.fn) == "function" then list[#list + 1] = h.fn end end
  for _, fn in ipairs(list) do fn() end
end
raiseEvent = function(ev) dispatch(ev) end
get_Battlerage = function() end
ataxiaBasher_invalidateStormhammer = function() end
gmcp = { Room = { Info = { num = 100, area = "", exits = {}, details = {} } },
         Char = { Vitals = { hp = "13000", maxhp = "14137", bal = "1", eq = "1" }, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", reporting = { glance = false } }, vitals = { hpp = 92, hp = 13000, maxhp = 14137, mpp = 90, bleed = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, autoLearn = false, targetList = {}, ownDenizens = { "shadow hound" } }
ataxiaTemp = {}
item_Pickup, waterGuards, atempDenizens = {}, {}, {}
mnemHaemophiliac, mnemBravado = false, nil

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local STUNNED, FREE = "You are too stunned to be able to do anything.", "You are no longer stunned."
local ADDED, RAN = "[System]: Added LVMOVE to your free queue.", "[System]: Running queued free command: LVMOVE"

local ok, err = pcall(function()
  -- basher/008 too: in the whole suite an earlier file has loaded it, and update_stuff/003 calls its ataxiaBasher_dsSync.
  for _, p in ipairs({ "basher/008_Denizen_State.lua", "basher/001_Bashing_Functions.lua", "ataxia/003_Queueing_Related.lua", "mnemosyne/005_Ripple_Map.lua",
                       "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua", "update_stuff/003_ataxia_RoomContents_Update.lua" }) do
    dofile(SCR .. p)
  end
  ataxiaBasher_attack = function() end -- the round itself is not the subject
  ataxia_decision = function(sys, act, why) rows[#rows + 1] = tostring(sys) .. "|" .. tostring(act) .. "|" .. tostring(why) end
  local mounts = {}
  ataxiaBasher_isMount = function(id) return mounts[tostring(id)] == true end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end

  local function trigger(path, text, caps)
    local l, m = line, matches
    line, matches = text, caps or { text }
    local okT, errT = pcall(dofile, TRG .. path)
    line, matches = l, m
    if not okT then error(errT, 0) end
  end
  local function game(text)
    if text == STUNNED then trigger("722_Stunned.lua", text) end
    if text == FREE then trigger("723_Stun_Gone.lua", text) end
    trigger("mnemosyne/114_Escape_Move_Answer.lua", text, text == ADDED and { text, "LVMOVE", "free" } or nil)
  end
  -- Run the timers that come due, in their order, up to the moment `t0 + s`.
  local t0 = 0
  local function to(s)
    local stop = t0 + s
    for _ = 1, 4000 do
      local best
      for i, t in ipairs(timers) do if not t.dead and t.at <= stop and (not best or t.at < timers[best].at) then best = i end end
      if not best then break end
      local t = timers[best]
      t.dead = true
      clock = math.max(clock, t.at)
      t.fn()
    end
    clock = stop
  end
  local function boss(id, name)
    gmcp.Char.Items.Add = { location = "room", item = { id = id or "23221", name = name or "Ironbeard, the Magnanimous", attrib = "m", icon = "humanoid" } }
    ataxia_RoomContents_Update("gmcp.Char.Items.Add")
  end
  local function room(num, exits)
    gmcp.Char.Items.List = { location = "room", items = {} }
    ataxia_RoomContents_Update("gmcp.Char.Items.List")
    gmcp.Room.Info = { num = num, area = "", name = "room " .. num, exits = exits, details = {}, environment = "Urban" }
    dispatch("gmcp.Room.Info")
  end
  local THROWN = { ne = 71323, nw = 71241, w = 71240 }
  local function fresh()
    ataxiaTemp, rows, said, sent, timers, mounts = {}, {}, {}, {}, {}, {}
    ataxiaBasher_dsReset()
    world = { alias = nil, free = {}, stunned = false, ran = {} }
    clock = clock + 1000
    t0 = clock
    ataxia.afflictions, ataxia.denizensHere = {}, {}
    gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
    MAP.reset()
    M.run = { ripple = 5, lives = 3 }
    S.onRipple()
    S.reset("test")
    S.state, S.mode = "idle", nil
    local e = M.explore
    e.on, e.moving, e.tacticalMove, e.pausedAtBoon, e.sweptPause, e._sweptTries = true, false, false, false, nil, nil
    e.hunting, e.patrolLoops, e.patrolQueue, e.glance, e.settling, e.failed = false, 0, nil, nil, false, {}
    ataxiaTemp.escapeMode, ataxiaTemp.swarmHold = nil, nil
    sent, rows, said = {}, {}, {}
  end
  local function steps() -- the steps that went out: a direction in the alias
    local n = 0
    for _, c in ipairs(sent) do if c:find("^setalias lvmove stand/%a") then n = n + 1 end end
    return n
  end
  local function has(list, frag) for _, c in ipairs(list) do if c:find(frag, 1, true) then return true end end return false end
  -- The end of the stun: what waits in the free queue runs now.
  local function stunEnds()
    world.stunned = false
    for _, e in ipairs(world.free) do world.ran[#world.ran + 1] = (e == "lvmove") and world.alias or e end
    local lv = has(world.free, "lvmove")
    world.free = {}
    game(FREE)
    if lv then game(RAN) end
  end
  local function walked() for _, r in ipairs(world.ran) do if r:find("^stand/") then return r end end return nil end
  -- A step of the sweep is queued, we stand in the room of 19:39:30, and the stun line comes behind it.
  local function waitingStep()
    fresh()
    room(71250, THROWN)
    to(0.6)
    expect(steps()).toBe(1)
    expect(M.explore.moving).toBeTrue()
    game(ADDED)
    to(0.62)
    game(STUNNED)
    sent, rows, said = {}, {}, {}
  end

  describe("1. the two rams of the record", function()
    it("19:39:13: stunned before the sweep looks: no step, and none runs at the end of the stun", function()
      fresh()
      room(71250, THROWN)
      to(0.23); game(STUNNED)
      to(0.77)
      expect(steps()).toBe(0)
      expect(has(rows, "explore|hold|stunned")).toBeTrue()
      boss()
      to(2.43); stunEnds()
      to(4)
      expect(steps()).toBe(0)
      expect(#world.ran).toBe(0)
      expect(M.explore.fightingRoom).toBe(MAP.current)
    end)
    it("19:39:30: the step went 24 ms before the stun line: taken back when he comes, and only a STAND runs", function()
      waitingStep()
      to(1.4); expect(#sent).toBe(0) -- nobody here: it waits
      MAP._lastMoveDir = "west" -- the map noted the step when it was sent
      boss()
      to(1.7)
      expect(MAP._lastMoveDir).toBeNil() -- else the next room that no exit names would become the room behind that door
      expect(table.concat(sent, "|")).toBe("setalias lvmove stand")
      expect(M.explore.moving).toBeFalse()
      expect(ataxiaTemp.mnemStep).toBeNil()
      expect(M._explMoveT).toBeNil()
      expect(has(said, "a denizen came in while the step")).toBeTrue()
      expect(has(rows, "explore|take back|")).toBeTrue()
      to(2.9); stunEnds()
      to(9)
      expect(world.ran[1]).toBe("stand")
      expect(walked()).toBeNil()
      expect(steps()).toBe(0) -- nor by the move timeout or the step watch
      expect(next(M.explore.failed)).toBeNil() -- the door is not condemned
    end)
    it("thrown out while the step of the room before still waits: that copy is taken back too", function()
      waitingStep()
      room(71323, { e = 71330, sw = 71250 })
      expect(M.explore.moving).toBeFalse()
      to(1.5)
      expect(table.concat(sent, "|")).toBe("setalias lvmove stand")
      expect(has(rows, "of the room before may still wait")).toBeTrue()
      stunEnds()
      expect(walked()).toBeNil()
      to(2.2)
      expect(steps()).toBe(1) -- nobody came: the sweep goes on from here
    end)
  end)

  describe("2. nothing is lost when nobody comes", function()
    it("the step goes at most 0.25 s after the end of the stun, and one row says why it waited", function()
      fresh()
      room(71250, THROWN)
      to(0.2); game(STUNNED)
      to(1.2); game(STUNNED)
      to(2.4); expect(steps()).toBe(0)
      stunEnds()
      to(2.66)
      expect(steps()).toBe(1)
      local n = 0
      for _, r in ipairs(rows) do if r:find("explore|hold|stunned", 1, true) then n = n + 1 end end
      expect(n).toBe(1)
    end)
    it("a step that waits stays where it is while nobody comes in", function()
      waitingStep()
      to(3); stunEnds()
      expect(walked() ~= nil).toBeTrue()
      expect(has(sent, "setalias lvmove stand")).toBeFalse()
    end)
  end)

  describe("3. a stun flag that nobody ends", function()
    it("a blackout hides the end line: the failsafe of basher/001 ends it after 5 s", function()
      fresh()
      ataxia.afflictions.blackout = true
      room(71250, THROWN)
      to(0.2); game(STUNNED)
      to(4.9); expect(steps()).toBe(0)
      to(5.6); expect(steps()).toBe(1)
      expect(ataxia.afflictions.stun).toBeNil()
    end)
    it("the failsafe timer is lost too: the sweep reads the clock and goes", function()
      fresh()
      room(71250, THROWN)
      to(0.2); game(STUNNED)
      killTimer(ataxiaBasher_stunT)
      to(4.9); expect(steps()).toBe(0)
      to(5.6); expect(steps()).toBe(1)
      expect(ataxia.afflictions.stun).toBeTrue()
    end)
    it("a flag with no clock, or a clock of tomorrow, holds nothing", function()
      for _, at in ipairs({ false, 1e6 }) do
        fresh()
        ataxia.afflictions.stun, ataxiaTemp.stunAt = true, at and (clock + at) or nil
        room(71250, THROWN)
        to(0.7); expect(steps()).toBe(1)
      end
    end)
  end)

  describe("4. only our own entry, and only for a real denizen", function()
    it("what else waits in the free queue stays: no clear is ever sent", function()
      waitingStep()
      send("queue add free diagnose")
      boss(); to(1.2); stunEnds()
      expect(table.concat(world.ran, "|")).toBe("stand|diagnose")
      expect(has(sent, "clearqueue")).toBeFalse()
      expect(has(sent, "cq ")).toBeFalse()
    end)
    it("our own hound or our mount walks in: the step stays", function()
      waitingStep()
      boss("77", "a shadow hound")
      mounts["78"] = true
      ataxia.denizensHere[78] = "a mountain bear" -- past the list's own filter
      to(1.2)
      expect(#sent).toBe(0)
      expect(M.explore.moving).toBeTrue()
      ataxia.denizensHere[79] = "a pit demon"
      M._exploreTick()
      expect(sent[1]).toBe("setalias lvmove stand")
    end)
    it("not stunned: he comes in and the step stays, as before", function()
      waitingStep()
      game(FREE)
      boss(); to(1.2)
      expect(#sent).toBe(0)
      expect(M.explore.moving).toBeTrue()
    end)
    it("the game said that the step ran: nothing to take back", function()
      waitingStep()
      game(RAN)
      boss(); to(1.2)
      expect(#sent).toBe(0)
      expect(M.explore.moving).toBeTrue()
    end)
    it("a step that is no single entry (NUMB first, then the step) is not touched", function()
      fresh()
      local numb = M._preNumb
      M._preNumb = function() return true end
      room(71250, THROWN); to(0.6)
      M._preNumb = numb
      expect(has(sent, "setalias lvmove stand/numb")).toBeTrue()
      game(STUNNED); sent = {}
      boss(); to(1.2)
      expect(#sent).toBe(0)
    end)
  end)

  describe("5. an escape, a tumble, a pull or another sender owns the move: hands off", function()
    local CASES = {
      { "the escape mode", function() ataxiaTemp.escapeMode = true end },
      { "the swarm's hold", function() ataxiaTemp.swarmHold = true end },
      { "a tumble in flight", function() ataxiaTemp.tumbleDir = "ne" end },
      { "a return home", function() ataxiaTemp.seclusionSentAt = clock end },
      { "a watched move", function() S._moveWatch = { dir = "ne", room = MAP.current, sentAt = clock } end },
      { "a swarm state", function() S.state = "recovering" end },
      { "a tactical move", function() M.explore.tacticalMove = true end },
      { "lava", function() ataxiaTemp.mnemLavaAt = clock end },
      { "we stand in another room already", function() M.explore.fromRoom = 71323 end },
      { "another move took the alias", function() ataxia_setChainAlias("lvmove", { "stand", "leap ne" }) end },
    }
    for _, c in ipairs(CASES) do
      it(c[1], function()
        waitingStep()
        c[2]()
        ataxia.denizensHere[23221] = "Ironbeard, the Magnanimous"
        sent = {}
        expect(M._stunTakeBack()).toBeFalse()
        expect(#sent).toBe(0)
        expect(M.explore.moving).toBeTrue()
        S._moveWatch = nil
      end)
    end
    it("the same call with none of them takes it back", function()
      waitingStep()
      ataxia.denizensHere[23221] = "Ironbeard, the Magnanimous"
      expect(M._stunTakeBack()).toBeTrue()
      expect(M._stunTakeBack()).toBeFalse() -- once
    end)
  end)

  -- Each tactic is run twice, stunned and not: the same lines go out and the same state stands.
  describe("6. the swarm's moves, the escapes and the chase do not ask for the stun", function()
    local function both(run)
      local out = {}
      for i = 1, 2 do
        fresh()
        MAP.onRoom(200, "before", { ne = 71250 }, nil)
        room(71250, { sw = 200, ne = 71323, w = 71240 })
        MAP.current = 71250
        MAP.rooms = { [200] = { visited = true, exits = { northeast = 71250 }, edges = {} }, [71250] = { visited = true, exits = { southwest = 200, west = 71240 }, edges = {} } }
        M.explore.fromRoom, M.explore.fromDir = 200, "ne" -- the way back that a pull needs
        if i == 1 then game(STUNNED) end
        sent = {}
        run()
        out[i] = table.concat(sent, "|") .. " # " .. tostring(S.state) .. " " .. tostring(M.explore.moving) .. " " .. tostring(M.explore.tacticalMove)
      end
      expect(out[1]).toBe(out[2])
      return out[1]
    end
    it("an escape (S._tacticalGo) goes out", function()
      expect(both(function() S.backShort = "sw"; S._tacticalGo("sw", "test") end):find("lvmove", 1, true) ~= nil).toBeTrue()
    end)
    it("the lava's way out goes out", function()
      expect(both(function() M.onLava("You splash into boiling lava!") end):find("queue addclear free lvmove", 1, true) ~= nil).toBeTrue()
    end)
    it("the chase of a boss that panicked goes out", function()
      expect(both(function()
        M._chaseRefusal, M._savedCR = function() return nil end, M._chaseRefusal
        M.onDenizenFled("northeast", "Ironbeard flees northeast.")
        M._chaseRefusal, M._savedCR = M._savedCR, nil
      end):find("setalias lvmove stand/ne", 1, true) ~= nil).toBeTrue()
    end)
    it("a crowd: the tick gives the swarm the same first look (the pull and the hit and run start there)", function()
      local out = both(function()
        ataxia.denizensHere = { [1] = "a pit demon", [2] = "a dream horror", [3] = "a sleek dirangi", [4] = "a sentry" }
        local cur = gmcp.Room.Info.num
        ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomClaimed, ataxiaTemp.denizensRoomAt = cur, cur, clock
        M._exploreTick()
      end)
      expect(out:find("# pulling", 1, true) ~= nil).toBeTrue()
    end)
    it("a tick that the swarm takes never comes to the hold", function()
      fresh()
      room(71250, THROWN); game(STUNNED)
      local real = S.onTick
      S.onTick = function() return true end
      rows = {}
      M._exploreTick()
      S.onTick = real
      expect(has(rows, "stunned: no step")).toBeFalse()
    end)
    it("in lava the sweep is not held", function()
      fresh()
      room(71250, THROWN); game(STUNNED)
      ataxiaTemp.mnemLavaAt = clock
      M._exploreTick()
      expect(has(rows, "stunned: no step")).toBeFalse()
    end)
  end)
end)

table.contains = savedContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
