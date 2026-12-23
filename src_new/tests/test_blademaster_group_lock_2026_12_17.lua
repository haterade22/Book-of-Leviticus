-- Blademaster `sr` on the group truelock engine (wave B2, 2026-12-17; docs/plans/all-classes-adaptive.md).
-- The REAL scripts run here: the round shim (ataxia/003), tarAffed and haveAff (ataxia/017), the engine (ataxia/012), the
-- Blademaster dispatch (blademaster/005), the sr alias (154), the run-line trigger (clean-up/001) and the strike triggers
-- (striking/006, striking/010) through their own patterns. V3's answer is stubbed (haveAffV3 reads tAffs).
-- Lines: the run line's form is captured ("[System]: Running queued freestand command: PVP", kb/raw/logs/
-- 2026-11-03_shikudo-group-alias.txt); our own first-person strike lines are NOT captured in kb/raw (only another
-- Blademaster's, "With fluid motions of his iron fingers, Alyzar strikes precisely at your neck.", kb/raw/logs/
-- 2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt:86), so they are built from the triggers' own patterns
-- (live check 381).
-- Each case names its break-back: the regression that must make it fail (each was reverted once and seen to fail).
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local TRIGS = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local RUN = TRIGS .. "clean-up/001_Queue_Scanning.lua"
local NECK = TRIGS .. "striking/010_Paralysis_(neck).lua"
local CHEST = TRIGS .. "striking/006_Hypochondria_(chest).lua"
local function read(path) local f = assert(io.open(path, "r"), path); local t = f:read("*a"); f:close(); return t end
local function bodyOf(path) return assert(loadstring(assert(read(path):match("%]%]%-%-\r?\n(.*)$")), "=" .. path)) end

local sent, raw, echoed, clock, handlers

local function reset(opts)
  opts = opts or {}
  sent, raw, echoed, clock, handlers = {}, {}, {}, 1000, {}
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp, affTimers = "Bob", {}, {}, {}
  for k, v in pairs(opts.affs or {}) do tAffs[k] = v end
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob", "Ada" }, afflictions = {}, vitals = {} }
  ataxiaBasher = { enabled = false }
  lb = { Bob = { hits = { ["left leg"] = opts.ll or 10, ["right leg"] = opts.rl or 20 } } }
  gmcp = { Char = { Status = { class = "Blademaster" }, Vitals = { bal = "1", eq = "1", charstats = {} } } }
  reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay, ataxia_needLockBreak = nil, nil, nil, nil
  ataxia_pvpPress, ataxia_pvpEnd, ataxia_pvpRoute, ataxia_pvpRefuse = nil, nil, nil, nil
  blademaster, bmsr, ataxiaGroupLock, ataxiaWhy, tmounted, partyrelay = nil, nil, nil, nil, nil, nil
  engaged = true
  ataxia_sendWrapped = nil
  send = function(cmd) sent[#sent + 1] = cmd end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  ataxiaEcho = function(msg) echoed[#echoed + 1] = msg end
  leviEcho = function(_, msg) echoed[#echoed + 1] = msg end
  cecho = function(msg) echoed[#echoed + 1] = msg end
  tempTimer, tempRegexTrigger, tempAlias = function() return 1 end, function() return 1 end, function() return 1 end
  killTrigger, killTimer, killAlias = function() end, function() end, function() end
  -- The engine registers its "tar afflicted" handler at load: keep it, so tarAffed's raiseEvent reaches it.
  registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn; return #echoed + 1 end
  killAnonymousEventHandler = function() end
  raiseEvent = function(ev, ...) if handlers[ev] then handlers[ev](ev, ...) end end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  haveAffV3 = function(a) return tAffs[a] == true end
  getAffProbabilityV3, affConfigV3, applyAffV3, removeAffV3 = nil, nil, nil, nil
  startClock, checkTargetLocks = function() end, function() end
  getLockingAffliction = function() return opts.blocker end
  ataxiaNDB_getClass, ataxiaNDB_getCitizenship, ataxia_isFriend = nil, nil, nil
  affed = function(a) return ataxia.afflictions[a] == true end
  canBals = function() return true end
  ataxia_isClass = function(c) return tostring(c):lower() == "blademaster" end
  queue_Scan, ataxiaBasher_bashRan, ataxia_attackQueueRan, ataxia_bardQueueRan = function() end, nil, nil, nil
  bard, apostate, pariah, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil, nil
  ataxia_partyCallAllowed = function() return true end
  isTargeted = function(n) return tostring(n):lower() == tostring(target):lower() end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return opts.prefix or "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  if not opts.noEngine then dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua") end
  dofile(LEVI .. "levi_scripts/blademaster/005_CC_BM_Ice.lua")
  blademaster.state.attackInFlight, blademaster.state.lastTarget = false, "Bob"
end

local Q = "queue addclear freestand "
local function last() return sent[#sent] end
-- One press of `sr` from a fresh balance (the alias body, as the key runs it).
local function sr()
  blademaster.state.attackInFlight = false
  bodyOf(ALIAS)()
  return sent[#sent]
end
-- The game's run line through the REAL trigger: its OWN patterns (clean-up/001's header, read by TL) and its body.
local function runLine(line)
  local caps = TL.captures(TL.patterns(RUN), line)
  assert(caps, "the run-line trigger's patterns do not match: " .. line)
  matches = caps
  bodyOf(RUN)()
end
-- A strike line through the trigger's own pattern (TL) and its real body.
local function strikeLine(path, line)
  local caps = TL.captures(TL.patterns(path), line)
  assert(caps, "the trigger's pattern does not match: " .. line)
  matches = caps
  bodyOf(path)()
end
local function streak(aff)
  local st = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
  return st and st.n or 0
end
local function count(list, needle)
  local n = 0
  for _, s in ipairs(list) do if tostring(s):find(needle, 1, true) then n = n + 1 end end
  return n
end

describe("Blademaster bmgroup: the class blocker is checked by its affliction", function()
  it("a voyria class (blocker word plague): no EYES strike, which gives no voyria; the round moves on", function()
    -- STRIKE EYES gives blindness and confusion (striking_eyes_269): the old plague row sent it every round (wave B2 review).
    reset({ blocker = "plague", affs = { hamstring = true, paralysis = true, impatience = true, asthma = true, slickness = true,
                                         anorexia = true } })
    expect(blademaster.selectStrikeGroup() ~= "eyes").toBeTrue()
  end)
end)

describe("Blademaster sr: truelock first on the group lock engine (wave B2)", function()
  -- The records: each strike's piece (Striking 259-282) and POMMELSTRIKE 243's 1.50 s. Break-back: the old row
  -- (paralysis only) fails the CLASS_GIVES check.
  it("the piece table and the engine's class row", function()
    reset()
    local P = blademaster.GROUP_SPEC.pieces
    expect(P.paralysis.cmd).toBe("neck"); expect(P.asthma.cmd).toBe("throat")
    expect(P.slickness.cmd).toBe("underarm"); expect(P.anorexia.cmd).toBe("stomach")
    expect(P.impatience.cmd).toBe("chest"); expect(P.impatience.setup).toBeTrue()
    expect(P.weariness.cmd).toBe("shoulder")
    expect(blademaster.GROUP_SPEC.handaxe).toBeFalse()
    local row = ataxiaGroupLock.CLASS_GIVES.Blademaster
    expect(table.concat(row.pieces, ",")).toBe("paralysis,asthma,slickness,anorexia,weariness,impatience")
    expect(row.period).toBe(1.5)
    expect(row.slow.impatience ~= nil).toBeTrue()
    expect((ataxiaGroupLock.roleOf("Blademaster"))).toBe("affliction")
  end)

  -- Break-back: getPhaseGroupDamage without its lock phase sends "infuse lightning;legslash Bob left hamstring".
  it("nothing held: POMMELSTRIKE with NECK (paralysis), no infuse, and it pends paralysis uncharged", function()
    reset()
    expect(sr()).toBe(Q .. "pommelstrike Bob neck;assess Bob")
    expect(blademaster.state.mode).toBe("groupdmg")
    expect(table.concat(ataxiaTemp.bmGroupPending.charges, ",")).toBe("paralysis")
    expect(streak("paralysis")).toBe(0)
  end)

  -- The engine's order at one cost (1.50 s each): paralysis, asthma, slickness, anorexia; then CHEST, whose cost is the
  -- whole hypochondria chain. Break-back: CHEST at cost 1.5 (no chain) goes FIRST (impatience heads G.PIECES).
  it("the pieces in order, CHEST last; hypochondria on: no second CHEST, the damage round", function()
    reset()
    tAffs.paralysis = true
    expect(sr()).toBe(Q .. "pommelstrike Bob throat;assess Bob")
    tAffs.asthma = true
    expect(sr()).toBe(Q .. "pommelstrike Bob underarm;assess Bob")
    tAffs.slickness = true
    expect(sr()).toBe(Q .. "pommelstrike Bob stomach;assess Bob")
    tAffs.anorexia = true
    expect(sr()).toBe(Q .. "pommelstrike Bob chest;assess Bob")
    -- The CHEST step charges what it lands now (hypochondria), so it is bounded too (the review, F6).
    expect(table.concat(ataxiaTemp.bmGroupPending.charges, ",")).toBe("hypochondria")
    -- Break-back: drop the `needs` of the CHEST step and a second chest goes while hypochondria holds.
    tAffs.hypochondria = true
    expect(sr()).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
    expect(blademaster.state.groupPlan.skipped.impatience).toContain("hypochondria is on")
  end)

  -- Break-back: drop the blocker entries from GROUP_SPEC and the round is the damage legslash.
  it("every piece held and a FITNESS target: SHOULDER for weariness", function()
    reset({ blocker = "weariness", affs = { paralysis = true, asthma = true, slickness = true, anorexia = true,
                                            impatience = true } })
    expect(sr()).toBe(Q .. "pommelstrike Bob shoulder;assess Bob")
    tAffs.weariness = true
    expect(sr()).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
  end)

  -- The finisher stays first: a prone target is impaled (the kill route that is closest). Break-back: the lock phase
  -- before getFinisherPhase sends a pommelstrike.
  it("prone: IMPALE before any lock piece", function()
    reset({ affs = { prone = true } })
    expect(sr()).toBe(Q .. "impale Bob;assess Bob")
    expect(ataxiaTemp.bmGroupPending).toBeNil()
  end)

  it("a shield: RAZE with the lock strike, nothing pended", function()
    reset({ affs = { shield = true } })
    expect(sr()).toBe(Q .. "raze Bob neck;assess Bob")
    expect(ataxiaTemp.bmGroupPending).toBeNil()
  end)

  -- Build rule 1: the charge is on the GAME'S run line, never on the press. Presses 0.43 s apart with no run line leave
  -- the count at 0. Break-back: charge in runGroupDamage after the send (ataxiaGroupLock.charge) and the count is 5.
  it("a held key: five presses and no run line charge nothing; the run line charges once", function()
    reset()
    for _ = 1, 5 do
      sr()
      clock = clock + 0.43
    end
    expect(count(sent, "pommelstrike Bob neck")).toBe(5)
    expect(streak("paralysis")).toBe(0)
    -- The same round pressed again is still the one queued: no "No run line" count (the review, M2: without groupPend's
    -- same-round return each press counted as a round that never ran, and the third said so).
    expect(count(echoed, "No run line came")).toBe(0)
    runLine("[System]: Running queued freestand command: pommelstrike Bob neck")
    expect(streak("paralysis")).toBe(1)
    -- Once: the same run line again charges nothing more.
    runLine("[System]: Running queued freestand command: pommelstrike Bob neck")
    expect(streak("paralysis")).toBe(1)
  end)

  -- A round the next press replaced was never run: its piece is not charged. Break-back: groupPend that keeps the first
  -- pending round charges paralysis on the throat's run line.
  it("a replaced round charges nothing; the round that ran charges its own piece", function()
    reset()
    sr()
    tAffs.paralysis = true
    sr()
    runLine("[System]: Running queued freestand command: pommelstrike Bob throat")
    expect(streak("paralysis")).toBe(0)
    expect(streak("asthma")).toBe(1)
  end)

  -- The engine's bound: four runs of NECK with no line showing paralysis land rest it 8 s, said; the next round gives
  -- asthma. Break-back: groupRan without ataxiaGroupLock.charge never rests it.
  it("four runs that never land: paralysis rests, said, and THROAT goes", function()
    reset()
    for _ = 1, 4 do
      sr()
      runLine("[System]: Running queued freestand command: pommelstrike Bob neck")
      clock = clock + 1.5
    end
    expect(count(echoed, "paralysis went out 4 times and no line showed it land")).toBe(1)
    expect(sr()).toBe(Q .. "pommelstrike Bob throat;assess Bob")
  end)

  -- Our strike line (the REAL trigger striking/010) lands paralysis through tarAffed: the engine sees it land, so a
  -- piece that lands and is cured again never rests. Break-back: a NECK trigger that does not call tarAffed rests it.
  it("the neck line lands paralysis: cured and given again four times, it never rests", function()
    reset()
    for _ = 1, 5 do
      sr()
      runLine("[System]: Running queued freestand command: pommelstrike Bob neck")
      strikeLine(NECK, "With fluid motions of your iron fingers, you strike precisely at pressure points on Bob's neck.")
      expect(tAffs.paralysis).toBeTrue()
      tAffs.paralysis = nil   -- he eats it off
      clock = clock + 1.5
    end
    expect(count(echoed, "went out 4 times")).toBe(0)
    -- The chest line: hypochondria lands, and the CHEST step's `needs` reads it from the view (spec.watch).
    tAffs.paralysis, tAffs.asthma, tAffs.slickness, tAffs.anorexia = true, true, true, true
    strikeLine(CHEST, "With rapid precision, you aim first a punch then a spearhand blow at two points on Bob's chest.")
    expect(tAffs.hypochondria).toBeTrue()
    expect(sr()).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
  end)

  -- Build rule 2: ONE queue entry. Blademaster is in ROUND_DEFAULT_ALIAS, so the shim makes the round one server alias
  -- and the alias's run line charges it. Break-back: blademaster out of ROUND_DEFAULT_ALIAS leaves the `;` chain raw
  -- (only `g body` would be queued) and the alias's run line charges nothing.
  it("the round goes as one alias, and the alias's run line charges it", function()
    reset({ prefix = "g body;g gold;stand;" })
    local line = sr()
    expect(line).toBe(Q .. "g body;g gold;stand;pommelstrike Bob neck;assess Bob")
    local out = ataxia_roundDeliver(line)
    expect(out).toBe("queue addclear free lvfree")
    expect(raw[#raw]).toBe("setalias lvfree stand/g body/g gold/pommelstrike Bob neck/assess Bob")
    runLine("[System]: Running queued free command: lvfree")
    expect(streak("paralysis")).toBe(1)
  end)

  -- A slowed round sends one command: the slash, never the infuse (003 ROUND_SLOW_SKIP). Break-back: infuse out of
  -- ROUND_SLOW_SKIP and the slowed round is "infuse lightning".
  it("retardation: the slowed damage round is the legslash, not the infuse", function()
    reset({ affs = { paralysis = true, asthma = true, slickness = true, anorexia = true, hypochondria = true } })
    ataxia.retardation, retardDropDetectionTimer = true, 1
    local line = sr()
    expect(line).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
    ataxia_roundDeliver(line)
    expect(raw[#raw]).toBe("setalias lvfreestand legslash Bob left hamstring")
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)

  -- The review, M1: a round that ran on a target we left charges nothing (the engine's streaks belong to the current
  -- target). Break-back: drop groupRan's target check and paralysis is charged on Ada.
  it("a run line of a round sent at Bob, after the switch to Ada, charges nothing", function()
    reset()
    sr()
    target = "Ada"
    runLine("[System]: Running queued freestand command: pommelstrike Bob neck")
    expect(streak("paralysis")).toBe(0)
    expect(ataxiaTemp.bmGroupPending).toBeNil()
  end)

  -- The review, M3: a press that sends nothing pends nothing. Break-back: `if sentOk` always true pends the refused round.
  it("the target not in the room: nothing sent, nothing pended", function()
    reset()
    ataxia.playersHere = { "Ada" }
    sr()
    expect(#sent).toBe(0)
    expect(count(echoed, "not in ataxia.playersHere")).toBe(1)
    expect(ataxiaTemp.bmGroupPending).toBeNil()
  end)

  -- The review, M4: truelock first (R1, the maintainer): with a piece missing, the lock round goes before the leg
  -- break even when the legs are prepped. Break-back: the lock phase after the leg-break test sends the knees break.
  it("legs prepped and a piece missing: the lock round, not the break; every piece held: the break", function()
    reset({ ll = 92, rl = 91 })
    expect(sr()).toBe(Q .. "pommelstrike Bob neck;assess Bob")
    tAffs.paralysis, tAffs.asthma, tAffs.slickness, tAffs.anorexia, tAffs.hypochondria = true, true, true, true, true
    expect(sr()).toBe(Q .. "infuse ice;legslash Bob left knees;assess Bob")
  end)

  -- The review, F6: CHEST is charged as hypochondria, which its own line resets. A target who eats lobelia after each
  -- chest line never rests it. Break-back: charge "impatience" (the old charge) and the fourth chest rests it.
  it("CHEST landing and cured by lobelia each time: it never rests", function()
    reset({ affs = { paralysis = true, asthma = true, slickness = true, anorexia = true } })
    for _ = 1, 5 do
      expect(sr()).toBe(Q .. "pommelstrike Bob chest;assess Bob")
      runLine("[System]: Running queued freestand command: pommelstrike Bob chest")
      strikeLine(CHEST, "With rapid precision, you aim first a punch then a spearhand blow at two points on Bob's chest.")
      tAffs.hypochondria = nil   -- he eats lobelia
      clock = clock + 1.5
    end
    expect(count(echoed, "went out 4 times")).toBe(0)
  end)

  -- F6, the other side: a CHEST whose hypochondria never shows rests, said with the right name, and the damage round
  -- goes. Break-back: drop the impatience entry's resting check and CHEST goes a fifth time.
  it("CHEST four runs and no hypochondria line: it rests, named, and the damage round goes", function()
    reset({ affs = { paralysis = true, asthma = true, slickness = true, anorexia = true } })
    for _ = 1, 4 do
      sr()
      runLine("[System]: Running queued freestand command: pommelstrike Bob chest")
      clock = clock + 1.5
    end
    expect(count(echoed, "hypochondria went out 4 times and no line showed it land")).toBe(1)
    expect(sr()).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
    expect(blademaster.state.groupPlan.skipped.impatience).toContain("resting: CHEST")
  end)

  -- No engine: the damage round, said once. Break-back: groupLockPlan without its said-once flag says it each press.
  it("the engine not loaded: the damage round, said once", function()
    reset({ noEngine = true })
    expect(sr()).toBe(Q .. "infuse lightning;legslash Bob left hamstring;assess Bob")
    sr()
    expect(count(echoed, "the group lock engine (ataxia/012) is not loaded")).toBe(1)
    -- A new fight says it again (the review: it was once a session). Break-back: no reset in resetBrokenstarState.
    target = "Ada"
    lb.Ada = { hits = {} }
    ataxia.playersHere = { "Bob", "Ada" }
    sr()
    expect(count(echoed, "the group lock engine (ataxia/012) is not loaded")).toBe(2)
    sr()
    expect(count(echoed, "the group lock engine (ataxia/012) is not loaded")).toBe(2)
  end)

  -- No run line ever (CONFIG SHOWQUEUEALERTS OFF): said once after three rounds that never ran. Break-back: groupPend
  -- without the count says nothing.
  it("no run line for three lock rounds: said once", function()
    reset()
    sr(); tAffs.paralysis = true
    sr(); tAffs.asthma = true
    sr(); tAffs.slickness = true
    sr()
    expect(count(echoed, "No run line came for 3 lock rounds")).toBe(1)
    tAffs.anorexia = true
    sr()
    expect(count(echoed, "No run line came")).toBe(1)
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_blademaster_group_lock_2026_12_17.lua stopped early: " .. tostring(fileErr)) end
