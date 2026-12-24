-- test_explorer_downtime_2026_12_14.lua -- the downtime between rooms in a ripple (the maintainer, 2026-12-14:
-- "do what is best to clean up the downtime in ripples"; his goal: less downtime, never at the cost of survival).
-- Measured in our wade of 2026-12-11 (81 ripples) and the decision logs of 2026-12-11 and 2026-12-14
-- (.claude/projects/mnemosyne/07-explorer.md, "Downtime between rooms"):
--   1. the first step after a fight took about 5.5 s in about half the cases: queued off balance, a clear of the
--      free queue took it (the gold trigger's `queue addclear free`), and only MOVE_TIMEOUT (5 s) noticed;
--   2. a glance sent off balance gave no exits line and burned GLANCE_TIMEOUT (1 s).
-- The review of b9116afe (Gemini): a lost step goes back to the TICK, so every hold, the lava crossing's gate,
-- the pauses and the swarm decide first; paralysis is a wait, not a loss; one gold entry at a time; a stale
-- glance wait starts again.
-- The REAL map (005), explorer (008), swarm (009), 038 and the triggers run; only the world (vitals, sends,
-- timers) is stubbed.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said, timers, ticks = 80000, {}, {}, {}, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function() end
tempTimer = function(t, fn) timers[#timers + 1] = { t = t, fn = fn }; return #timers end
killTimer = function() return true end
function get_Battlerage() end
gmcp = { Room = { Info = { num = 100, details = {} } },
         Char = { Vitals = { hp = 13000, maxhp = 13277, bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 98, hp = 13000, maxhp = 13277 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function load(path)
  local okL, errL = pcall(dofile, SCR .. path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end

local function count(frag)
  local n = 0
  for _, c in ipairs(sent) do if c:find(frag, 1, true) then n = n + 1 end end
  return n
end
local function saidHas(frag)
  for _, c in ipairs(said) do if c:find(frag, 1, true) then return true end end
  return false
end

-- Run one trigger file with `line`/`matches` set, and put the globals back.
local function runTrigger(path, text, caps)
  local realL, realM = line, matches
  line, matches = text, caps or { text }
  local okT, errT = pcall(dofile, TRG .. path)
  line, matches = realL, realM
  if not okT then error(errT, 0) end
end

local ADDED = "[System]: Added LVMOVE to your free queue."   -- the game's form: kb/raw/live/wall_mountjump_2026-12-02.txt
local RAN = "[System]: Running queued free command: LVMOVE"
local SPLASH = "You splash into boiling lava!"                -- seen live 2026-12-14

local ok, err = pcall(function()
  load("ataxia/003_Queueing_Related.lua")
  load("misc_scripts/038_Own_Items.lua")
  load("mnemosyne/005_Ripple_Map.lua")
  load("mnemosyne/008_Explorer.lua")
  load("mnemosyne/009_Swarm_Tactics.lua")
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._scheduleTick = function(d) ticks[#ticks + 1] = d or 0.5 end
  local denizens = false
  M._roomHasDenizens = function() return denizens end
  M._denizenCount = function() return denizens and 1 or 0 end

  local function vitals(bal, eq) gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = bal, eq end

  local function fresh(glance)
    S.onRipple()
    MAP.reset()
    M.run = { ripple = 7 }
    ataxiaTemp = {}
    sent, said, timers, ticks = {}, {}, {}, {}
    clock = 80000
    denizens = false
    vitals("1", "1")
    ataxia.vitals = { hpp = 98, hp = 13000, maxhp = 13277 }
    ataxia.afflictions = {}
    M.explore.on, M.explore.moving, M.explore.tacticalMove = true, false, false
    M.explore.pausedAtBoon, M.explore.sweptPause, M.explore._sweptTries = false, nil, nil
    M.explore.hunting, M.explore.patrolLoops, M.explore.patrolQueue = false, 0, nil
    M.explore.glance = nil
    ataxia.settings.reporting = { glance = glance and true or false }
    S.state = "idle"
    MAP.onRoom(100, "A quiet hall.", { north = 101 }, nil)
  end

  -- Run the step watch's timer while it is armed, `secs` seconds of game time in its own slices.
  local function runFor(secs)
    local stop = clock + secs
    while clock < stop do
      local id = M._explMoveT
      if not id or not timers[id] or clock + timers[id].t > stop + 1e-9 then return end
      clock = clock + timers[id].t
      local fn = timers[id].fn
      M._explMoveT = nil
      fn()
    end
  end

  -- A step off balance that the game took, then balance back: the moment a clear would have taken it.
  local function waitingStep()
    fresh(false)
    vitals("0", "1")
    M._exploreMove("n")
    M._stepQueueLine(ADDED)
    vitals("1", "1")
    expect(count("queue addclear free lvmove")).toBe(1)
  end

  describe("1. the gold that drops never clears the free queue, and queues one entry at a time", function()
    it("clean-up/004 on a spill line: one `queue add eqbal`, no clear", function()
      sent = {}
      ataxiaTemp = {}
      local realT, realP, realF, realB = target, ataxia_paused, found_target, bashConsoleEcho
      target, found_target = 5, nil
      ataxia_paused = function() return false end
      bashConsoleEcho = function() end
      local okT, errT = pcall(function()
        runTrigger("clean-up/004_Gold_Dropped.lua", "A large pile of sovereigns spills from the corpse.")
        ataxia_queueGold("get gold") -- a second asker of the same moment (the trigger undead/002 was one, until v4.7.806)
      end)
      target, ataxia_paused, found_target, bashConsoleEcho = realT, realP, realF, realB
      if not okT then error(errT, 0) end
      expect(#sent).toBe(1)
      expect(sent[1]:sub(1, 24)).toBe("queue add eqbal get gold")
      expect(count("addclear")).toBe(0)
      clock = clock + 4                                   -- that entry ran or was wiped
      expect((ataxia_queueGold("get gold"))).toBeTrue()
      expect(sent[2]).toBe("queue add eqbal get gold")
    end)
  end)

  describe("2. a step that a queue clear took goes back to the tick 1.5 s after we can move", function()
    it("off balance at the send, taken, then cleared: decided again at 1.5 s of balance, before MOVE_TIMEOUT", function()
      fresh(false)
      vitals("0", "1")                              -- the kill took the balance
      M._exploreMove("n")
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(M._stepQueueLine(ADDED)).toBeTrue()  -- it waits in the free queue
      runFor(1.0)                                   -- balance still down: it waits
      expect(count("queue addclear free lvmove")).toBe(1)
      vitals("1", "1")                              -- balance back; a clear had taken the step
      runFor(1.25)
      expect(count("queue addclear free lvmove")).toBe(1) -- 1.25 s is not yet 1.5
      runFor(0.5)
      expect(count("queue addclear free lvmove")).toBe(2) -- the tick sent the step again
      expect(clock - 80000 < 5).toBeTrue()
      expect(saidHas("left the queue without running")).toBeTrue()
      expect(M.explore.moving).toBeTrue()
      expect(ataxiaTemp.mnemStepLost.n).toBe(1)
    end)

    it("a step that ran is never sent twice: the arrival or MOVE_TIMEOUT decides, as before", function()
      waitingStep()
      expect(M._stepQueueLine(RAN)).toBeTrue()
      runFor(4.5)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("no Added line (queue alerts off): nothing early", function()
      fresh(false)
      M._exploreMove("n")
      runFor(4.5)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("paralysed with balance and equilibrium: the step waits, it is not lost", function()
      waitingStep()
      ataxia.afflictions.paralysis = true
      runFor(4.5)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(saidHas("left the queue")).toBeFalse()
    end)

    it("the hold sees it first: bleeding 40 (the maintainer's rule, no step at 30+) sends nothing", function()
      waitingStep()
      ataxia.vitals.bleed = 40
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(saidHas("left the queue without running")).toBeTrue()
      expect(M.explore.moving).toBeFalse()
    end)

    it("the pause sees it first: at the boon screen nothing is sent", function()
      waitingStep()
      M.explore.pausedAtBoon = true
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("a denizen came in: the tick fights here, no step", function()
      waitingStep()
      denizens = true
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(M.explore.moving).toBeFalse()
    end)

    it("an escape or the swarm owns the move: the watch stops, MOVE_TIMEOUT keeps it, nothing sent", function()
      waitingStep()
      ataxiaTemp.escapeMode = true
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(ataxiaTemp.mnemStep).toBeNil()
      expect(timers[M._explMoveT].t > 2).toBeTrue()   -- the old timeout, the rest of 5 s from the send
      fresh(false)
      vitals("0", "1")
      M._exploreMove("n")
      M._stepQueueLine(ADDED)
      vitals("1", "1")
      S.state = "recovering"
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("the same room twice: the third step keeps the old timeout (no loop)", function()
      waitingStep()
      runFor(1.75)
      M._stepQueueLine(ADDED)
      runFor(1.75)
      expect(count("queue addclear free lvmove")).toBe(3)
      expect(ataxiaTemp.mnemStepLost.n).toBe(2)
      expect(ataxiaTemp.mnemStep).toBeNil()          -- not watched
    end)

    -- OURS, 2026-12-23, part 2 of the Serpent wade: refused at 16:03:58.582, sent again at 16:04:03.450.
    local HASTY, FULL = "Now now, don't be so hasty!", "[System]: Your queue is full."
    it("refused for its speed: the tick decides again after half a second, not after five", function()
      fresh(false)
      M._exploreMove("n")
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", ADDED, { ADDED, "LVMOVE", "free" })
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", RAN)
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", HASTY)
      runFor(0.4)
      expect(count("queue addclear free lvmove")).toBe(1)
      runFor(0.4)
      expect(count("queue addclear free lvmove")).toBe(2)
      expect(clock - 80000 < 1).toBeTrue()
      expect(saidHas("was refused (the game wants a slower step)")).toBeTrue()
    end)

    it("refused and then through after all (the room changed): nothing is sent again", function()
      fresh(false)
      M._exploreMove("n")
      M._stepQueueLine(ADDED); M._stepQueueLine(RAN); M._stepQueueLine(HASTY)
      MAP.current = 101
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("a denizen came in meanwhile: the tick sees it first, no step", function()
      fresh(false)
      M._exploreMove("n")
      M._stepQueueLine(ADDED); M._stepQueueLine(RAN); M._stepQueueLine(HASTY)
      denizens = true
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
      expect(M.explore.moving).toBeFalse()
    end)

    it("a full queue: the step goes at the balance, not after five seconds", function()
      fresh(false)
      vitals("0", "1")
      M._exploreMove("n")
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", FULL)
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1) -- the balance is still down
      vitals("1", "1")
      runFor(0.3)
      expect(count("queue addclear free lvmove")).toBe(2)
      expect(saidHas("was refused (the queue was full)")).toBeTrue()
    end)

    it("another command met the full queue: our step was added after it and is not sent twice", function()
      fresh(false)
      M._exploreMove("n")
      M._stepQueueLine(FULL); M._stepQueueLine(ADDED); M._stepQueueLine(RAN)
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
      fresh(false)
      vitals("0", "1")
      M._exploreMove("n") -- in the queue, it waits for the balance
      M._stepQueueLine(ADDED)
      expect(M._stepQueueLine(FULL)).toBeFalse()
      vitals("1", "1")
      M._stepQueueLine(RAN)
      runFor(2)
      expect(count("queue addclear free lvmove")).toBe(1)
    end)

    it("the trigger's own patterns take both lines", function()
      local TL = dofile("src_new/tests/trigger_lib.lua")
      local pats = TL.patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/114_Escape_Move_Answer.lua")
      expect(TL.anyMatches(pats, HASTY)).toBeTrue()
      expect(TL.anyMatches(pats, FULL)).toBeTrue()
      expect(TL.anyMatches(pats, "You are hasty.")).toBeFalse()
    end)

    it("neither line does anything without a step of ours, or before the step ran", function()
      fresh(false)
      expect(M._stepQueueLine(HASTY)).toBeFalse()
      expect(M._stepQueueLine(FULL)).toBeFalse()
      M._exploreMove("n")
      expect(M._stepQueueLine(HASTY)).toBeFalse()
    end)

    it("trigger mnemosyne/114 hands both lines to the step watch", function()
      fresh(false)
      M._exploreMove("n")
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", ADDED, { ADDED, "LVMOVE", "free" })
      expect(ataxiaTemp.mnemStep.added).toBe(clock)
      runTrigger("mnemosyne/114_Escape_Move_Answer.lua", RAN)
      expect(ataxiaTemp.mnemStep.ran).toBe(clock)
    end)
  end)

  describe("4. a glance waits for balance and equilibrium", function()
    it("off balance: no glance yet, a short tick; with balance back the glance goes", function()
      fresh(true)
      vitals("0", "1")
      M._exploreTick()
      expect(count("glance ")).toBe(0)
      expect(ticks[#ticks]).toBe(0.25)
      expect(saidHas("glance n waits for our balance")).toBeTrue()
      clock = clock + 0.5
      vitals("1", "1")
      M._exploreTick()
      expect(count("glance north")).toBe(1)
    end)

    it("still off balance after 4 s of waiting: the glance goes anyway (the old way)", function()
      fresh(true)
      vitals("0", "0")
      for _ = 1, 16 do M._exploreTick(); clock = clock + 0.25 end
      expect(count("glance ")).toBe(0)
      M._exploreTick()
      expect(count("glance north")).toBe(1)
    end)

    it("a wait broken by a fight starts again: an old wait never sends the glance off balance", function()
      fresh(true)
      vitals("0", "1")
      M._exploreTick()                               -- the wait starts
      denizens = true
      clock = clock + 5                              -- a fight of 5 s; the tick returns above the glance
      M._exploreTick()
      denizens = false
      M._exploreTick()                               -- off balance after the fight
      expect(count("glance ")).toBe(0)
      expect(ataxiaTemp.mnemGlanceDefer.at).toBe(clock)
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
