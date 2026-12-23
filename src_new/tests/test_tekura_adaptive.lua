--- test_tekura_adaptive.lua -- the adaptive Tekura round (tekura/002, the class build of 2026-12-17): the prep stance
-- (Scorpion) and the switches (KAI TRANSITION or inline), the kill routes (wrench, sweep) and their pick from the kill
-- estimate and the opponent model's apply clock, the stall detector, and the scythe fork of board question ach-15 (the
-- maintainer: "If they cure legs or torso over head after prep and break sequence then mind scythe"), fed by the REAL
-- salve trigger (limb/003) on captured lines. The REAL monk/004 and tekura/002; the slowed rounds through the REAL shim
-- (ataxia/003). Facts: .claude/classes/monk.md, "Kill routes (all)" and the Dossier. Each case names its break-back
-- (each was reverted on 2026-12-17 and the case failed). Every global this file changes is restored at the end; the file
-- passes alone.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local SALVE = "src_new/triggers/levi_ataxia/for_levi/leviticus/limb/003_limb_salve.lua"
-- Captured: kb/raw/logs/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_c.iJVmpL.txt:1289 and :4207.
local LEGS_LINE = "Agathon takes some salve from a vial and rubs it on his legs."
local HEAD_LINE = "Agathon takes some salve from a vial and rubs it on his head."
local LIMBS = { "head", "torso", "left arm", "right arm", "left leg", "right leg" }
local now, sent, echoes = 1000, {}, {}
local function has(s, part) return s ~= nil and tostring(s):find(part, 1, true) ~= nil end
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):gsub("\r\n", "\n"):match("%]%]%-%-\n(.*)$"), "=" .. p)) end

local ok, err = pcall(function()

-- A fresh fight on Agathon. d: the six limbs (LIMBS order). o: stance, kai, affs (target afflictions), clock (his apply
-- clock in the opponent model), route (config.route), fork (his first salve after the sequence, already seen).
local function setup(d, o)
  o = o or {}
  now = now + 100
  target = "Agathon"
  getEpoch = function() return now end
  sent, echoes = {}, {}
  send = function(s) sent[#sent + 1] = s; ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  cecho = function(s) echoes[#echoes + 1] = s end
  ataxiaEcho = cecho
  leviEcho = function(_, s) echoes[#echoes + 1] = s end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  tempTimer, killTimer = function() return 1 end, function() end
  ataxiaWhy, combatQueue, ataxia_needLockBreak, tekura, affConfigV3, monkGroupLock = nil, nil, nil, nil, nil, nil
  haveAffV3, getAffProbabilityV3, target_salveSlow, shikudostance, ataxia_roundMode = nil, nil, nil, nil, nil
  retardDropDetectionTimer, ataxia_sendWrapped, ataxiaBasher = nil, nil, nil
  tmounted, bruisedribs = false, false
  dofile(LEVI .. "ataxia/monk/004_Kai_And_Kata.lua")
  tekura6 = nil
  dofile(LEVI .. "levi_scripts/tekura/002_Tekura_6Limb_Offense.lua")
  tekura6.config.debugEcho = false
  if o.route then tekura6.config.route = o.route end
  ataxia = { vitals = { stance = o.stance, kai = o.kai }, settings = { separator = ";" }, afflictions = {} }
  ataxiaTemp = { kaiAt = o.kai and now or nil, sendSerial = 0 }
  tAffs = {}
  for _, a in ipairs(o.affs or {}) do tAffs[a] = true end
  local hits = {}
  for i, l in ipairs(LIMBS) do hits[l] = d[i] end
  lb = { Agathon = { hits = hits } }
  ataxiaOpponent = o.clock and { clock = function(_, ch) if ch == "apply" then return o.clock end end } or nil
  tekura6.state.lastTarget = target
  if o.fork then tekura6.state.cureWatch = { who = "agathon", at = now, first = o.fork } end
end

-- The command of one press, without the queue words and the prefix of a combo round.
local function round()
  sent = {}
  tekura6.dispatch.run()
  local s = (sent[#sent] or ""):gsub("^queue addclear free ", "")
  s = s:gsub("^unwield all;dismount;", "")
  return s
end

-- The REAL salve trigger (limb/003) on a line.
local function salveLine(line)
  local m = TL.captures(TL.patterns(SALVE), line)
  assert(m, "no match: " .. line)
  matches = m
  lb.salve = function() end -- the limb counter's own reading of the line is not under test here
  body(SALVE)()
end

local ZERO = { 0, 0, 0, 0, 0, 0 }

describe("the prep stance is Scorpion (the maintainer, 2026-12-17)", function()
  -- Break-back: drop the prep suffix in run() (`prepRound`): no switch.
  it("prep in Horse with the kai to spare: KAI TRANSITION SCORPION after the strike", function()
    setup(ZERO, { stance = "Horse", kai = 70 })
    expect(round():match(";kai transition scorpion$") ~= nil).toBeTrue()
  end)
  -- Break-back: kaiForStance without the reserve (kaiStanceReserve): the kai goes, and the dismount's 31 with it.
  it("the kai that the dismount needs stays: the inline SCS (record 840) instead", function()
    setup(ZERO, { stance = "Horse", kai = 35 })
    expect(round():match(";scs$") ~= nil).toBeTrue()
  end)
  it("in Scorpion, or with no stance read, no switch", function()
    setup(ZERO, { stance = "Scorpion", kai = 70 })
    expect(has(round(), ";")).toBeFalse()
    setup(ZERO, { kai = 70 })
    expect(has(round(), ";")).toBeFalse()
  end)
end)

describe("the switches of the wrench route: Horse after the upper break, Bear before the backbreaker", function()
  it("upper break: KAI TRANSITION HORSE with the kai, the inline HRS without it", function()
    setup({ 90, 90, 90, 90, 90, 90 }, { stance = "Scorpion", kai = 70 })
    expect(round()).toBe("combo Agathon sdk spp left spp right;kai transition horse")
    setup({ 90, 90, 90, 90, 90, 90 }, { stance = "Scorpion", kai = 10 })
    expect(round()).toBe("combo Agathon sdk spp left spp right;hrs")
  end)
  -- Break-back: buildKillAttack without stanceBefore: a bare BBT out of Bear.
  it("the kill out of Bear: KAI TRANSITION BEAR first (no reserve), as the bb alias does; in Bear the throw alone", function()
    setup({ 90, 104, 104, 104, 104, 104 }, { stance = "Scorpion", kai = 20, affs = { "prone" } })
    expect(round()).toBe("kai transition bear;bbt Agathon")
    setup({ 90, 104, 104, 104, 104, 104 }, { stance = "Scorpion", kai = 5, affs = { "prone" } })
    expect(round()).toBe("bbt Agathon")
    setup({ 90, 104, 104, 104, 104, 104 }, { stance = "Bear", kai = 70, affs = { "prone" } })
    expect(round()).toBe("bbt Agathon")
  end)
  -- Break-back: getPhase's KILL without `bothLegsBroken`: a lost inline BRS sent the upper break again (old code).
  it("prone on two broken legs is the kill, also when the switch to Bear did not happen", function()
    setup({ 90, 104, 104, 104, 104, 104 }, { stance = "Horse", kai = 0, affs = { "prone" } })
    expect(tekura6.dispatch.getPhase(tekura6.pickRoute())).toBe(tekura6.PHASES.KILL)
  end)
end)

describe("the route pick (R7): the closer kill, read from the opponent model", function()
  -- Break-back: standSecs without the clock: the sweep never wins.
  it("no apply clock of his: the wrench route (three backbreakers fit before he stands, four do not)", function()
    setup(ZERO, { stance = "Scorpion", kai = 70 })
    local r, why = tekura6.pickRoute()
    expect(r).toBe("wrench")
    expect(has(why, "no apply clock of his yet")).toBeTrue()
  end)
  it("a slow salve (6 s between applies): the sweep route, and the row says what was read", function()
    setup(ZERO, { stance = "Scorpion", kai = 70, clock = 6 })
    local r, why = tekura6.pickRoute()
    expect(r).toBe("sweep")
    expect(has(why, "his apply clock 6.0 s")).toBeTrue()
    expect(has(why, "MODEL")).toBeTrue()
  end)
  -- Break-back: drop the standSeen read in standSecs: what we saw in this fight does not count.
  it("a stand we saw in this fight outranks the model", function()
    setup(ZERO, { stance = "Scorpion", kai = 70, clock = 6 })
    tekura6.state.standSeen = { who = "agathon", secs = 12 } -- 3 backbreakers fit, 4 do not
    local r, why = tekura6.pickRoute()
    expect(r).toBe("wrench")
    expect(has(why, "SEEN")).toBeTrue()
  end)
  it("the stand is seen: prone on broken legs at one round, up at a later one", function()
    setup({ 90, 104, 104, 104, 104, 104 }, { stance = "Bear", kai = 70, affs = { "prone" } })
    tekura6.watchStand()
    now = now + 9
    tAffs.prone = nil
    tekura6.watchStand()
    expect(tekura6.state.standSeen.secs).toBe(9)
  end)
end)

describe("the sweep route (the maintainer's kill path 1)", function()
  it("head, torso and legs prepped: the head and torso break; then the sweep with both legs and Bear", function()
    setup({ 90, 90, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" })
    expect(round()).toBe("combo Agathon wwk hkp hkp")
    setup({ 104, 114, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" })
    expect(round()).toBe("combo Agathon swk hfp left hfp right;kai transition bear")
  end)
  it("the maintainer's order (sweepLegsFirst): the legs first, then the head and torso with Bear", function()
    setup({ 90, 90, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" })
    tekura6.config.sweepLegsFirst = true
    expect(round()).toBe("combo Agathon swk hfp left hfp right")
    lb.Agathon.hits["left leg"], lb.Agathon.hits["right leg"] = 100, 100
    tAffs.prone = true
    expect(round()).toBe("combo Agathon wwk hkp hkp;kai transition bear")
  end)
  -- Break-back: buildPrepAttack's `inRoute`: the arms take prep hits on the sweep route.
  it("its prep puts no hit on an arm while a limb of the route is unprepped", function()
    setup({ 50, 50, 0, 0, 50, 50 }, { stance = "Scorpion", kai = 70, route = "sweep" })
    local r = round()
    expect(has(r, "spp") or has(r, "mnk")).toBeFalse()
  end)
end)

describe("the scythe fork (ach-15): his first salve after the sequence", function()
  local DONE = { 100, 114, 0, 0, 100, 100 } -- the sweep sequence done: head, torso and both legs broken
  -- Break-back: take the tekura6.sawApply line out of the trigger limb/003: the fork never opens.
  it("legs before head: MIND SCYTHE's head combo, the decision row says what was seen", function()
    setup(DONE, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    expect(round()).toBe("bbt Agathon") -- the watch arms on this round
    salveLine(LEGS_LINE)
    local r, why = tekura6.pickRoute()
    expect(r).toBe("scythe")
    expect(has(why, "he salved his legs before his head")).toBeTrue()
    expect(round()).toBe("combo Agathon wwk ucp ucp;kai transition scorpion")
  end)
  it("head first: the backbreakers go on", function()
    setup(DONE, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    round()
    salveLine(HEAD_LINE)
    expect(round()).toBe("bbt Agathon")
  end)
  it("the off switch (config.scytheFork = false): the backbreakers go on", function()
    setup(DONE, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    tekura6.config.scytheFork = false
    round()
    salveLine(LEGS_LINE)
    expect(round()).toBe("bbt Agathon")
  end)
  -- Break-back: armCureWatch without its legs condition: a salve before the sequence decides the fork.
  it("a salve before the whole sequence (the legs not broken yet) decides nothing", function()
    setup({ 100, 114, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" })
    round()
    salveLine(LEGS_LINE)
    expect(tekura6.state.cureWatch).toBeNil()
  end)
  it("near the mangled line the palmstrikes go in; mangled with two of the five: MIND SCYTHE, with no combo prefix", function()
    setup({ 180, 114, 0, 0, 100, 100 }, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    round()
    salveLine(LEGS_LINE)
    expect(round()).toBe("combo Agathon wwk pmp pmp;kai transition scorpion")
    lb.Agathon.hits.head = 200
    tAffs.impatience, tAffs.stupidity = true, true
    expect(round()).toBe("mind scythe Agathon")
    expect(sent[#sent]).toBe("queue addclear free mind scythe Agathon")
  end)
  -- Break-back: pickRoute without the give-up: the scythe repeats for ever.
  it("a scythe that has not killed in scytheGiveUp seconds ends the fork, with one echo", function()
    setup(DONE, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    round()
    salveLine(LEGS_LINE)
    expect(round()).toBe("combo Agathon wwk ucp ucp;kai transition scorpion")
    now = now + 13
    echoes = {}
    expect(round()).toBe("bbt Agathon")
    expect(has(table.concat(echoes, "\n"), "MIND SCYTHE has not killed")).toBeTrue()
  end)
end)

describe("the stall detector: only rounds that left, only time with rounds", function()
  local SIX = { 60, 60, 60, 60, 60, 60 }
  -- Break-back: the stall without `st.sent >= stallRounds`: a held key (one repeated round) flips the route.
  it("the same state for 21 s of rounds that left: the other route, said in the decision row (no main-window echo)", function()
    setup(SIX, { stance = "Scorpion", kai = 70 })
    expect(tekura6.pickRoute()).toBe("wrench")
    local why
    -- He parries and cures: the limbs change, the kill comes no closer (two limbs swap 60 and 70 each round).
    lb.Agathon.hits["left arm"], lb.Agathon.hits["right arm"] = 60, 70
    for _ = 1, 7 do
      now = now + 3
      ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
      local h = lb.Agathon.hits
      h["left arm"], h["right arm"] = h["right arm"], h["left arm"]
      _, why = tekura6.pickRoute()
    end
    expect(tekura6.state.route.name).toBe("sweep")
    expect(has(why, "the stall detector")).toBeTrue()
    expect(#echoes).toBe(0)
  end)
  -- Break-back: the stall without `st.active`: rounds that change nothing flip the route (test_press_echo_gate failed).
  it("rounds that left and changed nothing at all (our strikes do not land) are no stall", function()
    setup(SIX, { stance = "Scorpion", kai = 70 })
    tekura6.pickRoute()
    for _ = 1, 10 do now = now + 4; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1; tekura6.pickRoute() end
    expect(tekura6.state.route.name).toBe("wrench")
  end)
  it("a held key (nothing new left) is no stall, even while his limbs change", function()
    setup(SIX, { stance = "Scorpion", kai = 70 })
    lb.Agathon.hits["left arm"], lb.Agathon.hits["right arm"] = 60, 70
    tekura6.pickRoute()
    for _ = 1, 60 do
      now = now + 0.43
      local h = lb.Agathon.hits
      h["left arm"], h["right arm"] = h["right arm"], h["left arm"]
      tekura6.pickRoute()
    end
    expect(tekura6.state.route.name).toBe("wrench")
  end)
  -- Break-back: pickRoute without the rebaseline on a rise: the route is banned 5 s after he stood.
  it("he stands (the estimate rises): a new attempt, measured from there", function()
    setup(SIX, { stance = "Scorpion", kai = 70 })
    lb.Agathon.hits["left arm"], lb.Agathon.hits["right arm"] = 60, 70
    tekura6.pickRoute()
    local function rounds(n)
      for _ = 1, n do
        now = now + 3
        ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
        local h = lb.Agathon.hits
        h["left arm"], h["right arm"] = h["right arm"], h["left arm"]
        tekura6.pickRoute()
      end
    end
    rounds(5)                      -- 15 s with no gain
    lb.Agathon.hits.head = 0       -- his cure: the kill moves away
    rounds(3)                      -- 24 s from the start, 9 s from the rise
    expect(tekura6.state.route.name).toBe("wrench")
  end)
  it("a pause longer than stallSecs is no stall", function()
    setup(SIX, { stance = "Scorpion", kai = 70 })
    tekura6.pickRoute()
    now = now + 25
    ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 5
    tekura6.pickRoute()
    expect(tekura6.state.route.name).toBe("wrench")
  end)
end)

-- Build rule 2: a slowed round (retardation) sends ONE command, picked by ataxia/003 roundSlowPick.
describe("a slowed Tekura round sends its attack (or the step the attack needs first)", function()
  local function slowed(d, o, want)
    setup(d, o)
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    ataxia_roundMode = function() return "alias" end
    table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
    ataxia_rawSend = function() end
    ataxia_sendWrapped = true
    gmcp = { Char = { Status = { class = "Monk" }, Vitals = { bal = "1", eq = "1" } } }
    send = function(cmd) local out = ataxia_roundDeliver(cmd); if out ~= "" then sent[#sent + 1] = out end end
    ataxia.retardation, retardDropDetectionTimer = true, 1
    tekura6.dispatch.run()
    local text = ataxiaTemp.roundSend and ataxiaTemp.roundSend.aliases.lvfree and ataxiaTemp.roundSend.aliases.lvfree.text
    if not tostring(text or sent[#sent]):find(want) then
      error("slowed sent [" .. tostring(text) .. "] want " .. want .. " | sent " .. table.concat(sent, " | "), 2)
    end
  end
  it("prep with its switch, the head and torso, the sweep with its switch: the combo", function()
    slowed(ZERO, { stance = "Horse", kai = 70 }, "^combo Agathon ")
    slowed({ 90, 90, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" }, "^combo Agathon wwk")
    slowed({ 104, 114, 0, 0, 90, 90 }, { stance = "Scorpion", kai = 70, route = "sweep" }, "^combo Agathon swk")
  end)
  it("the scythe: MIND SCYTHE", function()
    slowed({ 200, 114, 0, 0, 100, 100 }, { stance = "Bear", kai = 70, route = "sweep", fork = "legs",
      affs = { "prone", "impatience", "stupidity" } }, "mind scythe Agathon")
  end)
end)

describe("review of 2026-12-17: the raw path, the kai of two transitions, the fight's own state, his salve before our next press", function()
  local BODY_LINE = "Agathon takes some salve from a vial and rubs it on his body."
  local LOWER = { 90, 104, 104, 104, 90, 90 } -- arms and torso broken, the legs not: the wrench round
  -- Break-back: take rawSafeStance out of run(): the raw wrench goes out with ";kai transition bear" (Bear before the wrench).
  it("raw delivery: the switch after the combo is the inline BRS, not a KAI TRANSITION that runs before it", function()
    setup(LOWER, { stance = "Horse", kai = 70 })
    ataxia_roundMode = function() return "alias" end
    expect(round()).toBe("combo Agathon wrt torso hfp left hfp right;kai transition bear")
    setup(LOWER, { stance = "Horse", kai = 70 })
    ataxia_roundMode = function() return "raw" end
    expect(round()).toBe("combo Agathon wrt torso hfp left hfp right;brs")
    -- The prep stance is the one switch that may stay: the combo then runs already in it.
    setup(ZERO, { stance = "Horse", kai = 70 })
    ataxia_roundMode = function() return "raw" end
    expect(round():match(";kai transition scorpion$") ~= nil).toBeTrue()
    ataxia_roundMode = nil
  end)
  it("a round longer than the alias takes goes raw, so its switch is inline too", function()
    local long = "combo Agathon wrt torso hfp left hfp right;kai transition bear"
    ataxia_roundMode = function() return "alias" end
    ataxia_roundMaxText = function() return 20 end
    expect(tekura6.rawSafeStance(long, "unwield all;dismount;")).toBe("combo Agathon wrt torso hfp left hfp right;brs")
    ataxia_roundMaxText = function() return 138 end
    expect(tekura6.rawSafeStance(long, "unwield all;dismount;")).toBe(long)
    ataxia_roundMode, ataxia_roundMaxText = nil, nil
  end)
  -- Break-back: stanceAfter without `spent`: both transitions are paid from one reading (45 - 31 = 14 >= 10).
  it("two transitions in one round: the second sees the kai the first spent", function()
    setup(LOWER, { stance = "Scorpion", kai = 45 })
    expect(round()).toBe("kai transition horse;combo Agathon wrt torso hfp left hfp right;brs")
    setup(LOWER, { stance = "Scorpion", kai = 70 })
    expect(round()).toBe("kai transition horse;combo Agathon wrt torso hfp left hfp right;kai transition bear")
  end)
  -- Break-back: take resetFight out of tk6reset, or out of newRoundLook.
  it("his cure watch and the stand we saw end with the fight: tk6reset, a new target, a long gap, his death", function()
    local function dirty()
      tekura6.state.cureWatch = { who = "agathon", at = now, first = "legs" }
      tekura6.state.standSeen = { who = "agathon", secs = 3 }
      tekura6.state.standWatch = { who = "agathon", legsAt = now }
    end
    setup(ZERO, { stance = "Scorpion", kai = 70 })
    dirty(); tk6reset()
    expect(tekura6.state.cureWatch).toBeNil(); expect(tekura6.state.standSeen).toBeNil(); expect(tekura6.state.standWatch).toBeNil()
    setup(ZERO, { stance = "Scorpion", kai = 70 })
    round()
    dirty(); now = now + 5; round()
    expect(tekura6.state.standSeen ~= nil).toBeTrue()
    now = now + 100; round()
    expect(tekura6.state.standSeen).toBeNil()
    dirty(); tekura6.forget("Someone"); expect(tekura6.state.standSeen ~= nil).toBeTrue()
    tekura6.forget("agathon"); expect(tekura6.state.standSeen).toBeNil()
    setup(ZERO, { stance = "Scorpion", kai = 70 })
    round()
    dirty(); target = "Claes"; round()
    expect(tekura6.state.standSeen).toBeNil()
  end)
  -- Break-back: sawApply without armCureWatch: a salve between the break and our next press is lost.
  it("his salve in the gap after the break counts: the watch arms on his apply line, not on our next press", function()
    setup({ 100, 114, 0, 0, 100, 100 }, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    expect(tekura6.state.cureWatch).toBeNil()
    salveLine(LEGS_LINE)
    expect(tekura6.state.cureWatch.first).toBe("legs")
  end)
  -- Break-back: CURE_AREA's body without the broken-torso condition.
  it("'on his body' is torso-first only while his torso is broken in our counter", function()
    setup({ 100, 90, 0, 0, 100, 100 }, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    salveLine(BODY_LINE)
    expect(tekura6.state.cureWatch.first).toBeNil()
    setup({ 100, 114, 0, 0, 100, 100 }, { stance = "Bear", kai = 70, route = "sweep", affs = { "prone" } })
    salveLine(BODY_LINE)
    expect(tekura6.state.cureWatch.first).toBe("torso")
  end)
end)

end)

table.contains = savedContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
