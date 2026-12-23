-- test_class_mana_2026_12_18.lua: mana first against a class that reads our mana (Algedonic.classMana and MANA_LINES,
-- algedonic_defense_1.0/001). The Apostate's row has its own cases in test_apostate_phase3_2026_12_18.lua, and the order itself
-- (one owner, the player's choice, the answers of the game) is tested in test_classlead_fixes.lua.

require("mock_mudlet")

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local keep = {}
for k, v in pairs(_G) do keep[k] = v end
local MANA, HEALTH = "curing priority mana", "curing priority health"
local clock, curing, said, onVitals

local function vitals(hp, mp)
  gmcp = { Char = { Vitals = { hp = tostring(hp * 50), maxhp = "5000", mp = tostring(mp * 40), maxmp = "4000" } } }
end

-- `class` hits us now (a live hit record of classDetect); no target.
local function fresh(class, hp, mp, affs)
  clock, curing, said = 1000, {}, {}
  ataxia = { settings = { priohealth = true }, afflictions = affs or {}, defences = {}, playersHere = {} }
  ataxiaTemp, target = {}, nil
  classDetect = { state = { hits = { bob = { class = class } } } }
  getEpoch = function() return clock end
  registerAnonymousEventHandler = function(ev, fn) if ev == "gmcp.Char.Vitals" then onVitals = fn end return 1 end
  killAnonymousEventHandler = function() end
  Algedonic = {}
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
  Algedonic.Echo = function(t) said[#said + 1] = t end
  ataxia_sendCuringPriority = function(cmd) -- the game answers at once (trigger 720)
    curing[#curing + 1] = cmd
    Algedonic.sipAnswer(cmd:match("%a+$"))
  end
  vitals(hp, mp)
end
local function tick(hp, mp, dt)
  clock = clock + (dt or 1)
  vitals(hp, mp)
  onVitals()
  return table.concat(curing, ",")
end

describe("mana first against a class that reads our mana", function()
  it("a Runewarden hits us: mana first from 65%, health again at 80%, through the vitals event", function()
    fresh("Runewarden", 90, 100)
    expect(tick(90, 66)).toBe("")
    expect(tick(90, 65)).toBe(MANA)
    expect(said[1]:find("RUNEWARDEN - MANA FIRST", 1, true) ~= nil).toBeTrue()
    expect(tick(90, 79)).toBe(MANA)
    expect(tick(90, 80, 11)).toBe(MANA .. "," .. HEALTH)
  end)

  it("the danger zone: under 50% health the health goes first, and mana only from 60% again", function()
    fresh("Runewarden", 90, 50)
    expect(tick(50, 50)).toBe("") -- it does not start in the middle
    expect(tick(60, 50)).toBe(MANA)
    expect(tick(50, 30)).toBe(MANA)
    expect(tick(49, 30, 11)).toBe(MANA .. "," .. HEALTH)
    expect(tick(59, 30, 11)).toBe(MANA .. "," .. HEALTH)
    expect(tick(60, 30, 11)).toBe(MANA .. "," .. HEALTH .. "," .. MANA)
  end)

  it("a mana kill is worth more health than a lock piece: a Depthswalker at 35%, off under 30%", function()
    fresh("Depthswalker", 35, 54)
    expect(tick(35, 54)).toBe(MANA)
    expect(tick(30, 54)).toBe(MANA)
    expect(tick(29, 54, 11)).toBe(MANA .. "," .. HEALTH)
    fresh("Runewarden", 35, 54)
    expect(tick(35, 54)).toBe("")
  end)

  it("mana on the edge of the kill range does not turn the order at each prompt", function()
    fresh("Depthswalker", 45, 54)
    for _ = 1, 4 do tick(45, 54, 11); tick(45, 57, 11) end
    expect(tick(45, 65, 11)).toBe(MANA)
    expect(tick(45, 66, 11)).toBe(MANA .. "," .. HEALTH)
    fresh("Depthswalker", 60, 60) -- mana never near the kill: the 50% health limit stands
    expect(tick(60, 60)).toBe(MANA)
    expect(tick(49, 60, 11)).toBe(MANA .. "," .. HEALTH)
    fresh("Priest", 45, 64)
    for _ = 1, 4 do tick(45, 64, 11); tick(45, 67, 11) end
    expect(tick(45, 75, 11)).toBe(MANA)
    expect(tick(45, 76, 11)).toBe(MANA .. "," .. HEALTH)
  end)

  it("the health limit of each class that kills on mana is 35% on, 30% off", function()
    for class, mana in pairs({ Apostate = 64, Psion = 44, Depthswalker = 54 }) do
      fresh(class, 35, mana)
      expect(tick(35, mana)).toBe(MANA)
      expect(tick(30, mana)).toBe(MANA)
      expect(tick(29, mana, 11)).toBe(MANA .. "," .. HEALTH)
    end
  end)

  it("the line on the screen names the order that went out, not the rule that ended", function()
    fresh("Runewarden", 90, 50)
    tick(90, 50)
    Algedonic.sipMana("mindravaged", true)
    ataxia.afflictions.mindravaged = true
    Algedonic.sipToggle()                        -- hh: health for 60 s
    classDetect.state.hits = {}
    tick(90, 50, 61)                             -- the Runewarden is gone, mindravaged still wants mana
    expect(curing[#curing]).toBe(MANA)
    expect(said[#said]:find("MANA FIRST<white> (mindravaged)", 1, true) ~= nil).toBeTrue()
  end)

  it("a reimport in a fight: the Apostate state of the old version still turns its own order off", function()
    fresh("Serpent", 90, 60)
    ataxiaTemp = { apostateMana = { on = true, seenAt = 980 }, sip = { reasons = { apostate = true }, asked = {} } }
    ataxia.settings.sipOurs = true
    dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
    Algedonic.Echo = function(t) said[#said + 1] = t end
    expect(tick(90, 60)).toBe(HEALTH)
    expect(ataxiaTemp.sip.reasons.apostate).toBe(nil)
  end)

  it("each amplifier on us lifts the line of DICTATE by 5", function()
    fresh("Depthswalker", 90, 75)
    expect(tick(90, 75)).toBe("")
    ataxia.afflictions = { depression = true, parasite = true }
    expect(tick(90, 75)).toBe(MANA)
    ataxia.afflictions = { depression = true, parasite = true, shadowmadness = true, retribution = true }
    expect(tick(90, 89, 11)).toBe(MANA) -- 60 + 40 is over 90: it ends at 90
    expect(tick(90, 90, 11)).toBe(MANA .. "," .. HEALTH)
  end)

  it("a damaged head drains against a Runewarden: from 75%, and no end while it lasts", function()
    fresh("Runewarden", 90, 75, { damagedhead = true })
    expect(tick(90, 75)).toBe(MANA)
    expect(tick(90, 85, 11)).toBe(MANA)
    ataxia.afflictions = {}
    expect(tick(90, 85)).toBe(MANA .. "," .. HEALTH)
    fresh("Psion", 90, 65, { damagedhead = true }) -- his line has nothing to do with a head
    expect(tick(90, 65)).toBe("")
  end)

  it("the lines: Psion 30, Occultist 40", function()
    fresh("Psion", 90, 56)
    expect(tick(90, 56)).toBe("")
    expect(tick(90, 54)).toBe(MANA)
    fresh("Occultist", 90, 66)
    expect(tick(90, 66)).toBe("")
    expect(tick(90, 65)).toBe(MANA)
  end)

  it("after hh: 60 s of health, then mana first again while he still drains us, and another class can ask too", function()
    fresh("Runewarden", 90, 50)
    expect(tick(90, 50)).toBe(MANA)
    expect(Algedonic.sipToggle()).toBe("health")
    expect(tick(90, 50, 30)).toBe(MANA .. "," .. HEALTH)
    classDetect.state.hits.ann = { class = "Apostate" }
    expect(tick(90, 50, 29)).toBe(MANA .. "," .. HEALTH)
    expect(tick(90, 50, 2)).toBe(MANA .. "," .. HEALTH .. "," .. MANA)
    expect(tick(90, 50, 2)).toBe(MANA .. "," .. HEALTH .. "," .. MANA) -- one order for the two
    classDetect.state.hits = {}
    expect(tick(90, 50, 30)).toBe(MANA .. "," .. HEALTH .. "," .. MANA .. "," .. HEALTH)
  end)

  it("a player on mana who picks health in the fight keeps it for 60 s, then the rule may ask", function()
    fresh("Runewarden", 90, 50)
    ataxia.settings.priohealth = false
    expect(tick(90, 50)).toBe("")
    expect(Algedonic.sipToggle()).toBe("health")
    expect(tick(90, 50, 5)).toBe(HEALTH)
    expect(tick(90, 50, 60)).toBe(HEALTH .. "," .. MANA)
  end)

  it("a new login empties the afflictions: mindravaged does not hold mana first for the session", function()
    fresh("Psion", 90, 50)
    ataxia.afflictions.mindravaged = true
    Algedonic.sipMana("mindravaged", true)
    expect(tick(90, 50)).toBe(MANA)
    ataxia.afflictions, classDetect.state.hits = {}, {}
    expect(tick(90, 50, 21)).toBe(MANA .. "," .. HEALTH)
  end)

  it("20 s after the last sign of him health goes first again", function()
    fresh("Runewarden", 90, 50)
    expect(tick(90, 50)).toBe(MANA)
    classDetect.state.hits = {}
    expect(tick(90, 50, 20)).toBe(MANA)
    expect(tick(90, 50, 1)).toBe(MANA .. "," .. HEALTH)
  end)

  it("a class that does not read our mana, the Alchemist, hidden vitals, and a player who sips mana first: nothing", function()
    fresh("Serpent", 90, 20)
    expect(tick(90, 20)).toBe("")
    fresh("Alchemist", 90, 60)
    expect(tick(90, 60)).toBe("")
    fresh("Runewarden", 90, 30)
    gmcp = { Char = { Vitals = {} } }
    onVitals()
    expect(#curing).toBe(0)
    ataxia.settings.priohealth = false
    expect(tick(90, 30)).toBe("")
  end)

  it("restores the globals", function()
    local now = {}
    for k in pairs(_G) do now[#now + 1] = k end
    for _, k in ipairs(now) do _G[k] = keep[k] end
    for k, v in pairs(keep) do _G[k] = v end
  end)
end)
