--- test_class_freshness.lua -- a stored class ages; a class seen tonight wins (the Antoninus spar, 2026-12-17)
--
-- The spar (kb/raw/logs/ours/2026-12-17_161653_Antoninus.log, v4.7.733): the NDB held Antoninus as a Runewarden from
-- November. The target change switched to `knights`; his HONOURS ("He is a member of the Dragon class.") and the API
-- answer then wrote Dragon into the NDB, and the curing set stayed `knights` for the whole fight, through his keening.
--
-- The REAL engine (class_detect/001), NDB API (003) and the REAL bodies and patterns of the HONOURS class trigger
-- (additional_information_ndb/007) and the Dragonheal trigger (passive_active/005) run here. Every global this file
-- changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableSave, tableLoad, ioExists = table.save, table.load, io.exists

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local HONOURS_TRIG = TRIG .. "additional_information_ndb/007_Player_Class.lua"
local KEEN_TRIG = TRIG .. "passive_active/005_Dragonheal.lua"
local HONOURS = "He is a member of the Dragon class."
local KEEN = "Antoninus lets out a great keening, casting the impurities from his form."
local DAY = 24 * 3600

local now, events, asked, decisions, downloads

local function fresh()
  mock.reset()
  now = 1000 * DAY
  events, asked, decisions, downloads = {}, {}, {}, {}
  ataxia_decision = function(system, action, why) decisions[#decisions + 1] = { system = system, action = action, why = why } end
  downloadFile = function(path, url) downloads[#downloads + 1] = { path = path, url = url } end
  getMudletHomeDir = function() return "/home" end
  ataxia = { settings = { separator = ";" }, channels = {} }
  ataxiaTemp = {}
  classDetect = nil
  ataxiaNDB = { players = {} }
  cecho, ataxiaEcho = function() end, function() end
  getEpoch = function() return now end
  raiseEvent = function(name, ...) events[#events + 1] = { name = name, args = { ... } } end
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() end
  table.save, table.load = function() end, function() end
  io.exists = function() return false end
  dofile(LEVI .. "ataxia/ataxia_ndb/003_ataxiaNDB_API.lua")
  dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")
  ataxia_switchCuringsetSend = function(name) send("curingset switch " .. name, false) end
  ataxia_bashProfileActive = function() return false end
  classDetect.config.echoSwitches = false
  classDetect.config.apiLookupEnabled = true
  classDetect.apiLookup = function(n) asked[#asked + 1] = n end
  target = "Antoninus"
  -- The November record: a Runewarden, no stamp (every record stored before this change).
  ataxiaNDB.players.Antoninus = { name = "Antoninus", class = "Runewarden" }
end

-- Run a trigger file's body as Mudlet would for `ln`: the real pattern must match, its captures are `matches`.
local function fire(path, ln, extra)
  local caps = TL.captures(TL.patterns(path), ln)
  assert(caps, "the pattern of " .. path .. " does not match: " .. ln)
  local fh = assert(io.open(path, "r"))
  local body = fh:read("*a"):match("%]%]%-%-\r?\n(.*)$")
  fh:close()
  local stubs = {
    matches = caps, line = ln,
    selectString = function() end, fg = function() end, resetFormat = function() end,
    isTargeted = function(n) return type(target) == "string" and n:lower() == target:lower() end,
    haveAff = function() return false end,
    onClassCureV3 = function() end, startPassiveCooldownV3 = function() end,
    targetIshere = false,
  }
  for k, v in pairs(extra or {}) do stubs[k] = v end
  local saved = {}
  for k, v in pairs(stubs) do saved[k] = _G[k]; _G[k] = v end
  local ok, err = pcall(assert((loadstring or load)(body)))
  for k in pairs(stubs) do _G[k] = saved[k] end
  if not ok then error(err) end
end

local function onTarget()
  classDetect.onTargetChanged()
end

local function observed()
  for _, e in ipairs(events) do
    if e.name == "player class observed" then return e.args end
  end
  return nil
end

local ok, err = pcall(function()

describe("the spar: a Runewarden stored in November, a Dragon tonight", function()
  it("the target change takes the stored class as a guess and asks the API at once", function()
    fresh()
    onTarget()
    expect(classDetect.state.currentCuringset).toBe("knights")
    expect(asked[1]).toBe("Antoninus")
  end)

  it("his HONOURS class line moves the set and the NDB at once, with a stamp", function()
    fresh()
    onTarget()
    now = now + 2
    ataxiaNDB._honoursPerson = "Antoninus"
    fire(HONOURS_TRIG, HONOURS)
    ataxiaNDB._honoursPerson = nil
    local rec = ataxiaNDB.players.Antoninus
    expect(rec.class).toBe("Dragon")
    expect(rec.classAt).toBe(now)
    expect(rec.classHow).toBe("line")
    -- No dragon set is among the sets we keep (validCuringsets, the game's cap of 22): a Dragon is fought on normal.
    expect(classDetect.state.currentCuringset).toBe("normal")
    expect(classDetect.state.attackerClass).toBe("Dragon")
    expect(observed()[2]).toBe("Dragon")
  end)

  it("the HONOURS capture still says the change once, at its closing prompt (002)", function()
    fresh()
    local said = {}
    cecho = function(s) said[#said + 1] = s end
    ataxiaNDB._honoursPerson = "Antoninus"
    fire(HONOURS_TRIG, HONOURS)
    -- LOW 5 of the review: the class before the capture is session state, not on the saved ataxiaNDB.
    expect(ataxiaNDB._classBefore).toBeNil()
    expect(ataxiaTemp.ndbClassBefore).toBe("Runewarden")
    local fh = assert(io.open(TRIG .. "additional_information_ndb/002_Close_Capturing.lua"))
    local body = fh:read("*a"):match("%]%]%-%-\r?\n(.*)$")
    fh:close()
    local savedDisable = disableTrigger
    disableTrigger = function() end
    getNDBCity = "Mhaldor"
    local ok2, e2 = pcall(assert((loadstring or load)(body)))
    disableTrigger = savedDisable
    if not ok2 then error(e2) end
    local all = table.concat(said, "")
    expect(all:find("Updated class to Dragon (was Runewarden).", 1, true) ~= nil).toBeTrue()
    expect(ataxiaNDB._classBefore).toBeNil()
    expect(ataxiaTemp.ndbClassBefore).toBeNil()
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
  end)

  it("his keening proves a Dragon over the stored Runewarden", function()
    fresh()
    onTarget()
    now = now + 2
    fire(KEEN_TRIG, KEEN)
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
    expect(classDetect.state.currentCuringset).toBe("normal")
  end)

  it("a keening from someone who is neither our target nor known to the NDB writes nothing", function()
    fresh()
    fire(KEEN_TRIG, "Somebeast lets out a great keening, casting the impurities from its form.")
    expect(ataxiaNDB.players.Somebeast).toBeNil()
  end)
end)

describe("a stored class ages", function()
  it("a class stamped today is a fact: no API question", function()
    fresh()
    ataxiaNDB.players.Antoninus.classAt, ataxiaNDB.players.Antoninus.classHow = now - 3600, "line"
    onTarget()
    expect(#asked).toBe(0)
    expect(classDetect.state.currentCuringset).toBe("knights")
  end)

  it("a class stamped two days ago is a guess: used, and the API is asked", function()
    fresh()
    ataxiaNDB.players.Antoninus.classAt = now - 2 * DAY
    onTarget()
    expect(asked[1]).toBe("Antoninus")
    expect(classDetect.state.currentCuringset).toBe("knights")
  end)

  it("the API's answer replaces a guess and moves the set", function()
    fresh()
    onTarget()
    now = now + 1
    classDetect.observeClass("Antoninus", "Dragon", "api")
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
    expect(ataxiaNDB.players.Antoninus.classHow).toBe("api")
    expect(classDetect.state.currentCuringset).toBe("normal")
  end)

  it("an answer that comes inside the 500 ms switch delay still moves the set (a correction is not flapping)", function()
    fresh()
    onTarget()
    expect(classDetect.state.currentCuringset).toBe("knights")
    now = now + 0.2
    classDetect.observeClass("Antoninus", "Dragon", "api")
    expect(classDetect.state.currentCuringset).toBe("normal")
  end)

  it("the API's answer never overwrites a game line of today", function()
    fresh()
    ataxiaNDB.players.Antoninus.class = "Dragon"
    ataxiaNDB.players.Antoninus.classAt, ataxiaNDB.players.Antoninus.classHow = now - 60, "line"
    classDetect.observeClass("Antoninus", "Runewarden", "api")
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
  end)

  it("every hit of a class line stamps the class again", function()
    fresh()
    line = "Antoninus mauls you viciously with his claws."
    classDetect.setAttackerClass("Antoninus", "Dragon")
    expect(ataxiaNDB.players.Antoninus.classAt).toBe(now)
    now = now + 5
    classDetect.setAttackerClass("Antoninus", "Dragon")
    expect(ataxiaNDB.players.Antoninus.classAt).toBe(now)
  end)
end)

describe("who we face decides the set, not who we saw", function()
  it("an HONOURS of our target while someone else hits us changes the NDB, not the set", function()
    fresh()
    classDetect.validCuringsets.magi = true
    classDetect.curingsetMap.Magi = "magi"
    line = "Agathon quickly pricks you with his dirk."
    classDetect.setAttackerClass("Agathon", "Serpent")
    expect(classDetect.state.currentCuringset).toBe("serpent")
    ataxiaNDB._honoursPerson = "Antoninus"
    fire(HONOURS_TRIG, HONOURS)
    ataxiaNDB._honoursPerson = nil
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
    expect(classDetect.state.currentCuringset).toBe("serpent")
  end)

  it("a new class for the man hitting us moves the set and his hit record", function()
    fresh()
    line = "Antoninus quickly pricks you with his dirk."
    classDetect.setAttackerClass("Antoninus", "Serpent")
    expect(classDetect.state.currentCuringset).toBe("serpent")
    now = now + 1
    classDetect.observeClass("Antoninus", "Dragon", "his keening")
    expect(classDetect.facingClass()).toBe("Dragon")
    expect(classDetect.state.currentCuringset).toBe("normal")
  end)

  it("an HONOURS the NDB did not ask for is not read (no person to file it under)", function()
    fresh()
    ataxiaNDB._honoursPerson = nil
    fire(HONOURS_TRIG, HONOURS)
    expect(ataxiaNDB.players.Antoninus.class).toBe("Runewarden")
  end)
end)

describe("the NDB's own API answer (006)", function()
  local function api(class)
    dofile(LEVI .. "ataxia/ataxia_ndb/006_ataxiaNDB_Success.lua")
    local path = os.tmpname() .. "_ataxiaNDB_Antoninus.json"
    local f = assert(io.open(path, "w")); f:write("{}\n"); f:close()
    local savedYajl = yajl
    yajl = { to_value = function() return { name = "Antoninus", city = "mhaldor", class = class,
      house = "none", level = "118", xp_rank = "106", player_kills = "5708" } end }
    local ok2, e2 = pcall(ataxiaNDB_Success, nil, path)
    yajl = savedYajl
    os.remove(path)
    if not ok2 then error(e2) end
    return ataxiaNDB.players.Antoninus
  end

  it("replaces a guess, stamps it, and moves the set of our target", function()
    fresh()
    onTarget()
    now = now + 1
    local rec = api("red dragon")
    expect(rec.class).toBe("Dragon")
    expect(rec.classHow).toBe("api")
    expect(classDetect.state.currentCuringset).toBe("normal")
  end)

  it("keeps a class that a game line gave today", function()
    fresh()
    ataxiaNDB.players.Antoninus = { name = "Antoninus", class = "Dragon", classAt = now - 60, classHow = "line" }
    local rec = api("runewarden")
    expect(rec.class).toBe("Dragon")
    expect(rec.classAt).toBe(now - 60)
  end)
end)

describe("the HONOURS alias", function()
  it("also catches HONOURS typed in capitals, so its class line is read (the shipped regex)", function()
    local fh = assert(io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/182_Honours_Person.lua"))
    local regex = fh:read("*a"):match("\nregex: ([^\r\n]+)")
    fh:close()
    local pats = { { pat = regex, type = 1 } }
    expect(TL.anyMatches(pats, "HONOURS Antoninus")).toBeTrue()
    expect(TL.anyMatches(pats, "honours antoninus")).toBeTrue()
    expect(TL.anyMatches(pats, "honours")).toBeFalse()
  end)
end)

-- Review of f994aa15e (docs/reviews/rca-class-freshness-2026-12-17.md), HIGH 1: HONOURS and the API never name a
-- Monk's spec ("He is a member of the Monk class."), so a parent class never replaces its spec.
describe("a spec is never replaced by its parent class", function()
  it("route (a): a stale stored Shikudo, then the API's Monk: Shikudo stays, its stamp unchanged; the set stays shikudo", function()
    fresh()
    target = "Agathon"
    ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now - 3 * DAY, classHow = "line" }
    onTarget()
    expect(classDetect.state.currentCuringset).toBe("shikudo")
    now = now + 1
    classDetect.observeClass("Agathon", "Monk", "api")
    expect(ataxiaNDB.players.Agathon.class).toBe("Shikudo")
    expect(ataxiaNDB.players.Agathon.classAt).toBe(now - 1 - 3 * DAY)
    expect(classDetect.state.currentCuringset).toBe("shikudo")
    expect(classDetect.state.attackerClass).toBe("Shikudo")
    expect(observed()).toBeNil()
  end)

  it("route (b): an HONOURS of the Shikudo hitting us mid-fight keeps Shikudo and the shikudo set", function()
    fresh()
    target = "Agathon"
    line = "Agathon whips a staff at the side of your neck."   -- test_facing_class.lua's Shikudo hit
    classDetect.setAttackerClass("Agathon", "Shikudo")
    expect(classDetect.state.currentCuringset).toBe("shikudo")
    now = now + 3
    ataxiaNDB._honoursPerson = "Agathon"
    fire(HONOURS_TRIG, "He is a member of the Monk class.")
    ataxiaNDB._honoursPerson = nil
    expect(ataxiaNDB.players.Agathon.class).toBe("Shikudo")
    expect(classDetect.state.currentCuringset).toBe("shikudo")
    expect(classDetect.facingClass()).toBe("Shikudo")
    expect(classDetect.state.attackerClass).toBe("Shikudo")
  end)

  it("the stored rule alone: a Shikudo who is not our target and not in the fight stays a Shikudo under the API's Monk", function()
    fresh()
    ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now - 3 * DAY, classHow = "line" }
    classDetect.observeClass("Agathon", "Monk", "api")
    expect(ataxiaNDB.players.Agathon.class).toBe("Shikudo")
    expect(ataxiaNDB.players.Agathon.classAt).toBe(now - 3 * DAY)
  end)

  it("N1: a 2-day-old Shikudo under the API's Monk is kept and its stamp does not move", function()
    fresh()
    ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now - 2 * DAY, classHow = "line" }
    classDetect.observeClass("Agathon", "Monk", "api")
    expect(ataxiaNDB.players.Agathon.class).toBe("Shikudo")
    expect(ataxiaNDB.players.Agathon.classAt).toBe(now - 2 * DAY)
  end)

  it("N1: a 30-day-old Shikudo under the API's Monk passes as a Monk guess (he may be a Tekura now)", function()
    fresh()
    ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now - 30 * DAY, classHow = "line" }
    classDetect.observeClass("Agathon", "Monk", "api")
    expect(ataxiaNDB.players.Agathon.class).toBe("Monk")
    expect(ataxiaNDB.players.Agathon.classAt).toBe(now)
  end)

  it("N1: repeated Monk answers never make a spec fresh: after 8 days of them it is a Monk", function()
    fresh()
    ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now, classHow = "line" }
    for _ = 1, 8 do
      now = now + DAY
      classDetect.observeClass("Agathon", "Monk", "api")
    end
    expect(ataxiaNDB.players.Agathon.class).toBe("Monk")
  end)

  it("A0: a 30-day-old Shikudo, a target change right after login (the real playerHitRecent), API Monk: a Monk guess", function()
    fresh()
    local savedHit = ataxia_playerHitRecent
    dofile(LEVI .. "ataxia/deffing/008_PvE_Defences.lua")
    local hitFn = ataxia_playerHitRecent
    ataxia_playerHitRecent = savedHit
    local okRun, errRun = pcall(function()
      ataxia_playerHitRecent = hitFn
      ataxiaTemp.pveLoginAt = now - 5
      expect(ataxia_playerHitRecent(60)).toBeTrue()
      target = "Agathon"
      ataxiaNDB.players.Agathon = { name = "Agathon", class = "Shikudo", classAt = now - 30 * DAY, classHow = "line" }
      onTarget()
      expect(classDetect.attackerRecent(60)).toBeTrue()
      now = now + 2
      classDetect.observeClass("Agathon", "Monk", "api")
      expect(ataxiaNDB.players.Agathon.class).toBe("Monk")
      expect(ataxiaNDB.players.Agathon.classHow).toBe("api")
    end)
    ataxia_playerHitRecent = savedHit
    if not okRun then error(errRun) end
  end)

  it("N2: a stale hit record of a Shikudo is not this fight: the next HONOURS Monk does not write a spec line", function()
    fresh()
    target = "Agathon"
    line = "Agathon whips a staff at the side of your neck."
    classDetect.setAttackerClass("Agathon", "Shikudo")
    ataxiaNDB.players.Agathon.class, ataxiaNDB.players.Agathon.classAt = "Monk", now - 30 * DAY
    now = now + 600
    classDetect.observeClass("Agathon", "Monk", "HONOURS")
    expect(ataxiaNDB.players.Agathon.class).toBe("Monk")
    expect(ataxiaNDB.players.Agathon.classAt).toBe(now)
  end)

  it("the fight rule alone: his staff hit named Shikudo, the record says Monk (a restored save), HONOURS Monk keeps the set", function()
    fresh()
    target = "Agathon"
    line = "Agathon whips a staff at the side of your neck."
    classDetect.setAttackerClass("Agathon", "Shikudo")
    ataxiaNDB.players.Agathon.class = "Monk"
    now = now + 3
    classDetect.observeClass("Agathon", "Monk", "HONOURS")
    expect(classDetect.state.currentCuringset).toBe("shikudo")
    expect(classDetect.facingClass()).toBe("Shikudo")
    expect(ataxiaNDB.players.Agathon.class).toBe("Shikudo")
  end)

  it("a Tekura stays a Tekura under Monk; a Monk still becomes a Shikudo (the spec is finer)", function()
    fresh()
    ataxiaNDB.players.Kaz = { name = "Kaz", class = "Tekura", classAt = now - 3 * DAY }
    classDetect.observeClass("Kaz", "Monk", "HONOURS")
    expect(ataxiaNDB.players.Kaz.class).toBe("Tekura")
    ataxiaNDB.players.Kaz = { name = "Kaz", class = "Monk", classAt = now - 60, classHow = "line" }
    classDetect.observeClass("Kaz", "Shikudo", "staff line")
    expect(ataxiaNDB.players.Kaz.class).toBe("Shikudo")
  end)
end)

describe("review of f994aa15e, the LOW rows and the silent gates", function()
  it("LOW 3: an API answer that agrees with a fresh game line keeps classHow line", function()
    fresh()
    ataxiaNDB.players.Antoninus = { name = "Antoninus", class = "Dragon", classAt = now - 60, classHow = "line" }
    classDetect.observeClass("Antoninus", "Dragon", "api")
    expect(ataxiaNDB.players.Antoninus.classHow).toBe("line")
    classDetect.observeClass("Antoninus", "Runewarden", "api")
    expect(ataxiaNDB.players.Antoninus.class).toBe("Dragon")
  end)

  it("LOW 4: a failed download frees the name, so the next target change asks again", function()
    fresh()
    dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")   -- the real apiLookup
    classDetect._apiPending = {}
    classDetect.apiLookup("Antoninus")
    classDetect.apiLookup("Antoninus")
    expect(#downloads).toBe(1)
    classDetect.onApiError(nil, "Host not found", "/home/classDetect_antoninus.json")
    classDetect.apiLookup("Antoninus")
    expect(#downloads).toBe(2)
  end)

  it("LOW 4: a lost answer (no event at all) is asked again after 60 s", function()
    fresh()
    dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect._apiPending = {}
    classDetect.apiLookup("Antoninus")
    now = now + 30
    classDetect.apiLookup("Antoninus")
    expect(#downloads).toBe(1)
    now = now + 31
    classDetect.apiLookup("Antoninus")
    expect(#downloads).toBe(2)
  end)

  it("silent gates: a fresh line kept over the API says why", function()
    fresh()
    ataxiaNDB.players.Antoninus = { name = "Antoninus", class = "Dragon", classAt = now - 60, classHow = "line" }
    classDetect.observeClass("Antoninus", "Runewarden", "api")
    expect(#decisions).toBe(1)
    expect(decisions[1].action).toBe("hold")
    expect(tostring(decisions[1].why):find("Dragon", 1, true) ~= nil).toBeTrue()
  end)

  it("silent gates: with two attackers an observed class says why the set does not move", function()
    fresh()
    line = "Agathon quickly pricks you with his dirk."
    classDetect.setAttackerClass("Agathon", "Serpent")
    line = "Froedine quickly pricks you with his dirk."
    classDetect.setAttackerClass("Froedine", "Serpent")
    decisions = {}
    now = now + 1
    classDetect.observeClass("Antoninus", "Dragon", "his keening")
    expect(#decisions).toBe(1)
    expect(tostring(decisions[1].why):find("attackers", 1, true) ~= nil).toBeTrue()
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load, io.exists = tableSave, tableLoad, ioExists
mock.reset()
if not ok then error(err) end
