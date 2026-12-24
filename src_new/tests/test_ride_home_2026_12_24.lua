-- test_ride_home_2026_12_24.lua -- the ride home (Homebound) and the hermit's fling (Seclusion): what is a landing, what is a refusal, and
-- what a package reload keeps. OURS, 2026-12-22 16:42:34 to 16:42:52 (wade 213, ripple 76, our last life of that wade): the game refused the ride
-- ("You must regain equilibrium first."), we came into the room next door, and it was read as home. The REAL map (005), explorer (008), swarm
-- (009) and queue helper (003) run on a clock; the lines go through the real trigger files, the rooms through all their gmcp.Room.Info handlers.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/"
local HUB, START, KILLERS, NEXT = 71781, 65900, 65911, 65912
local HOME, WHINNY = "Wading the Mnemosyne", "You hear the distant whinny of a wild horse and are carried through the ether back to your rune."
local EQ, STUN = "You must regain equilibrium first.", "You are too stunned to be able to do anything."
local RAN = "[System]: Running queued free command: LVMOVE"

local clock, sent, said, timers, timerId, handlers = 90000, {}, {}, {}, 0, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
leviEcho = function(_, t) said[#said + 1] = tostring(t) end
ataxia_boxEcho = nil
ataxia_isMaintainer = function() return true end
ataxia_decision = function(d) if type(d) == "table" then said[#said + 1] = tostring(d.reason or d.why or d.text) end end
raiseEvent = function() end
registerAnonymousEventHandler = function(name, fn)
  if name ~= "gmcp.Room.Info" and name ~= "gmcp.Room" then return 1 end
  -- One handler of each file and event, as after killAnonymousEventHandler: a second load replaces the first.
  local at = type(fn) == "function" and debug.getinfo(fn, "S")
  if at and at.source:find("mnemosyne/", 1, true) then
    local key = name .. at.source .. at.linedefined
    for _, h in ipairs(handlers) do if h.key == key then h.fn = fn; return 1 end end
    handlers[#handlers + 1] = { key = key, fn = fn }
  end
  return 1
end
killAnonymousEventHandler = function() return true end
tempTimer = function(t, fn) timerId = timerId + 1; timers[timerId] = { at = clock + t, fn = fn }; return timerId end
killTimer = function(id) if id then timers[id] = nil end return true end
tempRegexTrigger = function() return 1 end
killTrigger = function() return true end
function get_Battlerage() end
mnemSingleMinded, mnemHaemophiliac, mnemConvocation, mnemDeathsDemise, mnemRollHide = false, false, false, false, false
gmcp = { Room = { Info = { num = HUB, details = {} } }, Char = { Vitals = {}, Defences = {}, Status = {} } }
ataxia = { settings = { separator = "/", reporting = {} }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
bashStats = {}
ataxia_paused = function() return false end

local function loadAll(names) for _, p in ipairs(names) do dofile(SCR .. p) end end
local PACK = { "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua" }

local ok, err = pcall(function()
  loadAll({ "ataxia/003_Queueing_Related.lua", "misc_scripts/038_Own_Items.lua", "basher/001_Bashing_Functions.lua", "basher/003_Bash_Stats_Functions.lua" })
  loadAll(PACK)
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  M._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._roomHasDenizens = function() return false end
  M._denizenCount = function() return 0 end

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
  -- One line of the game, through the real patterns and bodies: the exits line, the answers to our moves, the answers to the return.
  local FILES = {}
  for _, f in ipairs({ "063_Room_Exits_Line.lua", "114_Escape_Move_Answer.lua", "175_Ride_Home_Answer.lua" }) do
    local h = assert(io.open(TRG .. f, "rb")); local src = h:read("*a"); h:close()
    FILES[#FILES + 1] = { pats = TL.patterns(TRG .. f), run = assert(loadstring(assert(src:match("%]%]%-%-\r?\n(.*)$")), f)) }
  end
  local function game(l)
    for _, f in ipairs(FILES) do
      line = l
      matches = { l, l:match("^%[System%]: %a+ (.+) to your ") or l:match("^(.+) was added to your "), l:match(" to your (.+) queue%.") }
      if TL.anyMatches(f.pats, l) then f.run() end
    end
    line, matches = nil, nil
  end
  local function room(num, name, exits)
    gmcp.Room.Info = { num = num, name = name, exits = exits or {}, details = { "indoors" } }
    for _, h in ipairs(handlers) do h.fn() end
  end
  local function count(c) local n = 0; for _, s in ipairs(sent) do if s == c then n = n + 1 end end return n end
  local RIDE, FLING, DOWN = "setalias lvmove stand/say ride home", "setalias lvmove stand/fling hermit at ground", "setalias lvmove stand/down"
  local function vit(hp, bal, eq)
    gmcp.Char.Vitals = { hp = tostring(hp * 130), maxhp = "13000", bal = bal or "1", eq = eq or "1" }
    ataxia.vitals = { hpp = hp, hp = hp * 130, maxhp = 13000, mp = 7000, maxmp = 7788, bleed = 0, bal = bal ~= "0", eq = eq ~= "0" }
  end
  local function queued(cmd) -- the game takes our entry
    game('Alias "lvmove" will now execute: "stand/' .. cmd .. '"')
    game("[System]: Queued free commands cleared.")
    game("[System]: Added LVMOVE to your free queue.")
  end
  -- Ripple 76: the sweep lays the raido (or the hermit) in the holding room, goes down, and walks to the killers.
  local function wade(kind)
    if M.explore.on then M._exploreStop("test") end
    if S._seclusionT then S._seclusionT = nil end
    MAP.drForce = nil
    clock, sent, said, timers = clock + 1000, {}, {}, {}
    ataxiaTemp = { mnemVisitRipple = 76 }
    ataxia.settings = { separator = "/", reporting = {} }
    ataxia.afflictions = {}
    mnemHomebound, mnemSeclusion = kind ~= "hermit", kind == "hermit"
    vit(100)
    S.onRipple(); MAP.reset()
    M.run = { ripple = 76, active = true }
    S.state, S._lastEmergencyAt, S._holdT, S._escapeT, S._moveWatch = "idle", nil, nil, nil, nil
    M.explore.on, M.explore.moving = true, false
    room(HUB, HOME, { d = START }); game("You see a single exit leading down.")
    M._exploreMove("d"); clock = clock + 1
    room(START, "Cavern path", { n = KILLERS }); clock = clock + 1
    M._exploreMove("n"); clock = clock + 1
    room(KILLERS, "Cavern bend", { s = START, e = NEXT }); clock = clock + 1
    timers = {}
    M.explore.moving = false
    sent, said = {}, {}
  end
  local function panic(eq, kind)
    vit(14, "1", eq)
    S.onVitals()
    queued(kind == "hermit" and "fling hermit at ground" or "say ride home")
  end
  local function done()
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    M._exploreStop("test")
    MAP.drForce, mnemHomebound, mnemSeclusion = nil, false, false
    timers = {}
  end

  describe("the landing of a ride home is home, not the next room (OURS, 2026-12-22 16:42:37.768)", function()
    it("a room next door is no landing: no step down there, and the ride that waits goes on and lands", function()
      wade()
      panic("0")
      expect(count(RIDE)).toBe(1)
      sent = {}
      room(NEXT, "Cavern courtyard", { w = KILLERS, n = 65913 })
      game("You see exits leading north and west.")
      expect(ataxiaTemp.seclusionSentAt ~= nil).toBeTrue()
      expect(ataxiaTemp.swarmHold).toBeTrue()
      expect(ataxiaTemp.escapeMode ~= nil and ataxiaTemp.escapeMode ~= false).toBeTrue()
      expect(MAP.current).toBe(NEXT) -- an ordinary arrival for the map
      vit(14, "1", "0")
      expect(S.onTick()).toBeTrue()
      pass(1)
      expect(#sent).toBe(0) -- no `cq all`, no step down, no tumble over the ride
      vit(14, "1", "1")
      game(RAN)
      room(HUB, HOME, {})
      game("You see a single exit leading down.")
      game(WHINNY)
      expect(count(DOWN)).toBe(1)
      expect(count("cq all")).toBe(1)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeTrue()
      done()
    end)

    it("the ride that was lost: the room next door gets no `go back down`, and the escape ladder has it back within one balance", function()
      wade()
      panic("0")
      pass(1)
      vit(14)
      game(RAN) -- it ran, and no line says what became of it
      sent = {}
      room(NEXT, "Cavern courtyard", { w = KILLERS })
      expect(count(DOWN)).toBe(0)
      pass(3.6)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeTrue() -- it ran: spent
      done()
    end)

    it("home by its number when the room has no name, and by the raido's own line when the number says nothing", function()
      wade()
      panic("1")
      game(RAN); room(HUB, nil, {})
      expect(count(DOWN)).toBe(1)
      wade()
      panic("1")
      game(RAN); room(99999, "Somewhere", {})
      expect(count(DOWN)).toBe(0)
      clock = clock + 0.005
      game(WHINNY)
      expect(count(DOWN)).toBe(1)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      wade()
      panic("1")
      game(RAN); room(99999, "Somewhere", {})
      game("You hear the distant whinny of a wild horse, and someone is gone.") -- another player's ride
      expect(count(DOWN)).toBe(0)
      done()
    end)

    it("under dementia the name and the number are inventions: the prose says home, and the map stands on its origin", function()
      for _, kind in ipairs({ "raido", "hermit" }) do
        for _, proof in ipairs(kind == "raido" and { "You see a single exit leading down.", WHINNY } or { "You see a single exit leading down." }) do
          wade(kind)
          MAP.drForce = true
          MAP.dr.x, MAP.dr.y = 2, 1
          panic("1", kind)
          expect(count(kind == "raido" and RIDE or FLING)).toBe(1)
          game(RAN)
          room(HUB, "A dark cave", { n = 1 }) -- the true number by chance: still no proof
          expect(count(DOWN)).toBe(0)
          expect(ataxiaTemp.seclusionSentAt ~= nil).toBeTrue()
          game("You see exits leading north and down.") -- a room of the grid with a way down
          expect(count(DOWN)).toBe(0)
          game(proof)
          expect(count(DOWN)).toBe(1)
          expect(MAP.current).toBe("dr:0,0")
          expect(ataxiaTemp.swarmHold).toBeNil()
          if proof ~= WHINNY then expect(MAP.rooms["dr:0,0"].exits.down ~= nil).toBeTrue() end
          done()
        end
      end
    end)

    it("our own move took the waiting ride out of the queue: the return is over, the next room is a room, and the raido is ours again", function()
      wade()
      panic("0")
      S._queueMove({ "stand", "e" })
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeNil()
      room(NEXT, "Cavern courtyard", { w = KILLERS })
      expect(count(DOWN)).toBe(0)
      done()
    end)
  end)

  describe("a refused ride goes again (OURS, 2026-12-22 16:42:34.609 to 37.332)", function()
    it("the replay: only the refusal of our own entry counts, and the ride is in the queue again at once", function()
      wade()
      vit(14); S.onVitals()                                       -- 34.454
      clock = clock + 0.155
      queued("say ride home")
      game(STUN)                                                  -- 34.609: it answers an attack, the ride had not run
      expect(count(RIDE)).toBe(1)
      clock = clock + 0.929
      game(RAN); game(EQ)                                         -- 35.538
      expect(count(RIDE)).toBe(2)
      expect(count("queue addclear free lvmove")).toBe(2)
      expect(count("cq all")).toBe(1)                             -- the re-send flushes nothing
      vit(14, "1", "0")
      queued("say ride home")
      clock = clock + 1.416
      game("[System]: Running queued equilibrium command: SAY SOMETHING"); game(STUN) -- 36.954: the words that the game had held
      expect(count(RIDE)).toBe(2)
      expect(S.rideInFlight()).toBeTrue()
      vit(14); clock = clock + 0.378
      game(RAN)                                                   -- 37.332: no longer stunned
      room(HUB, HOME, {}); game(WHINNY)
      expect(count(DOWN)).toBe(1)
      expect(ataxiaTemp.raidoUsed).toBeTrue()
      done()
    end)

    it("each refusal that we know, the hermit too", function()
      for _, kind in ipairs({ "raido", "hermit" }) do
        for _, l in ipairs({ EQ, STUN, "You are paralysed and unable to do that.", "You must regain balance first.", "You are recovering equilibrium and cannot move yet." }) do
          wade(kind)
          panic("1", kind)
          game(RAN); game(l)
          expect(count(kind == "raido" and RIDE or FLING)).toBe(2)
          done()
        end
      end
    end)

    it("two times more and no third; a ride that the game refused is not spent, and the next panic uses it", function()
      wade()
      panic("1")
      for n = 1, 3 do
        clock = clock + 0.4
        game(RAN); game(EQ)
        expect(count(RIDE)).toBe(math.min(n + 1, 3))
        if n < 3 then queued("say ride home") end
      end
      pass(0.01)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.swarmHold).toBeNil()
      expect(ataxiaTemp.escapeMode).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeNil()
      sent = {}
      clock = clock + 5
      vit(14); S.onVitals()
      expect(count(RIDE)).toBe(1)
      done()
    end)

    it("not past RIDE_MAX from the first send, and not when we can not speak", function()
      wade()
      panic("0")
      clock = clock + S.RIDE_MAX + 0.1
      game(RAN); game(EQ)
      expect(count(RIDE)).toBe(1)
      wade()
      panic("1")
      ataxia.afflictions.speechless = true
      game(RAN); game(EQ)
      expect(count(RIDE)).toBe(1)
      pass(0.01)
      expect(ataxiaTemp.raidoUsed).toBeNil()
      done()
    end)

    it("a line that did not follow our own entry is no refusal of it", function()
      wade()
      panic("1")
      game("[System]: Running queued balance command: LVBAL"); game("You must regain balance first.")
      expect(count(RIDE)).toBe(1)
      game(RAN)
      clock = clock + 0.3 -- past RIDE_ANSWER
      game(EQ)
      expect(count(RIDE)).toBe(1)
      wade()
      panic("1")
      game(RAN)
      game("[System]: Running queued balance command: LVBAL") -- the refusal answers this one
      game("You must regain balance first.")
      expect(count(RIDE)).toBe(1)
      wade()
      game(RAN); game(EQ) -- a step of the sweep, no return under way
      expect(count(RIDE)).toBe(0)
      done()
    end)

    it("an entry that never ran is given back; one that ran without an answer is spent, and so is one with no queue lines", function()
      wade()
      panic("0")
      pass(S.RIDE_MAX + 1) -- the balance never came
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeNil()
      wade()
      panic("1")
      game(RAN)
      pass(4)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeTrue()
      wade()
      vit(14); S.onVitals() -- CONFIG SHOWQUEUEALERTS OFF
      pass(4)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      expect(ataxiaTemp.raidoUsed).toBeTrue()
      -- The hermit's late landing has no line of its own, so a fling that may still wait is not given back.
      wade("hermit")
      panic("0", "hermit")
      pass(S.RIDE_MAX + 1)
      expect(ataxiaTemp.seclusionUsed).toBeTrue()
      done()
    end)

    it("given back two times in a ripple at most, and a ride that lands late is spent after all", function()
      wade()
      for n = 1, 3 do
        sent = {}
        panic("0")
        expect(count(RIDE)).toBe(1)
        pass(S.RIDE_MAX + 5)
        expect(ataxiaTemp.raidoUsed).toBe(n > S.RIDE_BACKS and true or nil)
      end
      wade()
      panic("0")
      pass(S.RIDE_MAX + 1)
      expect(ataxiaTemp.raidoUsed).toBeNil()
      game(RAN); room(HUB, HOME, {}); game(WHINNY)
      expect(ataxiaTemp.raidoUsed).toBeTrue()
      done()
    end)

    it("it ran and no line answered (stupidity ate the words): a stun after it holds nothing back", function()
      wade()
      panic("1")
      clock = clock + 0.25
      game(RAN)
      ataxia.afflictions.stun = true
      clock = clock + 0.2; S.onVitals()
      expect((S.rideWaits())).toBeTrue() -- the refusal can still come
      clock = clock + 0.1; S.onVitals()
      expect((S.rideWaits())).toBeFalse()
      expect(S.rideInFlight()).toBeFalse()
      done()
      wade("hermit") -- its landing time is not known: the sweep waits its 3 s
      panic("1", "hermit")
      game(RAN); clock = clock + 0.5
      expect((S.rideWaits())).toBeFalse()
      expect(S.rideInFlight()).toBeTrue()
      done()
    end)

    it("sent again at 6 s, the equilibrium back at 9.2: the ladder leaves it alone, and the landing counts", function()
      wade()
      panic("0")
      clock = clock + 6
      vit(14, "1", "1"); game(RAN); game(EQ)
      expect(count(RIDE)).toBe(2)
      queued("say ride home")
      vit(14, "1", "0")
      sent = {}
      for _ = 1, 6 do clock = clock + 0.5; S.onVitals(); S.onTick() end
      expect(#sent).toBe(0) -- no `cq all`, no tumble
      expect((S.rideWaits())).toBeTrue()
      vit(14); clock = clock + 0.4
      game(RAN); room(HUB, HOME, {}); game(WHINNY)
      expect(count(DOWN)).toBe(1)
      expect(ataxiaTemp.seclusionSentAt).toBeNil()
      done()
    end)

    it("the Added and Running lines of an older step are not the ride's; one second after a re-send the ride is in flight", function()
      wade()
      vit(14); S.onVitals()
      game('Alias "lvmove" will now execute: "stand/n"') -- the sweep's own step, its lines come late
      game("[System]: Added LVMOVE to your free queue."); game(RAN)
      clock = clock + 1
      expect(ataxiaTemp.rideTry.ran).toBeNil()
      done()
      wade()
      panic("0")
      clock = clock + 5
      vit(14); game(RAN); game(EQ)
      queued("say ride home")
      ataxiaTemp.rideDownAt = nil
      clock = clock + 1
      expect(S.rideInFlight()).toBeTrue()
      done()
    end)

    it("a stun keeps the ride waiting, as a lost balance does", function()
      wade()
      panic("1")
      ataxia.afflictions.stun = true
      sent = {}
      for _ = 1, 8 do clock = clock + 0.5; S.onVitals(); S.onTick() end
      expect(#sent).toBe(0)
      expect((S.rideWaits())).toBeTrue()
      done()
    end)
  end)

  describe("the raido and the hermit survive a package reload in their own ripple (OURS, 2026-12-22 09:26:32, wade 213, ripple 55)", function()
    it("the package loads again: the next panic rides home, and the next step down lays nothing twice", function()
      for _, kind in ipairs({ "raido", "hermit" }) do
        wade(kind)
        loadAll(PACK)
        M._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
        room(KILLERS, "Cavern bend", { s = START, e = NEXT })
        sent = {}
        panic("1", kind)
        expect(count(kind == "raido" and RIDE or FLING)).toBe(1)
        game(RAN); room(HUB, HOME, {})
        expect(count(DOWN)).toBe(1)
        for _, c in ipairs(sent) do expect(c:find("sketch raido", 1, true) or c:find("activate hermit", 1, true)).toBeNil() end
        done()
      end
    end)

    it("a reload in another ripple, a new ripple and a new visit clear them", function()
      wade()
      expect(ataxiaTemp.raidoRipple).toBe(76)
      ataxiaTemp.mnemVisitRipple = 77
      loadAll(PACK)
      expect(ataxiaTemp.raidoRipple).toBeNil()
      wade()
      MAP.onRipple(77)
      expect(ataxiaTemp.raidoRipple).toBeNil()
      wade()
      MAP._wasInMnem = false -- out of the Mnemosyne and in again
      room(HUB, HOME, {})
      expect(ataxiaTemp.raidoRipple).toBeNil()
      done()
    end)

    it("after a restart of Mudlet nothing is laid as far as we know: no ride, no error, and the next descent lays it", function()
      wade()
      ataxiaTemp = {}
      loadAll(PACK)
      vit(14); S.onVitals()
      expect(count(RIDE)).toBe(0)
      vit(100)
      clock = clock + 10
      room(HUB, HOME, { d = START })
      M._exploreMove("d")
      expect(count("setalias lvmove stand/sketch raido on ground")).toBe(1)
      done()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
