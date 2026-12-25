-- Changes 467 (2026-12-18): the boons that raise a pool are rephrased, and the contendersglass prints exact resistances in CONSIDER.
-- The exact numbers are a table (captured 2026-12-21, the last test). The other wordings below that are not the old ones are INVENTED by us:
-- they prove that the readers take several forms and keep what they do not know; they say nothing about the game.
require("mock_mudlet")
local saved = {}
local function set(name, value) saved[name] = { _G[name] }; _G[name] = value end
local clock, sent, armed, painted = 900000, {}, nil, 0
set("getEpoch", function() return clock end)
set("send", function(c) sent[#sent + 1] = c end)
set("ataxia", { settings = { separator = ";" }, vitals = { rage = 0 }, defences = {}, afflictions = {}, mnemosyne = {} })
set("ataxiaTemp", {})
set("ataxiaBasher", { enabled = true, inMnemosyne = true, battlerage = {} })
set("gmcp", { Room = { Info = { area = "", num = 5 } }, IRE = { Target = { Info = {} } },
  Char = { Status = { class = "Runewarden" }, Vitals = { hp = "9000", maxhp = "9374" } } })
set("target", 7)
set("secondTarget", "a stout footsoldier")
set("mnemDeathStare", false)
set("ataxiaEcho", function() end)
set("bashConsoleEcho", function() end)
set("ataxiaWades", { insights = function() return {} end, offence = function() return nil, 0 end })
set("tempTimer", function() return 1 end)
set("killTimer", function() return true end)
set("killTrigger", function() return true end)
set("tempLineTrigger", function(from, n, f) armed = { from = from, n = n, f = f } return 1 end)
set("isPrompt", function() return line == "<prompt>" end)
set("line", "")
set("matches", {})
for _, g in ipairs({ "selectString", "fg", "setBold", "deselect", "resetFormat" }) do set(g, function() painted = painted + 1 end) end
local before = {}
for k, v in pairs(_G) do before[k] = v end

local L = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, f in ipairs({ "010_Boon_Seed.lua", "004_Parsers.lua", "007_History.lua", "011_Bonuses.lua", "014_Boon_Advisor.lua", "015_Boon_Combos.lua" }) do
  dofile(L .. "mnemosyne/" .. f)
end
dofile(L .. "basher/001_Bashing_Functions.lua")
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
M.history = { run = 1, boonLibrary = M.BOON_SEED }
M._heldBoons = function() return {} end
M._historySaveSoon = function() end
M.boonInfo = function(n)
  local s = M.BOON_SEED[n]
  return s and { description = s.description, rarity = s.rarity, category = "Defence" } or nil
end
local function score(offer, text, held)
  return M.scoreBoon(offer, { class = "Runewarden", held = held or {}, immune = {}, cats = {}, resists = {}, ripple = 10, hp = 95 }, W, text)
end
local DD = "Death's Demise"
local function demise(text) return M.topNumber(M.BOON_TOP_TIER[DD], text) end

describe("the number of a rephrased pool boon", function()
  it("reads the old sentence as before", function()
    expect(demise("Your health is increased to 133% of its normal maximum, but you can no longer benefit.")).toBe(133)
    expect(demise("Your health is increased to 177% of its normal maximum")).toBe(177)
  end)
  it("reads a total and a bonus in other words (invented sentences)", function()
    expect(demise("Your maximum health is increased by 33%, but you can no longer benefit from a death cape.")).toBe(133)
    expect(demise("You gain 55% additional maximum health, but you can no longer benefit from a death cape.")).toBe(155)
    expect(demise("You gain 77% bonus maximum health.")).toBe(177)
    expect(demise("Your maximum health is raised to 155%.")).toBe(155)
    expect(demise("Your health is increased by 33% of its normal maximum.")).toBe(133)
    expect(demise("Your health is increased by 121% of its normal maximum.")).toBe(221)
    expect(M.topNumber(M.BOON_TOP_TIER.Gravedigger, "Your death cape's bonus now rises to 250% of your maximum health.")).toBe(250)
  end)
  it("a number that raises no pool is not taken for one", function()
    expect(demise("Your health is restored to 50% of its normal maximum.")).toBeNil()
    expect(demise("Your health is restored to 50% of your maximum health.")).toBeNil()
    expect(demise("Your maximum health is reduced by 20%.")).toBeNil()
    expect(demise("Your ability to recover mana and health from elixirs is reduced by 50%.")).toBeNil()
    expect(demise("You lose 25% resistance and your maximum health is increased by 33%.")).toBe(133)
    expect(demise("You can no longer benefit from a death cape.")).toBeNil()
  end)
  it("no other boon of the seed reads as a raised health pool unless its text says so", function()
    local hits = {}
    for name, s in pairs(M.BOON_SEED) do
      local n = name ~= DD and type(s.description) == "string" and demise(s.description)
      if n and not s.description:lower():find("health") then hits[#hits + 1] = name end
      if n and s.description:lower():find("reduced by " .. (n - 100) .. "%", 1, true) then hits[#hits + 1] = name end
    end
    expect(#hits).toBe(0)
    expect(demise(nil)).toBeNil()
  end)
  it("an echo whose new sentence we cannot read keeps its echo points from the text we know", function()
    local held = { [DD] = true }
    local known = score("(ECHO) " .. DD, "Your health is increased to 166% of its normal maximum.", held) -- Season 3 (classleads 179 #49): +33% per echo, the seed's first echo reads 166 (was 155)
    local new = score("(ECHO) " .. DD, "Vitality of a wholly unknown wording.", held)
    expect(known.topValue).toBe(166)
    expect(new.topValue).toBe(166)
    expect(new.score).toBe(known.score)
    expect(score("(ECHO) " .. DD, "Your maximum health is increased by 77%.", held).score > known.score).toBeTrue()
  end)
end)

local row = function() return ataxiaBasher.denizenResist["stout footsoldier"] end
local function reset() ataxiaBasher.denizenResist, ataxiaBasher.considerSamples, sent, armed, ataxiaTemp = {}, nil, {}, nil, {} end
local FS = "a stout footsoldier"

describe("CONSIDER with exact numbers", function()
  it("a number counts from 10%, a word always, zero never, and a negative one is a weakness", function()
    reset()
    ataxiaBasher_considerResist("a stout footsoldier", "35%", "physical cutting")
    ataxiaBasher_considerResist("a stout footsoldier", "4%", "psychic")
    ataxiaBasher_considerResist("a stout footsoldier", "0%", "cold")
    ataxiaBasher_considerResist("a stout footsoldier", "-20%", "fire")
    expect(row().resist["physical cutting"]).toBe("35%")
    expect(ataxiaBasher_targetResists("cutting")).toBeTrue()
    expect(ataxiaBasher_targetResists("psychic")).toBeFalse()
    expect(row().resist["cold"]).toBeNil()
    expect(row().weak["fire"]).toBe("20%")
    expect(ataxiaBasher_targetWeakTo("fire")).toBeTrue()
  end)
  it("the exact number replaces the old word", function()
    reset()
    ataxiaBasher_considerResist("a stout footsoldier", "significant", "psychic")
    expect(ataxiaBasher_targetResists("psychic")).toBeTrue()
    ataxiaBasher_considerResist("a stout footsoldier", "5%", "psychic")
    expect(ataxiaBasher_targetResists("psychic")).toBeFalse()
  end)
  it("reads several types in one sentence, and only from a sentence about resistance", function()
    reset()
    expect(ataxiaBasher_considerExact("a stout footsoldier", "It resists 35% of physical cutting damage and 20% of fire damage.")).toBe(2)
    expect(row().resist["physical cutting"]).toBe("35%")
    expect(row().resist["fire"]).toBe("20%")
    expect(ataxiaBasher_considerExact("a stout footsoldier", "It is 15% weaker to cold damage.")).toBe(1)
    expect(row().weak["cold"]).toBe("15%")
    expect(ataxiaBasher_considerExact("a stout footsoldier", "He has 86% health remaining.")).toBe(0)
  end)
  it("reads a list whose types come before their numbers", function()
    reset()
    expect(ataxiaBasher_considerExact(FS, "Resistances: Cutting 35%, Fire 20%, Cold 0%.")).toBe(3)
    expect(row().resist["cutting"]).toBe("35%")
    expect(row().resist["fire"]).toBe("20%")
    expect(row().resist["cold"]).toBeNil()
  end)
  it("a sentence that does not fit in full stores nothing", function()
    reset()
    expect(ataxiaBasher_considerExact(FS, "A stout footsoldier has 35% resistance to fire and 20% weakness to cold.")).toBe(0)
    expect(ataxiaBasher_considerExact(FS, "It resists 35% of cutting and blunt damage.")).toBe(0)
    expect(ataxiaBasher_considerExact(FS, "It resists 35% of everything.")).toBe(0)
    expect(ataxiaBasher_considerResist(FS, "35%", "cutting damage and 20% resistance against fire")).toBeFalse()
    expect(row() == nil or next(row().resist) == nil).toBeTrue()
  end)
  it("the denizen's own name is not read", function()
    reset()
    expect(ataxiaBasher_considerExact("a weakened fire elemental", "A weakened fire elemental is 40% resistant to cold damage.")).toBe(1)
    local r = ataxiaBasher.denizenResist["weakened fire elemental"]
    expect(r.resist["cold"]).toBe("40%")
    expect(next(r.weak)).toBeNil()
  end)
  it("a new number also replaces the old word of the longer or shorter name of the type", function()
    reset()
    ataxiaBasher_considerResist(FS, "significant", "physical cutting")
    ataxiaBasher_considerResist(FS, "-20%", "cutting")
    expect(ataxiaBasher_targetResists("cutting")).toBeFalse()
    expect(ataxiaBasher_targetWeakTo("cutting")).toBeTrue()
  end)
  it("asks a name of the old form once more, and only once", function()
    reset()
    ataxiaBasher.denizenResist["stout footsoldier"] = { resist = { psychic = "significant" }, weak = {}, seenAt = 1 }
    expect(ataxiaBasher_considerRecon()).toBeTrue()
    expect(ataxiaBasher_considerRecon()).toBeFalse()
    expect(#sent).toBe(1)
    expect(row().resist.psychic).toBe("significant")
  end)
  it("asks who was asked before \"It can fly.\" was read (revision 4) once more, and learns a flyer from its flight", function()
    reset()
    ataxiaBasher.denizenResist["stout footsoldier"] = { resist = {}, weak = {}, seenAt = 1, rev = 4 }
    expect(ataxiaBasher_considerRecon()).toBeTrue(); expect(ataxiaBasher_considerRecon()).toBeFalse()
    local rows, own = ataxiaBasher.denizenResist, ataxiaBasher_isOwnDenizen
    expect(ataxiaBasher_sawFlyer("A giant honey bee")).toBeTrue()
    expect(rows["giant honey bee"].flyer).toBeTrue(); expect(rows["giant honey bee"].tracks).toBeTrue()
    expect(rows["giant honey bee"].rev).toBeNil()                       -- still to be asked
    expect(ataxiaBasher_sawFlyer("Somebody")).toBeFalse(); expect(rows["somebody"]).toBeNil() -- a player
    rows["ironbeard, the magnanimous"] = { rev = 5 }
    expect(ataxiaBasher_sawFlyer("Ironbeard, the Magnanimous")).toBeTrue(); expect(rows["ironbeard, the magnanimous"].rev).toBe(5)
    ataxiaBasher_isOwnDenizen = function() return true end
    expect(ataxiaBasher_sawFlyer("A noble falcon")).toBeFalse(); ataxiaBasher_isOwnDenizen = own
    local a, inM = ataxia.mnemosyne, ataxiaBasher.inMnemosyne
    local affix = "Airborne"
    ataxia.mnemosyne, ataxiaBasher.inMnemosyne = { runHasAffix = function(n) return n == affix end }, true
    expect(ataxiaBasher_sawFlyer("A lava wyrm")).toBeFalse()            -- everybody flies there
    -- There, and under Prey, where everybody tracks us, the question stays open: the old kinds are not asked, a new one is, and once more later.
    reset()
    ataxiaBasher.denizenResist["stout footsoldier"] = { resist = {}, weak = {}, seenAt = 1, rev = 4 }
    expect(ataxiaBasher_considerRecon()).toBeFalse(); expect(row().rev).toBe(4)
    affix = "Prey"; expect(ataxiaBasher_considerRecon()).toBeFalse()
    ataxiaBasher.denizenResist["stout footsoldier"] = nil
    expect(ataxiaBasher_considerRecon()).toBeTrue(); expect(ataxiaBasher_considerRecon()).toBeFalse(); expect(row().rev).toBeNil()
    expect(ataxiaBasher_sawFlyer("A barrow bat")).toBeTrue()
    rows = ataxiaBasher.denizenResist
    expect(rows["barrow bat"].flyer).toBeTrue(); expect(rows["barrow bat"].tracks).toBeNil()
    affix = "none"; expect(ataxiaBasher_considerRecon()).toBeTrue(); expect(row().rev).toBe(5)
    ataxia.mnemosyne, ataxiaBasher.inMnemosyne = a, inM
  end)
end)

describe("the trigger reads the whole block", function()
  local fire = assert(loadfile("src_new/triggers/levi_ataxia/for_levi/leviticus/771_Consider_Lines.lua"))
  local function feed(text) line = text; armed.f() end
  it("keeps one sample of each unknown sentence, stores percent sentences and stops at the prompt", function()
    reset()
    line = "A stout footsoldier exudes an aura of overwhelming power."
    matches = { line, "A stout footsoldier", "overwhelming power" }
    fire()
    expect(armed ~= nil).toBeTrue()
    feed("Sentience governs this creature's actions.")
    feed("He has 86% health remaining.")
    feed("a stout footsoldier has a significant resistance against physical blunt damage.")
    feed("a stout footsoldier has significant resistance to psychic damage.")
    feed("a stout footsoldier has a 35% resistance against physical cutting damage.")
    feed("A stout footsoldier is 40% resistant to psychic damage.")
    feed("A stout footsoldier will pursue its prey up to 3 rooms.")
    feed("A stout footsoldier will pursue its prey up to 5 rooms.")
    feed("<prompt>")
    feed("Somebody says, \"not a denizen line.\"")
    expect(row().resist["psychic"]).toBe("40%")
    expect(#ataxiaBasher.considerSamples).toBe(2)
    expect(ataxiaBasher.considerSamples[1].read).toBeTrue()
    expect(ataxiaBasher.considerSamples[2].text).toBe("A stout footsoldier will pursue its prey up to 3 rooms.")
  end)
  -- 2026-12-21: the block of a denizen that "almost glows with nearly god-like power" was not read at all (36 of 39 in our wade), and
  -- the two behaviours were only samples. The lines are from our wade of 2026-12-21, 10:28:41.191 and 10:06:17.222.
  it("the strength lines of HELP 4.16.1 open the block, and it learns who tracks and who blocks", function()
    reset()
    local f = assert(io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/771_Consider_Lines.lua"))
    local head = f:read("*a"):match("^(.-)%]%]%-%-"):gsub("\r", "")
    f:close()
    -- The real pattern: "<name> (<ending>|<ending>|...)."; each ending is plain text.
    local ends = head:match("pattern: %^%(%.%+%?%) %((almost glows[^)]*)%)\\%.%$\n")
    expect(ends ~= nil).toBeTrue()
    local function strength(text)
      for e in ends:gmatch("[^|]+") do
        if text:sub(-(#e + 2)) == " " .. e .. "." then
          line, matches = text, { text, text:sub(1, -(#e + 3)), e }
          fire()
          return true
        end
      end
      return false
    end
    expect(strength("A rajamala slaver almost glows with nearly god-like power.")).toBeTrue()
    feed("Sentience governs this creature's actions.")
    feed("It will block those who attempt to flee.")
    feed("It will track foes who flee.")
    feed("He has 100% health remaining.")
    feed("<prompt>")
    local slaver = ataxiaBasher.denizenResist["rajamala slaver"]
    expect(slaver.tracks).toBeTrue()
    expect(slaver.blocks).toBeTrue()
    expect(slaver.aura).toBe("almost glows with nearly god-like power")
    expect(ataxiaBasher.considerSamples).toBeNil()
    expect(strength("An iron malagma does not even register your presence as a threat.")).toBeTrue()
    feed("Fae will track foes who flee.") -- any pronoun (the wording with fae is not captured)
    expect(ataxiaBasher.denizenResist["iron malagma"].tracks).toBeTrue()
    expect(ataxiaBasher.denizenResist["iron malagma"].blocks).toBeNil()
    -- Asked again without the lines: that proves nothing, the kind keeps what was said.
    strength("A rajamala slaver almost glows with nearly god-like power.")
    feed("He has 90% health remaining.")
    feed("<prompt>")
    expect(ataxiaBasher.denizenResist["rajamala slaver"].tracks).toBeTrue()
    expect(#sent).toBe(0) -- learning sends nothing
  end)
  -- Verbatim, our wade of 2026-12-21, 10:00:09.869 (Ramean) and a table of the same day (kb/raw/live/consider_table_2026-12-21.txt).
  it("the exact resistances are a table: each row is stored and painted, the frame and the known behaviours are no samples", function()
    reset()
    local M1 = "Ramean, the Arcadian gatekeeper"
    line = M1 .. " almost glows with nearly god-like power."
    matches = { line, M1, "almost glows with nearly god-like power" }
    fire()
    local rule = string.rep("-", 79)
    for _, l in ipairs({ "Sentience governs this creature's actions.", "It can fly.", "It will track foes who flee.",
      "It cannot be dealt a critical strike.", "It is hardened against critical strikes.", "It will reset to you.",
      "It will enrage at low health.", "He has 100% health remaining.", "Resistance              Value", rule }) do feed(l) end
    local p0 = painted
    feed("Physical cutting:         33%")
    expect(painted > p0).toBeTrue()
    for _, l in ipairs({ "Cold:                     66%", "Poison:                  100%", "Electricity:              25%", rule, "<prompt>" }) do feed(l) end
    local r = ataxiaBasher.denizenResist[ataxiaBasher_resistKey(M1)]
    expect(r.resist["physical cutting"]).toBe("33%")
    expect(r.resist["cold"]).toBe("66%")
    expect(r.resist["poison"]).toBe("100%")
    expect(r.resist["electricity"]).toBe("25%")
    expect(next(r.weak)).toBeNil()
    expect(r.tracks).toBeTrue()
    -- v4.7.830: under Airborne every denizen flies, so the line is no trait of the kind
    local keepM, keepIn = ataxia.mnemosyne, ataxiaBasher.inMnemosyne
    ataxia.mnemosyne = { runHasAffix = function(n) return n == "Airborne" end }; ataxiaBasher.inMnemosyne = true
    expect(ataxiaBasher_considerOther("a burning mutant", "It can fly.")).toBe("stored")
    expect((ataxiaBasher.denizenResist[ataxiaBasher_resistKey("a burning mutant")] or {}).flyer).toBeNil()
    ataxiaBasher.inMnemosyne = false; ataxiaBasher_considerOther("a burning mutant", "It can fly.")
    expect(ataxiaBasher.denizenResist[ataxiaBasher_resistKey("a burning mutant")].flyer).toBeTrue()
    ataxia.mnemosyne, ataxiaBasher.inMnemosyne = keepM, keepIn
    expect(r.flyer and r.nocrit and r.hardcrit and r.enrages).toBeTrue() -- v4.7.824: shown in the Room window
    expect(ataxiaBasher.considerSamples).toBeNil()
    secondTarget = M1
    expect(ataxiaBasher_targetResists("cutting")).toBeTrue()
    expect(ataxiaBasher_targetResists("blunt")).toBeFalse()
    secondTarget = "a stout footsoldier"
    expect(armed.n >= 10 + 13 + 3).toBeTrue()               -- the longest block that can come: every behaviour, every type
  end)
  it("a second strength line closes the first block, and the prompt kills the line trigger", function()
    reset()
    ataxiaBasher_considerBlock(FS)
    local first = armed.f
    ataxiaBasher_considerBlock("a glass golem")
    line = "It is 40% resistant to fire damage."
    first()
    armed.f()
    expect(row()).toBeNil()
    expect(ataxiaBasher.denizenResist["glass golem"].resist["fire"]).toBe("40%")
    expect(ataxiaTemp.considerBlockId).toBe(1)
    feed("<prompt>")
    expect(ataxiaTemp.considerBlockId).toBeNil()
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
for name, v in pairs(saved) do _G[name] = v[1] end
