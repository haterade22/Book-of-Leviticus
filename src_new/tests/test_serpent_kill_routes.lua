--- test_serpent_kill_routes.lua -- the Serpent kill routes (wave B2, 2026-12-17) and classlead #406's SUGGEST line.
---
--- R7 of docs/plans/all-classes-adaptive.md: zz and vv take the route the room allows (outdoors darkshade first, then
--- the lock; anywhere else the lock), and the kill factor's first venom while the darkshade route is the closer one.
--- The pure module serpent/004 is the one tools/sim/serpent/serpent_sim.py loads. Whole rounds are built with the REAL
--- offence (serpent/002) on the REAL tracker (017, 007, 008). Classlead #406 (kb/raw/classleads/reports/406.txt): the
--- success line of SUGGEST will name the suggestion; both forms go through the REAL patterns of 002 and of the trigger
--- file. Every global the loaded files create or change is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

for _, k in ipairs({ "serpent", "serpentRoutes", "Algedonic", "lastImpulsed", "lastReboundingFlay",
  "lastImpatienceAttempt", "serpOffenseMode", "serpStrategy", "attackMode", "ekaneliaReady", "affTimers",
  "hSuggRequest", "hSuggActive", "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3",
  "targetBurningLevelV3", "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3",
  "passiveCooldownsV3", "negativeConfirmTimersV3", "curingTable" }) do
  _G[k] = nil
end
ataxia = { settings = { separator = "::" }, playersHere = { "Agathon", "Claes" }, afflictions = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
Algedonic = {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

local ROUTES = "src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/004_Serpent_Kill_Routes.lua"
for _, f in ipairs({
  "src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/023_Darkshade_Clock.lua",
  "src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/002_Serpent_Offense.lua",
  ROUTES,
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

local TL = dofile("src_new/tests/trigger_lib.lua")

-- The suggest trigger 002 registered, taken now (world() resets the mock).
local SUGGEST_GIVEN
for _, t in pairs(mock.active_triggers) do
  if t.pattern:find("concealing it deep within", 1, true) then SUGGEST_GIVEN = t end
end

local clock, sends, echoes = 100, {}, {}
-- wall: a lightwall in the room (ataxia.lightwall, the room flag): the darkshade clock's 22 s (ataxia/023). Without one,
-- outdoors by day darkshade takes 60 s and the round runs the lock (serpentRoutes.darkshadeMode, 2026-12-17).
local function world(details, wall)
  mock.reset()
  ataxia.lightwall = wall and true or false
  clock, sends, echoes = 100, {}, {}
  getEpoch = function() return clock end
  send = function(c) sends[#sends + 1] = c end
  raiseEvent = function() end
  target = "Agathon"
  isTargeted = function(n) return n == target end
  checkTargetLocks = function() end
  combatQueue = function() return "" end
  rTabSize = function(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
  ataxia_wantClumsiness = function() return false end
  getLockingAffliction = function() return "paralyse" end
  ataxiaNDB_getClass = function() return "Serpent" end
  ataxia_needLockBreak = function() return false end
  ataxia_needPreLockCure = function() return false end
  ataxia_canActive = function() return true end
  ataxia_echoOnChange = nil
  ataxiaEcho, zgui, cecho = function() end, nil, function() end
  Algedonic.Echo = function(m) echoes[#echoes + 1] = m end
  ataxiaTemp, tAffs, affTimers = { tarAffTimers = {} }, {}, {}
  tBals = { tree = true, focus = true, timers = {} }
  ataxia.afflictions = {}
  gmcp = { Char = { Vitals = { bal = "1", eq = "1" } } }
  if details then gmcp.Room = { Info = { details = details } } end
  Rebounding, Shielded, reboundHold, classDetect, tarClass = false, false, nil, nil, ""
  hypSeal2, snapped = nil, nil
  resetStatesV3()
  serpOffenseMode, serpStrategy = "lock", "lock"
  lastImpulsed, lastImpatienceAttempt, lastReboundingFlay = {}, 0, 0
  hSuggRequest, hSuggActive = "", ""
  -- No hypnosis chain: these rounds are about the venoms.
  serpent.config.hypnosisRider, serpent.config.killRoutes = false, true
  serpent.hypnosis.reset()
  serpent.cureTracking = { kelpCures = 0, ginsengCures = 0, bloodrootCures = 0, focusCures = 0, lastReset = 0, trackingWindow = 6 }
  local s = serpent.state
  s.attackInFlight, s.firstAttack, s.dispelSent = false, false, true
  s.impatienceDelivered, s.relapsePhase, s.stupidityImpulseSent, s.voyriaSent = false, false, false, false
  s.geckoStripAttempted, s.postGeckoLockdown, s.lastRebounding, s.groupPress = false, false, false, false
  s.camusDelivered = false
end
local OUT, IN = {}, { "indoors" }
local function round(mode)
  sends = {}
  serpent.state.attackInFlight = false
  if mode then serpOffenseMode = mode end
  serp_ekanelia_offense()
  return table.concat(sends, "\n")
end
local function has(s, needle) return s:find(needle, 1, true) ~= nil end
local function give(...) for _, a in ipairs({ ... }) do tarAffed(a) end end
local function echoed(part)
  for _, m in ipairs(echoes) do if has(m, part) then return true end end
  return false
end

local ok, err = pcall(function()

describe("serpent/004: the distances and the lead (pure)", function()
  local R = serpentRoutes
  local function v(held, outdoors, darkFor, wall)
    local h = {}
    for _, a in ipairs(held) do h[a] = true end
    return { held = h, outdoors = outdoors, darkFor = darkFor, lightwall = wall }
  end
  it("the lock: five venom pieces and impatience, rounds at LOCK_ROUND, then the EXECUTE", function()
    -- 4 venom pieces + weariness for the impulse = 5 -> 3 DSTABs, + 1 impulse round.
    expect(R.lockDistance(v({}, true))).toBe(4 * R.LOCK_ROUND + R.EXECUTE_AFTER)
    expect(R.lockDistance(v({ "paralysis", "asthma", "slickness", "anorexia", "impatience" }, true))).toBe(R.EXECUTE_AFTER)
    expect(R.lockDistance(v({ "paralysis", "asthma", "slickness", "anorexia", "weariness" }, true))).toBe(R.LOCK_ROUND + R.EXECUTE_AFTER)
  end)
  it("darkshade is a kill outdoors or with a lightwall; indoors with no wall and an unread room are none", function()
    local d, why = R.darkDistance(v({}, false))
    expect(d).toBeNil(); expect(why).toBe("indoors")
    d, why = R.darkDistance(v({}, nil))
    expect(d).toBeNil(); expect(why).toBe("the room is not read")
    -- The darkshade clock (ataxia/023): 60 s outdoors by day with no wall, 22 s with one, indoors too.
    expect(R.darkDistance(v({}, true))).toBe(R.ROUND + 60)
    expect(R.darkDistance(v({}, true, nil, true))).toBe(R.ROUND + 22)
    expect(R.darkDistance(v({}, false, nil, true))).toBe(R.ROUND + 22)
    expect(R.darkDistance(v({ "darkshade" }, true, 20))).toBe(40)
    expect(R.darkDistance(v({ "darkshade" }, true, 20, true))).toBe(2)
  end)
  it("the closest route: darkshade held 20 s with a lightwall beats an empty lock; 1 s does not; by day 20 s does not", function()
    expect((R.closest(v({ "darkshade" }, true, 20, true)))).toBe("darkshade")
    expect((R.closest(v({ "darkshade" }, true, 1, true)))).toBe("lock")
    expect((R.closest(v({ "darkshade" }, true, 20)))).toBe("lock")
    expect((R.closest(v({ "darkshade" }, false, 25)))).toBe("lock")
  end)
  it("the darkshade mode: with a lightwall (22 s) yes; outdoors by day with no wall (60 s) no; the setting moves it", function()
    expect((R.darkshadeMode(v({}, true, nil, true)))).toBeTrue()
    expect((R.darkshadeMode(v({}, false, nil, true)))).toBeTrue()
    local on, why = R.darkshadeMode(v({}, true))
    expect(on).toBeFalse()
    expect(has(why, "darkshade kills after 60 s here")).toBeTrue()
    expect((R.darkshadeMode(v({}, false)))).toBeFalse()
    expect((R.darkshadeMode(v({}, nil)))).toBeFalse()
    serpent.config.darkshadeKill = 26
    expect((R.darkshadeMode(v({}, true)))).toBeTrue()
    serpent.config.darkshadeKill = nil
  end)
  it("the lead: addiction, then nausea, then none; none with darkshade off (apply_darkshade puts it back)", function()
    expect(R.darkshadeLead(v({}, true))).toBeNil()
    expect((R.darkshadeLead(v({ "darkshade" }, true)))).toBe("vardrax")
    expect((R.darkshadeLead(v({ "darkshade", "addiction" }, true)))).toBe("euphorbia")
    expect(R.darkshadeLead(v({ "darkshade", "addiction", "nausea" }, true))).toBeNil()
  end)
  it("the lead is none under anorexia: she cannot eat, so a buffer protects nothing (review F1)", function()
    expect(R.darkshadeLead(v({ "darkshade", "anorexia" }, true))).toBeNil()
  end)
  it("with darkshade off the darkshade route is never the closer one (review F2: why the lead has no darkshade)", function()
    local worst = R.lockDistance(v({}, true))
    expect(worst < R.darkDistance(v({}, true))).toBeTrue()
    expect(worst < R.darkDistance(v({}, true, nil, true))).toBeTrue()
  end)
  it("the darkshade kill time is the darkshade clock's (ataxia/023), not a constant of this module", function()
    expect(R.DARKSHADE_KILL).toBeNil()
    expect(R.darkKill(v({}, true))).toBe(ataxiaDarkshade.KILL_SUN)
    expect(R.darkKill(v({}, true, nil, true))).toBe(ataxiaDarkshade.KILL_LIGHTWALL)
    expect(R.darkKill(v({}, false))).toBeNil()
    local saved = ataxiaDarkshade.KILL_SUN
    ataxiaDarkshade.KILL_SUN = 33
    expect(R.darkKill(v({}, true))).toBe(33)
    ataxiaDarkshade.KILL_SUN = saved
  end)
end)

describe("zz and vv take the route the room allows (serpent.pickRoute)", function()
  it("zz with a lightwall in the room: darkshade first", function()
    world(OUT, true)
    local r = round("lock")
    expect(has(r, "dstab Agathon darkshade")).toBeTrue()
    expect(serpOffenseMode).toBe("lock")          -- the key's mode is not changed, only this round's
  end)
  it("zz and vv outdoors by day with no lightwall: the lock (darkshade takes 60 s there, 2026-12-17)", function()
    world(OUT)
    local r = round("lock")
    expect(has(r, "darkshade")).toBeFalse()
    expect(has(r, "dstab Agathon curare")).toBeTrue()
    world(OUT)
    r = round("darkshade")
    expect(has(r, "darkshade")).toBeFalse()
    expect(has(r, "dstab Agathon curare")).toBeTrue()
  end)
  it("vv indoors with a lightwall: darkshade first (the wall runs the clock indoors too)", function()
    world(IN, true)
    expect(has(round("darkshade"), "dstab Agathon darkshade")).toBeTrue()
  end)
  it("zz indoors: the lock order, no darkshade", function()
    world(IN)
    local r = round("lock")
    expect(has(r, "dstab Agathon curare")).toBeTrue()
    expect(has(r, "darkshade")).toBeFalse()
  end)
  it("vv indoors: the lock order (darkshade kills only outdoors)", function()
    world(IN)
    local r = round("darkshade")
    expect(has(r, "darkshade")).toBeFalse()
    expect(has(r, "dstab Agathon curare")).toBeTrue()
  end)
  it("vv with the room not read: no darkshade route", function()
    world(nil)
    expect(has(round("darkshade"), "darkshade")).toBeFalse()
  end)
  it("vv with a lightwall outdoors: darkshade first, as before", function()
    world(OUT, true)
    expect(has(round("darkshade"), "dstab Agathon darkshade")).toBeTrue()
  end)
  it("srroutes off: each key its old mode", function()
    world(OUT); serpent.config.killRoutes = false
    expect(has(round("lock"), "darkshade")).toBeFalse()
    world(IN); serpent.config.killRoutes = false
    expect(has(round("darkshade"), "dstab Agathon darkshade")).toBeTrue()
  end)
  it("the route is said once over three rounds, and again when the room changes", function()
    world(OUT, true)
    -- ataxia_echoOnChange's contract (ataxia/003): fn runs when the text of a key differs from the last one.
    local last, calls = {}, {}
    ataxia_echoOnChange = function(key, text, fn)
      if key ~= "serpent:route" then return end
      calls[#calls + 1] = text
      if last[key] ~= text then last[key] = text; fn(text) end
    end
    local function said()
      local n = 0
      for _, m in ipairs(echoes) do if has(m, "Serpent route:") then n = n + 1 end end
      return n
    end
    for _ = 1, 3 do round("lock"); clock = clock + 2 end
    expect(#calls).toBe(3)
    expect(said()).toBe(1)
    expect(echoed("Serpent route: outdoors, lightwall: darkshade first")).toBeTrue()
    expect(echoed("[lock key]")).toBeTrue()
    gmcp.Room = { Info = { details = { "indoors" } } }
    round("lock")
    expect(said()).toBe(2)
  end)
  it("the other modes are untouched: the group press keeps its own order outdoors", function()
    world(OUT)
    local r = round("group")
    expect(has(r, "darkshade")).toBeFalse()
  end)
end)

describe("the kill factor's lead (serpent.applyRouteLead)", function()
  it("darkshade held 20 s with a lightwall, the lock far: addiction buffers it", function()
    world(OUT, true); give("darkshade"); affTimers.darkshade = clock - 20
    local r = round("lock")
    expect(has(r, "dstab Agathon vardrax")).toBeTrue()
  end)
  it("the lead does not replace the post-gecko lockdown: curare + slike go (review F1)", function()
    world(OUT, true); give("darkshade", "impatience", "paralysis", "asthma"); affTimers.darkshade = clock - 20
    serpent.state.postGeckoLockdown = true
    local r = round("lock")
    expect(has(r, "dstab Agathon curare slike")).toBeTrue()
    expect(has(r, "vardrax")).toBeFalse()
  end)
  it("the lead does not replace relapse_lock's venoms (review F1)", function()
    world(OUT, true); give("darkshade", "asthma", "weariness"); affTimers.darkshade = clock - 20
    serpent.state.impatienceDelivered = true
    lastImpatienceAttempt = clock
    serpent.state.stupidityImpulseSent = true   -- no relapse impulse this round: the round is a DSTAB
    local r = round("lock")
    expect(serpStrategy).toBe("relapse_lock")
    expect(has(r, "vardrax")).toBeFalse()
  end)
  it("no lead under anorexia (review F1)", function()
    world(OUT, true); give("darkshade", "anorexia"); affTimers.darkshade = clock - 20
    expect(has(round("lock"), "vardrax")).toBeFalse()
  end)
  it("darkshade held 1 s: the lock is closer, no buffer lead", function()
    world(OUT, true); give("darkshade"); affTimers.darkshade = clock - 1
    local r = round("lock")
    expect(has(r, "vardrax")).toBeFalse()
    expect(has(r, "dstab Agathon curare")).toBeTrue()
  end)
  it("indoors darkshade held 20 s: no lead (no kill there)", function()
    world(IN); give("darkshade"); affTimers.darkshade = clock - 20
    expect(has(round("darkshade"), "vardrax")).toBeFalse()
  end)
end)

describe("the darkshade mode (a lightwall): the truelock first, a recent ginseng eat (review F3)", function()
  it("truelock, no darkshade, outdoors zz: the voyria impulse, not darkshade", function()
    world(OUT, true); give("paralysis", "asthma", "slickness", "anorexia", "impatience")
    local r = round("lock")
    expect(serpStrategy).toBe("lock_reinforce")
    expect(has(r, "darkshade")).toBeFalse()
  end)
  it("truelock with an old ginseng count: still the lock's finish, not the ginseng pressure", function()
    world(OUT, true); give("paralysis", "asthma", "slickness", "anorexia", "impatience")
    serpent.state.voyriaSent = true
    serpent.cureTracking.ginsengCures, serpent.cureTracking.lastGinseng = 3, clock - 1
    round("lock")
    expect(serpStrategy).toBe("finish")
  end)
  it("the ginseng pressure needs an eat in the last 6 s", function()
    world(OUT, true); give("darkshade", "asthma")
    serpent.cureTracking.ginsengCures, serpent.cureTracking.lastGinseng = 1, clock - 2
    round("lock")
    expect(serpStrategy).toBe("ginseng_pressure")
    world(OUT, true); give("darkshade", "asthma")
    serpent.cureTracking.ginsengCures, serpent.cureTracking.lastGinseng = 1, clock - 10
    round("lock")
    expect(serpStrategy).toBe("lock")
  end)
  it("no ginseng pressure under anorexia: she cannot eat", function()
    world(OUT, true); give("darkshade", "anorexia")
    serpent.cureTracking.ginsengCures, serpent.cureTracking.lastGinseng = 1, clock - 2
    round("lock")
    expect(serpStrategy == "ginseng_pressure").toBeFalse()
  end)
  it("trackCure stamps the eat it counts", function()
    world(OUT, true); give("asthma")
    serpent.cureTracking.lastReset = clock
    serpent.trackCure("ginseng")
    expect(serpent.cureTracking.ginsengCures).toBe(1)
    expect(serpent.cureTracking.lastGinseng).toBe(clock)
  end)
end)

describe("srroutes", function()
  local function alias(arg)
    local fh = assert(io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/serpent/009_Kill_Routes.lua", "r"))
    local src = fh:read("*a"); fh:close()
    expect(src:find("regex: ^srroutes(?: (on|off|adapt on|adapt off|curare first|curare model|pair on|pair strict|pair off|darkshade \\d+|darkshade auto))?$", 1, true) ~= nil).toBeTrue()
    local out = {}
    cecho = function(m) out[#out + 1] = m end
    matches = { "srroutes", arg }
    assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))()
    return table.concat(out)
  end
  it("sets and shows the switch", function()
    world(OUT)
    expect(has(alias("off"), "OFF")).toBeTrue()
    expect(serpent.config.killRoutes).toBeFalse()
    expect(has(alias(nil), "OFF")).toBeTrue()
    expect(has(alias("on"), "ON")).toBeTrue()
    expect(serpent.config.killRoutes).toBeTrue()
  end)
  it("adapt on|off and darkshade <s> (board question ach-11); a value out of range is refused", function()
    world(OUT)
    expect(has(alias("adapt off"), "Adaptive class venom: <red>OFF")).toBeTrue()
    expect(serpent.config.adaptive).toBeFalse()
    expect(has(alias("adapt on"), "Adaptive class venom: <green>ON")).toBeTrue()
    expect(serpent.config.adaptive).toBeTrue()
    expect(has(alias("darkshade 30"), "after <yellow>30 s")).toBeTrue()
    expect(serpentRoutes.darkKill()).toBe(30)
    expect(has(alias("darkshade 2"), "give 5 to 120 seconds")).toBeTrue()
    expect(serpent.config.darkshadeKill).toBe(30)
    serpent.config.darkshadeKill = nil
    expect(serpentRoutes.darkKill()).toBe(60)   -- unset: the clock of this room (outdoors by day, no wall)
  end)
end)

describe("classlead #406: the SUGGEST line with and without the suggestion's name", function()
  -- Today's line: kb/raw/classleads/reports/406.txt quotes it ("You issue the suggestion, concealing it deep within
  -- TARGET's mind."); the coming line is the report's Solution #1, the developer's decision ("Solution 1").
  local OLD = "You issue the suggestion, concealing it deep within Agathon's mind."
  local NEW = "You issue the paranoia suggestion, concealing it deep within Agathon's mind."
  local function fire(line)
    matches = assert(TL.captures({ { pat = SUGGEST_GIVEN.pattern, type = 1 } }, line), "no match: " .. line)
    assert((loadstring or load)(SUGGEST_GIVEN.callback))()
  end
  it("002's pattern takes both forms, the target in matches[3]", function()
    assert(SUGGEST_GIVEN, "002's suggest trigger was not captured at load")
    local m = TL.captures({ { pat = SUGGEST_GIVEN.pattern, type = 1 } }, NEW)
    expect(m[2]).toBe("paranoia "); expect(m[3]).toBe("Agathon")
    m = TL.captures({ { pat = SUGGEST_GIVEN.pattern, type = 1 } }, OLD)
    expect(m[2]).toBe(""); expect(m[3]).toBe("Agathon")
  end)
  it("the trigger file has the same pattern", function()
    local fh = assert(io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/serpent/002_Suggest_Given.lua", "r"))
    local src = fh:read("*a"); fh:close()
    local pat = src:match("%- pattern: (%^You issue the [^\r\n]*)")
    expect(pat).toBe(serpent.SUGGEST_GIVEN_PATTERN)
    expect(TL.matches(pat, 1, NEW)).toBeTrue()
    expect(TL.matches(pat, 1, OLD)).toBeTrue()
  end)
  it("the new form records the named suggestion over what our round sent", function()
    world(OUT)
    serpent.hypnosis.suggestions = {}
    serpent.hypnosis.pendingSuggestion = "hypochondria"
    fire(NEW)
    expect(serpent.hypnosis.suggestions[1]).toBe("paranoia")
    expect(serpentsuggest).toBeTrue()
  end)
  it("the old form still records what our round sent", function()
    world(OUT)
    serpent.hypnosis.suggestions = {}
    serpent.hypnosis.pendingSuggestion = "hypochondria"
    fire(OLD)
    expect(serpent.hypnosis.suggestions[1]).toBe("hypochondria")
  end)
  it("a suggestion in another person's mind is not ours", function()
    world(OUT)
    serpent.hypnosis.suggestions = {}
    fire("You issue the paranoia suggestion, concealing it deep within Claes's mind.")
    expect(#serpent.hypnosis.suggestions).toBe(0)
  end)
end)

end)

-- Restore the shared Lua state.
table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
