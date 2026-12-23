--- test_dw_group_lock_2026_12_17.lua -- the Depthswalker `sr` on the group truelock engine (wave B3, 2026-12-17), and
--- the two solo fixes of the wave (each command its own queue entry; INTONE TOOROS only with no one else here).
--
-- The REAL scripts run: the engine (ataxia/012), the solo offense (depthswalker/015), the group round (016), the `sr`
-- alias and the queue-scanning trigger (clean-up/001) with its REAL pattern. The run line's format is captured
-- ("[System]: Running queued free command: G BODY", kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:28); no log of ours
-- has a Depthswalker reap's run line yet (live check 412). Each rule here was broken back (the class doc, "Group round
-- (`sr`)"). Every global this file changes is restored at the end, and the file passes alone.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()

local now = 5000
getEpoch = function() return now end
local sent, echoed = {}, {}
send = function(cmd) sent[#sent + 1] = cmd end
tempTimer = function() return 1 end
selectString, fg, resetFormat = function() end, function() end, function() end
function ataxiaEcho(t) echoed[#echoed + 1] = t end
leviEcho = function(_, t) echoed[#echoed + 1] = t end
table.contains = table.contains or function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

local TAFFS = {}
haveAff = function(a) return TAFFS[a] == true end
getAffProbabilityV3 = function(a) return TAFFS[a] and 1 or 0 end
affConfigV3 = nil
getLockStatusV3 = nil
getLockingAffliction = nil
ataxiaNDB_getClass, ataxiaNDB_getCitizenship, ataxia_isFriend = nil, nil, nil
reboundHold = nil
local BOOST = false
haveWord = function(w) return BOOST and w == "boost" end
ataxia_scythe = function() return "scythe9" end
depthswalkerQueue = function() return "" end
isTargeted = function(w) return type(w) == "string" and type(target) == "string" and w:lower() == target:lower() end
ataxia_assessFree = function() return false end
ataxia_contemplateFree = function() return false end
calculateDictate = function() end
ataxia_boxEcho = function() end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local function reset()
  sent, echoed = {}, {}
  now = now + 100
  target = "Bob"
  TAFFS = {}
  tAffs = {}
  pm, php, haveshadow = 100, 100, false
  BOOST = false
  reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay = nil, nil, nil
  envenomList = {}
  ataxiaTemp = {}
  tdeliverance = nil
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob", "Ada" }, vitals = {}, afflictions = {} }
  gmcp = { Char = { Vitals = { bal = "1", eq = "1" }, Status = { class = "Depthswalker" } } }
  combatQueue = function() return "" end
  ataxiaWhy = nil
  depthswalker, depthswalkerGroup, ataxiaGroupLock = nil, nil, nil
  dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua")
  dofile(LEVI .. "ataxia/class_things/008_Bisect_Threshold.lua")
  dofile(LEVI .. "levi_scripts/depthswalker/015_CC_Depthswalker.lua")
  dofile(LEVI .. "levi_scripts/depthswalker/016_DW_Group.lua")
  depthswalker.state.lastTarget = "Bob"
end

local function sr() sent = {}; body(A)() end
local function aff(...) for _, a in ipairs({ ... }) do TAFFS[a] = true end end
local function mainEntries()
  local out = {}
  for _, c in ipairs(sent) do
    local e = c:gsub("^queue addclearfull free ", ""):gsub("^queue add free ", "")
    if not (e:find("^wield ") or e:find("^wipe ") or e:find("^assess ") or e:find("^contemplate ")) then out[#out + 1] = e end
  end
  return table.concat(out, " | ")
end
-- The game's run line through the REAL clean-up/001 pattern and body.
local CU = T .. "clean-up/001_Queue_Scanning.lua"
local function ranLine(cmd)
  local text = "[System]: Running queued free command: " .. cmd
  local m = TL.captures(TL.patterns(CU), text)
  assert(m, "clean-up/001 does not take: " .. text)
  line, matches = text, m
  queue_Scan = queue_Scan or function() end
  body(CU)()
end
local function streak(a) local s = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[a]; return s and s.n or 0 end

-- A reading of Bob that a CULL trusts (under 8 s) and that the ASSESS rider renews (over 4 s).
local function assessedOld(h)
  ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = h, "Bob", getEpoch() - 5
end

describe("dw group lock: the engine's picks on the reap's two slots", function()
  it("a fresh target: the impatience step (depression) and the first venom curare may ride with: kalmia", function()
    reset()
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with depression | chrono assert | shadow reap Bob kalmia")
    expect(envenomList[1]).toBe("kalmia")
  end)

  it("IMPATIENCE_SETUP off: the damage instill and the engine's first venom, curare", function()
    reset()
    depthswalkerGroup.IMPATIENCE_SETUP = false
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob curare")
  end)

  it("curare never rides a depression instill (record 2384), whatever the engine's first venom is", function()
    reset()
    local plan = { prefer = "lock", picks = {
      { aff = "impatience", entry = depthswalkerGroup.SPEC.pieces.impatience, covers = {} },
      { aff = "paralysis", entry = depthswalkerGroup.SPEC.pieces.paralysis, covers = { "paralysis" } },
      { aff = "slickness", entry = depthswalkerGroup.SPEC.pieces.slickness, covers = { "slickness" } } } }
    local a = depthswalkerGroup.assign(plan, { has = function() return false end })
    expect(a.instill).toBe("depression")
    expect(a.venom).toBe("gecko")
    expect(a.notes[1]:find("record 2384", 1, true) ~= nil).toBeTrue()
  end)

  it("PARALYSIS_FIRST on: a round whose first venom is curare keeps the damage instill", function()
    reset()
    depthswalkerGroup.PARALYSIS_FIRST = true
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob curare")
  end)

  it("hypochondria on: no depression step (its impatience follows); impatience on: none either", function()
    reset()
    aff("hypochondria")
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob curare")
    reset()
    aff("impatience")
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob curare")
  end)

  it("the venom order is the engine's: paralysis, asthma, slickness, anorexia (no prefarar: no piece)", function()
    reset()
    aff("impatience")
    local seq = {}
    for _, add in ipairs({ "paralysis", "asthma", "slickness" }) do
      sr()
      seq[#seq + 1] = mainEntries():match("shadow reap Bob (%a+)$")
      aff(add)
    end
    sr()
    seq[#seq + 1] = mainEntries():match("shadow reap Bob (%a+)$")
    expect(table.concat(seq, ",")).toBe("curare,kalmia,gecko,slike")
  end)

  it("every piece held and no blocker: the engine says damage, and the round before the engine goes (prefarar)", function()
    reset()
    aff("impatience", "paralysis", "asthma", "slickness", "anorexia")
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob prefarar")
  end)

  it("the class blocker after the pieces: vernalius against weariness", function()
    reset()
    getLockingAffliction = function() return "weariness" end
    aff("impatience", "paralysis", "asthma", "slickness", "anorexia")
    sr()
    getLockingAffliction = nil
    expect(mainEntries():match("shadow reap Bob (%a+)$")).toBe("vernalius")
  end)

  it("an engine that fails: the round before the engine, with the reason in the decision log", function()
    reset()
    ataxiaGroupLock.pick = function() error("boom") end
    local skips = {}
    ataxiaWhy = {
      live = function() return true end, on = function() return true end, open = function() end,
      state = function() return { stack = { "pvp" }, frames = { pvp = {} } } end,
      hold = function() end, pick = function() end,
      skip = function(_, f, ...) skips[#skips + 1] = string.format(f, ...) end,
    }
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow reap Bob curare")
    local found = false
    for _, s in ipairs(skips) do if s:find("engine failed", 1, true) then found = true end end
    expect(found).toBeTrue()
  end)

  it("the leach conversion loop never takes the venom of an engine piece; with every piece held it still loops", function()
    reset()
    aff("impatience", "clumsiness", "healthleech", "parasite")
    BOOST = true
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with leach | chrono assert | shadow reap Bob curare")
    reset()
    aff("impatience", "paralysis", "asthma", "slickness", "anorexia", "clumsiness", "healthleech", "parasite")
    BOOST = true
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with leach | chrono loop boost | shadow reap Bob")
  end)

  it("the cull takes the engine's venom (degeneration allows curare) and the kills stay first", function()
    reset()
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 30, "Bob", now
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow cull Bob curare")
    reset()
    aff("paralysis")
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 30, "Bob", now
    sr()
    expect(mainEntries()).toBe("shadow instill scythe with degeneration | chrono assert | shadow cull Bob kalmia")
  end)
end)

describe("dw group lock: the charge is on the game's run line", function()
  it("a sent round charges nothing; its run line (the REAL clean-up/001) charges its pieces", function()
    reset()
    sr()
    expect(streak("asthma")).toBe(0)
    ranLine("SHADOW REAP BOB KALMIA")
    expect(streak("asthma")).toBe(1)
    expect(ataxiaTemp.dwGroupPending).toBeNil()
  end)

  it("a held key: presses 0.43 s apart with no run line leave every counter at 0", function()
    reset()
    for _ = 1, 10 do
      sr()
      now = now + 0.43
    end
    expect(#sent > 0).toBeTrue()
    for _, a in ipairs({ "paralysis", "asthma", "slickness", "anorexia", "hypochondria" }) do
      expect(streak(a)).toBe(0)
    end
    expect(ataxiaTemp.groupLock.resting.asthma).toBeNil()
  end)

  it("a replaced round charges nothing: the run line of the older reap does not match the newer record", function()
    reset()
    sr()                          -- depression + kalmia
    aff("asthma")
    sr()                          -- depression + gecko replaces it
    ranLine("SHADOW REAP BOB KALMIA")
    expect(streak("asthma")).toBe(0)
    expect(streak("slickness")).toBe(0)
    ranLine("SHADOW REAP BOB GECKO")
    expect(streak("slickness")).toBe(1)
  end)

  it("a round that ran after a target switch charges nothing", function()
    reset()
    sr()
    target = "Ada"
    ranLine("SHADOW REAP BOB KALMIA")
    expect(streak("asthma")).toBe(0)
  end)

  it("the depression step charges the rung it gives on every reap (F5): depression, then nausea, then hypochondria", function()
    reset()
    sr()
    expect(table.concat(ataxiaTemp.dwGroupPending.charges, ",")).toBe("depression,asthma")
    reset()
    aff("depression")
    sr()
    expect(table.concat(ataxiaTemp.dwGroupPending.charges, ",")).toBe("nausea,asthma")
    reset()
    aff("depression", "nausea")
    sr()
    expect(table.concat(ataxiaTemp.dwGroupPending.charges, ",")).toBe("hypochondria,asthma")
  end)

  it("a depression instill that never lands rests after four runs, with the echo, and the step waits", function()
    reset()
    for _ = 1, 4 do
      sr()
      ranLine("SHADOW REAP BOB KALMIA")
      now = now + 2.5
    end
    expect(ataxiaTemp.groupLock.resting.depression ~= nil).toBeTrue()
    local said = false
    for _, e in ipairs(echoed) do if e:find("depression went out 4 times", 1, true) then said = true end end
    expect(said).toBeTrue()
    sr()
    expect(mainEntries():find("with depression", 1, true)).toBeNil()
  end)

  it("the cull's run line charges its venom's piece", function()
    reset()
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 30, "Bob", now
    sr()
    ranLine("SHADOW CULL BOB CURARE")
    expect(streak("paralysis")).toBe(1)
  end)

  it("a dictate or a strike round expects no charge", function()
    reset()
    aff("shield")
    sr()
    expect(ataxiaTemp.dwGroupPending).toBeNil()
  end)
end)

describe("dw group lock: the engine's tables", function()
  it("CLASS_GIVES Depthswalker lists impatience as slow (hypochondria), like the Blademaster's", function()
    reset()
    local row = ataxiaGroupLock.CLASS_GIVES.Depthswalker
    local hasImp = false
    for _, a in ipairs(row.pieces) do if a == "impatience" then hasImp = true end end
    expect(hasImp).toBeTrue()
    expect(type(row.slow) == "table" and row.slow.impatience ~= nil).toBeTrue()
  end)

  it("every venom of the spec gives the affliction venom_to_aff says, and none is a no-weapon venom", function()
    reset()
    assert(pcall(dofile, LEVI .. "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua"))
    for _, tbl in ipairs({ depthswalkerGroup.SPEC.pieces, depthswalkerGroup.SPEC.universal }) do
      for a, e in pairs(tbl) do
        if e.slot ~= "instill" then
          expect(venom_to_aff(e.cmd)).toBe(a)
          expect(ataxiaGroupLock.NO_WEAPON[e.cmd]).toBeNil()
        end
      end
    end
  end)
end)

describe("dw solo: the queue plan (the review of wave B3, F1-F3, F7: the REAL depthswalkerQueue of ataxia/003)", function()
  local mock = require("mock_mudlet")
  -- keep: the next press of a held key (no reset, the state of the press before stays).
  local function solo(setup, keep)
    if not keep then
      reset()
      ataxia.settings.use = { parry = true }
      ataxia.parry = "auto"
      ataxia.parrying = { shouldparry = "head", limb = "torso" }   -- a parry change is pending
      ataxiaTables = { depthswalker = { wordBal = true } }
      affed = function() return false end
      selfLimbDamage = { config = { parryMode = "adaptive" } }
      dofile(LEVI .. "ataxia/self_limb_tracking/003_Parrying.lua")
      dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
      ataxia_assessFree = function() return true end
      ataxia_contemplateFree = function() return true end
    end
    if setup then setup() end
    mock.reset()
    send = mock.send
    depthswalker.dispatch()
    local out = {}
    for _, c in ipairs(mock.sent_commands) do out[#out + 1] = c end
    send = function(cmd) sent[#sent + 1] = cmd end
    return out
  end
  local function entries(s)
    local out = {}
    for _, c in ipairs(s) do
      local e = c:match("^queue addclear free (.+)$") or c:match("^queue add free (.+)$")
      if e then out[#out + 1] = e end
    end
    return out
  end
  local function idx(list, prefix) for i, e in ipairs(list) do if e:find(prefix, 1, true) == 1 then return i end end return nil end

  it("the worst case (parry change, cull alone with tooros, riders due, attune every round) is 7 entries, under HELP 4.6.1's ten", function()
    local s = solo(function() assessedOld(30); ataxia.playersHere = { "Bob" } end)
    local e = entries(s)
    expect(#e).toBe(7)
    expect(idx(e, "intone tooros") ~= nil).toBeTrue()
    expect(idx(e, "shadow cull Bob") ~= nil).toBeTrue()
    for _, x in ipairs(e) do
      if x == "wield shield scythe" or x == "wipe scythe" or x == "stand" or x:find("^parry") then error("queued: " .. x) end
    end
  end)

  it("prone: the stand is queued first and the riders wait a round (6 entries)", function()
    local s = solo(function() assessedOld(30); ataxia.playersHere = { "Bob" }; ataxia.afflictions.prone = true end)
    local e = entries(s)
    expect(e[1]).toBe("stand")
    expect(#e).toBe(6)
    expect(idx(e, "assess")).toBeNil()
  end)

  it("the parry rides the raw wields line", function()
    local s = solo()
    local found = false
    for _, c in ipairs(s) do if c == "parry head" then found = true end end
    expect(found).toBeTrue()
  end)

  it("the riders go BEFORE the main action (F2), and the reap is its own entry", function()
    local e = entries(solo())
    expect(idx(e, "assess Bob") < idx(e, "shadow reap Bob")).toBeTrue()
    expect(idx(e, "contemplate Bob") < idx(e, "shadow instill")).toBeTrue()
  end)

  it("a held key: every press carries the riders until a reading of this target comes; then none for 4 s", function()
    local carried = 0
    for i = 1, 5 do
      local e = entries(solo(function() end, i > 1))
      if idx(e, "assess Bob") and idx(e, "contemplate Bob") then carried = carried + 1 end
      now = now + 0.43
    end
    expect(carried).toBe(5)
    local e = entries(solo(function()
      ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 80, "Bob", now
      ataxiaTemp.manaReading = { who = "bob", pct = 80, at = now }
    end, true))
    expect(idx(e, "assess")).toBeNil()
    expect(idx(e, "contemplate")).toBeNil()
    now = now + 4.1
    e = entries(solo(function() end, true))
    expect(idx(e, "assess Bob") ~= nil).toBeTrue()
  end)

  it("dwattune on (Gattan'lier): the attune stays before the instill, believed on the reap", function()
    local e = entries(solo())
    expect(idx(e, "shadow attune Bob") < idx(e, "shadow instill")).toBeTrue()
    expect(depthswalker.state.attuneAfter).toBeFalse()
  end)

  it("dwattune off: a due attune goes AFTER the reap (F3) and is believed on its own run line, not the reap's", function()
    local e = entries(solo(function() depthswalker.config.attuneEvery = false end))
    expect(idx(e, "shadow attune Bob") > idx(e, "shadow reap Bob")).toBeTrue()
    depthswalker.onReapLanded()
    expect(depthswalker.state.attunedTo).toBeNil()
    ranLine("SHADOW ATTUNE BOB TO DEGENERATION")   -- the REAL clean-up/001
    expect(depthswalker.state.attunedTo).toBe("degeneration")
  end)

  it("the cull sends INTONE TOOROS only when no one but the target is here (record 2455)", function()
    reset()
    assessedOld(30)
    local atk = depthswalker.buildAttack()
    expect(atk:find("tooros", 1, true)).toBeNil()
    ataxia.playersHere = { "Bob" }
    atk = depthswalker.buildAttack()
    expect(atk:find("intone tooros", 1, true) ~= nil).toBeTrue()
    ataxia.playersHere = {}
    atk = depthswalker.buildAttack()
    expect(atk:find("tooros", 1, true)).toBeNil()
  end)
end)

end)

-- Restore every global this file changed or made, also after an early failure.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do
  if _G[k] ~= v then _G[k] = v end
end
table.contains = tableContains
if not fileOk then error("test_dw_group_lock_2026_12_17.lua stopped early: " .. tostring(fileErr)) end
