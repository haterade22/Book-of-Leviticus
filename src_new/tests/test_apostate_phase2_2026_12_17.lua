-- Apostate phase 2 of the adaptive offense (2026-12-17) and the fixes of its tier 1 review. The design, the simulation
-- and the records behind each rule: .claude/classes/apostate.md, "Adaptive offense". These cases run the REAL
-- apostate/015, the REAL round shim (ataxia/003), the REAL V3 learner (affliction_tracking_core/007) and the REAL trigger
-- bodies and patterns (clean-up/001, apostate/016, 018, 026, 027, passive_active/021, 401) on game lines; each line
-- names its source. Lines of ours that no file in kb/raw holds (our own stare and daegger lines, the refusal of a summon)
-- name the fight log they come from, which is outside git. Each case names its break-back.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local TL = dofile("src_new/tests/trigger_lib.lua")
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local sent, raw, echoed, P, clock, cls, room, lockAff

local function read(path) local f = assert(io.open(path, "r")); local t = f:read("*a"); f:close(); return t end
local function body(path) return assert((loadstring or load)(read(path):match("%]%]%-%-\r?\n(.*)$"), path)) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

-- A game line through a trigger's REAL patterns, then its body. Returns whether a pattern matched.
local function gameLine(path, line)
  matches = TL.captures(TL.patterns(path), line)
  if not matches then return false end
  body(path)()
  return true
end

-- The game runs our queued round. The run line's form: "[System]: Running queued freestand command: STAND"
-- (kb/raw/live/2026-12-15_lesser_water_elementals.txt:67). On the alias path it names the alias.
local function ran(n)
  local line = ataxia_roundDeliver(sent[n or #sent])
  local qtype, name = line:match("^queue %a+ (%a+) (.+)$")
  return gameLine(TR .. "clean-up/001_Queue_Scanning.lua",
    "[System]: Running queued " .. qtype .. " command: " .. name:upper())
end

local function reset(opts)
  opts = opts or {}
  sent, raw, echoed, clock = {}, {}, {}, 1000
  P = {}
  for k, v in pairs(opts.affs or {}) do P[k] = v end
  cls, room = opts.class or "", opts.room or 1
  lockAff = opts.lock or { "recklessness", "reckless" }
  getEpoch = function() return clock end
  target, ataxiaTemp, tAffs = "Bob", {}, {}
  ataxia = { settings = { separator = opts.sep or ";", roundDelivery = opts.flags,
             apostate = { sleep = opts.sleep, opener = opts.opener } },
             playersHere = opts.players or { "Bob" }, afflictions = opts.self or {},
             denizensHere = opts.denizens or { "a baalzadeen", "a fiendish nightmare" },
             vitals = { bal = true, eq = true }, defences = {} }
  ataxiaBasher = { enabled = false }
  gmcp = { Char = { Status = { class = opts.ourClass or "Apostate" }, Vitals = { bal = "1", eq = "1" } },
           Room = { Info = { num = room } } }
  zgui = { roomItemList = opts.pentagram and { ["7"] = "a floating silver pentagram" } or {} }
  reboundHold, ataxiaWhy, ataxia_isClass = nil, nil, nil
  -- The real send wrapper (031) is loaded by one case only; the others send through the plain collector.
  ataxia_sendWrapped, ataxia_traitFilter = nil, nil
  ataxiaBasher_isMounted = nil
  daeggerhere = opts.daegger ~= false
  getAffProbabilityV3 = function(a) return P[a] or 0 end
  haveAffV3 = function(a, th) return (P[a] or 0) >= (th or 0.3) end
  haveAff = function(a) return (P[a] or 0) >= 0.3 end
  isAffCertainV3 = function(a) return (P[a] or 0) >= 1 end
  affConfigV3, getLockStatusV3 = nil, nil
  getLockingAffliction = function(what) if what == "name" then return lockAff[1] end return lockAff[2] end
  ataxia_targetClass = function() return cls end
  canTargetPassiveV3 = function(k) return not (opts.fitnessSpent and k == "passive_fitness") end
  ataxia_defaultCuringPrios = function() return { paralysis = 3, impatience = 4, anorexia = 4, weariness = 6,
    asthma = 7, clumsiness = 7, slickness = 3, stupidity = 8 } end
  tempTimer, killTimer = function() return 1 end, function() end
  tempTrigger, killTrigger = function() return 7 end, function() end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  send = function(cmd) sent[#sent + 1] = cmd end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  cecho, echo = function() end, function() end
  ataxiaEcho = function(t) echoed[#echoed + 1] = t end
  ataxia_echoOnChange, ataxia_saveSettings = nil, function() end
  isTargeted = function(n) return type(n) == "string" and n:lower() == "bob" end
  tarAffed, erAff, onClassCureV3 = function() end, function() end, function() end
  selectString, fg, resetFormat, setBold = function() end, function() end, function() end, function() end
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, pariah, ataxiaWades, ataxiaBoonUse =
    nil, nil, nil, nil, nil, nil
  ataxia_paused = function() return false end
  table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return opts.prefix or "" end
  apostate = nil
  dofile(LEVI .. "levi_scripts/apostate/015_CC_Apostate.lua")
  apostate.state.baalzadeenSummonedAt = opts.summoned ~= false and math.huge or nil
  apostate.state.mode = opts.mode or "lock"
  -- ELIMINATE has its own cases; elsewhere it would take every locked round first.
  if not opts.eliminate then apostate.config.eliminate = false
  -- A target whose class blocker is on him: since 2026-12-18 no finisher goes before it (apostate.lockReady).
  elseif P[lockAff[1]] == nil then P[lockAff[1]] = 1 end
  -- TRAMPLE and SHRIVEL (2026-12-18) have their own file, test_apostate_finish_2026_12_18.lua.
  apostate.config.shrivel = false   -- TRAMPLE is refused here: no mount is known
end

local TRUELOCK = { paralysis = 1, asthma = 1, anorexia = 1, slickness = 1, impatience = 1 }
local function with(base, extra)
  local t = {}
  for k, v in pairs(base) do t[k] = v end
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end
local SLEEPY = with(TRUELOCK, { hypersomnia = 1 })
local function count(list, part)
  local n = 0
  for _, l in ipairs(list) do if has(l, part) then n = n + 1 end end
  return n
end

describe("apostate rounds: one queue entry each (the round shim)", function()
  -- Break-back: take apostate out of ROUND_DEFAULT_ALIAS (ataxia/003): the chain splits and only `wield shield` queues.
  it("a DEADEYES round becomes one server alias and one queue line", function()
    reset()
    apostate.dispatch()
    expect(#sent).toBe(1)
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull freestand lvfreestand")
    expect(raw[#raw]).toBe("setalias lvfreestand wield shield/deadeyes Bob clumsy paralysis/assess Bob/contemplate Bob")
  end)
  -- Break-back: split on `;` alone in apostate.roundPrefix: with the separator `::` the pickups stay in.
  it("combatQueue's pickups stay out, on the configured separator too; stand goes first", function()
    reset({ prefix = "g body;g gold;stand;" })
    apostate.dispatch()
    expect(has(sent[1], "g body")).toBeFalse()
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
    reset({ sep = "::", prefix = "g body::g gold::stand::" })
    apostate.dispatch()
    expect(has(sent[1], "g body")).toBeFalse()
    expect(has(sent[1], "freestand stand;wield shield;deadeyes Bob")).toBeTrue()
  end)
  -- Break-back: put back the paralysis guard (dispatch).
  it("paralysed, the round still goes: the freestand queue waits for the cure", function()
    reset({ self = { paralysis = true } })
    apostate.dispatch()
    expect(#sent).toBe(1)
  end)
  -- Break-back (review saved F3, commands F4): drop apostate.fitRound: a long round goes to the split delivery.
  it("a round over 138 characters drops its riders and stays ONE entry", function()
    reset({ prefix = "stand;" .. ("parry head;"):rep(12) })
    apostate.dispatch()
    expect(#sent).toBe(1)
    expect(has(sent[1], "assess")).toBeFalse()
    expect(has(sent[1], "contemplate")).toBeFalse()
    expect(has(sent[1], "parry")).toBeFalse()
    expect(has(sent[1], "deadeyes Bob clumsy paralysis")).toBeTrue()
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
    expect(count(echoed, "goes raw")).toBe(0)
  end)
  -- Break-back (review tests F1): the repeat rule on the alias path; a changed round rewrites the alias body.
  it("on the alias path a repeated round is not sent again, and a changed one rewrites the alias", function()
    reset()
    ataxia.vitals.bal = false
    apostate.dispatch()
    local first = ataxia_roundDeliver(sent[1])
    expect(ataxia_roundRepeat(first)).toBeFalse()
    clock = clock + 0.15
    apostate.dispatch()
    expect(ataxia_roundRepeat(ataxia_roundDeliver(sent[2]))).toBeTrue()
    P.clumsiness = 1
    apostate.dispatch()
    ataxia_roundDeliver(sent[3])
    expect(has(raw[#raw], "deadeyes Bob weariness paralysis")).toBeTrue()
  end)
end)

describe("apostate: the raw path keeps its riders (review saved F1)", function()
  -- Break-back: send the core alone in raw mode: CONTEMPLATE and the Baalzadeen summon are never sent.
  it("aconfig rounds raw: the attack queued alone, CONTEMPLATE and the summon as their own lines", function()
    reset({ flags = { apostate = "raw" }, summoned = false, denizens = { "a fiendish nightmare" } })
    apostate.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand deadeyes Bob clumsy paralysis")
    expect(sent[2]).toBe("queue add eq summon baalzadeen")
    expect(sent[3]).toBe("queue add eq contemplate Bob")
    expect(apostate.state.baalzadeenSummonedAt).toBeNil()
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued eq command: SUMMON BAALZADEEN")
    expect(apostate.state.baalzadeenSummonedAt).toBe(clock)
  end)
end)

describe("apostate: HIGH 1, the daegger flag", function()
  -- Break-back: read apostate.state.daeggerhere again in needEliminate: the triggers never write it.
  -- Our line "Your daegger comes racing towards you, stopping unnaturally quickly to land in your grasp." is the
  -- trigger's own pattern; no kb/raw file holds our side of it (the third-person form: kb/raw/logs/
  -- 2026-11-01_claes_runewarden-vs-apostate_loss_LcJC-rJ5.txt:927).
  it("trigger 016's real body sets the flag that ELIMINATE reads", function()
    reset({ eliminate = true, affs = TRUELOCK, daegger = false })
    local ok, why = apostate.needEliminate()
    expect(ok).toBeFalse()
    expect(why).toBe("no daegger here")
    expect(gameLine(TR .. "apostate/016_DAEGGER_SUMMONED.lua",
      "Your daegger comes racing towards you, stopping unnaturally quickly to land in your grasp.")).toBeTrue()
    expect(apostate.needEliminate()).toBeTrue()
  end)
  -- Break-back: the old `state.daeggerhere` read in buildPreAttack: every prone round summoned a daegger.
  it("a prone round with the daegger up summons none", function()
    reset({ affs = { prone = 1 } })
    apostate.dispatch()
    expect(has(sent[1], "summon daegger")).toBeFalse()
  end)
end)

describe("apostate: HIGH 2, counters move on the game's run line, never on the press", function()
  -- Break-back: charge any counter in dispatch again (the press): this case sees it move with no run line.
  it("three presses 0.15 s apart with no run line leave every counter at 0, and the routes stay on", function()
    reset({ sleep = true, affs = SLEEPY, summoned = false, denizens = { "a baalzadeen" } })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 0.15 end
    expect(apostate.openerState().tries).toBe(0)
    reset({ sleep = true, affs = SLEEPY, summoned = false, denizens = { "a fiendish nightmare" } })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 0.15 end
    expect(apostate.sleepState().tries).toBe(0)
    expect(apostate.state.baalzadeenSummonedAt).toBeNil()
    expect(apostate.sleepState().ok).toBeNil()
    reset({ eliminate = true, affs = TRUELOCK })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 0.15 end
    expect(apostate.eliminateState().n).toBe(0)
    expect(count(sent, "daegger eliminate Bob")).toBe(3)
    reset({ class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 0.15 end
    expect(apostate.venomState().n).toBe(0)
  end)
  -- Break-back: drop the apostate.queueRan line in clean-up/001: the run line moves nothing.
  it("the run line moves them: the opener try, the sleep try, ELIMINATE and its hold", function()
    reset({ denizens = { "a baalzadeen" } })
    apostate.dispatch()
    expect(ran()).toBeTrue()
    expect(apostate.openerState().tries).toBe(1)
    reset({ sleep = true, affs = SLEEPY })
    apostate.dispatch()
    ran()
    expect(apostate.sleepState().tries).toBe(1)
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch()
    ran()
    expect(apostate.eliminateState().n).toBe(1)
    expect(count(echoed, "DAEGGER ELIMINATE on Bob, try 1 of 2")).toBe(1)
    apostate.dispatch()
    expect(#sent).toBe(1)  -- held while it closes in
  end)
  -- Break-back (state F4): count a sleep try whenever selectCurses chose the pair: a finisher round sent instead counts.
  it("a round that sent a finisher, not the pair, is no sleep try", function()
    reset({ sleep = true, eliminate = true, affs = SLEEPY })
    apostate.dispatch()
    expect(has(sent[1], "daegger eliminate")).toBeTrue()
    ran()
    expect(apostate.sleepState().tries).toBe(0)
  end)
end)

describe("apostate: the lapse, when no run line comes (queue alerts off)", function()
  -- Break-back: commit the charges at the send (no pending entry): the counter moves with no run line and no time.
  it("three presses with no run line and no time passed: every counter at 0", function()
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch(); apostate.dispatch(); apostate.dispatch()
    expect(apostate.eliminateState().n).toBe(0)
    expect(#echoed).toBe(0)
  end)
  -- Break-back: drop apostate.lapse (or its call in dispatch): with no run line ELIMINATE is never counted, so it never
  -- stops. Break-back: let an identical round reset the entry's time (pendRound): the held key never lapses.
  it("the same presses, then the lapse time: exactly 1 counted, said once; a held key does not stop the lapse", function()
    reset({ eliminate = true, affs = TRUELOCK })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 2 end
    apostate.dispatch()
    expect(apostate.eliminateState().n).toBe(1)
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(1)
    expect(count(echoed, "try 1 of 2")).toBe(1)
    -- The held key goes on: the second try lapses too, the notice is not said again for him, and there is no third.
    for _ = 1, 8 do clock = clock + 2; apostate.dispatch() end
    expect(apostate.eliminateState().n).toBe(2)
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(1)
    expect(count(sent, "daegger eliminate Bob")).toBeGreaterThan(1)
    clock = clock + apostate.LAPSE_S + 1
    apostate.dispatch()
    expect(apostate.eliminateState().n).toBe(2)
  end)
  -- Break-back: leave the entry in place when its run line commits it (queueRan): the lapse counts it a second time.
  it("a run line inside the window: counted once, not twice", function()
    reset({ denizens = { "a baalzadeen" } })
    apostate.dispatch()
    ran()
    expect(apostate.openerState().tries).toBe(1)
    clock = clock + apostate.LAPSE_S + 1
    apostate.lapse()
    expect(apostate.openerState().tries).toBe(1)
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(0)
  end)
end)

describe("apostate: the review of b0f917a5", function()
  -- F4. Break-back: drop the rawRounds check in venomGap: the raw round sends `daegger puncture` without its ENVENOM.
  it("raw delivery: no puncture, opener or ELIMINATE without its setup; said once", function()
    reset({ flags = { apostate = "raw" }, class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    apostate.dispatch()
    expect(count(sent, "puncture")).toBe(0)
    reset({ flags = { apostate = "raw" }, denizens = { "a baalzadeen" } })
    apostate.dispatch()
    expect(count(sent, "summon nightmare")).toBe(0)
    reset({ flags = { apostate = "raw" }, eliminate = true, affs = TRUELOCK })
    apostate.dispatch(); apostate.dispatch()
    expect(count(sent, "eliminate")).toBe(0)
    expect(count(echoed, "Raw round delivery")).toBe(1)
  end)
  -- F1. Break-back: drop the queueHeld restart in lapse: a held round lapses and is counted.
  it("paralysed, the key held 3 x 5 s: the held round is not counted before LAPSE_MAX", function()
    reset({ class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }), self = { paralysis = true } })
    for _ = 1, 3 do apostate.dispatch(); clock = clock + 5 end
    apostate.dispatch()
    expect(apostate.venomState().n).toBe(0)
    ataxia.afflictions.paralysis = nil
    clock = clock + apostate.LAPSE_S + 1
    apostate.dispatch()
    expect(apostate.venomState().n).toBe(1)
  end)
  -- F1. Break-back: drop the apostate.queueCleared call in clean-up/001: a clear we did not send keeps the entry, which
  -- lapses and counts. The clear line: kb/raw/live/2026-12-15_lesser_water_elementals.txt:65 ("All queued commands
  -- cleared." rows).
  it("our own clear line keeps the entry; a clear we did not send drops it, uncharged", function()
    reset({ denizens = { "a baalzadeen" } })
    apostate.dispatch()
    ataxia_roundRepeat(ataxia_roundDeliver(sent[1]))   -- the send wrapper passes the line: 003 stamps our clear
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: All queued commands cleared.")
    expect(#ataxiaTemp.apoPending).toBe(1)
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: All queued commands cleared.")
    expect(#ataxiaTemp.apoPending).toBe(0)
    clock = clock + apostate.LAPSE_S + 1
    apostate.lapse()
    expect(apostate.openerState().tries).toBe(0)
  end)
  -- F1. Break-back: let ELIMINATE go while we are stunned (record 204: not while entangled or paralysed).
  it("ELIMINATE waits while we are stunned or bound", function()
    reset({ eliminate = true, affs = TRUELOCK, self = { stun = true } })
    expect(apostate.needEliminate()).toBeFalse()
    reset({ eliminate = true, affs = TRUELOCK, self = { bound = true } })
    expect(apostate.needEliminate()).toBeFalse()
  end)
  -- F2. Break-back: drop the tombstone in queueRan: the late run line of a lapsed round counts a second time.
  it("a lapse, then the real run line: tries 1, not 2", function()
    reset({ denizens = { "a baalzadeen" } })
    apostate.dispatch()
    clock = clock + apostate.LAPSE_S + 1
    apostate.lapse()
    expect(apostate.openerState().tries).toBe(1)
    apostate.dispatch()            -- the held key queues the identical opener round again
    ran(1)                         -- the late run line of the lapsed round
    expect(apostate.openerState().tries).toBe(1)
  end)
  -- F3. Break-back: require pairRanAt alone in noteSleep: with queue alerts off the sleep line is ignored.
  -- The sleep line: kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3688.
  it("queue alerts off: the sleep line 1 s after the press counts, and commits that round", function()
    reset({ sleep = true, affs = SLEEPY, players = { "Vasyly" } })
    target = "Vasyly"
    isTargeted = function(n) return n == "Vasyly" end
    apostate.dispatch()
    clock = clock + 1
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")
    expect(apostate.asleep()).toBeTrue()
    expect(#ataxiaTemp.apoPending).toBe(0)
  end)
  -- F6. Break-back: match by prefix in queueRan: a bare STAND (kb/raw/live/2026-12-15_lesser_water_elementals.txt:67)
  -- commits our `stand;...` round.
  it("a bare STAND run line commits nothing; another class drops the pending entries", function()
    reset({ prefix = "stand;", eliminate = true, affs = TRUELOCK })
    apostate.dispatch()
    expect(has(sent[1], "freestand stand;wield daegger shield;daegger eliminate Bob")).toBeTrue()
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: STAND")
    expect(apostate.eliminateState().n).toBe(0)
    expect(#ataxiaTemp.apoPending).toBe(1)
    gmcp.Char.Status.class = "Magi"
    apostate.lapse()
    expect(#ataxiaTemp.apoPending).toBe(0)
  end)
  -- F8. Break-back: drop the eliminateRefused call in trigger 020 (its line is its own pattern; no kb/raw file holds it),
  -- or set the hold on a lapse.
  it("a refused ELIMINATE ends its hold; a lapsed one sets none", function()
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch(); ran()
    gameLine(TR .. "apostate/020_NOT_WIELDED.lua", "Your daegger is not in your grasp.")
    daeggerhere = true
    clock = clock + 1
    apostate.dispatch()
    expect(count(sent, "daegger eliminate Bob")).toBe(2)
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch()
    clock = clock + apostate.LAPSE_S + 1
    apostate.lapse()
    expect(apostate.eliminateState().n).toBe(1)
    expect(apostate.eliminateState().holdUntil).toBeNil()
  end)
  -- Break-back: compare the subcommand without lower().
  it("apoconfig is case-insensitive", function()
    reset({ affs = SLEEPY })
    matches = { "apoconfig SLEEP On", "SLEEP", "On" }
    body(AL .. "apostate/015_APO_CONFIG.lua")()
    expect(ataxia.settings.apostate.sleep).toBeTrue()
  end)
end)

describe("apostate: the review of 8b3878c4b (the lapse with the key held)", function()
  -- F1. Break-back: drop the LAPSE_MAX clause in lapse(): our own round keeps the queue "held", so nothing is counted
  -- and ELIMINATE repeats without end. 100 presses at 0.43 s (43 s): a commit at sent + 18 s, then the next ELIMINATE
  -- (no hold after a lapse) at about 18.5 s commits at about 36.5 s.
  it("equilibrium never back between presses: ELIMINATE counts twice, said once, then stops", function()
    reset({ eliminate = true, affs = TRUELOCK })
    ataxia.vitals.eq = false
    for _ = 1, 100 do apostate.dispatch(); clock = clock + 0.43 end
    expect(apostate.eliminateState().n).toBe(2)
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(1)
    local last = sent[#sent]
    expect(has(last, "eliminate")).toBeFalse()
  end)
  it("the same for the Shaman puncture: VENOM_TRIES, then the curse rounds", function()
    reset({ class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    ataxia.vitals.eq = false
    -- Commits at about 18, 46 and 74 s: LAPSE_MAX after each send, VENOM_GAP after each commit. 200 presses: 86 s.
    for _ = 1, 200 do apostate.dispatch(); clock = clock + 0.43 end
    expect(apostate.venomState().n).toBe(apostate.VENOM_TRIES)
    expect(has(sent[#sent], "deadeyes Bob")).toBeTrue()
  end)
  -- F1. Break-back: let prone hold every round in queueHeld: a `stand;` round (the free queue) waits for LAPSE_MAX.
  it("prone does not hold a round that starts with stand", function()
    reset({ prefix = "stand;", class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }),
            self = { prone = true } })
    apostate.dispatch()
    expect(has(sent[1], "stand;wield daegger shield;envenom daegger with selarnia")).toBeTrue()
    clock = clock + apostate.LAPSE_S + 1
    apostate.dispatch()
    expect(apostate.venomState().n).toBe(1)
  end)
  -- F2. Break-back: read our own stamp of every sendRound again (a repeat-skipped press stamps one): the foreign clear
  -- reads as ours and the entry stays. The clear line: kb/raw/live/2026-12-15_lesser_water_elementals.txt:65.
  it("a repeat-skipped press, then a foreign clear: the pending entry goes", function()
    reset({ denizens = { "a baalzadeen" } })
    ataxia.vitals.bal = false
    apostate.dispatch()
    ataxia_roundRepeat(ataxia_roundDeliver(sent[1]))
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: All queued commands cleared.")   -- ours
    expect(#ataxiaTemp.apoPending).toBe(1)
    clock = clock + 0.15
    apostate.dispatch()
    expect(ataxia_roundRepeat(ataxia_roundDeliver(sent[2]))).toBeTrue()   -- the wrapper drops the repeat
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: All queued commands cleared.")   -- not ours
    expect(#ataxiaTemp.apoPending).toBe(0)
  end)
  -- F3. Break-back: read the paused `at` in the raw rider's busy check: CONTEMPLATE never goes again off balance.
  -- 16 presses over 16 s, under LAPSE_MAX (18 s), so the lapse does not remove the first entry: only `sent` can free it.
  -- The send wrapper drops the repeated round (it never left Mudlet, so it wiped nothing and the rider stays queued):
  -- emulated here by a wrapper that counts every line but the round as sent.
  it("raw, off balance: CONTEMPLATE goes again after MANA_FRESH, before LAPSE_MAX", function()
    reset({ flags = { apostate = "raw" } })
    ataxia.vitals.bal = false
    ataxia_sendWrapped = true
    send = function(cmd)
      sent[#sent + 1] = cmd
      if not cmd:find("^queue addclearfull") then ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
    end
    for _ = 1, 16 do apostate.dispatch(); clock = clock + 1 end
    expect(count(sent, "queue add eq contemplate Bob")).toBe(2)
  end)
  -- F4. Break-back: measure the sleep line's window from the first send: a sleep 6 s after it, 1 s after a real resend,
  -- is ignored. The sleep line: kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3688.
  it("the sleep line's window runs from the latest real send of that round", function()
    reset({ sleep = true, affs = SLEEPY, players = { "Vasyly" } })
    target = "Vasyly"
    isTargeted = function(n) return n == "Vasyly" end
    ataxia.vitals.bal = false
    apostate.dispatch()
    clock = clock + 5
    apostate.dispatch()           -- the identical round, really sent again
    clock = clock + 1
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")
    expect(apostate.asleep()).toBeTrue()
  end)
end)

describe("apostate: the review of ad36ddb11", function()
  -- F1. Break-back: key pendRound on the unfiltered `fitted`: the alias holds the body without ASSESS (no Health
  -- Inspector), so the run line commits nothing. The run line's form: kb/raw/live/2026-12-15_lesser_water_elementals.txt:67.
  it("the real send wrapper strips ASSESS; the run line of the alias still commits the sleep pair", function()
    reset({ sleep = true, affs = SLEEPY })
    ataxia.settings.traits = { list = { ["mind warden"] = true } }   -- no Health Inspector
    ataxiaTemp.traitGateSaid = true
    local base = {}
    ataxia_rawSend = nil
    send = function(cmd) base[#base + 1] = cmd; return true end
    ataxia_proneShieldFilter, ataxia_silenceFilter = nil, nil
    dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
    apostate.dispatch()
    expect(base[#base]).toBe("queue addclearfull freestand lvfreestand")
    expect(has(base[#base - 1], "assess")).toBeFalse()
    expect(gameLine(TR .. "clean-up/001_Queue_Scanning.lua",
      "[System]: Running queued freestand command: LVFREESTAND")).toBeTrue()
    expect(apostate.sleepState().tries).toBe(1)
    clock = clock + apostate.LAPSE_MAX + 1
    apostate.lapse()
    expect(count(echoed, "SHOWQUEUEALERTS")).toBe(0)
  end)
  -- F4. Break-back: keep the rider entries when a raw round is sent: the entry of the summon that the round's
  -- ADDCLEARFULL wiped stays "busy", so the summon is not queued again, and it can latch "summoned" with no run line.
  it("raw, equilibrium down: a sent round wipes the riders, so the summon is queued again; summoned stays false", function()
    reset({ flags = { apostate = "raw" }, summoned = false, denizens = { "a fiendish nightmare" } })
    ataxia.vitals.eq = false
    apostate.dispatch()
    clock = clock + 1
    apostate.dispatch()
    expect(count(sent, "queue add eq summon baalzadeen")).toBe(2)
    for _ = 1, 60 do apostate.dispatch(); clock = clock + 0.5 end
    expect(apostate.state.baalzadeenSummonedAt).toBeNil()
  end)
end)

describe("apostate: HIGH 3, CONTEMPLATE rides until a fresh reading is there", function()
  -- Break-back: put back "sent in the last 10 s" in contemplateDue: the second round loses it.
  it("two presses: both rounds carry CONTEMPLATE; a fresh reading ends it", function()
    reset()
    apostate.dispatch()
    clock = clock + 2
    apostate.dispatch()
    expect(has(sent[1], "contemplate Bob")).toBeTrue()
    expect(has(sent[2], "contemplate Bob")).toBeTrue()
    ataxiaTemp.manaReading = { who = "bob", pct = 80, at = clock }
    apostate.dispatch()
    expect(has(sent[3], "contemplate Bob")).toBeFalse()
  end)
  it("CATHARSIS reads a fresh CONTEMPLATE only", function()
    reset()
    pm = 20
    expect(apostate.needCatharsis()).toBeFalse()
    ataxiaTemp.manaReading = { who = "bob", pct = 40, at = clock - 11 }
    expect(apostate.needCatharsis()).toBeFalse()
    ataxiaTemp.manaReading.at = clock - 2
    expect(apostate.needCatharsis()).toBeTrue()
  end)
end)

describe("apostate: the records against the code", function()
  it("a Magi's class lock (haemophilia) is never stared; PLAGUE (voyria) instead", function()
    reset({ lock = { "haemophilia", "haemophilia" }, affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    apostate.dispatch()
    expect(has(sent[1], "haemophilia")).toBeFalse()
    expect(has(sent[1], "plague")).toBeTrue()
  end)
  it("anorexia pairs with SICKEN only while slickness is uncertain", function()
    reset({ affs = { slickness = 1, asthma = 1 } })
    expect(apostate.selectSecondaryCurse("anorexia")).toBe("paralysis")
    reset({ affs = { slickness = 0.5, asthma = 1 } })
    expect(apostate.selectSecondaryCurse("anorexia")).toBe("sicken")
  end)
  it("in a group DEMON CORRUPT is an execute that kills, never the mana setup", function()
    reset({ mode = "group" })
    ataxiaTemp.manaReading = { who = "bob", pct = 10, at = clock }
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 9999, "Bob", clock
    expect(apostate.needCorrupt()).toBeFalse()
    P = { paralysis = 1, asthma = 1, stupidity = 1 }
    ataxiaTemp.lastAssess = 1
    expect(apostate.needCorrupt()).toBeTrue()
  end)
end)

describe("apostate: the FITNESS counter and the learned cure order", function()
  it("against a FITNESS class weariness goes first, not while his FITNESS is spent", function()
    reset({ class = "runewarden" })
    expect(apostate.selectPrimaryCurse()).toBe("weariness")
    reset({ class = "runewarden", fitnessSpent = true })
    expect(apostate.selectPrimaryCurse()).toBe("clumsy")
  end)
  -- Phase 3 (2026-12-18): "cures before" reads the live opponent model (ataxiaOpponent, ataxia/014) while it is
  -- confident, else the package's priorities; the older V3 vote set (ataxiaTemp.opponentVotes) is gone.
  -- Break-back: curedBefore without the model (package priorities only): the confident asthma-first order still sends
  -- manaleech.
  it("a confident learned asthma-first order holds manaleech back; an unconfident one does not", function()
    reset({ affs = { asthma = 1 } })
    expect(apostate.selectPrimaryCurse()).toBe("manaleech")
    local R = { asthma = 1, paralysis = 2, impatience = 3, anorexia = 4, slickness = 5, stupidity = 6, weariness = 7 }
    local sure = true
    ataxiaOpponent = { confident = function() return sure, 0.7 end, rank = function(_, a) return R[a] end }
    expect(apostate.selectPrimaryCurse()).toBe("impatience")
    sure = false
    expect(apostate.selectPrimaryCurse()).toBe("manaleech")
    ataxiaOpponent = nil
  end)
  -- Break-back: put the old ataxia_cureOrderObserve call back in onHerbCureV3: opponentVotes is written again.
  it("the V3 eat stamps his last herb before the eat is charged, and writes no vote set", function()
    reset()
    dofile(LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua")
    curingTable = { kelp = { "weariness", "asthma", "healthleech", "clumsiness", "sensitivity" },
                    bloodroot = { "paralysis", "slickness" } }
    P = { asthma = 1, paralysis = 1, clumsiness = 1 }
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    v3Echo = function() end
    pcall(onHerbCureV3, "kelp")
    expect(ataxiaTemp.opponentVotes).toBeNil()
    expect(ataxia_cureOrderObserve).toBeNil()
    expect(ataxiaTemp.tarLastEat.herb).toBe("kelp")
    expect(ataxiaTemp.tarLastEat.who).toBe("bob")
    expect(ataxiaTemp.opponentOrder).toBeNil()
  end)
end)

describe("apostate: the sleep finisher, OFF by default", function()
  -- Break-back: default `sleep` on (apostate.SETTING_DEFAULTS): the pair goes with no player choice.
  it("off by default; `apoconfig sleep on` (the REAL alias) turns it on and saves it", function()
    reset({ affs = SLEEPY })
    apostate.dispatch()
    expect(has(sent[1], "sleep sleep")).toBeFalse()
    matches = { "apoconfig sleep on", "sleep", "on" }
    body(AL .. "apostate/015_APO_CONFIG.lua")()
    expect(ataxia.settings.apostate.sleep).toBeTrue()
    apostate.dispatch()
    expect(has(sent[2], "deadeyes Bob sleep sleep")).toBeTrue()
  end)
  -- Break-back: drop the class gate or the "after our pair" gate in noteSleep: another class, or someone else's sleep,
  -- moves our route. The sleep line: kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3688 ("Vasyly's eyes close...").
  it("a sleep line counts only for an Apostate and only after OUR pair ran", function()
    reset({ sleep = true, affs = SLEEPY, players = { "Vasyly" } })
    target = "Vasyly"
    isTargeted = function(n) return n == "Vasyly" end
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")
    expect(apostate.asleep()).toBeFalse()
    apostate.dispatch()
    ran()
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")
    expect(apostate.asleep()).toBeTrue()
    reset({ sleep = true, affs = SLEEPY, ourClass = "Magi" })
    target = "Vasyly"
    apostate.sleepState().pairRanAt = clock
    isTargeted = function(n) return n == "Vasyly" end
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")
    expect(apostate.asleep()).toBeFalse()
  end)
  -- Break-back: judge SLEEP_HOLD on any wake line. The self-wake: kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3694;
  -- the blow: "Makaeyla wakes up with a gasp of pain." (kb/raw/logs, the pattern's second line).
  it("only the self-wake within 1 s ends the route; a wake by a blow judges nothing", function()
    local function slept(name)
      reset({ sleep = true, affs = SLEEPY })
      target = name
      isTargeted = function(n) return n == name end
      apostate.sleepState().pairRanAt = clock
      gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", name .. "'s eyes close suddenly as he falls asleep.")
      clock = clock + 0.1
    end
    slept("Makaeyla")
    gameLine(TR .. "passive_active/021_Waking_Up.lua", "Makaeyla wakes up with a gasp of pain.")
    expect(apostate.asleep()).toBeFalse()
    expect(apostate.sleepState().ok).toBeNil()
    slept("Vasyly")
    gameLine(TR .. "passive_active/021_Waking_Up.lua", "Vasyly opens his eyes and yawns mightily.")
    expect(apostate.sleepState().ok).toBeFalse()
    expect(count(echoed, "sleep route is off")).toBe(1)
  end)
  -- Break-back: drop the stareSeen in noteSleep: a real sleep with no stare line still switches to STARE.
  it("no sleep stare line within 3 s switches to STARE once; a real sleep line cancels the switch", function()
    reset({ sleep = true, affs = SLEEPY })
    apostate.dispatch()
    ran()
    clock = clock + 3.1
    apostate.dispatch()
    expect(has(sent[2], "stare Bob sleep")).toBeTrue()
    expect(count(echoed, "STARE Bob SLEEP from now on")).toBe(1)
    reset({ sleep = true, affs = SLEEPY })
    apostate.dispatch()
    ran()
    gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Bob's eyes close suddenly as he falls asleep.")
    clock = clock + 13
    apostate.dispatch()
    expect(has(sent[#sent], "stare Bob sleep")).toBeFalse()
  end)
  -- Break-back: drop the othersHere or the group gate in needSleepTrample: a prone ally is crushed (record 1531).
  it("asleep: two tramples then VIVISECT when alone with him; none with another player here or in a group", function()
    reset({ sleep = true, affs = SLEEPY })
    ataxiaBasher_isMounted = function() return true end   -- TRAMPLE is the mount's (2026-12-18)
    apostate.sleepState().pairRanAt = clock
    apostate.noteSleep("Bob")
    for i = 1, 3 do apostate.dispatch(); ran(i); clock = clock + 1 end
    expect(has(sent[1], "trample")).toBeTrue()
    expect(has(sent[2], "trample")).toBeTrue()
    expect(has(sent[3], "vivisect Bob")).toBeTrue()
    reset({ sleep = true, affs = SLEEPY, players = { "Bob", "Gavai" } })
    apostate.sleepState().pairRanAt = clock
    apostate.noteSleep("Bob")
    apostate.dispatch()
    expect(has(sent[1], "trample")).toBeFalse()
    reset({ sleep = true, mode = "group", affs = SLEEPY })
    apostate.sleepState().pairRanAt = clock
    apostate.noteSleep("Bob")
    apostate.dispatch()
    expect(has(sent[1], "trample")).toBeFalse()
  end)
end)

describe("apostate: trigger 027 records sleep only (review state F9)", function()
  -- Break-back: put `tarAffed("prone")` back in 027: trigger 429 already marks prone on this line, a third time here.
  it("the sleep line gives sleep, not prone (kb/raw/logs/2026-11-03_shikudo-group-alias.txt:3688)", function()
    reset()
    local got = {}
    tarAffed = function(a) got[#got + 1] = a end
    isTargeted = function(n) return n == "Vasyly" end
    expect(gameLine(TR .. "apostate/027_TARGET_SLEEPS.lua", "Vasyly's eyes close suddenly as he falls asleep.")).toBeTrue()
    expect(table.concat(got, ",")).toBe("sleep")
    expect(TL.anyMatches(TL.patterns(TR .. "429_Proned.lua"), "Vasyly's eyes close suddenly as he falls asleep.")).toBeTrue()
  end)
end)

describe("apostate: DAEGGER ELIMINATE when he cannot stop it", function()
  it("only on a paralysed, truelocked target, never while we are webbed", function()
    reset({ eliminate = true, affs = with(TRUELOCK, { paralysis = 0.5 }) })
    apostate.dispatch()
    expect(has(sent[1], "eliminate")).toBeFalse()
    reset({ eliminate = true, affs = TRUELOCK, self = { webbed = true } })
    apostate.dispatch()
    expect(has(sent[1], "eliminate")).toBeFalse()
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand wield daegger shield;daegger eliminate Bob")
  end)
  it("two tries RUN a target; the hold after each, said once", function()
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch(); ran()
    clock = clock + 1
    apostate.dispatch(); apostate.dispatch()
    expect(#sent).toBe(1)
    clock = clock + apostate.ELIMINATE_HOLD
    apostate.dispatch(); ran()
    clock = clock + apostate.ELIMINATE_HOLD + 0.1
    apostate.dispatch()
    expect(count(sent, "daegger eliminate Bob")).toBe(2)
    expect(count(echoed, "closes in")).toBe(1)
  end)
end)

describe("apostate: per-target state and the death line", function()
  -- Break-back: key the state by one slot again: Bob's tries reset when Gavai is targeted, or a death keeps them.
  -- The death line: kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt:520 ("Sadey has been slain by Valkyri.").
  it("each target keeps its own counters, and his death clears them", function()
    reset({ eliminate = true, affs = TRUELOCK })
    apostate.dispatch(); ran()
    target = "Sadey"
    clock = clock + 5
    expect(apostate.eliminateState().n).toBe(0)
    apostate.eliminateState().n = 1
    target = "Bob"
    expect(apostate.eliminateState().n).toBe(1)
    gameLine(TR .. "401_Target_Has_Died.lua", "Sadey has been slain by Valkyri.")
    target = "Sadey"
    expect(apostate.eliminateState().n).toBe(0)
  end)
end)

describe("apostate: the venom gap (selarnia against a Shaman)", function()
  it("near the lock a Shaman gets selarnia by puncture, three runs at most; a knight never", function()
    reset({ class = "shaman", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    for i = 1, 5 do apostate.dispatch(); ran(i); clock = clock + 11 end
    expect(count(sent, "envenom daegger with selarnia;daegger puncture Bob")).toBe(3)
    reset({ class = "runewarden", affs = with(TRUELOCK, { manaleech = 1, weariness = 1 }) })
    apostate.dispatch()
    expect(has(sent[1], "puncture")).toBeFalse()
  end)
end)

describe("apostate: the opener", function()
  it("no daemon and no pentagram: carve, then summon, as one round", function()
    reset({ denizens = { "a baalzadeen" }, daegger = false })
    apostate.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand summon daegger;wield daegger shield;carve pentagram;summon nightmare")
  end)
  -- Break-back (commands F6): the opener before the kill checks: a due ELIMINATE waits behind it.
  it("a due finisher goes before the opener", function()
    reset({ eliminate = true, denizens = { "a baalzadeen" }, affs = TRUELOCK })
    apostate.dispatch()
    expect(has(sent[1], "daegger eliminate Bob")).toBeTrue()
  end)
  -- Break-back (commands F5): return nil for any wrong daemon: with no pentagram the opener stalls.
  it("a wrong daemon and no pentagram: carve and summon anyway", function()
    reset({ denizens = { "a baalzadeen", "a razor fiend" } })
    apostate.dispatch()
    expect(has(sent[1], "carve pentagram;summon nightmare")).toBeTrue()
  end)
  -- Break-back (saved F4): ignore the saved setting: `apoconfig opener off` (the REAL alias) changes nothing.
  it("`apoconfig opener off` turns it off and saves it", function()
    reset({ denizens = { "a baalzadeen" } })
    matches = { "apoconfig opener off", "opener", "off" }
    body(AL .. "apostate/015_APO_CONFIG.lua")()
    expect(ataxia.settings.apostate.opener).toBeFalse()
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob")).toBeTrue()
  end)
  -- Break-back (state F8): drop triesSaid: the bound is silent. The refusal line is ours, from the fight log
  -- <profile>/fightlogs/2026-12-16_085948_Arcturus.log at 09:05:32.258 (not in kb/raw: the log holds chat).
  it("two opener rounds RUN a room, said once; two refusal lines end it, said once", function()
    reset({ denizens = { "a baalzadeen" } })
    for i = 1, 4 do apostate.dispatch(); ran(i) end
    expect(count(sent, "summon nightmare")).toBe(2)
    expect(count(echoed, "opener rounds ran in this room")).toBe(1)
    reset({ denizens = { "a baalzadeen" } })
    local L = "That creature requires the presence of a pentagram to be summoned from Hell."
    gameLine(TR .. "apostate/026_NO_PENTAGRAM.lua", L)
    gameLine(TR .. "apostate/026_NO_PENTAGRAM.lua", L)
    gameLine(TR .. "apostate/026_NO_PENTAGRAM.lua", L)
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob")).toBeTrue()
    expect(count(echoed, "refused")).toBe(1)
    gmcp.Room.Info.num = 2
    apostate.dispatch()
    expect(has(sent[2], "summon nightmare")).toBeTrue()
  end)
end)

describe("apostate: every hold says why, once", function()
  it("not in the room: one echo for many presses, and a sent round clears it", function()
    reset()
    ataxia.playersHere = { "Claes" }
    apostate.dispatch(); apostate.dispatch(); apostate.dispatch()
    expect(#sent).toBe(0)
    expect(#echoed).toBe(1)
    ataxia.playersHere = { "Bob" }
    apostate.dispatch()
    expect(#sent).toBe(1)
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_apostate_phase2_2026_12_17.lua stopped early: " .. tostring(fileErr)) end
