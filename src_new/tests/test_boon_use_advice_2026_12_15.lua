--- test_boon_use_advice_2026_12_15.lua -- the boon screen tells the truth about a boon that we cannot use (mnemosyne/024, 014), and the
--- sweep's clear room asks the registry (008).
---
--- The maintainer was shown "RECOMMEND Robust Restoration" while no code sent RESTORE. A boon with no automatic use says so on one line
--- and wins no points for what it cannot give us; a boon that nobody has checked (Season 3) says so and keeps its points.
--- The real seed (010), advisor (014), registry (024) and explorer (008) run here.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
local echoes = {}
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
leviEcho = function(_, m) echoes[#echoes + 1] = tostring(m) end
ataxiaWades, ataxiaCape, ataxiaBoonUse, ataxia_saveSettings = nil, nil, nil, nil
ataxia = { settings = { mnemBandRank = false }, mnemosyne = {}, vitals = {}, afflictions = {}, defences = {} }
ataxiaBasher, ataxiaTemp, gmcp = { inMnemosyne = true }, {}, {}
for _, f in ipairs({ "010_Boon_Seed", "014_Boon_Advisor", "024_Boon_Use" }) do dofile(SCR .. f .. ".lua") end
local M, U = ataxia.mnemosyne, ataxiaBoonUse
local library = {}
M.echo = function(m) echoes[#echoes + 1] = tostring(m) end
M.boonInfo = function(n) return library[n] or M.BOON_SEED[n] end
M.rarityBadge = function(r) return "[" .. r .. "]" end
M._baseBoonName = function(n) return (n:gsub("^%(ECHO%)%s*", "")) end
local held = {}
M._heldBoons = function() return held end

library["Test Gap"] = { description = "Your whistling ability now heals you for 15% of your health.", rarity = "rare", category = "Defence" }
library["Test Part"] = { description = "You gain 25% resistance to cold damage.", rarity = "rare", category = "Defence" }
library["Test Passive"] = { description = "You gain 25% resistance to cold damage.", rarity = "rare", category = "Defence" }
library["Test New"] = { description = "You gain 25% resistance to cold damage.", rarity = "rare", category = "Defence" }
local census, gap = U.CENSUS, U.GAP
U.CENSUS = setmetatable({ ["Test Gap"] = "G", ["Test Part"] = "g", ["Test Passive"] = "P" }, { __index = census })
U.GAP = setmetatable({ ["Test Gap"] = "WHISTLE at low health", ["Test Part"] = "SING for the rest" }, { __index = gap })

-- The real helpers of 004 (the spirit gate, the immunities), loaded once in a world of their own.
local function real004()
  if M._attuned and M._immunitiesFrom then return end
  local keepA, keepT = ataxia, ataxiaTemp
  yajl = yajl or { to_string = function() return "JSON" end, to_value = function() return nil end }
  postHTTP, getHTTP = postHTTP or function() end, getHTTP or function() end
  ataxia, ataxiaTemp = { settings = { reporting = {}, separator = ";" } }, {}
  for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "003_Commands", "004_Parsers" }) do dofile(SCR .. f .. ".lua") end
  local real = ataxia.mnemosyne
  ataxia, ataxiaTemp = keepA, keepT
  M._spiritGate, M._attuned, M._immunitiesFrom = real._spiritGate, real._attuned, real._immunitiesFrom
end

local function ctx(class) return { held = held, cats = {}, resists = {}, immune = {}, class = class } end
local function score(name) return M.scoreBoon(name, ctx("runewarden"), M.boonWeights()) end
local function screen(...)
  echoes = {}
  local list = {}
  for i, n in ipairs({ ... }) do list[i] = { name = n, description = M.boonInfo(n) and M.boonInfo(n).description } end
  local ranked = M.offerSummary(list, { noRecord = true })
  return table.concat(echoes, "\n"), ranked
end

describe("a boon that we cannot use", function()
  it("wins no points for it, and is Costly in the bands", function()
    local r = score("Test Gap")
    expect(r.score).toBe(0)
    expect(r.noUse).toBe("no automatic use yet: WHISTLE at low health")
    expect((M.bandOf(r, ctx(), M.boonWeights()))).toBe(0.5)
  end)

  it("a part that works by itself keeps its points, and the line is there", function()
    expect(score("Test Part").score).toBe(score("Test Passive").score)
    expect(score("Test Part").noUse).toBe("no automatic use yet: SING for the rest")
    expect(score("Test Passive").noUse).toBeNil()
  end)

  local function addPart(x, pts, why) x.score = x.score + pts; x.parts[#x.parts + 1] = { pts = pts, why = why } end

  it("as a part of a combo it keeps the combo's points, and is no Costly boon (review, Gemini)", function()
    local r = { name = "Test Gap", rec = { category = "Defence" }, score = 50, parts = { { pts = 30, why = "Defence" }, { pts = 20, why = "toward Roth (legendary): x" } } }
    U.score(r, ctx(), M.boonWeights(), addPart)
    expect(r.score).toBe(20)
    expect(r.lowValue).toBeNil()
  end)

  it("a cost stays: it does not tie a boon with no cost (review, Gemini)", function()
    local r = { name = "Test Gap", rec = {}, score = 22, parts = { { pts = 42, why = "rare and more" }, { pts = -20, why = "worse for magi: x" } } }
    U.score(r, ctx(), M.boonWeights(), addPart)
    expect(r.score).toBe(-20)
  end)

  it("the category is taken back under its own name: Defence and Utility gaps get the same inner points (review, Gemini)", function()
    local d = score("Test Gap")
    library["Test Util"] = { description = library["Test Gap"].description, rarity = "rare", category = "Utility" }
    U.CENSUS["Test Util"], U.GAP["Test Util"] = "G", "x"
    local u = score("Test Util")
    local _, innerD = M.bandOf(d, ctx(), M.boonWeights())
    local _, innerU = M.bandOf(u, ctx(), M.boonWeights())
    expect(innerD).toBe(innerU)
  end)

  it("a spirit gate that is attuned works: no line (review, Gemini)", function()
    local keepS = shaman
    library["Test Spirit"] = { description = "While attuned to Garon, all damage you take will be reduced by an additional 10%.", rarity = "rare", category = "Defence" }
    U.CENSUS["Test Spirit"], U.GAP["Test Spirit"] = "G", "attune to Garon"
    real004()
    shaman = { spiritlore = { attunements = { "Garon" } } }
    expect(score("Test Spirit").noUse).toBeNil()
    shaman = { spiritlore = { attunements = { "Aspar" } } }
    expect(score("Test Spirit").noUse).toBe("no automatic use yet: attune to Garon")
    shaman = keepS
  end)

  it("the screen says it under the option, and does not recommend it over one that works", function()
    local text, ranked = screen("Test Gap", "Test Passive")
    expect(ranked[1].name).toBe("Test Passive")
    expect(text:find("no automatic use yet: WHISTLE at low health", 1, true) ~= nil).toBe(true)
    expect(select(2, text:gsub("no automatic use", "")) - 0).toBe(1)
  end)

  it("recommended all the same (nothing better): the RECOMMEND line says it too", function()
    local text = screen("Test Gap")
    local line = text:match("RECOMMEND[^\n]*")
    expect(line:find("<goldenrod>no automatic use yet: WHISTLE at low health", 1, true) ~= nil).toBe(true)
  end)
end)

describe("a boon that nobody has checked (Season 3)", function()
  it("a new boon says so and keeps its points", function()
    local r = score("Test New")
    expect(r.noUse).toBe("no automatic use yet: a new boon, nobody has checked what it needs")
    expect(r.score).toBe(score("Test Passive").score)
  end)

  it("a changed text says so; a changed number, or a mark of the census's own season, does not", function()
    local rec = library["Test Passive"]
    rec.changedSeason, rec.baseDescription = U.CENSUS_SEASON + 1, "You gain 25% resistance to cold damage when you WHISTLE."
    expect(U.say("Test Passive", rec)).toBe("no automatic use checked: the game changed its text")
    rec.baseDescription = "You gain 50% resistance to cold damage."
    expect(U.say("Test Passive", rec)).toBeNil()
    rec.baseDescription, rec.changedSeason = "Another text.", U.CENSUS_SEASON
    expect(U.say("Test Passive", rec)).toBeNil()
    rec.changedSeason, rec.baseDescription = nil, nil
  end)

end)

describe("the real census", function()
  it("has a code for every boon of the seed, and a text for every gap", function()
    local missing = {}
    for name in pairs(M.BOON_SEED) do if not census[name] then missing[#missing + 1] = name end end
    expect(table.concat(missing, ", ")).toBe("")
    for name, c in pairs(census) do
      if c == "G" or c == "g" then expect(type(gap[name])).toBe("string") end
    end
  end)

  it("a boon that works while a defence is up: the line only while it is down", function()
    expect(U.DEF["Shin Enhanced"]).toBe("shintrance")
    expect(score("Shin Enhanced").noUse).toBe("no automatic use yet: keep shintrance up (SHIN TRANCE)")
    ataxia.defences = { shintrance = true }
    expect(score("Shin Enhanced").noUse).toBeNil()
    ataxia.defences = {}
  end)

  it("a boon with a manual or passive worth keeps its points: only the line (tier 1 review)", function()
    for _, b in ipairs({ "Forgeweaver", "Shin Enhanced", "Sinuosity", "Strength of the Megalith", "Spiritguard", "Name That Tune",
                         "Wisdom of the Ox", "Legend of Man and Blade" }) do
      expect(census[b] == "G").toBe(false)
      local r = score(b)
      for _, p in ipairs(r.parts) do expect(tostring(p.why):find("no points for what it cannot give", 1, true)).toBeNil() end
    end
    expect(census["Insect Swarm"]).toBe("H")   -- the game's ready line arms the devour (trigger 373)
  end)

  it("Homebound and Morudai keep their points: the line says to return by hand (re-review)", function()
    -- On by default (the maintainer, 2026-12-15): HANDLED, no line; `off` or `sketch` says so and keeps the points.
    expect(census["Homebound"]).toBe("H"); expect(census["Morudai"]).toBe("g"); expect(census["Seclusion"]).toBe("H")
    expect(score("Homebound").noUse).toBeNil()
    expect(score("Seclusion").noUse).toBeNil()
    ataxia.settings.homeboundReturn, ataxia.settings.seclusionReturn = "sketch", false
    local hb, sc = score("Homebound"), score("Seclusion")
    ataxia.settings.homeboundReturn, ataxia.settings.seclusionReturn = nil, nil
    expect(hb.noUse).toBe("no automatic return: mnem use homebound is sketch")
    expect(sc.noUse).toBe("no automatic return: mnem use seclusion is off")
    for _, p in ipairs(hb.parts) do expect(tostring(p.why):find("no points for what it cannot give", 1, true)).toBeNil() end
    for _, p in ipairs(score("Homebound").parts) do expect(tostring(p.why):find("no points for what it cannot give", 1, true)).toBeNil() end
    expect(M.BOON_SEED["Homebound"].description:find("200% of your maximum health", 1, true) ~= nil).toBe(true)
    expect(M.BOON_SEED["Morudai"].description:find("200% of your maximum health", 1, true) ~= nil).toBe(true)
  end)

  it("Vitalising Tincture: worth nothing while tinctureCmd is unset; set, it counts as used (re-review)", function()
    M.tinctureCmd = nil
    local r = score("Vitalising Tincture")
    expect(r.noUse).toBe("no automatic use yet: set it: mnem use tincture imbibe nutritional")
    local cut = false
    for _, p in ipairs(r.parts) do if tostring(p.why):find("no points for what it cannot give", 1, true) then cut = true end end
    expect(cut).toBe(true)
    M.tinctureCmd = "imbibe nutritional"
    r = score("Vitalising Tincture")
    expect(r.noUse).toBeNil()
    for _, p in ipairs(r.parts) do expect(tostring(p.why):find("no points for what it cannot give", 1, true)).toBeNil() end
    M.tinctureCmd = nil
  end)

  it("Boulder is BLOCKED: never the RECOMMEND, also among Costly options (re-review)", function()
    local r = score("Boulder")
    expect(r.blocked ~= nil).toBe(true)
    expect(r.noMove).toBe(true)
    local best = M.recommendOf(M.rankOffer({ { name = "Boulder" }, { name = "Test Gap" }, { name = "Fired Up" } }, ctx("runewarden"), M.boonWeights(), true))
    expect(best.name == "Boulder").toBe(false)
    local best2 = M.recommendOf(M.rankOffer({ { name = "Boulder" }, { name = "Test Gap" }, { name = "Fired Up" } }, ctx("runewarden"), M.boonWeights(), false))
    expect(best2.name == "Boulder").toBe(false)
    local text = screen("Boulder", "Test Gap")
    expect(text:find("DO NOT TAKE", 1, true) ~= nil).toBe(true)
    expect((text:match("RECOMMEND[^\n]*") or ""):find("Boulder", 1, true)).toBeNil()
  end)

  it("Demagogue: an immunity to disloyalty is worth nothing to a Bard, and the screen says why; a Runewarden keeps it (stage 2)", function()
    real004()
    local bard = M.scoreBoon("Demagogue", ctx("bard"), M.boonWeights())
    local rw = M.scoreBoon("Demagogue", ctx("runewarden"), M.boonWeights())
    local function immunityPts(r)
      for _, p in ipairs(r.parts) do if tostring(p.why):find("^immune to ") then return p.pts end end
      return 0
    end
    expect(immunityPts(bard)).toBe(0)
    expect(immunityPts(rw) > 0).toBe(true)
    expect(rw.score - bard.score).toBe(immunityPts(rw))
    local said = false
    for _, t in ipairs(bard.rates) do if t == "disloyalty: Bard: no loyal creature" then said = true end end
    expect(said).toBe(true)
    expect((M.bandOf(bard, ctx("bard"), M.boonWeights()))).toBe(1)  -- no longer band 2, immunity
    expect((M.bandOf(rw, ctx("runewarden"), M.boonWeights()))).toBe(2)
    expect(immunityPts(M.scoreBoon("Demagogue", ctx(nil), M.boonWeights())) > 0).toBe(true) -- no class read: it keeps the points
    -- No survival points from other classes' wades either (Gemini's review).
    local keepS = M.survivalFacts
    M.survivalFacts = function() return 5, 30, 20, "Demagogue: held 5 points better" end
    local b2 = M.scoreBoon("Demagogue", ctx("bard"), M.boonWeights())
    local r2 = M.scoreBoon("Demagogue", ctx("runewarden"), M.boonWeights())
    M.survivalFacts = keepS
    expect(b2.survivalScored).toBeNil()
    expect(r2.survivalScored).toBe(true)
    expect((M.affOnlyFor("disloyalty", "Earth Lord"))).toBe(false)
    expect((M.affOnlyFor("confusion", "bard"))).toBe(true)  -- every other affliction matters to every class
  end)

  it("Mind Palace with the curseward up says nothing, also with `mnem use off` (Gemini's review)", function()
    ataxia.settings.boonUse = false
    expect(score("Mind Palace").noUse).toBe("its automatic use is off (mnem use on)")
    ataxia.defences = { curseward = true }
    expect(score("Mind Palace").noUse).toBeNil()
    ataxia.defences, ataxia.settings.boonUse = {}, nil
  end)

  it("Robust Restoration is used: no line, and its points stay; switched off, it says so", function()
    expect(census["Robust Restoration"]).toBe("H")
    expect(score("Robust Restoration").noUse).toBeNil()
    expect(score("Robust Restoration").score > 0).toBe(true)
    ataxia.settings.boonUse = false
    expect(score("Robust Restoration").noUse).toBe("its automatic use is off (mnem use on)")
    ataxia.settings.boonUse = nil
  end)

  it("each boon of the registry is H in the census", function()
    for name, rule in pairs(U.RULES) do
      if rule.flag then expect(census[name]).toBe("H") end -- "Broken limbs" is no boon: it has a question, no flag
    end
  end)
end)

describe("mnem use", function()
  it("off and on are saved (ataxia_saveSettings), and the list says what we do with each held boon", function()
    held = { ["Robust Restoration"] = true, ["Test Gap"] = true, ["Test Passive"] = true }
    echoes = {}
    local saves = 0
    ataxia_saveSettings = function() saves = saves + 1 end
    U.command("off")
    expect(ataxia.settings.boonUse).toBe(false)
    expect(saves).toBe(1)
    echoes = {}
    U.command("on")
    expect(ataxia.settings.boonUse).toBeNil()
    local text = table.concat(echoes, "\n")
    expect(text:find("we send <cyan>RESTORE", 1, true) ~= nil).toBe(true)
    expect(text:find("WHISTLE at low health", 1, true) ~= nil).toBe(true)
    expect(text:find("3 held: 1 work by themselves, 1 with no automatic use", 1, true) ~= nil).toBe(true)
    echoes = {}
    U.command("maybe")
    expect(echoes[1]:find("Usage", 1, true) ~= nil).toBe(true)
    expect(saves).toBe(2)
    held, ataxia_saveSettings = {}, nil
  end)
end)

-- The clear room before the sweep's step (008 M._engageHold): the real explorer chain, as test_magi_hot_springs.lua loads it.
local clock, sent = 70000, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
tempTimer = function() return 1 end
ataxia_paused, ataxia_escapeOwnsEq, ataxia_healthHidden, ataxia_randomCurableCount, ataxia_decision = nil, nil, nil, nil, nil
ataxiaBasher_safeHpp = function() return ataxia.vitals.hpp end
yajl = yajl or { to_string = function() return "JSON" end, to_value = function() return nil end }
postHTTP = postHTTP or function() end
getHTTP = getHTTP or function() end
ataxia = { settings = { reporting = {}, separator = ";" } }
ataxiaTemp = {}
for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "003_Commands", "004_Parsers", "005_Ripple_Map", "007_History", "008_Explorer" }) do
  dofile(SCR .. f .. ".lua")
end
local ME = ataxia.mnemosyne

describe("the sweep waits for RESTORE in a clear room (008)", function()
  local steps, ticks
  local function setup(hp, on)
    clock = clock + 1000
    sent, steps, ticks = {}, 0, {}
    ataxia.denizensHere, ataxia.afflictions, ataxia.defences = {}, {}, {}
    ataxia.vitals = { bal = true, eq = true, hpp = hp, mp = 7000, maxmp = 7788 }
    ataxiaBasher = { inMnemosyne = true }
    ataxiaTemp = {}
    mnemRobustRestoration, magiHotSprings, mnemConvocation = on, false, false
    gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = {} } }
    ME.map.current = 5
    ME._scheduleTick = function(d) ticks[#ticks + 1] = d end
    ME._nextExploreStep = function() steps = steps + 1; return nil, "stub" end
    ME._haemoHold = function() return false end
    ME.swarm = { state = "idle" }
    ME.explore.moving = false
  end
  local function tick() ME.explore.on = true; ME.explore.pausedAtBoon = false; ME.explore.sweptPause = nil; ME._exploreTick() end

  it("at 60%: one RESTORE, no step until its equilibrium is back; without the boon the step goes at once", function()
    setup(60, true)
    tick()
    expect(sent[1]).toBe("queue add eq restore")
    expect(steps).toBe(0)
    expect(ticks[1]).toBe(0.5)
    setup(60, false)
    tick()
    expect(#sent).toBe(0)
    expect(steps).toBe(1)
  end)

  it("a fight in the room starts the bound again", function()
    setup(60, true)
    ataxiaTemp.boonUseStep = { room = 5, n = 2, first = clock }
    ME._fightResetsWaits()
    expect(ataxiaTemp.boonUseStep).toBeNil()
  end)

  it("Gift of the Child Sorceress arms the Winter's Heart flag (the Magi round's deepfreeze); Single Minded Focus stops the glance (stage 2)", function()
    setup(60, false)
    mnemWintersHeart = false
    expect(ME.latchBoonFlag("Gift of the Child Sorceress")).toBe("mnemWintersHeart")
    expect(mnemWintersHeart).toBe(true)
    ME.clearBoonFlags()
    MAP = MAP or ME.map
    local keepMap = ME.map.normDir
    mnemSingleMinded = false
    local before = ME._glanceWanted("n")
    mnemSingleMinded = true
    expect(ME._glanceWanted("n")).toBe(false)
    mnemSingleMinded = false
    expect(ME._glanceWanted("n")).toBe(before)
  end)

  it("incurable and uncurable afflictions are permanent: no cure waits for them (stage 2)", function()
    local d = ME._permanentAffsFrom("You attack 20% faster but you have incurable dementia.")
    expect(d[1]).toBe("dementia")
    local s = ME._permanentAffsFrom("Gain 15% increased damage but you are plagued with uncurable stupidity.")
    expect(s[1]).toBe("stupidity")
    expect(#ME._permanentAffsFrom("You are immune to the stupidity affliction.")).toBe(0)
  end)

  it("a claim arms the flag, and a new run clears it (004)", function()
    setup(60, false)
    expect(ME.latchBoonFlag("Robust Restoration")).toBe("mnemRobustRestoration")
    expect(mnemRobustRestoration).toBe(true)
    ME.clearBoonFlags()
    expect(mnemRobustRestoration).toBe(false)
  end)
end)

describe("Berkana Surround needs the rune (AUDIT HEALTH 2026-12-16)", function()
  it("scores 0 with its reason when we know the rune is not on us, and keeps its points when it is on or unknown", function()
    ataxiaTemp = {}
    local unknown = score("Berkana Surround")
    expect(unknown.score > 0).toBe(true)
    ataxiaTemp = { runeOn = { berkana = true } }
    expect(score("Berkana Surround").score).toBe(unknown.score)
    ataxiaTemp = { runeOn = { berkana = false } }
    local off = score("Berkana Surround")
    expect(off.score).toBe(0)
    expect(off.noUse).toBe("no berkana rune on us: the boon does nothing without it")
    expect(off.parts[#off.parts].why).toBe("no berkana rune on us")
    ataxiaTemp = {}
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
