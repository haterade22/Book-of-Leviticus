-- test_offence_ran_2026_12_22.lua -- the Shaman's cycle, the Serpent's one-shots and the Apostate's DISFIGURE latch.
--
-- The Shaman's jinx and swiftcurse (028), and the Serpent's DISPEL, opener, voyria impulse and stupidity impulse (002) were
-- marked as done when their round was BUILT. A second press before the balance is back replaces the waiting round, and an
-- absent target, a lock break or a hold sends nothing: the ability was then marked and never went out. They count when they
-- RAN now (ataxia/015, ataxiaRoundMark). The Apostate's latch opens again for a new target and for a new curse word.
-- The REAL scripts, the real send wrapper and the real trigger bodies run here. Every global that this file changes is
-- restored at the end.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains, realClock = table.contains, os.clock

local okFile, errFile = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

table.contains = tableContains or function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

local now = 1000
getEpoch = function() return now end
tempTimer, killTimer = function() return 1 end, function() end
local triggers, killed = {}, {}
tempTrigger = function(pat, fn) triggers[#triggers + 1] = { pat = pat, fn = fn }; return #triggers end
killTrigger = function(id) killed[id] = true end
tempRegexTrigger, tempAlias, killAlias = tempTrigger, nil, nil
cecho, decho, echo, ataxiaEcho, deleteLine = function() end, function() end, function() end, function() end, function() end
raiseEvent, sendGMCP = function() end, function() end
isTargeted = function(n) return type(n) == "string" and type(target) == "string" and n:lower() == target:lower() end
ataxiaBasher, ataxiaWhy, ataxiaLeave, reboundHold = { enabled = false }, nil, nil, nil
ataxia_silenceFilter, ataxia_cheeseShieldFilter = nil, nil
ataxia_needLockBreak, ataxia_lockBreak, ataxia_canActive = nil, nil, nil
ataxiaGroupLock, partyrelay, tdeliverance, ataxiaOpponent, ataxiaNDB, zgui = nil, nil, nil, nil, nil, nil
ataxiaNDB_getClass = function() return "Blademaster" end
affConfigV3 = nil
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, playersHere = {} }
ataxiaTemp, tAffs, lb, tBals, affTimers = { tarAffTimers = {} }, {}, {}, { timers = {} }, {}
gmcp = { Char = { Status = {}, Vitals = {} } }
target = "Grulk"
Algedonic = { Echo = function() end }

ataxia_sendWrapped, ataxia_rawSend = nil, nil
local wire, handlers = {}, {}
registerAnonymousEventHandler = function(event, fn)
  handlers[event] = handlers[event] or {}
  table.insert(handlers[event], fn)
  return #handlers[event]
end
killAnonymousEventHandler = function() end
local function fire(event, ...) for _, fn in ipairs(handlers[event] or {}) do if type(fn) == "function" then fn(event, ...) end end end
send = function(cmd) wire[#wire + 1] = cmd end
ataxiaRoundMark, serpent, shamanOffense, apostate, pariah = nil, nil, nil, nil, {}
for _, f in ipairs({ "ataxia/017_Affliction_Management.lua", "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
                     "ataxia/affliction_tracking_core/008_V3_Integration.lua", "ataxia/ataxia/007_Pariah_things.lua",
                     "ataxia/ataxia/001_Default_Curing_Prios.lua", "ataxia/ataxia/003_Queueing_Related.lua",
                     "ataxia/misc_scripts/031_Traits.lua", "ataxia/ataxia/015_Round_Marks.lua",
                     "levi_scripts/serpent/002_Serpent_Offense.lua", "levi_scripts/shaman/028_Shaman_Offense.lua",
                     "levi_scripts/apostate/015_CC_Apostate.lua" }) do
  dofile(LEVI .. f)
end
local shieldFilter = ataxia_proneShieldFilter
combatQueue = function() return "" end
queue_Scan, deleteFull = function() end, function() end
checkTargetLocks = function() end
getLockingAffliction = function(kind) return kind == "name" and "paralysis" or "paralyse" end
ataxia_wantClumsiness = function() return false end

-- A line of the game through the trigger's own pattern, then its body.
local function line(file, text)
  matches = assert(TL.captures(TL.patterns(TRIG .. file), text), "no pattern of " .. file .. " reads: " .. text)
  body(TRIG .. file)()
end
local function ran(cmd, q)
  line("clean-up/001_Queue_Scanning.lua", "[System]: Running queued " .. (q or "free") .. " command: " .. cmd:upper())
end
local function vitals(bal, eq)
  gmcp.Char.Vitals = { bal = bal, eq = eq or "1" }
  ataxia.vitals.bal, ataxia.vitals.eq = bal == "1", (eq or "1") == "1"
  fire("gmcp.Char.Vitals")
end
curseConvert = function(c) return c end
local affs = {}
local function setAffs(...)
  affs = {}
  for _, a in ipairs({ ... }) do affs[a] = 1 end
end
haveAff = function(a) return (affs[a] or 0) >= 0.3 end
haveAffV3 = function(a, th) return (affs[a] or 0) >= (th or 0.3) end
getAffProbabilityV3 = function(a) return affs[a] or 0 end

local function fresh(class, sep)
  now = now + 1000
  wire, triggers, killed = {}, {}, {}
  target, engaged = "Grulk", true
  tAffs, ataxiaTemp = {}, { tarAffTimers = {} }
  tBals = { tree = true, focus = true, timers = {} }
  setAffs()
  ataxia.settings = { separator = sep or ";" }
  ataxia.vitals = { bal = true, eq = true, class = 0 }
  ataxia.afflictions, ataxia.playersHere, ataxia.denizensHere = {}, { "Grulk", "Cid" }, { "a baalzadeen", "a fiendish nightmare" }
  ataxia.defences, ataxia.retardation = {}, nil
  ataxia_needLockBreak, ataxia_proneShieldFilter = nil, nil
  gmcp = { Char = { Status = { class = class }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = { num = 1 } } }
  ataxia_isClass = function(c) return c:lower() == class:lower() end
  lb = { Grulk = { hits = {} }, Cid = { hits = {} } }
end
local function has(s, part) return s ~= nil and s:find(part, 1, true) ~= nil end

-- What the last press delivered: the alias body, or the whole line. nil: the press sent no round.
local function round(press)
  local n = #wire
  press()
  local out
  for i = n + 1, #wire do if wire[i]:find("queue addclear", 1, true) then out = wire[i] end end
  if not out then return nil end
  local a = ataxiaTemp.roundSend and ataxiaTemp.roundSend.aliases[out:match("^queue %S+ %S+ (.+)$")]
  return a and a.text or out
end

-- ---------------------------------------------------------------------------------------------
shaman = { spiritisbound = function() return false end }
local function shm(mode)
  fresh("Shaman")
  shamanOffense.reset()
  shamanOffense.state.mode, shamanOffense.state.spiritWarningShown = mode, true
  shamanOffense.state.dollTarget, shamanOffense.state.relapseFor = "Grulk", "Grulk"
  curseCharge = 5
  ataxiaTemp.canJinx = true
end
local function sham() return round(function() now = now + 2; shamanOffense.dispatch() end) end
local JINXED = "Summoning your malign power, you direct a twin assault of the curses impatience and asthma at %s."
-- The jinx ran, and the game's line took its charge (jinx/002).
local function jinxRan() ran("lvfree"); ataxiaTemp.canJinx = false end

for _, mode in ipairs({ "lock", "bleed" }) do
  describe("ran: the Shaman's " .. mode .. " cycle", function()
    -- Break-back: `shamanOffense.state.swiftFired = true` back in the builder: press 2 is a regular curse.
    it("a replaced swiftcurse goes again; its run line ends it", function()
      shm(mode)
      expect(has(sham(), "stand/jinx ")).toBeTrue()
      jinxRan()
      expect(has(sham(), "swiftcurse Grulk ")).toBeTrue()
      setAffs("paralysis")                            -- another first curse, so no repeat of the same round
      expect(has(sham(), "swiftcurse Grulk ")).toBeTrue()
      expect(shamanOffense.state.swiftFired).toBeFalse()
      ran(wire[#wire]:match("^queue %S+ %S+ (.+)$"))
      expect(shamanOffense.state.swiftFired).toBeTrue()
      local r = sham()
      expect(has(r, "swiftcurse")).toBeFalse()
      expect(has(r, "curse Grulk ")).toBeTrue()
    end)
    -- Break-back: `jinxUsedThisCycle = true` back in the builder: the swiftcurse goes with no jinx before it.
    it("a jinx that never left opens no swiftcurse", function()
      shm(mode)
      ataxia.playersHere = {}
      expect(sham()).toBeNil()
      ataxia.playersHere = { "Grulk" }
      ataxia_needLockBreak = function() return true end
      expect(sham()).toBeNil()
      ataxia_needLockBreak = nil
      ataxiaTemp.canJinx = false                      -- the charge dissipated (jinx/002)
      expect(has(sham(), "swiftcurse")).toBeFalse()
      expect(shamanOffense.state.jinxUsedThisCycle).toBeFalse()
    end)
    it("no run line: our balance going down ends each one", function()
      shm(mode); sham()
      vitals("0"); vitals("1")
      expect(shamanOffense.state.jinxUsedThisCycle).toBeTrue()
      ataxiaTemp.canJinx = false
      expect(has(sham(), "swiftcurse Grulk ")).toBeTrue()
      vitals("0"); vitals("1")
      expect(has(sham(), "swiftcurse")).toBeFalse()
    end)
    -- Break-back: the cycleLine call out of trigger shaman/002, then out of shaman/012.
    it("the game's own lines end each one, with no run line and no balance change", function()
      shm(mode); sham()
      line("shaman/002_Jinx.lua", JINXED:format("Cid"))
      expect(shamanOffense.state.jinxUsedThisCycle).toBeFalse()
      line("shaman/002_Jinx.lua", JINXED:format("Grulk"))
      expect(shamanOffense.state.jinxUsedThisCycle).toBeTrue()
      ataxiaTemp.canJinx = false
      setAffs()
      sham()
      line("shaman/012_Swiftcurse_Charges.lua", "The swiftcurse is empowered with another 4 curses.")
      expect(shamanOffense.state.swiftFired).toBeTrue()
    end)
    it("raw delivery: the jinx went at once behind the stand; a swiftcurse alone waits for its run line", function()
      shm(mode); ataxia.settings.roundDelivery = { shaman = "raw" }
      sham()
      expect(shamanOffense.state.jinxUsedThisCycle).toBeTrue()
      ataxiaTemp.canJinx = false
      local r = sham()
      expect(shamanOffense.state.swiftFired).toBeFalse()
      ran(r:match("^queue %S+ %S+ (.+)$"))
      expect(shamanOffense.state.swiftFired).toBeTrue()
    end)
    -- Break-back: the two flags out of dispatch's target change: Cid's first round is a swiftcurse.
    it("a new target starts a new cycle, and a late run line of the old round marks nothing", function()
      shm(mode); sham(); jinxRan()
      expect(shamanOffense.state.jinxUsedThisCycle).toBeTrue()
      sham()                                          -- the swiftcurse waits
      target, shamanOffense.state.dollTarget = "Cid", "Cid"
      ran(wire[#wire]:match("^queue %S+ %S+ (.+)$"))
      expect(shamanOffense.state.swiftFired).toBeFalse()
      expect(has(sham(), "swiftcurse")).toBeFalse()
    end)
  end)
end

-- ---------------------------------------------------------------------------------------------
local function snake(sep)
  fresh("Serpent", sep)
  fire("changed target")
  ataxia.settings.serpentopener = "never"
  serpent.config.useBowOpener, serpent.config.useExitBlock = "runner", false
  serpent.config.useSigils, serpent.config.hypnosisRider = false, false
  serpent.hypnosis.mode = "fratricide"
  Rebounding, Shielded, classDetect, tarClass = false, false, nil, nil
  hypSeal2, snapped, tpinshot, hSuggRequest, hSuggActive = nil, nil, nil, "", ""
  serpOffenseMode, serpStrategy = "lock", "lock"
  serpent.state.groupPress = false
end
-- One press; past ATTACK_NO_SPEND (1.5 s), so a round that spent no balance is sent again.
local function ek() return round(function() now = now + 2; serp_ekanelia_offense() end) end
-- The lock is on and no barrier is up: the voyria impulse's round.
local function truelocked()
  setAffs("anorexia", "asthma", "slickness", "impatience", "paralysis")
end

describe("ran: the Serpent's DISPEL and opener", function()
  -- Break-back: `serpent.state.dispelSent = true` back in buildRound: press 2 has no DISPEL.
  it("a replaced first round carries DISPEL again; its run line ends it", function()
    snake(); vitals("1", "0")
    expect(has(ek(), "queue addclear freestand dispel Grulk;")).toBeTrue()
    expect(has(ek(), "dispel Grulk")).toBeTrue()
    ataxia_roundHeld("dispel Grulk", "freestand")       -- "[System]: Added DISPEL ..." (trigger 114): it only waits
    expect(serpent.state.dispelSent).toBeFalse()
    vitals("1")
    ran("dispel Grulk", "freestand")
    expect(serpent.state.dispelSent).toBeTrue()
    expect(has(ek(), "dispel")).toBeFalse()
  end)
  it("no run line: our balance going down ends it; the other separator is read too", function()
    snake("::")
    expect(has(ek(), "dispel Grulk::")).toBeTrue()
    vitals("0"); vitals("1")
    expect(serpent.state.dispelSent).toBeTrue()
    expect(serpent.state.firstAttack).toBeFalse()
    expect(has(ek(), "dispel")).toBeFalse()
  end)
  -- Break-back: `serpent.state.firstAttack = false` back in buildRound: press 2 has no PINSHOT.
  it("a hold drops the first round: the next one has DISPEL, PINSHOT and the sigils", function()
    snake(); ataxia.settings.serpentopener = "always"; serpent.config.useSigils = true
    ataxia_proneShieldFilter = function() return "" end
    expect(ek()).toBeNil()
    expect(serpent.state.firstAttack).toBeTrue()
    ataxia_proneShieldFilter = shieldFilter
    local r = ek()
    expect(has(r, "dispel Grulk")).toBeTrue()
    expect(has(r, "pinshot Grulk foot")).toBeTrue()
    expect(has(r, "drop incandescent sigil")).toBeTrue()
    -- They went raw behind the first command: done. The DISPEL is the queued one: it waits for its run line.
    expect(serpent.state.firstAttack).toBeFalse()
    expect(serpent.state.sigilDeployed).toBeTrue()
    expect(serpent.state.dispelSent).toBeFalse()
    expect(has(ek(), "pinshot")).toBeFalse()
  end)
  -- Break-back: the queue command read only at the start of the line (ataxia/015): the DISPEL is never marked.
  it("attack first, prone: a raw stand goes in front, and the queued DISPEL still ends on its run line", function()
    snake(); ataxia.settings.serpentattackfirst = true; ataxia.afflictions.prone = true
    expect(has(ek(), "stand;queue addclear freestand dispel Grulk;")).toBeTrue()
    expect(serpent.state.dispelSent).toBeFalse()
    expect(serpent.state.firstAttack).toBeFalse()     -- the attack went raw behind it
    ran("dispel Grulk", "freestand")
    expect(serpent.state.dispelSent).toBeTrue()
  end)
  it("a new target: DISPEL is due again, and the old round's run line does not end it", function()
    snake(); ek()
    target = "Cid"; fire("changed target")
    ran("dispel Grulk", "freestand")
    expect(serpent.state.dispelSent).toBeFalse()
    expect(has(ek(), "dispel Cid")).toBeTrue()
  end)
end)

describe("ran: the Serpent's voyria and stupidity impulses", function()
  -- Break-back: `voyriaSent = true` back in the pick: the round after an absent target is the finish.
  it("voyria: nothing left (absent, or a hold), so it is still due; it went raw: done", function()
    snake(); truelocked(); serpent.state.dispelSent, serpent.state.firstAttack = true, false
    ataxia.playersHere = {}
    expect(ek()).toBeNil()
    ataxia.playersHere = { "Grulk" }
    ataxia_proneShieldFilter = function() return "" end
    expect(ek()).toBeNil()
    ataxia_proneShieldFilter = nil
    expect(serpent.state.voyriaSent).toBeFalse()
    expect(has(ek(), "impulse Grulk vertigo voyria")).toBeTrue()
    expect(serpent.state.voyriaSent).toBeTrue()
    expect(has(ek(), "impulse Grulk vertigo voyria")).toBeFalse()
  end)
  it("voyria as the queued command (attack first): a second press has it again, and its run line ends it", function()
    snake(); truelocked(); serpent.state.dispelSent, serpent.state.firstAttack = true, false
    ataxia.settings.serpentattackfirst = true
    ataxiaTemp.wieldedItems = { left = "a Shield of Absorption", right = "a dirk" }
    local cmd = "impulse Grulk vertigo voyria"
    for _ = 1, 2 do
      expect(has(ek(), "queue addclear freestand " .. cmd)).toBeTrue()
      expect(serpent.state.voyriaSent).toBeFalse()
    end
    ran(cmd, "freestand")
    expect(serpent.state.voyriaSent).toBeTrue()
  end)
  -- Break-back: the call of ataxiaRoundMark.held out of ataxia_roundHeld: press 2 sends a second impulse, and the game runs both.
  it("equilibrium down: the game holds the raw impulse and runs it, so the next press has another attack", function()
    snake(); truelocked(); serpent.state.dispelSent, serpent.state.firstAttack = true, false
    vitals("1", "0")
    expect(has(ek(), ";impulse Grulk vertigo voyria")).toBeTrue()
    expect(serpent.state.voyriaSent).toBeFalse()        -- the game drops what is past its five places
    line("007_QUEQUE_COLOR_EQUILIBRIUM.lua", "impulse Grulk vertigo voyria was added to your equilibrium queue.")
    expect(serpent.state.voyriaSent).toBeTrue()
    expect(has(ek(), "impulse Grulk")).toBeFalse()
  end)
  -- Break-back: `if not useBite` removed at the voyria pick.
  it("ekbite: a bite that takes the impulse's place leaves the voyria impulse due", function()
    snake(); truelocked(); serpent.state.dispelSent, serpent.state.firstAttack = true, false
    serpOffenseMode = "bitepayload"
    expect(has(ek(), "bite Grulk ")).toBeTrue()
    expect(serpent.state.voyriaSent).toBeFalse()
    setAffs("anorexia", "asthma", "slickness", "impatience", "paralysis", "weariness")
    expect(has(ek(), "impulse Grulk vertigo voyria")).toBeTrue()
    expect(serpent.state.voyriaSent).toBeTrue()
  end)
  -- Break-back: `stupidityImpulseSent = true` back in the pick: the second press is a DSTAB.
  it("stupidity in the relapse phase: a dropped round brings it again, a new target too", function()
    snake(); setAffs("paralysis", "weariness")
    serpent.state.dispelSent, serpent.state.firstAttack = true, false
    serpent.state.impatienceDelivered = true
    ataxia.playersHere = {}
    expect(ek()).toBeNil()
    ataxia.playersHere = { "Grulk", "Cid" }
    expect(serpent.state.stupidityImpulseSent).toBeFalse()
    expect(has(ek(), "impulse Grulk stupidity ")).toBeTrue()
    expect(serpent.state.stupidityImpulseSent).toBeTrue()
    expect(has(ek(), "impulse Grulk stupidity ")).toBeFalse()
    target = "Cid"; fire("changed target")
    expect(serpent.state.stupidityImpulseSent).toBeFalse()
  end)
  it("a pick whose round never left does not mark a later round's impulse", function()
    snake(); serpent.state.impulseOnce = "voyriaSent"
    ataxia.playersHere = {}
    serp_sendAttack("impulse Grulk vertigo voyria", "")
    ataxia.playersHere = { "Grulk" }
    serp_sendAttack("impulse Grulk confusion curare", "")
    expect(serpent.state.voyriaSent).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------------------------
local function apo(mode)
  fresh("Apostate")
  ataxia.settings.apostate = { check = mode == "lock", opener = false }
  daeggerhere = true
  apostate.state.mode = mode
  apostate.state.disfigureSent, apostate.state.disfigureTrigger, apostate.state.pendingDisfigure = false, nil, false
  apostate.state.disfigureFor, apostate.state.disfigureWord = nil, nil
  apostate.state.baalzadeenSummonedAt = math.huge
  apostate.config.eliminate, apostate.config.opener = false, false
  ataxiaTemp.manaReading = { who = "grulk", at = now, pct = 90 }
end
local function curses(c1, c2) apostate.selectCurses = function() return { c1, c2 } end
  apostate.getCurse1, apostate.getCurse2 = function() return c1 end, function() return c2 end end
local function armed()
  local id = apostate.state.disfigureTrigger
  return id and not killed[id] and triggers[id].pat or nil
end

describe("ran: the Apostate's DISFIGURE latch", function()
  local keep = { apostate.selectCurses, apostate.getCurse1, apostate.getCurse2 }
  it("a replaced round keeps its trigger armed: the DISFIGURE is not lost, and it goes once", function()
    apo("mental"); curses("asthma", "paralysis")
    apostate.dispatch(); now = now + 2; apostate.dispatch()
    expect(armed()).toBe("curse of asthma, you stare at Grulk")
    triggers[apostate.state.disfigureTrigger].fn()
    expect(wire[#wire]).toBe("disfigure Grulk")
    now = now + 2; apostate.dispatch()
    expect(armed()).toBeNil()
  end)
  -- Break-back: the disfigureFor test out of dispatch: no trigger for Cid, in both cases.
  it("a new target gets its own DISFIGURE, whether the old one fired or not", function()
    for _, fired in ipairs({ true, false }) do
      apo("mental"); curses("asthma", "paralysis")
      apostate.dispatch()
      local old = apostate.state.disfigureTrigger
      if fired then triggers[old].fn() end
      target = "Cid"; now = now + 2
      apostate.dispatch()
      expect(armed()).toBe("curse of asthma, you stare at Cid")
      expect(killed[old]).toBeTrue()
    end
  end)
  -- Break-back: apostate.disfigureWords answers the cue alone: the trigger waits for "curse of manaleech" only.
  it("the check's round changes from MANALEECH to SICKEN: one trigger reads both, also when the second round is dropped", function()
    local both = "curse of (?:manaleech|sicken), you stare at Grulk"
    for _, gap in ipairs({ 2, 0.4 }) do
      apo("lock"); setAffs("asthma")
      apostate.state.route = "lock"
      ataxia.retardation = gap < 1 or nil                 -- slowed: a press within the gap sends nothing (ataxia/003)
      retardDropDetectionTimer = ataxia.retardation and 1 or nil
      curses("manaleech", "paralysis"); apostate.dispatch()
      expect(armed()).toBe(both)
      local first, n = apostate.state.disfigureTrigger, #wire
      now = now + gap
      curses("sicken", "paralysis"); apostate.dispatch()
      if gap < 1 then expect(table.concat(wire, " @ ", n + 1)).toBe("") end
      expect(apostate.state.disfigureTrigger).toBe(first)
      expect(armed()).toBe(both)
    end
    retardDropDetectionTimer = nil
  end)
  -- Break-back: `or apostate.state.pendingDisfigure` out of dispatch: the round after the opener arms the old cue.
  it("the opener went out in place of the cue's round: the next round picks its cue again", function()
    apo("lock"); setAffs("asthma")
    apostate.state.route = "lock"
    local opener = apostate.opener
    apostate.opener = function() return "summon nightmare", "no daemon here" end
    curses("manaleech", "paralysis"); apostate.dispatch()
    apostate.opener = opener
    expect(armed()).toBeNil()
    setAffs("asthma", "disloyalty")                        -- it landed: this asthma needs no DISFIGURE
    now = now + 2; apostate.dispatch()
    expect(armed()).toBeNil()
    setAffs("asthma")
    now = now + 2; apostate.dispatch()
    expect(armed()).toBe("curse of (?:manaleech|sicken), you stare at Grulk")
  end)
  apostate.selectCurses, apostate.getCurse1, apostate.getCurse2 = keep[1], keep[2], keep[3]
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains, os.clock = tableContains, realClock
if not okFile then error(errFile, 0) end
