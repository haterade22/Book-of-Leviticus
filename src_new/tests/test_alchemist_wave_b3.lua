-- Alchemist on the group truelock engine (wave B3, 2026-12-17; docs/plans/all-classes-adaptive.md).
-- The REAL scripts run here: the round shim (ataxia/003), tarAffed and haveAff (ataxia/017), the engine (ataxia/012), the
-- Alchemist round (class_things/006) and its pure lock module (class_things/007), queue_Scan (misc_scripts/001), the
-- sr and zz aliases (154, 152), the run-line trigger (clean-up/001) and the temper trigger (454) through their own
-- patterns. V3's answer is stubbed (haveAffV3 reads tAffs).
-- Lines: the temper line is another player's capture ("You redirect Bob's internal fluids, tempering his sanguine humour.",
-- Elmer, 41 times, kb/raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt); the run line's form is captured
-- ("[System]: Running queued free command: ...", kb/raw/logs/2026-11-03_shikudo-group-alias.txt). Our REAVE and INUNDATE
-- lines are not captured (live checks 422, 423).
-- Each case names its break-back: the regression that must make it fail (each was reverted once and seen to fail).
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local SR = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local ZZ = "src_new/aliases/levi_ataxia/for_levi/levi_062424/152_First_Attack_(All_Classes).lua"
local TRIGS = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local RUN = TRIGS .. "clean-up/001_Queue_Scanning.lua"
local TEMPER = TRIGS .. "454_Temper.lua"
local function read(path) local f = assert(io.open(path, "r"), path); local t = f:read("*a"); f:close(); return t end
local function bodyOf(path) return assert(loadstring(assert(read(path):match("%]%]%-%-\r?\n(.*)$")), "=" .. path)) end

local sent, raw, echoed, clock, handlers

local function reset(opts)
  opts = opts or {}
  sent, raw, echoed, clock, handlers = {}, {}, {}, 1000, {}
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp, affTimers = "Bob", {}, {}, {}
  for k, v in pairs(opts.affs or {}) do tAffs[k] = v end
  ataxia = { settings = { separator = ";", roundDelivery = opts.raw and { alchemist = "raw" } or nil },
             playersHere = { "Bob", "Ada" }, afflictions = {}, vitals = {} }
  ataxiaBasher = { enabled = false }
  gmcp = { Char = { Status = { class = "Alchemist" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay = nil, nil, nil
  ataxia_pvpPress, ataxia_pvpEnd, ataxia_pvpRoute, ataxia_pvpRefuse = nil, nil, nil, nil
  alchemistGroup, alchemistLock, ataxiaGroupLock, ataxiaWhy, tdeliverance = nil, nil, nil, nil, nil
  ataxia_sendWrapped = nil
  send = function(cmd) sent[#sent + 1] = cmd end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  ataxiaEcho = function(msg) echoed[#echoed + 1] = msg end
  leviEcho = function(_, msg) echoed[#echoed + 1] = msg end
  cecho = function(msg) echoed[#echoed + 1] = msg end
  ataxia_echoOnChange = nil
  tempTimer, tempRegexTrigger, tempAlias = function() return 1 end, function() return 1 end, function() return 1 end
  killTrigger, killTimer, killAlias = function() end, function() end, function() end
  selectString, fg, resetFormat, deleteLine = function() end, function() end, function() end, function() end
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
  ataxia_isClass = function(c) return tostring(c):lower() == "alchemist" end
  ataxiaBasher_bashRan, ataxia_attackQueueRan, ataxia_bardQueueRan = nil, nil, nil
  bard, apostate, pariah, ataxiaWades, ataxiaBoonUse, blademaster, rwGroupLock = nil, nil, nil, nil, nil, nil, nil
  deleteFull, enableTrigger = function() end, function() end
  isTargeted = function(n) return tostring(n):lower() == tostring(target):lower() end
  retardDropDetectionTimer = nil
  -- What trigger 401 (the target died) calls besides ours.
  ataxia.defences = {}
  ataxia_resetTargetBals, twohanded_resetFractures = function() end, function() end
  expandAlias, ataxia_paused = function() end, function() return false end
  shikudo, magi, tekura6, ataxia_bardFinaleClear, resetStatesV3 = nil, nil, nil, nil, nil
  mindlocked, wantmindlock, lightbind, php, targetHealth, pm, dwaeon, tspeed = nil, nil, nil, nil, nil, nil, nil, nil
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return opts.prefix or "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  if not opts.noEngine then dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua") end
  dofile(LEVI .. "ataxia/class_things/006_Alchemist_Group.lua")
  dofile(LEVI .. "ataxia/class_things/007_Alchemist_Lock.lua")
  dofile(LEVI .. "ataxia/misc_scripts/001_Queue_Scanning.lua")
  -- A fresh EVALUATE reading keeps EVALUATE out of the round unless a case wants it.
  if not opts.evaluate then
    alchemistGroup.ledger().eval = { who = "bob", headerAt = clock, health = 90, healthAt = clock, mana = 90, manaAt = clock }
  end
end

local Q1, QN = "queue addclearfull free ", "queue add free "
local function sr() sent = {}; bodyOf(SR)(); return sent end
local function zz() sent = {}; bodyOf(ZZ)(); return sent end
local function temper(h, n, who)
  for _ = 1, n do
    local text = "You redirect " .. (who or "Bob") .. "'s internal fluids, tempering his " .. h .. " humour."
    local caps = TL.captures(TL.patterns(TEMPER), text)
    assert(caps, "454 does not take: " .. text)
    line, matches = text, caps
    bodyOf(TEMPER)()
  end
end
local function runLine(text)
  local caps = TL.captures(TL.patterns(RUN), text)
  assert(caps, "the run-line trigger's patterns do not match: " .. text)
  matches = caps
  bodyOf(RUN)()
end
-- A game line through its REAL trigger (pattern and body).
local REFUSED = TRIGS .. "450_Humour_Balance_Refused.lua"
local BACK = TRIGS .. "451_Humour_Balance_Back.lua"
local DIED = TRIGS .. "401_Target_Has_Died.lua"
local INUNDATE = TRIGS .. "447_Inundate.lua"
local function gameLine(path, text)
  local caps = TL.captures(TL.patterns(path), text)
  assert(caps, path .. " does not take: " .. text)
  line, matches = text, caps
  bodyOf(path)()
end
-- Our humour balance is back: Elmer's line (kb/raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt:142).
local function humourBack() gameLine(BACK, "You may manipulate another's humours once more.") end
local function streak(aff)
  local st = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
  return st and st.n or 0
end
local function count(list, needle)
  local n = 0
  for _, s in ipairs(list) do if tostring(s):find(needle, 1, true) then n = n + 1 end end
  return n
end

describe("Alchemist wave B3: the lock round (truelock first)", function()
  -- R1: the round gives the truelock pieces the target lacks, impatience first (the engine's order), two humours a
  -- TRUEWRACK. Break-back: decide() without lockRound sends the damage round's "truewrack Bob asthma sensitivity".
  it("a fresh target: temper sanguine, truewrack impatience + asthma", function()
    reset({ raw = true })
    sr()
    expect(sent[1]).toBe(Q1 .. "temper Bob sanguine")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience asthma")
    expect(#sent).toBe(2)
  end)

  -- Paralysis after two sanguine tempers (ABADMIN 38), counted from the game's temper lines (454).
  -- Break-back: the spec's paralysis `needs` returning true sends paralysis at one temper.
  it("paralysis only at two sanguine tempers, then the humour goes to phlegmatic", function()
    reset({ raw = true })
    temper("sanguine", 1)
    sr()
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience asthma")
    temper("sanguine", 1)
    sr()
    expect(sent[1]).toBe(Q1 .. "temper Bob phlegmatic")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience paralysis")
  end)

  -- TRUEWRACK takes two HUMOURS: impatience and anorexia are both melancholic. Break-back: L.wrackPair taking the second
  -- pick as it comes sends "truewrack Bob impatience anorexia".
  it("two pieces of one humour: the second waits; the blocker of another humour fills the pair", function()
    reset({ raw = true, affs = { paralysis = true, asthma = true, slickness = true } })
    sr()
    expect(sent[2]).toBe(QN .. "wrack Bob impatience")
    reset({ raw = true, blocker = "weariness", affs = { paralysis = true, asthma = true, slickness = true } })
    sr()
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience weariness")
    local a, b, note = alchemistLock.wrackPair({ { aff = "impatience" }, { aff = "anorexia" }, { aff = "asthma" } })
    expect(a.aff).toBe("impatience")
    expect(b.aff).toBe("asthma")
    expect(note:find("same humour", 1, true) ~= nil).toBeTrue()
  end)

  -- The damage round's pair crosses humours too. Break-back: the old wrackAction sends "sensitivity slickness" (choleric).
  it("the damage round's truewrack takes two humours", function()
    reset({ raw = true, noEngine = true, affs = { asthma = true } })
    local cmd = alchemistGroup.wrackAction("Bob")
    expect(cmd).toBe("truewrack Bob sensitivity anorexia")
  end)

  -- INUNDATE phlegmatic at 8 (the simulation's choice) gives anorexia and slickness at once (weariness too, but it is no
  -- piece and no blocker here); the wrack takes two others. Break-back: phlegmaticAt 99 sends "temper Bob phlegmatic".
  it("phlegmatic at 8: INUNDATE phlegmatic, and the wrack gives two pieces it does not", function()
    reset({ raw = true })
    temper("sanguine", 2)
    temper("phlegmatic", 7)
    sr()
    expect(sent[1]).toBe(Q1 .. "temper Bob phlegmatic")
    temper("phlegmatic", 1)
    sr()
    expect(sent[1]).toBe(Q1 .. "inundate Bob phlegmatic")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience paralysis")
    local P = alchemistGroup.ledger().pending
    expect(table.concat(P.charges, ",")).toBe("anorexia,slickness,impatience,paralysis")
  end)

  it("Sublimation's inundate gives anorexia at 6 and slickness at 8, no weariness (ABADMIN 40)", function()
    reset({ raw = true })
    expect(table.concat(alchemistLock.phlegmaticGives(8, true), ",")).toBe("lethargy,anorexia,slickness")
    expect(table.concat(alchemistLock.phlegmaticGives(8, false), ",")).toBe("lethargy,anorexia,slickness,weariness")
    expect(table.concat(alchemistLock.phlegmaticGives(5, false), ",")).toBe("lethargy,anorexia")
  end)

  -- Classlead #497: copper first into a shield. Break-back: the copper after the humour action.
  -- M3 (the PM's ruling): copper and the wrack only, no humour action, until live check 424. Break-back: 007's humour
  -- action on a shield sends "temper Bob sanguine" second.
  it("a shielded target: EDUCE COPPER, then the wrack, no humour action", function()
    reset({ raw = true, affs = { shield = true } })
    sr()
    expect(sent[1]).toBe(Q1 .. "educe copper Bob")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience asthma")
    expect(#sent).toBe(2)
  end)

  -- No engine loaded: the damage round, as before wave B3.
  it("without the engine the damage round decides", function()
    reset({ raw = true, noEngine = true })
    sr()
    expect(sent[2]).toBe(QN .. "truewrack Bob asthma sensitivity")
  end)
end)

describe("Alchemist wave B3: REAVE, the truelock's finisher", function()
  local LOCK = { impatience = true, paralysis = true, asthma = true, slickness = true, anorexia = true }

  -- R7: the kill condition holds (truelock, anorexia, a tempered humour, our humour balance back): REAVE alone.
  -- Break-back: reave = false sends a lock round.
  it("truelocked with a tempered humour: REAVE alone; the next presses hold, bounded", function()
    reset({ raw = true, affs = LOCK })
    temper("sanguine", 2)
    humourBack()
    sr()
    expect(sent[1]).toBe(Q1 .. "reave Bob")
    expect(#sent).toBe(1)
    -- Sent, not run: the round holds REAVE_START_WAIT s, then goes again. Break-back: no reaveHolding sends at once.
    clock = clock + 1
    sr()
    expect(#sent).toBe(0)
    clock = clock + alchemistGroup.REAVE_START_WAIT
    sr()
    expect(sent[1]).toBe(Q1 .. "reave Bob")
    -- It ran: the channel holds (10 s with one humour tempered, ABADMIN 43) and 1 s more.
    runLine("[System]: Running queued free command: REAVE BOB")
    clock = clock + 8
    sr()
    expect(#sent).toBe(0)
    clock = clock + 3.5
    humourBack()
    sr()
    expect(sent[1]).toBe(Q1 .. "reave Bob")
  end)

  -- M2: REAVE spends 12 s of humour balance (43); it goes only after "You may manipulate another's humours once more."
  -- came since our last temper (454). Until then the round sends NO humour action, or each temper would keep REAVE out.
  -- Break-back: lockRound without humourReady sends REAVE on the first press.
  it("REAVE waits for the humour balance line; meanwhile no humour action", function()
    reset({ raw = true, affs = LOCK })
    temper("sanguine", 2)
    sr()
    expect(sent[1]).toBe(Q1 .. "truewrack Bob sensitivity clumsiness")
    expect(#sent).toBe(1)
    humourBack()
    sr()
    expect(sent[1]).toBe(Q1 .. "reave Bob")
  end)

  -- M2: the refusal (450) ends the hold. Break-back: onHumourRefused without the REAVE release holds the next press.
  it("a refused REAVE ends the hold at once", function()
    reset({ raw = true, affs = LOCK })
    temper("sanguine", 2)
    humourBack()
    sr()
    clock = clock + 0.2
    runLine("[System]: Running queued free command: REAVE BOB")
    gameLine(REFUSED, "You are unable to manipulate another's humours at this time.")
    clock = clock + 0.5
    sr()
    expect(#sent > 0).toBeTrue()
    expect(sent[1]:find("reave", 1, true)).toBeNil()
  end)

  -- L4 (the B3 integration review): the game answers in order, so a late refusal of the TEMPER sent just before the REAVE
  -- is the TEMPER's, not the REAVE's. Break-back: drop the prevHumour test in onHumourRefused: the hold is cleared.
  it("a late TEMPER refusal while REAVE runs leaves the REAVE hold; the next refusal is REAVE's", function()
    reset({ raw = true, affs = LOCK })
    sr()
    expect(sent[1]:find("temper", 1, true) ~= nil).toBeTrue()
    clock = clock + 0.3
    temper("sanguine", 2)
    humourBack()
    sr()
    expect(sent[1]:find("reave", 1, true) ~= nil).toBeTrue()
    clock = clock + 0.2
    runLine("[System]: Running queued free command: REAVE BOB")
    gameLine(REFUSED, "You are unable to manipulate another's humours at this time.")
    expect(alchemistGroup.ledger().reave ~= nil).toBeTrue()
    gameLine(REFUSED, "You are unable to manipulate another's humours at this time.")
    expect(alchemistGroup.ledger().reave).toBeNil()
  end)

  -- M2: the target's death (401) ends the hold. Break-back: 401 without forgetReave leaves it.
  it("the target's death ends the hold", function()
    reset({ raw = true, affs = LOCK })
    temper("sanguine", 2)
    humourBack()
    sr()
    runLine("[System]: Running queued free command: REAVE BOB")
    expect(alchemistGroup.ledger().reave ~= nil).toBeTrue()
    gameLine(DIED, "You have slain Bob.")
    expect(alchemistGroup.ledger().reave).toBeNil()
  end)

  -- M2 in alias mode: the REAVE's run line is the alias name; groupRan reads its text. L2: one stable line a hold.
  -- Break-back: groupRan matching only the raw text never starts the channel, so the hold ends after 3 s; a hold echo
  -- without its `said` flag prints on every held press.
  it("alias mode: REAVE in the alias, its run line starts the channel, one hold line", function()
    reset({ affs = LOCK, prefix = "stand;" })
    temper("sanguine", 2)
    humourBack()
    sr()
    expect(sent[1]).toBe(Q1 .. "stand;reave Bob")
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
    expect(raw[#raw]).toBe("setalias lvfree stand/reave Bob")
    runLine("[System]: Running queued free command: lvfree")
    for _ = 1, 4 do
      clock = clock + 1.5
      sr()
      expect(#sent).toBe(0)
    end
    expect(count(echoed, "REAVE on Bob")).toBe(1)
  end)

  it("no REAVE without a tempered humour or into a shield", function()
    reset({ raw = true, affs = LOCK })
    sr()
    expect(sent[1]:find("reave", 1, true)).toBeNil()
    reset({ raw = true, affs = { impatience = true, paralysis = true, asthma = true, slickness = true, anorexia = true,
                                 shield = true } })
    temper("sanguine", 2)
    humourBack()
    sr()
    expect(sent[1]).toBe(Q1 .. "educe copper Bob")
  end)

  it("REAVE is shorter with more humours tempered (ABADMIN 43)", function()
    reset()
    expect(alchemistLock.reaveSeconds({ sanguine = 1 })).toBe(10)
    expect(alchemistLock.reaveSeconds({ sanguine = 1, phlegmatic = 3 })).toBe(8)
    expect(alchemistLock.reaveSeconds({ sanguine = 1, phlegmatic = 1, choleric = 1, melancholic = 1 })).toBe(4)
    expect(alchemistLock.reaveSeconds({})).toBeNil()
  end)
end)

describe("Alchemist wave B3 review fixes", function()
  -- M1: a slowed round runs only its kept command, so the run line hands queue_Scan that command alone. Break-back:
  -- ataxia/003 storing the whole chain as a.raw: the INUNDATE drains eight phlegmatic tempers and the TRUEWRACK is read.
  it("a slowed round: an INUNDATE and a TRUEWRACK that did not run are not read", function()
    reset()
    temper("phlegmatic", 8)
    ataxia.retardation, retardDropDetectionTimer = true, 1
    ataxiaTemp.truewrackOne = nil
    ataxia_roundDeliver(Q1 .. "educe copper Bob;inundate Bob phlegmatic;truewrack Bob impatience paralysis")
    expect(raw[#raw]).toBe("setalias lvfree educe copper Bob")
    runLine("[System]: Running queued free command: lvfree")
    clock = clock + 1.1
    expect(alchemistGroup.tempers("phlegmatic")).toBe(8)
    expect(tAffs.phlegmatic).toBe(8)
    expect(ataxiaTemp.truewrackOne).toBeNil()
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)

  -- L3: raw mode, a refused INUNDATE (450 after its run line) charges none of its pieces; the wrack's still count.
  -- Break-back: groupRan without the refused skip charges anorexia and slickness too.
  it("raw mode: a refused INUNDATE charges none of its pieces", function()
    reset({ raw = true })
    temper("sanguine", 2)
    temper("phlegmatic", 8)
    sr()
    expect(sent[1]).toBe(Q1 .. "inundate Bob phlegmatic")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience paralysis")
    runLine("[System]: Running queued free command: INUNDATE BOB PHLEGMATIC")
    gameLine(REFUSED, "You are unable to manipulate another's humours at this time.")
    runLine("[System]: Running queued free command: TRUEWRACK BOB IMPATIENCE PARALYSIS")
    expect(streak("impatience")).toBe(1)
    expect(streak("anorexia")).toBe(0)
    expect(streak("slickness")).toBe(0)
  end)

  -- Common brief rule 2: at most 7 entries counting the real prefix (combatQueue: g body, g gold, stand, parry, a chase
  -- step). Break-back: MAX_ENTRIES 99 keeps the EVALUATE: 5 + 3 = 8.
  it("raw mode with the longest prefix: the EVALUATE rider goes, 5 + 2 entries", function()
    reset({ raw = true, evaluate = true, prefix = "g body;g gold;stand; ;parry left leg;e;" })
    sr()
    expect(sent[1]).toBe("g body;g gold;stand; ;parry left leg;e")
    for _, l in ipairs(sent) do expect(l:find("evaluate", 1, true)).toBeNil() end
    expect(#sent).toBe(3)
    reset({ raw = true, evaluate = true, prefix = "g body;g gold;stand;" })
    sr()
    expect(sent[2]).toBe(Q1 .. "evaluate Bob")
  end)

  -- M4: trigger 447 reads the field as the plan does (alchemistGroup.sublimation). The INUNDATE line is INVENTED (not
  -- captured, live check 422): it only fits 447's pattern. Break-back: 447 reading ataxia.vitals.class gives a
  -- Sublimation Alchemist weariness.
  it("447: a Sublimation inundate at 8 gives no weariness, a Formulation one does", function()
    reset()
    ataxia.vitals.knight = "Sublimation"
    temper("phlegmatic", 8)
    gameLine(INUNDATE, "You inundate Bob's phlegmatic humour, and he chokes.")
    expect(tAffs.slickness).toBeTrue()
    expect(tAffs.weariness == true).toBeFalse()
    reset()
    temper("phlegmatic", 8)
    gameLine(INUNDATE, "You inundate Bob's phlegmatic humour, and he chokes.")
    expect(tAffs.weariness).toBeTrue()
  end)
end)

describe("Alchemist wave B3: one queue entry, charged on the game's run line", function()
  -- Build rule 2: Alchemist is in ROUND_DEFAULT_ALIAS, so the round goes as one chain line that the shim makes one alias.
  -- Break-back: alchemist out of ROUND_DEFAULT_ALIAS sends the parts as separate queue entries.
  it("the round goes as one alias, and the alias's run line charges it", function()
    reset({ prefix = "stand;" })
    sr()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe(Q1 .. "stand;temper Bob sanguine;truewrack Bob impatience asthma")
    local out = ataxia_roundDeliver(sent[1])
    expect(out).toBe("queue addclearfull free lvfree")
    expect(raw[#raw]).toBe("setalias lvfree stand/temper Bob sanguine/truewrack Bob impatience asthma")
    expect(streak("impatience")).toBe(0)
    runLine("[System]: Running queued free command: lvfree")
    expect(streak("impatience")).toBe(1)
    expect(streak("asthma")).toBe(1)
  end)

  -- Build rule 1: a held key (presses 0.43 s apart, no run line) charges nothing. Break-back: charging in dispatch.
  it("a held key with no run line charges nothing", function()
    reset()
    for _ = 1, 6 do
      sr()
      clock = clock + 0.43
    end
    expect(streak("impatience")).toBe(0)
    expect(ataxiaTemp.groupLock == nil or next(ataxiaTemp.groupLock.resting) == nil).toBeTrue()
  end)

  -- A round longer than an alias takes keeps the old layout (no split chain). Break-back: no length check sends one long
  -- chain line that the shim leaves raw (only its first command queued).
  it("a round over the alias length goes as separate queue entries", function()
    reset({ prefix = "stand;g body;g gold;parry left leg;" })
    target = "Bobbobbobbobbobbobbobbob"
    ataxia.playersHere = { target }
    alchemistGroup.ledger().eval = nil
    sr()
    expect(#sent > 2).toBeTrue()
    expect(sent[2]:find("^queue addclearfull free ") ~= nil).toBeTrue()
  end)

  -- The INUNDATE inside the alias: queue_Scan reads the chain (ataxia_roundRan). Break-back: the old `^%s*inundate`
  -- anchor in misc_scripts/001 misses it and nothing is pending.
  it("an INUNDATE in the middle of the alias is read from the run line", function()
    reset()
    temper("choleric", 3)
    local line = Q1 .. "evaluate Bob;inundate Bob choleric;truewrack Bob impatience asthma"
    ataxia_roundDeliver(line)
    runLine("[System]: Running queued free command: lvfree")
    expect(alchemistGroup.pendingHumour()).toBe("choleric")
  end)

  -- A slowed round sends the wrack, not the evaluate or the temper (003 ROUND_SLOW_SKIP). Break-back: evaluate and temper
  -- out of ROUND_SLOW_SKIP send "evaluate Bob".
  it("retardation: the slowed round is the truewrack", function()
    reset()
    ataxia.retardation, retardDropDetectionTimer = true, 1
    ataxia_roundDeliver(Q1 .. "evaluate Bob;temper Bob sanguine;truewrack Bob impatience asthma")
    expect(raw[#raw]).toBe("setalias lvfree truewrack Bob impatience asthma")
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)
end)

describe("Alchemist wave B3: the keys and the engine's table", function()
  -- R1: zz is the solo round (no allies to the engine). Break-back: no Alchemist branch in 152 sends nothing.
  it("zz on an Alchemist sends the solo lock round", function()
    reset({ raw = true })
    local mode
    local real = alchemistGroup.dispatch
    alchemistGroup.dispatch = function(m) mode = m; return real(m) end
    zz()
    alchemistGroup.dispatch = real
    expect(mode).toBe("solo")
    expect(sent[2]).toBe(QN .. "truewrack Bob impatience asthma")
  end)

  -- L2: zz with no alchemistGroup says why. Break-back: drop the else branch in 152: nothing is said.
  it("zz without the Alchemist script refuses with one echo", function()
    reset({ raw = true })
    local real, refused, said = alchemistGroup, nil, 0
    alchemistGroup = nil
    local oldRefuse, oldEcho = ataxia_pvpRefuse, ataxiaEcho
    ataxia_pvpRefuse = function(why) refused = why end
    ataxiaEcho = function(m) if tostring(m):find("not loaded", 1, true) then said = said + 1 end end
    local okz, errz = pcall(zz)
    alchemistGroup, ataxia_pvpRefuse, ataxiaEcho = real, oldRefuse, oldEcho
    assert(okz, errz)
    expect(refused ~= nil).toBeTrue()
    expect(said).toBe(1)
  end)

  -- CLASS_GIVES: an Alchemist ally gives impatience and weariness by WRACK (record 28). Break-back: the old four-piece row.
  it("CLASS_GIVES Alchemist names impatience and weariness", function()
    reset()
    local row = table.concat(ataxiaGroupLock.CLASS_GIVES.Alchemist.pieces, ",")
    expect(row:find("impatience", 1, true) ~= nil).toBeTrue()
    expect(row:find("weariness", 1, true) ~= nil).toBeTrue()
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_alchemist_wave_b3.lua stopped early: " .. tostring(fileErr)) end
