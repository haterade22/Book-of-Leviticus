--- test_rw_group_lock_2026_12_17.lua -- wave B2 (docs/plans/all-classes-adaptive.md): the Runewarden `sr` rounds on the
-- group truelock engine. The REAL engine (ataxia/012), the REAL piece tables and run-line charge (dwc_runie/009), the REAL
-- Dual Cutting and Sword and Shield rounds (dwc_runie/007, 008), the REAL Two Handed round (rw_2h/001), the REAL run-line
-- trigger (clean-up/001) on a captured run line, and the REAL round shim (ataxia/003). Facts: .claude/classes/runewarden.md,
-- "Group truelock on the engine". Each case names its break-back (each was reverted on 2026-12-17 and the case failed).
-- Every global this file changes is restored at the end; the file passes alone.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local RAN = "src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/001_Queue_Scanning.lua"
local now, sent, echoes, raw = 1000, {}, {}, {}
local function has(s, part) return s ~= nil and s:find(part, 1, true) ~= nil end
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end

local ok, err = pcall(function()

local function load()
  ataxiaGroupLock, rwGroupLock, runeGroupLock, rwsnb, rw2h = nil, nil, nil, nil, nil
  registerAnonymousEventHandler = nil
  for _, f in ipairs({ "ataxia/misc_scripts/022_User_Config.lua", "ataxia/ataxia/012_Group_Lock_Engine.lua",
    "levi_scripts/dwc/003_Runewarden_Group_Lock.lua", "levi_scripts/dwc_runie/007_Runewarden_Dual_Cutting_Group.lua",
    "levi_scripts/dwc_runie/008_Runewarden_SnB_Decision.lua", "levi_scripts/dwc_runie/009_Runewarden_Group_Lock.lua",
    "levi_scripts/rw_2h/001_RW_2H_Logic.lua" }) do dofile(LEVI .. f) end
  rw2h.echo = function() end
end

-- A fresh fight on Bob. knight: the spec. held: the target's afflictions (tAffs: V3 is off here). blocker: what
-- getLockingAffliction("name") says. allies: names in the room that are party friends, with their class.
local function reset(knight, held, opts)
  opts = opts or {}
  sent, echoes, raw = {}, {}, {}
  now = 1000
  target, tdeliverance, engaged, falconattack, partyrelay = "Bob", nil, true, true, nil
  ataxia = { settings = { separator = ";", weapons = { weapon1 = "scimitar11", weapon2 = "scimitar22",
    longsword = "longsword33", bastard = "bastard55", warhammer = "warhammer66" } },
    vitals = { knight = knight, class = "0", hpp = 100 }, playersHere = { "Bob" }, afflictions = {} }
  ataxiaTemp, tAffs, lb = { sendSerial = 0 }, {}, {}
  for _, a in ipairs(held or {}) do tAffs[a] = true end
  gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } },
           Room = { Info = { details = opts.outdoors and {} or { "indoors" } } } }
  affConfigV3, haveAffV3, haveAff, getAffProbabilityV3 = nil, nil, nil, nil
  getLockingAffliction = function(kind) if kind == "name" then return opts.blocker end end
  checkTargetLocks = function() end
  getEpoch = function() return now end
  send = function(s) sent[#sent + 1] = s; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1 end
  ataxia_rawSend = function(s) raw[#raw + 1] = s end
  ataxiaEcho = function(s) echoes[#echoes + 1] = s end
  leviEcho = function(_, s) echoes[#echoes + 1] = s end
  cecho = ataxiaEcho
  combatQueue = function() return "" end
  reboundHold, ataxia_proneShieldHolding, ataxiaWhy, ataxia_echoOnChange = nil, nil, nil, nil
  ataxia_roundMode = nil
  ataxiaBasher = nil -- a basher left on by another test file forces raw delivery (ataxia_roundMode)
  ataxia_sendWrapped, retardDropDetectionTimer = nil, nil
  ataxiaNDB_getClass = function(n) return (opts.allies or {})[n] end
  ataxiaNDB_getCitizenship = function() return "Unknown" end
  ataxia_isFriend = function(n) return (opts.allies or {})[n] ~= nil end
  for n in pairs(opts.allies or {}) do ataxia.playersHere[#ataxia.playersHere + 1] = n end
  tempTimer, tempRegexTrigger, tempPromptTrigger = function() return 1 end, function() return 1 end, function() return 1 end
  killTrigger, killTimer = function() end, function() end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  load()
end
local function last() return sent[#sent] end
-- The REAL round shim (ataxia/003) behind a send that acts as the wrapper of misc_scripts/031 does: the shim's answer
-- goes out, "" goes nowhere, and only a line that leaves raises ataxiaTemp.sendSerial.
local function realShim()
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end -- 003 defines the real one; the round alone is under test
  ataxia_sendWrapped = true
  send = function(cmd)
    local out = ataxia_roundDeliver(cmd)
    if out == "" then return true end
    sent[#sent + 1] = out
    ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
  end
end
local function count(part)
  local n = 0
  for _, s in ipairs(sent) do if has(s, part) then n = n + 1 end end
  return n
end
local function streak(aff)
  local st = ataxiaTemp.groupLock
  local s = st and st.streaks and st.streaks[aff]
  return s and s.n or 0
end
-- The game's run line through the REAL trigger (clean-up/001); the line's form is captured at
-- kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825 ("[System]: Running queued freestand command: DSL JAKIRO KALMIA CURARE").
local function runLine(cmd)
  line = "[System]: Running queued free command: " .. cmd
  matches = assert(TL.captures(TL.patterns(RAN), line), "the run-line pattern did not match")
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil, nil
  bard, apostate, pariah = nil, nil, nil
  dofile(RAN)
end

describe("Runewarden Dual Cutting sr on the engine", function()
  -- Break-back: drop the engineVenoms call in 007 decide: the old selector sends "slike gecko" with asthma held.
  it("the engine's order fills both blades: paralysis and slickness when asthma is held", function()
    reset("Dual Cutting", { "asthma" })
    rwdwcGroup_dispatch()
    expect(last()).toBe("queue add free dsl Bob curare gecko")
    expect(envenomList[1]).toBe("curare"); expect(envenomListTwo[1]).toBe("gecko")
  end)
  it("nothing held: curare and kalmia, the same as the old pair", function()
    reset("Dual Cutting", {})
    rwdwcGroup_dispatch()
    expect(last()).toBe("queue add free dsl Bob curare kalmia")
  end)
  -- Break-back: drop the one-pick fill (v2 = curare/kalmia): the DSL goes out with a nil venom and errors.
  it("one engine pick: the class blocker; the other blade reinforces with curare", function()
    reset("Dual Cutting", { "paralysis", "asthma", "slickness", "anorexia" }, { blocker = "weariness" })
    rwdwcGroup_dispatch()
    expect(last()).toBe("queue add free dsl Bob vernalius curare")
  end)
  -- Break-back: slots = 2 under a shield: the one-venom RSL is charged with a second piece it never carried.
  it("a shield: RSL takes the engine's first pick, and only that piece is charged", function()
    reset("Dual Cutting", { "asthma", "shield" })
    rwdwcGroup_dispatch()
    expect(last()).toBe("queue add free rsl Bob curare")
    runLine("RSL BOB CURARE")
    expect(streak("paralysis")).toBe(1); expect(streak("slickness")).toBe(0)
  end)
  it("no engine loaded: the old selector decides", function()
    reset("Dual Cutting", { "asthma" })
    ataxiaGroupLock = nil
    rwdwcGroup_dispatch()
    expect(last()).toBe("queue add free dsl Bob slike gecko")
  end)
  -- Break-back: take weariness out of the Runewarden row of CLASS_GIVES (012) or the DWC piece table: nothing else changes
  -- here, so the row is read straight.
  it("the class row names weariness (vernalius, venom-gaps.md)", function()
    reset("Dual Cutting", {})
    local row = ataxiaGroupLock.CLASS_GIVES.Runewarden
    expect(table.concat(row.pieces, ",")).toBe("paralysis,asthma,slickness,anorexia,weariness")
  end)
  -- The universal route (R8): darkshade outdoors on a ginseng stack, after the truelock pieces we give.
  -- Break-back: drop `universal` from rwGroupLock.DWC_SPEC: the blade gets the old reinforcement instead.
  it("outdoors on a ginseng stack, the core held: darkshade", function()
    reset("Dual Cutting", { "paralysis", "asthma", "slickness", "anorexia", "addiction", "nausea" }, { outdoors = true })
    rwdwcGroup_dispatch()
    expect(has(last(), "dsl Bob darkshade")).toBeTrue()
  end)
end)

describe("Runewarden group rounds: the engine is charged on the game's run line", function()
  -- Build rule 1: the maintainer holds the key. Break-back: charge in rwGroupLock.expect (on the send): the streaks rise
  -- with no run line and paralysis rests after four presses.
  it("held key: four presses with no run line charge nothing", function()
    reset("Dual Cutting", {})
    for _ = 1, 4 do rwdwcGroup_dispatch(); now = now + 0.43 end
    expect(#sent > 4).toBeTrue()
    expect(streak("paralysis")).toBe(0); expect(streak("asthma")).toBe(0)
    expect(ataxiaTemp.groupLock.resting.paralysis).toBeNil()
  end)
  -- Break-back: drop the rwGroupLock.ran call from clean-up/001: the run line charges nothing.
  it("the run line of the DSL charges both pieces once", function()
    reset("Dual Cutting", {})
    rwdwcGroup_dispatch()
    runLine("DSL BOB CURARE KALMIA")
    expect(streak("paralysis")).toBe(1); expect(streak("asthma")).toBe(1)
    runLine("DSL BOB CURARE KALMIA") -- the record is spent: a second line charges nothing
    expect(streak("paralysis")).toBe(1)
  end)
  -- Break-back: match the run line on "dsl bob" alone: the replaced round is charged.
  it("a replaced round charges nothing", function()
    reset("Dual Cutting", {})
    rwdwcGroup_dispatch()
    tAffs.asthma = true; now = now + 0.6 -- past the in-flight hold (007)
    rwdwcGroup_dispatch() -- replaces it: curare gecko
    runLine("DSL BOB CURARE KALMIA")
    expect(streak("paralysis")).toBe(0); expect(streak("asthma")).toBe(0)
    runLine("DSL BOB CURARE GECKO")
    expect(streak("paralysis")).toBe(1); expect(streak("slickness")).toBe(1)
  end)
  -- The review of wave B2, R2. Break-back: leave the record in place in rwGroupLock.expect for a round with no engine
  -- piece: the same DSL text then charges the older round's pieces.
  it("a round with no engine piece clears the record of the round it replaced", function()
    reset("Dual Cutting", {})
    rwdwcGroup_dispatch() -- engine: curare kalmia (paralysis, asthma)
    for _, a in ipairs({ "paralysis", "asthma", "slickness", "anorexia" }) do tAffs[a] = true end
    now = now + 0.6
    rwdwcGroup_dispatch() -- no engine pick: the old pair, the same text
    expect(last()).toBe("queue add free dsl Bob curare kalmia")
    runLine("DSL BOB CURARE KALMIA")
    expect(streak("paralysis")).toBe(0); expect(streak("asthma")).toBe(0)
  end)
  -- The review of wave B2, F1: under retardation the shim drops the first line of a press inside its 1.2 s gap.
  -- Break-back: drop the first-line check in 007 dispatch: the second press queues a second DSL.
  for _, spec in ipairs({ { "Dual Cutting", "queue add free dsl " }, { "Sword and Shield", "queue add free combination " } }) do
    it(spec[1] .. ": two presses 0.6 s apart under retardation queue ONE attack", function()
      reset(spec[1], {})
      realShim()
      ataxia.retardation, retardDropDetectionTimer = true, 1
      local press = spec[1] == "Dual Cutting" and rwdwcGroup_dispatch or rwsnbGroup_dispatch
      press(); now = now + 0.6; press()
      expect(count(spec[2])).toBe(1)
      local said = false
      for _, e in ipairs(echoes) do if has(e, "first line did not leave") then said = true end end
      expect(said).toBeTrue()
    end)
  end
  -- Break-back: drop the target check in rwGroupLock.ran: the old target's round charges the new target.
  it("a round that runs after a target change charges nothing", function()
    reset("Dual Cutting", {})
    rwdwcGroup_dispatch()
    target = "Ada"
    runLine("DSL BOB CURARE KALMIA")
    expect(streak("paralysis")).toBe(0)
  end)
  -- Break-back: drop `r.main, r.charges` from 008 choose: the COMBINATION's engine venom is never charged.
  it("Sword and Shield: the slice's engine venom is charged on its run line", function()
    reset("Sword and Shield", {})
    rwsnbGroup_dispatch()
    expect(has(table.concat(sent, "|"), "queue add free combination Bob slice kalmia smash mid")).toBeTrue()
    runLine("COMBINATION BOB SLICE KALMIA SMASH MID")
    expect(streak("asthma")).toBe(1); expect(streak("paralysis")).toBe(0)
  end)
end)

describe("Runewarden Sword and Shield sr on the engine", function()
  -- Break-back: drop the engine call in 008 venom(): the old list sends prefarar.
  it("the class blocker before the old list: vernalius against FITNESS", function()
    reset("Sword and Shield", { "paralysis", "asthma", "slickness", "anorexia", "prone", "clumsiness" }, { blocker = "weariness" })
    rwsnbGroup_dispatch()
    expect(has(table.concat(sent, "|"), "combination Bob slice vernalius smash high")).toBeTrue()
  end)
  -- Break-back: drop the exclude of the shield's affliction: the slice repeats asthma beside the DRIVE.
  it("the shield attack's affliction is excluded from the slice", function()
    reset("Sword and Shield", { "paralysis" })
    rwsnbGroup_dispatch()
    expect(has(table.concat(sent, "|"), "combination Bob slice gecko drive")).toBeTrue()
  end)
  it("every piece held and no blocker: the old list (prefarar)", function()
    reset("Sword and Shield", { "paralysis", "asthma", "slickness", "anorexia", "prone", "clumsiness" })
    rwsnbGroup_dispatch()
    expect(has(table.concat(sent, "|"), "combination Bob slice prefarar smash high")).toBeTrue()
  end)
end)

describe("Runewarden Two Handed sr on the engine", function()
  local function decide(group)
    rw2h.state = { mode = "impale", dmg = {}, group = group }
    ataxiaTemp.fractures = { skullfractures = 0, crackedribs = 0, wristfractures = 0, torntendons = 0 }
    lb.Bob = { hits = { head = 0, torso = 0, ["left arm"] = 0, ["right arm"] = 0, ["left leg"] = 0, ["right leg"] = 0 } }
    return rw2h.decide()
  end
  -- Break-back: drop the engine call in rw2h venom(): the group round envenoms euphorbia (the solo list's first).
  it("the group round envenoms the first missing truelock piece (kalmia), the solo round its own list", function()
    reset("Two Handed", {})
    local r = decide(true)
    expect(has(table.concat(r.parts, ";"), "envenom bastard55 with kalmia")).toBeTrue()
    expect(r.engineAff).toBe("asthma")
    r = decide(false)
    expect(has(table.concat(r.parts, ";"), "envenom bastard55 with euphorbia")).toBeTrue()
    expect(r.engineAff).toBeNil()
  end)
  it("gecko waits for asthma; no curare in the 2H table", function()
    reset("Two Handed", { "asthma" })
    expect(has(table.concat(decide(true).parts, ";"), "with gecko")).toBeTrue()
    reset("Two Handed", { "asthma", "slickness", "anorexia" })
    -- paralysis is missing, but the 2H gives none: the old list.
    expect(has(table.concat(decide(true).parts, ";"), "with euphorbia")).toBeTrue()
  end)
  -- Break-back: drop `not r.manual` in venom(): the q/a keys after an `sr` press take the engine's venom.
  it("the q/a manual keys keep the solo list after an sr press", function()
    reset("Two Handed", {})
    rw2h.state = { mode = "impale", dmg = {}, group = true }
    ataxiaTemp.fractures = { skullfractures = 0, crackedribs = 0, wristfractures = 0, torntendons = 0 }
    rw2h.manual("hh", "bastard")
    expect(has(last(), "envenom bastard55 with euphorbia")).toBeTrue()
  end)
  local function press2h(held)
    for _, a in ipairs(held or {}) do tAffs[a] = true end
    rw2h.state = { mode = "impale", dmg = {}, perceivedFor = "Bob", lastTarget = "Bob" }
    lb.Bob = { hits = {} }
    rw2h.dispatch("group")
  end
  -- Break-back: charge on the press in rw2h.dispatch: the held key charges asthma with no run line.
  it("alias delivery (the REAL shim): charged on the LVFREE run line, through the alias body", function()
    reset("Two Handed", {})
    realShim()
    press2h()
    expect(last()).toBe("queue addclearfull free lvfree")
    expect(has(raw[#raw], "envenom bastard55 with kalmia")).toBeTrue()
    expect(streak("asthma")).toBe(0)
    runLine("LVFREE")
    expect(streak("asthma")).toBe(1)
  end)
  -- The review of wave B2, F4. Break-back: decide by ataxia_roundMode() == "alias" again: the raw round is never charged.
  it("a round over 138 characters goes raw in alias mode, and is charged when the line left", function()
    reset("Two Handed", {})
    ataxia.settings.weapons.bastard = "bastard" .. ("5"):rep(40)
    realShim()
    press2h()
    expect(has(last(), "queue addclearfull free wield bastard")).toBeTrue()
    expect(streak("asthma")).toBe(1)
  end)
  -- The review of wave B2, F5. Break-back: drop `r.engineAff = nil` in the prone branch of decideGroup.
  it("an IMPALE round charges no piece: IMPALE delivers no venom (record 2077)", function()
    reset("Two Handed", {})
    realShim()
    press2h({ "prone" })
    expect(has(raw[#raw], "impale Bob")).toBeTrue()
    runLine("LVFREE")
    expect(streak("asthma")).toBe(0)
  end)
  it("raw delivery: charged when the line left", function()
    reset("Two Handed", {})
    ataxia_roundMode = function() return "raw" end
    rw2h.state = { mode = "impale", dmg = {}, perceivedFor = "Bob", lastTarget = "Bob" }
    lb.Bob = { hits = {} }
    rw2h.dispatch("group")
    expect(streak("asthma")).toBe(1)
  end)
end)

describe("Runewarden rounds: one queue entry (the round shim)", function()
  -- Break-back: take runewarden out of ROUND_DEFAULT_ALIAS (ataxia/003): the 2H chain goes out as it is, so only the
  -- wield is queued and the envenomed hit goes raw.
  it("a Two Handed round becomes one server alias", function()
    reset("Two Handed", {})
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    expect(ataxia_roundMode()).toBe("alias")
    local out = ataxia_roundDeliver("queue addclearfull free wield bastard55;wipe bastard55;envenom bastard55 with kalmia;overhand Bob speed;assess Bob")
    expect(out).toBe("queue addclearfull free lvfree")
    expect(raw[#raw]).toBe("setalias lvfree wield bastard55/wipe bastard55/envenom bastard55 with kalmia/overhand Bob speed/assess Bob")
    -- A group part (dwc_runie/007) is one command and passes unchanged.
    expect(ataxia_roundDeliver("queue add free dsl Bob curare kalmia")).toBe("queue add free dsl Bob curare kalmia")
  end)
end)

describe("Runewarden piece tables: only venoms we can count on", function()
  -- The review of wave B2, F7: no vial stock is known. Break-back: put scytherus back in any table.
  it("no table offers scytherus", function()
    reset("Dual Cutting", {})
    for _, spec in ipairs({ rwGroupLock.DWC_SPEC, rwGroupLock.SNB_SPEC, rwGroupLock.TWOHANDED_SPEC }) do
      expect(spec.universal.scytherus).toBeNil(); expect(spec.pieces.scytherus).toBeNil()
    end
  end)
end)

describe("Runewarden routes: the doc lists them", function()
  it("Kill routes (all) names every spec and the universal routes", function()
    local doc = read(".claude/classes/runewarden.md")
    local sec = assert(doc:match("## Kill routes %(all%)\r?\n(.-)\r?\n## "), "no Kill routes (all) section")
    for _, w in ipairs({ "Dual Cutting", "Two Handed", "Sword and Shield", "Dual Blunt", "darkshade", "voyria" }) do
      expect(has(sec, w)).toBeTrue()
    end
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error("test_rw_group_lock_2026_12_17.lua stopped early: " .. tostring(err)) end
