-- The Apostate's finish (2026-12-18): the kills allowed now, their seconds to the death, and the choice. The table, the
-- sources and the simulation: .claude/classes/apostate.md, "The finish". These cases run the REAL apostate/015, the REAL
-- round shim (ataxia/003) and the REAL trigger bodies and patterns (clean-up/001, curing_bals/014, apostate/028, 029) on
-- game lines; a line of another player's fight names its source. Each case names its break-back.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local TL = dofile("src_new/tests/trigger_lib.lua")
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local sent, raw, echoed, P, clock, cls, room, lockAff, handlers, gave

local function read(path) local f = assert(io.open(path, "r")); local t = f:read("*a"); f:close(); return t end
local function body(path) return assert((loadstring or load)(read(path):match("%]%]%-%-\r?\n(.*)$"), path)) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

-- A game line through a trigger's REAL patterns, then its body. Returns whether a pattern matched.
local function gameLine(path, line)
  matches = TL.captures(TL.patterns(path), line)
  if not matches then return false end
  _G.line = line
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
  daeggerhere = opts.daegger ~= false
  getAffProbabilityV3 = function(a) return P[a] or 0 end
  haveAffV3 = function(a, th) return (P[a] or 0) >= (th or 0.3) end
  haveAff = function(a) return (P[a] or 0) >= 0.3 end
  isAffCertainV3 = function(a) return (P[a] or 0) >= 1 end
  -- The truelock as ONE joint probability, as V3 reads it (affliction_tracking_core/008); here the pieces are independent.
  affConfigV3, ataxia_blockedSince = { enabled = true }, nil
  getLockStatusV3 = function()
    local p = 1
    for _, a in ipairs({ "anorexia", "asthma", "slickness", "impatience", "paralysis" }) do p = p * (P[a] or 0) end
    return { softlock = p, hardlock = p, truelock = p }
  end
  getLockingAffliction = function(what) if what == "name" then return lockAff[1] end return lockAff[2] end
  ataxia_targetClass = function() return cls end
  canTargetPassiveV3 = function(k) return not (opts.fitnessSpent and k == "passive_fitness") end
  ataxia_defaultCuringPrios = function() return { paralysis = 3, impatience = 4, anorexia = 4, weariness = 6,
    asthma = 7, clumsiness = 7, slickness = 3, stupidity = 8 } end
  tempTimer, killTimer = function() return 1 end, function() end
  tempTrigger, killTrigger = function() return 7 end, function() end
  handlers, gave = {}, {}
  registerAnonymousEventHandler = function(event, f)
    handlers[event] = handlers[event] or {}
    table.insert(handlers[event], f)
    return 1
  end
  killAnonymousEventHandler = function() end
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
  apostate.state.baalzadeenSummonedAt = opts.summoned ~= false and math.huge or nil   -- math.huge: never due
  apostate.state.mode = opts.mode or "lock"
  if not opts.eliminate then apostate.config.eliminate = false end
  -- What the tracker does with a limb line or a forgotten limb (V3 itself has its own tests).
  tarAffed = function(...)
    for _, a in ipairs({ ... }) do
      if type(a) == "string" then P[a] = 1; gave[#gave + 1] = a end
    end
  end
  erAff = function(a) P[a] = nil end
  ataxia.vitals.mp = opts.mana or 4000
  ataxiaTemp.mounted = opts.mounted
  ataxiaBasher_isMounted = function() return ataxiaTemp.mounted end
end

local LOCKED = { paralysis = 1, asthma = 1, anorexia = 1, slickness = 1, impatience = 1, recklessness = 1 }
local LIMBS = { brokenleftleg = 1, brokenrightleg = 1, brokenleftarm = 1, brokenrightarm = 1 }
local function with(base, extra)
  local t = {}
  for k, v in pairs(base) do t[k] = v end
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end
local function kill(name)
  for _, k in ipairs(apostate.kills()) do if k.name == name then return k end end
end
local function count(list, part)
  local n = 0
  for _, l in ipairs(list) do if has(l, part) then n = n + 1 end end
  return n
end
-- The game's cost line (CONFIG SEEBALANCES), "Equilibrium used: 1.79s.": the trigger's own pattern.
local function cost(line) return gameLine(TR .. "curing_bals/014_Recovery_Used.lua", line) end
-- kb/raw/logs/2026-12-17_tabethys_apostate-vs-serpent_win_0Ti9rgZs.txt:11421-11426, the target's name ours.
local function whip()
  return gameLine(TR .. "apostate/028_OUR_TRAMPLE.lua", "You whip a phantom jaguar into a fury, bucking and racing "
    .. "dangerously in a circle, trampling the ground in a frenzy.")
end
-- A GMCP event: the state, then the handlers that 015 registered for it.
local function event(name)
  for _, f in ipairs(handlers[name] or {}) do f(name) end
end
local function vitals(eq)
  gmcp.Char.Vitals = { bal = "1", eq = eq }
  event("gmcp.Char.Vitals")
end
-- The REAL block stamps (ataxia/017), with this file's tracker.
local function realBlocks()
  local t, e = tarAffed, erAff
  raiseEvent = function() end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  tarAffed, erAff = t, e
end
-- kb/raw/logs/2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.txt:9730 (ANOTHER PLAYER), the target's name ours.
local function prevented(name)
  return gameLine(TR .. "167_Shield.lua", "You are prevented from doing that by the magical shield around " .. (name or "Bob") .. ".")
end
-- The capture is named in trigger apostate/030 (ANOTHER PLAYER); the target's name is ours.
local function bid(name)
  return gameLine(TR .. "apostate/030_DEMON_STRIP.lua", "You bid your Baalzadeen to strip a defence from " .. name .. ".")
end
local function stripped(text) return gameLine(TR .. "apostate/030_DEMON_STRIP.lua", text or "His shield defence is stripped.") end
local function limb(text) return gameLine(TR .. "apostate/029_TRAMPLE_LIMB.lua", "A phantom jaguar " .. text) end

describe("apostate finish: the choice", function()
  -- Break-back: leave the timed kills out of apostate.kills(): the locked round is a DEADEYES with plague.
  it("a truelocked target on foot: SHRIVEL, and the round holds nothing that spends equilibrium first", function()
    reset({ affs = LOCKED, summoned = false, denizens = { "a fiendish nightmare" } })
    apostate.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand wield shield;dismount;shrivel left leg Bob")
  end)
  -- Break-back: compare the seconds the other way round in chooseKill.
  it("mounted and alone: TRAMPLE (4.6 s) before SHRIVEL (7.2 s); SHRIVEL is the runner-up", function()
    reset({ affs = LOCKED, mounted = true })
    local best, second = apostate.chooseKill()
    expect(best.name).toBe("trample")
    expect(string.format("%.1f", best.secs)).toBe("4.6")
    expect(second.name).toBe("shrivel")
    expect(string.format("%.1f", second.secs)).toBe("7.2")
    apostate.dispatch()
    expect(has(sent[1], "wield shield;trample")).toBeTrue()
  end)
  -- Break-back: the same; with two limbs out a SHRIVEL pair (3.6 s) beats one more trample (3.7 s).
  it("the limbs already out change the choice", function()
    reset({ affs = with(LOCKED, { brokenleftleg = 1, brokenrightleg = 1 }), mounted = true })
    expect(apostate.chooseKill().name).toBe("shrivel")
    reset({ affs = with(LOCKED, { brokenleftleg = 1 }), mounted = true })
    expect(apostate.chooseKill().name).toBe("trample")
  end)
  -- Break-back: give ELIMINATE 0 s: it goes before the kills with a known time.
  it("ELIMINATE, with no time in any record, goes only when no kill with a known time may", function()
    reset({ affs = LOCKED, eliminate = true })
    local best, second = apostate.chooseKill()
    expect(best.name).toBe("shrivel")
    expect(second.name).toBe("eliminate")
    reset({ affs = LOCKED, eliminate = true, mana = 500 })
    expect(apostate.chooseKill().name).toBe("eliminate")
  end)
  -- Break-back: drop the strip block in kills(): the limb goes into the shield.
  it("his shield: DEMON STRIP first; with no Baalzadeen the kill may not go", function()
    reset({ affs = with(LOCKED, { shield = 1 }) })
    apostate.dispatch()
    expect(has(sent[1], "wield shield;demon strip Bob")).toBeTrue()
    reset({ affs = with(LOCKED, { shield = 1 }), denizens = { "a fiendish nightmare" } })
    expect(apostate.chooseKill()).toBeNil()
  end)
end)

describe("apostate finish: what blocks a kill", function()
  -- Break-back: drop the truelock bar of lockReady.
  it("no truelock, no timed kill", function()
    reset({ affs = with(LOCKED, { slickness = 0.5 }), mounted = true })
    expect(kill("shrivel").ok).toBeFalse()
    expect(kill("trample").ok).toBeFalse()
    expect(has(kill("shrivel").why, "truelock 50% (wants 70)")).toBeTrue()
  end)
  -- Break-back: drop the classLock check of lockReady.
  it("the class blocker first", function()
    reset({ affs = with(LOCKED, { recklessness = 0 }) })
    expect(has(kill("shrivel").why, "the class blocker recklessness first")).toBeTrue()
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob reckless")).toBeTrue()
  end)
  -- Break-back: drop the venomGap check of lockReady.
  it("a Shaman's selarnia puncture first", function()
    reset({ class = "shaman", affs = LOCKED })
    expect(has(kill("shrivel").why, "selarnia first")).toBeTrue()
    apostate.dispatch()
    expect(has(sent[1], "daegger puncture Bob")).toBeTrue()
  end)
  -- Break-back: drop the mounted, the othersHere or the group refusal of trampleCheck.
  it("TRAMPLE wants a known mount, nobody else in the room and no group; SHRIVEL goes in a group", function()
    reset({ affs = LOCKED })
    expect(kill("trample").ok).toBeFalse()
    reset({ affs = LOCKED, mounted = true, players = { "Bob", "Gavai" } })
    expect(kill("trample").ok).toBeFalse()
    reset({ affs = LOCKED, mounted = true, mode = "group" })
    expect(kill("trample").ok).toBeFalse()
    expect(apostate.chooseKill().name).toBe("shrivel")
  end)
  -- Break-back: drop the mana line of shrivelCheck.
  it("SHRIVEL wants the mana of itself and of the VIVISECT", function()
    reset({ affs = LOCKED, mana = 599 })
    expect(has(kill("shrivel").why, "our mana is 599")).toBeTrue()
  end)
  -- Break-back: the 30% bar in limbsOut.
  it("VIVISECT wants four limbs at 70%, not four at 50%", function()
    reset({ affs = LIMBS })
    expect(apostate.chooseKill().name).toBe("vivisect")
    apostate.dispatch()
    expect(has(sent[1], "dismount;vivisect Bob")).toBeTrue()
    reset({ affs = { brokenleftleg = 0.5, brokenrightleg = 0.5, brokenleftarm = 1, brokenrightarm = 1 } })
    expect(kill("vivisect").ok).toBeFalse()
  end)
  -- Break-back: drop demonAway from catharsis and corrupt.
  it("CATHARSIS and CORRUPT want our Baalzadeen in the room", function()
    for _, demon in ipairs({ "a baalzadeen", "a rat" }) do
      reset({ denizens = { demon } })
      ataxiaTemp.manaReading = { who = "bob", pct = 40, at = clock }
      expect(kill("catharsis").ok).toBe(demon == "a baalzadeen")
      P = { asthma = 1, stupidity = 1 }
      ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, "Bob", clock
      expect(kill("corrupt").ok).toBe(demon == "a baalzadeen")
    end
  end)
  -- Break-back: read ataxiaTemp.lastAssess with no name and no age, as until 2026-12-18.
  it("CORRUPT reads a fresh ASSESS of THIS target", function()
    reset({ affs = { asthma = 1, stupidity = 1 } })
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, "Gavai", clock
    expect(apostate.needCorrupt()).toBeFalse()
    ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = "Bob", clock - 11
    expect(apostate.needCorrupt()).toBeFalse()
    ataxiaTemp.lastAssessAt = clock - 9
    expect(apostate.needCorrupt()).toBeTrue()
  end)
end)

describe("apostate finish: every stamp on the game's line", function()
  -- Break-back: drop the costLine call in trigger 014 (no limb is ever marked), or mark the limb in dispatch (the press).
  it("SHRIVEL: the limb counts on the cost line after the run line; four, then VIVISECT", function()
    reset({ affs = LOCKED })
    apostate.dispatch()
    expect(apostate.limbsOut()).toBe(0)
    for i, l in ipairs({ "left leg", "right leg", "left arm", "right arm" }) do
      expect(has(sent[i], "shrivel " .. l .. " Bob")).toBeTrue()
      expect(ran()).toBeTrue()
      expect(apostate.limbsOut()).toBe(i - 1)
      expect(cost("Equilibrium used: 1.79s.")).toBeTrue()
      expect(apostate.limbsOut()).toBe(i)
      clock = clock + 1.8
      apostate.dispatch()
    end
    expect(has(sent[5], "vivisect Bob")).toBeTrue()
  end)
  -- Break-back: drop the age, the kind or the range check of costLine.
  it("another cost line is no limb", function()
    for _, c in ipairs({ { "Balance used: 1.79s.", 0 }, { "Equilibrium used: 3.40s.", 0 }, { "Equilibrium used: 1.79s.", 1.5 } }) do
      reset({ affs = LOCKED })
      apostate.dispatch(); ran()
      clock = clock + c[2]
      cost(c[1])
      expect(apostate.limbsOut()).toBe(0)
    end
  end)
  -- Break-back: drop the count in shrivelAnswer: a refused SHRIVEL is sent without end.
  it("two SHRIVELs with no cost line end the route for him, said once", function()
    reset({ affs = LOCKED })
    for _ = 1, 4 do apostate.dispatch(); ran(); clock = clock + 2 end
    expect(count(sent, "shrivel")).toBe(2)
    expect(count(echoed, "that kill is off for Bob")).toBe(1)
  end)
  -- Break-back: drop the finishAnswers call in dispatch: a refused VIVISECT goes again without end.
  it("a VIVISECT that leaves him alive forgets the limbs; two end the route", function()
    reset({ affs = with(LOCKED, LIMBS) })
    apostate.dispatch(); ran()
    clock = clock + 1.5
    apostate.dispatch()
    expect(apostate.limbsOut()).toBe(0)
    expect(has(sent[2], "shrivel left leg")).toBeTrue()
    for k in pairs(LIMBS) do P[k] = 1 end
    apostate.dispatch(); ran()
    clock = clock + 1.5
    apostate.dispatch()
    expect(count(sent, "vivisect")).toBe(2)
    expect(has(sent[#sent], "deadeyes")).toBeTrue()
    expect(count(echoed, "VIVISECT did not kill 2 times")).toBe(1)
  end)
  -- Break-back: make blocked() answer false: a shield marks a limb, forgets four, or ends the route.
  -- The REAL line through the REAL trigger 167 and the REAL stamp (017). Break-back for the give: drop tarAffed("shield")
  -- from 167: the next round is the same finisher into the same shield, for ever.
  it("a shield that stopped it: no limb, no limb forgotten, no miss, and DEMON STRIP is next", function()
    for _, c in ipairs({ { "shrivel", LOCKED }, { "vivisect", with(LOCKED, LIMBS) }, { "trample", LOCKED, true } }) do
      reset({ affs = c[2], mounted = c[3] })
      realBlocks()
      apostate.dispatch(); ran()
      expect(has(sent[1], c[1])).toBeTrue()
      local limbs = apostate.limbsOut()
      expect(prevented()).toBeTrue()
      cost("Equilibrium used: 1.79s.")
      clock = clock + 2
      apostate.dispatch()
      expect(apostate.limbsOut()).toBe(limbs)
      expect(apostate.finishState()[c[1]]).toBe(0)
      expect(has(sent[2], "demon strip Bob")).toBeTrue()
    end
  end)
  -- Break-back: drop the whip window of noteTrampleLimb: another player's blow marks a limb.
  it("our trample gives each limb that its line names, three or four", function()
    reset({ affs = LOCKED, mounted = true })
    apostate.dispatch(); ran()
    expect(limb("breaks the left leg of Bob.")).toBeTrue()
    expect(apostate.limbsOut()).toBe(0)
    expect(whip()).toBeTrue()
    limb("breaks the left leg of Bob.")
    limb("crushes the right leg of Bob.")
    limb("pulverises the left arm of Bob.")
    limb("smashes the right arm of Gavai.")
    expect(apostate.limbsOut()).toBe(3)
    clock = clock + 3.7
    apostate.dispatch()
    expect(has(sent[2], "shrivel right arm Bob")).toBeTrue()
    expect(apostate.finishState().trample).toBe(0)
  end)
  -- Break-back: drop the trampleAt block of finishAnswers.
  it("two tramples with no limb line end TRAMPLE for him, said once", function()
    reset({ affs = LOCKED, mounted = true })
    for _ = 1, 3 do apostate.dispatch(); ran(); clock = clock + 3.7 end
    expect(count(sent, ";trample")).toBe(2)
    expect(has(sent[3], "shrivel")).toBeTrue()
    expect(count(echoed, "TRAMPLE broke no limb 2 times")).toBe(1)
  end)
  -- Break-back: leave apoFinish out of the list in apostate.forget.
  it("his death clears the counts", function()
    reset({ affs = LOCKED })
    apostate.finishState().shrivel = 2
    apostate.forget("Bob")
    expect(apostate.finishState().shrivel).toBe(0)
  end)
end)

describe("apostate finish: the doubtful lock pieces again", function()
  local DOUBT = with(LOCKED, { slickness = 0.5, anorexia = 0.6, manaleech = 1 })
  -- Break-back: drop the surePair call in selectCurses: the round is voyria.
  it("the least certain piece goes first, the second one beside a certain paralysis", function()
    reset({ affs = DOUBT })
    apostate.dispatch()
    expect(has(sent[1], "deadeyes Bob sicken anorexia")).toBeTrue()
  end)
  -- Break-back: give the second doubtful piece the place of a doubtful paralysis.
  it("a doubtful paralysis keeps the second place", function()
    reset({ affs = with(DOUBT, { paralysis = 0.6 }) })
    expect(table.concat(apostate.selectCurses(), " ")).toBe("sicken paralysis")
  end)
  -- Break-back: drop the manaleech condition (record 102: SICKEN gives manaleech while it is not on).
  it("no SICKEN for slickness without manaleech", function()
    reset({ affs = with(DOUBT, { manaleech = 0 }) })
    expect(table.concat(apostate.surePair(apostate.getLocks()), " ")).toBe("anorexia paralysis")
  end)
  -- Break-back: drop the hasAff return, or the group condition.
  it("not with a piece missing, not at a sure lock, not in a group", function()
    reset({ affs = with(DOUBT, { asthma = 0 }) })
    expect(apostate.surePair(apostate.getLocks())).toBeNil()
    reset({ affs = LOCKED })
    expect(apostate.surePair(apostate.getLocks())).toBeNil()
    reset({ affs = DOUBT, mode = "group" })
    expect(has(table.concat(apostate.selectCurses(), " "), "sicken")).toBeFalse()
  end)
end)

describe("apostate finish: his shield and DEMON STRIP", function()
  local SHIELDED = with(LOCKED, { shield = 1 })
  -- Break-back: drop erAff("shield") from noteShieldStripped: DEMON STRIP goes again without end.
  it("the two strip lines take the shield off, and the SHRIVEL goes", function()
    reset({ affs = SHIELDED })
    apostate.dispatch(); ran()
    expect(bid("Bob")).toBeTrue()
    expect(P.shield).toBe(1)                                  -- the first line names no defence
    expect(stripped()).toBeTrue()
    expect(P.shield).toBeNil()
    clock = clock + 1.6
    apostate.dispatch()
    expect(has(sent[2], "shrivel left leg Bob")).toBeTrue()
  end)
  -- Break-back: drop the name, the window, or the stamp itself from the pair of notes.
  it("no shield goes for another name, after the window, or with no strip of ours before it", function()
    for _, c in ipairs({ { "Gavai", 0 }, { "Bob", 1.5 }, { false, 0 } }) do
      reset({ affs = SHIELDED })
      if c[1] then bid(c[1]) end
      clock = clock + c[2]
      stripped("Her shield defence is stripped.")
      expect(P.shield).toBe(1)
    end
  end)
  -- Break-back: drop the `k.name ~= "corrupt"` exemption in kills(): the execute waits for a strip it does not need.
  it("CORRUPT goes through the shield at once, with no DEMON STRIP", function()
    reset({ affs = with(SHIELDED, { recklessness = 0 }) })
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, "Bob", clock
    apostate.dispatch()
    expect(has(sent[1], "demon corrupt Bob paralysis")).toBeTrue()
    expect(has(sent[1], "demon strip")).toBeFalse()
  end)
  -- Break-back: drop the last loop of chooseKill: DEMON STRIP goes although ELIMINATE ignores the shield (record 204).
  it("an allowed ELIMINATE goes before the strip; its two tries spent, the strip goes", function()
    reset({ affs = SHIELDED, eliminate = true })
    local best, second = apostate.chooseKill()
    expect(best.name).toBe("eliminate")
    expect(second.name).toBe("shrivel")
    apostate.eliminateState().n = 2
    apostate.dispatch()
    expect(has(sent[1], "demon strip Bob")).toBeTrue()
  end)
  -- Break-back: drop the stripAnswer call of finishAnswers: the third round is a third strip.
  it("two strips with no answer: the shield belief goes, said once", function()
    reset({ affs = SHIELDED })
    realBlocks()
    for _ = 1, 2 do apostate.dispatch(); ran(); clock = clock + 1.6 end
    expect(count(sent, "demon strip")).toBe(2)
    apostate.dispatch()
    expect(has(sent[3], "shrivel left leg Bob")).toBeTrue()
    expect(count(echoed, "he has no shield")).toBe(1)
  end)
  -- Break-back: drop the blockedSince check of stripAnswer: a shield that the game just named is forgotten.
  it("a new block line between the strips keeps the belief; the strip pauses and curses go", function()
    reset({ affs = SHIELDED })
    realBlocks()
    apostate.dispatch(); ran()
    clock = clock + 1.6
    prevented()
    apostate.dispatch(); ran()
    clock = clock + 1.6
    apostate.dispatch()
    expect(P.shield).toBe(1)
    expect(has(sent[3], "deadeyes Bob")).toBeTrue()
  end)
  -- Break-back: empty trigger 019 again: the strip that the Baalzadeen has no power for goes every round.
  it("a Baalzadeen with no power: no strip, CATHARSIS or CORRUPT for 20 s, said", function()
    reset({ affs = SHIELDED })
    ataxiaTemp.manaReading = { who = "bob", pct = 10, at = clock }
    expect(gameLine(TR .. "apostate/019_NO_POWER.lua", "Your Baalzadeen lacks the power to do your bidding.")).toBeTrue()
    expect(count(echoed, "lacks the power")).toBe(1)
    expect(kill("catharsis").ok).toBeFalse()
    expect(has(kill("shrivel").why, "lacks the power to strip it")).toBeTrue()
    apostate.dispatch()
    expect(has(sent[1], "demon ")).toBeFalse()
    clock = clock + 21
    expect(kill("shrivel").ok).toBeTrue()
  end)
  -- Break-back: drop isTargeted from 275 or from serpent/004: another player's shield is our target's.
  it("another player's shield line gives our target none (167, 275, serpent/004)", function()
    local BEAM = "A dizzying beam of energy strikes you as your attack rebounds off of %s's shield."
    for _, f in ipairs({ "167_Shield.lua", "275_Shield_1.lua", "serpent/004_Shield_Up.lua" }) do
      reset({ affs = LOCKED })
      realBlocks()
      expect(gameLine(TR .. f, BEAM:format("Gavai"))).toBeTrue()
      expect(P.shield).toBeNil()
      expect(gameLine(TR .. f, BEAM:format("Bob"))).toBeTrue()
      if f ~= "167_Shield.lua" then expect(P.shield).toBe(1) end
    end
    reset({ affs = LOCKED })
    realBlocks()
    prevented("Gavai")
    expect(P.shield).toBeNil()
  end)
end)

describe("apostate finish: the Baalzadeen summon", function()
  -- Break-back: make summonPending a latch (`return at ~= nil`): the second summon never goes.
  it("a summon that brought nothing may go again after 5 s, not before", function()
    reset({ summoned = false, denizens = { "a fiendish nightmare" }, opener = false })
    apostate.dispatch(); ran()
    expect(has(sent[1], "summon baalzadeen")).toBeTrue()
    clock = clock + 2
    apostate.dispatch(); ran()
    expect(has(sent[2], "summon baalzadeen")).toBeFalse()
    clock = clock + 3.5
    apostate.dispatch()
    expect(has(sent[3], "summon baalzadeen")).toBeTrue()
  end)
end)

describe("apostate finish: what confirms a SHRIVEL", function()
  local function shrivelled() apostate.dispatch(); ran() end
  -- Break-back: drop the gmcp.Char.Vitals handler: with SEEBALANCES off (the default) two good SHRIVELs end the route.
  it("the equilibrium lost right after the run line, also when it is back before the next round", function()
    reset({ affs = LOCKED })
    shrivelled()
    vitals("0")
    expect(apostate.limbsOut()).toBe(0)                       -- only a mark: a block line of the same packet comes later
    clock = clock + 1.6
    vitals("1")
    expect(apostate.limbsOut()).toBe(1)
    expect(apostate.finishState().shrivel).toBe(0)
  end)
  -- Break-back: drop eqOutAtRun: the GMCP of the SHRIVEL's packet came before its text.
  it("GMCP before the run line counts too", function()
    reset({ affs = LOCKED })
    apostate.dispatch()
    vitals("0")
    ran()
    clock = clock + 1.6
    apostate.dispatch()
    expect(apostate.limbsOut()).toBe(1)
  end)
  -- Break-back: count every vitals as a loss: a refused SHRIVEL breaks a limb.
  it("the equilibrium stayed up: a miss and no limb", function()
    reset({ affs = LOCKED })
    shrivelled()
    vitals("1")
    clock = clock + 1.6
    apostate.dispatch()
    expect(apostate.limbsOut()).toBe(0)
    expect(apostate.finishState().shrivel).toBe(1)
  end)
  -- Break-back: drop the blocked() check of shrivelAnswer.
  it("a block line after the vitals of its packet: no limb, no miss", function()
    reset({ affs = LOCKED })
    realBlocks()
    shrivelled()
    vitals("0")
    prevented()
    clock = clock + 1.6
    vitals("1")
    expect(apostate.limbsOut()).toBe(0)
    expect(apostate.finishState().shrivel).toBe(0)
  end)
  -- Break-back: drop `ataxiaTemp.apoShrivel = nil` from shrivelTook: the limb is given twice.
  it("one SHRIVEL confirms once, whatever says it first", function()
    reset({ affs = LOCKED })
    shrivelled()
    cost("Equilibrium used: 1.79s.")
    vitals("0")
    clock = clock + 1.6
    vitals("1")
    apostate.dispatch()
    expect(table.concat(gave, ",")).toBe("brokenleftleg")
  end)
  -- Break-back: drop the shrivelLine call in various_salve_lines/003: the limb stands and the SHRIVEL counts as a miss.
  it("its own line comes first: the limb that it names, and no miss after it", function()
    reset({ affs = LOCKED })
    apostate.finishState().shrivel = 1
    shrivelled()
    expect(gameLine(TR .. "various_salve_lines/003_Shrivel_Crone_primebond.lua",
      "You touch Bob's left leg, and it shrivels away.")).toBeTrue()
    expect(apostate.finishState().shrivel).toBe(0)
    cost("Equilibrium used: 1.79s.")
    clock = clock + 1.6
    vitals("1")
    apostate.dispatch()
    expect(table.concat(gave, ",")).toBe("brokenleftleg")
    expect(apostate.finishState().shrivel).toBe(0)
    expect(has(sent[2], "shrivel right leg Bob")).toBeTrue()
  end)
  -- Break-back: drop forTarget from costLine: the next target gets the limb.
  it("a cost line after a target change marks nobody", function()
    reset({ affs = LOCKED })
    shrivelled()
    target = "Gavai"
    isTargeted = function(n) return type(n) == "string" and n:lower() == "gavai" end
    cost("Equilibrium used: 1.79s.")
    expect(#gave).toBe(0)
  end)
  -- Break-back: drop `.shrivel = 0` from shrivelTook: two misses with a hit between them end the route.
  it("a landed SHRIVEL resets its count", function()
    reset({ affs = LOCKED })
    apostate.finishState().shrivel = 1
    shrivelled()
    cost("Equilibrium used: 1.79s.")
    expect(apostate.finishState().shrivel).toBe(0)
  end)
end)

describe("apostate finish: how long a miss lives", function()
  -- Break-back: `F.trampleAt = now()` (or vivisectAt) in the charge: the stamp is renewed and no miss is ever counted.
  it("a held key does not renew the wait: two misses still end the route", function()
    reset({ affs = LOCKED, mounted = true })
    for _ = 1, 8 do apostate.dispatch(); ran(); clock = clock + 0.4 end
    expect(apostate.finishState().trample).toBe(2)
    reset({ affs = with(LOCKED, LIMBS) })
    for _ = 1, 8 do
      for k in pairs(LIMBS) do P[k] = 1 end
      apostate.dispatch(); ran()
      clock = clock + 0.4
    end
    expect(apostate.finishState().vivisect).toBe(2)
  end)
  -- Break-back: drop `F.vivisect < FINISH_MISSES` from kills(): the tracker's next four limbs send a third one.
  it("after two refusals no third VIVISECT, also when the tracker holds four limbs again", function()
    reset({ affs = with(LOCKED, LIMBS) })
    for _ = 1, 5 do
      for k in pairs(LIMBS) do P[k] = 1 end
      apostate.dispatch(); ran()
      clock = clock + 1.5
    end
    expect(count(sent, "vivisect")).toBe(2)
    expect(apostate.limbsOut()).toBe(4)
  end)
  -- Break-back: drop the finishState reset from noteStare.
  it("a new fight with the same target opens every route again; the same fight does not", function()
    reset({ affs = LOCKED })
    apostate.noteStare()
    local F = apostate.finishState()
    F.shrivel, F.trample, F.vivisect = 2, 2, 2
    clock = clock + 30
    apostate.noteStare()
    expect(F.shrivel + F.trample + F.vivisect).toBe(6)
    clock = clock + 61
    apostate.noteStare()
    expect(F.shrivel + F.trample + F.vivisect).toBe(0)
  end)
  -- Break-back: drop the RemovePlayer handler (or the Players one): his flight is a miss.
  it("he left the room within a second of it: no miss", function()
    for _, how in ipairs({ "gmcp.Room.RemovePlayer", "gmcp.Room.Players" }) do
      for _, mounted in ipairs({ true, false }) do
        reset({ affs = LOCKED, mounted = mounted })
        apostate.dispatch(); ran()
        gmcp.Room.RemovePlayer, gmcp.Room.Players = "Bob", { { name = "Gavai" } }
        event(how)
        clock = clock + 2
        apostate.finishAnswers()
        expect(apostate.finishState().trample + apostate.finishState().shrivel).toBe(0)
      end
    end
  end)
  -- Break-back: stamp trampleAt on the lapse too: the broken limb is followed by a miss.
  it("no run line: the lapse counts no miss for a TRAMPLE that broke limbs, and one for a TRAMPLE that did not", function()
    reset({ affs = LOCKED, mounted = true })
    apostate.dispatch()
    clock = clock + 1
    whip(); limb("breaks the left leg of Bob.")
    clock = clock + 6
    apostate.lapse()
    expect(apostate.finishState().trampleAt).toBeNil()
    clock = clock + 2
    apostate.finishAnswers()
    expect(apostate.finishState().trample).toBe(0)
    reset({ affs = LOCKED, mounted = true })
    apostate.dispatch()
    clock = clock + 7
    apostate.lapse()
    expect(apostate.finishState().trample).toBe(1)
  end)
  -- Break-back: drop the shrivelLineAt check of finishLapsed.
  it("no run line: the same for a SHRIVEL whose own line came, and for a VIVISECT", function()
    reset({ affs = LOCKED })
    apostate.dispatch()
    clock = clock + 1
    gameLine(TR .. "various_salve_lines/003_Shrivel_Crone_primebond.lua", "You touch Bob's left leg, and it shrivels away.")
    clock = clock + 6
    apostate.lapse()
    expect(apostate.finishState().shrivel).toBe(0)
    reset({ affs = with(LOCKED, LIMBS) })
    apostate.dispatch()
    clock = clock + 7
    apostate.lapse()
    expect(apostate.finishState().vivisectAt).toBeNil()
    expect(apostate.finishState().vivisect).toBe(1)
    expect(apostate.limbsOut()).toBe(0)
  end)
  -- Break-back: drop the forget call from 405, or the apoShrivel line from apostate.forget.
  it("a starburst is a new life: the counts and the waiting SHRIVEL go", function()
    reset({ affs = LOCKED })
    apostate.dispatch(); ran()
    apostate.finishState().shrivel = 1
    ataxia_resetTargetBals, twohanded_resetFractures, expandAlias = function() end, function() end, function() end
    resetStatesV3 = nil
    ataxia_isClass = function() return false end
    expect(gameLine(TR .. "405_Starburst!.lua", "A starburst tattoo flares and bathes Bob in red light.")).toBeTrue()
    clock = clock + 2
    apostate.finishAnswers()
    expect(apostate.finishState().shrivel).toBe(0)
  end)
end)

describe("apostate finish: the choice, the gaps of the first review", function()
  -- Break-back: drop the `name ~= "voyria"` exemption of lockReady: no timed kill against a Priest, Bard or Apostate.
  it("a class lock of voyria does not hold the timed kills", function()
    reset({ affs = with(LOCKED, { recklessness = 0 }), lock = { "voyria", "plague" } })
    expect(kill("shrivel").ok).toBeTrue()
  end)
  -- Break-back: `<=` in chooseKill's before(), or another order in kills().
  it("a tie at 0 s: VIVISECT, then CATHARSIS, then CORRUPT", function()
    reset({ affs = with(LOCKED, LIMBS) })
    ataxiaTemp.manaReading = { who = "bob", pct = 10, at = clock }
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, "Bob", clock
    expect(apostate.chooseKill().name).toBe("vivisect")
    for k in pairs(LIMBS) do P[k] = nil end
    expect(apostate.chooseKill().name).toBe("catharsis")
    ataxiaTemp.manaReading = nil
    expect(apostate.chooseKill().name).toBe("corrupt")
  end)
  -- Break-back: drop the config.trample branch of trampleCheck.
  it("apostate.config.trample = false: no TRAMPLE", function()
    reset({ affs = LOCKED, mounted = true })
    apostate.config.trample = false
    expect(kill("trample").ok).toBeFalse()
    expect(has(kill("trample").why, "TRAMPLE is off")).toBeTrue()
  end)
  -- Break-back: drop the lockReady check of needEliminate.
  it("ELIMINATE waits for the class blocker too", function()
    reset({ affs = with(LOCKED, { recklessness = 0 }), eliminate = true })
    expect(kill("eliminate").ok).toBeFalse()
    expect(has(kill("eliminate").why, "recklessness first")).toBeTrue()
  end)
  -- Break-back: drop the age check of noteTrampleLimb.
  it("a limb line 5 s after our whip is another beast's", function()
    reset({ affs = LOCKED, mounted = true })
    whip()
    clock = clock + 5
    limb("breaks the left leg of Bob.")
    expect(apostate.limbsOut()).toBe(0)
  end)
  -- Break-back: read lastAssess with no name or no age in targetHealth.
  it("corruptKill() sends nothing on a stale ASSESS or another target's", function()
    for _, c in ipairs({ { "Gavai", 0, 0 }, { "Bob", 11, 0 }, { "Bob", 0, 1 } }) do
      reset({ affs = { asthma = 1, stupidity = 1 } })
      ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, c[1], clock - c[2]
      corruptKill()
      expect(count(sent, "demon corrupt")).toBe(c[3])
    end
  end)
  -- Break-back: leave lastAssess alone in target_health/001.
  it("a crystal tattoo of his: the ASSESS from before it is gone", function()
    reset({ affs = { asthma = 1, stupidity = 1 } })
    ataxia_boxEcho = function() end
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 1, "Bob", clock
    expect(gameLine(TR .. "target_health/001_Enemy_Crystal_Tattoo.lua",
      "A look of relief crosses Bob's face as she touches a crystal tattoo.")).toBeTrue()
    expect(apostate.needCorrupt()).toBeFalse()
  end)
  -- Break-back: `2 * LIMB_MANA` in shrivelCheck again.
  it("SHRIVEL wants the mana of the whole plan: 1500 with no limb out, 600 with three", function()
    reset({ affs = LOCKED, mana = 1499 })
    expect(has(kill("shrivel").why, "4 SHRIVELs and the VIVISECT cost 1500")).toBeTrue()
    reset({ affs = LOCKED, mana = 1500 })
    expect(kill("shrivel").ok).toBeTrue()
    reset({ affs = with(LOCKED, { brokenleftleg = 1, brokenrightleg = 1, brokenleftarm = 1 }), mana = 600 })
    expect(kill("shrivel").ok).toBeTrue()
  end)
  -- Break-back: drop `not poor` from the vivisect row of kills(): it is refused, and the four limbs are forgotten.
  it("VIVISECT waits for 300 mana of ours; an unknown mana does not hold it", function()
    reset({ affs = with(LOCKED, LIMBS), mana = 299 })
    expect(kill("vivisect").ok).toBeFalse()
    expect(has(kill("vivisect").why, "our mana is 299")).toBeTrue()
    ataxia.vitals.mp = nil
    expect(kill("vivisect").ok).toBeTrue()
  end)
  -- Break-back: drop the mount check of needSleepTrample, or the limbsOut check of needSleepVivisect.
  it("the sleep path: no TRAMPLE on foot; with TRAMPLE off a VIVISECT only with four limbs out", function()
    reset({ sleep = true })
    apostate.asleep = function() return true end
    expect(kill("trample").ok).toBeFalse()
    expect(kill("vivisect").ok).toBeFalse()
    apostate.config.trample = false
    expect(kill("vivisect").ok).toBeFalse()
    P = with(LIMBS)
    expect(kill("vivisect").ok).toBeTrue()
    reset({ sleep = true, mounted = true })
    apostate.asleep = function() return true end
    expect(kill("trample").ok).toBeTrue()
  end)
end)

describe("apostate finish: the class blocker of a target the database does not know", function()
  -- The game's own function, from scripts/_groups.yaml ("Offensive Things"): a double-quoted scalar, folded with "\".
  local function realBlocker()
    local s = read("src_new/scripts/_groups.yaml"):gsub("\r\n", "\n")
    local from = assert(s:find('script: "function getLockingAffliction', 1, true), "getLockingAffliction moved") + #'script: "'
    local to = assert(s:find('end"\n', from, true)) + 2
    s = s:sub(from, to):gsub("\\\n%s*", ""):gsub("\n%s*", " ")
    s = s:gsub("\\n", "\n"):gsub("\\t", "\t"):gsub('\\"', '"'):gsub("\\ ", " ")
    assert((loadstring or load)(s, "=getLockingAffliction"))()
    ataxiaNDB, ataxiaNDB_Exists, ataxiaNDB_getClass = nil, function() return false end, function() return nil end
  end
  -- Break-back: give "paralyse" for ("name") again in _groups.yaml: no timed kill for ever.
  it("the name is paralysis and the curse word paralyse; the timed kills go", function()
    reset({ affs = with(LOCKED, { recklessness = 0 }) })
    realBlocker()
    expect(getLockingAffliction("name")).toBe("paralysis")
    expect(getLockingAffliction()).toBe("paralyse")
    expect(kill("shrivel").ok).toBeTrue()
  end)
  -- Break-back: return selectPrimaryCurse() unchecked in surePair: `deadeyes Bob paralysis paralysis`.
  it("surePair never gives one curse twice", function()
    reset({ affs = with(LOCKED, { paralysis = 0.6, recklessness = 0, manaleech = 1, weariness = 1 }), lock = { "paralyse", "paralyse" } })
    expect(table.concat(apostate.surePair(apostate.getLocks()), " ")).toBe("plague paralysis")
  end)
end)

describe("apostate finish: surePair's own edges", function()
  -- Break-back: `p < 1` for certain in surePair: asthma, held by every branch, is cursed again.
  it("a piece that every branch holds is certain, also when its sum is a hair under 1", function()
    local almost = 1 - 1e-12
    reset({ affs = { asthma = almost, impatience = almost, anorexia = almost, slickness = almost, manaleech = 1,
      weariness = 1, paralysis = 0.6, recklessness = 1 } })
    isAffCertainV3 = function(a) return (P[a] or 0) > 0.999999 end
    expect(table.concat(apostate.surePair(apostate.getLocks()), " ")).toBe("plague paralysis")
  end)
  -- Break-back: drop the truelock return at the top of surePair: a sure lock is cursed again, piece by piece.
  it("nil at a truelock of 70% although no piece is certain", function()
    local a = {}
    for k in pairs(LOCKED) do a[k] = 0.96 end
    reset({ affs = with(a, { manaleech = 1 }) })
    expect(apostate.getLocks().truelock >= 0.7).toBeTrue()
    expect(apostate.surePair(apostate.getLocks())).toBeNil()
  end)
  -- Break-back: drop the pairOk check of surePair.
  it("two doubtful pieces that the pair rule refuses never go together", function()
    reset({ affs = with(LOCKED, { slickness = 0.5, anorexia = 0.6, manaleech = 1 }) })
    apostate.pairOk = function() return false end
    expect(table.concat(apostate.surePair(apostate.getLocks()), " ")).toBe("sicken paralysis")
  end)
end)

describe("apostate finish: a slowed round (retardation)", function()
  -- Mudlet's send as the wrapper (misc_scripts/031) does it: the round shim sees the line while it goes out.
  local out
  local function slowed(opts)
    reset(opts)
    ataxia.retardation, retardDropDetectionTimer = true, 1
    out = nil
    send = function(cmd) sent[#sent + 1] = cmd; out = ataxia_roundDeliver(cmd) end
  end
  local function runs()
    return gameLine(TR .. "clean-up/001_Queue_Scanning.lua",
      "[System]: Running queued " .. out:match("^queue %a+ (%a+)") .. " command: " .. out:match("(%S+)$"):upper())
  end
  -- Break-back: key the entry on the whole body again: the SHRIVEL's run line moves nothing.
  it("the shim sends the attack alone; its run line charges the round", function()
    slowed({ affs = LOCKED })
    apostate.dispatch()
    expect(ataxiaTemp.roundSend.lastDelivered).toBe("shrivel left leg Bob")
    expect(ataxiaTemp.apoShrivel).toBeNil()
    expect(runs()).toBeTrue()
    expect((ataxiaTemp.apoShrivel or {}).aff).toBe("brokenleftleg")
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)
  -- Break-back: charge the round whatever went out: a STAND counts as a SHRIVEL.
  it("a STAND that goes first charges nothing, and a press inside the slow gap keeps the entry", function()
    slowed({ affs = LOCKED, self = { prone = true }, prefix = "stand;" })
    apostate.dispatch()
    expect(ataxiaTemp.roundSend.lastDelivered).toBe("stand")
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued free command: STAND")
    expect(ataxiaTemp.apoShrivel).toBeNil()
    slowed({ affs = LOCKED })
    apostate.dispatch()
    local first = out
    clock = clock + 0.5
    apostate.dispatch()
    expect(out).toBe("")
    out = first
    runs()
    expect((ataxiaTemp.apoShrivel or {}).aff).toBe("brokenleftleg")
    ataxia.retardation, retardDropDetectionTimer = nil, nil
  end)
end)

-- THE HELD KEY (the re-review of 2026-12-18): a small game. Every `step` seconds the key is pressed; a queued round runs when
-- the equilibrium and the balance are up; `answer(cmd)` says what the game does: { eq = s, bal = s, text = function }, or nil
-- for a refusal that spends nothing. `gmcpFirst`: the vitals of a packet come before its text (both orders happen:
-- kb/mechanics/balance-and-queueing.md). `slow`: one command a round, and it acts `slow` seconds after its run line.
local function heldKey(secs, o)
  local eqAt, balAt, down, queued, acts, ranCmds = 0, 0, false, nil, {}, {}
  local deliver = send
  local step = o.step or 0.25
  local function act(line, run)
    local a = o.answer(line) or {}
    local function text() if run then run() end if a.text then a.text() end end
    if a.eq then eqAt, down = clock + a.eq, true end
    if a.bal then balAt = clock + a.bal end
    if o.gmcpFirst then vitals(down and "0" or "1"); text() else text(); vitals(down and "0" or "1") end
  end
  local stop = clock + secs
  while clock < stop do
    if #acts > 0 and clock >= acts[1].at then act(table.remove(acts, 1).line) end
    if down and clock >= eqAt then down = false; vitals("1") end
    local n = #sent
    apostate.dispatch()
    if #sent > n then
      local line = o.slow and ataxiaTemp.roundSend.lastDelivered or sent[#sent]
      if line ~= "" then queued = line end
    end
    if queued and clock >= eqAt and clock >= balAt then
      local line = queued
      queued = nil
      ranCmds[#ranCmds + 1] = line
      if o.slow then
        gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: LVFREESTAND")
        acts = { { at = clock + o.slow, line = line } }   -- a new command cancels the one that has not acted (ataxia/003)
      else act(line, ran) end
    end
    -- The slowed command acts between two presses, not at one.
    local nextAt = clock + step
    if #acts > 0 and acts[1].at < nextAt then clock = acts[1].at; act(table.remove(acts, 1).line) end
    clock = nextAt
  end
  send = deliver
  return ranCmds
end
local ORDERS = { false, true }
-- Retardation, with the send wrapper's shim (misc_scripts/031, ataxia/003): one command a round.
local function slowReset(opts)
  reset(opts)
  ataxia.retardation, retardDropDetectionTimer = true, 1
  send = function(cmd) sent[#sent + 1] = cmd; ataxia_roundDeliver(cmd) end
end
local function slowOff() ataxia.retardation, retardDropDetectionTimer = nil, nil end

describe("apostate finish: a held key and a refusal (the re-review)", function()
  local SHIELDED = with(LOCKED, { shield = 1 })
  -- F1. Break-back: `F.stripAt = now()` on every run: the strips go on for 30 s.
  it("a refused DEMON STRIP: the belief goes about a second after the second one, in both packet orders", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      reset({ affs = SHIELDED })
      realBlocks()
      local all = heldKey(30, { gmcpFirst = gmcpFirst, answer = function(l)
        if has(l, "shrivel") then return { eq = 1.79 } end
      end })
      expect(count(all, "demon strip") <= 7).toBeTrue()
      expect(count(all, "demon strip") >= 2).toBeTrue()
      expect(count(echoed, "he has no shield")).toBe(1)
      expect(count(all, "shrivel") >= 4).toBeTrue()
    end
  end)
  -- F1b. Break-back: drop stripOffAt from stripAnswer, or its test from kills(): no curse in 18 s.
  it("a true shield that the strip cannot take: curses go, and the strip is tried again after 20 s", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      reset({ affs = SHIELDED })
      realBlocks()
      local answer = function(l)
        if has(l, "shrivel") then return { text = prevented } end
        if has(l, "deadeyes") then return { bal = 2.0 } end
      end
      local all = heldKey(18, { gmcpFirst = gmcpFirst, answer = answer })
      expect(count(all, "demon strip") <= 7).toBeTrue()
      expect(count(all, "shrivel")).toBe(1)
      expect(count(all, "deadeyes") >= 5).toBeTrue()
      expect(P.shield).toBe(1)
      expect(has(kill("shrivel").why, "DEMON STRIPs took nothing off him")).toBeTrue()
      expect(apostate.finishState().shrivel).toBe(0)
      expect(count(heldKey(8, { gmcpFirst = gmcpFirst, answer = answer }), "demon strip") >= 2).toBeTrue()
    end
  end)
  -- The strip's own refusal is a block line: the belief stays, and the strips must end all the same.
  -- Break-back: set stripOffAt after the blockedSince check of stripAnswer.
  it("a DEMON STRIP that answers with the shield's block line: the belief stays, and curses go", function()
    reset({ affs = SHIELDED })
    realBlocks()
    local all = heldKey(18, { answer = function(l)
      if has(l, "demon strip") then return { text = prevented } end
      if has(l, "deadeyes") then return { bal = 2.0 } end
    end })
    expect(count(all, "demon strip") <= 7).toBeTrue()
    expect(count(all, "deadeyes") >= 5).toBeTrue()
    expect(P.shield).toBe(1)
  end)
  -- Break-back: leave stripOffAt out of the new-fight reset of noteStare, or out of noteShieldStripped.
  it("a strip that worked and a new fight end the strip's pause", function()
    reset({ affs = SHIELDED })
    apostate.finishState().stripOffAt = clock
    expect(kill("shrivel").ok).toBeFalse()
    bid("Bob"); stripped()
    P.shield = 1
    expect(kill("shrivel").ok).toBeTrue()
    apostate.finishState().stripOffAt = clock + apostate.FIGHT_GAP
    apostate.noteStare("Bob")
    clock = clock + apostate.FIGHT_GAP + 1
    apostate.noteStare("Bob")
    expect(kill("shrivel").ok).toBeTrue()
  end)
  -- F2. Break-back: drop the eqDownAt test of shrivelNextRun: four limbs that nobody broke, then a VIVISECT.
  it("a refused SHRIVEL, then a round that spends equilibrium: no limb, in both packet orders", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      reset({ affs = LOCKED })
      local all = heldKey(30, { gmcpFirst = gmcpFirst, answer = function(l)
        if has(l, "contemplate") then return { eq = 0.85, bal = 2.0 } end
        if has(l, "deadeyes") then return { bal = 2.0 } end
      end })
      expect(table.concat(gave, ",")).toBe("")
      expect(count(all, "contemplate") >= 1).toBeTrue()
      expect(count(all, "vivisect")).toBe(0)
      expect(apostate.finishState().shrivel >= 2).toBeTrue()   -- 3: the third was queued before the second miss was read
    end
  end)
  -- The same world, and the SHRIVELs land. Break-back: clear eqDown whatever its age or the SHRIVEL's.
  it("SHRIVELs that land under a held key: four limbs, four SHRIVELs, then VIVISECT, in both packet orders", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      reset({ affs = LOCKED })
      local all = heldKey(9, { gmcpFirst = gmcpFirst, answer = function(l)
        if has(l, "shrivel") then return { eq = 1.79 } end
        if has(l, "vivisect") then return { eq = 3.4 } end
      end })
      expect(#gave).toBe(4)
      expect(count(all, "vivisect") >= 1).toBeTrue()
    end
  end)
  -- Two vitals in one packet before its text. Break-back: judge the mark at the next vitals whatever its age.
  it("two vitals before the run line of the next round: still no limb", function()
    reset({ affs = LOCKED })
    apostate.dispatch(); ran(); vitals("1")
    clock = clock + 0.5
    vitals("0"); vitals("0")
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued eq command: CONTEMPLATE BOB")
    expect(#gave).toBe(0)
    expect(apostate.finishState().shrivel).toBe(1)
  end)
  -- Break-back: drop the age of the SHRIVEL, or of the mark, from shrivelNextRun: a landed SHRIVEL loses its limb.
  it("a landed SHRIVEL keeps its limb at a run line of its own packet, and at one 1.8 s later", function()
    for _, gap in ipairs({ 0, 1.8 }) do
      reset({ affs = LOCKED })
      apostate.dispatch(); ran(); vitals("0")
      clock = clock + gap
      gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued free command: STAND")
      expect(table.concat(gave, ",")).toBe("brokenleftleg")
      expect(apostate.finishState().shrivel).toBe(0)
    end
  end)
  -- F5. Break-back: drop the vivisect test from trampleCheck: the tramples go on for a VIVISECT that may not go.
  it("TRAMPLE ends with VIVISECT: its limbs are for it alone", function()
    reset({ affs = LOCKED, mounted = true })
    expect(kill("trample").ok).toBeTrue()
    apostate.finishState().vivisect = 2
    expect(kill("trample").ok).toBeFalse()
    expect(has(kill("trample").why, "VIVISECT did not kill him 2 times")).toBeTrue()
  end)
end)

describe("apostate finish: a slowed command acts after its run line (the re-review)", function()
  -- 1.05 s: OURS, inferred from one log. The step of 0.26 s puts a press at 1.04 s, just before it.
  local SLOW = 1.05
  -- F3. Break-back: ANSWER_S alone in waited(): each landed SHRIVEL is a miss, and the route goes off.
  it("a slowed SHRIVEL that lands is a limb, in both packet orders", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      slowReset({ affs = LOCKED })
      local all = heldKey(16, { slow = SLOW, step = 0.26, gmcpFirst = gmcpFirst, answer = function(l)
        if has(l, "shrivel") then return { eq = 1.79 } end
        if has(l, "vivisect") then return { eq = 3.4 } end
      end })
      expect(#gave).toBe(4)
      expect(count(echoed, "that kill is off")).toBe(0)
      expect(count(all, "vivisect") >= 1).toBeTrue()
      slowOff()
    end
  end)
  -- Break-back: no SLOW_S in costLine's wait.
  it("the cost line of a slowed SHRIVEL counts", function()
    slowReset({ affs = LOCKED })
    heldKey(0.2, { slow = SLOW, answer = function() end })
    clock = 1000 + SLOW
    cost("Equilibrium used: 1.79s.")
    expect(table.concat(gave, ",")).toBe("brokenleftleg")
    slowOff()
  end)
  -- A refusal must still end: no longer wait may lose it. Break-back: skip every judgement of a slowed run line.
  it("a slowed SHRIVEL that is refused: two misses, no limb, the route is off", function()
    for _, gmcpFirst in ipairs(ORDERS) do
      slowReset({ affs = LOCKED })
      local all = heldKey(20, { slow = SLOW, step = 0.26, gmcpFirst = gmcpFirst, answer = function(l)
        if has(l, "deadeyes") then return { bal = 2.0 } end
      end })
      expect(#gave).toBe(0)
      expect(apostate.finishState().shrivel >= 2).toBeTrue()
      expect(count(all, "shrivel") <= 4).toBeTrue()
      expect(count(all, "deadeyes") >= 2).toBeTrue()
      slowOff()
    end
  end)
  -- Another queue's run line before the slowed SHRIVEL acts judges nothing. Break-back: judge at every run line.
  it("a run line of another queue inside the wait is no miss", function()
    slowReset({ affs = LOCKED })
    apostate.dispatch()
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: LVFREESTAND")
    clock = clock + 0.5
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued free command: STAND")
    expect(apostate.finishState().shrivel).toBe(0)
    clock = clock + 0.55
    vitals("0")
    clock = clock + 1.8
    vitals("1")
    expect(table.concat(gave, ",")).toBe("brokenleftleg")
    slowOff()
  end)
  -- Break-back: ANSWER_S alone for trampleAt: a landed trample is "off" a moment before its whip line.
  it("a slowed TRAMPLE that lands is no miss; a refused one is, and ends the route", function()
    slowReset({ affs = LOCKED, mounted = true })
    apostate.finishState().trample = 1
    heldKey(2, { slow = SLOW, step = 0.26, answer = function(l)
      if has(l, "trample") then
        return { bal = 3.7, text = function() whip(); limb("crushes the left leg of Bob.") end }
      end
    end })
    expect(count(echoed, "TRAMPLE broke no limb")).toBe(0)
    slowReset({ affs = LOCKED, mounted = true })
    apostate.config.shrivel = false
    local all = heldKey(20, { slow = SLOW, step = 0.26, answer = function(l)
      if has(l, "deadeyes") then return { bal = 2.0 } end
    end })
    expect(apostate.finishState().trample).toBe(2)
    expect(count(all, "trample") <= 5).toBeTrue()
    expect(#gave).toBe(0)
    slowOff()
  end)
  -- Break-back: ANSWER_S alone for vivisectAt: the four limbs are forgotten before the VIVISECT acts.
  it("a slowed VIVISECT keeps the limbs until it has acted", function()
    slowReset({ affs = with(LOCKED, LIMBS) })
    heldKey(1.1, { slow = 5, step = 0.26, answer = function() end })
    expect(apostate.limbsOut()).toBe(4)
    expect(apostate.finishState().vivisect).toBe(0)
    heldKey(1.6, { slow = 5, step = 0.26, answer = function() end })
    expect(apostate.finishState().vivisect).toBe(1)
    slowOff()
  end)
  -- Break-back: ANSWER_S alone for stripAt: "he has no shield" a moment before the strip takes it.
  it("a slowed DEMON STRIP: the second one may still take the shield; refused ones end", function()
    slowReset({ affs = with(LOCKED, { shield = 1 }) })
    realBlocks()
    local n = 0
    heldKey(3, { slow = SLOW, step = 0.26, answer = function(l)
      if has(l, "demon strip") then
        n = n + 1
        if n == 2 then return { eq = 1.53, text = function() bid("Bob"); stripped() end } end
      end
    end })
    expect(n).toBe(2)
    expect(count(echoed, "he has no shield")).toBe(0)
    expect(P.shield).toBeNil()
    slowReset({ affs = with(LOCKED, { shield = 1 }) })
    realBlocks()
    local all = heldKey(30, { slow = SLOW, step = 0.26, answer = function(l)
      if has(l, "shrivel") then return { eq = 1.79 } end
    end })
    expect(count(all, "demon strip") <= 5).toBeTrue()
    expect(count(all, "shrivel") >= 4).toBeTrue()
    slowOff()
  end)
  -- He leaves before the slowed command acts. Break-back: ANSWER_S alone in targetLeft.
  it("he left between the run line and the slowed SHRIVEL: no miss", function()
    slowReset({ affs = LOCKED })
    apostate.dispatch()
    gameLine(TR .. "clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: LVFREESTAND")
    clock = clock + 1.02
    gmcp.Room.RemovePlayer = "Bob"
    event("gmcp.Room.RemovePlayer")
    clock = clock + 1.5
    vitals("1")
    expect(apostate.finishState().shrivel).toBe(0)
    slowOff()
  end)
  -- F4. Break-back: charge the opener for its core alone: the carve goes for ever.
  it("the slowed opener has its bound, whichever of its commands the game refuses", function()
    for _, c in ipairs({ { true, "carve pentagram" }, { false, "summon daegger" } }) do
      slowReset({ denizens = { "a baalzadeen" }, daegger = c[1] })
      local all = heldKey(20, { slow = SLOW, step = 0.26, answer = function(l)
        if has(l, "deadeyes") then return { bal = 2.0 } end
      end })
      expect(count(all, c[2])).toBe(2)
      expect(count(echoed, "opener rounds ran in this room")).toBe(1)
      expect(count(all, "deadeyes") >= 2).toBeTrue()
      slowOff()
    end
  end)
  -- Break-back: one try for each command: the daegger and the carve spend both tries, and the daemon is never called.
  it("a slowed opener that works gets to its summon: daegger, carve and summon are one round", function()
    slowReset({ denizens = { "a baalzadeen" }, daegger = false })
    local all = heldKey(20, { slow = SLOW, step = 0.26, answer = function(l)
      if l == "summon daegger" then return { eq = 1, text = function() daeggerhere = true end } end
      if l == "carve pentagram" then
        return { bal = 1, text = function() zgui.roomItemList["7"] = "a floating silver pentagram" end }
      end
      if l == "summon nightmare" then
        return { eq = 3.4, text = function() table.insert(ataxia.denizensHere, "a fiendish nightmare") end }
      end
      if has(l, "deadeyes") then return { bal = 2.0 } end
    end })
    local order = {}
    for _, l in ipairs(all) do if l ~= order[#order] then order[#order + 1] = l end end
    expect(table.concat({ order[1], order[2], order[3] }, ",")).toBe("summon daegger,carve pentagram,summon nightmare")
    expect(count(echoed, "opener rounds ran in this room")).toBe(0)
    slowOff()
  end)
end)

describe("apostate finish: the decision log", function()
  -- Break-back: drop the why.kill branch in pickBody: the runner-up is not named.
  it("the pick names the seconds and the runner-up", function()
    reset({ affs = LOCKED, mounted = true })
    local picks = {}
    ataxiaWhy = setmetatable({
      live = function() return true end, on = function() return true end,
      state = function() return { frames = { pvp = { facts = { press = "zz" } } } } end,
      pick = function(act, fmt, ...) picks[#picks + 1] = act .. " | " .. string.format(fmt, ...) end,
    }, { __index = function() return function() end end })
    apostate.dispatch()
    expect(#picks).toBe(1)
    expect(has(picks[1], "trample | ")).toBeTrue()
    expect(has(picks[1], "4.6 s to the kill; next best shrivel (7.2 s to the kill)")).toBeTrue()
  end)
end)

describe("the daegger and the dismount of a round (2026-12-18)", function()
  -- Break-back: the old condition of buildPreAttack (needCatharsis, or the target prone).
  it("a prone target alone summons no daegger; a due ELIMINATE or puncture does, until it is here", function()
    reset({ eliminate = true, daegger = false, affs = { prone = 1 } })
    apostate.dispatch()
    expect(count(sent, "summon daegger")).toBe(0)
    local ALMOST = { paralysis = 1, asthma = 1, anorexia = 1, slickness = 1, impatience = 1, recklessness = 1 }
    reset({ eliminate = true, daegger = false, affs = ALMOST })
    local ok, why, wanted = apostate.needEliminate()
    expect(ok).toBeFalse(); expect(why).toBe("no daegger here"); expect(wanted).toBeTrue()
    expect(apostate.buildPreAttack()).toBe("summon daegger;wield daegger shield;")
    daeggerhere = true
    expect(apostate.buildPreAttack()).toBeNil()
    reset({ daegger = false, class = "shaman", affs = with(ALMOST, { recklessness = 0 }) })
    local venom, _, wantedP = apostate.venomGap()
    expect(venom).toBeNil(); expect(wantedP).toBeTrue()
    expect(apostate.buildPreAttack()).toBe("summon daegger;wield daegger shield;")
  end)
  -- Break-back: a fixed "summon daegger" in buildPostAttack: 300 mana and the equilibrium with one in hand.
  it("the daemon swap summons no second daegger", function()
    reset({ denizens = { "a baalzadeen", "a raging fiend" }, pentagram = true })
    daeggerhere = true
    demon, apopentagram = function() return "fiend" end, function() return true end
    expect(apostate.buildPostAttack()).toBe(";wield daegger shield;dispel pentagram;summon " .. apostate.state.fiendthing)
    daeggerhere = false
    expect(apostate.buildPostAttack()).toBe(";summon daegger;wield daegger shield;dispel pentagram;summon "
      .. apostate.state.fiendthing)
  end)
  -- Break-back: drop the dismount branch of the raw path in apostate.sendRound.
  it("raw delivery from a mount: a dismount entry before the VIVISECT; on foot the VIVISECT alone", function()
    for _, mounted in ipairs({ true, false }) do
      reset({ mounted = mounted, flags = { apostate = "raw" }, affs = with(LOCKED, LIMBS) })
      apostate.config.trample = false
      apostate.dispatch()
      expect(sent[1]).toBe(mounted and "queue addclearfull freestand dismount" or "queue addclearfull freestand vivisect Bob")
      expect(sent[2]).toBe(mounted and "queue add freestand vivisect Bob" or nil)
    end
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_apostate_finish_2026_12_18.lua stopped early: " .. tostring(fileErr)) end
