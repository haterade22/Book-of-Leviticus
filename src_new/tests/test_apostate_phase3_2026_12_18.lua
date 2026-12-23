-- Apostate phase 3 of the adaptive offense (2026-12-18): the asthma check, the LOCK/MENTAL loop, ach-13's learned
-- paralysis slot, DAEGGER HUNT on the MENTAL route, and our defence against an Apostate (mana before CATHARSIS). The
-- design, the simulation and the maintainer's words behind each rule: .claude/classes/apostate.md, "Phase 3". These cases
-- run the REAL apostate/015, the REAL round shim (ataxia/003), the REAL V3 file (affliction_tracking_core/007), the REAL
-- trigger bodies and patterns (462 NEW_DEADEYES, clean-up/001) and the REAL alias apoconfig (apostate/015), and the REAL
-- defence script (algedonic_defense_1.0/001). Our own stare line ("Summoning up the curse of manaleech, you stare at X,
-- giving him the evil eye.") is in no file of kb/raw: it is trigger 462's pattern, and our fight log against Arcturus
-- (<profile>/fightlogs/2026-12-16_085948_Arcturus.log, outside git) holds 318 such lines. Each case names its break-back.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local TL = dofile("src_new/tests/trigger_lib.lua")
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local sent, raw, echoed, P, clock, cls, timers, triggers

local function read(path) local f = assert(io.open(path, "r")); local t = f:read("*a"); f:close(); return t end
local function body(path) return assert((loadstring or load)(read(path):match("%]%]%-%-\r?\n(.*)$"), path)) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

local function gameLine(path, line)
  matches = TL.captures(TL.patterns(path), line)
  if not matches then return false end
  body(path)()
  return true
end

-- The game runs our queued round (the run line's form: kb/raw/live/2026-12-15_lesser_water_elementals.txt:67).
local function ran(n)
  local line = ataxia_roundDeliver(sent[n or #sent])
  local qtype, name = line:match("^queue %a+ (%a+) (.+)$")
  return gameLine(TR .. "clean-up/001_Queue_Scanning.lua",
    "[System]: Running queued " .. qtype .. " command: " .. name:upper())
end

-- Our stare line at Bob (trigger 462).
local function stare(curse)
  return gameLine(TR .. "462_NEW_DEADEYES.lua",
    "Summoning up the curse of " .. curse .. ", you stare at Bob, giving him the evil eye.")
end

-- Run every timer that is due by now (tempTimer is collected, not fired).
local function wait(dt)
  clock = clock + dt
  for _, x in ipairs(timers) do
    if not x.done and x.at <= clock then x.done = true; x.fn() end
  end
end

local function reset(opts)
  opts = opts or {}
  sent, raw, echoed, clock, timers, triggers = {}, {}, {}, 1000, {}, {}
  P = {}
  for k, v in pairs(opts.affs or {}) do P[k] = v end
  cls = opts.class or ""
  getEpoch = function() return clock end
  target, ataxiaTemp, tAffs = "Bob", {}, {}
  ataxia = { settings = { separator = ";", apostate = opts.settings or {} },
             playersHere = { "Bob" }, afflictions = opts.self or {},
             denizensHere = { "a baalzadeen", "a fiendish nightmare" },
             vitals = { bal = true, eq = true }, defences = {} }
  ataxiaBasher = { enabled = false }
  gmcp = { Char = { Status = { class = "Apostate" }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = { num = 1 } } }
  zgui = { roomItemList = {} }
  reboundHold, ataxiaWhy, ataxia_isClass, ataxiaOpponent = nil, nil, nil, opts.model
  ataxia_sendWrapped, ataxia_traitFilter = nil, nil
  daeggerhere = opts.daegger ~= false
  getAffProbabilityV3 = function(a) return P[a] or 0 end
  haveAffV3 = function(a, th) return (P[a] or 0) >= (th or 0.3) end
  haveAff = function(a) return (P[a] or 0) >= 0.3 end
  isAffCertainV3 = function(a) return (P[a] or 0) >= 1 end
  affConfigV3, getLockStatusV3 = nil, nil
  getLockingAffliction = function(what) if what == "name" then return "recklessness" end return "reckless" end
  ataxia_targetClass = function() return cls end
  canTargetPassiveV3 = function() return true end
  ataxia_defaultCuringPrios = function() return { paralysis = 3, impatience = 4, anorexia = 4, weariness = 6,
    asthma = 7, clumsiness = 7, slickness = 3, stupidity = 8 } end
  tempTimer = function(t, fn) timers[#timers + 1] = { at = clock + t, fn = fn, t = t }; return #timers end
  killTimer = function(i) if timers[i] then timers[i].done = true end end
  tempTrigger = function(pat, fn) triggers[#triggers + 1] = { pat = pat, fn = fn }; return #triggers end
  tempRegexTrigger = tempTrigger
  killTrigger = function() end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  send = function(cmd) sent[#sent + 1] = cmd end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  cecho, echo = function() end, function() end
  ataxiaEcho = function(t) echoed[#echoed + 1] = t end
  ataxia_echoOnChange, ataxia_saveSettings = nil, function() end
  isTargeted = function(n) return type(n) == "string" and n:lower() == "bob" end
  tarAffed, erAff, onClassCureV3, weighAffV3 = function() end, function() end, function() end, function() end
  affed, partyrelay = nil, nil
  cureBalancesV3, cureBalanceTimingsV3 = {}, { pipe = 1.5 }
  selectString, fg, resetFormat, setBold = function() end, function() end, function() end, function() end
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, pariah, ataxiaWades, ataxiaBoonUse =
    nil, nil, nil, nil, nil, nil
  ataxia_paused = function() return false end
  table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end
  apostate = nil
  dofile(LEVI .. "levi_scripts/apostate/015_CC_Apostate.lua")
  apostate.state.baalzadeenSummonedAt = math.huge
  apostate.state.mode = opts.mode or "lock"
  apostate.config.eliminate = false
  apostate.config.opener = false
  -- A fresh CONTEMPLATE, so no CONTEMPLATE rides (it is due whenever no reading under 10 s is there).
  if opts.mana ~= false then ataxiaTemp.manaReading = { who = "bob", at = clock, pct = 90 } end
end

-- His smoke line: V3 starts the pipe balance (onSmokeCureV3 -> the REAL startCureBalanceV3 of 007), which is how the
-- check reads "he smoked".
local function smoke()
  cureBalanceTimerIDsV3 = cureBalanceTimerIDsV3 or {}
  startCureBalanceV3("pipe")
end

local function model(ranks, sure, smokeClock)
  return { confident = function() return sure ~= false, 0.7, "test" end,
           rank = function(_, a) return ranks[a] end,
           clock = function(_, ch) if ch == "smoke" then return smokeClock end end }
end

local ASTHMA_LEECH = { asthma = 1, manaleech = 1, paralysis = 1 }

describe("apostate phase 3: the asthma check", function()
  -- Break-back: drop the "stuck" branch of selectPrimaryCurse: curse 1 goes on to impatience.
  it("no smoke within his smoke clock after manaleech: asthma stuck, SICKEN (slickness) next", function()
    reset({ affs = ASTHMA_LEECH, model = model({}, false, 1.48) })
    expect(stare("manaleech")).toBeTrue()
    expect(#timers).toBe(1)
    expect(math.abs(timers[1].t - 1.98) < 1e-9).toBeTrue()   -- his smoke clock 1.48 + 0.5
    expect(apostate.selectPrimaryCurse()).toBe("impatience")  -- before the watch ends: no result yet
    wait(2.0)
    expect(apostate.probeState().result).toBe("stuck")
    expect(apostate.selectPrimaryCurse()).toBe("sicken")
    -- The result lives PROBE_LIFE (6 s).
    wait(6.5)
    expect(apostate.selectPrimaryCurse()).toBe("impatience")
  end)
  -- Break-back: drop the "cured" branch: curse 1 goes to the kelp stack (clumsy) first.
  it("he smokes in the window: asthma was cured, asthma again at once (not the kelp stack)", function()
    reset({ affs = ASTHMA_LEECH })
    dofile(LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua")
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    cureBalancesV3, cureBalanceTimingsV3, cureBalanceTimerIDsV3 = {}, { pipe = 1.5 }, {}
    expect(stare("manaleech")).toBeTrue()
    expect(timers[1].t).toBe(2.5)                              -- no smoke clock of his yet: the default
    wait(1.0)
    smoke()
    P.asthma = 0                                               -- the smoke proved asthma absent (V3)
    wait(1.6)
    expect(apostate.probeState().result).toBe("cured")
    expect(apostate.probeState().losses).toBe(1)
    expect(apostate.selectPrimaryCurse()).toBe("asthma")
    apostate.state.adapt = {}
    apostate.selectPrimaryCurse()
    expect(has(apostate.state.adapt[1], "he smoked in 2.5 s")).toBeTrue()
  end)
  -- Break-back: arm DISFIGURE on the asthma round (the old cue) with the check on.
  it("DISFIGURE rides the manaleech round, cued on OUR manaleech stare line at Bob; once per asthma", function()
    reset({ affs = { asthma = 1 } })
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob manaleech paralysis")).toBeTrue()
    expect(#triggers).toBe(1)
    expect(triggers[1].pat).toBe("curse of (?:manaleech|sicken), you stare at Bob")
    apostate.dispatch()
    expect(#triggers).toBe(1)                                  -- the held key arms no second one
    -- The asthma round itself arms nothing with the check on.
    reset({ affs = { clumsiness = 1, weariness = 1 } })
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob asthma")).toBeTrue()
    expect(#triggers).toBe(0)
  end)
  -- Break-back: apostate.disfigureCue ignores the setting: `apoconfig check off` keeps the manaleech cue.
  it("`apoconfig check off` (the REAL alias) gives back the old asthma-round DISFIGURE", function()
    reset({ affs = { clumsiness = 1, weariness = 1 } })
    matches = { "apoconfig check off", "check", "off" }
    body(AL .. "apostate/015_APO_CONFIG.lua")()
    expect(ataxia.settings.apostate.check).toBeFalse()
    apostate.dispatch()
    expect(triggers[1].pat).toBe("curse of asthma, you stare at Bob")
  end)
end)

describe("apostate phase 3: the LOCK/MENTAL loop", function()
  local function cured()
    stare("manaleech")
    wait(1.0); smoke(); wait(1.6)
  end
  -- Break-back: FORK_LOSSES = 99: the route stays LOCK.
  it("two cured asthmas fork to the MENTAL route (one echo); its curses are the mental flood", function()
    reset({ affs = { asthma = 1 } })
    dofile(LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua")
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    cureBalancesV3, cureBalanceTimingsV3, cureBalanceTimerIDsV3 = {}, { pipe = 1.5 }, {}
    cured()
    apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
    cured()
    apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    expect(has(sent[#sent], "deadeyes Bob impatience paralysis")).toBeTrue()
    local n = 0
    for _, e in ipairs(echoed) do if has(e, "Route MENTAL") then n = n + 1 end end
    expect(n).toBe(1)
    apostate.dispatch(); apostate.dispatch()
    n = 0
    for _, e in ipairs(echoed) do if has(e, "Route MENTAL") then n = n + 1 end end
    expect(n).toBe(1)
  end)
  -- Break-back: drop the goldenseal branch of apostate.route: the route stays MENTAL.
  it("his goldenseal eat (the REAL V3 eat stamp) sends it back to LOCK; an eat before the fork does not", function()
    reset({ affs = { asthma = 1 } })
    dofile(LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua")
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    v3Echo = function() end
    curingTable = { goldenseal = { "impatience", "stupidity", "dizziness", "epilepsy" } }
    cureBalancesV3, cureBalanceTimingsV3, cureBalanceTimerIDsV3 = {}, { pipe = 1.5 }, {}
    pcall(onHerbCureV3, "goldenseal")                         -- before the fork: no effect later
    cured(); apostate.dispatch(); cured(); apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    wait(1)
    apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    pcall(onHerbCureV3, "goldenseal")
    wait(0.1)
    apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
  end)
  -- Break-back: drop the MENTAL_MAX bound: the route stays MENTAL with no goldenseal eat.
  it("a MENTAL route with no goldenseal eat ends after MENTAL_MAX, said once", function()
    reset({ affs = { asthma = 1 } })
    apostate.probeState().losses = 2
    apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    wait(29); apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    wait(1.5); apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
    expect(has(echoed[#echoed], "no goldenseal eat in 30 s")).toBeTrue()
  end)
  -- Break-back: count a loss on the dispatch (the key press) instead of the watch's end.
  it("a held key moves nothing: 20 presses 0.43 s apart with no game line leave no result, no loss, LOCK", function()
    reset({ affs = { asthma = 1 } })
    for _ = 1, 20 do apostate.dispatch(); wait(0.43) end
    expect(apostate.probeState().losses).toBe(0)
    expect(apostate.probeState().result).toBeNil()
    expect(apostate.state.route).toBe("lock")
    expect(#timers).toBe(0)
  end)
  -- Break-back: drop the FIGHT_GAP reset in noteStare: an old fight's losses fork the new one.
  it("a new fight (no stare of ours for 60 s) starts at LOCK with no losses", function()
    reset({ affs = { asthma = 1 } })
    stare("asthma")
    apostate.probeState().losses = 1
    wait(61)
    stare("asthma")
    expect(apostate.probeState().losses).toBe(0)
  end)
  -- Break-back: route() ignores the mode: xx (mental mode) or sr (group) would fork.
  it("only lock mode forks; `apoconfig fork off` keeps LOCK", function()
    reset({ affs = { asthma = 1 }, mode = "group" })
    apostate.probeState().losses = 5
    apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
    reset({ affs = { asthma = 1 }, settings = { fork = false } })
    apostate.probeState().losses = 5
    apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
  end)
end)

describe("apostate phase 3: ach-13, the learned paralysis slot (OFF by default)", function()
  local RANKS = { paralysis = 1, clumsiness = 9, asthma = 5 }
  -- Break-back: SETTING_DEFAULTS paraslot = true: the confident model moves paralysis with no player choice.
  it("off by default; `apoconfig paraslot on` (the REAL alias): paralysis first when he cures it first", function()
    reset({ model = model(RANKS) })
    expect(table.concat(apostate.selectCurses(), " ")).toBe("clumsy paralysis")
    matches = { "apoconfig paraslot on", "paraslot", "on" }
    body(AL .. "apostate/015_APO_CONFIG.lua")()
    apostate.state.adapt = {}
    expect(table.concat(apostate.selectCurses(), " ")).toBe("paralysis clumsy")
    expect(has(apostate.state.adapt[1], "source MODEL conf 0.70")).toBeTrue()
  end)
  -- Break-back: drop the confidence gate (modelRank): an unconfident model moves paralysis too.
  it("an unconfident model, or no model, leaves today's pair", function()
    reset({ model = model(RANKS, false), settings = { paraslot = true } })
    expect(table.concat(apostate.selectCurses(), " ")).toBe("clumsy paralysis")
    reset({ settings = { paraslot = true } })
    expect(table.concat(apostate.selectCurses(), " ")).toBe("clumsy paralysis")
  end)
  it("he cures curse 1's affliction before paralysis: paralysis keeps the safe slot, and the log says why", function()
    reset({ model = model({ paralysis = 9, clumsiness = 2 }), settings = { paraslot = true } })
    apostate.state.adapt = {}
    expect(table.concat(apostate.selectCurses(), " ")).toBe("clumsy paralysis")
    expect(has(apostate.state.adapt[1], "paralysis keeps the safe slot")).toBeTrue()
  end)
end)

describe("apostate phase 3: DAEGGER HUNT on the MENTAL route (OFF by default)", function()
  -- Break-back: charge `hunted` on the press (in buildAttack): the second press sends no hunt before the run line.
  it("rides once per MENTAL route, last in the round, charged on the run line", function()
    reset({ affs = { asthma = 1 }, settings = { hunt = true } })
    apostate.probeState().losses = 2
    apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    expect(has(sent[#sent], ";assess Bob;daegger hunt Bob")).toBeTrue()
    apostate.dispatch()                                        -- the held key, no run line yet
    expect(has(sent[#sent], "daegger hunt Bob")).toBeTrue()
    expect(ran()).toBeTrue()
    expect(apostate.routeState().hunted).toBeTrue()
    apostate.dispatch()
    expect(has(sent[#sent], "daegger hunt")).toBeFalse()
  end)
  it("off by default; never with a CONTEMPLATE due (it spends the equilibrium CONTEMPLATE needs)", function()
    reset({ affs = { asthma = 1 } })
    apostate.probeState().losses = 2
    apostate.dispatch()
    expect(has(sent[#sent], "daegger hunt")).toBeFalse()
    reset({ affs = { asthma = 1 }, settings = { hunt = true }, mana = false })
    apostate.probeState().losses = 2
    apostate.dispatch()
    expect(has(sent[#sent], "daegger hunt")).toBeFalse()
    expect(has(sent[#sent], "contemplate Bob")).toBeTrue()
  end)
  -- The slowed pick (ataxia/003 roundSlowPick): a slowed round sends ONE command; it must be the DEADEYES.
  it("a slowed round with the hunt rider sends the DEADEYES", function()
    reset({ affs = { asthma = 1 }, settings = { hunt = true } })
    apostate.probeState().losses = 2
    ataxia.retardation, retardDropDetectionTimer = true, 1
    apostate.dispatch()
    expect(has(sent[#sent], "daegger hunt Bob")).toBeTrue()
    ataxia_roundDeliver(sent[#sent])                           -- what the send wrapper (031) does with the queue line
    local text = ataxiaTemp.roundSend and ataxiaTemp.roundSend.aliases.lvfreestand
      and ataxiaTemp.roundSend.aliases.lvfreestand.text
    expect(tostring(text):find("^deadeyes Bob ") ~= nil).toBeTrue()
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)
end)

describe("our defence against an Apostate: mana before the CATHARSIS line", function()
  local curing
  local function fresh(hp, mp, affs)
    curing = {}
    ataxia = { settings = { priohealth = true }, afflictions = affs or {}, defences = {}, playersHere = { "Bob" } }
    ataxiaTemp, target = {}, "Bob"
    classDetect = nil
    gmcp = { Char = { Vitals = { hp = tostring(hp * 50), maxhp = "5000", mp = tostring(mp * 40), maxmp = "4000" } } }
    getEpoch = function() return clock end
    registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
    Algedonic = {}
    dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
    Algedonic.Echo = function() end
    ataxia_sendCuringPriority = function(cmd) curing[#curing + 1] = cmd end
    ataxia_targetClass = function() return "apostate" end
  end
  -- Break-back: drop the Apostate row of Algedonic.MANA_LINES, or the "on" condition: no mana order.
  it("an Apostate here and our mana at 70%: mana first; mana back to 92%: health first", function()
    clock = 1000
    fresh(80, 70)
    expect(Algedonic.classMana("Apostate")).toBeTrue()
    expect(table.concat(curing, ",")).toBe("curing priority mana")
    gmcp.Char.Vitals.mp = tostring(92 * 40)
    clock = clock + 11
    expect(Algedonic.classMana("Apostate")).toBeFalse()
    expect(curing[#curing]).toBe("curing priority health")
  end)
  it("manaleech on us raises the line to 85%; no Apostate here: nothing", function()
    clock = 1000
    fresh(80, 82, { manaleech = true })
    expect(Algedonic.classMana("Apostate")).toBeTrue()
    fresh(80, 82)
    expect(Algedonic.classMana("Apostate")).toBeFalse()
    fresh(80, 60)
    ataxia_targetClass = function() return "serpent" end
    expect(Algedonic.classMana("Apostate")).toBeFalse()
    expect(#curing).toBe(0)
  end)
  it("low health keeps health first (under 30% with mana at 65% or less)", function()
    clock = 1000
    fresh(25, 60)
    expect(Algedonic.classMana("Apostate")).toBeFalse()
    expect(#curing).toBe(0)
  end)
end)

describe("apostate review of 2026-12-17: HUNT, the DISFIGURE latch, his last eats", function()
  -- Break-back: put the `hunted` charge back on the round's own charges (the old code): raw delivery marks it done.
  it("raw delivery sends the hunt as its own entry; `hunted` moves on ITS run line, not on the round's", function()
    reset({ affs = { asthma = 1 }, settings = { hunt = true } })
    apostate.probeState().losses = 2
    ataxiaBasher.enabled = true                                -- the basher on: ataxia_roundMode is raw
    apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    expect(has(sent[1], "queue addclearfull freestand deadeyes Bob")).toBeTrue()
    expect(has(sent[1], "daegger hunt")).toBeFalse()
    expect(has(sent[#sent], "queue add eq daegger hunt Bob")).toBeTrue()
    expect(ran(1)).toBeTrue()                                  -- the DEADEYES ran: the hunt did not
    expect(apostate.routeState().hunted == true).toBeFalse()
    expect(ran(#sent)).toBeTrue()                              -- the hunt's own run line
    expect(apostate.routeState().hunted).toBeTrue()
    ataxiaBasher.enabled = false
  end)
  -- Break-back: charge the hunt without the fitted-round check (the old code): an over-length round drops it and marks it.
  it("an over-length round drops the hunt first, and it stays due", function()
    reset({ affs = { asthma = 1 }, settings = { hunt = true } })
    apostate.probeState().losses = 2
    apostate.ROUND_MAX = 60
    apostate.dispatch()
    expect(has(sent[#sent], "daegger hunt")).toBeFalse()
    expect(ran()).toBeTrue()
    expect(apostate.routeState().hunted == true).toBeFalse()
    apostate.ROUND_MAX = 138
  end)
  -- Break-back: take `disfigureSent = false` out of the killed-trigger branch of dispatch.
  it("a DISFIGURE trigger killed unfired (curseward) opens its latch again", function()
    reset({ affs = { asthma = 1 } })
    apostate.dispatch()
    expect(#triggers).toBe(1)
    expect(apostate.state.disfigureSent).toBeTrue()
    apostate.state.disfigureTrigger = 1                        -- armed, never fired
    P.curseward = 1
    apostate.dispatch()                                        -- the round breaches: no cue
    expect(apostate.state.disfigureTrigger).toBeNil()
    expect(apostate.state.disfigureSent).toBeFalse()
  end)
  -- Break-back: keep one slot (tarEats -> tarLastEat only) in route().
  it("a goldenseal eat that another herb followed still ends the MENTAL route", function()
    local function cured() stare("manaleech"); wait(1.0); smoke(); wait(1.6) end
    reset({ affs = { asthma = 1 } })
    dofile(LEVI .. "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua")
    getAffProbabilityV3 = function(a) return P[a] or 0 end
    v3Echo = function() end
    curingTable = { goldenseal = { "impatience", "stupidity", "dizziness", "epilepsy" }, kelp = { "asthma", "weariness" } }
    cureBalancesV3, cureBalanceTimingsV3, cureBalanceTimerIDsV3 = {}, { pipe = 1.5 }, {}
    cured(); apostate.dispatch(); cured(); apostate.dispatch()
    expect(apostate.state.route).toBe("mental")
    wait(1)
    pcall(onHerbCureV3, "goldenseal")
    wait(0.1)
    pcall(onHerbCureV3, "kelp")                                -- the last herb is not goldenseal
    expect(ataxiaTemp.tarLastEat.herb).toBe("kelp")
    expect(#ataxiaTemp.tarEats).toBe(2)
    apostate.dispatch()
    expect(apostate.state.route).toBe("lock")
  end)
end)

end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_apostate_phase3_2026_12_18.lua stopped early: " .. tostring(fileErr)) end
